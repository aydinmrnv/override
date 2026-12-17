-- Spark grants, bonuses, spending, and append-only rules (issue #68, docs/08-monetization.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(28);

insert into auth.users (id, aud, role, email) values
  ('55555555-5555-4555-8555-555555555555', 'authenticated', 'authenticated', 'free@example.test'),
  ('66666666-6666-4666-8666-666666666666', 'authenticated', 'authenticated', 'paid@example.test');

set local role service_role;

-- Free daily allowance: 10 a day, topped up, never past 10.
select results_eq(
  $$ select granted, already_claimed, balance from public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', false, '2026-12-17', '2026-12') $$,
  $$ values (10, false, 10) $$,
  'first daily claim grants 10'
);
select results_eq(
  $$ select granted, already_claimed, balance from public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', false, '2026-12-17', '2026-12') $$,
  $$ values (0, true, 10) $$,
  'second claim on the same day grants nothing'
);
select is(public.spend_sparks('55555555-5555-4555-8555-555555555555', 3, 'spend_prompt_duel', 'duel-1'), 7, 'spend returns the new balance');
select results_eq(
  $$ select granted, already_claimed from public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', false, '2026-12-17', '2026-12') $$,
  $$ values (0, true) $$,
  'spending and claiming again the same day does not top up twice'
);
select results_eq(
  $$ select granted, balance from public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', false, '2026-12-18', '2026-12') $$,
  $$ values (3, 10) $$,
  'next day tops the allowance back up to 10 (no accumulation)'
);
select results_eq(
  $$ select granted, balance from public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', false, '2026-12-19', '2026-12') $$,
  $$ values (0, 10) $$,
  'an unused allowance does not grow past 10'
);

-- Bonuses are kept Sparks: once per event, never capped, spent after allowance.
select is(public.grant_spark_bonus('55555555-5555-4555-8555-555555555555', 'streak_bonus', 'streak-7', 20), true, 'streak bonus is granted');
select is(public.grant_spark_bonus('55555555-5555-4555-8555-555555555555', 'streak_bonus', 'streak-7', 20), false, 'the same milestone is granted once');
select is(public.grant_spark_bonus('55555555-5555-4555-8555-555555555555', 'unit_complete', 'unit-1', 10), true, 'unit completion bonus is granted');
select is(public.spark_balance('55555555-5555-4555-8555-555555555555'), 40, 'balance includes bonuses');
select is(public.spark_allowance_remaining('55555555-5555-4555-8555-555555555555'), 10, 'bonuses do not count as allowance');
select is(public.spend_sparks('55555555-5555-4555-8555-555555555555', 12, 'spend_build', 'build-1'), 28, 'spend 12');
select is(public.spark_allowance_remaining('55555555-5555-4555-8555-555555555555'), 0, 'allowance Sparks are spent first');
select results_eq(
  $$ select granted, balance from public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', false, '2026-12-20', '2026-12') $$,
  $$ values (10, 38) $$,
  'daily top-up ignores kept Sparks'
);
select throws_ok(
  $$ select public.grant_spark_bonus('55555555-5555-4555-8555-555555555555', 'purchase', 'x', 100) $$,
  '22023', 'invalid bonus', 'bonus function cannot credit purchases'
);

-- Spending never goes below zero.
select throws_ok(
  $$ select public.spend_sparks('55555555-5555-4555-8555-555555555555', 39, 'spend_build', 'build-2') $$,
  'P0001', 'OUT_OF_SPARKS', 'cannot spend more than the balance'
);
select throws_ok(
  $$ select public.spend_sparks('55555555-5555-4555-8555-555555555555', 1, 'daily_grant', 'x') $$,
  '22023', 'invalid spend', 'spend needs a spend reason'
);

-- Paid monthly allowance: 1,500 a month, at most one month rolls over (cap 3,000).
select results_eq(
  $$ select reason::text, granted from public.claim_spark_allowance('66666666-6666-4666-8666-666666666666', true, '2026-12-17', '2026-12') $$,
  $$ values ('monthly_grant', 1500) $$,
  'paid learners get 1,500 a month'
);
select results_eq(
  $$ select granted, already_claimed from public.claim_spark_allowance('66666666-6666-4666-8666-666666666666', true, '2026-12-28', '2026-12') $$,
  $$ values (0, true) $$,
  'one monthly grant per month'
);
select is(public.spend_sparks('66666666-6666-4666-8666-666666666666', 100, 'spend_build', 'b'), 1400, 'paid spend');
select results_eq(
  $$ select granted, balance from public.claim_spark_allowance('66666666-6666-4666-8666-666666666666', true, '2027-01-01', '2027-01') $$,
  $$ values (1500, 2900) $$,
  'unused Sparks roll over into the next month'
);
select results_eq(
  $$ select granted, balance from public.claim_spark_allowance('66666666-6666-4666-8666-666666666666', true, '2027-02-01', '2027-02') $$,
  $$ values (100, 3000) $$,
  'rollover is capped at one extra month (3,000 allowance)'
);
select throws_ok(
  $$ select public.claim_spark_allowance('66666666-6666-4666-8666-666666666666', true, '17/12/2026', '2026-12') $$,
  '22023', 'invalid period', 'periods must be ISO dates'
);

-- Append-only: no UPDATE or DELETE, even for the service role.
select throws_ok(
  $$ delete from public.spark_ledger where user_id = '55555555-5555-4555-8555-555555555555' $$,
  '42501', 'spark_ledger is append-only', 'service role cannot delete ledger rows'
);
select throws_ok(
  $$ update public.spark_ledger set delta = 5 where user_id = '55555555-5555-4555-8555-555555555555' $$,
  '42501', 'spark_ledger is append-only', 'service role cannot update ledger rows'
);

-- Learners cannot call the grant or spend functions.
reset role;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"55555555-5555-4555-8555-555555555555","role":"authenticated"}', true);
select throws_ok(
  $$ select public.claim_spark_allowance('55555555-5555-4555-8555-555555555555', true, '2026-12-21', '2026-12') $$,
  '42501', null, 'learners cannot claim directly'
);
select is((select count(*) from public.spark_allowance_claims), 4::bigint, 'learners read their own claims');

-- Account deletion still removes the ledger (cascade).
reset role;
delete from auth.users where id = '55555555-5555-4555-8555-555555555555';
select is(
  (select count(*) from public.spark_ledger where user_id = '55555555-5555-4555-8555-555555555555'),
  0::bigint,
  'deleting the account removes its ledger rows'
);

select * from finish();
rollback;
