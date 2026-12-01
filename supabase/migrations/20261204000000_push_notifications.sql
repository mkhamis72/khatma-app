-- Push notifications (Firebase Cloud Messaging).
--
-- Events write rows to public.notifications (an outbox). Each new row wakes
-- the `notify` Edge Function over pg_net; the function sends whatever is
-- waiting to the person's phones and marks it sent. The wake carries no
-- data or secret: calling the function only flushes the outbox.

-- pg_net and pg_cron exist on Supabase. Plain Postgres (the schema tests)
-- provides stand-ins from supabase/tests/supabase_stub.sql instead.
do $$ begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net;
  end if;
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Phones that can receive notifications. One user can have several.
-- ---------------------------------------------------------------------------

create table public.push_tokens (
  token text primary key check (length(token) between 1 and 4096),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  platform text not null default 'android' check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);

create index push_tokens_user_idx on public.push_tokens (user_id);

alter table public.push_tokens enable row level security;
create policy push_tokens_own on public.push_tokens for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on public.push_tokens to authenticated;

-- Saves this phone's token for the signed-in user. A token moves to the
-- new user when someone else signs in on the same phone.
create function public.register_push_token(token text, platform text default 'android')
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  insert into public.push_tokens (token, user_id, platform, updated_at)
  values (register_push_token.token, auth.uid(), register_push_token.platform, now())
  on conflict on constraint push_tokens_pkey do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end $$;

-- ---------------------------------------------------------------------------
-- Outbox. Not readable by users: only the Edge Function (service role).
-- ---------------------------------------------------------------------------

create table public.notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  khatma_id uuid references public.khatmas (id) on delete cascade,
  title text not null,
  body text not null,
  created_at timestamptz not null default now(),
  sent_at timestamptz
);

create index notifications_unsent_idx on public.notifications (id) where sent_at is null;

alter table public.notifications enable row level security;
revoke all on public.notifications from anon, authenticated;

-- Where the Edge Function lives. Change here if the project moves.
create function public.notify_function_url() returns text
language sql immutable as $$
  select 'https://mmxexrkxogiklmjqqqqk.supabase.co/functions/v1/notify'
$$;

-- Wakes the Edge Function once per statement that queued notifications.
create function public.wake_notifier() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform net.http_post(
    url := public.notify_function_url(),
    body := '{}'::jsonb,
    headers := '{"Content-Type": "application/json"}'::jsonb
  );
  return null;
end $$;

create trigger wake_notifier
  after insert on public.notifications
  for each statement execute function public.wake_notifier();

-- Called by the Edge Function: takes up to 200 waiting notifications and
-- marks them sent, so two runs never send the same one twice.
create function public.take_notifications()
returns table (id bigint, user_id uuid, khatma_id uuid, title text, body text, tokens text[])
language sql security definer set search_path = '' as $$
  with taken as (
    update public.notifications n set sent_at = now()
    where n.id in (
      select w.id from public.notifications w
      where w.sent_at is null
      order by w.id limit 200
      for update skip locked
    )
    returning n.*
  )
  select t.id, t.user_id, t.khatma_id, t.title, t.body,
    coalesce(array(select p.token from public.push_tokens p where p.user_id = t.user_id), '{}')
  from taken t
$$;
revoke execute on function public.take_notifications() from public, anon, authenticated;
grant execute on function public.take_notifications() to service_role;

-- Queues one notification for each app user of a khatma who matches.
create function public.queue_khatma_notification(
  khatma uuid, title text, body text,
  admins_only boolean default false, only_user uuid default null
) returns void language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, khatma_id, title, body)
  select m.user_id, m.khatma_id, title, body
  from public.khatma_members m
  where m.khatma_id = khatma
    and m.user_id is not null
    and (only_user is null or m.user_id = only_user)
    and (only_user is not null or m.status = 'active')
    and (not admins_only or m.role in ('owner', 'admin'))
    and m.user_id is distinct from auth.uid()  -- not to the person acting
