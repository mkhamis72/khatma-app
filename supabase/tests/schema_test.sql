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

reset role;
\echo ALL SCHEMA TESTS PASSED
