-- Setup answers on profiles and the unit progress status (issue #111).
-- Learners read only their own answers and cannot write anyone's (PATCH /me
-- writes with the service role). Invalid values are rejected by the schema.
begin;
create extension if not exists pgtap with schema extensions;
select plan(38);

insert into auth.users (id, aud, role, email) values
  ('11111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated', 'a@example.test'),
  ('22222222-2222-4222-8222-222222222222', 'authenticated', 'authenticated', 'b@example.test');

-- ---------------------------------------------------------------------------
-- Columns
-- ---------------------------------------------------------------------------

select columns_are(
  'public', 'profiles',
  array[
    'id', 'display_name', 'daily_goal_minutes', 'timezone', 'reminder_time', 'reminder_auto', 'created_at',
    'shipped_level', 'git_level', 'ai_tools', 'build_goal', 'learner_profile', 'tool_family', 'setup_completed_at'
  ],
  'profiles has the setup answer columns and no experience_level or goal'
);
select col_type_is('public', 'profiles', 'ai_tools', 'text[]', 'ai_tools is text[]');
select has_column('public', 'unit_progress', 'status', 'unit_progress has status');
select has_column('public', 'unit_progress', 'skip_method', 'unit_progress has skip_method');
select has_column('public', 'unit_progress', 'skipped_at', 'unit_progress has skipped_at');

select is(
  (select shipped_level from public.profiles where id = '11111111-1111-4111-8111-111111111111'),
  null,
  'setup answers are null for a new user'
);

-- ---------------------------------------------------------------------------
-- Valid and invalid setup answers (as the table owner, like the service role)
-- ---------------------------------------------------------------------------

select lives_ok(
  $$ update public.profiles set shipped_level = 'realUsers', git_level = 'usesIt', ai_tools = '{aiEditor,chat}',
       build_goal = 'product', learner_profile = 'shipper', tool_family = 'editorAndTerminal', setup_completed_at = now()
     where id = '11111111-1111-4111-8111-111111111111' $$,
  'a full set of setup answers is stored'
);
select lives_ok(
  $$ update public.profiles set ai_tools = '{none}', shipped_level = 'never', git_level = 'neverHeard',
       learner_profile = 'starter', tool_family = 'appBuilder', build_goal = 'website'
     where id = '11111111-1111-4111-8111-111111111111' $$,
  'ai_tools {none} is valid'
);
select lives_ok(
  $$ update public.profiles set ai_tools = '{chat,appBuilder,aiEditor,terminalAgent}'
     where id = '11111111-1111-4111-8111-111111111111' $$,
  'all four tools are valid'
);

create function pg_temp.set_on_a(col text, val text) returns void language plpgsql as $f$
begin
  execute format(
    'update public.profiles set %I = %L where id = %L',
    col, val, '11111111-1111-4111-8111-111111111111'
  );
end;
$f$;

select throws_ok($$ select pg_temp.set_on_a('shipped_level', 'expert') $$, '23514', null, 'shipped_level: unknown value rejected');
select throws_ok($$ select pg_temp.set_on_a('git_level', 'sometimes') $$, '23514', null, 'git_level: unknown value rejected');
select throws_ok($$ select pg_temp.set_on_a('build_goal', 'game') $$, '23514', null, 'build_goal: unknown value rejected');
select throws_ok($$ select pg_temp.set_on_a('learner_profile', 'pro') $$, '23514', null, 'learner_profile: unknown value rejected');
select throws_ok($$ select pg_temp.set_on_a('tool_family', 'terminal') $$, '23514', null, 'tool_family: unknown value rejected');
select throws_ok($$ select pg_temp.set_on_a('ai_tools', '{}') $$, '23514', null, 'ai_tools: empty rejected');
select throws_ok($$ select pg_temp.set_on_a('ai_tools', '{chat,chat}') $$, '23514', null, 'ai_tools: duplicates rejected');
select throws_ok($$ select pg_temp.set_on_a('ai_tools', '{none,chat}') $$, '23514', null, 'ai_tools: none with a tool rejected');
select throws_ok($$ select pg_temp.set_on_a('ai_tools', '{cursor}') $$, '23514', null, 'ai_tools: unknown tool rejected');
select throws_ok($$ select pg_temp.set_on_a('ai_tools', '{chat,NULL}') $$, '23514', null, 'ai_tools: null element rejected');
select throws_ok(
  $$ select pg_temp.set_on_a('ai_tools', null) $$,
  '23514', null, 'setup answers: clearing one of them alone is rejected'
);
select throws_ok(
  $$ update public.profiles set shipped_level = 'never' where id = '22222222-2222-4222-8222-222222222222' $$,
  '23514', null, 'setup answers: a partial set is rejected'
);