$$;
revoke execute on function public.queue_khatma_notification(uuid, text, text, boolean, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

-- Join requests (approval khatmas) go to the admins; approval goes to the
-- person who asked.
create function public.notify_member_events() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  t text := (select k.title from public.khatmas k where k.id = new.khatma_id);
begin
  if tg_op = 'INSERT' and new.status = 'pending' then
    perform public.queue_khatma_notification(new.khatma_id,
      'طلب انضمام',
      new.display_name || ' عايز ينضم لختمة ' || t,
      admins_only := true);
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'active'
        and new.user_id is not null then
    perform public.queue_khatma_notification(new.khatma_id,
      'اتقبلت في الختمة',
      'دلوقتي تقدر تحجز نصيبك في ختمة ' || t,
      only_user := new.user_id);
  end if;
  return null;
end $$;

create trigger notify_member_events
  after insert or update of status on public.khatma_members
  for each row execute function public.notify_member_events();

-- A finished round goes to everyone, including whoever read last.
create function public.notify_round_completed() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  t text := (select k.title from public.khatmas k where k.id = new.khatma_id);
begin
  insert into public.notifications (user_id, khatma_id, title, body)
  select m.user_id, m.khatma_id, 'الحمد لله، الختمة تمّت', 'ختمة ' || t || ' خلصت. افتح التطبيق لدعاء الختم'
  from public.khatma_members m
  where m.khatma_id = new.khatma_id and m.user_id is not null and m.status = 'active';
  return null;
end $$;

create trigger notify_round_completed
  after insert on public.khatma_rounds
  for each row execute function public.notify_round_completed();

-- ---------------------------------------------------------------------------
-- 48 hours before the end date of a group khatma that isn't finished:
-- admins hear what is left, members hear their share isn't done.
-- Postponing re-arms it (the check is per end date).
-- ---------------------------------------------------------------------------

alter table public.khatmas add column deadline_notified_for timestamptz;

create function public.notify_deadlines() returns int
language plpgsql security definer set search_path = '' as $$
declare
  k public.khatmas;
  left_quarters int;
  n int := 0;
begin
  for k in
    select * from public.khatmas kh
    where kh.kind = 'group' and kh.status = 'active'
      and kh.ends_at > now() and kh.ends_at <= now() + interval '48 hours'
      and kh.deadline_notified_for is distinct from kh.ends_at
    for update skip locked
  loop
    select 240 - count(r.quarter) into left_quarters
    from public.claims c join public.reading_log r on r.claim_id = c.id
    where c.khatma_id = k.id and c.round = k.round;

    update public.khatmas set deadline_notified_for = k.ends_at where id = k.id;
    continue when left_quarters <= 0;

    perform public.queue_khatma_notification(k.id,
      'باقي أقل من يومين',
      'ختمة ' || k.title || ' لسه فاضل فيها ' || translate(left_quarters::text, '0123456789', '٠١٢٣٤٥٦٧٨٩') ||
        ' ربع. افتحها عشان تمدّ الميعاد أو تفتح النصيب المتأخر',
      admins_only := true);

    -- Members (not admins, who got the message above) with unread quarters.
    insert into public.notifications (user_id, khatma_id, title, body)
    select distinct m.user_id, k.id, 'نصيبك لسه ما خلصش',
      'باقي أقل من يومين على ختمة ' || k.title
    from public.claims c
    join public.khatma_members m on m.id = c.member_id
    where c.khatma_id = k.id and c.round = k.round
      and m.user_id is not null and m.role = 'member'
      and (select count(*) from public.reading_log r where r.claim_id = c.id)
          < c.last_quarter - c.first_quarter + 1;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function public.notify_deadlines() from public, anon, authenticated;

-- Every 15 minutes.
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.schedule('khatma-deadlines', '*/15 * * * *', 'select public.notify_deadlines()');
  end if;
end $$;
