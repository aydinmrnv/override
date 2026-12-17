-- Progress sync: idempotent batches, late and out-of-order events, streak freezes and
-- milestones (issue #31, docs/13-backend-api.md, docs/14-gamification.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

insert into auth.users (id, aud, role, email) values
  ('88888888-8888-4888-8888-888888888888', 'authenticated', 'authenticated', 'sync@example.test'),
  ('99999999-9999-4999-8999-999999999999', 'authenticated', 'authenticated', 'syncpaid@example.test');

-- One lesson_complete event worth 10 XP.
create function public.test_lesson(p_id uuid, p_at timestamptz) returns jsonb language sql as $$
  select jsonb_build_object(
    'kind', 'lesson_complete', 'client_event_id', p_id, 'occurred_at', p_at,
    'lesson_id', 'u1-l1', 'xp', 10, 'accuracy', 1, 'is_replay', false
  );
$$;
create function public.test_sync(p_user uuid, p_events jsonb, p_paid boolean, p_now timestamptz)
returns table (streak_current integer, streak_longest integer, last_active_date date, freezes integer, xp_total integer, spark_balance integer)
language sql as $$
  select * from public.sync_progress(p_user, p_events, 'UTC', p_paid, p_now);
$$;

-- Test helpers live in public for this transaction only (rolled back at the end).
grant execute on function public.test_lesson(uuid, timestamptz), public.test_sync(uuid, jsonb, boolean, timestamptz) to service_role;

set local role service_role;

-- Day 1, then the same batch again (a retry after a lost response).
select results_eq(
  $$ select streak_current, streak_longest, xp_total from public.test_sync('88888888-8888-4888-8888-888888888888',
       jsonb_build_array(public.test_lesson('a0000000-0000-4000-8000-000000000001', '2026-12-01T10:00Z')), false, '2026-12-31') $$,
  $$ values (1, 1, 10) $$,
  'first lesson starts the streak and earns its XP'
);
select results_eq(
  $$ select streak_current, xp_total from public.test_sync('88888888-8888-4888-8888-888888888888',
       jsonb_build_array(public.test_lesson('a0000000-0000-4000-8000-000000000001', '2026-12-01T10:00Z')), false, '2026-12-31') $$,
  $$ values (1, 10) $$,
  'the same batch sent twice counts once'
);
select is((select count(*) from public.lesson_progress where user_id = '88888888-8888-4888-8888-888888888888'), 1::bigint, 'one completion stored');

-- Day 2, then a late event for day 1 from another device.
select is((select streak_current from public.test_sync('88888888-8888-4888-8888-888888888888',
  jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-02T10:00Z')), false, '2026-12-31')), 2, 'next day grows the streak');
select results_eq(
  $$ select streak_current, last_active_date, xp_total from public.test_sync('88888888-8888-4888-8888-888888888888',
       jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-01T18:00Z')), false, '2026-12-31') $$,
  $$ values (2, '2026-12-02'::date, 30) $$,
  'a late event for an earlier day is stored (union) but does not move the streak'
);

-- Out of order in one batch: day 4 before day 3.
select is((select streak_current from public.test_sync('88888888-8888-4888-8888-888888888888',
  jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-04T10:00Z'), public.test_lesson(gen_random_uuid(), '2026-12-03T10:00Z')),
  false, '2026-12-31')), 4, 'days in a batch are applied in date order');

-- Missed day 5 with no freeze: restart.
select results_eq(
  $$ select streak_current, streak_longest, freezes from public.test_sync('88888888-8888-4888-8888-888888888888',
       jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-06T10:00Z')), false, '2026-12-31') $$,
  $$ values (1, 4, 0) $$,
  'a missed day without a freeze restarts the streak at 1'
);

-- Days 7 to 12 reach the 7-day milestone.
select results_eq(
  $$ select streak_current, streak_longest, freezes, spark_balance from public.test_sync('88888888-8888-4888-8888-888888888888',
       (select jsonb_agg(public.test_lesson(gen_random_uuid(), d)) from generate_series('2026-12-07T10:00Z'::timestamptz, '2026-12-12T10:00Z', '1 day') d),
       false, '2026-12-31') $$,
  $$ values (7, 7, 1, 20) $$,
  '7 days: +20 Sparks and a free learner earns 1 freeze'
);

-- Missed day 13: the freeze covers it.
select results_eq(
  $$ select streak_current, freezes from public.test_sync('88888888-8888-4888-8888-888888888888',
       jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-14T10:00Z')), false, '2026-12-31') $$,
  $$ values (8, 0) $$,
  'a freeze is used for a missed day'
);

-- Future timestamps are clamped to the server's now.
select results_eq(
  $$ select streak_current, last_active_date from public.test_sync('88888888-8888-4888-8888-888888888888',
       jsonb_build_array(public.test_lesson(gen_random_uuid(), '2027-03-01T10:00Z')), false, '2026-12-15T09:00Z') $$,
  $$ values (9, '2026-12-15'::date) $$,
  'a future occurredAt counts as now'
);

-- Attempts, XP events, and seen items.
select is((select xp_total from public.test_sync('88888888-8888-4888-8888-888888888888', jsonb_build_array(
  jsonb_build_object('kind', 'exercise_attempt', 'client_event_id', 'b0000000-0000-4000-8000-000000000001', 'occurred_at', '2026-12-15T09:00Z',
    'exercise_id', 'u1-l1-e1', 'exercise_type', 'multiple_choice', 'correct', true, 'time_ms', 3000),
  jsonb_build_object('kind', 'xp', 'client_event_id', 'b0000000-0000-4000-8000-000000000002', 'occurred_at', '2026-12-15T09:00Z',
    'amount', 5, 'reason', 'daily_catch'),
  jsonb_build_object('kind', 'seen_item', 'client_event_id', gen_random_uuid(), 'occurred_at', '2026-12-10T09:00Z', 'item_id', 'h-1'),
  jsonb_build_object('kind', 'seen_item', 'client_event_id', gen_random_uuid(), 'occurred_at', '2026-12-12T09:00Z', 'item_id', 'h-1')
), false, '2026-12-31')), 145, 'XP events add to lesson XP (14 lessons and 5)');
select is((select count(*) from public.exercise_attempts where user_id = '88888888-8888-4888-8888-888888888888'), 1::bigint, 'attempt stored');
select is((select seen_at from public.seen_items where user_id = '88888888-8888-4888-8888-888888888888' and item_id = 'h-1'),
  '2026-12-12T09:00Z'::timestamptz, 'the latest seen_at wins within a batch');
select is((select xp_total from public.test_sync('88888888-8888-4888-8888-888888888888', jsonb_build_array(
  jsonb_build_object('kind', 'seen_item', 'client_event_id', gen_random_uuid(), 'occurred_at', '2026-12-11T09:00Z', 'item_id', 'h-1'),
  jsonb_build_object('kind', 'xp', 'client_event_id', 'b0000000-0000-4000-8000-000000000002', 'occurred_at', '2026-12-15T09:00Z',
    'amount', 5, 'reason', 'daily_catch')
), false, '2026-12-31')), 145, 'a repeated XP event is not counted again');
select is((select seen_at from public.seen_items where user_id = '88888888-8888-4888-8888-888888888888' and item_id = 'h-1'),
  '2026-12-12T09:00Z'::timestamptz, 'an older seen_at never replaces a newer one');
select is((select count(*) from public.spark_ledger where user_id = '88888888-8888-4888-8888-888888888888' and reason = 'streak_bonus'),
  1::bigint, 'the milestone bonus is in the ledger once');

-- Paid learners: 2 freezes a month, not more.
select results_eq(
  $$ select streak_current, freezes from public.test_sync('99999999-9999-4999-8999-999999999999',
       jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-01T10:00Z')), true, '2026-12-01T12:00Z') $$,
  $$ values (1, 2) $$,
  'paid learners get 2 freezes for the month'
);
select results_eq(
  $$ select streak_current, freezes from public.test_sync('99999999-9999-4999-8999-999999999999',
       jsonb_build_array(public.test_lesson(gen_random_uuid(), '2026-12-03T10:00Z')), true, '2026-12-03T12:00Z') $$,
  $$ values (2, 1) $$,
  'a missed day uses one of them'
);
select is((select freezes from public.test_sync('99999999-9999-4999-8999-999999999999', '[]'::jsonb, true, '2026-12-20T12:00Z')),
  1, 'no second top-up in the same month');
select is((select freezes from public.test_sync('99999999-9999-4999-8999-999999999999', '[]'::jsonb, true, '2027-01-05T12:00Z')),
  2, 'topped up to 2 in the next month');
select is((select streak_current from public.streaks where user_id = '99999999-9999-4999-8999-999999999999'), 2,
  'an empty batch never changes the stored streak');
select throws_ok(
  $$ select public.sync_progress('99999999-9999-4999-8999-999999999999', '{}'::jsonb, 'UTC', false, now()) $$,
  '22023', 'events must be an array', 'events must be an array'
);

-- Learners cannot call it directly or write progress tables.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"88888888-8888-4888-8888-888888888888","role":"authenticated"}', true);
select throws_ok(
  $$ select public.sync_progress('88888888-8888-4888-8888-888888888888', '[]'::jsonb, 'UTC', true, now()) $$,
  '42501', null, 'learners cannot call sync_progress'
);
select throws_ok(
  $$ insert into public.lesson_progress (user_id, lesson_id) values ('88888888-8888-4888-8888-888888888888', 'x') $$,
  '42501', null, 'learners cannot write lesson_progress directly'
);

select * from finish();
rollback;
