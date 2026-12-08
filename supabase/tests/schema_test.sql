-- Behaviour tests for the schema. Run after supabase_stub.sql and the
-- migrations, in one session with ON_ERROR_STOP. Any failure aborts.
\set ON_ERROR_STOP on

create function pg_temp.act_as(u uuid) returns void language sql as $$
  select set_config('request.jwt.claim.sub', u::text, false), null::void
$$;

-- Expects `sql` to fail. Runs it in a subtransaction.
create function pg_temp.expect_error(sql text, hint text) returns void
language plpgsql as $$
begin
  begin
    execute sql;
  exception when others then
    raise notice 'ok (rejected): % -> %', hint, sqlerrm;
    return;
  end;
  raise exception 'expected failure but succeeded: %', hint;
end $$;

create function pg_temp.expect(cond boolean, hint text) returns void
language plpgsql as $$
begin
  if not coalesce(cond, false) then raise exception 'check failed: %', hint; end if;
  raise notice 'ok: %', hint;
end $$;

-- Users: Amina (owner), Bilal (joins), Samir (outsider).
insert into auth.users (id, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', '{"display_name": "أمينة"}'),
  ('00000000-0000-0000-0000-00000000000b', '{"full_name": "Bilal"}'),
  ('00000000-0000-0000-0000-00000000000c', '{}');

select pg_temp.expect((select display_name from profiles where id = '00000000-0000-0000-0000-00000000000b') = 'Bilal',
  'profile created from Google full_name');
select pg_temp.expect((select display_name from profiles where id = '00000000-0000-0000-0000-00000000000c') = 'ضيف',
  'profile falls back to guest name');

set role authenticated;

-- Amina creates a khatma divided by juz.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatmas (id, title, division_unit, ends_at, dedication_type, dedication_name, invite_code)
values ('11111111-1111-1111-1111-111111111111', 'ختمة العائلة', 'juz', now() + interval '7 days',
        'deceased', 'الحاج محمود', 'ABC123');
select pg_temp.expect((select role from khatma_members where user_id = auth.uid()) = 'owner',
  'creator becomes owner');

-- Samir cannot see it, but can preview it with the code and join.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select pg_temp.expect((select count(*) from khatmas) = 0, 'outsider sees no khatmas');
select pg_temp.expect((select title from preview_khatma('abc123')) = 'ختمة العائلة', 'preview by code');

-- Bilal joins by link.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select pg_temp.expect(join_khatma(' abc123 ') = 'active', 'join by link is active immediately');
select pg_temp.expect(join_khatma('ABC123') = 'active', 'joining twice is harmless');
select pg_temp.expect((select count(*) from khatma_members) = 2, 'member sees both members');

update profiles set display_name = 'بلال' where id = auth.uid();
select pg_temp.expect((select display_name from khatma_members where user_id = auth.uid()) = 'بلال',
  'renaming updates member name');
update profiles set display_name = 'x' where id = '00000000-0000-0000-0000-00000000000a';
select pg_temp.expect((select count(*) from profiles where display_name = 'x') = 0, 'cannot rename others');

-- Bilal claims juz 1-2 (quarters 1-16), unequal share is fine.
insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
select '11111111-1111-1111-1111-111111111111', 1, id, 1, 16 from khatma_members where user_id = auth.uid();
select pg_temp.expect((select count(*) from claims) = 1, 'member claims own share');

select pg_temp.expect_error($$
  insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
  select '11111111-1111-1111-1111-111111111111', 1, id, 17, 20 from khatma_members where user_id = auth.uid()
$$, 'half a juz in a juz khatma');

select pg_temp.expect_error($$
  insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
  select '11111111-1111-1111-1111-111111111111', 2, id, 17, 24 from khatma_members where user_id = auth.uid()
$$, 'claim for a different round');

select pg_temp.expect_error($$
  insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
  select '11111111-1111-1111-1111-111111111111', 1, id, 17, 24 from khatma_members where role = 'owner'
$$, 'member cannot claim for someone else');

-- Amina adds her mother (no app) and claims juz 2 for her: overlaps Bilal.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatma_members (id, khatma_id, display_name)
values ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'ماما');
select pg_temp.expect_error($$
  insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
  values ('11111111-1111-1111-1111-111111111111', 1, '22222222-2222-2222-2222-222222222222', 9, 24)
$$, 'overlapping claims');
insert into claims (id, khatma_id, round, member_id, first_quarter, last_quarter)
values ('33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 1,
        '22222222-2222-2222-2222-222222222222', 17, 24);