-- ---------------------------------------------------------------------------
-- Own row only
-- ---------------------------------------------------------------------------

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}',
  true
);

select is(
  (select count(*) from public.profiles where id = '11111111-1111-4111-8111-111111111111'),
  0::bigint,
  'learner B cannot read learner A''s setup answers'
);
select throws_ok(
  $$ update public.profiles set shipped_level = 'never', git_level = 'neverHeard', ai_tools = '{none}',
       build_goal = 'website', learner_profile = 'starter', tool_family = 'appBuilder', setup_completed_at = now()
     where id = '11111111-1111-4111-8111-111111111111' $$,
  '42501', null, 'learner B cannot set learner A''s setup answers'
);
select throws_ok(
  $$ update public.profiles set shipped_level = 'never', git_level = 'neverHeard', ai_tools = '{none}',
       build_goal = 'website', learner_profile = 'starter', tool_family = 'appBuilder', setup_completed_at = now()
     where id = '22222222-2222-4222-8222-222222222222' $$,
  '42501', null, 'learners cannot write their own answers directly either (PATCH /me only)'
);
select throws_ok(
  $$ update public.unit_progress set status = 'skipped' $$,
  '42501', null, 'learners cannot write unit status directly'
);
select throws_ok(
  $$ select public.is_valid_ai_tools('{chat}') $$,
  '42501', null, 'is_valid_ai_tools(): not callable by learners'
);

reset role;
select is(
  (select learner_profile from public.profiles where id = '11111111-1111-4111-8111-111111111111'),
  'starter',
  'learner A''s answers are unchanged'
);

-- ---------------------------------------------------------------------------
-- Unit progress status
-- ---------------------------------------------------------------------------

select lives_ok(
  $$ insert into public.unit_progress (user_id, unit_id, status, skip_method, skipped_at)
     values ('11111111-1111-4111-8111-111111111111', 'u01', 'skipped', 'quickCheck', now()) $$,
  'a quick check skip is stored'
);
select lives_ok(
  $$ insert into public.unit_progress (user_id, unit_id, status, checkpoint_passed_at)
     values ('11111111-1111-4111-8111-111111111111', 'u02', 'completed', now()) $$,
  'a completed unit is stored'
);
select lives_ok(
  $$ insert into public.unit_progress (user_id, unit_id, boss_steps_passed)
     values ('11111111-1111-4111-8111-111111111111', 'u03', 1) $$,
  'a unit with no status is stored'
);
select throws_ok(
  $$ insert into public.unit_progress (user_id, unit_id, status) values ('11111111-1111-4111-8111-111111111111', 'u04', 'passed') $$,
  '23514', null, 'status: unknown value rejected'
);
select throws_ok(
  $$ insert into public.unit_progress (user_id, unit_id, status, skipped_at)
     values ('11111111-1111-4111-8111-111111111111', 'u04', 'skipped', now()) $$,
  '23514', null, 'a skipped unit needs a skip method'
);
select throws_ok(
  $$ insert into public.unit_progress (user_id, unit_id, status, skip_method, skipped_at)
     values ('11111111-1111-4111-8111-111111111111', 'u04', 'skipped', 'guess', now()) $$,
  '23514', null, 'skip_method: unknown value rejected'
);
select throws_ok(
  $$ insert into public.unit_progress (user_id, unit_id, status, skip_method)
     values ('11111111-1111-4111-8111-111111111111', 'u04', 'completed', 'testOut') $$,
  '23514', null, 'a completed unit has no skip method'
);
select lives_ok(
  $$ update public.unit_progress set status = 'skipped', skip_method = 'testOut', skipped_at = now(), tested_out = true
     where user_id = '11111111-1111-4111-8111-111111111111' and unit_id = 'u03' $$,
  'status moves forward from null to skipped'
);
select throws_ok(
  $$ update public.unit_progress set status = 'completed', skip_method = null, skipped_at = null
     where user_id = '11111111-1111-4111-8111-111111111111' and unit_id = 'u01' $$,
  '23514', null, 'a skipped unit never becomes completed'
);
select throws_ok(
  $$ update public.unit_progress set status = null where user_id = '11111111-1111-4111-8111-111111111111' and unit_id = 'u02' $$,
  '23514', null, 'a completed unit never goes back to no status'
);
select lives_ok(
  $$ update public.unit_progress set boss_steps_passed = 3
     where user_id = '11111111-1111-4111-8111-111111111111' and unit_id = 'u02' $$,
  'other columns of a completed unit can still change'
);

select * from finish();
rollback;
