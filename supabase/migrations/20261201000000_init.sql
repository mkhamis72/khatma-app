-- Khatma app: initial schema.
--
-- Everything about the Quran is stored as quarters (rub' al-hizb) 1..240.
-- A juz is 8 quarters, a hizb 4, half a hizb 2.
--
-- Apply in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.

create extension if not exists btree_gist with schema extensions;

-- ---------------------------------------------------------------------------
-- Profiles: one per signed-in user (Google, phone or name-only guest).
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (length(trim(display_name)) between 1 and 60),
  created_at timestamptz not null default now()
);

-- Create the profile when the user signs up. The name comes from sign-up
-- metadata: our own `display_name` for guests, or Google's `full_name`.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
      nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
      nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
      'ضيف'
    )
  );
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Khatmas
-- ---------------------------------------------------------------------------

create table public.khatmas (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) between 1 and 80),
  kind text not null default 'group' check (kind in ('group', 'individual')),
  division_unit text not null default 'juz'
    check (division_unit in ('juz', 'hizb', 'half_hizb', 'quarter')),
  join_mode text not null default 'link' check (join_mode in ('link', 'approval')),

  dedication_type text check (dedication_type in ('deceased', 'healing', 'intention')),
  dedication_name text check (length(dedication_name) <= 80),
  dedication_dua text check (length(dedication_dua) <= 1000),

  -- Current round. Recurring khatmas start a new round after each completion.
  round int not null default 1 check (round >= 1),
  ends_at timestamptz not null,
  recurrence text not null default 'once'
    check (recurrence in ('once', 'weekly', 'monthly', 'every_n_days')),
  recurrence_days int check (recurrence_days between 1 and 365),
  constraint recurrence_days_required
    check ((recurrence = 'every_n_days') = (recurrence_days is not null)),

  status text not null default 'active' check (status in ('active', 'completed', 'cancelled')),
  completed_at timestamptz,

  -- Short code people type or receive in the invite message.
  invite_code text not null unique default upper(substr(md5(gen_random_uuid()::text), 1, 6)),

  created_by uuid not null default auth.uid() references public.profiles (id),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Members. user_id is null for people without the app; an admin claims
-- and logs reading for them.
-- ---------------------------------------------------------------------------

create table public.khatma_members (
  id uuid primary key default gen_random_uuid(),
  khatma_id uuid not null references public.khatmas (id) on delete cascade,
  user_id uuid references public.profiles (id) on delete cascade,
  display_name text not null check (length(trim(display_name)) between 1 and 60),
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  status text not null default 'active' check (status in ('active', 'pending')),
  added_by uuid references public.profiles (id),
  created_at timestamptz not null default now(),
  unique (khatma_id, user_id)
);

create index khatma_members_user_idx on public.khatma_members (user_id);

-- The creator becomes the owner.
create function public.add_khatma_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.khatma_members (khatma_id, user_id, display_name, role, status, added_by)
  select new.id, p.id, p.display_name, 'owner', 'active', p.id
  from public.profiles p where p.id = new.created_by;
  return new;
end $$;

create trigger on_khatma_created
  after insert on public.khatmas
  for each row execute function public.add_khatma_owner();

-- Keep member names in step when someone renames themselves.
create function public.sync_member_names() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.khatma_members set display_name = new.display_name where user_id = new.id;
  return new;
end $$;

create trigger on_profile_renamed
  after update of display_name on public.profiles
  for each row execute function public.sync_member_names();

-- ---------------------------------------------------------------------------
-- Claims: a member's share, a contiguous range of quarters. Shares in the
-- same round never overlap (enforced by the exclusion constraint).
-- ---------------------------------------------------------------------------

create table public.claims (
  id uuid primary key default gen_random_uuid(),
  khatma_id uuid not null references public.khatmas (id) on delete cascade,
  round int not null,
  member_id uuid not null references public.khatma_members (id) on delete cascade,
  first_quarter int not null,
  last_quarter int not null,
  quarters int4range generated always as (int4range(first_quarter, last_quarter, '[]')) stored,
  completed_at timestamptz,
  created_by uuid default auth.uid() references public.profiles (id),
  created_at timestamptz not null default now(),
  constraint quarter_bounds check (1 <= first_quarter and first_quarter <= last_quarter and last_quarter <= 240),
  constraint no_overlapping_claims
    exclude using gist (khatma_id with =, round with =, quarters with &&)
);

