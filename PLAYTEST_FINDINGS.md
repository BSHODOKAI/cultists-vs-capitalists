# PLAYTEST FINDINGS — the backstop-collector read

**Status: living document.** Written 2026-12-10 from the stopgap collector (`tools/analytics-collector`,
D1 `cvc_analytics`, dual-sent by `AnalyticsMirror` while Ziva's hosted ingest is broken — see
`BUG_REPORT_ANALYTICS.md`). Method and vocabulary: the `analyze-backstop-analytics` skill. **Read only;
re-run `py tools/analytics-collector/analyze.py` before drawing a new conclusion from this file.**

---

## 1. What the data is (and is not)

- Channel live; **4,837 events** on 2026-12-10, window ending that day.
- **Source split: 106 `player`, 4,731 `editor`.** Every run that reached past wave 13 was an *editor*
  session — the dev's own playtests (and agent captures, which are launch-only). **No versioned
  player-source run exists yet.** The three player runs are all pre-versioning (empty `app_version`,
  received before 2026-11-29): historical, no balance conclusion may rest on them.
- Runs without waves: **379 `run_started` vs 20 `run_ended`** — most launches are captures/restarts,
  not playtest runs. The launcher/session line dominates recent builds: the whole
  `pre-world-overhaul-*` family (the branch this document was written on) has **zero
  `wave_completed`** — it is launch-only sessions so far.
- **Depth lives in the Dec-2 family** (`release-12-2-26%`): ~190 `wave_completed`, **3 `run_ended`**.
  The numbers below are that family unless stated; treat everything as **anecdotal and directional**
  (single-digit buckets, one dev's play style).

## 2. Difficulty curve — the waves stop threatening before the map stops growing

- Mean leaks per wave are **near zero through the teens and twenties** (`release-12-2-26%` family),
  with spikes at **w32 (0.75)**, **w37–38 (1.29 / 1.00)** and the deepest single run leaking 4–5 at
  w56–57 (n=1).
- Tower counts at those depths: **76–95 towers by w45–50, 105–116 by w51–55** — the deep player wins
  by width (diverse carpet), and the §7 cost escalations are the only lever resisting it.
- **Neither deep run was killed by a wave.** Both ended `lives_depleted` to a **`rogue_entity`** — the
  settlement cycle's collectors — at **w36 (peak corruption 125, 33 Rites drawn)** and
  **w44 (peak corruption 150, 4 settlements, 2 ledger reckonings, playtime 3,109 s)**. The wave curve
  is not what ends a run today; the ledger is.
- The third family run ended `boss_leaked` at **w10 (`the_chairman`)** — a 174-second run, the
  first-boss wall.

## 3. Bosses, factions, events

- **Boss leaks (all versions): `the_prime_dispatcher` 4/25 — the clear leaking boss** (air + spawners).
  `the_chairman` 2/24, `the_disruptor` 1/28, others 0. Kills: disruptor 27, raider 22, chairman 22,
  dispatcher 21, holding company 19.
- **Faction pressure (mean leaks/wave): swarm_syndicate 0.36 > hostile_takeover 0.23 >
  iron_board 0.22 > skyline 0.18 > coalition 0.09.** Swarms leak most; the Coalition interval is the
  calm one.
- **Run events while active:** `corporate_audit` 0.36 and `supply_shock` 0.30 top the list (n≈10 each);
  seven events sit at 0.00–0.10. Directional only — an event firing on an already-spiky wave cannot be
  separated from the wave here.
- **Reckonings: 44 triggered, mean severity 1.1** — the collection is mostly a *level-1* event in
  practice (the debt clamp and first-contact softening are doing their job). The two deaths above are
  the exceptions, not the norm.

## 4. Tower usage across finished runs (a rough build-priority signal)

Built across the 20 finished runs: `hexed_nail_gun` 117 · `tentacle_storm_drain` 86 ·
`substation_effigy` 77 · `gutter_ritual_circle` 76 · `chanting_choir` 68 · `rust_censer` 63 ·
`watcher_in_the_billboard` 56 · `dead_air_altar` 54 · `fever_shrine` 54 · `the_congregation` 40 ·
`tithe_box` 28.

Authored so far: nail gun, choir, congregation. **Suggested authoring order for the remaining eight**
(most-built first, so the models land where they are seen most): **tentacle_storm_drain →
substation_effigy → gutter_ritual_circle → rust_censer → watcher_in_the_billboard →
dead_air_altar → fever_shrine → tithe_box.** Caveats: pooled builds, one dev's style, and a carpet
builder inflates every count — treat adjacency, not rank order precision.

## 5. The fresh-run protocol (needed before the next conclusion)

The gap this document cannot close is **versioned play on the current build**. Protocol:

1. **Launch from the Main Menu** (not a scene jump) so the run is a real session with a versioned
   `app_version`; confirm the build string in the log.
2. **Set the Playtester Handle** on the Main Menu (persisted; identifies the runner).
3. Play **at least three runs**; aim for one to reach **wave 25+** and to *meet a Reckoning* (draw
   Rites deliberately in one of them — the settlement cycle is the thing with the least data).
4. **No F3 cheats / `--start-*` overrides** — they set `debug_tainted` and the run is then excluded
   from balance reads.
5. Quit via **Quit to Main Menu or window close** so `PlaytestRecorder` saves the run JSON; a killed
   process records nothing.
6. Report back; the analysis re-runs the §2–§4 queries per build.

## 6. The dev's own deep-run log (seed 7696744, full deterministic export, ~180 k lines)

A complete command-log export from a run that reached **wave 57** — read from its per-wave blocks
(`rite_debt_at_start`, `intermission_actions`, `strategy_flags`, `towers_by_type`, leaks).

- **The exploit, self-reported by the game: `strategy_flags: ["cap_dodging"]` at w57.** The run's
  `rite_debt_at_start` was **336**, with **6 Rite draws every intermission** while it leaked **0**,
  held **89 towers**, and logged `unscouted_attack_towers: 29` and 43 director counters spawned. The
  standing meter stayed parked under the ceiling for dozens of waves *because* the draws kept
  spending it — the exact "spam spend to keep the Rogues away" behaviour the dev reported.
- **This is the evidence behind the settlement-accrual fix** (ROADMAP §14 report block): the call now
  follows Corruption ACCRUED since the last settlement, which a draw cannot take back — so a w57 of
  this shape is no longer reachable.
- **The "boredom" profile is in the same blocks:** 0 leaks against a 89-tower carpet with 43
  counter-units bought — the director's counter-picks are being built and eaten. Any future potency
  lever (§16 district identity, §14.7) has to change THAT line, not the budget.

---
