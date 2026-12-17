-- AI gate: per-user rate limits, per-user daily cap, tier daily spend caps, spend alerts (issue #69).
-- Source of truth: docs/06-ai-system.md (Sparks gate), docs/13-backend-api.md (rate limits),
-- docs/17-operations.md (AI spend alert).
--
-- Gate order for every live AI request (one learner action, which may make more than one call):
--   1. Spark balance covers the cost             else OUT_OF_SPARKS
--   2. At most 5 admitted requests in a minute   else RATE_LIMITED
--   3. At most 30 admitted requests in an hour   else RATE_LIMITED
--   4. Per-user daily cap (free 20, paid 200)    else DAILY_CAP_REACHED (the app uses the fallback)
--   5. Tier spend today is under the tier cap    else DAILY_CAP_REACHED (the app uses the fallback)
-- Then the AI call runs and Sparks are spent only on success.
-- Days are UTC days, so the per-user cap and the tier caps reset at the same moment.

-- ---------------------------------------------------------------------------
-- Admitted requests (what the rate limits count)
-- ---------------------------------------------------------------------------

-- ai_calls has one row per provider attempt (retries and fallbacks included), so it
-- cannot count learner requests. Admitted requests count even when the call later fails,
-- so failing on purpose cannot get around the limits.
create table public.ai_requests (
  id uuid primary key default gen_random_uuid(),
  -- Kept after account deletion like ai_calls; the rows hold no learner text.
  user_id uuid references auth.users (id) on delete set null,
  tier text not null check (tier in ('free', 'paid')),
  use_case text not null,
  created_at timestamptz not null default now()
);
create index ai_requests_user_created_idx on public.ai_requests (user_id, created_at);

alter table public.ai_requests enable row level security;
-- No policies: only the service role (which bypasses RLS) reads or writes this table.

-- ---------------------------------------------------------------------------
-- Spend alerts sent (one per tier per UTC day)
-- ---------------------------------------------------------------------------

create table public.ai_spend_alerts (
  tier text not null check (tier in ('free', 'paid')),
  day date not null,
  spend_usd numeric(10, 6) not null check (spend_usd >= 0),
  cap_usd numeric(10, 6) not null check (cap_usd > 0),
  created_at timestamptz not null default now(),
  primary key (tier, day)
);

alter table public.ai_spend_alerts enable row level security;

-- ---------------------------------------------------------------------------
-- Functions (service role only)
-- ---------------------------------------------------------------------------

create function public.ai_utc_day_start()
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select date_trunc('day', now() at time zone 'utc') at time zone 'utc';
$$;

create function public.ai_tier_spend_today(p_tier text)
returns numeric
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(c.cost_usd), 0)
  from public.ai_calls c
  where c.tier = p_tier
    and c.created_at >= public.ai_utc_day_start();
$$;

create function public.ai_gate_admit(
  p_user_id uuid,
  p_tier text,
  p_use_case text,
  p_cost integer,
  p_minute_limit integer,
  p_hour_limit integer,
  p_day_limit integer,
  p_tier_cap_usd numeric
)
returns table (outcome text, balance integer, tier_spend_usd numeric)
language plpgsql
set search_path = ''
as $$
declare
  v_balance integer;
  v_spend numeric;
begin
  if p_tier not in ('free', 'paid') or p_cost < 0 or p_minute_limit < 1 or p_hour_limit < 1
     or p_day_limit < 1 or p_tier_cap_usd <= 0 or coalesce(p_use_case, '') = '' then
    raise exception 'invalid gate request' using errcode = '22023';
  end if;
  -- Same lock as spend_sparks, so concurrent requests from one learner are admitted in turn.
  perform pg_advisory_xact_lock(hashtextextended('sparks:' || p_user_id::text, 0));

  v_balance := public.spark_balance(p_user_id);
  v_spend := public.ai_tier_spend_today(p_tier);

  if v_balance < p_cost then
    return query select 'out_of_sparks'::text, v_balance, v_spend;
    return;
  end if;
  if (select count(*) from public.ai_requests r
      where r.user_id = p_user_id and r.created_at > now() - interval '1 minute') >= p_minute_limit then
    return query select 'rate_limited_minute'::text, v_balance, v_spend;
    return;
  end if;
  if (select count(*) from public.ai_requests r
      where r.user_id = p_user_id and r.created_at > now() - interval '1 hour') >= p_hour_limit then
    return query select 'rate_limited_hour'::text, v_balance, v_spend;
    return;
  end if;
  if (select count(*) from public.ai_requests r
      where r.user_id = p_user_id and r.created_at >= public.ai_utc_day_start()) >= p_day_limit then
    return query select 'user_daily_cap'::text, v_balance, v_spend;
    return;
  end if;
  if v_spend >= p_tier_cap_usd then
    return query select 'tier_daily_cap'::text, v_balance, v_spend;
    return;
  end if;

  insert into public.ai_requests (user_id, tier, use_case) values (p_user_id, p_tier, p_use_case);
  return query select 'admitted'::text, v_balance, v_spend;
end;
$$;

-- Returns alert = true exactly once per tier per UTC day, the first time spend reaches
-- p_ratio of the cap. The caller sends the email.
create function public.ai_spend_alert_claim(p_tier text, p_cap_usd numeric, p_ratio numeric)
returns table (alert boolean, spend_usd numeric)
language plpgsql
set search_path = ''
as $$
declare
  v_spend numeric;
  v_inserted integer;
begin
  if p_tier not in ('free', 'paid') or p_cap_usd <= 0 or p_ratio <= 0 or p_ratio > 1 then
    raise exception 'invalid alert request' using errcode = '22023';
  end if;
  v_spend := public.ai_tier_spend_today(p_tier);
  if v_spend < p_cap_usd * p_ratio then
    return query select false, v_spend;
    return;
  end if;
  insert into public.ai_spend_alerts (tier, day, spend_usd, cap_usd)
  values (p_tier, (now() at time zone 'utc')::date, v_spend, p_cap_usd)
  on conflict (tier, day) do nothing;
  get diagnostics v_inserted = row_count;
  return query select v_inserted > 0, v_spend;
end;
$$;

revoke execute on function public.ai_utc_day_start() from public, anon, authenticated;
revoke execute on function public.ai_tier_spend_today(text) from public, anon, authenticated;
revoke execute on function public.ai_gate_admit(uuid, text, text, integer, integer, integer, integer, numeric)
  from public, anon, authenticated;
revoke execute on function public.ai_spend_alert_claim(text, numeric, numeric) from public, anon, authenticated;
grant execute on function public.ai_utc_day_start() to service_role;
grant execute on function public.ai_tier_spend_today(text) to service_role;
grant execute on function public.ai_gate_admit(uuid, text, text, integer, integer, integer, integer, numeric)
  to service_role;
grant execute on function public.ai_spend_alert_claim(text, numeric, numeric) to service_role;
