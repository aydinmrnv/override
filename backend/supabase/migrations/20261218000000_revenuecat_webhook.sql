-- RevenueCat webhook (issue #35): purchases, subscription state, Spark pack crediting.
-- Source of truth: docs/13-backend-api.md (Purchases), docs/08-monetization.md (Ledger).
--
-- POST /revenuecat/webhook validates the event and calls apply_revenuecat_event, which
-- does everything for one event in one transaction:
--   * Idempotent by event id: a retried event (RevenueCat reuses the id) changes nothing.
--   * Idempotent by transaction id: one purchases row per store transaction, and a Spark
--     pack is credited at most once per transaction (unique ledger index below), so a
--     pack can never be delivered twice, even by two different events.
--   * The app never credits Sparks; only this function does.

-- ---------------------------------------------------------------------------
-- Purchases: one row per store transaction
-- ---------------------------------------------------------------------------

-- The RevenueCat app user id the purchase was made under. Normally the Supabase user id
-- (the app logs in with it); kept so a TRANSFER or an unmatched purchase can be moved
-- to the right learner later.
alter table public.purchases add column revenuecat_app_user_id text;
-- Spark pack size for consumables, so a refund debits exactly what was credited.
alter table public.purchases add column sparks integer check (sparks is null or sparks > 0);

-- revenuecat_event_id now holds the latest event that touched the row. One event can touch
-- several rows (a cancellation covers every period of a subscription), so it is no longer
-- unique; event idempotency lives in revenuecat_events.
alter table public.purchases drop constraint purchases_revenuecat_event_id_key;
create unique index purchases_transaction_unique_idx on public.purchases (transaction_id);
create index purchases_original_transaction_idx on public.purchases (original_transaction_id);
create index purchases_app_user_idx on public.purchases (revenuecat_app_user_id);

-- ---------------------------------------------------------------------------
-- Event log (idempotency by event id, and an audit trail)
-- ---------------------------------------------------------------------------

-- Only the fields the backend uses; no prices or subscriber attributes.
create table public.revenuecat_events (
  id text primary key,
  type text not null,
  app_user_id text,
  user_id uuid references auth.users (id) on delete set null,
  product_id text,
  transaction_id text,
  environment text,
  outcome text not null check (outcome in ('applied', 'ignored', 'unmatched')),
  received_at timestamptz not null default now()
);
create index revenuecat_events_user_idx on public.revenuecat_events (user_id);

-- No client policies: only the service role (the webhook) reads or writes it.
alter table public.revenuecat_events enable row level security;

-- ---------------------------------------------------------------------------
-- Spark packs: one credit and at most one refund per store transaction
-- ---------------------------------------------------------------------------

-- Across all learners: a transaction id belongs to one purchase only.
create unique index spark_ledger_store_once_idx
  on public.spark_ledger (reason, ref_id)
  where reason in ('purchase', 'refund');

-- ---------------------------------------------------------------------------
-- Apply one event
-- ---------------------------------------------------------------------------

-- p_product_kind is 'subscription', 'lifetime', 'consumable', or null (a product this
-- backend does not know: recorded, never entitles). p_sparks is the pack size for
-- consumables. p_user_id is null when the app user id is not a known learner.
create function public.apply_revenuecat_event(
  p_event_id text,
  p_type text,
  p_user_id uuid,
  p_app_user_id text,
  p_product_id text,
  p_product_kind text,
  p_sparks integer,
  p_transaction_id text,
  p_original_transaction_id text,
  p_expires_at timestamptz,
  p_environment text,
  p_cancel_reason text,
  p_transferred_from text[]
)
returns text
language plpgsql
set search_path = ''
as $$
declare
  v_outcome text := 'applied';
  v_row public.purchases%rowtype;
  v_moved record;
  v_refunded boolean;
begin
  if p_event_id is null or p_type is null then
    raise exception 'invalid event' using errcode = '22023';
  end if;
  if p_product_kind is not null and p_product_kind not in ('subscription', 'lifetime', 'consumable') then
    raise exception 'invalid product kind' using errcode = '22023';
  end if;
  if p_product_kind = 'consumable' and coalesce(p_sparks, 0) <= 0 then
    raise exception 'consumable needs a Spark amount' using errcode = '22023';
  end if;

  -- Retries reuse the event id: the first delivery wins, the rest change nothing.
  if exists (select 1 from public.revenuecat_events e where e.id = p_event_id) then
    return 'duplicate';
  end if;
  -- Serialize events for the same subscription or transaction.
  perform pg_advisory_xact_lock(hashtextextended(
    'revenuecat:' || coalesce(p_original_transaction_id, p_transaction_id, p_event_id), 0));

  if p_type in ('INITIAL_PURCHASE', 'RENEWAL', 'NON_RENEWING_PURCHASE', 'UNCANCELLATION',
                'SUBSCRIPTION_EXTENDED', 'REFUND_REVERSED') then
    if p_product_kind is null or p_transaction_id is null then
      v_outcome := 'ignored';
    else
      insert into public.purchases as pu (
        user_id, product_id, transaction_id, original_transaction_id, type, expires_at,
        status, environment, revenuecat_event_id, revenuecat_app_user_id, sparks
      ) values (
        p_user_id, p_product_id, p_transaction_id, p_original_transaction_id, p_product_kind,
        case when p_product_kind = 'subscription' then p_expires_at end,
        'active', p_environment, p_event_id, p_app_user_id,
        case when p_product_kind = 'consumable' then p_sparks end
      )
      on conflict (transaction_id) do update set
        user_id = coalesce(excluded.user_id, pu.user_id),
        -- A later event can only move an expiry forward (events can arrive out of order).
        expires_at = case
          when pu.type = 'subscription' then greatest(pu.expires_at, excluded.expires_at)
          else pu.expires_at
        end,
        -- UNCANCELLATION and REFUND_REVERSED restore access; a repeat purchase event
        -- never revives a refunded row.
        status = case
          when p_type in ('UNCANCELLATION', 'REFUND_REVERSED') then 'active'
          when pu.status = 'refunded' then pu.status
          else 'active'
        end,
        revenuecat_event_id = excluded.revenuecat_event_id,
        revenuecat_app_user_id = coalesce(excluded.revenuecat_app_user_id, pu.revenuecat_app_user_id),
        updated_at = now()
      returning * into v_row;

      if p_type = 'UNCANCELLATION' and p_original_transaction_id is not null then
        update public.purchases set status = 'active', revenuecat_event_id = p_event_id, updated_at = now()
        where original_transaction_id = p_original_transaction_id and status = 'cancelled';
      end if;

      if v_row.type = 'consumable' and v_row.user_id is not null then
        if p_type = 'REFUND_REVERSED' then
          -- Give back what the refund took, once, and only if a refund was debited.
          insert into public.spark_ledger (user_id, delta, reason, ref_id)
          select v_row.user_id, v_row.sparks, 'purchase', 'reversed:' || v_row.transaction_id
          where exists (
            select 1 from public.spark_ledger l
            where l.reason = 'refund' and l.ref_id = v_row.transaction_id
          )
          on conflict (reason, ref_id) where reason in ('purchase', 'refund') do nothing;
        elsif v_row.status = 'active' then
          insert into public.spark_ledger (user_id, delta, reason, ref_id)
          values (v_row.user_id, v_row.sparks, 'purchase', v_row.transaction_id)
          on conflict (reason, ref_id) where reason in ('purchase', 'refund') do nothing;
        end if;
      end if;

      if v_row.user_id is null then
        v_outcome := 'unmatched';
      end if;
    end if;

  elsif p_type = 'CANCELLATION' then
    if p_cancel_reason = 'CUSTOMER_SUPPORT' then
      -- A refund. RevenueCat names the refunded transaction.
      update public.purchases
      set status = 'refunded', revenuecat_event_id = p_event_id, updated_at = now()
      where transaction_id = p_transaction_id and status <> 'refunded'
      returning * into v_row;
      v_refunded := found;

      if v_refunded and v_row.type = 'consumable' and v_row.user_id is not null then
        -- Debit what was credited. The balance can go below zero if the Sparks were spent;
        -- spending is then blocked until it is positive again.
        insert into public.spark_ledger (user_id, delta, reason, ref_id)
        select v_row.user_id, -v_row.sparks, 'refund', v_row.transaction_id
        where exists (
          select 1 from public.spark_ledger l
          where l.reason = 'purchase' and l.ref_id = v_row.transaction_id
        )
        on conflict (reason, ref_id) where reason in ('purchase', 'refund') do nothing;
      end if;
      if not v_refunded then
        v_outcome := 'ignored';
      end if;
    else
      -- Auto-renew turned off: paid until the period ends (see the entitlements view).
      update public.purchases
      set status = 'cancelled', revenuecat_event_id = p_event_id, updated_at = now()
      where original_transaction_id = coalesce(p_original_transaction_id, p_transaction_id)
        and type = 'subscription' and status in ('active', 'billing_issue');
      if not found then
        v_outcome := 'ignored';
      end if;
    end if;

  elsif p_type = 'EXPIRATION' then
    update public.purchases
    set status = 'expired', revenuecat_event_id = p_event_id, updated_at = now()
    where original_transaction_id = coalesce(p_original_transaction_id, p_transaction_id)
      and type = 'subscription' and status in ('active', 'billing_issue', 'cancelled');
    if not found then
      v_outcome := 'ignored';
    end if;

  elsif p_type = 'BILLING_ISSUE' then
    -- Still paid until expires_at (App Store grace period); EXPIRATION ends it.
    update public.purchases
    set status = 'billing_issue', revenuecat_event_id = p_event_id, updated_at = now()
    where original_transaction_id = coalesce(p_original_transaction_id, p_transaction_id)
      and type = 'subscription' and status = 'active';
    if not found then
      v_outcome := 'ignored';
    end if;

  elsif p_type = 'TRANSFER' then
    -- Purchases move to the learner they were transferred to.
    if p_user_id is null or coalesce(cardinality(p_transferred_from), 0) = 0 then
      v_outcome := 'ignored';
    else
      for v_moved in
        update public.purchases
        set user_id = p_user_id, revenuecat_app_user_id = p_app_user_id,
            revenuecat_event_id = p_event_id, updated_at = now()
        where revenuecat_app_user_id = any(p_transferred_from)
        returning *
      loop
        -- A pack bought before it could be matched is credited now. One that was already
        -- credited to the old account stays there (the unique index blocks a second credit).
        if v_moved.type = 'consumable' and v_moved.status = 'active' then
          insert into public.spark_ledger (user_id, delta, reason, ref_id)
          values (p_user_id, v_moved.sparks, 'purchase', v_moved.transaction_id)
          on conflict (reason, ref_id) where reason in ('purchase', 'refund') do nothing;
        end if;
      end loop;
    end if;

  else
    -- PRODUCT_CHANGE (the new product arrives as a RENEWAL), TEST, SUBSCRIPTION_PAUSED,
    -- and anything newer: recorded only.
    v_outcome := 'ignored';
  end if;

  insert into public.revenuecat_events (id, type, app_user_id, user_id, product_id, transaction_id, environment, outcome)
  values (p_event_id, p_type, p_app_user_id, p_user_id, p_product_id, p_transaction_id, p_environment, v_outcome);

  return v_outcome;
end;
$$;

revoke execute on function public.apply_revenuecat_event(
  text, text, uuid, text, text, text, integer, text, text, timestamptz, text, text, text[]
) from public, anon, authenticated;
grant execute on function public.apply_revenuecat_event(
  text, text, uuid, text, text, text, integer, text, text, timestamptz, text, text, text[]
) to service_role;
