-- The learner's tailored plan (issue #368, docs/12-data-models.md, Learning plan).
-- The app builds it from the onboarding answers and sends it with PATCH /me, so it comes back after
-- signing in on another device. Its shape is checked by the Edge Function; the size limit is a backstop.
alter table public.profiles
  add column learning_plan jsonb
  check (learning_plan is null or (jsonb_typeof(learning_plan) = 'object' and pg_column_size(learning_plan) <= 32768));
