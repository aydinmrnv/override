-- The Spark ledger is append-only. Learners cannot insert, update, or delete.
-- Only the service role (Edge Functions) inserts. Nobody updates.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

insert into auth.users (id, aud, role, email) values
  ('33333333-3333-4333-8333-333333333333', 'authenticated', 'authenticated', 'c@example.test'),
  ('44444444-4444-4444-8444-444444444444', 'authenticated', 'authenticated', 'd@example.test');

select has_type('public', 'spark_reason', 'spark_reason enum exists');
select enum_has_labels(
  'public', 'spark_reason',
  array[
    'daily_grant', 'monthly_grant', 'purchase', 'referral_inviter', 'referral_invitee',
    'streak_bonus', 'unit_complete', 'spend_pool', 'spend_prompt_duel', 'spend_teach_back',
    'spend_explain_bug', 'spend_build', 'refund', 'admin_adjust'
  ],
  'spark_reason has exactly the documented values'
);

-- Service role (Edge Functions) can append.
set local role service_role;
insert into public.spark_ledger (user_id, delta, reason, ref_id) values
  ('33333333-3333-4333-8333-333333333333', 10, 'daily_grant', '2026-12-03'),
  ('33333333-3333-4333-8333-333333333333', -1, 'spend_prompt_duel', 'goal_counter_reset'),
  ('33333333-3333-4333-8333-333333333333', -3, 'spend_build', 'bc_signup_email');

select is(public.spark_balance('33333333-3333-4333-8333-333333333333'), 6, 'balance is sum(delta)');
select is(public.spark_balance('44444444-4444-4444-8444-444444444444'), 0, 'new learner balance is 0');

select throws_ok(
  $$ update public.spark_ledger set delta = 1000 $$,
  '42501', 'spark_ledger is append-only', 'service role cannot update ledger rows'
);
select throws_ok(
  $$ insert into public.spark_ledger (user_id, delta, reason) values ('33333333-3333-4333-8333-333333333333', 0, 'admin_adjust') $$,
  '23514', null, 'zero-delta entries are rejected'
);

-- Learner C, authenticated.
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}',
  true
);

select is((select count(*) from public.spark_ledger), 3::bigint, 'learner can read their own ledger');
select throws_ok(
  $$ insert into public.spark_ledger (user_id, delta, reason) values ('33333333-3333-4333-8333-333333333333', 1000, 'purchase') $$,
  '42501', null, 'learner cannot insert into spark_ledger'
);
select throws_ok(
  $$ update public.spark_ledger set delta = 1000 where user_id = '33333333-3333-4333-8333-333333333333' $$,
  '42501', null, 'learner cannot update spark_ledger'
);
select throws_ok(
  $$ delete from public.spark_ledger where reason in ('spend_prompt_duel', 'spend_build') $$,
  '42501', null, 'learner cannot delete from spark_ledger'
);

reset role;
select is(public.spark_balance('33333333-3333-4333-8333-333333333333'), 6, 'balance is unchanged after denied writes');

-- Account deletion still removes ledger rows (cascade from auth.users).
delete from auth.users where id = '33333333-3333-4333-8333-333333333333';
select is(
  (select count(*) from public.spark_ledger where user_id = '33333333-3333-4333-8333-333333333333'),
  0::bigint,
  'deleting the account removes its ledger rows'
);
select is(
  (select count(*) from public.profiles where id = '33333333-3333-4333-8333-333333333333'),
  0::bigint,
  'deleting the account removes its profile'
);

select * from finish();
rollback;
