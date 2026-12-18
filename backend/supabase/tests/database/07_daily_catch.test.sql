-- Daily Catch results: one per learner per day, percentile from that day's solve times (issue #48).
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, aud, role, email) values
  ('88888888-8888-4888-8888-888888888881', 'authenticated', 'authenticated', 'd1@example.test'),
  ('88888888-8888-4888-8888-888888888882', 'authenticated', 'authenticated', 'd2@example.test'),
  ('88888888-8888-4888-8888-888888888883', 'authenticated', 'authenticated', 'd3@example.test'),
  ('88888888-8888-4888-8888-888888888884', 'authenticated', 'authenticated', 'd4@example.test');

set local role service_role;

select results_eq(
  $$ select result_solved, result_time_ms, top_percent, already_submitted
     from public.submit_daily_bug_result('88888888-8888-4888-8888-888888888881', '2026-12-18', 18, 'hallucination', 'sth_a', true, 9000) $$,
  $$ values (true, 9000, 100, false) $$,
  'the first solver of the day is Top 100% of one'
);
select results_eq(
  $$ select item_id, number, kind from public.daily_bugs where date = '2026-12-18' $$,
  $$ values ('sth_a'::text, 18, 'hallucination'::text) $$,
  'the first result writes the day row'
);
select results_eq(
  $$ select top_percent from public.submit_daily_bug_result('88888888-8888-4888-8888-888888888882', '2026-12-18', 18, 'hallucination', 'sth_other', true, 4000) $$,
  $$ values (50) $$,
  'faster than one of two solvers: Top 50%'
);
select is(
  (select item_id from public.daily_bugs where date = '2026-12-18'),
  'sth_a',
  'a later submission never changes the day row'
);
select results_eq(
  $$ select result_solved, result_time_ms, already_submitted
     from public.submit_daily_bug_result('88888888-8888-4888-8888-888888888881', '2026-12-18', 18, 'hallucination', 'sth_a', true, 1000) $$,
  $$ values (true, 9000, true) $$,
  'a duplicate submission keeps the first result'
);
select is(
  (select count(*) from public.daily_bug_results where user_id = '88888888-8888-4888-8888-888888888881'),
  1::bigint,
  'only one result row per learner per day'
);
select results_eq(
  $$ select result_solved, top_percent from public.submit_daily_bug_result('88888888-8888-4888-8888-888888888883', '2026-12-18', 18, 'hallucination', 'sth_a', false, null) $$,
  $$ values (false, null::integer) $$,
  'a miss has no percentile'
);
select is(public.daily_bug_top_percent('2026-12-18', 9000), 100, 'misses do not count toward the percentile');
select results_eq(
  $$ select top_percent, already_submitted from public.submit_daily_bug_result('88888888-8888-4888-8888-888888888881', '2026-12-19', 19, 'hallucination', 'sth_b', true, 20000) $$,
  $$ values (100, false) $$,
  'the next day is a new result with its own ranking'
);
select throws_ok(
  $$ select * from public.submit_daily_bug_result('88888888-8888-4888-8888-888888888884', '2026-12-19', 19, 'hallucination', 'sth_b', true, null) $$,
  '22023'
);

select * from finish();
rollback;
