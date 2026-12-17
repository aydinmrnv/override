-- POST /progress/sync (issue #31, docs/13-backend-api.md): one atomic batch upload of
-- lesson completions, exercise attempts, seen items, and XP events, then the streak.
--
-- Rules (docs/decisions/open/2026-12-17-progress-sync-rules.md):
--   * Every event carries a client-generated id. Rows are unique on (user_id,
--     client_event_id), so a batch sent twice counts once. Completions are a union.
--   * A local day (learner's timezone) counts for the streak when it has at least one
--     completed lesson, replays included (docs/14-gamification.md).
--   * The streak only moves forward: a day on or before last_active_date that arrives
--     late is stored but does not rewrite the streak.
--   * A gap of missed days is covered by freezes when enough are left, otherwise the
--     streak restarts at 1.
--   * Milestones 7, 30, 100 grant the Spark bonus once (streak-7 ...). Free learners also
--     earn 1 freeze at 7 and 30, with the same once rule. Paid learners are topped up to
--     2 freezes each month.
--   * seen_items keeps the latest seen_at.

-- The batch as typed rows (one per event). Unknown keys are ignored; the Edge Function
-- validates every event before it gets here.
create function public.progress_events(p_events jsonb)
returns table (
  kind text,
  client_event_id uuid,
  lesson_id text,
  exercise_id text,
  item_id text,
  exercise_type text,
  correct boolean,
  time_ms integer,
  xp integer,
  accuracy real,
  is_replay boolean,
  amount integer,
  reason text,
  occurred_at timestamptz
)
language sql
immutable
set search_path = ''
as $$
  select e.kind, e.client_event_id, e.lesson_id, e.exercise_id, e.item_id, e.exercise_type, e.correct,
    e.time_ms, e.xp, e.accuracy, e.is_replay, e.amount, e.reason, e.occurred_at
  from jsonb_to_recordset(p_events) as e (
    kind text,
    client_event_id uuid,
    lesson_id text,
    exercise_id text,
    item_id text,
    exercise_type text,
    correct boolean,
    time_ms integer,
    xp integer,
    accuracy real,
    is_replay boolean,
    amount integer,
    reason text,
    occurred_at timestamptz
  );
$$;

create function public.sync_progress(
  p_user_id uuid,
  p_events jsonb,
  p_timezone text,
  p_is_paid boolean,
  p_now timestamptz default now()
)
returns table (
  streak_current integer,
  streak_longest integer,
  last_active_date date,
  freezes integer,
  xp_total integer,
  spark_balance integer
)
language plpgsql
set search_path = ''
as $$
declare
  v_streak public.streaks%rowtype;
  v_month date := date_trunc('month', (p_now at time zone p_timezone))::date;
  v_day date;
  v_days date[];
  v_gap integer;
  v_bonus integer;
begin
  if jsonb_typeof(p_events) is distinct from 'array' then
    raise exception 'events must be an array' using errcode = '22023';
  end if;

  -- One sync per learner at a time, so two devices never race on the streak row.
  perform pg_advisory_xact_lock(hashtextextended('progress:' || p_user_id::text, 0));

  with inserted as (
    insert into public.lesson_progress (user_id, lesson_id, completed_at, xp, accuracy, is_replay, client_event_id)
    select p_user_id, e.lesson_id, least(e.occurred_at, p_now), coalesce(e.xp, 0), e.accuracy,
      coalesce(e.is_replay, false), e.client_event_id
    from public.progress_events(p_events) e
    where e.kind = 'lesson_complete'
    on conflict (user_id, client_event_id) do nothing
    returning client_event_id, xp, completed_at
  ), lesson_xp as (
    insert into public.xp_events (user_id, amount, reason, created_at, client_event_id)
    select p_user_id, i.xp, 'lesson', i.completed_at, i.client_event_id
    from inserted i
    where i.xp > 0
    on conflict (user_id, client_event_id) do nothing
  )
  select coalesce(array_agg(distinct (i.completed_at at time zone p_timezone)::date order by (i.completed_at at time zone p_timezone)::date), '{}')
  into v_days
  from inserted i;

  insert into public.exercise_attempts (user_id, exercise_id, type, correct, time_ms, created_at, client_event_id)
  select p_user_id, e.exercise_id, e.exercise_type, e.correct, e.time_ms, least(e.occurred_at, p_now), e.client_event_id
  from public.progress_events(p_events) e
  where e.kind = 'exercise_attempt'
  on conflict (user_id, client_event_id) do nothing;

  insert into public.xp_events (user_id, amount, reason, created_at, client_event_id)
  select p_user_id, e.amount, e.reason, least(e.occurred_at, p_now), e.client_event_id
  from public.progress_events(p_events) e
  where e.kind = 'xp'
  on conflict (user_id, client_event_id) do nothing;

  insert into public.seen_items (user_id, item_id, seen_at)
  select distinct on (e.item_id) p_user_id, e.item_id, least(e.occurred_at, p_now)
  from public.progress_events(p_events) e
  where e.kind = 'seen_item'
  order by e.item_id, e.occurred_at desc
  on conflict (user_id, item_id) do update
    set seen_at = excluded.seen_at
    where public.seen_items.seen_at < excluded.seen_at;

  -- Streak. The trigger on auth.users creates the row; recreate it if it is missing.
  insert into public.streaks (user_id) values (p_user_id) on conflict (user_id) do nothing;
  select * into v_streak from public.streaks s where s.user_id = p_user_id for update;

  if p_is_paid and (v_streak.freezes_granted_month is null or v_streak.freezes_granted_month < v_month) then
    v_streak.freezes := greatest(v_streak.freezes, 2);
    v_streak.freezes_granted_month := v_month;
  end if;

  foreach v_day in array v_days
  loop
    continue when v_streak.last_active_date is not null and v_day <= v_streak.last_active_date;
    if v_streak.last_active_date is null then
      v_streak.current := 1;
    else
      v_gap := v_day - v_streak.last_active_date - 1;
      if v_gap = 0 then
        v_streak.current := v_streak.current + 1;
      elsif v_gap <= v_streak.freezes then
        v_streak.freezes := v_streak.freezes - v_gap;
        v_streak.current := v_streak.current + 1;
      else
        v_streak.current := 1;
      end if;
    end if;
    v_streak.last_active_date := v_day;
    v_streak.longest := greatest(v_streak.longest, v_streak.current);

    v_bonus := case v_streak.current when 7 then 20 when 30 then 50 when 100 then 150 else 0 end;
    if v_bonus > 0
      and public.grant_spark_bonus(p_user_id, 'streak_bonus', 'streak-' || v_streak.current, v_bonus)
      and not p_is_paid
      and v_streak.current in (7, 30) then
      v_streak.freezes := v_streak.freezes + 1;
    end if;
  end loop;

  update public.streaks s
  set current = v_streak.current,
      longest = v_streak.longest,
      last_active_date = v_streak.last_active_date,
      freezes = v_streak.freezes,
      freezes_granted_month = v_streak.freezes_granted_month
  where s.user_id = p_user_id;

  return query select
    v_streak.current,
    v_streak.longest,
    v_streak.last_active_date,
    v_streak.freezes,
    public.xp_total(p_user_id),
    public.spark_balance(p_user_id);
end;
$$;

revoke execute on function public.progress_events(jsonb) from public, anon, authenticated;
grant execute on function public.progress_events(jsonb) to service_role;
revoke execute on function public.sync_progress(uuid, jsonb, text, boolean, timestamptz) from public, anon, authenticated;
grant execute on function public.sync_progress(uuid, jsonb, text, boolean, timestamptz) to service_role;