select pg_temp.expect(true, 'admin claims for member without the app');

-- Admin logs reading for her; share completes when all quarters are read.
insert into reading_log (claim_id, quarter) select '33333333-3333-3333-3333-333333333333', q from generate_series(17, 23) q;
select pg_temp.expect((select completed_at from claims where id = '33333333-3333-3333-3333-333333333333') is null,
  'share not complete with one quarter left');
insert into reading_log (claim_id, quarter) values ('33333333-3333-3333-3333-333333333333', 24);
select pg_temp.expect((select completed_at from claims where id = '33333333-3333-3333-3333-333333333333') is not null,
  'share complete when all quarters read');
delete from reading_log where claim_id = '33333333-3333-3333-3333-333333333333' and quarter = 24;
select pg_temp.expect((select completed_at from claims where id = '33333333-3333-3333-3333-333333333333') is null,
  'undo reopens the share');
select pg_temp.expect_error($$
  insert into reading_log (claim_id, quarter) values ('33333333-3333-3333-3333-333333333333', 30)
$$, 'quarter outside the share');

-- Bilal cannot log for Amina's mother, nor make himself admin.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select pg_temp.expect_error($$
  insert into reading_log (claim_id, quarter) values ('33333333-3333-3333-3333-333333333333', 24)
$$, 'member cannot log for others');
update khatma_members set role = 'admin' where user_id = auth.uid();
select pg_temp.expect((select role from khatma_members where user_id = auth.uid()) = 'member',
  'member cannot promote self');

-- Amina makes Bilal co-admin; now he can log for her mother.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
update khatma_members set role = 'admin' where user_id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
insert into reading_log (claim_id, quarter) values ('33333333-3333-3333-3333-333333333333', 24);
select pg_temp.expect(true, 'co-admin logs for member without the app');

-- Approval khatma: joiner is pending and cannot see claims until approved.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatmas (id, title, ends_at, join_mode, invite_code)
values ('44444444-4444-4444-4444-444444444444', 'ختمة الشفاء', now() + interval '3 days', 'approval', 'XYZ789');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select pg_temp.expect(join_khatma('XYZ789') = 'pending', 'approval khatma makes joiner pending');
select pg_temp.expect((select count(*) from khatmas) = 1, 'pending joiner sees the khatma title');
select pg_temp.expect((select count(*) from khatma_members where khatma_id = '44444444-4444-4444-4444-444444444444') = 1,
  'pending joiner sees only own membership');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
update khatma_members set status = 'active' where user_id = '00000000-0000-0000-0000-00000000000c';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select pg_temp.expect((select count(*) from khatma_members where khatma_id = '44444444-4444-4444-4444-444444444444') = 2,
  'approved member sees everyone');

-- Reopening a late share keeps fully read units and frees the rest.
-- Bilal (co-admin) holds juz 1-2 (quarters 1-16); he read juz 1 and part of juz 2.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
insert into reading_log (claim_id, quarter)
select c.id, q from claims c, generate_series(1, 10) q
where c.khatma_id = '11111111-1111-1111-1111-111111111111' and c.first_quarter = 1;
select id as late_claim from claims
where khatma_id = '11111111-1111-1111-1111-111111111111' and first_quarter = 1 \gset
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select pg_temp.expect_error(format('select reopen_claim(%L)', :'late_claim'), 'non-admin cannot reopen');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select reopen_claim(id) from claims
where khatma_id = '11111111-1111-1111-1111-111111111111' and first_quarter = 1;
select pg_temp.expect(
  (select string_agg(first_quarter || '-' || last_quarter, ',' order by first_quarter) from claims
   where khatma_id = '11111111-1111-1111-1111-111111111111') = '1-8,17-24',
  'reopen keeps read juz 1, frees juz 2');
select pg_temp.expect(
  (select count(*) from reading_log r join claims c on c.id = r.claim_id where c.first_quarter = 1) = 8,
  'reading log of kept unit preserved');

