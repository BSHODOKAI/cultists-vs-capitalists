# Bug — Ziva Analytics: ingest returns `202 accepted` but the store stays empty

> Fill in the Ziva version (panel → **Settings → About → Version**) and attach the
> `/export-logs` zip before sending to https://ziva.sh/contact or the Ziva Discord.

## Environment

- **Ziva version:** `v3.4.0` (addon manifest `addons/ziva_agent/manifest.json`, commit `5f13e01`)
- **Godot:** 4.7.2.stable · **OS:** Windows x64
- **Project:** `cultists-vs-capitalists` (tier `pro`, account unchanged since setup)
- **Dashboard / project id:** `7ad2612b-b8dd-43d0-a591-0cb286d08c2f`
- **Ingest key:** `zva_ac8wCuQ0ddGrrLXsikugRp79MqpAd5oy`
- **Ingest endpoint:** `https://ziva.sh/api/v1/analytics/events`
- Installed via the `setup_analytics` tool; `ZivaAnalytics` autoload registered; SDK byte-identical to the documented source (`godot/0.1.0`).

## Summary

Events are **accepted by the ingest** (`HTTP 202 {"accepted":N}`) but **never stored** — the analytics read API returns an empty store, and the dashboard is empty on every source filter and time range. `setup_analytics` reports "Events received in the last 15 minutes: 0" before and after every attempt. Reproduced from the editor, an exported itch.io web build, and headless runs. It is **not** a payload problem and **not** a dashboard rendering problem: the underlying database has zero events.

## Steps to reproduce (no game code — two requests)

1. **Write** a batch with the project's own ingest key:

   ```bash
   curl -s https://ziva.sh/api/v1/analytics/events \
	 -H 'Content-Type: application/json' \
	 -d '{"key":"zva_ac8wCuQ0ddGrrLXsikugRp79MqpAd5oy","sdk":"godot/0.1.0","events":[
		  {"id":"b8f9c2a1-7d3e-4a55-9c21-0a1b2c3d4e5f","name":"session_start","ts":1795910360000,
		   "session_id":"1a2b3c4d-5e6f-4a1b-8c2d-3e4f5a6b7c8d","player_id":"9f8e7d6c-5b4a-4392-8170-abcdef012345",
		   "source":"player","platform":"Windows","props":{"canary":true}}]}'
   # -> HTTP 202   {"accepted":1}
   ```

2. **Read the store back** (the same API the dashboard uses):

   ```bash
   curl -s -H "x-api-key: <your account api key>" \
     "https://ziva.sh/api/analytics/7ad2612b-b8dd-43d0-a591-0cb286d08c2f/events?since=<ISO8601>"
   # -> {"events":[]}      (polled every 3s for 24s; the event never appears)

   curl -s -H "x-api-key: <your account api key>" \
     "https://ziva.sh/api/analytics/7ad2612b-b8dd-43d0-a591-0cb286d08c2f/stats?range=30d"
   # -> {"eventsInRange":0,"uniquePlayers":0,"activeSessions":0,"series":[{"count":0}, ...30 buckets...]}
   ```

   The `x-api-key` is the account key at `%APPDATA%\ziva\global-data.json` (the plugin's own key). `Authorization: Bearer` / `x-ziva-key` return `401`; `x-api-key` works.

## Expected

The event appears in the store (and the dashboard live feed) within 5–15 seconds.

## Actual

The ingest accepts the batch (`202`) and the event never reaches the store — the DB is empty over all history (`since=1970-01-01` → `{"events":[]}`).

## Why the client is not at fault

- Real game run: the SDK posts and gets `202 {"accepted":3}` (instrumented live run). Queue drains, `dropped=0`.
- **Valid key → `202`; bogus `zva_…` key → `401 {"error":"unknown key"}`** — the ingest validates keys and recognises ours.
- **The ingest schema-validates strictly**: missing/`non-GUID` id, missing `session_id`/`player_id`, missing/`non-snake_case` name, non-object `props` → **`400`** with per-field `issues`. Our real payload passes cleanly. A malformed payload would fail loudly, never silently.
- Tried `source:"player"`, a `player_name`, and `app_version` present — all `202`, all absent from the store.
- Client clock matches the response `Date` header (so `ts` filtering is not hiding events).
- `setup_analytics` is idempotent: clearing `ziva/analytics/{ingest_key,endpoint}` and re-running re-issues the **same** key and the **same** project id — so it is not a key/project mismatch.
- Project name contains hyphens, but the ingest body carries **no project name** (`{key, sdk, events}` only), so the name cannot affect ingestion.

## Reproduced on a second, brand-new project → not project-specific

To rule out anything about this game (its name, path, or project row), I created a
**brand-new empty Godot project** (`cvc_analytics_probe`, no hyphens, new path),
ran `setup_analytics` there (new ingest key `zva_Q5TDb21vpaQ0…`, new project id
`ef395c8b-7096-48fb-b563-cc1a87bffa81`), and ran it once. Identical result:

- `GET /api/analytics/ef395c8b…/events?since=1970-01-01T00:00:00Z` → `{"events":[]}`
- `GET /api/analytics/ef395c8b…/stats?range=30d` → `{"eventsInRange":0,…}`
- POST a canary with the probe's **own** key → `202 {"accepted":1}` → still absent after 18s.

Same SDK (freshly installed, canonical), different name/path/key/project — same
silent drop. So this is **account-wide / backend-wide**, not specific to the game,
the project name, or the project row.

## Request identifiers for tracing

- Recent accepted POSTs (UTC 2026-11-29): see attached `CF-RAY` / `x-ziva-instance` headers from the curl above.

## Impact

Playtest telemetry cannot be collected via Ziva Analytics for this project at all.

## Workaround in place

A stopgap dual-send (`AnalyticsMirror` autoload) mirrors the same events to a self-hosted collector while this is investigated. Ziva's channel is untouched.

## Attachments

- `/export-logs` zip
- tcpdump/curl output of the two requests above (optional)
