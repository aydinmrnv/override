-- Core schema: user data, progress, Spark ledger, purchases, AI call log,
-- Daily Bug, referrals, content packs. Source of truth: docs/12-data-models.md.
--
-- Access model (docs/09-architecture.md, Security):
--   * RLS is enabled on every table.
--   * Learners can read only their own rows (select policies below).
--   * Learners never write directly. All writes go through Edge Functions using
--     the service role (`progress/sync`, `PATCH /me`, the Spark gate, webhooks).
--   * `spark_ledger` is append-only: balances are computed with sum(delta).

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------

create type public.spark_reason as enum (
  'daily_grant',
  'monthly_grant',
  'purchase',
  'referral_inviter',
  'referral_invitee',
  'streak_bonus',
  'unit_complete',
  'spend_pool',
  'spend_prompt_duel',
  'spend_teach_back',
  'spend_explain_bug',
  'spend_build',
  'refund',
  'admin_adjust'
);

-- ---------------------------------------------------------------------------
-- Profiles and progress
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (char_length(display_name) <= 50),
  experience_level text,
  goal text,
  daily_goal_minutes integer check (daily_goal_minutes between 1 and 240),
  timezone text not null default 'UTC',
  reminder_time time,
  reminder_auto boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.lesson_progress (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  lesson_id text not null,
  completed_at timestamptz not null default now(),
  xp integer not null default 0 check (xp >= 0),
  accuracy real check (accuracy between 0 and 1),
  is_replay boolean not null default false,
  client_event_id uuid,
  unique (user_id, client_event_id)
);
create index lesson_progress_user_lesson_idx on public.lesson_progress (user_id, lesson_id);

create table public.unit_progress (
  user_id uuid not null references auth.users (id) on delete cascade,
  unit_id text not null,
  checkpoint_passed_at timestamptz,
  tested_out boolean not null default false,
  boss_steps_passed integer not null default 0 check (boss_steps_passed >= 0),
  primary key (user_id, unit_id)
);

create table public.exercise_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  exercise_id text not null,
  type text not null,
  correct boolean not null,
  time_ms integer check (time_ms >= 0),
  created_at timestamptz not null default now(),
  client_event_id uuid,
  unique (user_id, client_event_id)
);
create index exercise_attempts_user_created_idx on public.exercise_attempts (user_id, created_at);

create table public.seen_items (
  user_id uuid not null references auth.users (id) on delete cascade,
  item_id text not null,
  seen_at timestamptz not null default now(),
  primary key (user_id, item_id)
);

create table public.streaks (
  user_id uuid primary key references auth.users (id) on delete cascade,
  current integer not null default 0 check (current >= 0),
  longest integer not null default 0 check (longest >= 0),
  last_active_date date,
  freezes integer not null default 0 check (freezes >= 0),
  -- First day of the month in which paid freezes were last granted.
  freezes_granted_month date
);

create table public.xp_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  amount integer not null,
  reason text not null,
  created_at timestamptz not null default now(),
  client_event_id uuid,
  unique (user_id, client_event_id)
);
create index xp_events_user_created_idx on public.xp_events (user_id, created_at);

-- ---------------------------------------------------------------------------
-- Sparks (append-only ledger)
-- ---------------------------------------------------------------------------

create table public.spark_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  delta integer not null check (delta <> 0),
  reason public.spark_reason not null,
  ref_id text,
  created_at timestamptz not null default now()
);
create index spark_ledger_user_created_idx on public.spark_ledger (user_id, created_at);

-- Entries are never edited. Corrections are new rows (`refund`, `admin_adjust`).
-- Row deletes stay possible for the service role only, so account deletion
-- (DELETE /me, cascade from auth.users) can remove a learner's data.
create function public.spark_ledger_block_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'spark_ledger is append-only'
    using errcode = 'insufficient_privilege';
end;
$$;

create trigger spark_ledger_no_update
  before update on public.spark_ledger
  for each row execute function public.spark_ledger_block_update();

create trigger spark_ledger_no_truncate
  before truncate on public.spark_ledger
  for each statement execute function public.spark_ledger_block_update();

-- ---------------------------------------------------------------------------
-- Purchases and entitlements
-- ---------------------------------------------------------------------------

