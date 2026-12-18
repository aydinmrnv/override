-- Daily Catch (issue #48, docs/14-gamification.md). Tables keep their `daily_bug` names.
--
-- The schedule is computed by the `daily-bug` Edge Function from _shared/content/daily-catch.json. A row
-- in `daily_bugs` is written the first time anyone submits a result for a date (results need it
-- as a foreign key), and a row added ahead of time overrides the computed item for that date.

alter table public.daily_bugs
  add column number integer unique check (number > 0),
  add column kind text check (kind in ('hallucination', 'prompt'));

-- "Top N%": the share of that day's solvers at least as fast as p_time_ms, rounded up (1 to 100).
create function public.daily_bug_top_percent(p_date date, p_time_ms integer)
returns integer
language sql
stable
set search_path = ''
as $$
  with counts as (
    select
      count(*) filter (where time_ms < p_time_ms) as faster,
      count(*) as solved
    from public.daily_bug_results
    where date = p_date and solved and time_ms is not null
  )
  select case
    when solved = 0 then 1
    else least(100, greatest(1, ceil(least(faster + 1, solved) * 100.0 / solved)::integer))
  end
  from counts;
$$;

-- Saves a learner's result once per date. A second submission changes nothing and returns the
-- first one (`already_submitted`), so retries after a dropped connection are safe.
create function public.submit_daily_bug_result(
  p_user_id uuid,
  p_date date,
  p_number integer,
  p_kind text,
  p_item_id text,
  p_solved boolean,
  p_time_ms integer
)
returns table (result_solved boolean, result_time_ms integer, top_percent integer, already_submitted boolean)
language plpgsql
set search_path = ''
as $$
declare
  v_rows integer;
  v_solved boolean;
  v_time integer;
begin
  if p_solved and p_time_ms is null then
    raise exception 'a solved result needs a time' using errcode = '22023';
  end if;

  insert into public.daily_bugs (date, item_id, number, kind)
  values (p_date, p_item_id, p_number, p_kind)
  on conflict (date) do nothing;

  insert into public.daily_bug_results (user_id, date, solved, time_ms)
  values (p_user_id, p_date, p_solved, p_time_ms)
  on conflict (user_id, date) do nothing;
  get diagnostics v_rows = row_count;

  select r.solved, r.time_ms into v_solved, v_time
  from public.daily_bug_results r
  where r.user_id = p_user_id and r.date = p_date;

  return query select
    v_solved,
    v_time,
    case when v_solved then public.daily_bug_top_percent(p_date, v_time) end,
    v_rows = 0;
end;
$$;

revoke execute on function public.daily_bug_top_percent(date, integer) from public, anon, authenticated;
revoke execute on function public.submit_daily_bug_result(uuid, date, integer, text, text, boolean, integer)
  from public, anon, authenticated;
grant execute on function public.daily_bug_top_percent(date, integer) to service_role;
grant execute on function public.submit_daily_bug_result(uuid, date, integer, text, text, boolean, integer)
  to service_role;
