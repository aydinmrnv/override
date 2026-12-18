-- Founding spots (issue #87): production, unrefunded founding purchases only; never below 0.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

select is(public.founding_spots_remaining(), 500, 'all 500 spots are open at first');

insert into public.purchases (product_id, transaction_id, type, status, environment, revenuecat_event_id) values
  ('one.nullstack.learn.pro.lifetime.founding', 'f1', 'lifetime', 'active', 'production', 'ef1'),
  ('one.nullstack.learn.pro.lifetime.founding', 'f2', 'lifetime', 'active', 'production', 'ef2'),
  ('one.nullstack.learn.pro.lifetime.founding', 'f3', 'lifetime', 'refunded', 'production', 'ef3'),
  ('one.nullstack.learn.pro.lifetime.founding', 'f4', 'lifetime', 'active', 'sandbox', 'ef4'),
  ('one.nullstack.learn.pro.lifetime', 'f5', 'lifetime', 'active', 'production', 'ef5');
select is(public.founding_spots_remaining(), 498, 'refunds, sandbox, and standard lifetime do not take a spot');

update public.purchases set status = 'refunded' where transaction_id = 'f2';
select is(public.founding_spots_remaining(), 499, 'a refund frees the spot');

insert into public.purchases (product_id, transaction_id, type, status, environment, revenuecat_event_id)
select 'one.nullstack.learn.pro.lifetime.founding', 'bulk' || g, 'lifetime', 'active', 'production', 'eb' || g
from generate_series(1, 600) g;
select is(public.founding_spots_remaining(), 0, 'the count never goes below 0');

select ok(
  not has_function_privilege('anon', 'public.founding_spots_remaining()', 'execute'),
  'anon cannot call it directly (the Edge Function serves it)'
);

select * from finish();
rollback;
