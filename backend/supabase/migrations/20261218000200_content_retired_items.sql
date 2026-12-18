-- Item ids pulled after shipping (docs/17-operations.md, bad content). The pipeline's
-- `pnpm content publish` writes them; GET /content/manifest returns them so the app drops those
-- items from every pack, bundled or downloaded. No client policies: read through the endpoint.
create table public.content_retired_items (
  item_id text primary key,
  retired_at timestamptz not null default now()
);

alter table public.content_retired_items enable row level security;
