-- Public-read bucket for content packs (`packs/{unitId}/v{n}.json.gz`).
-- Public buckets serve files by URL without a policy. Uploads happen only
-- through the pipeline with the service role, so there are no write policies.
insert into storage.buckets (id, name, public)
values ('content-packs', 'content-packs', true)
on conflict (id) do update set public = excluded.public;
