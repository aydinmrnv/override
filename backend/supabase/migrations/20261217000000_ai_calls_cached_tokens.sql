-- AI provider abstraction (issue #67): record cached prompt tokens per call so the
-- cache hit rate can be monitored (docs/06-ai-system.md, Monitoring). input_tokens
-- keeps counting every prompt token, cached ones included.
alter table public.ai_calls
  add column cached_input_tokens integer not null default 0 check (cached_input_tokens >= 0);