-- Completing a weekly khatma starts round 2 with everything free.
insert into khatmas (id, title, division_unit, ends_at, recurrence, invite_code)
values ('55555555-5555-5555-5555-555555555555', 'ختمة كل أسبوع', 'juz', now() + interval '1 day', 'weekly', 'WEEK01');
insert into claims (id, khatma_id, round, member_id, first_quarter, last_quarter)
select '66666666-6666-6666-6666-666666666666', '55555555-5555-5555-5555-555555555555', 1, id, 1, 240
from khatma_members where khatma_id = '55555555-5555-5555-5555-555555555555' and user_id = auth.uid();
insert into reading_log (claim_id, quarter)
select '66666666-6666-6666-6666-666666666666', q from generate_series(1, 239) q;
select pg_temp.expect((select round from khatmas where id = '55555555-5555-5555-5555-555555555555') = 1,
  'not complete at 239 quarters');
insert into reading_log (claim_id, quarter) values ('66666666-6666-6666-6666-666666666666', 240);
select pg_temp.expect((select round from khatmas where id = '55555555-5555-5555-5555-555555555555') = 2,
  'weekly khatma moves to round 2');
select pg_temp.expect((select ends_at > now() + interval '6 days' from khatmas where id = '55555555-5555-5555-5555-555555555555'),
  'next round ends in a week');
select pg_temp.expect((select participants from khatma_rounds where khatma_id = '55555555-5555-5555-5555-555555555555' and round = 1) = 1,
  'completed round recorded');
insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
select '55555555-5555-5555-5555-555555555555', 2, id, 1, 8
from khatma_members where khatma_id = '55555555-5555-5555-5555-555555555555' and user_id = auth.uid();
select pg_temp.expect(true, 'units are free again in round 2');

-- A one-time khatma is closed after completion.
insert into khatmas (id, title, division_unit, ends_at, invite_code)
values ('77777777-7777-7777-7777-777777777777', 'مرة واحدة', 'juz', now() + interval '1 day', 'ONCE01');
insert into claims (id, khatma_id, round, member_id, first_quarter, last_quarter)
select '88888888-8888-8888-8888-888888888888', '77777777-7777-7777-7777-777777777777', 1, id, 1, 240
from khatma_members where khatma_id = '77777777-7777-7777-7777-777777777777' and user_id = auth.uid();
insert into reading_log (claim_id, quarter)
select '88888888-8888-8888-8888-888888888888', q from generate_series(1, 240) q;
select pg_temp.expect((select status from khatmas where id = '77777777-7777-7777-7777-777777777777') = 'completed',
  'one-time khatma completed');
select pg_temp.expect_error($$
  insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
  select '77777777-7777-7777-7777-777777777777', 1, id, 1, 8 from khatma_members
  where khatma_id = '77777777-7777-7777-7777-777777777777' and role = 'owner'
$$, 'no claims after completion');

-- Cancelling: whole units, only while unread; works from the middle too.
insert into khatmas (id, title, division_unit, ends_at, invite_code)
values ('99999999-9999-9999-9999-999999999999', 'إلغاء', 'juz', now() + interval '5 days', 'CANCEL');
insert into claims (id, khatma_id, round, member_id, first_quarter, last_quarter)
select '99999999-0000-0000-0000-000000000001', '99999999-9999-9999-9999-999999999999', 1, id, 1, 32
from khatma_members where khatma_id = '99999999-9999-9999-9999-999999999999' and user_id = auth.uid();
insert into reading_log (claim_id, quarter) values ('99999999-0000-0000-0000-000000000001', 30);
select pg_temp.expect_error($$
  select release_quarters('99999999-0000-0000-0000-000000000001', 25, 32)
$$, 'cannot cancel a unit with reading');
delete from claims where id = '99999999-0000-0000-0000-000000000001';
select pg_temp.expect((select count(*) from claims where id = '99999999-0000-0000-0000-000000000001') = 1,
  'cannot delete a share with reading');
select release_quarters('99999999-0000-0000-0000-000000000001', 9, 16);
select pg_temp.expect(
  (select string_agg(first_quarter || '-' || last_quarter, ',' order by first_quarter) from claims
   where khatma_id = '99999999-9999-9999-9999-999999999999') = '1-8,17-32',
  'cancel juz 2 from the middle of juz 1-4');
