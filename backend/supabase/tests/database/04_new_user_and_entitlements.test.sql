-- A new auth user gets a profile and a streak row. Entitlements are computed
-- from purchases.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, aud, role, is_anonymous) values
  ('55555555-5555-4555-8555-555555555555', 'authenticated', 'authenticated', true);

select is(
  (select count(*) from public.profiles where id = '55555555-5555-4555-8555-555555555555'),
  1::bigint, 'profile row is created for a new user'
);
select is(
  (select timezone from public.profiles where id = '55555555-5555-4555-8555-555555555555'),
  'UTC', 'profile defaults timezone to UTC'
);
select row_eq(
  $$ select current, longest, last_active_date, freezes from public.streaks where user_id = '55555555-5555-4555-8555-555555555555' $$,
  row(0, 0, null::date, 0),
  'streak row starts at zero'
);
select is(public.xp_total('55555555-5555-4555-8555-555555555555'), 0, 'XP total starts at 0');

select row_eq(
  $$ select is_paid, plan, expires_at from public.entitlements where user_id = '55555555-5555-4555-8555-555555555555' $$,
  row(false, 'free'::text, null::timestamptz),
  'new user is on the free plan'
);

-- Expired subscription: still free.
insert into public.purchases (user_id, product_id, transaction_id, type, expires_at, status, environment, revenuecat_event_id)
values ('55555555-5555-4555-8555-555555555555', 'monthly', 'tx1', 'subscription', now() - interval '1 day', 'active', 'sandbox', 'evt1');
select is(
  (select is_paid from public.entitlements where user_id = '55555555-5555-4555-8555-555555555555'),
  false, 'an expired subscription does not entitle'
);

-- Active subscription.
insert into public.purchases (user_id, product_id, transaction_id, type, expires_at, status, environment, revenuecat_event_id)
values ('55555555-5555-4555-8555-555555555555', 'annual', 'tx2', 'subscription', now() + interval '30 days', 'active', 'sandbox', 'evt2');
select is(
  (select plan from public.entitlements where user_id = '55555555-5555-4555-8555-555555555555'),
  'subscription', 'an active subscription entitles'
);

-- Refunded lifetime does not count; active lifetime wins over a subscription.
insert into public.purchases (user_id, product_id, transaction_id, type, status, environment, revenuecat_event_id)
values ('55555555-5555-4555-8555-555555555555', 'lifetime', 'tx3', 'lifetime', 'refunded', 'sandbox', 'evt3');
select is(
  (select plan from public.entitlements where user_id = '55555555-5555-4555-8555-555555555555'),
  'subscription', 'a refunded lifetime purchase does not entitle'
);
insert into public.purchases (user_id, product_id, transaction_id, type, status, environment, revenuecat_event_id)
values ('55555555-5555-4555-8555-555555555555', 'lifetime', 'tx4', 'lifetime', 'active', 'sandbox', 'evt4');
select row_eq(
  $$ select is_paid, plan, expires_at from public.entitlements where user_id = '55555555-5555-4555-8555-555555555555' $$,
  row(true, 'lifetime'::text, null::timestamptz),
  'lifetime wins and never expires'
);

select is(
  (select public from storage.buckets where id = 'content-packs'),
  true, 'content-packs bucket exists and is public-read'
);

select * from finish();
rollback;
