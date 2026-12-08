-- Khatmas of Surat Al-Baqarah alone, group or personal.
--
-- Al-Baqarah is quarters 1..20 of the Mushaf. (Quarter 1 also holds
-- Al-Fatihah and quarter 20 the start of Al Imran; the app reads only
-- 2:1..2:286 for them.) Shares split the same way as a whole-Quran
-- khatma, by juz, hizb, half or quarter; the last juz is cut short at the
-- end of the surah.

alter table public.khatmas
  add column scope text not null default 'quran'
    check (scope in ('quran', 'baqarah'));

-- Quarters in a khatma of this scope.
create function public.scope_quarters(scope text) returns int
language sql immutable set search_path = '' as $$
  select case scope when 'baqarah' then 20 else 240 end
$$;

create or replace function public.check_claim() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  k public.khatmas;
  unit_size int;
begin
  select * into k from public.khatmas where id = new.khatma_id;
  if k.status <> 'active' then
    raise exception 'khatma is not active' using errcode = 'check_violation';
  end if;
  if new.round <> k.round then
    raise exception 'claim must be for the current round' using errcode = 'check_violation';
  end if;
  if new.last_quarter > public.scope_quarters(k.scope) then
    raise exception 'claim is outside the khatma' using errcode = 'check_violation';
  end if;
  unit_size := case k.division_unit
    when 'juz' then 8 when 'hizb' then 4 when 'half_hizb' then 2 else 1 end;
  -- The last unit of Al-Baqarah is cut short at the end of the surah.
  if (new.first_quarter - 1) % unit_size <> 0
     or (new.last_quarter % unit_size <> 0
         and new.last_quarter <> public.scope_quarters(k.scope)) then
    raise exception 'claim must cover whole units' using errcode = 'check_violation';
  end if;
  if not exists (
    select 1 from public.khatma_members m
    where m.id = new.member_id and m.khatma_id = new.khatma_id and m.status = 'active'
  ) then
    raise exception 'member is not an active member of this khatma' using errcode = 'check_violation';
  end if;
  return new;
end $$;

create or replace function public.check_khatma_completion() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  k public.khatmas;
  read_count int;
  people int;
begin
  select kh.* into k
  from public.claims c join public.khatmas kh on kh.id = c.khatma_id
  where c.id = new.claim_id and c.round = kh.round and kh.status = 'active';
  if k.id is null then
    return null;
  end if;

  select count(*), count(distinct c.member_id) into read_count, people
  from public.reading_log r join public.claims c on c.id = r.claim_id
  where c.khatma_id = k.id and c.round = k.round;
  if read_count < public.scope_quarters(k.scope) then
    return null;
  end if;

  insert into public.khatma_rounds (khatma_id, round, participants)
  values (k.id, k.round, people)
  on conflict do nothing;

  if k.recurrence = 'once' then
    update public.khatmas set status = 'completed', completed_at = now() where id = k.id;
  else
    update public.khatmas set
      round = k.round + 1,
      ends_at = now() + case k.recurrence
        when 'weekly' then interval '7 days'
        when 'monthly' then interval '1 month'
        else make_interval(days => k.recurrence_days) end
    where id = k.id;
  end if;
  return null;
end $$;

create or replace function public.notify_deadlines() returns int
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
    select public.scope_quarters(k.scope) - count(r.quarter) into left_quarters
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

-- Same as before, but a unit cut short at the end of Al-Baqarah counts as
-- read once its own quarters are read.
create or replace function public.release_unread(claim uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  c public.claims;
  unit_size int;
  read_quarters int[];
  run_start int := null;
  s int;
  e int;
  unit_read boolean;
begin
  select * into c from public.claims where id = claim;
  if c.id is null then return; end if;

  select case division_unit when 'juz' then 8 when 'hizb' then 4 when 'half_hizb' then 2 else 1 end
  into unit_size from public.khatmas where id = c.khatma_id;

  select coalesce(array_agg(quarter), '{}') into read_quarters
  from public.reading_log where claim_id = c.id;

  delete from public.claims where id = c.id;

  -- Walk the units; keep contiguous runs of fully read units as shares.
  s := c.first_quarter;
  while s <= c.last_quarter + 1 loop
    e := least(s + unit_size - 1, c.last_quarter);
    unit_read := s <= c.last_quarter and (
      select count(*) from unnest(read_quarters) q where q between s and e
    ) = e - s + 1;
    if unit_read and run_start is null then
      run_start := s;
    elsif not unit_read and run_start is not null then
      with kept as (
        insert into public.claims (khatma_id, round, member_id, first_quarter, last_quarter, created_by)
        values (c.khatma_id, c.round, c.member_id, run_start, s - 1, c.created_by)
        returning id
      )
      insert into public.reading_log (claim_id, quarter)
      select kept.id, q from kept, generate_series(run_start, s - 1) q;
      run_start := null;
    end if;
    -- After the last unit, step to last_quarter + 1 once to close a run.
    s := case when s > c.last_quarter then s + 1 else e + 1 end;
  end loop;
end $$;
revoke execute on function public.release_unread(uuid) from public, anon, authenticated;