select pg_temp.expect(
  (select c.first_quarter from reading_log r join claims c on c.id = r.claim_id
   where r.quarter = 30 and c.khatma_id = '99999999-9999-9999-9999-999999999999') = 17,
  'reading log moved with the later part');
select release_quarters('99999999-0000-0000-0000-000000000001', 1, 8);
select pg_temp.expect(
  (select count(*) from claims where khatma_id = '99999999-9999-9999-9999-999999999999') = 1,
  'cancelling the whole unread part removes it');
select id as later_part from claims
where khatma_id = '99999999-9999-9999-9999-999999999999' \gset
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select pg_temp.expect_error(format('select release_quarters(%L, 17, 24)', :'later_part'), 'outsider cannot cancel');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');

-- New invite codes avoid look-alike characters; typing is forgiving.
select pg_temp.expect(
  (select bool_and(new_invite_code() ~ '^[2-9A-HJKMNP-Z]{6}$') from generate_series(1, 200)),
  'new codes have no 0/O/1/I/L');
update khatmas set invite_code = 'A0B1C2' where id = '99999999-9999-9999-9999-999999999999';
select pg_temp.expect((select count(*) from preview_khatma(' aob ic2')) = 1,
  'old code found when typed with O and I');

-- Admin postpones the end date.
update khatmas set ends_at = ends_at + interval '3 days' where id = '11111111-1111-1111-1111-111111111111';
select pg_temp.expect(true, 'admin postpones');

-- Push tokens: each user registers their own; a phone moves to whoever
-- signs in on it.
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select register_push_token('phone-1');
select pg_temp.expect((select count(*) from push_tokens) = 1, 'token registered');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select register_push_token('phone-1');
select register_push_token('phone-2');
select pg_temp.expect((select count(*) from push_tokens) = 2, 'token moved to the new user');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select pg_temp.expect((select count(*) from push_tokens) = 0, 'old user no longer has it');
select pg_temp.expect_error('select * from notifications', 'users cannot read the outbox');
select pg_temp.expect_error('select * from take_notifications()', 'users cannot take notifications');
select pg_temp.expect_error('select notify_deadlines()', 'users cannot run the deadline check');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');

reset role;
select pg_temp.expect(
  (select count(*) from notifications
   where khatma_id = '44444444-4444-4444-4444-444444444444' and title = 'طلب انضمام'
     and user_id = '00000000-0000-0000-0000-00000000000a') = 1,
  'join request goes to the admin');
select pg_temp.expect(
  (select count(*) from notifications
   where khatma_id = '44444444-4444-4444-4444-444444444444' and title = 'اتقبلت في الختمة'
     and user_id = '00000000-0000-0000-0000-00000000000c') = 1,
  'approval goes to the person who asked');
select pg_temp.expect(
  not exists (select 1 from notifications n join khatma_members m
              on m.khatma_id = n.khatma_id and m.user_id = n.user_id
              where n.title = 'طلب انضمام' and m.role = 'member'),
  'join requests go to admins only');
select pg_temp.expect(
  (select count(*) from notifications
   where khatma_id = '77777777-7777-7777-7777-777777777777' and title like 'الحمد لله%') >= 1,
  'completion goes to the members');
select pg_temp.expect((select count(*) from net.calls) >= 1, 'queued notifications wake the function');
select pg_temp.expect(exists (select 1 from cron.jobs where name = 'khatma-deadlines'),
  'deadline check is scheduled');

-- Deadline: once per end date, again after postponing.
-- Runs from cron, where nobody is signed in.
select set_config('request.jwt.claim.sub', '', false);
update khatmas set ends_at = now() + interval '1 day' where id = '44444444-4444-4444-4444-444444444444';
select pg_temp.expect(notify_deadlines() >= 1, 'deadline check finds the khatma');
select pg_temp.expect(
  (select count(*) from notifications
   where khatma_id = '44444444-4444-4444-4444-444444444444' and title = 'باقي أقل من يومين'
     and user_id = '00000000-0000-0000-0000-00000000000a') = 1,
  'admin hears the deadline is near');
