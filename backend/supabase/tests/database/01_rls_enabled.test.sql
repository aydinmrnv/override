-- RLS must be enabled on every table in the public schema, now and in every
-- later migration. Views must run with the caller's permissions.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

select is(
  (
    select coalesce(array_agg(c.relname::text order by c.relname), '{}')
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
      and not c.relrowsecurity
  ),
  '{}'::text[],
  'RLS is enabled on every table in public'
);

select tables_are(
  'public',
  array[
    'profiles', 'lesson_progress', 'unit_progress', 'exercise_attempts', 'seen_items',
    'streaks', 'xp_events', 'spark_ledger', 'purchases', 'ai_calls', 'daily_bugs',
    'daily_bug_results', 'referrals', 'content_packs', 'spark_allowance_claims',
    'ai_requests', 'ai_spend_alerts', 'revenuecat_events', 'content_retired_items'
  ],
  'All core tables from docs/12-data-models.md exist'
);

select is(
  (
    select coalesce(array_agg(c.relname::text order by c.relname), '{}')
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'v'
      and not coalesce('security_invoker=true' = any(c.reloptions), false)
  ),
  '{}'::text[],
  'Every view in public uses security_invoker'
);

select is(
  (
    select coalesce(array_agg(table_name::text order by table_name), '{}')
    from information_schema.role_table_grants
    where table_schema = 'public' and grantee = 'anon'
  ),
  '{}'::text[],
  'anon has no table privileges in public'
);

select * from finish();
rollback;