create index claims_member_idx on public.claims (member_id);

-- Shares must start and end on the khatma's unit, belong to the current
-- round, and the member must be an active member of the same khatma.
create function public.check_claim() returns trigger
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
  unit_size := case k.division_unit
    when 'juz' then 8 when 'hizb' then 4 when 'half_hizb' then 2 else 1 end;
  if (new.first_quarter - 1) % unit_size <> 0 or new.last_quarter % unit_size <> 0 then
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

create trigger check_claim
  before insert or update of khatma_id, round, member_id, first_quarter, last_quarter
  on public.claims
  for each row execute function public.check_claim();

-- ---------------------------------------------------------------------------
-- Reading log: one row per quarter read inside a claim.
-- ---------------------------------------------------------------------------

create table public.reading_log (
  claim_id uuid not null references public.claims (id) on delete cascade,
  quarter int not null check (quarter between 1 and 240),
  read_at timestamptz not null default now(),
  read_by uuid default auth.uid() references public.profiles (id),
  primary key (claim_id, quarter)
);

create function public.check_reading_log() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (
    select 1 from public.claims c
    where c.id = new.claim_id and new.quarter between c.first_quarter and c.last_quarter
  ) then
    raise exception 'quarter is outside this share' using errcode = 'check_violation';
  end if;
  return new;
end $$;

create trigger check_reading_log
  before insert or update on public.reading_log
  for each row execute function public.check_reading_log();

-- Mark the share done when all its quarters are read, and undone if a
-- quarter is un-marked.
create function public.sync_claim_completion() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  cid uuid := coalesce(new.claim_id, old.claim_id);
begin
  update public.claims c
  set completed_at = case
    when (select count(*) from public.reading_log r where r.claim_id = c.id)
         = c.last_quarter - c.first_quarter + 1
    then coalesce(c.completed_at, now())
    else null end
  where c.id = cid;
  return null;
end $$;

create trigger sync_claim_completion
  after insert or delete on public.reading_log
  for each row execute function public.sync_claim_completion();

