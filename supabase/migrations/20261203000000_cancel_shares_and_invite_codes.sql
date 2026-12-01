-- Cancelling claims: a share (or part of it) can be cancelled only while
-- nothing in it has been read. Admins use reopen_claim() for late shares.

drop policy claims_delete on public.claims;
create policy claims_delete on public.claims for delete to authenticated using (
  public.can_act_for_member(member_id)
  and not exists (select 1 from public.reading_log r where r.claim_id = claims.id)
);

-- Cancels quarters first_q..last_q of a share (whole units), keeping the
-- rest of the share with the same member. Refused if any of them is read.
create function public.release_quarters(claim uuid, first_q int, last_q int) returns void
language plpgsql security definer set search_path = '' as $$
declare
  c public.claims;
begin
  select * into c from public.claims where id = claim;
  if c.id is null or not public.can_act_for_member(c.member_id) then
    raise exception 'not allowed' using errcode = 'insufficient_privilege';
  end if;
  if first_q < c.first_quarter or last_q > c.last_quarter or first_q > last_q then
    raise exception 'range is outside this share' using errcode = 'check_violation';
  end if;
  if exists (select 1 from public.reading_log
             where claim_id = c.id and quarter between first_q and last_q) then
    raise exception 'already read' using errcode = 'check_violation';
  end if;

  if first_q = c.first_quarter and last_q = c.last_quarter then
    delete from public.claims where id = c.id;
    return;
  elsif first_q = c.first_quarter then
    update public.claims set first_quarter = last_q + 1 where id = c.id;
  elsif last_q = c.last_quarter then
    update public.claims set last_quarter = first_q - 1 where id = c.id;
  else
    -- Cancelling from the middle: keep the part before in this share and
    -- move the part after (with its reading log) to a new share.
    update public.claims set last_quarter = first_q - 1 where id = c.id;
    with after_part as (
      insert into public.claims (khatma_id, round, member_id, first_quarter, last_quarter, created_by)
      values (c.khatma_id, c.round, c.member_id, last_q + 1, c.last_quarter, c.created_by)
      returning id
    )
    update public.reading_log r set claim_id = after_part.id
    from after_part
    where r.claim_id = c.id and r.quarter > last_q;
  end if;

  -- A smaller share may now be fully read.
  update public.claims x set completed_at = case
    when (select count(*) from public.reading_log r where r.claim_id = x.id)
         = x.last_quarter - x.first_quarter + 1
    then coalesce(x.completed_at, now()) else null end
  where x.khatma_id = c.khatma_id and x.member_id = c.member_id and x.round = c.round;
end $$;

revoke execute on function public.release_quarters(uuid, int, int) from anon, public;
grant execute on function public.release_quarters(uuid, int, int) to authenticated;

-- Invite codes without characters people mix up (0/O, 1/I/L).
create function public.new_invite_code() returns text
language sql volatile set search_path = '' as $$
  select string_agg(substr('23456789ABCDEFGHJKMNPQRSTUVWXYZ', 1 + floor(random() * 31)::int, 1), '')
  from generate_series(1, 6)
$$;

alter table public.khatmas alter column invite_code set default public.new_invite_code();

-- What people type: any case, spaces ignored, and look-alikes mapped to
-- what older codes (hex) contain: O -> 0, I/L -> 1. New codes contain
-- none of these, so the mapping is safe for both.
create function public.normalize_invite_code(code text) returns text
language sql immutable set search_path = '' as $$
  select translate(upper(regexp_replace(code, '\s', '', 'g')), 'OIL', '011')
$$;

create or replace function public.preview_khatma(code text)
returns table (id uuid, title text, dedication_type text, dedication_name text,
               join_mode text, ends_at timestamptz, member_count bigint)
language sql stable security definer set search_path = '' as $$
  select k.id, k.title, k.dedication_type, k.dedication_name, k.join_mode, k.ends_at,
         (select count(*) from public.khatma_members m where m.khatma_id = k.id and m.status = 'active')
  from public.khatmas k
  where public.normalize_invite_code(k.invite_code) = public.normalize_invite_code(code)
    and k.status = 'active'
$$;

create or replace function public.join_khatma(code text) returns text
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
  select * into k from public.khatmas
  where public.normalize_invite_code(invite_code) = public.normalize_invite_code(code)
    and status = 'active';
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
