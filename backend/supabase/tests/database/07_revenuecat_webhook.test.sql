-- RevenueCat webhook (issue #35): idempotency, subscription state, Spark packs, refunds.
begin;
create extension if not exists pgtap with schema extensions;
select plan(29);

insert into auth.users (id, aud, role) values
  ('77777777-7777-4777-8777-777777777771', 'authenticated', 'authenticated'),
  ('77777777-7777-4777-8777-777777777772', 'authenticated', 'authenticated');

-- Shorthand: (event id, type, user, product id, kind, sparks, tx, original tx, expires, cancel reason)
create function pg_temp.ev(
  p_id text, p_type text, p_user uuid, p_product text, p_kind text, p_sparks integer,
  p_tx text, p_otx text, p_expires timestamptz, p_cancel text default null, p_from text[] default null
) returns text language sql as $$
  select public.apply_revenuecat_event(
    p_id, p_type, p_user, coalesce(p_user::text, 'anon-rc-id'), p_product, p_kind, p_sparks,
    p_tx, p_otx, p_expires, 'sandbox', p_cancel, p_from)
$$;

-- --- Subscription lifecycle -------------------------------------------------

select is(
  pg_temp.ev('e1', 'INITIAL_PURCHASE', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's1', 's1', now() + interval '14 days'),
  'applied', 'initial purchase is applied'
);
select is(
  (select plan from public.entitlements where user_id = '77777777-7777-4777-8777-777777777771'),
  'subscription', 'initial purchase entitles'
);
select is(
  pg_temp.ev('e1', 'INITIAL_PURCHASE', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's1', 's1', now() + interval '14 days'),
  'duplicate', 'a retried event id is a duplicate'
);
select is((select count(*) from public.purchases where original_transaction_id = 's1'), 1::bigint,
  'a duplicate adds no purchase row');

select is(
  pg_temp.ev('e2', 'RENEWAL', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's2', 's1', now() + interval '1 year'),
  'applied', 'renewal is applied'
);
select ok(
  (select expires_at > now() + interval '300 days' from public.entitlements
   where user_id = '77777777-7777-4777-8777-777777777771'),
  'renewal moves the entitlement expiry forward'
);

select is(
  pg_temp.ev('e3', 'CANCELLATION', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's2', 's1', now() + interval '1 year', 'UNSUBSCRIBE'),
  'applied', 'cancellation (auto-renew off) is applied'
);
select is(
  (select is_paid from public.entitlements where user_id = '77777777-7777-4777-8777-777777777771'),
  true, 'cancelled subscription stays paid until it expires'
);

select is(
  pg_temp.ev('e4', 'UNCANCELLATION', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's2', 's1', now() + interval '1 year'),
  'applied', 'uncancellation is applied'
);
select is((select status from public.purchases where transaction_id = 's2'), 'active',
  'uncancellation makes the subscription active again');

select is(
  pg_temp.ev('e5', 'BILLING_ISSUE', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's2', 's1', now() + interval '1 year'),
  'applied', 'billing issue is applied'
);
select is(
  (select is_paid from public.entitlements where user_id = '77777777-7777-4777-8777-777777777771'),
  true, 'billing issue keeps access during the grace period'
);

select is(
  pg_temp.ev('e6', 'EXPIRATION', '77777777-7777-4777-8777-777777777771', 'one.nullstack.learn.pro.annual',
    'subscription', null, 's2', 's1', now() + interval '1 year'),
  'applied', 'expiration is applied'
);
select is(
  (select is_paid from public.entitlements where user_id = '77777777-7777-4777-8777-777777777771'),
  false, 'expiration removes access'
);

-- --- Lifetime and refunds ----------------------------------------------------

select pg_temp.ev('e7', 'NON_RENEWING_PURCHASE', '77777777-7777-4777-8777-777777777771',
  'one.nullstack.learn.pro.lifetime.founding', 'lifetime', null, 'l1', 'l1', null);
select is(
  (select plan from public.entitlements where user_id = '77777777-7777-4777-8777-777777777771'),
  'lifetime', 'founding lifetime entitles'
);
select pg_temp.ev('e8', 'CANCELLATION', '77777777-7777-4777-8777-777777777771',
  'one.nullstack.learn.pro.lifetime.founding', 'lifetime', null, 'l1', 'l1', null, 'CUSTOMER_SUPPORT');
select is(
  (select is_paid from public.entitlements where user_id = '77777777-7777-4777-8777-777777777771'),
  false, 'a refunded lifetime does not entitle'
);

-- --- Spark packs ---------------------------------------------------------------

select pg_temp.ev('e9', 'NON_RENEWING_PURCHASE', '77777777-7777-4777-8777-777777777772',
  'one.nullstack.learn.sparks.500', 'consumable', 500, 'c1', 'c1', null);
select is(public.spark_balance('77777777-7777-4777-8777-777777777772'), 500, 'a Spark pack is credited');
select is(
  pg_temp.ev('e10', 'NON_RENEWING_PURCHASE', '77777777-7777-4777-8777-777777777772',
    'one.nullstack.learn.sparks.500', 'consumable', 500, 'c1', 'c1', null),
  'applied', 'a second event for the same transaction is accepted'
);
select is(public.spark_balance('77777777-7777-4777-8777-777777777772'), 500,
  'the same transaction is never credited twice');

select public.spend_sparks('77777777-7777-4777-8777-777777777772', 100, 'spend_prompt_duel', 'x');
select pg_temp.ev('e11', 'CANCELLATION', '77777777-7777-4777-8777-777777777772',
  'one.nullstack.learn.sparks.500', 'consumable', 500, 'c1', 'c1', null, 'CUSTOMER_SUPPORT');
select is(public.spark_balance('77777777-7777-4777-8777-777777777772'), -100,
  'a refund debits the whole pack, even when some was spent');
select pg_temp.ev('e12', 'CANCELLATION', '77777777-7777-4777-8777-777777777772',
  'one.nullstack.learn.sparks.500', 'consumable', 500, 'c1', 'c1', null, 'CUSTOMER_SUPPORT');
select is(public.spark_balance('77777777-7777-4777-8777-777777777772'), -100, 'a refund is debited once');
select throws_ok(
  $$ select public.spend_sparks('77777777-7777-4777-8777-777777777772', 1, 'spend_prompt_duel', 'y') $$,
  'P0001', 'OUT_OF_SPARKS', 'a negative balance blocks spending'
);
select pg_temp.ev('e13', 'REFUND_REVERSED', '77777777-7777-4777-8777-777777777772',
  'one.nullstack.learn.sparks.500', 'consumable', 500, 'c1', 'c1', null);
select is(public.spark_balance('77777777-7777-4777-8777-777777777772'), 400,
  'a reversed refund gives the pack back once');

-- --- Unmatched purchases and transfers -----------------------------------------

select is(
  pg_temp.ev('e14', 'NON_RENEWING_PURCHASE', null, 'one.nullstack.learn.sparks.150', 'consumable', 150,
    'c2', 'c2', null),
  'unmatched', 'a purchase by an unknown app user id is recorded as unmatched'
);
select is(
  pg_temp.ev('e15', 'TRANSFER', '77777777-7777-4777-8777-777777777772', null, null, null, null, null, null,
    null, array['anon-rc-id']),
  'applied', 'a transfer is applied'
);
select is(public.spark_balance('77777777-7777-4777-8777-777777777772'), 550,
  'a transferred, uncredited pack is credited to the new learner');

-- --- Unknown events and products -----------------------------------------------

select is(
  pg_temp.ev('e16', 'TEST', null, 'x', null, null, 't', 't', null), 'ignored', 'TEST events are recorded only'
);
select is(
  pg_temp.ev('e17', 'INITIAL_PURCHASE', '77777777-7777-4777-8777-777777777771', 'not.ours', null, null,
    'u1', 'u1', now() + interval '1 day'),
  'ignored', 'an unknown product never entitles'
);
select is((select count(*) from public.revenuecat_events where id like 'e%'), 17::bigint,
  'every event is logged once');

select * from finish();
rollback;
