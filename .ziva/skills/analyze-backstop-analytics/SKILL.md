---
name: analyze-backstop-analytics
description: Use when retrieving or analyzing Cultists vs. Capitalists playtest telemetry while Ziva's hosted analytics ingest is broken. Covers the stopgap Cloudflare/D1 collector fed by the AnalyticsMirror autoload, read-only retrieval via wrangler, the events table and event/props vocabulary, and reusable analysis recipes (difficulty curve, factions, boss outcomes, run-event impact, tower usage).
---

# Analyzing Playtest Telemetry (the backstop collector)

## Why this exists

Ziva's **hosted** analytics ingest is currently broken: it returns `202 {"accepted":N}` but the store stays empty — proven account-wide on a second, brand-new project (see `BUG_REPORT_ANALYTICS.md` and the `reference-analytics-ingest-accepts-but-dashboard-zero` memory). Until Ziva fixes it, the interim source of truth is the project's **own stopgap collector**.

```
game (PlaytestRecorder)
   |- ZivaAnalytics   -> ziva.sh/api/v1/analytics/events   (BROKEN - keep it wired, it resumes when fixed)
   \- AnalyticsMirror -> Worker cvc-analytics.gi-dev.workers.dev -> D1 `cvc_analytics`.events   <- analyze THIS
```

The mirror dual-sends the identical event set, is suppressed in headless runs and replays (so the data is live play only), and is inert without an endpoint (it has one: `playtest/collector/endpoint`).

## Retrieve (read-only)

Prerequisite: `wrangler` installed and logged in. **Run from `res://tools/analytics-collector/`** (its `wrangler.toml` names the DB), and **always pass `--remote`** — the local D1 is empty.

Fastest: the bundled retrieval + summary script:

```bash
py tools/analytics-collector/analyze.py                 # human summary report
py tools/analytics-collector/analyze.py --json          # dump all events (props parsed) as JSON
py tools/analytics-collector/analyze.py --name wave_completed --since 2026-11-20
py tools/analytics-collector/analyze.py --version release-11-28-26-web-build-fixes-9   # one build only
py tools/analytics-collector/analyze.py --sql "SELECT name, count(*) c FROM events GROUP BY name"
```

