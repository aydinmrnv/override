-- POST /progress/merge-guest (issue #212): a guest who switches to an Apple ID that already
-- has an account keeps the progress the guest had already synced.
--
-- Rules (docs/decisions/open/2026-12-18-guest-progress-merge.md):
--   * Lessons, attempts, and XP events are a union, deduplicated by client_event_id, like sync.
--   * unit_progress keeps the earliest checkpoint pass and any test out; seen_items the latest
--     seen_at; Daily Catch results the account's own row when both played the same day.
--   * The account keeps its own streak; `longest` becomes the larger of the two.
--   * Sparks are not merged: the ledger is append-only and grants are per account.
-- The Edge Function checks that p_guest is an anonymous user other than p_target, then
-- deletes the guest; this function only moves rows.

create function public.merge_guest_progress(p_guest uuid, p_target uuid)
returns table (lessons integer, xp integer)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_lessons integer;
  v_xp integer;
begin
  if p_guest is null or p_target is null or p_guest = p_target then
    raise exception 'guest and target must be two different users' using errcode = '22023';
  end if;

  with moved as (
    insert into public.lesson_progress (user_id, lesson_id, completed_at, xp, accuracy, is_replay, client_event_id)
    select p_target, lesson_id, completed_at, xp, accuracy, is_replay, client_event_id
    from public.lesson_progress where user_id = p_guest
    on conflict (user_id, client_event_id) do nothing
    returning 1
  )
  select count(*)::integer into v_lessons from moved;

  insert into public.exercise_attempts (user_id, exercise_id, type, correct, time_ms, created_at, client_event_id)
  select p_target, exercise_id, type, correct, time_ms, created_at, client_event_id
  from public.exercise_attempts where user_id = p_guest
  on conflict (user_id, client_event_id) do nothing;

  with moved as (
    insert into public.xp_events (user_id, amount, reason, created_at, client_event_id)
    select p_target, amount, reason, created_at, client_event_id
    from public.xp_events where user_id = p_guest
    on conflict (user_id, client_event_id) do nothing
    returning amount
  )
  select coalesce(sum(amount), 0)::integer into v_xp from moved;

  insert into public.unit_progress (user_id, unit_id, checkpoint_passed_at, tested_out, boss_steps_passed)
  select p_target, unit_id, checkpoint_passed_at, tested_out, boss_steps_passed
  from public.unit_progress where user_id = p_guest
  on conflict (user_id, unit_id) do update set
    checkpoint_passed_at = least(
      coalesce(public.unit_progress.checkpoint_passed_at, excluded.checkpoint_passed_at),
      coalesce(excluded.checkpoint_passed_at, public.unit_progress.checkpoint_passed_at)
    ),
    tested_out = public.unit_progress.tested_out or excluded.tested_out,
    boss_steps_passed = greatest(public.unit_progress.boss_steps_passed, excluded.boss_steps_passed);

  insert into public.seen_items (user_id, item_id, seen_at)
  select p_target, item_id, seen_at from public.seen_items where user_id = p_guest
  on conflict (user_id, item_id) do update set seen_at = greatest(public.seen_items.seen_at, excluded.seen_at);

  insert into public.daily_bug_results (user_id, date, solved, time_ms, created_at)
  select p_target, date, solved, time_ms, created_at from public.daily_bug_results where user_id = p_guest
  on conflict (user_id, date) do nothing;

  update public.streaks t
  set longest = greatest(t.longest, g.longest, g.current)
  from public.streaks g
  where t.user_id = p_target and g.user_id = p_guest;

  return query select v_lessons, v_xp;
end;
$$;

revoke execute on function public.merge_guest_progress(uuid, uuid) from public, anon, authenticated;
grant execute on function public.merge_guest_progress(uuid, uuid) to service_role;
