# Content pack publishing and downloads: choices the docs left open

Picked the simplest option where docs are silent (issue #38).

- **Plain JSON packs** at `packs/{unitId}/v{n}.json`, not `.json.gz`: the app already reads plain JSON with a checksum over the file bytes, and Supabase's CDN compresses in transit.
- **Same versions as the bundled packs:** publishing uploads exactly what `pnpm bundle-packs` built, so a unit's version means the same thing in the app binary and in Storage. A published version is never overwritten.
- **Applied on next launch:** the app loads content once at launch, so a pack downloaded during a session shows the next time the app starts. This keeps a lesson from changing under the learner.
- **Retired items** live in a new `content_retired_items` table and come back in the manifest, so pulling a bad item needs no new pack.
- **The manifest is public** (no sign-in), cached 5 minutes.
- **Publishing needs** `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` in the owner's shell. Nothing is published from CI yet.

Confirm or change.