-- ---------------------------------------------------------------------------
-- Access helpers (security definer so policies don't recurse).
-- ---------------------------------------------------------------------------

create function public.is_khatma_member(k uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.khatma_members
    where khatma_id = k and user_id = auth.uid() and status = 'active'
  )
$$;

create function public.is_khatma_admin(k uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.khatma_members
    where khatma_id = k and user_id = auth.uid() and status = 'active'
      and role in ('owner', 'admin')
  )
$$;

-- True when the current user may act for member m: it is them, or they
-- are an admin of that member's khatma.
create function public.can_act_for_member(m uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.khatma_members t
    where t.id = m and t.status = 'active'
      and (t.user_id = auth.uid() or public.is_khatma_admin(t.khatma_id))
  )
$$;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.khatmas enable row level security;
alter table public.khatma_members enable row level security;
alter table public.claims enable row level security;
alter table public.reading_log enable row level security;

-- Profiles: see yourself and people you share a khatma with.
create policy profiles_select on public.profiles for select to authenticated using (
  id = auth.uid() or exists (
    select 1 from public.khatma_members mine
    join public.khatma_members theirs on theirs.khatma_id = mine.khatma_id
    where mine.user_id = auth.uid() and mine.status = 'active' and theirs.user_id = profiles.id
  )
);
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- Khatmas
-- Members (also pending ones, to see what they asked to join) and the
-- creator, who must see the row right after inserting it.
create policy khatmas_select on public.khatmas for select to authenticated using (
  created_by = auth.uid()
  or exists (select 1 from public.khatma_members m
             where m.khatma_id = khatmas.id and m.user_id = auth.uid())
);
create policy khatmas_insert on public.khatmas for insert to authenticated
  with check (created_by = auth.uid());
create policy khatmas_update on public.khatmas for update to authenticated
  using (public.is_khatma_admin(id)) with check (public.is_khatma_admin(id));
create policy khatmas_delete on public.khatmas for delete to authenticated using (
  exists (select 1 from public.khatma_members m
          where m.khatma_id = khatmas.id and m.user_id = auth.uid() and m.role = 'owner')
);

-- Members
create policy members_select on public.khatma_members for select to authenticated
  using (public.is_khatma_member(khatma_id) or user_id = auth.uid());
-- Admins add people without the app (user_id null). App users join with
-- join_khatma().
create policy members_insert on public.khatma_members for insert to authenticated with check (
  public.is_khatma_admin(khatma_id) and user_id is null and role = 'member'
);
-- Admins approve, rename and promote. Only the owner can make admins.
create policy members_update on public.khatma_members for update to authenticated
  using (public.is_khatma_admin(khatma_id))
  with check (
    public.is_khatma_admin(khatma_id) and role <> 'owner'
    and (role = 'member' or exists (
      select 1 from public.khatma_members o
      where o.khatma_id = khatma_members.khatma_id and o.user_id = auth.uid() and o.role = 'owner'))
  );
-- Admins remove members; anyone can leave. The owner stays.
create policy members_delete on public.khatma_members for delete to authenticated using (
  role <> 'owner' and (user_id = auth.uid() or public.is_khatma_admin(khatma_id))
);

-- Claims
create policy claims_select on public.claims for select to authenticated
  using (public.is_khatma_member(khatma_id));
create policy claims_insert on public.claims for insert to authenticated
  with check (public.can_act_for_member(member_id));
create policy claims_delete on public.claims for delete to authenticated
  using (public.can_act_for_member(member_id));

-- Reading log
create policy reading_select on public.reading_log for select to authenticated using (
  exists (select 1 from public.claims c where c.id = reading_log.claim_id and public.is_khatma_member(c.khatma_id))
);
create policy reading_insert on public.reading_log for insert to authenticated with check (
  exists (select 1 from public.claims c where c.id = reading_log.claim_id and public.can_act_for_member(c.member_id))
);
create policy reading_delete on public.reading_log for delete to authenticated using (
  exists (select 1 from public.claims c where c.id = reading_log.claim_id and public.can_act_for_member(c.member_id))
);

-- ---------------------------------------------------------------------------
-- Joining by invite code
-- ---------------------------------------------------------------------------

-- What someone sees before joining: title and dedication only.
create function public.preview_khatma(code text)
returns table (id uuid, title text, dedication_type text, dedication_name text,
               join_mode text, ends_at timestamptz, member_count bigint)
language sql stable security definer set search_path = '' as $$
  select k.id, k.title, k.dedication_type, k.dedication_name, k.join_mode, k.ends_at,
         (select count(*) from public.khatma_members m where m.khatma_id = k.id and m.status = 'active')
  from public.khatmas k
  where k.invite_code = upper(trim(code)) and k.status = 'active'
$$;

-- Joins the khatma. Returns the membership status: 'active' when the
-- khatma joins by link, 'pending' when an admin must approve.
create function public.join_khatma(code text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  k public.khatmas;
  me public.profiles;
  result text;
begin
  select * into me from public.profiles where id = auth.uid();
  if me.id is null then
    raise exception 'not signed in' using errcode = 'insufficient_privilege';
  end if;
  select * into k from public.khatmas where invite_code = upper(trim(code)) and status = 'active';
  if k.id is null then
    raise exception 'invite code not found' using errcode = 'no_data_found';
  end if;
  insert into public.khatma_members (khatma_id, user_id, display_name, status, added_by)
  values (k.id, me.id, me.display_name,
          case k.join_mode when 'link' then 'active' else 'pending' end, me.id)
  on conflict (khatma_id, user_id) do update set khatma_id = excluded.khatma_id
  returning status into result;
  return result;
end $$;

revoke execute on function public.preview_khatma(text) from anon, public;
revoke execute on function public.join_khatma(text) from anon, public;
grant execute on function public.preview_khatma(text) to authenticated;
grant execute on function public.join_khatma(text) to authenticated;

-- Live updates for the share grid.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.claims, public.reading_log, public.khatma_members;
  end if;
end $$;
