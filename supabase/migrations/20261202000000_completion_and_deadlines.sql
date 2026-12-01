-- Completing a khatma, starting the next round of recurring khatmas, and
-- letting admins reopen late shares.

-- One row per completed round.
create table public.khatma_rounds (
  khatma_id uuid not null references public.khatmas (id) on delete cascade,
  round int not null,
  completed_at timestamptz not null default now(),
  participants int not null default 0,
  primary key (khatma_id, round)
);

alter table public.khatma_rounds enable row level security;
create policy rounds_select on public.khatma_rounds for select to authenticated
  using (public.is_khatma_member(khatma_id));
grant select on public.khatma_rounds to authenticated;

-- When the last quarter of the current round is read: record the round,
-- then either finish the khatma (once) or start the next round with a new
-- end date (weekly / monthly / every N days). Shares are per round, so the
-- new round starts with every unit free.
create function public.check_khatma_completion() returns trigger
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
  if read_count < 240 then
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

create trigger check_khatma_completion
  after insert on public.reading_log
  for each row execute function public.check_khatma_completion();

-- Reopens a late share: units already fully read stay with the member,
-- the rest become free for anyone to claim. Admins only.
create function public.reopen_claim(claim uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  c public.claims;
  unit_size int;
  read_quarters int[];
  run_start int := null;
  s int;
  unit_read boolean;
begin
  select * into c from public.claims where id = claim;
  if c.id is null or not public.is_khatma_admin(c.khatma_id) then
    raise exception 'not allowed' using errcode = 'insufficient_privilege';
  end if;

  select case division_unit when 'juz' then 8 when 'hizb' then 4 when 'half_hizb' then 2 else 1 end
  into unit_size from public.khatmas where id = c.khatma_id;

  select coalesce(array_agg(quarter), '{}') into read_quarters
  from public.reading_log where claim_id = c.id;

  delete from public.claims where id = c.id;

  -- Walk the units; keep contiguous runs of fully read units as shares.
  s := c.first_quarter;
  while s <= c.last_quarter + 1 loop
    unit_read := s <= c.last_quarter and (
      select count(*) from unnest(read_quarters) q where q between s and s + unit_size - 1
    ) = unit_size;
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
    s := s + unit_size;
  end loop;
end $$;

revoke execute on function public.reopen_claim(uuid) from anon, public;
grant execute on function public.reopen_claim(uuid) to authenticated;

-- Let open khatma screens see a finished round or a new end date.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.khatmas, public.khatma_rounds;
  end if;
end $$;
