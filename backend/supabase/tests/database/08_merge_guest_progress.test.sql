-- Guest progress merge (issue #212): union of lessons, attempts and XP, unit and seen rows
-- combined, the account keeps its streak, and only the service role can call it.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, aud, role, is_anonymous) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'authenticated', 'authenticated', true);
insert into auth.users (id, aud, role, email) values
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'authenticated', 'authenticated', 'merge@example.test');

-- The guest finished two lessons; one of them was already uploaded to the account too
-- (same client event id), so it must count once.
insert into public.lesson_progress (user_id, lesson_id, xp, client_event_id) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'u01-l01', 10, 'c0000000-0000-4000-8000-000000000001'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'u01-l03', 10, 'c0000000-0000-4000-8000-000000000002'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'u01-l01', 10, 'c0000000-0000-4000-8000-000000000001');
insert into public.xp_events (user_id, amount, reason, client_event_id) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 10, 'lesson', 'c0000000-0000-4000-8000-000000000001'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 10, 'lesson', 'c0000000-0000-4000-8000-000000000002'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 10, 'lesson', 'c0000000-0000-4000-8000-000000000001');
insert into public.exercise_attempts (user_id, exercise_id, type, correct, client_event_id) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'mc_u01_0001', 'multipleChoice', true, 'c0000000-0000-4000-8000-000000000003');
insert into public.unit_progress (user_id, unit_id, checkpoint_passed_at, tested_out) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'u02', '2026-12-10T10:00Z', true),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'u02', null, false);
insert into public.seen_items (user_id, item_id, seen_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'sth_u06_0001', '2026-12-12T10:00Z'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'sth_u06_0001', '2026-12-01T10:00Z');
update public.streaks set current = 9, longest = 9 where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
update public.streaks set current = 2, longest = 4 where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

-- Learners cannot call it.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","role":"authenticated"}', true);
select throws_ok(
  $$ select public.merge_guest_progress('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') $$,
  '42501', null, 'learners cannot merge accounts'
);
reset role;

set local role service_role;
select results_eq(
  $$ select lessons, xp from public.merge_guest_progress('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') $$,
  $$ values (1, 10) $$,
  'only the lesson the account did not have moves, with its XP'
);
select is((select count(*)::integer from public.lesson_progress where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'), 2,
  'the account has both lessons once');
select is(public.xp_total('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb')::integer, 20, 'XP counts once per event');
select is((select count(*)::integer from public.exercise_attempts where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'), 1,
  'attempts move');
select results_eq(
  $$ select checkpoint_passed_at, tested_out from public.unit_progress where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' and unit_id = 'u02' $$,
  $$ values ('2026-12-10T10:00Z'::timestamptz, true) $$,
  'a checkpoint passed as a guest stays passed'
);
select is((select seen_at from public.seen_items where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' and item_id = 'sth_u06_0001'),
  '2026-12-12T10:00Z'::timestamptz, 'the latest seen_at wins');
select results_eq(
  $$ select current, longest from public.streaks where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' $$,
  $$ values (2, 9) $$,
  'the account keeps its streak; longest takes the larger'
);
select results_eq(
  $$ select lessons, xp from public.merge_guest_progress('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') $$,
  $$ values (0, 0) $$,
  'merging twice moves nothing more'
);
select throws_ok(
  $$ select public.merge_guest_progress('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') $$,
  '22023', 'guest and target must be two different users', 'an account cannot merge into itself'
);

select * from finish();
rollback;
