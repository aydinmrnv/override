-- AI gate: Spark balance, rate limits, daily caps, spend alerts (issue #69, docs/06-ai-system.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

insert into auth.users (id, aud, role, email) values
  ('77777777-7777-4777-8777-777777777777', 'authenticated', 'authenticated', 'gate@example.test');

set local role service_role;

-- Gate arguments: user, tier, use case, Spark cost, minute limit, hour limit, day limit, tier cap.
select is(
  (select outcome from public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'prompt_duel', 1, 5, 30, 20, 1000)),
  'out_of_sparks',
  'no Sparks: refused before any limit is counted'
);
select is((select count(*) from public.ai_requests), 0::bigint, 'a refused request is not counted');

select is(
  (select granted from public.claim_spark_allowance('77777777-7777-4777-8777-777777777777', false, '2026-12-17', '2026-12')),
  10,
  'setup: daily allowance'
);
select is(
  (select outcome from public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'prompt_duel', 1, 5, 30, 20, 1000)),
  'admitted',
  'with Sparks the request is admitted'
);
select is((select count(*) from public.ai_requests), 1::bigint, 'an admitted request is counted');
select is(public.spark_balance('77777777-7777-4777-8777-777777777777'), 10, 'admitting charges nothing');

-- Burst: 5 a minute.
select is(
  (select count(*) from (
    select public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'x', 1, 5, 30, 20, 1000)
    from generate_series(1, 4)
  ) admitted),
  4::bigint,
  'setup: four more requests in the same minute'
);
select is(
  (select outcome from public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'x', 1, 5, 30, 20, 1000)),
  'rate_limited_minute',
  'the sixth request in a minute is rate limited'
);

-- Move the requests out of the last minute to test the hour and day limits.
reset role;
update public.ai_requests set created_at = created_at - interval '2 minutes';
set local role service_role;
select is(
  (select outcome from public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'x', 1, 5, 5, 20, 1000)),
  'rate_limited_hour',
  'the hourly limit applies'
);
select is(
  (select outcome from public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'x', 1, 50, 50, 5, 1000)),
  'user_daily_cap',
  'the per-user daily cap applies'
);

-- Tier cap: spend today in ai_calls for that tier.
reset role;
insert into public.ai_calls (user_id, tier, use_case, provider, model, cost_usd, success)
values ('77777777-7777-4777-8777-777777777777', 'free', 'x', 'anthropic', 'm', 0.5, true);
set local role service_role;
select is(
  (select outcome from public.ai_gate_admit(
    '77777777-7777-4777-8777-777777777777', 'free', 'x', 1, 50, 50, 50,
    public.ai_tier_spend_today('free')
  )),
  'tier_daily_cap',
  'spend at the tier cap refuses with tier_daily_cap'
);
select is(
  (select outcome from public.ai_gate_admit(
    '77777777-7777-4777-8777-777777777777', 'paid', 'x', 1, 50, 50, 50,
    public.ai_tier_spend_today('free')
  )),
  'admitted',
  'the other tier has its own cap'
);

-- Spend alert: once per tier per day, at the ratio.
select is(
  (select alert from public.ai_spend_alert_claim('free', public.ai_tier_spend_today('free') * 2, 0.8)),
  false,
  'no alert under 80%'
);
select is(
  (select alert from public.ai_spend_alert_claim('free', public.ai_tier_spend_today('free'), 0.8)),
  true,
  'alert the first time spend passes 80%'
);
select is(
  (select alert from public.ai_spend_alert_claim('free', public.ai_tier_spend_today('free'), 0.8)),
  false,
  'only one alert per tier per day'
);

-- Learners cannot call the gate or read its tables.
reset role;
set local role authenticated;
select throws_ok(
  $$ select public.ai_gate_admit('77777777-7777-4777-8777-777777777777', 'free', 'x', 0, 50, 50, 50, 1000) $$,
  '42501', null, 'learners cannot call the gate'
);
select throws_ok(
  $$ select public.ai_spend_alert_claim('free', 1, 0.8) $$,
  '42501', null, 'learners cannot claim alerts'
);

select * from finish();
rollback;