select pg_temp.expect(notify_deadlines() = 0, 'no second deadline message');
update khatmas set ends_at = now() + interval '40 hours' where id = '44444444-4444-4444-4444-444444444444';
select pg_temp.expect(notify_deadlines() = 1, 'postponing re-arms the deadline message');

-- The function takes each notification once, with the user's phones.
select pg_temp.expect(
  (select tokens from take_notifications()
   where user_id = '00000000-0000-0000-0000-00000000000c' limit 1) = '{phone-1,phone-2}',
  'taken with the user''s tokens');
select pg_temp.expect((select count(*) from take_notifications()) = 0, 'nothing is taken twice');


-- Leaving: unread shares become free, what was read stays under the name.
reset role;
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatmas (id, title, division_unit, ends_at, invite_code)
values ('88888888-8888-8888-8888-888888888888', 'ختمة الخروج', 'hizb', now() + interval '7 days', 'LEAVE2');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select join_khatma('LEAVE2');
select id as bilal_member from khatma_members
where khatma_id = '88888888-8888-8888-8888-888888888888' and user_id = auth.uid() \gset
insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
values ('88888888-8888-8888-8888-888888888888', 1, :'bilal_member', 1, 8);
insert into reading_log (claim_id, quarter)
select c.id, q from claims c, generate_series(1, 5) q
where c.khatma_id = '88888888-8888-8888-8888-888888888888';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select join_khatma('LEAVE2');
select pg_temp.expect_error(format('select leave_khatma(%L)', :'bilal_member'), 'member cannot remove someone else');

select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select leave_khatma(:'bilal_member');
select pg_temp.expect((select count(*) from khatmas where id = '88888888-8888-8888-8888-888888888888') = 0,
  'after leaving the khatma is gone from the list');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select pg_temp.expect(
  (select string_agg(first_quarter || '-' || last_quarter, ',') from claims
   where khatma_id = '88888888-8888-8888-8888-888888888888') = '1-4',
  'leaving keeps the read hizb, frees the rest');
select pg_temp.expect(
  (select user_id is null and display_name = 'بلال' from khatma_members where id = :'bilal_member'),
  'who read stays listed by name, without the app');
select pg_temp.expect_error(
  format('select leave_khatma(%L)', (select id from khatma_members where khatma_id = '88888888-8888-8888-8888-888888888888' and role = 'owner')),
  'owner cannot leave');
select leave_khatma(id) from khatma_members
where khatma_id = '88888888-8888-8888-8888-888888888888' and user_id = '00000000-0000-0000-0000-00000000000c';
select pg_temp.expect(
  (select count(*) from khatma_members where khatma_id = '88888888-8888-8888-8888-888888888888') = 2,
  'admin removes a member who read nothing');

-- Withdrawing a join request.
insert into khatmas (id, title, ends_at, join_mode, invite_code)
values ('cdcdcdcd-cdcd-cdcd-cdcd-cdcdcdcdcdcd', 'ختمة بموافقة', now() + interval '7 days', 'approval', 'WAIT22');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select pg_temp.expect(join_khatma('WAIT22') = 'pending', 'request is pending');
select leave_khatma(id) from khatma_members
where khatma_id = 'cdcdcdcd-cdcd-cdcd-cdcd-cdcdcdcdcdcd' and user_id = auth.uid();
select pg_temp.expect((select count(*) from khatmas where id = 'cdcdcdcd-cdcd-cdcd-cdcd-cdcdcdcdcdcd') = 0,
  'withdrawn request is gone');

