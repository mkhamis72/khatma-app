-- Deleting your own account (required by Google Play).
--
-- Group khatmas you own pass to an admin (or else the earliest member with
-- the app); with nobody to take over, and for personal khatmas, they are
-- deleted. In other khatmas you leave as with leave_khatma: unread parts of
-- your shares become free, and what you already read stays listed under the
-- name you used there. Then the login itself is deleted, which removes your
-- profile, phones and pending notifications.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  k public.khatmas;
  heir public.khatma_members;
  m uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = 'insufficient_privilege';
  end if;

  for k in select * from public.khatmas where created_by = me loop
    heir := null;
    if k.kind = 'group' then
      select * into heir from public.khatma_members
      where khatma_id = k.id and user_id is not null and user_id <> me and status = 'active'
      order by (role = 'admin') desc, created_at
      limit 1;
    end if;
    if heir.id is null then
      delete from public.khatmas where id = k.id;
    else
      update public.khatma_members set role = 'member'
      where khatma_id = k.id and user_id = me;
      update public.khatma_members set role = 'owner' where id = heir.id;
      update public.khatmas set created_by = heir.user_id where id = k.id;
    end if;
  end loop;

  for m in select id from public.khatma_members where user_id = me loop
    perform public.leave_khatma(m);
  end loop;

  update public.khatma_members set added_by = null where added_by = me;
  update public.claims set created_by = null where created_by = me;
  update public.reading_log set read_by = null where read_by = me;

  delete from auth.users where id = me;
end $$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
