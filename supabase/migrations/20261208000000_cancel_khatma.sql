-- The owner cancels a khatma (group or personal). It is kept as
-- 'cancelled' so reading history isn't lost, but the app no longer lists
-- it, nothing can be claimed or read in it, and recurring rounds stop.
-- Members of a group khatma that was still running are told.
create function public.cancel_khatma(khatma uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  k public.khatmas;
begin
  select * into k from public.khatmas where id = khatma for update;
  if k.id is null or not exists (
    select 1 from public.khatma_members m
    where m.khatma_id = k.id and m.user_id = auth.uid() and m.role = 'owner'
  ) then
    raise exception 'not allowed' using errcode = 'insufficient_privilege';
  end if;
  if k.status = 'cancelled' then return; end if;

  update public.khatmas set status = 'cancelled' where id = k.id;

  if k.kind = 'group' and k.status = 'active' then
    perform public.queue_khatma_notification(k.id,
      'الختمة اتلغت',
      'صاحب ختمة ' || k.title || ' لغاها');
  end if;
end $$;
revoke execute on function public.cancel_khatma(uuid) from public, anon;
grant execute on function public.cancel_khatma(uuid) to authenticated;

-- Only the owner may cancel: admins can still edit a khatma, but not
-- change its status to or from 'cancelled'.
create function public.guard_khatma_cancel() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (old.status = 'cancelled') <> (new.status = 'cancelled')
     and current_user = 'authenticated'
     and not exists (select 1 from public.khatma_members m
                     where m.khatma_id = new.id and m.user_id = auth.uid()
                       and m.role = 'owner') then
    raise exception 'not allowed' using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;

create trigger guard_khatma_cancel
  before update of status on public.khatmas
  for each row execute function public.guard_khatma_cancel();
