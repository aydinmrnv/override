-- An authenticated learner reads only their own rows, and cannot write
-- progress tables directly (writes go through Edge Functions).
begin;
create extension if not exists pgtap with schema extensions;
select plan(31);

-- Two learners. The auth trigger creates their profiles and streaks.
insert into auth.users (id, aud, role, email) values
  ('11111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated', 'a@example.test'),
  ('22222222-2222-4222-8222-222222222222', 'authenticated', 'authenticated', 'b@example.test');

insert into public.daily_bugs (date, item_id) values ('2026-12-03', 'db_u01_0001');

-- One row per learner in every user table (as the table owner, bypassing RLS).
insert into public.lesson_progress (user_id, lesson_id, xp)
select id, 'u01-l01', 10 from auth.users where email like '%@example.test';
insert into public.unit_progress (user_id, unit_id)
select id, 'u01' from auth.users where email like '%@example.test';
insert into public.exercise_attempts (user_id, exercise_id, type, correct)
select id, 'po_u01_0001', 'predictOutput', true from auth.users where email like '%@example.test';
insert into public.seen_items (user_id, item_id)
select id, 'stb_u01_0001' from auth.users where email like '%@example.test';
insert into public.xp_events (user_id, amount, reason)
select id, 10, 'lesson' from auth.users where email like '%@example.test';
insert into public.spark_ledger (user_id, delta, reason)
select id, 10, 'daily_grant' from auth.users where email like '%@example.test';
insert into public.purchases (user_id, product_id, transaction_id, type, status, environment, revenuecat_event_id)
select id, 'lifetime', 'tx_' || id, 'lifetime', 'active', 'sandbox', 'evt_' || id
from auth.users where email like '%@example.test';
insert into public.ai_calls (user_id, tier, use_case, provider, model, success)
select id, 'free', 'prompt_duel', 'anthropic', 'haiku', true from auth.users where email like '%@example.test';
insert into public.daily_bug_results (user_id, date, solved, time_ms)
select id, '2026-12-03', true, 30000 from auth.users where email like '%@example.test';
insert into public.referrals (inviter_id, invitee_id) values
  ('22222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111');
insert into public.content_packs (unit_id, version, path, checksum, item_count)
values ('u01', 1, 'packs/u01/v1.json.gz', 'sha256:abc', 40);

-- Act as learner A.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}',
  true
);

select is((select count(*) from public.profiles), 1::bigint, 'profiles: sees only own row');
select is((select id from public.profiles), '11111111-1111-4111-8111-111111111111'::uuid, 'profiles: the row is their own');
select is((select count(*) from public.lesson_progress), 1::bigint, 'lesson_progress: own row only');
select is((select count(*) from public.unit_progress), 1::bigint, 'unit_progress: own row only');
select is((select count(*) from public.exercise_attempts), 1::bigint, 'exercise_attempts: own row only');
select is((select count(*) from public.seen_items), 1::bigint, 'seen_items: own row only');
select is((select count(*) from public.streaks), 1::bigint, 'streaks: own row only');
select is((select count(*) from public.xp_events), 1::bigint, 'xp_events: own row only');
select is((select count(*) from public.spark_ledger), 1::bigint, 'spark_ledger: own row only');
select is((select count(*) from public.purchases), 1::bigint, 'purchases: own row only');
select is((select count(*) from public.entitlements), 1::bigint, 'entitlements: own row only');
select is((select count(*) from public.ai_calls), 1::bigint, 'ai_calls: own row only');
select is((select count(*) from public.daily_bug_results), 1::bigint, 'daily_bug_results: own row only');
select is((select count(*) from public.referrals), 1::bigint, 'referrals: sees the referral they are part of');
select is((select count(*) from public.daily_bugs), 0::bigint, 'daily_bugs: not readable directly');
select is((select count(*) from public.content_packs), 0::bigint, 'content_packs: not readable directly');

select is(
  (select count(*) from public.spark_ledger where user_id = '22222222-2222-4222-8222-222222222222'),
  0::bigint,
  'cannot read another learner''s ledger even when filtering by their id'
);

-- No direct writes to progress tables.
select throws_ok(
  $$ insert into public.lesson_progress (user_id, lesson_id) values ('11111111-1111-4111-8111-111111111111', 'u01-l02') $$,
  '42501', null, 'lesson_progress: direct insert is denied'
);
select throws_ok(
  $$ insert into public.xp_events (user_id, amount, reason) values ('11111111-1111-4111-8111-111111111111', 1000, 'cheat') $$,
  '42501', null, 'xp_events: direct insert is denied'
);
select throws_ok(
  $$ update public.streaks set current = 365 $$,
  '42501', null, 'streaks: direct update is denied'
);
select throws_ok(
  $$ insert into public.purchases (user_id, product_id, transaction_id, type, status, environment, revenuecat_event_id)
     values ('11111111-1111-4111-8111-111111111111', 'lifetime', 'fake', 'lifetime', 'active', 'production', 'fake') $$,
  '42501', null, 'purchases: direct insert is denied'
);
select throws_ok(
  $$ update public.profiles set display_name = 'x' where id = '22222222-2222-4222-8222-222222222222' $$,
  '42501', null, 'profiles: cannot update another learner'
);
select throws_ok(
  $$ delete from public.exercise_attempts $$,
  '42501', null, 'exercise_attempts: direct delete is denied'
);
select throws_ok(
  $$ insert into public.daily_bug_results (user_id, date, solved, time_ms) values ('11111111-1111-4111-8111-111111111111', '2026-12-03', true, 1) $$,
  '42501', null, 'daily_bug_results: direct insert is denied'
);
select throws_ok(
  $$ insert into public.ai_calls (user_id, tier, use_case, provider, model, success) values ('11111111-1111-4111-8111-111111111111', 'paid', 'x', 'x', 'x', true) $$,
  '42501', null, 'ai_calls: direct insert is denied'
);
select throws_ok(
  $$ select public.spark_balance('22222222-2222-4222-8222-222222222222') $$,
  '42501', null, 'spark_balance(): not callable by learners'
);
select throws_ok(
  $$ select public.xp_total('22222222-2222-4222-8222-222222222222') $$,
  '42501', null, 'xp_total(): not callable by learners'
);

-- Act as learner B: the mirror image.
select set_config(
  'request.jwt.claims',
  '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}',
  true
);
select is((select id from public.profiles), '22222222-2222-4222-8222-222222222222'::uuid, 'learner B sees only their profile');
select is(
  (select count(*) from public.lesson_progress where user_id = '11111111-1111-4111-8111-111111111111'),
  0::bigint,
  'learner B cannot read learner A''s progress'
);

-- Signed-out clients (anon) cannot read anything.
reset role;
set local role anon;
select throws_ok($$ select * from public.profiles $$, '42501', null, 'anon cannot read profiles');
select throws_ok($$ select * from public.spark_ledger $$, '42501', null, 'anon cannot read spark_ledger');

reset role;
select * from finish();
rollback;
