# PLAYTEST FINDINGS — the backstop-collector read

**Status: living document.** Started 2026-12-10, re-run **2026-12-11** from the stopgap collector
(`tools/analytics-collector`, D1 `cvc_analytics`, dual-sent by `AnalyticsMirror` while Ziva's hosted
ingest is broken — see `BUG_REPORT_ANALYTICS.md`). Method and vocabulary: the
`analyze-backstop-analytics` skill. **Read only; re-run `py tools/analytics-collector/analyze.py`
before drawing a new conclusion from this file.**

---

## 1. What the data is (and is not)

- Channel **live and complete through 2026-12-11 16:44 UTC** — **5,138 events**; every commit of the
  last two days has its own `app_version` rows, and the two newest runs carry full per-wave logs
  (61 and 34 `wave_completed` rows), so the mirror is delivering whole run streams, not samples.
- **The fresh-run protocol (§5) HAS BEEN EXECUTED.** Nine finished runs carry a `player_name`
  (`derek`, `qa_tester_01`) and `debug_tainted = 0`. Two are on post-systems-week builds
  (`pre-world-overhaul-17-ge0c366e`, `-18-g069970f` — the latter is the **accrual build**).
- Remaining caveat: `source = editor` on all of them (the dev plays from the Godot editor, not an
  export), and 106 of 5,138 rows are `source = player` (all pre-versioning, historical). Treat the
  editor-source, handle-tagged, untainted runs as the real data set — they are versioned, which is
  what the source split existed to protect.
- Runs without waves still dominate launch counts (390 `run_started` vs 22 `run_ended`): captures,
  restarts and per-commit smoke launches, not playtest runs.

### The finished runs (all handles, all untainted)

| received (UTC) | build | seed | reached | fatal | settlements / ledger / rites |
|---|---|---|---|---|---|
| 12-11 16:42 | `pre-world-overhaul-18-g069970f` | 7966094 | **w35** | `rogue_entity` | 2 / 1 / 30 |
| 12-11 02:44 | `pre-world-overhaul-17-ge0c366e` | 7696744 | **w62** | `siege_walker` | 3 / 4 / 114 |
| 12-06 06:31 | `release-12-2-26-1-g8d3990a-dirty` | 3810953 | w44 | `rogue_entity` | 4 / 2 / 0 |
| 12-06 02:00 | `release-12-2-26-dirty` | 7499885 | w36 | `rogue_entity` | – / – / 33 |
| 12-03 00:19 | `release-12-2-26` | 3826428 | w10 | `the_chairman` | – / – / 0 |
| 12-02 01:38 | `release-11-28-26-…-14-g4a27814-dirty` | 6361710 | w10 | `the_prime_dispatcher` | – / – / 0 |
| 11-29 18:58 | `release-11-28-26-thisshoulddoit-dirty` | 6512786 | w31 | `rogue_entity` | – / – / 30 |
| 11-29 17:58 | `release-11-28-26-thisshoulddoit-dirty` | 5179143 | w10 | `the_prime_dispatcher` | – / – / 0 |

(One `w6 quit_to_menu` run is omitted; `–` = the build predates the settlement/ledger telemetry.)

## 2. Difficulty curve — the waves stop threatening before the map stops growing

- Mean leaks per wave across the family stay **~0 from w13 through w61** (`wave_completed`,
  n=3–20 at depth). The spikes: **w23 (0.50, max 5)**, **w24 (0.38, max 4)**, **w32 (0.60, max 5)**,
  **w37 (1.12, max 9)**, **w38 (0.88, max 7)**, and the deepest: **w56 (2.00, max 4, n=2)**,
  **w57 (2.50, max 5, n=2)**.
- So the "waves don't matter" reading holds *through w55*; past w55 the newest runs start leaking
  again — and the newest deaths are different in kind:
  - the **w62 run died to a `siege_walker`** — the first deep death to a *regular wave unit*
    (Breakthrough + armored), not a collector. The wave curve is doing something again at depth.
  - the w35 accrual-build run died to the **settlement** (§7) — by design.
- The three older deep deaths (w36, w44, w31) were all `rogue_entity`; in those builds the ledger was
  the only thing that could kill a wide build. That is now **not** the only failure mode, which is
  the first evidence the late-wave ramp (R14) is landing.

## 3. Bosses, factions, events

- **Boss leaks: `the_prime_dispatcher` 4/28 — still the clear leaking boss** (air + spawners).
  `the_chairman` 2/28, `the_disruptor` 1/30; `the_raider` and `the_holding_company` 0. All five have
  10+ kills (killed: disruptor 29, raider 26, chairman 26, dispatcher 24, holding company 22).
- **Faction pressure (mean leaks/wave): swarm_syndicate 0.34 > hostile_takeover 0.20 >
  iron_board 0.19 ≈ skyline_logistics 0.19 > coalition 0.16.** Same order as the first read.
- **Run events while active:** `supply_shock` 0.45 and `corporate_audit` 0.31 top the list (n=11–13,
  as before — the two pressure debuffs), then `market_correction` 0.18, `salvage_bloom` 0.15; the
  rest sit at ≤ 0.11. Directional only; an event landing on an already-spiky wave cannot be
  separated here.

## 4. Tower usage across finished runs (the authoring-priority signal)