> On Windows, `python` / `python3` are often the Microsoft Store stub and fail; use **`py`** (or the interpreter's full path).

Ad-hoc SQL (any read-only SELECT):

```bash
cd tools/analytics-collector
wrangler d1 execute cvc_analytics --remote --json \
  --command "SELECT name, count(*) c FROM events GROUP BY name ORDER BY c DESC"
```

`analyze.py` writes nothing and mutates nothing. It resolves the Windows `wrangler.cmd` shim itself, so it works from any shell.

## Schema — `events` (one row per event)

| column | meaning |
| --- | --- |
| `id` | event GUID (client reuses on retry → `ON CONFLICT DO NOTHING` dedupes) |
| `name` | event name (see vocabulary below) |
| `ts_ms` | client event time, unix ms |
| `session_id` | per game launch |
| `player_id` | random UUID persisted per install |
| `player_name` | playtester handle, when set |
| `source` | `editor` \| `agent` \| `player` |
| `platform`, `app_version` | as sent |
| `received_at` | server receipt, unix **seconds** |
| `props` | **TEXT JSON** blob → use `json_extract(props, '$.<key>')` |

## Event vocabulary (from `PlaytestRecorder`)

| event | key props |
| --- | --- |
| `run_started` | `seed`, `biome`, `playtester`, `debug_tainted` |
| `wave_completed` | `wave`, `interval`, `faction`, `is_boss`, `event_id`, `duration_s`, `kills`, `leaks`, `lives_after`, `offerings`, `scrap`, `corruption`, `rites`, `settlements`, `ledger_reckonings`, `rite_debt`, `settlement_pending`, `rubber_factor`, `tower_count`, `branch_counts`, `avg_kill_depth`, `unscouted_attack_towers`, `counters_spawned/leaked/fired`, `intermission_churn_ratio`, `strategy_flags`, `debug_tainted` |
| `boss_outcome` | `wave`, `boss_id`, `outcome` (`killed`\|`leaked`), `duration_s`, `abilities_used` |
| `settlement_called` | `wave`, `count`, `severity`, `leak_cost`, `corruption`, `rogue_level` (the meter reached its ceiling: the pack is FROZEN, i.e. exactly what the next wave start collects) |
| `reckoning_triggered` | `wave`, `kind` (`corruption`\|`ledger`), `rogue_count`, `severity`, `leak_cost`, `corruption` |
| `grid_overdrawn_called` | `wave`, `overage`, `next_wave`, `draw`, `capacity` (Rigged 2.0 / THE GRID: the Scrap path's feed block tripped — LOAD SHEDDING is sealed and collected on the next clean wave) |
| `load_shedding_started` | `wave`, `rigs` (the outage itself: every rig ran unreliable that wave; a settlement then resets their Jank to baseline) |
| `doctrine_draft_opened` | `wave`, `options` (Phase C / DOCTRINES: the draft of three run-long policy cards opened after a survived reckoning) |
| `doctrine_draft_reminder` | `wave`, `upcoming_wave` (the draft is STILL face-up: one per intermission while it waits — a count here means the pick sat unattended) |
| `doctrine_taken` | `wave`, `doctrine`, `owned`, `settlement_debt` (a policy was sworn; its bill is now standing settlement debt) |
| `run_ended` | `seed`, `playtester`, `outcome`, `reached_wave`, `fatal_unit_id`, `playtime_s`, `peak_corruption`, `rites_drawn`, `settlements`, `ledger_reckonings`, `rogues_killed`, `peak_rogue_level`, `reckonings`, `load_sheddings`, `peak_grid_overage`, `doctrines_taken`, `doctrine_draft_reminders`, `doctrine_debt`, `tower_counts_by_type`, `damage_last_10s`, `dominant_strategies`, `strategy_scores`, `command_digest` |
| `session_start` / `scene_changed` / `heartbeat` / `identify` | SDK auto-events |

Correlate a run by `run_id` (in `wave_completed`/`run_ended` props) or `session_id`. Filter `source = 'player'` to exclude editor/Ziva test runs.

## Provenance — which build did this data come from?

Every event carries **`app_version`**, the build string, so no conclusion is drawn from superseded code:

- **Editor / local runs:** resolved live at startup by `BuildInfo.version()` (`scripts/core/build_info.gd`) as `git describe --tags --always --dirty` — e.g. `release-11-28-26-thisshoulddoit`, or `a4c5611-dirty` on an untagged/uncommitted tree. Automatic; nothing to do.
- **Exported builds (no `.git`):** falls back to `application/config/version`, baked by `tools/stamp_build_version.py`. Run it before an export, or in CI **with the editor closed** (otherwise the editor can overwrite `project.godot`). `--check` is a CI gate.

`analyze.py` prints a `builds:` breakdown; filter with `--version <build>`, or in SQL `WHERE app_version = '<build>'`.

**Never mix superseded data.** Rows received before **2026-11-29** have an **empty** `app_version` (shown as `(pre-versioning)`) — they cannot be attributed to a build. Treat them as historical and restrict balance conclusions to versioned rows.

## Recipes

```sql
-- Health / staleness first: is the channel live and how much data is there?
SELECT count(*) rows, datetime(min(received_at),'unixepoch') first, datetime(max(received_at),'unixepoch') last FROM events;

-- Runs, outcomes, waves reached
SELECT json_extract(props,'$.outcome') outcome, count(*), min(json_extract(props,'$.reached_wave')) lo,
       max(json_extract(props,'$.reached_wave')) hi
FROM events WHERE name='run_ended' GROUP BY outcome;

-- Difficulty curve: mean leaks per wave (the balance signal)
SELECT json_extract(props,'$.wave') wave, count(*) n, avg(json_extract(props,'$.leaks')) mean_leaks,
       max(json_extract(props,'$.leaks')) max_leaks
FROM events WHERE name='wave_completed' GROUP BY wave ORDER BY wave;

-- Boss outcomes
SELECT json_extract(props,'$.boss_id') boss, json_extract(props,'$.outcome') outcome, count(*)
FROM events WHERE name='boss_outcome' GROUP BY boss, outcome ORDER BY boss;

-- Run-event impact: mean leaks on waves a given event was active
SELECT coalesce(json_extract(props,'$.event_id'),'(none)') event, count(*) n,
       avg(json_extract(props,'$.leaks')) mean_leaks
FROM events WHERE name='wave_completed' GROUP BY event ORDER BY mean_leaks DESC;

-- Faction pressure
SELECT json_extract(props,'$.faction') faction, count(*) n, avg(json_extract(props,'$.leaks')) mean_leaks
FROM events WHERE name='wave_completed' GROUP BY faction ORDER BY mean_leaks DESC;

-- Tower usage across finished runs (props holds a JSON object)
SELECT je.key tower, sum(je.value) built
FROM events, json_each(json_extract(events.props,'$.tower_counts_by_type')) je
WHERE name='run_ended' GROUP BY tower ORDER BY built DESC;

-- Brinksmanship: does peak corruption / drawing Rites track survival?
SELECT json_extract(props,'$.outcome') outcome, avg(json_extract(props,'$.peak_corruption')) avg_peak_corruption,
       avg(json_extract(props,'$.rites_drawn')) avg_rites, count(*)
FROM events WHERE name='run_ended' GROUP BY outcome;

-- Per-build outcomes — never pool builds; each row is one shipped version
SELECT app_version, json_extract(props,'$.outcome') outcome, count(*)
FROM events WHERE name='run_ended' GROUP BY app_version, outcome ORDER BY app_version DESC;
```

## Method notes

- **Doctrine engagement is a first-class question, not a footnote**: `SELECT json_extract(props,'$.doctrines_taken') taken, json_extract(props,'$.doctrine_draft_reminders') reminders, json_extract(props,'$.doctrine_debt') debt FROM events WHERE name='run_ended'` — `taken = 0` with any `doctrine_draft_reminder` rows means drafts sat unattended (the Phase C loop was never engaged); high `reminders` per take means the draft panel is being missed.
- `analyze.py` prints: channel health, run funnel + reached-wave stats, the per-wave leak curve, boss outcomes, run-event impact, faction pressure, tower usage, and reckoning frequency. Start there, then drill in with `--sql`.
- wrangler's `--json` wraps results as `[{"results":[...],"meta":{...}}]` → take `[0]["results"]`.
- **Read only.** Never `INSERT/UPDATE/DELETE/DROP/ALTER`, never `wrangler deploy`, never run `d1 execute` without a `SELECT`. This skill observes; it does not change the collector.
- Keep queries bounded (`--since`, `LIMIT`); the table is small today but grows with every run.
- Small samples are noisy: report `n` next to every aggregate and treat single-digit buckets as anecdotal.
- Describe **factors**, don't assert causation (same discipline as the in-game Quarterly Report).
- When Ziva's ingest is fixed, this data still works as a backstop; don't rip the mirror out until the dashboard is confirmed healthy.