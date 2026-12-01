-- Leaving a khatma (or withdrawing a join request), and removing a member,
-- without losing what was already read.

-- Frees the unread part of a share: fully read units stay with the member
-- as shares, the rest become free. No permission check: callers check.
create function public.release_unread(claim uuid) returns void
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
  if c.id is null then return; end if;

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
revoke execute on function public.release_unread(uuid) from public, anon, authenticated;

-- Admins reopen a late share: same as before, now through release_unread.
create or replace function public.reopen_claim(claim uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.claims c
                 where c.id = claim and public.is_khatma_admin(c.khatma_id)) then
    raise exception 'not allowed' using errcode = 'insufficient_privilege';
  end if;
  perform public.release_unread(claim);
end $$;

-- A member leaves, a join request is withdrawn, or an admin removes a
-- member. Unread parts of current shares become free. Someone who already
-- read something stays listed under their name (as a member without the
-- app) so the khatma keeps their reading; everyone else is removed.
-- The owner can't leave.
create function public.leave_khatma(member uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  m public.khatma_members;
  k public.khatmas;
  c uuid;
begin
  select * into m from public.khatma_members where id = member;
  if m.id is null or m.role = 'owner'
     or not (m.user_id = auth.uid() or public.is_khatma_admin(m.khatma_id)) then
    raise exception 'not allowed' using errcode = 'insufficient_privilege';
  end if;

  select * into k from public.khatmas where id = m.khatma_id;
  if k.status = 'active' then
    for c in select id from public.claims where member_id = m.id and round = k.round loop
      perform public.release_unread(c);
    end loop;
  end if;

  if exists (select 1 from public.claims where member_id = m.id) then
    update public.khatma_members set user_id = null, role = 'member' where id = m.id;
  else
    delete from public.khatma_members where id = m.id;
  end if;
end $$;
revoke execute on function public.leave_khatma(uuid) from public, anon;
grant execute on function public.leave_khatma(uuid) to authenticated;
