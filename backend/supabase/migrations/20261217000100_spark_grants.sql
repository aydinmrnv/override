-- Spark ledger: grants, bonuses, spending, and stronger append-only rules (issue #68).
-- Source of truth: docs/08-monetization.md (Sparks), docs/13-backend-api.md (Sparks).
--
-- Buckets. The ledger stays one append-only table; balances are computed.
--   * Allowance Sparks: `daily_grant` (free) and `monthly_grant` (paid). These are capped.
--   * Kept Sparks: everything else that is positive (purchases, bonuses, referrals,
--     refunds, admin adjustments). These never expire.
--   * Spending uses allowance Sparks first, so with B = balance and K = sum of every
--     entry that is neither a grant nor a spend:
--       kept remaining      = least(B, greatest(K, 0))
--       allowance remaining = B - kept remaining
-- Caps (applied by topping up instead of expiring rows, so no row is ever changed):
--   * Free: each local day, allowance is topped up to 10 (it never accumulates past 10).
--   * Paid (subscription or lifetime): each local month, up to 1,500 is added, and allowance
--     is capped at 3,000, so at most one month of unused allowance rolls over.

-- ---------------------------------------------------------------------------
-- No UPDATE or DELETE, except the cascade when an account is deleted
-- ---------------------------------------------------------------------------

create function public.spark_ledger_block_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Security definer so the check can read auth.users whatever role deletes.
  -- An account deletion (DELETE /me) removes auth.users first, then cascades here.
  -- Any other delete, by any role, is refused.
  if exists (select 1 from auth.users where id = old.user_id) then
    raise exception 'spark_ledger is append-only'
      using errcode = 'insufficient_privilege';
  end if;
  return old;
end;
$$;

create trigger spark_ledger_no_delete
  before delete on public.spark_ledger
  for each row execute function public.spark_ledger_block_delete();

revoke execute on function public.spark_ledger_block_delete() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Idempotency: each grant or bonus is recorded once per period or event
-- ---------------------------------------------------------------------------

create unique index spark_ledger_once_idx
  on public.spark_ledger (user_id, reason, ref_id)
  where reason in (
    'daily_grant', 'monthly_grant', 'streak_bonus', 'unit_complete',
    'referral_inviter', 'referral_invitee'
  );

-- A claim marks the period as used even when the top-up was 0 (allowance already full),
-- so spending and claiming again in the same period cannot top up twice.
create table public.spark_allowance_claims (
  user_id uuid not null references auth.users (id) on delete cascade,
  reason public.spark_reason not null check (reason in ('daily_grant', 'monthly_grant')),
  -- 'YYYY-MM-DD' (daily, learner's timezone) or 'YYYY-MM' (monthly).
  period text not null,
  amount integer not null check (amount >= 0),
  claimed_at timestamptz not null default now(),
  primary key (user_id, reason, period)
);

alter table public.spark_allowance_claims enable row level security;
create policy "Read own allowance claims" on public.spark_allowance_claims
  for select to authenticated using ((select auth.uid()) = user_id);
grant select on public.spark_allowance_claims to authenticated;

-- ---------------------------------------------------------------------------
-- Bucket math
-- ---------------------------------------------------------------------------

create function public.spark_allowance_remaining(p_user_id uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  with totals as (
    select
      coalesce(sum(delta), 0) as balance,
      coalesce(sum(delta) filter (
        where reason not in ('daily_grant', 'monthly_grant')
          and reason::text not like 'spend\_%'
      ), 0) as kept
    from public.spark_ledger
    where user_id = p_user_id
  )
  select greatest(balance - least(balance, greatest(kept, 0)), 0)::integer from totals;
$$;

-- ---------------------------------------------------------------------------
-- Claim today's (free) or this month's (paid) allowance
-- ---------------------------------------------------------------------------

create function public.claim_spark_allowance(
  p_user_id uuid,
  p_is_paid boolean,
  p_day text,
  p_month text
)
returns table (reason public.spark_reason, period text, granted integer, already_claimed boolean, balance integer)
language plpgsql
set search_path = ''
as $$
declare
  v_reason public.spark_reason;
  v_period text;
  v_amount integer;
  v_remaining integer;
begin
  if p_day !~ '^\d{4}-\d{2}-\d{2}$' or p_month !~ '^\d{4}-\d{2}$' then
    raise exception 'invalid period' using errcode = '22023';
  end if;

  -- One claim at a time per learner.
  perform pg_advisory_xact_lock(hashtextextended('sparks:' || p_user_id::text, 0));

  if p_is_paid then
    v_reason := 'monthly_grant';
    v_period := p_month;
  else
    v_reason := 'daily_grant';
    v_period := p_day;
  end if;

  if exists (
    select 1 from public.spark_allowance_claims c
    where c.user_id = p_user_id and c.reason = v_reason and c.period = v_period
  ) then
    return query select v_reason, v_period, 0, true, public.spark_balance(p_user_id);
    return;
  end if;

  v_remaining := public.spark_allowance_remaining(p_user_id);
  if p_is_paid then
    v_amount := greatest(least(1500, 3000 - v_remaining), 0);
  else
    v_amount := greatest(10 - v_remaining, 0);
  end if;

  insert into public.spark_allowance_claims (user_id, reason, period, amount)
  values (p_user_id, v_reason, v_period, v_amount);

  if v_amount > 0 then
    insert into public.spark_ledger (user_id, delta, reason, ref_id)
    values (p_user_id, v_amount, v_reason, v_period);
  end if;

  return query select v_reason, v_period, v_amount, false, public.spark_balance(p_user_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- Bonuses (streak milestones, unit completion, referrals): once per event
-- ---------------------------------------------------------------------------

create function public.grant_spark_bonus(
  p_user_id uuid,
  p_reason public.spark_reason,
  p_ref_id text,
  p_amount integer
)
returns boolean
language plpgsql
set search_path = ''
as $$
declare
  v_rows integer;
begin
  if p_reason not in ('streak_bonus', 'unit_complete', 'referral_inviter', 'referral_invitee')
    or p_amount <= 0 or p_ref_id is null then
    raise exception 'invalid bonus' using errcode = '22023';
  end if;
  insert into public.spark_ledger (user_id, delta, reason, ref_id)
  values (p_user_id, p_amount, p_reason, p_ref_id)
  on conflict (user_id, reason, ref_id)
    where reason in (
      'daily_grant', 'monthly_grant', 'streak_bonus', 'unit_complete',
      'referral_inviter', 'referral_invitee'
    )
  do nothing;
  get diagnostics v_rows = row_count;
  return v_rows > 0;
end;
$$;

-- ---------------------------------------------------------------------------
-- Spend: never below zero (used by the Spark gate)
-- ---------------------------------------------------------------------------

create function public.spend_sparks(
  p_user_id uuid,
  p_amount integer,
  p_reason public.spark_reason,
  p_ref_id text
)
returns integer
language plpgsql
set search_path = ''
as $$
declare
  v_balance integer;
begin
  if p_amount <= 0 or p_reason::text not like 'spend\_%' then
    raise exception 'invalid spend' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('sparks:' || p_user_id::text, 0));
  v_balance := public.spark_balance(p_user_id);
  if v_balance < p_amount then
    raise exception 'OUT_OF_SPARKS' using errcode = 'P0001', detail = v_balance::text;
  end if;
  insert into public.spark_ledger (user_id, delta, reason, ref_id)
  values (p_user_id, -p_amount, p_reason, p_ref_id);
  return v_balance - p_amount;
end;
$$;

revoke execute on function public.spark_allowance_remaining(uuid) from public, anon, authenticated;
revoke execute on function public.claim_spark_allowance(uuid, boolean, text, text) from public, anon, authenticated;
revoke execute on function public.grant_spark_bonus(uuid, public.spark_reason, text, integer) from public, anon, authenticated;
revoke execute on function public.spend_sparks(uuid, integer, public.spark_reason, text) from public, anon, authenticated;
grant execute on function public.spark_allowance_remaining(uuid) to service_role;
grant execute on function public.claim_spark_allowance(uuid, boolean, text, text) to service_role;
grant execute on function public.grant_spark_bonus(uuid, public.spark_reason, text, integer) to service_role;
grant execute on function public.spend_sparks(uuid, integer, public.spark_reason, text) to service_role;