Built across the 9 handle-tagged runs: `hexed_nail_gun` 147 · `tentacle_storm_drain` 100 ·
`gutter_ritual_circle` 93 · `substation_effigy` 92 · `chanting_choir` 83 · `rust_censer` 78 ·
`watcher_in_the_billboard` 69 · `fever_shrine` 68 · `dead_air_altar` 63 · `the_congregation` 50 ·
`tithe_box` 35.

Authored so far: nail gun, choir, congregation. **Suggested authoring order for the remaining eight**
(most-built first — `gutter_ritual_circle` and `substation_effigy` are within 1 build of each other):
**tentacle_storm_drain → gutter_ritual_circle → substation_effigy → rust_censer →
watcher_in_the_billboard → fever_shrine → dead_air_altar → tithe_box.** Caveats: pooled builds, one
dev's style, a carpet builder inflates every count; adjacency, not rank precision. (`branch_counts`
is in `wave_completed` if a branch-depth signal is ever wanted.)

## 5. The fresh-run protocol (executed 2026-12-10/11 — keep doing it)

The protocol produced the §1 table. What it asked, and what happened:

1. ≤ **Launch from the Main Menu** with a versioned `app_version` — ✅ (all recent runs are
   commit-tagged).
2. ≤ **Set the Playtester Handle** — ✅ (`derek`, `qa_tester_01` on every recent run).
3. ≤ **3+ runs, one to w25+ and one Reckoning** — ✅ exceeded: w62 (3 settlements, 4 Ledgers,
   114 Rites) and w35 on the accrual build (2 settlements, 1 Ledger, 30 Rites).
4. ≤ **No cheats** — ✅ `debug_tainted = 0` on every handle-tagged run.
5. ≤ **Clean quit** — ✅ all `run_ended` events present.
6. ≤ Repeat per build when balance changes; the analysis re-runs §2–§4 queries per `app_version`.

## 6. The W62 log (seed 7696744) — the pre-fix deep run, in the collector

The full deterministic export that drove the 2026-12-10 report block in [`COMPLETED.md` §14.3](COMPLETED.md#14-the-systems-week-and-the-dev-report-turn-shipped-record). In the
collector it is the 02:44 run: reached **w62**, `lives_depleted` to a **`siege_walker`**, 61 waves
logged, playtime 2,341 s, peak Rogue level 9, 15 Rogues killed.

- Its own `StrategyTracker` flagged **`cap_dodging` on 20 waves (w42–61)** — the run spent the entire
  back half parked under the meter ceiling, drawing Rites to keep the call away. The event log's
  per-wave blocks show `rite_debt` reaching **336** with **6 draws per intermission** while leaking 0.
- That is the exploit the settlement-accrual change closes ([`COMPLETED.md` §14.3](COMPLETED.md#14-the-systems-week-and-the-dev-report-turn-shipped-record)).

## 7. The accrual build's first run (seed 7966094, w35) — the clock fires, verified live

The first handle-tagged run on `pre-world-overhaul-18-g069970f` (2026-12-11 16:42, attached
"Copy Run Log"). It drew **30 Rites (3 per intermission through the deep waves)** — the same spending
behaviour that dodged forever on the old build — and the settlement fired anyway:

| wave | event | detail |
|---|---|---|
| 25 | `settlement_called` | severity 0, leak 3 — the warning shot |
| 26 | `reckoning_triggered` (corruption) | 2 Rogues collected, leak 3 each |
| 32 | `reckoning_triggered` (**ledger**) | 2 Rogues, severity 1 — the standing debt |
| 34 | `settlement_called` | **severity 4, leak 5** — `corruption_at_start: 18` |
| 35 | `reckoning_triggered` (corruption) | **7 Rogues collected** → leaks → `lives_depleted`, fatal `rogue_entity` |

- **The call at w34 fired while the standing meter was only 18** — the clock (accrued corruption)
  reached the line, not the visible meter. Under the old model this run parks forever.
- **A/B on the flag:** the pre-fix w62 run was `cap_dodging` on 20 waves; this run (same spend
  pattern) is **flagged on none**. Across all history, `cap_dodging` flagged **8 sessions** — the
  dodge was not an edge case.
- Severity followed the debt as designed: 2 Rogues at severity 4 with leak 5 each means ~4 breaches
  end a 20-life run — the pack was correctly sized to the bargains the run had taken.
- Human read: 35 waves / 82 min, and the run **lost to its own bill, not to boredom**. This is the
  intended shape of a deep death on the accrual build, and the first live datapoint for "the reckoning has a clock"
  ([`COMPLETED.md` §14.3](COMPLETED.md#14-the-systems-week-and-the-dev-report-turn-shipped-record)).

---

## Method notes

- `analyze.py` prints channel health, run funnel, per-wave leak curve, bosses, run-event impact,
  factions, tower usage. Drill in with `--sql "SELECT …"`; rows above came from `run_ended`,
  `wave_completed`, `settlement_called` and `reckoning_triggered`.
- **Read only. Never write to the collector.**
- Small samples are noisy: report `n`; single-digit buckets are anecdotal; describe factors, not
  causation (same discipline as the in-game Quarterly Report).
- Filter by `app_version` for balance claims; pre-2026-11-29 rows carry an empty version.