create table public.purchases (
  id uuid primary key default gen_random_uuid(),
  -- Set null on account deletion: purchase records are kept, anonymized
  -- (docs/17-operations.md, account deletion).
  user_id uuid references auth.users (id) on delete set null,
  product_id text not null,
  transaction_id text not null,
  original_transaction_id text,
  type text not null check (type in ('subscription', 'lifetime', 'consumable')),
  expires_at timestamptz,
  status text not null check (status in ('active', 'expired', 'cancelled', 'refunded', 'billing_issue')),
  environment text not null check (environment in ('sandbox', 'production')),
  revenuecat_event_id text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index purchases_user_idx on public.purchases (user_id);
create index purchases_transaction_idx on public.purchases (transaction_id);

-- One row per learner. Paid when there is an active lifetime purchase, or a
-- subscription that has not expired. `plan` is free, subscription, or lifetime.
-- A 'cancelled' subscription (RevenueCat CANCELLATION: auto-renew turned off)
-- stays paid until expires_at, so "Cancel any time" keeps access to the end of
-- the paid period. Refunds use the separate 'refunded' status and never entitle.
create view public.entitlements
with (security_invoker = true)
as
select
  p.id as user_id,
  (best.type is not null) as is_paid,
  coalesce(best.type, 'free') as plan,
  best.expires_at
from public.profiles p
left join lateral (
  select pu.type, pu.expires_at
  from public.purchases pu
  where pu.user_id = p.id
    and (
      (pu.type = 'lifetime' and pu.status in ('active', 'billing_issue'))
      or (
        pu.type = 'subscription'
        and pu.status in ('active', 'billing_issue', 'cancelled')
        and pu.expires_at > now()
      )
    )
  -- Lifetime wins; otherwise the subscription that runs longest.
  order by (pu.type = 'lifetime') desc, pu.expires_at desc nulls last
  limit 1
) best on true;

-- ---------------------------------------------------------------------------
-- AI call log (cost tracking and daily caps)
-- ---------------------------------------------------------------------------

create table public.ai_calls (
  id uuid primary key default gen_random_uuid(),
  -- Kept after account deletion so daily spend caps stay correct.
  user_id uuid references auth.users (id) on delete set null,
  tier text not null check (tier in ('free', 'paid')),
  use_case text not null,
  provider text not null,
  model text not null,
  input_tokens integer not null default 0 check (input_tokens >= 0),
  output_tokens integer not null default 0 check (output_tokens >= 0),
  cost_usd numeric(10, 6) not null default 0 check (cost_usd >= 0),
  latency_ms integer check (latency_ms >= 0),
  success boolean not null,
  prompt_version text,
  created_at timestamptz not null default now()
);
create index ai_calls_tier_created_idx on public.ai_calls (tier, created_at);
create index ai_calls_user_created_idx on public.ai_calls (user_id, created_at);

-- ---------------------------------------------------------------------------
-- Daily Bug
-- ---------------------------------------------------------------------------

create table public.daily_bugs (
  date date primary key,
  item_id text not null
);

create table public.daily_bug_results (
  user_id uuid not null references auth.users (id) on delete cascade,
  date date not null references public.daily_bugs (date),
  solved boolean not null,
  time_ms integer check (time_ms >= 0),
  created_at timestamptz not null default now(),
  primary key (user_id, date)
);
create index daily_bug_results_date_idx on public.daily_bug_results (date, solved, time_ms);

-- ---------------------------------------------------------------------------
-- Referrals (V1.1, table created now so the schema is complete)
-- ---------------------------------------------------------------------------

create table public.referrals (
  id uuid primary key default gen_random_uuid(),
  inviter_id uuid not null references auth.users (id) on delete cascade,
  invitee_id uuid not null unique references auth.users (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'completed', 'rejected')),
  created_at timestamptz not null default now(),
  check (inviter_id <> invitee_id)
);
create index referrals_inviter_idx on public.referrals (inviter_id);

-- ---------------------------------------------------------------------------
-- Content packs (metadata; the files live in the `content-packs` bucket)
-- ---------------------------------------------------------------------------

create table public.content_packs (
  unit_id text not null,
  version integer not null check (version > 0),
  path text not null,
  checksum text not null,
  item_count integer not null check (item_count >= 0),
  published_at timestamptz not null default now(),
  primary key (unit_id, version)
);

-- ---------------------------------------------------------------------------
-- New user: create profile and streak rows
-- ---------------------------------------------------------------------------

create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id) on conflict (id) do nothing;
  insert into public.streaks (user_id) values (new.id) on conflict (user_id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Computed totals (called by Edge Functions with the service role)
-- ---------------------------------------------------------------------------

create function public.spark_balance(p_user_id uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(delta), 0)::integer
  from public.spark_ledger
  where user_id = p_user_id;
$$;

create function public.xp_total(p_user_id uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(amount), 0)::integer
  from public.xp_events
  where user_id = p_user_id;
$$;

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------
-- Supabase grants everything on public tables to anon and authenticated by
-- default. Tighten that: anon gets nothing, authenticated gets SELECT only
-- (further limited by RLS). The service role keeps full access.

revoke all on all tables in schema public from anon, authenticated;
grant select on all tables in schema public to authenticated;

revoke execute on function public.spark_balance(uuid) from public, anon, authenticated;
revoke execute on function public.xp_total(uuid) from public, anon, authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.spark_ledger_block_update() from public, anon, authenticated;
grant execute on function public.spark_balance(uuid) to service_role;
grant execute on function public.xp_total(uuid) to service_role;

-- New tables and functions in later migrations are not exposed by default either.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.unit_progress enable row level security;
alter table public.exercise_attempts enable row level security;
alter table public.seen_items enable row level security;
alter table public.streaks enable row level security;
alter table public.xp_events enable row level security;
alter table public.spark_ledger enable row level security;
alter table public.purchases enable row level security;
alter table public.ai_calls enable row level security;
alter table public.daily_bugs enable row level security;
alter table public.daily_bug_results enable row level security;
alter table public.referrals enable row level security;
alter table public.content_packs enable row level security;

create policy "Read own profile" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);

create policy "Read own lesson progress" on public.lesson_progress
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own unit progress" on public.unit_progress
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own exercise attempts" on public.exercise_attempts
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own seen items" on public.seen_items
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own streak" on public.streaks
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own XP events" on public.xp_events
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own Spark ledger" on public.spark_ledger
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own purchases" on public.purchases
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own AI calls" on public.ai_calls
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own Daily Bug results" on public.daily_bug_results
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Read own referrals" on public.referrals
  for select to authenticated
  using ((select auth.uid()) = inviter_id or (select auth.uid()) = invitee_id);

-- daily_bugs and content_packs have no client policies: the app reads them
-- through `GET /daily-bug` and `GET /content/manifest`, so future Daily Bugs
-- and unpublished packs never leak.
