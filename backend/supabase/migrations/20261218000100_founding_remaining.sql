-- Founding lifetime spots (issue #87). Source of truth: docs/08-monetization.md (Plans),
-- docs/13-backend-api.md (GET /founding-remaining).
--
-- 500 spots. A spot is taken by a production founding lifetime purchase that has not been
-- refunded, whoever owns it now (a deleted account keeps its anonymized purchase, so the
-- spot stays taken). Sandbox purchases never count. Never below 0.

create function public.founding_spots_remaining()
returns integer
language sql
stable
set search_path = ''
as $$
  select greatest(500 - count(*), 0)::integer
  from public.purchases
  where product_id = 'one.nullstack.learn.pro.lifetime.founding'
    and environment = 'production'
    and status <> 'refunded';
$$;

revoke execute on function public.founding_spots_remaining() from public, anon, authenticated;
grant execute on function public.founding_spots_remaining() to service_role;
