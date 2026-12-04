-- Setup answers, learner profile, and unit progress status (issue #111).
-- Source of truth: docs/12-data-models.md ("Setup answers and learner profile",
-- "Unit progress status") and docs/13-backend-api.md (`PATCH /me`).
--
-- Writes still go through Edge Functions with the service role only:
-- `PATCH /me` for the setup answers, `POST /progress/sync` for unit skips.

-- ---------------------------------------------------------------------------
-- Profiles: setup answers replace the old onboarding questions
-- ---------------------------------------------------------------------------

alter table public.profiles
  drop column experience_level,
  drop column goal;

-- `ai_tools`: 1 to 4 unique values from chat, appBuilder, aiEditor,
-- terminalAgent, or exactly {none}. Pure, so it can back a check constraint.
create function public.is_valid_ai_tools(tools text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select tools = array['none']::text[]
    or (
      cardinality(tools) between 1 and 4
      and array_position(tools, null) is null
      and tools <@ array['chat', 'appBuilder', 'aiEditor', 'terminalAgent']::text[]
      and cardinality(tools) = (select count(distinct t) from unnest(tools) as t)
    );
$$;

revoke execute on function public.is_valid_ai_tools(text[]) from public, anon, authenticated;
grant execute on function public.is_valid_ai_tools(text[]) to service_role;

alter table public.profiles
  add column shipped_level text check (shipped_level in ('never', 'prototype', 'realUsers')),
  add column git_level text check (git_level in ('neverHeard', 'aiDoesIt', 'usesIt')),
  add column ai_tools text[] check (ai_tools is null or public.is_valid_ai_tools(ai_tools)),
  add column build_goal text check (build_goal in ('website', 'mobileApp', 'workTool', 'product')),
  add column learner_profile text check (learner_profile in ('starter', 'builder', 'shipper')),
  add column tool_family text check (tool_family in ('appBuilder', 'editorAndTerminal')),
  add column setup_completed_at timestamptz,
  -- The setup answers are written together: all set or all null.
  add constraint profiles_setup_answers_together check (
    (
      shipped_level is null and git_level is null and ai_tools is null and build_goal is null
      and learner_profile is null and tool_family is null and setup_completed_at is null
    ) or (
      shipped_level is not null and git_level is not null and ai_tools is not null and build_goal is not null
      and learner_profile is not null and tool_family is not null and setup_completed_at is not null
    )
  );

-- ---------------------------------------------------------------------------
-- Unit progress: completed or skipped
-- ---------------------------------------------------------------------------

alter table public.unit_progress
  add column status text check (status in ('completed', 'skipped')),
  add column skip_method text check (skip_method in ('quickCheck', 'testOut')),
  add column skipped_at timestamptz,
  -- A skipped unit has a method and a time; any other unit has neither.
  add constraint unit_progress_skip_fields check (
    (status = 'skipped' and skip_method is not null and skipped_at is not null)
    or (status is distinct from 'skipped' and skip_method is null and skipped_at is null)
  );

-- Rows written before this migration: a passed checkpoint is a completed unit,
-- or a skipped one when it was a test out.
update public.unit_progress
set status = case when tested_out then 'skipped' else 'completed' end,
    skip_method = case when tested_out then 'testOut' end,
    skipped_at = case when tested_out then checkpoint_passed_at end
where checkpoint_passed_at is not null;

-- Status only moves forward: null to completed or skipped, then it stays.
-- Reset progress and Delete account remove the row instead.
create function public.unit_progress_status_forward_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status is not null and (
    new.status is distinct from old.status
    or new.skip_method is distinct from old.skip_method
    or new.skipped_at is distinct from old.skipped_at
  ) then
    raise exception 'unit_progress status only moves forward'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

revoke execute on function public.unit_progress_status_forward_only() from public, anon, authenticated;

create trigger unit_progress_status_forward_only
  before update on public.unit_progress
  for each row execute function public.unit_progress_status_forward_only();