-- Deleting an account.
reset role;
insert into auth.users (id, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000d', '{"display_name": "دينا"}'),
  ('00000000-0000-0000-0000-00000000000e', '{"display_name": "عمر"}'),
  ('00000000-0000-0000-0000-00000000000f', '{"display_name": "فاطمة"}');
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000f');
insert into khatmas (id, title, ends_at, invite_code)
values ('d0000000-0000-0000-0000-00000000000f', 'ختمة فاطمة', now() + interval '7 days', 'DELE02');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
insert into khatmas (id, title, ends_at, invite_code) values
  ('d0000000-0000-0000-0000-000000000001', 'ختمة دينا', now() + interval '7 days', 'DELE01'),
  ('d0000000-0000-0000-0000-000000000002', 'ختمة لوحدها', now() + interval '7 days', 'DELE03');
insert into khatmas (id, title, kind, ends_at, invite_code)
values ('d0000000-0000-0000-0000-000000000003', 'ختمتي', 'individual', now() + interval '30 days', 'DELE04');
select join_khatma('DELE02');
select id as dina_member from khatma_members
where khatma_id = 'd0000000-0000-0000-0000-00000000000f' and user_id = auth.uid() \gset
insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
values ('d0000000-0000-0000-0000-00000000000f', 1, :'dina_member', 1, 16);
insert into reading_log (claim_id, quarter)
select c.id, q from claims c, generate_series(1, 8) q
where c.khatma_id = 'd0000000-0000-0000-0000-00000000000f';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000e');
select join_khatma('DELE01');

reset role;
set role anon;
select pg_temp.act_as(null);
select pg_temp.expect_error('select delete_my_account()', 'signed-out users cannot call it');
reset role;
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
select delete_my_account();
reset role;
select pg_temp.expect((select count(*) from auth.users where id = '00000000-0000-0000-0000-00000000000d') = 0,
  'the login is deleted');
select pg_temp.expect((select count(*) from profiles where id = '00000000-0000-0000-0000-00000000000d') = 0,
  'the profile is deleted');
select pg_temp.expect(
  (select created_by = '00000000-0000-0000-0000-00000000000e' from khatmas where id = 'd0000000-0000-0000-0000-000000000001')
  and (select role = 'owner' from khatma_members
       where khatma_id = 'd0000000-0000-0000-0000-000000000001' and user_id = '00000000-0000-0000-0000-00000000000e'),
  'an owned group khatma passes to another member');
select pg_temp.expect(
  (select count(*) from khatmas where id in ('d0000000-0000-0000-0000-000000000002', 'd0000000-0000-0000-0000-000000000003')) = 0,
  'khatmas nobody else is in, and personal ones, are deleted');
select pg_temp.expect(
  (select string_agg(first_quarter || '-' || last_quarter, ',') from claims
   where khatma_id = 'd0000000-0000-0000-0000-00000000000f') = '1-8',
  'in other khatmas the read share stays and the rest is freed');
select pg_temp.expect(
  (select user_id is null and display_name = 'دينا' from khatma_members where id = :'dina_member'),
  'what was read stays listed by name');

-- Surat Al-Baqarah khatmas: quarters 1..20, the third juz cut short.
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatmas (id, title, division_unit, scope, ends_at, invite_code)
values ('b0000000-0000-0000-0000-000000000001', 'ختمة البقرة', 'juz', 'baqarah',
        now() + interval '7 days', 'BAQ001');
select id as baq_member from khatma_members
where khatma_id = 'b0000000-0000-0000-0000-000000000001' and user_id = auth.uid() \gset
select pg_temp.expect_error(format(
  'insert into claims (khatma_id, round, member_id, first_quarter, last_quarter) values (%L, 1, %L, 17, 24)',
  'b0000000-0000-0000-0000-000000000001', :'baq_member'), 'a share past the end of Al-Baqarah');
select pg_temp.expect_error(format(
  'insert into claims (khatma_id, round, member_id, first_quarter, last_quarter) values (%L, 1, %L, 1, 12)',
  'b0000000-0000-0000-0000-000000000001', :'baq_member'), 'a share must still end on a juz');
insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
values ('b0000000-0000-0000-0000-000000000001', 1, :'baq_member', 1, 16),
       ('b0000000-0000-0000-0000-000000000001', 1, :'baq_member', 17, 20);
insert into reading_log (claim_id, quarter)
select c.id, q from claims c, generate_series(c.first_quarter, c.last_quarter) q
where c.khatma_id = 'b0000000-0000-0000-0000-000000000001' and q < 20;
select pg_temp.expect((select status from khatmas where id = 'b0000000-0000-0000-0000-000000000001') = 'active',
  'Al-Baqarah is not done with a quarter left');
insert into reading_log (claim_id, quarter)
select c.id, 20 from claims c
where c.khatma_id = 'b0000000-0000-0000-0000-000000000001' and c.last_quarter = 20;
select pg_temp.expect((select status from khatmas where id = 'b0000000-0000-0000-0000-000000000001') = 'completed',
  'Al-Baqarah completes after its 20 quarters');

-- Reopening keeps a fully read short last juz.
insert into khatmas (id, title, division_unit, scope, ends_at, invite_code)
values ('b0000000-0000-0000-0000-000000000002', 'البقرة ٢', 'juz', 'baqarah',
        now() + interval '7 days', 'BAQ002');
select id as baq_member2 from khatma_members
where khatma_id = 'b0000000-0000-0000-0000-000000000002' and user_id = auth.uid() \gset
insert into claims (khatma_id, round, member_id, first_quarter, last_quarter)
values ('b0000000-0000-0000-0000-000000000002', 1, :'baq_member2', 9, 20);
insert into reading_log (claim_id, quarter)
select c.id, q from claims c, generate_series(17, 20) q
where c.khatma_id = 'b0000000-0000-0000-0000-000000000002';
select reopen_claim((select id from claims where khatma_id = 'b0000000-0000-0000-0000-000000000002'));
select pg_temp.expect(
  (select string_agg(first_quarter || '-' || last_quarter, ',') from claims
   where khatma_id = 'b0000000-0000-0000-0000-000000000002') = '17-20',
  'the read short juz stays, the unread juz is freed');
reset role;

-- Cancelling a khatma: owner only; members are told; nothing more can be claimed.
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatmas (id, title, division_unit, ends_at, invite_code)
values ('c0000000-0000-0000-0000-000000000001', 'ختمة تتلغي', 'juz', now() + interval '7 days', 'CANC01');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select join_khatma('CANC01');
select id as canc_bilal from khatma_members
where khatma_id = 'c0000000-0000-0000-0000-000000000001' and user_id = auth.uid() \gset
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
update khatma_members set role = 'admin' where id = :'canc_bilal';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select pg_temp.expect_error($$select cancel_khatma('c0000000-0000-0000-0000-000000000001')$$,
  'a co-admin cannot cancel');
select pg_temp.expect_error(
  $$update khatmas set status = 'cancelled' where id = 'c0000000-0000-0000-0000-000000000001'$$,
  'a co-admin cannot cancel by editing the khatma');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select cancel_khatma('c0000000-0000-0000-0000-000000000001');
reset role;
select pg_temp.expect((select status from khatmas where id = 'c0000000-0000-0000-0000-000000000001') = 'cancelled',
  'the owner cancels the khatma');
select pg_temp.expect(
  (select count(*) from notifications
   where khatma_id = 'c0000000-0000-0000-0000-000000000001' and sent_at is null
     and user_id = '00000000-0000-0000-0000-00000000000b') = 1
  and (select count(*) from notifications
       where khatma_id = 'c0000000-0000-0000-0000-000000000001'
         and user_id = '00000000-0000-0000-0000-00000000000a') = 0,
  'members are told, not the owner');
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select pg_temp.expect_error(format(
  'insert into claims (khatma_id, round, member_id, first_quarter, last_quarter) values (%L, 1, %L, 1, 8)',
  'c0000000-0000-0000-0000-000000000001', :'canc_bilal'), 'no claims in a cancelled khatma');
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
insert into khatmas (id, title, kind, ends_at, invite_code)
values ('c0000000-0000-0000-0000-000000000002', 'ختمتي', 'individual', now() + interval '30 days', 'CANC02');
select cancel_khatma('c0000000-0000-0000-0000-000000000002');
select pg_temp.expect((select status from khatmas where id = 'c0000000-0000-0000-0000-000000000002') = 'cancelled',
  'a personal khatma can be cancelled');
reset role;

-- Support info: anyone reads it, nobody in the app can change it.
set role anon;
select pg_temp.expect((select count(*) from support_info) = 1, 'guests can read support info');
select pg_temp.expect((select instapay from support_info) = '', 'support info starts empty');
select pg_temp.expect_error($$update support_info set paypal = 'https://paypal.me/x'$$,
  'guests cannot change support info');
set role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select pg_temp.expect_error($$update support_info set paypal = 'https://paypal.me/x'$$,
  'users cannot change support info');
select pg_temp.expect_error($$insert into support_info (id) values (2)$$,
  'users cannot add support info');
reset role;

\echo ALL SCHEMA TESTS PASSED

