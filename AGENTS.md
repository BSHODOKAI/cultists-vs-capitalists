# AGENTS.md — Cultists vs. Capitalists

**Project:** Endless-mode, orthographic-isometric, axial hex-grid tower defense in Godot 4.7 (typed GDScript, Forward+ renderer). A scrappy Lovecraftian cult (mysticism + salvaged junk) defends its Sanctum against sleek, sponsor-branded cyberpunk corporate warlords across a procedural urban metropolis.

---

## 1. Core Loop & Run State Machine

- **Simulation Clock (`SimClock` Autoload — `res://scripts/core/sim_clock.gd`):**
- Fixed-timestep **30 Hz** (`TICK_DELTA = 1.0 / 30.0`) simulation clock.
- All gameplay logic ticks from `SimClock.tick`, never from `_process(delta)`, ensuring pause (`P`) and speed multipliers (`1x / 2x / 3x` via `Q / W / E`) are deterministic.
- 3D visuals interpolate smoothly between ticks using `SimClock.interpolation_alpha`.
- **Run Coordinator (`GameState` Autoload — `res://scripts/core/game_state.gd`):**
- Finite State Machine: `RUN_SETUP -> INTERMISSION -> WAVE_ACTIVE -> INTERMISSION ...`
- Boss waves transition `WAVE_ACTIVE -> POST_BOSS -> INTERMISSION`.
- Any state can transition to `GAME_OVER`.
- Records a deterministic `command_log`, `event_log`, and `spend_log`, supporting full deterministic replay via `GameState.replay_command_log(seed, commands, total_ticks)`.
- **Path & Base Defense:**
- Enemies spawn at the far end of the procedurally generated hex path (`path_hexes[path_hexes.size() - 1]`) and walk toward the player's Cult Sanctum base at `path_hexes[0]`.
- **Air units** follow the same path at `HexMath.AIR_ALTITUDE = 1.8` (ignoring ground blockers and ground-only towers; targeted only by air-capable towers).
- A leaked enemy costs lives (`leak_cost`, default `1`). Lives start at **20** (`STARTING_LIVES`).
- A leaked **Boss** triggers an immediate `GAME_OVER`. Reaching `0` lives triggers `GAME_OVER` and emits a `LossReport`.
- Boss waves arrive every **5** waves from wave **10** (`10, 15, 20...`; `waves_per_interval = 5`, `first_boss_wave = 10`). When the boss is slain and all wave enemies are cleared, the path extends in `POST_BOSS`.
- **The Corruption Settlement cycle (see §5):** the meter is a *cycle*, not a threshold to park under. It **fills** (Rite-tower kills, Revealed purchases, run events), is **called** when the Corruption it has **accrued since the last settlement** reaches its ceiling (sealed — the call can no longer be undone), is **collected** at the next wave start as Rogue Entities scaled by the settlement debt signed *this cycle*, and then **settles**: Corruption, its accrued clock, and the debt reset to `0`. Spending Corruption lowers the standing meter but never the accrued clock, so it cannot defer the call; only Penance pays the clock down. Relief is earned by meeting the bill. The design principle lives in [`DESIGN_BIBLE.md`](DESIGN_BIBLE.md) §2.1.
- **Towers have NO HP in v1.** Enemies interact with towers by disabling (`TowerDisable`), suppressing fire rate (`RangedSuppress`), negating Corruption bonuses (`AntiMagicAura`), or channeling to convert them (`TowerConvert`, `LeveragedBuyout`).
- **Run Events (see §8):** pseudo-random events fire every `3..7` waves, drawn from a shuffled deck of Event cards (never advertised before they happen). They include buffs and debuffs. The classic "Stars Are Right" (+20% Revealed damage, +10% budget) is now one buff card among many rather than a fixed every-5th-wave event.

---

## 2. Currencies & Economy

All player currency spending must route through the single choke point `GameState.spend(currency, amount, reason)`.

- **Offerings (`Start: 150`):**
- Used to build Offerings-cost base towers (8 of the 11 archetypes), unlock `REVEALED` T3/T4 upgrades, perform global **Penance** (`40 Offerings -> -5 Corruption`), and cleanse enemy tower conversions early (`50%` of base tower cost).
- Earned from enemy kills (`round(unit.cost * 1.0)`, boosted by `dark_patron` up to +30%) and `tithe_box` passive income (`+2 Offerings` per 5 s — trimmed from `+4`, since passive income is a *secondary* faucet; kills are the earned one). Run-Event currency grants (`dark_patron_grant`, `black_market_haul`, `cargo_cult_windfall`) were likewise trimmed ~40-50%, because `scale = 1 + instant_scaling_per_wave * (wave-1)` made them balloon late.
- **Scrap (`Start: 40`):**
- Used to build Scrap-cost base towers (`watcher_in_the_billboard` [70 Scrap], `substation_effigy` [50 Scrap], and `rust_censer` [40 Scrap]), unlock `RIGGED` T3/T4 upgrades, perform tower **Maintenance** (`15 Scrap -> -10 Jank`), and pay `solvent_tank` wave upkeep (`4 Scrap/wave`).
- Dropped by killed enemies (`scrap_value` defaults to `round(cost * 0.5)`, overridable per unit such as `sponsor_mech = 12`, boosted by `scrap_collector` up to +75%).
- **Selling Towers:**
- Refunds **70%** (`DEFAULT_SELL_REFUND_RATIO = 0.70`) of total Offerings and total Scrap invested in that tower.

---

## 3. Tags, Resistances & Crowd Control Diminishing Returns

- **Damage Tags (`PathConstants.DamageTag`):**
- `KINETIC (0)`, `CORROSIVE (1)`, `PSYCHIC (2)`, `VOID (3)`, `ELECTRIC (4)`.
- **Unit Tags (`PathConstants.UnitTag`):**
- `GROUND`, `AIR`, `FAST`, `FRAGILE`, `ARMORED`, `SHIELDED`, `CLOAKED`, `SWARM`, `HEALER`, `SPAWNER`, `SUPPORT`, `AURA`, `HACKER`, `ELECTRIC`, `ANTI_MAGIC`, `CYBERNETIC`, `TANK`, `RANGED`, `BOSS`.
- **Resistances:**
- Per-`DamageTag` multipliers on `UnitData.resistances` (`0.75` = takes 25% less damage; `1.25` = takes 25% more damage).
- **Boss Immunities & Reductions:**
- Bosses are immune to flee, confusion, displacement (knockback/drag), root, and conversion. **A Congregation blocker's `hold` is an immobilise, so it falls under this too:** a boss is never held by a blocker — it walks through the wall (`CombatUnit.is_blocker_immune()` = `has_breakthrough or is_boss()`; Breakthrough also crushes blockers on contact, a boss does not). Without this a slow ground boss whose flat anti-blocker damage cannot out-clear an upgraded wall's 10 s respawn would softlock its wave forever behind the wall.
- Slows and damage-over-time (DoT) effects apply to Bosses at **50% strength** (`BOSS_SLOW_AND_DOT_STRENGTH = 0.50`).
- **Crowd Control Diminishing Returns (`CombatUnit.cc_lock_counts`):**
- Hard CC is tracked per enemy across 4 categories: `"fear"` (flee + confusion reverse-walk), `"root"`, `"stun"`, and `"displacement"` (knockback/drag).
- Each category allows at most **3 locks** (`CC_MAX_LOCKS_PER_CATEGORY = 3`) with multipliers: **1st = 100%**, **2nd = 50%**, **3rd = 25%**, **4th+ = 0% (permanently immune to that category)**.
- Continuous and timed movement **slows** (`drain_slow`, `flood_slow`, `timed_slow`, `fear_stacks` slow) are exempt from diminishing returns.
- **Displacement attacks never waste a knockback on an immune mob.** A tower whose attack displaces (`propane_pulse` knockback, `deep_grasp` drag) is flagged via `TowerBehaviorRegistry` (`applies_displacement`) and `TowerInstance.applies_displacement()`; its primary-target selection prefers a unit that is **not** displacement-immune (`CombatUnit.is_displacement_immune()` — a Boss, or a unit past its 3x budget), falling back to an immune unit only when nothing displaceable is in range. An AoE pulse still damages immune units in its ring; it simply does not attempt to move them.

---

## 4. Hex World & Procedural Path Growth

- **Coordinate System (`HexMath` & `HexGrid`):**
- Sparse Dictionary-based pointy-top axial hex grid `(q, r)` with 6 directions (`HEX_SIZE = 1.0`). No fixed map bounds.
- All gameplay logic uses axial hex coordinates and integer hex distances (`HexMath.distance`). Never use world or pixel distances in gameplay code.
- Terrain is `BUILDABLE` or `BLOCKED` (~12% `BLOCKED_TERRAIN_FRACTION`), generated lazily in chunks (`CHUNK_RADIUS = 8`) deterministically from `run_seed + chunk_coord`, independent of chunk load order. Chunks containing path hexes, towers, or reserved preview hexes are pinned and cannot unload.
- **Initial Path & Growth Lifecycle (`PathGenerator`):**
- Initial path starts at the player's base (`Vector2i.ZERO`, path index `0`) and extends `INITIAL_PATH_LENGTH = 18` hexes to the initial spawn hex.
- **Preview (`PREVIEW_LEAD_WAVES = 2`):** Generated at the intermission before wave `8, 13, 18...` (2 waves before each boss). Immediately reserves `ghost_path_hexes` and any hex in the 2-hex build zone *only* of the previewed extension.
- **The route decision HOLDS the wave (`ForkDecisionPanel`).** When the preview is a fork the run is standing at a fork in the road, and the lane the drop cuts — plus the towers it crushes — depends on the pick, so the wave **waits for it**: `GameState.is_fork_decision_pending()` is true until a route is held and `start_wave()` refuses on the PLAYER's gesture (`request_start_wave()` — logging `wave_start_blocked_by_fork_decision`, emitting `fork_decision_attention_requested("wave_blocked")`) instead of launching with a route nobody chose; `start_wave()` itself stays unconditional so replays, balance harnesses and the debug panel still run (gating it stalled every ablation preset at wave 18). The decision is presented in the left rail as **two lines per route** and **ONE COLOUR PER ROUTE** (`VisualThemeData.fork_route_color`, shared by the map ribbon, the map label, the card, its `Hold <route>` button, the intel line and the announcing banner, so "Route B" is the pink road everywhere it appears) — the route's name plus whether the drop currently holds it, what it is (`New lane · 12 hexes, joins 3 hex from base` / `Lane 2 · +12 hexes past its end`) and what it costs (`Crushes 2 → +140 Off / +30 Scrap`, or `Crushes nothing`); the crossroads and rubble detail lives in the card's tooltip. Route hues are picked to be free of the map's own vocabulary (crossroads GOLD, build zone GREEN, condemned towers RED), because a route drawn in a colour the field already uses reads as that thing. Per-card **Show** centres the camera deliberately; **picking a route never moves the camera** (the old "Focus" button teleported it without being asked). Picking anywhere — the card's `Hold <route>` (`request_confirm_fork_route`) or the route on the map (`request_select_fork_candidate`) — holds it, hides every alternative from the map, minimizes the panel to a one-line bar, and releases the wave; `request_reopen_fork_decision()` brings the question (and the hold) back. The confirmation is **UI state only** (`_fork_route_confirmed`): the simulation always holds a selected candidate and `is_replaying` bypasses the hold, so a recorded log that never picked a route still replays exactly.
- **Commit:** Happens once after each boss wave in `POST_BOSS` (only when the boss is dead and no enemies remain). Commits the *exact* previewed extension (`10..16` hexes, `MIN_EXT..MAX_EXT`) from the spawn end.
- **Minimum lane length (`MIN_LANE_LENGTH_FLOOR`, `0` = auto):** every lane must reach the run's ORIGINAL path length (`INITIAL_PATH_LENGTH = 18`, captured in `PathGenerator.initial_path_length`). A new fork lane is `(join_index + 1) + extension`, so the fork search lengthens the extension and, when needed, **raises its join index** (branching further from the base, sharing more of the mature route) rather than committing a lane that is a shortcut to the Sanctum. The floor is relative to the ORIGINAL length, not the grown main lane. A lane that would still be too short is refused by `_search_new_lane_fork_candidates`.
- **Hard Constraints (H1–H5 — never relaxed):**
- **H1:** Single non-branching chain; no hex visited twice.
- **H2:** Corner spacing: at least `2` straight (non-corner) hexes between consecutive corners, including across the join with the existing path; allowed turns are `±60°` and `±120°`.
- **H3:** Separation: no path hex may be adjacent to a non-consecutive path hex (at least 1 buildable hex separates distinct stretches).
- **H4:** No dead ends / self-trapping: 2-extension DFS lookahead confirms a valid escape path exists from the new spawn end.
- **H5:** Never uses `BLOCKED`, tower-occupied, or reserved hexes. **One exception — CONDEMNATION:** when *no clean route exists at all* (the spawn end is carpeted with towers and/or walled by rubble), a final fallback (`_search_condemn_candidates`) may route through tower and `BLOCKED` hexes. The commit then clears them: towers are crushed into the lane-0 kill bounty pool (`crush_towers_on_hexes`, `condemn_bounty_ratio` = **70%** of invested value, `TowerBalanceData.DEFAULT_CONDEMN_BOUNTY_RATIO`), rubble is cleared via `HexGrid.set_terrain_override` (persists across chunk reloads). Reserved hexes — **including the Sanctum base footprint** — are NEVER condemned, and bulldozing is capped at `CONDEMN_MAX_HEXES = 8` with a per-hex score penalty (`SCORE_CONDEMN_PENALTY_PER_HEX`) so the least destructive route wins.
- **Overlap Hexes:**
- Unoccupied, buildable, non-path hexes within hex distance `2` of path hexes from at least two distinct stretches (path indices differ by `>= PASS_GAP = 6`).
- Extensions require `>= OVERLAP_MIN (3)` new overlap hexes (soft max `8`), with ordered fallbacks: lower `OVERLAP_MIN` to `0` -> reduce extension length (`3..11`) -> **condemn obstacles** (route through towers/rubble and clear them on commit) -> skip growth and log error.
- Exposes UI hooks: `ghost_path_hexes`, `preview_overlap_hexes`, and `persistent_overlap_hexes`.

---

## 5. Towers, Upgrade Trees, Corruption & Jank

All 11 cult towers live in `res://data/towers/*.tres` and their upgrade resources (`11 x [1 T2 + 2 T3 + 2 T4]`, plus the optional Rite branch below, for 77 total) live in `res://data/upgrades/*.tres`. A full human-readable accounting of every tower and node lives in [`TOWERS.md`](TOWERS.md).

- **Placement & Adjacency Rules:**
- 1 hex per tower on a `BUILDABLE`, non-path, non-reserved, unoccupied hex within hex distance `<= 2` of the committed path.
- **Exception:** `the_congregation` (`range_hexes = 1`) **must be placed directly adjacent (`hex_distance == 1`)** to a committed path hex.
- **Upgrade Tree & Branch Locking:**
- `T1 (base) -> T2 (shared, 0.6x base cost) -> fork: REVEALED T3 (1.0x) -> T4 Capstone (1.8x) OR RIGGED T3 (1.0x) -> T4 Capstone (1.8x)`.
- **All 11** towers carry a **third, optional RITE branch** (`rite_t3_upgrade` / `rite_t4_upgrade`, `UpgradeNode.Branch.RITE = 3`) locked to the other two exactly the same way. Damage is meaningless on the towers with no attack of their own (`fever_shrine`, `the_congregation`, `tithe_box`, `dead_air_altar`), so the branch scales whatever stat the tower actually has: `UpgradeNode.corruption_scaled_stat` is a dictionary of additive per-point-Corruption bonuses keyed by stat name (`"damage"` folds into the older `corruption_scaled_damage` field; `"aura_fire_rate"`, `"income"`, `"summon_hp"` and `"slow_aura"` cover the support/control towers). `TowerSystem.get_rite_stat_multiplier(tower, key)` returns `1.0` when a tower carries no such scaling, so every call site multiplies unconditionally.
- The T3 fork is **exclusive**: choosing any one branch permanently locks the other **two** for that tower. The lock is checked **before** the tier-order guards so a locked branch reports `branch_locked_to_<branch>` rather than a misleading `requires_t2_first` (the player would otherwise be told to buy a T2 they already own).
- **Revealed Upgrades:** Paid in **Offerings**; add global **Corruption** (`T3 +4`, `T4 +8`) — so taking the eldritch branch is also a step toward your own settlement, never a free upgrade.
- **Rigged Upgrades:** Paid in **Scrap**; set that tower's **Jank** (`T3 -> 10%`, `T4 -> 25%`).
- **Rite Upgrades:** Paid in **Rites** (`Currency.RITES = 2`) at flat cost `T3 = 1`, `T4 = 2` — deliberately NOT base-cost multiples, since Rites are a scarce Corruption-derived currency and scaling them by an Offering cost is meaningless. They add **no Corruption and no Jank**: the price was already paid when the Rites were drawn (Corruption + permanent Attention). Their signature is `UpgradeNode.corruption_scaled_damage` (additive damage per point of current Corruption, consumed via `TowerSystem.get_rite_corruption_multiplier()`), i.e. the branch turns the danger meter into a damage stat. Rites are **never refunded** on sell (`sell` refunds Offerings and Scrap only), so drawing power and then liquidating cannot launder Attention away. Every Rite node also **feeds the meter on its kills** (`corruption_per_kill`, read generically through `TowerInstance.get_behavior_param_sum()`), so the branch's price and its power are the same currency: a Rite tower accelerates its own damage *and* the settlement that punishes it. Some nodes also pay a bounty on the kill (`rite_offerings_per_kill`, `rite_scrap_per_kill`). Because the params are read **by name rather than by behaviour id**, adding a new Rite node requires no new branch in the kill code.
- **Corruption (Global `0..100`, +25 per held Reservoir):**
- Corruption is a **staged ladder**, not a 0-to-death cliff (`TowerBalanceData.corruption_stages`, read via `TowerSystem.get_corruption_stage*`). The active stage is the highest whose `threshold <= Corruption`:
- `0` **Taint** — Revealed towers deal `+0.25%` additive damage per point, **no penalty** (so the first Revealed node is safe to take).
- `25` **Omens** — payoff ramps to `+0.30%/pt`; still no penalty (the stage announces itself at wave start).
- `50` **Whispers** — `+0.35%/pt`; `10%` chance at wave start one random Revealed tower misfires (disabled that wave).
- `75` **Withering** — `+0.40%/pt`; `20%` misfire.
- The payoff **ramps** with the stages, so the climb is rewarding before it is deadly, and REACHING a rung the run has not announced yet emits `GameState.corruption_stage_changed` so `TelegraphLayer` announces it (the "omen"). The announcement is throttled to **first contact** (`_last_corruption_stage_index` tracks the deepest rung announced): the Settlement cycle walks this same ladder every cycle, so the retreat after a collection and the next climb back through a known rung must stay quiet rather than re-teach the player every few waves. Damage stacks additively with Stars Are Right `+20%`; negated within 2 hexes of a `compliance_officer`.
- **The ceiling IS the call — measured on ACCRUED Corruption, not the standing meter.** `TowerSystem.cycle_accrued` counts Corruption that has LANDED since the last settlement (gains only: a feed against a full ceiling accrues nothing, and a Rite draw never takes an accrued point back — the "spam spends to keep the Rogues away" exploit the clock exists to close). When the accrued clock reaches the line (`corruption_rogue_entity_threshold = 100`, `+25` per held Corruption Reservoir) *during a wave* it seals the settlement (`TowerSystem.is_settlement_called()`) and freezes the promise (count + per-leak cost), so the HUD can never announce a different pack than the one that spawns. At the **next wave start** it is collected: hostile **Rogue Entities** (`res://data/units/rogue_entity.tres`: base 550 HP, speed 1.25, 25%–50% all-damage resistance, `Breakthrough`, `TowerDisable` every 5s, `leak_cost = 3+`) spawn scaled by the debt signed this cycle, and the account **settles** — Corruption and the accrued clock reset to `0`, Rite debt resets to `0` (`settlement_resets_corruption`), and the Rogues' kill level is written down (`rogue_entity_level_settle_kept_ratio`). A sealed call cannot be talked down, and no spend can un-call it; the only levers are to stop feeding the clock and to pay **Penance**.
- Rogue Entities level up `+1` every time one is killed (`1.28^level` HP compounding via `ROGUE_ENTITY_HP_SCALE_PER_KILL` + wave scaling) and spawn in multiples (`1..5`) as Rogue level and wave number rise. **That level is CYCLE-scoped, not run-scoped:** a meter settlement writes it down, so the pack a cycle faces is sized by the debt actually signed (severity) and the run's depth — never by every Rogue the run has ever killed. Without this the ratchet is driven by *surviving* (each cleared pack arms a worse one: `1.28^(kills)` compounding while the pack's size also scales with the level), and a long run eventually meets an unwinnable pack it did nothing to deserve. THE LEDGER deliberately does **not** write it down (it settles nothing).
- **Penance:** Pay `40 Offerings` to reduce Corruption by `5` AND pay the accrued clock down by `5` (the cycle's coin lever — the one deferral, and it adds no debt).
- **Rite branch visibility:** the Rite T3 card is **hidden until the cult has received its first Rite** (`TowerSystem.has_ever_drawn_rite()` — holds one, or `rites_drawn_total > 0`). On every tower from wave 1 it was a dead button (0 Rites drawn) and spoiled the branch. Spending the Rite does **not** re-hide it: the T3 choice is permanent, so a committed player must still see what comes next.
- **Rites & the Settlement (the price of power):**
- **Rites** are Corruption *spent as a resource*. Drawing a Rite costs `10 Corruption` (`RITE_CORRUPTION_COST`) and banks `1 Rite`. The sink for Rites is the third tower branch.
- Rites are drawable from **Corruption alone** — gating them behind a Corruption Reservoir site meant the branch could die to map RNG (some seeds never rolled a Reservoir, or the player never held one), which is the accidental dead branch the decoupling removes. A held Reservoir is now a **bonus**: it lowers the per-Rite Corruption cost (`ObjectiveData.rite_cost_discount`, `4` by default, aggregated under `max_rite_cost_discount = 6`) and raises the ceiling `+25` (aggregated under `max_corruption_cap_bonus = 50`). Under the cycle model those two bonuses mean a **longer cycle** and **more bargains per fill** — never a heavier bill.
- **Drawing deepens a cycle — it can no longer defer one.** Each draw adds settlement debt equal to the Corruption it *paid* (`settlement_debt_per_corruption = 1.0`), so `10` debt per undiscounted Rite. Debt accrues *since the last settlement* and scales how bad it is (`RITE_DEBT_PER_ROGUE_LEVEL = 25` per extra level). Because debt follows **value drawn** rather than signature count, a Reservoir's discount is an honest efficiency (more power per point of rot), never a hidden penalty.
- **THE SETTLEMENT has four rules, and all four matter:**
  1. **The call is sealed at the line.** The accrued clock reaching the line ends the cycle: the pack is frozen at the call and collected at the next wave start. Spending Rites cannot move the clock at all — there is no last-second undo, and no spend can un-call.
  2. **Debt decides how bad it is, not whether it comes** — it adds levels (HP, speed, resistances, leak cost, kill reward) and spawn count, clamped to `MAX_ROGUE_ENTITY_SPAWN_COUNT = 8`.
  3. **The settlement clears the account.** On collection, Corruption resets to `0`, Rite debt resets to `0`, **and the Rogues' kill level is written down** (`UnitLeveling.settle_rogue_entity_level`, kept ratio `rogue_entity_level_settle_kept_ratio = 0.0`). This is load-bearing: it gives every cycle an end (the *ebb*), and *without* it a single spending spree — or a single successfully defended pack, since the level rises per Rogue KILLED — compounds into a permanent, unrecoverable Rogue spiral. The write-off happens **after** the pack spawns, so a settlement never shrinks the reckoning the player is already facing; it stops that reckoning arming the next one.
  4. **The FIRST settlement is a warning shot.** A run's first brush with Rogues is capped (`first_reckoning_max_rogues = 2`, `first_reckoning_max_severity = 1`) and its pack size is clamped even against level/wave extras, so first contact teaches rather than kills — the same "gentle on first contact" rule as the Corruption ladder and the wave-10 boss. The grace is **per channel**: `TowerSystem.is_first_settlement()` (meter path) and `is_first_ledger()` (Ledger path) are separate, so a Ledger that fires first does **not** harden the meter's first settlement, and every later settlement is full strength. `get_effective_reckoning_severity()` is the single source of the softened severity, read by `start_wave` AND the HUD pre-warning helpers, so the announced count/leak cost can never drift from what spawns.
- A held Reservoir raises `get_rogue_entity_threshold()` **alongside** the Corruption cap, so the site genuinely buys "more rot before it wakes" — a **longer cycle** — rather than letting the cult climb past its own danger line.
- **Penance** (`40 Offerings -> -5 Corruption`) is the cycle's third leg: it buys **time** — it pays the accrued clock down by `5` (the only action that does) — without adding any debt, paid in Offerings. It cannot cancel a sealed call, and it does not touch the Ledger.
- The top bar shows Rites as a currency chip beside Offerings and Scrap (the three read as one resource set), then `Settlement: A/L (+N)` — the accrued clock over the line, plus the debt severity the next collection will carry — which turns hot and specific — `SETTLEMENT PENDING (N)` — the moment the call is sealed. The Corruption and Settlement readouts carry hover tooltips explaining the cycle, and the Draw Rite button names its Corruption price in its own label (read from balance, never hardcoded), stating that it deepens the next settlement without deferring it.
- **Settlement feedback — the call is the loud moment, the bill is always legible.** A settlement must never be a surprise: the promise is computed from the same code that spawns (`get_next_reckoning_rogue_count()` / `get_next_reckoning_leak_cost()`, and once called `get_pending_settlement_count()` / `get_pending_settlement_leak_cost()`, which return the **frozen** values) and stated before it is collected. Pre-call readouts (`is_at_reckoning_brink()`, `is_near_reckoning_brink()` within `reckoning_brink_margin`, `get_corruption_to_reckoning()`) let the HUD warn while the accrued clock climbs. It surfaces in three places: **TopBar** shows `Settlement: A/L (+N)` while the clock fills (accrued/line, plus the debt severity the next collection will carry), turns into `SETTLEMENT PENDING (N)` the moment the call is sealed, and gives the Corruption-independent **Ledger** its own `LEDGER NEXT WAVE (N)`; **IntelPanel** carries the compact line naming the pack and the leak cost plus the one way to push the call later (`Penance (N Off)` — spending Rites does not); and **TelegraphLayer** fires the loud `THE DEBT IS CALLED` banner at the moment of the call and a short `SETTLED` beat when the account clears, so the *ebb* is visible. The spawn alert stays the one screen-covering moment.
- **THE LEDGER (the late-game, Corruption-INDEPENDENT creditor).** Past a certain depth the cult's standing debt comes due on a **fixed cadence regardless of Corruption** — the penance for every bargain taken. `late_reckoning_start_wave = 32`, `late_reckoning_period = 10`; the period is a multiple of the boss interval AND offset from it, so a Ledger wave never lands on a boss wave (the two danger beats stay separate).
  - **Severity is BARGAIN ATTENTION, not Rite debt:** `get_bargain_attention() = rites_drawn_total * rite_debt_per_rite + corruption`. `rites_drawn_total` is permanent (Rites are never refunded), so the Ledger remembers every bargain even after a settlement has written off `rite_debt` — and it fires at `corruption == 0`.
  - **Deliberately SOFTER than a meter settlement:** `late_reckoning_base_count = 1`, `late_reckoning_max_rogues = 3` (below `max_rogue_entity_spawn_count = 8`); `late_reckoning_attention_per_level = 40`, `late_reckoning_max_severity = 3`. It is a tax on a long run, not a cliff.
  - **First contact still teaches:** `get_effective_ledger_severity()` is the single source (read by the spawn, the count, the leak cost and the HUD pre-warning — so the promise cannot drift), and it clamps the run's FIRST **Ledger** (`is_first_ledger()`) to `first_reckoning_max_severity` / `first_reckoning_max_rogues`, independently of the meter's own first settlement.
  - **It touches neither the meter nor the debt** — it does NOT clear `rite_debt` (it is not paid for by that debt, and clearing it would hand the player a free pass on the next settlement), and it does not reset Corruption either (only the meter's own settlement clears the account; the Ledger is a *different creditor*). It DOES increment `rogue_reckonings` (so the run has "met Rogues") and its own `ledger_reckonings` for telemetry.
  - **It never stacks with a settlement:** if the meter's call is collected on a Ledger wave, only the meter's pack fires that wave — the Ledger **defers by one wave** rather than being cancelled (a standing debt does not care that your own account happened to settle). The meter's own settlement always wins.
  - **Feedback:** the one alert carries a `kind` (`"corruption"` / `"ledger"` — see §11), and `TelegraphLayer` answers the Ledger with its own amber banner (`!! THE LEDGER COMES DUE !!`, `LEDGER` off-screen marker, and the one line that separates it: *"A standing debt, not the meter: Penance will not stop the next one."*). TopBar's readout takes `LEDGER NEXT WAVE (N)` (its own amber, its own tooltip) when the NEXT wave is a Ledger wave and the meter is not at the line; IntelPanel adds `THE LEDGER comes due this wave: N Rogues - X lives a breach.` OVER the merely-advisory "near the line" note, because the Ledger is a certainty, not a warning.
- **The spawn alert.** When they actually wake, `GameState` emits `reckoning_started(rogue_count, severity, leak_cost, spawn_world_pos)` (after the wave's Run Event, so on a rare event+Reckoning wave the danger warning is the one left on screen). `TelegraphLayer` answers with a three-channel alert: an **emphasized pulsing banner** naming the count and the per-leak life cost (plus one short line on the first reckoning noting it was softened), a **full-screen radial danger vignette** that pulses and fades (~1.6s) so it is felt from anywhere, and an **off-screen edge arrow** pointing at `spawn_world_pos`. `SoundManager` plays the bespoke high-priority `rogue_reckoning` stinger (generated: an otherworldly, subliminal laugh — the cosmic creditor collecting the cult's debt).
- **Rigged 2.0 — wear, HEAT, KEEP & THE GRID (the Scrap path's own collector):**
- **Wear:** a held Rigged tower accrues `+6 Jank` at each wave start (`jank_accrual_per_wave`), clamped to `jank_cap = 60`. The Rigged branch is now a bargain with a meter, not a one-off set value.
- **HEAT:** a worn rig runs hot. `TowerSystem.get_jank_stat_multiplier(tower, key)` = `1 + jank × 0.004` (+10% at 25 Jank, +24% at the cap) applied to the tower's **own stat**, exactly the way the Rite branch reads Corruption (`corruption_scaled_stat`). Read at the same call sites: damage (`calculate_hit_damage`), aura fire rate, summon HP, slow aura and income. `jank_heat_per_point = 0.0` disables it.
- **Jam:** at each wave start each rig rolls `min(jank, 60)%` (`get_tower_jam_probability`) to jam at a seeded random moment, and the jam's **duration follows a curve with Jank** — `0.6x` cold, `1.5x` red-lined (`jank_jam_duration_min_mult` / `jank_jam_duration_max_mult`; `1.0/1.0` = the legacy flat `10s`), multiplied by a held `converted_data_center`'s region aura. `tower_jammed(tower_id, hex)` fires the moment a rig actually goes dark (`TowerView` already prints `JAMMED (N s)`; `SoundManager` plays the `tower_jammed` cue).
- **KEEP — policy, not procedure:** a KEPT rig (`TowerInstance.keep_enabled`) is auto-serviced at every intermission: `-10 Jank for 15 Scrap` (`jank_keep_cool_amount` / `jank_keep_scrap_cost`), **all-or-nothing**, paid through `GameState.spend` (events `keep_contract_applied` / `keep_contract_unaffordable`; `.tres`-tunable via `Night Shift` in Phase C). Toggled per rig in `TowerPanel` (a logged `toggle_keep` command, explicit-flag on replay) and by the `auto_keep_new_rigs` policy command (`toggle_auto_keep`) so a new rig joins by itself. The Maintenance button (`15 Scrap -> -10 Jank`) survives as a spot fix only.
- **THE GRID (`scripts/grid/grid_system.gd`, owned as `TowerSystem.power_grid`):** the Scrap path's own collector, mirroring the Corruption Settlement cycle on the Revealed side, so "spend Scrap on rigs" is no longer a way around carrying a bill. Every rig **draws** `grid_draw_per_rig (6) + 0.25 x its Jank`; **capacity** is `grid_base_capacity (150)` plus `grid_substation_capacity (50)` per `substation_effigy` (its nodes' `grid_capacity` behavior params add on top, data-driven) — one substation covers ~2-3 unmanaged rigs, and a ~10-rig build fits the base feed untouched. Draw above capacity accrues **OVERDRAW**; at `grid_overdraw_threshold (100)` the block is **OVERDRAWN** — sealed and announced at wave end — and the next eligible wave collects it as **LOAD SHEDDING**: every rig rolls `max(jank%, grid_shed_jam_chance = 0.8)`, then the account **SETTLES**: `TowerInstance.jank_baseline` (the built-in `jank_set` value) is restored, overdraw clears, `load_shedding_settled` fires the visible ebb. **The bill is paid in downtime, never in lives.** Two levers keep it a debt and not weather: while the draw FITS capacity the unsealed clock **decays** (`grid_overdraw_decay_per_wave = 0.5` — cool rigs, sell a rig or add feed and it visibly comes back down), and a settlement buys `grid_shed_cooldown_waves (3)` of quiet before the next call can be sealed. Both, plus the draw/capacity mix, were **calibrated 2026-12-13 from the first deep playtest** (seed 3570443): the shipped first-draft numbers called LOAD SHEDDING every 2-3 waves for the entire back half while capacity could never catch up (9 substations; draw 1095 vs 370), which read as constant churn instead of a payable bill. The Grid is **DORMANT with zero rigs** (pure-Revealed builds never see it), **defers** rather than stacking on another danger beat (boss / settlement / Ledger — the same rule the Ledger follows), suppresses that wave's Corporate Directives (`suppress_directives` includes `_grid_shed_would_collect(next_wave)`), and is fully deterministic (state-derived costs, seeded jam rolls). Signals: `grid_overdrawn_called`, `load_shedding_started`, `load_shedding_settled`; HUD: TopBar `GRID d/c` chip (amber near capacity, `OVERDRAWN -- SHED NEXT (N)` / `OVERDRAWN -- QUEUED (N)` hot red, `LOAD SHEDDING` during the outage, full-cycle tooltip), IntelPanel line, TelegraphLayer banners at call/shed/settle; cues `grid_overdrawn` / `load_shedding`. Telemetry: `grid_overdrawn_called` / `load_shedding_started` events, `load_sheddings` + `peak_grid_overage` on `run_ended`. **Ablation:** `jank_accrual_per_wave = 0`, `jank_heat_per_point = 0.0`, jam-curve `1.0/1.0`, `grid_enabled = false`, decay `0.0`, cooldown `0` restores the legacy branch exactly (preset `legacy_jank` in `BaselineHarness.get_preset`; guarded by `tests/test_grid_load.gd`).
- **Anti-All-In & Synergy Mechanics:**
- **Cost Escalation (two braces, multiplicative):**
  - **Per-type**: starting at the **10th owned copy** of a tower type (`DEFAULT_COST_ESCALATION_START_COPIES = 10`), each copy raises the next copy's build cost by `+10%`. This only taxes a *monoculture*.
  - **Global width**: starting at **20 total towers** (`global_cost_escalation_start_towers`), each further tower adds `+7%` (`global_cost_escalation_per_tower`) to EVERY tower's build cost, clamped at `8.0x` (`global_cost_escalation_max_mult`). This is what taxes a *diverse carpet* — the observed run built 198 towers across all 11 types and never tripped the per-type tax. Both are read in `TowerSystem.get_tower_build_cost()`.
  - **T2 escalation**: the cheap shared T2 node is what a wide-shallow net spams, so it escalates with how many towers of that type already own it (`t2_cost_escalation_start_copies = 4`, `+10%`/copy). T3/T4/Rite are **not** escalated, so depth stays the affordable path. Consumed via `TowerSystem.get_effective_upgrade_cost()` (used by `can_upgrade_tower`, `upgrade_tower`, and the panel).
- **Variety Bonus:** Each tower gains `+3%` damage per distinct *other* tower type within `3` hexes (max `+12%`).
- **Entangled:** Ground enemies slowed or rooted by `tentacle_storm_drain` take `+25%` damage from `gutter_ritual_circle` pulses.
- **Armor Shred:** Each stack adds `+5%` damage taken from all sources (default max `5` stacks; `rust_communion` raises cap to `8` and doubles effect vs `Cybernetic`; `solvent_tank` raises cap to `10`).
- **Plague spread is BOUNDED (`TowerBalanceData.plague_spread_cap_per_unit`, default `3`):** on death, `plague_incense` transfers ONE DoT stack per distinct source tower to each ground enemy within 1 hex, and a unit never exceeds its spread cap (at the cap the shortest-remaining stack is refreshed — the same discipline direct censer application uses). It previously cloned *every* eligible stack onto *every* neighbour, so a dense scrum multiplied stacks exponentially: one real run froze 22 s in a SINGLE wave-54 tick with ~2 GB of stack Dictionaries, reproduced headless from its command log. Raise the knob deliberately to embolden the branch; per-tick cost stays bounded by units × the cap. Guarded by `tests/test_dot_stack_bounds.gd`.
- **Detection:** `Cloaked` enemies cannot be targeted until revealed by continuous detector auras (`chanting_choir`, `watcher_in_the_billboard`) or `gutter_ritual_circle` pulses (reveals for `3s`).

### Tower Roster Summary

| # | ID | Cost & Currency | Range | Base Attack & Role | T2 -> Revealed (T3 -> T4) | Rigged (T3 -> T4) |
|---|---|---|---|---|---|---|
| 1 | `hexed_nail_gun` | 30 Offerings | 3 | 8 Kinetic, 2.0/s, Ground+Air, single target | `rapid_cycling` -> `whispering_nails` -> `nails_that_remember` | `drone_feeder` -> `pneumatic_belt_rig` |
| 2 | `chanting_choir` | 40 Offerings | 2 | 3 Psychic/member/s (3 members), Ground, Detector | `deeper_harmony` -> `dissonant_hymn` -> `the_unspoken_verse` | `bullhorn_array` -> `jammer_choir` |
| 3 | `gutter_ritual_circle` | 50 Offerings | 3 | 25 Corrosive pulse / 2.5s (target + ring 1), Ground, 3s reveal | `wider_circle` -> `ichor_bloom` -> `maw_beneath` | `propane_pulse` -> `chain_detonator` |
| 4 | `tentacle_storm_drain` | 35 Offerings | 2 | 4 Kinetic/s, Ground, 35% slow aura, 1.5s root / 8s, Entangled | `more_grates` -> `deep_grasp` -> `leviathan_awakens` | `flood_pump` -> `live_wire_flood` |
| 5 | `watcher_in_the_billboard` | 70 **Scrap** | 6 | 90 Void / 4s, Ground+Air, highest HP, Detector | `dilated_pupil` -> `gaze_of_unmaking` -> `the_eye_opens` | `rooftop_scope_array` -> `ad_hijack` |
| 6 | `rust_censer` | 40 **Scrap** | 2 | 6 Corrosive/s DoT (4s, 3 stacks) + 1 Armor Shred, Ground | `heavier_incense` -> `plague_incense` -> `rust_communion` | `acid_sprayer` -> `solvent_tank` |
| 7 | `fever_shrine` | 55 Offerings | 2 (aura) | No attack; +15% fire rate aura to towers (non-stacking) | `more_candles` -> `frenzy_rites` -> `ecstatic_vigil` | `server_rack_altar` -> `mesh_network` |
| 8 | `the_congregation` | 45 Offerings | 1 (adj) | Summons 2 blockers (60 HP, 2 Kinetic/s, 10s resummon) | `bigger_flock` -> `devoted` -> `martyrs_chorus` | `picket_line` -> `union_strike` |
| 9 | `tithe_box` | 35 Offerings | 0 | No attack; +4 Offerings every 5s | `bigger_plate` -> `blood_tithe` -> `dark_patron` | `scrap_collector` -> `chop_shop` |
| 10 | `substation_effigy` | 50 **Scrap** | 3 | 14 Electric, 0.85/s, Ground+Air (Air prio), chains 3 targets | `copper_thieves` -> `astral_conduction` -> `voice_in_the_static` | `substation_tap` -> `breaker_cascade` |
| 11 | `dead_air_altar` | 45 Offerings | 3 | No attack; continuous 45% **Air-only** slow aura, **Grounds** slowed air (+25% Electric damage taken) | `colder_current` -> `the_sky_is_closed` -> `heaven_under_glass` | `salvaged_compressor` -> `blackout_rig` |

---

### Rite Branch Roster (optional third branch, paid in Rites)

All eleven towers carry it. Each scales **the stat it actually has** — damage for attackers, aura fire rate / income / summoned HP / slow-aura strength for the four support & control towers — and every node also converts its own kills into Corruption, feeding the very cycle it profits from. Kill-fed Corruption is **capped per wave** (`settlement_feed_per_wave_cap`), so one huge wave cannot hand the creditor a whole cycle in a single night; Revealed purchases and event effects are bargains the player chose, not a firehose, and are not capped:

| Tower | Rite T3 (1 Rite) | Rite T4 (2 Rites) |
|---|---|---|
| `hexed_nail_gun` | `nail_of_accounting` (+30% dmg, +0.5%/Corruption) | `the_audit_comes_due` (+45% dmg, +30% rate, +0.8%/Corruption; **the ledger settles** as a Void burst at 12 stacks, then restarts) |
| `chanting_choir` | `the_song_is_billed` (+25% dmg, +1 member, +0.4%/Corruption, +1 Corruption/kill) | `unspoken_receipts` (+45% dmg, +1 member, +1 hex, +0.7%/Corruption, +2 Corruption and +1 Offering/kill) |
| `gutter_ritual_circle` | `the_circle_is_paid` (+25% dmg, +1 hex, +0.3%/Corruption) | `communion_of_the_maw` (+40% dmg, +1 hex, +0.6%/Corruption) |
| `tentacle_storm_drain` | `drowned_ledger` (+30% dmg, 45% slow aura, +0.5%/Corruption, +1 Corruption/kill) | `the_fathom_collects` (+50% dmg, 55% slow aura, +1 target, +0.8%/Corruption, +2 Corruption and +1 Scrap/kill; **drags the most advanced enemy back 1 hex + roots 2 s every 6 s**) |
| `watcher_in_the_billboard` | `covetous_gaze` (+40% dmg, +0.5%/Corruption) | `the_debt_collector` (+70% dmg, +1 hex, +1.0%/Corruption) |
| `rust_censer` | `corroded_receipts` (+30% dmg, 6.0 s DoT, +0.5%/Corruption, +1 Corruption/kill) | `the_rust_audits` (+50% dmg, 8.0 s DoT, Shred cap 8, +0.8%/Corruption, +2 Corruption and +1 Offering/kill) |
| `substation_effigy` | `metered_current` (+30% dmg, +0.5%/Corruption, +1 Corruption/kill) | `the_grid_forecloses` (+50% dmg, +25% rate, +0.8%/Corruption, +2 Corruption and +1 Scrap/kill; **the arc never decays — each further chained target takes +20%**) |
| `fever_shrine` | `candles_for_the_ledger` (aura +35% rate, +0.4%/Corruption aura, +1 Corruption/kill) | `the_vigil_pays_interest` (aura +50% rate, +1 hex, +0.7%/Corruption aura, +2 Corruption/kill) |
| `the_congregation` | `paid_in_flesh` (+1 blocker, +0.4%/Corruption blocker HP, +1 Corruption/kill) | `audit_of_the_flock` (+1 blocker, +60% blocker HP, +0.7%/Corruption blocker HP, +2 Corruption/kill) |
| `tithe_box` | `the_plate_never_empties` (+40% income, +0.4%/Corruption income, +1 Corruption/kill) | `the_till_audits_itself` (+75% income, +0.7%/Corruption income, +2 Corruption and +1 Offering/kill) |
| `dead_air_altar` | `tithe_of_stillness` (+0.4%/Corruption slow aura, +1 Corruption/kill) | `the_ledger_holds_its_breath` (+0.7%/Corruption slow aura, +1 hex, +2 Corruption/kill) |

### Doctrines (run-long policies; the bill outlives the cycle)

Progression is bought with debt. A reckoning that is collected at a wave start and then **survived** (the wave clears) opens a **DOCTRINE DRAFT** at the intermission that follows: three cards from `data/doctrines/*.tres` (12 total), **one forced pick** — the debt *is* the progression; standing still is not on offer. The draft **never holds the wave** (unlike the fork decision: a doctrine is a reward moment, and a reward that gates the next wave would be a chore), the cards **never re-roll under the player's hand** (a second survived reckoning while a draft is open leaves the same three cards face-up), and the take is a logged `take_doctrine` command, so a replay reads the same deck and swears the same policy.

Every card carries a **BILL**, printed on its own face:
- **`settlement_debt_add`** (every card): **permanent** debt folded into the settlement's severity — `TowerSystem.get_rite_debt_severity` reads `rite_debt + doctrine_debt` — and deliberately NOT written off when a settlement clears the account, because that write-off is what the cycle does to *cycle* debt (`settlement_resets_corruption` clears `rite_debt`, never the book). Sized at ~a quarter of a Rogue level per card: surviving buys power at a rising price, never a cliff. The Intel pre-warning itemizes it: `Doctrines add +N settlement debt.`
- **Two narrow surcharge keys:** `rite_cost_add` (COLD LEDGER: every Rite drawn costs +1 Corruption — the surcharge lands after the Reservoir discount, so a site never silently cancels a bill) and `shed_jam_chance_add` (FUSED OUT: +10% jam chance on the LOAD SHEDDING roll).

Effects aggregate neutral and are read at exactly one call site each (`DoctrineSystem.get_effects` → `TowerSystem.apply_doctrine_state`, pushed by `GameState._sync_doctrine_effects`): `+40` grid capacity (HEAVY FEED), KEEP servicing −25% (NIGHT SHIFT), the outage lands every rig at **0 Jank** (FUSED OUT), jam durations −20% (LONG HOURS), kill Scrap +15% (SALVAGE RIGHTS), Offering income +15% (ROLLING TITHE), build costs −8% (BULK RATE), sell refunds +15% (WIDOW'S SHARE), all-tower damage +8% (STANDING ORDER), detection +1 hex (SLEEPLESS WATCH), the settlement clock gains 15% less (COLD LEDGER; floor 1 per landing feed, so a policy can slow the clock but never round a feed to nothing), the settlement line +15 (PATIENT DEBT).

Deck: shuffled from `run_seed ^ DoctrineSystem.DOCTRINE_SEED_SALT` (its own stream — a doctrine never perturbs events, directives or rosters), drawn without replacement; a draft skips owned ids and a fully-read book stops drafting. A draft that is still waiting **re-announces itself once per intermission** (`doctrine_draft_reminder` → TelegraphLayer banner, panel refresh): the pick never holds the wave, but it must not be possible to lose it to inattention — the first Phase C playtest run (seed 8229695, build `g9c9cee8`) opened a draft at wave 25 and carried it, unpicked, to its death at wave 47, so the reminder is now a **guarded behaviour**, not a courtesy. UI: left-rail `DOCTRINE` draft panel (`ForkDecisionPanel` pattern; docks below the fork when both are open; each card shows its effect and its **bill line**), a `DOCTRINES (n)` TopBar chip whose hover lists every policy with the bill it carries, the Intel itemization above, and a TelegraphLayer banner at draft open. Signals: `doctrine_draft_opened(options)` / `doctrine_taken(doctrine_id, owned_count)` / `doctrine_draft_reminder(wave_number)`; telemetry events `doctrine_draft_opened` / `doctrine_taken` / `doctrine_draft_reminder`, plus `doctrines_taken` / `doctrine_draft_reminders` / `doctrine_debt` on `run_ended`. Guarded by `tests/test_doctrine_system.gd` (13 tests).

## 6. Factions, Enemy Units, Bosses & Leveling

All 16 regular units live in `res://data/units/*.tres` and all 5 bosses live in `res://data/units/bosses/*.tres`, loaded via `UnitLibrary` (`res://scripts/units/unit_library.gd`). A full human-readable accounting — including the Rogue Entity and the ability-component reference — lives in [`UNITS.md`](UNITS.md).

- **Per-Unit-Type Kill Leveling (`UnitLeveling` & `UnitBalanceData`):**
- Kills are counted per `unit_id` across all factions (Bosses do not accumulate kill levels).
- `level = floor(pow(kills_of_this_unit_type / 3.0, 0.72))`
- **Interval Level Floor:** Regular units have a minimum level floor of `(interval_index - 1) * 2`.
- **Spawn-Time Snapshotting:** Stats are scaled at spawn time and fixed for the unit's lifetime:
- `health_mult = (1.0 + 0.22 * level) * pow(1.06, max(0, level - 3))`
- `speed_mult = min(1.0 + 0.025 * level, 1.40)`
- **Factions & 16 Regular Units (cost / base HP / speed / tags & abilities):**
- **Swarm Syndicate (`swarm_syndicate`):**
- `gig_runner` (2 / 30 / 1.6 / Ground, Fast, Swarm — `LeakSteal(5)`)
- `scooter_courier` (4 / 55 / 2.0 / Ground, Fast — `SlowResist(50%)`, `CourierPack(2 hexes, +25% speed)`)
- `hype_influencer` (6 / 70 / 1.0 / Ground, Support, Aura, Fragile — `SpeedAura(2, +20%)`, `DeathBurst(2, +40% speed for 3s)`)
- `gig_van` (9 / 220 / 0.9 / Ground, Spawner — `SpawnOnTimer(gig_runner, 3s, cap 4, release_on_death)`)
- **Iron Board (`iron_board`):**
- `security_contractor` (4 / 100 / 0.8 / Ground, Armored — Kinetic 0.75)
- `riot_shield_unit` (6 / 140 / 0.7 / Ground, Shielded — `ShieldRegen(120 HP, 4s delay, bypass Void & Corrosive)`)
- `siege_walker` (10 / 260 / 0.6 / Ground, Ranged, Armored — Kinetic 0.8, `RangedSuppress(3 hexes, -30% fire rate)`, `Breakthrough`)
- `sponsor_mech` (15 / 600 / 0.5 / Ground, Tank, Cybernetic, Armored — Kinetic 0.7, Corrosive 1.3, Void 1.2, Electric 1.25, `Breakthrough`, `scrap_value = 12`)
- **Hostile Takeover Inc. (`hostile_takeover`):**
- `taser_skirmisher` (5 / 80 / 1.0 / Ground, Electric — Electric 0.5, `TowerDisable(every 6s, 2s duration, nearest tower)`)
- `ghost_contractor` (7 / 90 / 1.1 / Ground, Cloaked — `Cloak`)
- `compliance_officer` (9 / 160 / 0.8 / Ground, Anti-Magic, Support — Psychic 0.6, `AntiMagicAura(2 hexes)`)
- `acquisitions_rep` (12 / 140 / 0.7 / Ground, Hacker, Support — Electric 0.7, `TowerConvert(every 15s, 3s channel, 8s duration, highest-cost tower in 3 hexes, +20% enemy speed aura)`)
- **Skyline Logistics (`skyline_logistics`):**
- `courier_drone` (2 / 25 / 1.8 / Air, Fast, Fragile — Electric 1.3)
- `cargo_hauler` (7 / 200 / 0.7 / Air, Armored — Kinetic 0.8)
- `medic_drone` (8 / 90 / 1.0 / Air, Healer — `Heal(2 hexes, 15 HP/s, 3 targets, not self/medics)`)
- `drone_carrier` (18 / 450 / 0.6 / Air, Tank, Spawner — Kinetic 0.75, Electric 1.3, `SpawnOnTimer(courier_drone, 4s, cap 6, batch 2)`)
- **5 Bosses (`Boss` tag):**
- **Boss Scaling (WAVE-anchored):** bosses arrive every **5** waves from wave **10** (`10, 15, 20...`). Boss HP is anchored to the WAVE, not the boss index: `tier = max(0, wave / 10 - 1)` and `HP = base_hp * (1.0 + 0.55 * tier + 0.15 * tier^2)`, so a shorter boss interval adds MORE bosses without inflating each boss's HP for the wave it arrives on. Telegraphs and cooldowns shorten after each `5` completed reference cycles by **15%** (`0.85^cycles`, min `0.25x`). The first boss is pinned at wave `10` (`DirectorBalanceData.first_boss_wave`), decoupled from the interval so a shorter cadence never drags it earlier.
- `the_disruptor` (Swarm Syndicate, 1000 base HP, 0.9 speed, Ground): `NetworkEffect` (-8% dmg taken per Syndicate unit within 3 hexes, max 50%) + `SurgePricing` (every 15s, 1.5s siren telegraph, +30% Syndicate speed for 4s).
- `the_chairman` (Iron Board, 1600 base HP, 0.4 speed, Ground, Armored, Tank): `Restructuring` at 100/66/33% HP (shifts 0.4x resistance to a new DamageTag, halts & immune for 3s while 2 `riot_shield_unit` escorts spawn).
- `the_raider` (Hostile Takeover, 1200 base HP, 0.6 speed, Ground, Hacker): `LeveragedBuyout` every 20s (4s beam on highest-cost tower within 4 hexes + 150 HP `bid_drone`; converts tower for 10s unless drone is killed, channel is interrupted, or cleansed for 50% base cost).
- `the_prime_dispatcher` (Skyline Logistics, 1200 base HP, 0.5 speed, Air, Tank, Spawner): `SameDayDelivery` every 15s (drops 2 `supply_pod` units [150 HP] with 2s reticle that open after 3s into 3 `courier_drone` units each).
- `the_holding_company` (Coalition, 2500 base HP, 0.45 speed, Ground, Tank, Cybernetic): Switches between the 4 faction boss mechanics every 25% HP loss (non-repeating seeded order) at **70% effect**.

---

## 7. Adaptive Wave Director

Implemented in `WaveDirector`, `WaveRoster`, `CoverageTracker`, `DirectorBalanceData`, `DirectorSimulator`, `DirectiveData`, and `DirectiveLibrary` (`res://scripts/director/`).

- **Schedule & Factions:**
- 5 waves per interval (`WAVES_PER_INTERVAL = 5`). Intervals `1..4` of each 5-interval cycle are **Faction** intervals (seeded RNG, no consecutive regular faction repeats); the 5th interval of each cycle (waves `21-25`, `46-50`, ...) is a **Coalition Mixed** interval (`all 16 units`, `the_holding_company` boss).
- **Budget & Late-Wave Ramp:**
- Base polynomial: `B(w) = (10 + 5w + 0.06 * w^2) * (1 + 0.10 * completed_cycles) * rubber_factor`
- **Late-Wave Ramp (`w > 15`):** Multiplies budget by `1.0 + 0.02 * (w - 15) + 0.0008 * (w - 15)^2` so waves 20–50+ continue to scale sharply.
- **Event budget modifier:** the active Run Event's `budget_mult` scales `B(w)` (e.g. Stars Are Right `×1.10`).
- **Rubber-Banding:** Starts at `1.0` (`[0.80, 1.25]`); `-0.10` if `2+` lives lost last wave; `+0.10` after `3` consecutive zero-leak waves; else moves `0.05` toward `1.0`. Ignored (`max(1.0, rubber_factor)`) on Boss waves.
- **Boss Waves:** Boss is not bought from budget; escorts receive **60%** of `B(w)` (`40%` withheld) and are capped at `MAX_BOSS_ESCORT_UNITS = 60`.
- **Unit Cost & Excess Budget:** `effective_cost = cost * (1 + 0.03 * level)`. Regular waves cap at `MAX_UNITS_PER_WAVE = 120`. **Bodies before levels:** a final cheap-fill pass buys the cheapest eligible unit until the *effective* cap is full, so levels are only ever bought on an already-full-cap wave — the trap it removes is the director spending a whole budget on a handful of over-leveled units (a small, spiky wave) instead of the bodies the budget was rated for. Only then is leftover budget spent as `+1` bonus spawn levels, bounded per type by a **wave-scaled cap** `get_max_bonus_levels_for_wave(w) = base + min(MAX_BONUS_LEVELS_PER_UNIT_CEILING = 40, (w - 1) / BONUS_LEVELS_PER_WAVE_DIVISOR = 8)` (base `5`; base `0` disables the whole phase, which the ablation presets rely on), because a flat `MAX_BONUS_LEVELS_PER_UNIT = 5` flat-lined late waves once the budget outgrew the units (the earlier unbounded form reached `+86..+152` spawn levels, i.e. thousands of × HP). **The sink is priced against the budget** (`get_bonus_level_cost_multiplier(budget) = max(1, budget / BONUS_LEVEL_COST_REFERENCE_BUDGET = 200)`, `0` = flat price), so its capacity tracks the budget at every depth and the remainder is genuinely a remainder: measured on a real late profile, `unspent_budget` fell from **33–47% at waves 61-64 and 50%+ by wave 75 to ≤0.5% (worst 17.7 of a 5,630 rating) through wave 80**. The recount charges the same premium back (`level_surcharge`) so `total_cost` / `unspent_budget` report what the wave actually cost. The explicit trade-off: pricing the sink means the same caps buy *fewer, pricier* levels — pack HP ≈ 21× the wave-30 pack at wave 64 versus ≈ 39× with a flat-priced sink (`bonus_level_cost_reference_budget = 0`, which also brings the residue back). Whatever is still unspendable is recorded on the roster as `unspent_budget` (never silently discarded) and is reserved for future fork/objective budgets. Boss waves gate on their own `MAX_BOSS_ESCORT_UNITS = 60` cap, so escorts receive the same bonus-level compensation. Never cap unit count below `MAX_UNITS_PER_WAVE` from path length — the compensation phase gates on the effective cap, so a lower cap makes waves weaker, not denser. **The unit cap and the delivery window are two halves of one budget**: `path_delivery_cap = floor(wave_time_window / min_spawn_interval)` (default `60.0 / 0.5 = 120`), and the effective cap is `min(MAX_UNITS_PER_WAVE, path_delivery_cap)`. Raise one without the other and the smaller silently becomes the real cap. The old `60`/`24` caps flat-lined the threat curve from ~wave 30 — every non-boss wave pinned at 60 bodies while the budget kept growing.
- **Corporate Directives (`DirectiveData`, `DirectiveLibrary`, `res://data/directives/*.tres`):**
  From `directives_start_wave` (**20**) the director may serve wave-scoped **rule notices** alongside the
  roster. A notice changes the **shape** of a wave — it never buys it HP or bodies (Phases 2b/3 own the
  budget), so the ramp can't cliff. Bounded by construction: depth-gated slots (`get_directive_slots_for_wave`:
  1 @ 20, 2 @ 35, 3 @ 50), a global cooldown between notice waves (**2**), a per-id repeat cooldown
  (**10**), at most one notice per `DirectiveData.Family` per wave, and first-contact softening (the first
  serve of every id is lerped from neutral by `directive_first_seen_scale = 0.5` — the same "gentle on
  first contact" doctrine as the first settlement). The slot count is a CEILING, not a quota: family
  exclusivity plus the repeat cooldown mean most notice waves land 1–2 notices, and a 3-notice wave is
  rare (measured on a real seed: 2 of the 61 waves from 20 to 80 served three). A notice is **never** served on a wave that already
  carries a danger beat: boss waves are suppressed inside the director, and a called settlement / THE
  LEDGER / a collecting LOAD SHEDDING wave suppress via the `suppress_directives` input `GameState`
  computes at roster lock (**one beat per wave, always**). Picked ids and their aggregated modifiers are frozen into the locked `WaveRoster`
  (`directives`, `directive_entries`, `directive_mods`) so replays read the roster instead of re-drawing;
  the draw uses its own seed (`compute_wave_seed ^ DIRECTIVE_SEED_SALT`), so serving a notice never
  perturbs which **bodies** a wave bought. Effects apply at wave start via
  `TowerSystem.apply_directive_modifiers` (cleared in `end_wave`): enemy speed (multiplies with the Run
  Event), a Kinetic resistance shift, a per-hit damage cap, kill payout multipliers, per-kill Corruption
  feed (through the same per-wave kill-feed cap as Rite kills), a slow-strength multiplier (snapshotted
  per unit at spawn), and a detector-aura range multiplier (reveal **pulses** unaffected — the notice
  names them as the answer). First tranche (8): `reinforced`, `insured`, `non_refundable`,
  `surge_pricing`, `overtime`, `deregulated`, `compound_interest`, `blackout` — each carries its answer in
  `counter_text`; **IntelPanel** shows a `CORPORATE NOTICES SERVED` block through the build phase
  (`VisualThemeData.DIRECTIVE_NOTICE_COLOR`) and **TelegraphLayer** restates them in a `NOTICE SERVED`
  banner at wave start (emitted before the Run-Event banner, so a rare event + notice night leaves the
  event on screen). Unlike Run Events, directives are **advertised in advance** — *the corporation serves
  notice; the universe does not.*
- **Hard Constraints (H1–H6) & Early-Wave Guards:**
- Total cost `<= budget`; single unit type `<= 50%` of budget; from wave `6+`, `>= 3` distinct unit types; Air `<= 40%` of budget unless Skyline (or interval 1); Spawners `<= 2` and Healers `<= 2` per wave; never exceed path delivery window.
- `Cloaked` units are withheld until after the first boss (`wave > 10`). Early Skyline intervals (`wave <= 10`) mix in basic Ground units so wave 1 is never 100% Air.
- **Scoring, Counter-Biases & Fairness:**
- `score = (weakness_exploit / effective_cost) * diversity * faction_weight * counter_bias * noise` (`noise` in `[0.8, 1.2]`, weighted random pick).
- **Adaptation Lag:** `CoverageTracker` measures player DPS per `UnitTag` from `tower_damaged_enemy` events over the previous **2 completed waves**; idle towers that dealt no damage stay unscouted (`0.0`).
- **Fairness Swap:** If every picked unit targets a tag where player coverage is `< MIN_COVERAGE (5.0)` while the player covers at least one tag, swaps the lowest-value unit for a handleable one.
- **Spawn Order:** Tanks & Spawners first -> core pack with Swarms spread through the middle & Support/Healers inside the pack -> staggered Fast units (never all released in the first `1.0s`) -> Boss last after `1.5s` lead gap.

---

## 8. Run Events (Event Deck)

Implemented in `RunEventSystem`, `EventData`, `EventBalanceData`, and `EventLibrary`
(`res://scripts/events/`). Event data lives in `res://data/events/*.tres` (7 buffs / 7 debuffs)
with tunables in `res://data/event_balance.tres`.

- **Deck of cards:** every event is a single card. The deck is shuffled with a seeded RNG
  (`run_seed ^ EVENT_SEED_SALT`) and drawn **without replacement**, so a drawn event never
  repeats until the deck is reshuffled — a randomized rotation, not a fixed cycle.
- **Draw constraints:** a card is drawn only if (1) its id differs from the last fired event,
  (2) its id differs from the one before that (no `a → b → a`), and (3) it does not extend a
  same-category run beyond `MAX_SAME_CATEGORY_RUN = 3` (bad-luck protection: never more than
  3 buffs or 3 debuffs in a row). Events do **not** strictly alternate category.
- **Cadence:** after each event, the next fires `GAP_MIN..GAP_MAX = 3..7` waves later. Events
  may fire on any wave except the **first boss wave (10)**.
- **Not advertised:** the upcoming event is resolved at intermission (so its budget modifier is
  baked into the locked roster) but is revealed to the player only at wave start, via the
  `event_triggered` banner (`TelegraphLayer`) and a per-event audio stinger. The `IntelPanel` no
  longer telegraphs it.
- **Effects (mixed instant + wave-duration):** instant effects fire once at wave start
  (Offerings/Scrap grants, percentage drains, Corruption change, +Jank on Rigged towers);
  duration effects last the flagged wave and clear at wave end (additive Revealed damage bonus,
  all-tower damage/fire-rate multipliers, enemy speed/HP multipliers, Scrap-income multiplier,
  Revealed-bonus suppression, and the director `budget_mult`).
- **Announcement:** every Event card has a **unique** stinger mapped by
  `AudioBalanceData.event_cues` (event id -> cue id) and a **larger, pulsing, bordered banner**
  (`TelegraphLayer.show_banner(..., emphasis: true)`), so an event is recognisable by ear and
  unmissable on screen. Unlisted ids fall back to `CUE_RUN_EVENT`.
- **Buff roster (7):** `stars_are_right`, `dark_patron_grant` (Offerings), `black_market_haul`
  (Scrap), `cargo_cult_windfall` (Offerings + Scrap hybrid), `rites_of_haste`, `the_veil_thins`,
  `salvage_bloom`.
- **Debuff roster (7, soft only — no direct life loss, no instant game-over):**
  `market_correction`, `scrap_glut`, `supply_shock`, `hardened_plating`, `static_interference`,
  `creeping_rust`, `corporate_audit`.
- **Fully deterministic:** identical `run_seed` produces an identical event schedule, so replays
  and `DirectorSimulator` runs reproduce exactly.

---

## 8. Objectives (Claimable Sites on New Ground)

Implemented in `ObjectiveSystem`, `ObjectiveInstance`, `ObjectiveData`, `ObjectiveBalanceData`, and
`ObjectiveLibrary` (`res://scripts/objectives/`). Data lives in `res://data/objectives/*.tres`
(3 objectives) with tunables in `res://data/objective_balance.tres`.

Objectives are the **payload of path growth**: each committed extension settles up to
`sites_per_growth = 1` site on the newly opened ground (never before `first_objective_wave = 10`),
at most `max_sites = 8` alive. A site sits on a free, non-path hex within 2 hexes of the new
stretch and always retains a legally buildable hex within its claim radius (the site hex itself
counts, guaranteeing claimability).

- **Lifecycle:** `UNCLAIMED -> CLAIMED` while any cult tower stands within
  `claim_radius_hexes = 2`; `CLAIMED -> UNCLAIMED` the moment that tower is sold, destroyed or
  lost, so holding a site is a live commitment, re-evaluated on every tower placement/removal and
  at each wave start. `UNCLAIMED -> CAPTURED` after `capture_waves_required = 2` consecutive
  waves with an enemy within `capture_radius_hexes = 2`; a quiet wave bleeds progress back down.
  `CAPTURED -> CLAIMED` by building within claim radius again.
- **Effects are REGION AURAS:** a site affects only the ground within
  `aura_radius_hexes = 2` of itself, so holding a site means garrisoning the ground it sits on
  rather than collecting a run-wide buff. Kept equal to `claim_radius_hexes` deliberately — a
  wider aura swallows most of the buildable band (sites spawn within 2 hexes of the path) and
  makes "local" indistinguishable from "global". Queried per hex via
  `ObjectiveSystem.get_*_at(hex)` — `get_revealed_damage_bonus_at`, `get_jam_duration_mult_at`,
  `get_capture_speed_mult_at`, `get_capture_damage_taken_mult_at`.
- **Cult benefits while CLAIMED:** `ley_line` grants `+8%` additive Revealed damage;
  `converted_data_center` halves Rigged jam duration; `corruption_reservoir` raises the
  Corruption ceiling by `+25` and **cheapens every Rite drawn** (`rite_cost_discount = 4`);
  Rites themselves are drawable from Corruption alone (see §5).
- **Corporate penalty while CAPTURED:** the site becomes a dangerous corridor — enemies *inside
  its aura* gain `ley_line` `-15%` damage taken, `converted_data_center` `+20%` speed,
  `corruption_reservoir` `+15%` speed and `-10%` damage taken. This is the "leave it alone and it
  costs you" half of the design. Both captured penalties are evaluated as the enemy moves (speed
  per tick, damage-taken per hit) and are **never baked into spawn stats**, so per-unit stats stay
  snapshot at spawn time.
- **The one global effect:** `corruption_reservoir`'s Corruption ceiling. A Corruption cap is a
  meter-wide number and cannot be local; what keeps it honest is the claim rule — lose the tower
  holding the site and the headroom (and Rite access) goes with it. **It does NOT stack without
  bound:** both the headroom and the Rite discount aggregate across held Reservoirs and are then
  CAPPED (`ObjectiveBalanceData.max_corruption_cap_bonus = 50`, `max_rite_cost_discount = 6` — two
  sites' worth). So 1 Reservoir grants +25 headroom / −4 Rite cost, a 2nd grants the rest up to the
  cap (ceiling & Rogue line 150, Rites cost 4), and any further Reservoir is redundant here.
  Unbounded stacking let the map roll several Reservoirs and push the Corruption ceiling *and the
  Rogue threshold that rises with it* to 175 (parking Corruption far above the base line and pushing
  THE RECKONING out of reach), and dropped late Rites to 1 Corruption.
- **Wiring:** `GameState` places sites in `POST_BOSS` after `commit_extension()`, calls
  `begin_wave`/`note_contested`/`end_wave` around each wave, and attaches the system to
  `TowerSystem.objective_system` via `_sync_objective_effects()` **before** anything spawns.
  `TowerSystem` prefers the attached system (true locality) and falls back to the wave-pushed
  aggregate when it is null, so tests can drive the system without one. Signals:
  `objective_placed(instance)`, `objective_state_changed(instance, old_state, new_state)`,
  `objectives_changed(objective_system)`.
- **Rendering:** `OverlayView._refresh_objective_overlays()` draws three ring layers
  (unclaimed/claimed/captured) from `VisualThemeData` objective colors, rebuilt only when
  `ObjectiveSystem.get_state_signature()` changes.

---

## 9. 3D World, Biomes, Audio, UI & Performance

- **Urban Center Biome & 3D Views (`res://scripts/world/`):**
- `TerrainView`, `BiomeData` (`res://data/biomes/urban_center.tres`), and `BiomeTileModels` render chunks via per-archetype `MultiMeshInstance3D` batches: skyscrapers on `BLOCKED` hexes, urban districts on `BUILDABLE` hexes, cleared street lots under placed towers, and **paved street ground on path hexes** — the sidewalk the carriageway is cut into, not the carriageway itself.
- **The roadway reads by its own FORM (`RoadTileModels`, `res://scripts/world/road_tile_models.gd`).** `PathView` lays ONE carriageway piece per path hex, shaped by that hex's CONNECTIONS — the hex edges the road runs in and out through, read off the lane — so a hex the road passes straight through draws a straight carriageway, a hex the road bends in draws a mitered bend, a lane's spawn end draws a terminus apron, and a fork's join hex (three road edges) draws one open junction. Every piece ships **3 deterministic surface variants** (plain / repair patch + manhole / gutter grate + wheel wear) picked from the hex coordinate, so a long street is not one stamped tile. Two meshes per piece: the tarmac (triplanar asphalt, the same material the path hex's ground uses) and the kerbs, painted centre line and wear (flat and UNtextured, because one material cannot give a bright painted line and dark tarmac at once — `vertex_color_use_as_albedo` makes albedo the vertex colour *times* the texture, and the asphalt texture is dark). **There is no direction chevron and no per-segment connector ribbon.** Both existed only because the road used to be a hex-wide slab with no shape of its own: the shape carried no direction, so the direction had to be drawn, and the slab was per-hex, so the joins had to be bridged by hand. A carriageway built from the hex's edges runs continuously through the shared edge by construction (`ARM_REACH = 0.88` against the 0.866 apothem, so neighbours overlap by a hair — coplanar and identically textured, so the overlap cannot z-fight) and bends where the road bends, so it says which way the road goes with no marker at all. Detail tones on the untextured mesh are LINEAR albedos: a "darker than the tarmac" patch is written near `0.02`, not `0.15` — the tarmac's own albedo is `0.72 * ~0.068`.
- Entering tower build mode dims urban building opacity (`0.45` alpha) and highlights valid/invalid build-zone hexes in `OverlayView`.
- `OverlayView` renders a distinct gold aura ring (`buff_range_ring_color`) for buff towers (`fever_shrine`, `chop_shop`) vs cyan (`range_ring_color`) for attack towers.
- **Objective site signals (three layers, deliberately redundant).** A ring bounds the site's aura hexes, a flat ground fill shows the ground the aura *reaches*, and a **billboarded icon** floats above the hex (at `_ICON_Y`, which is above `HexMath.TOWER_MAX_HEIGHT`, so a tower built on the site's own hex cannot cover its own marker). The icon is **per-KIND** — one MultiMesh layer per site kind, because the silhouette is what tells the three kinds apart — tinted per state from the same `objective_*_color` theme values the ring and fill use. Glyphs come from `PlaceholderIcons.objective_icon()`: white shapes with a **baked dark halo**, so they read over both the pale ground of a zoomed-out view and the dark rooftops of a close-up. Unclaimed sites get a **dimmer** fill but never *no* fill — the unclaimed site is the one a player most needs to FIND. Where auras overlap, the strongest signal wins per hex (captured > claimed > unclaimed), because the hostile state is the one needing action. The `F3` panel prints a `Sites:` state breakdown, so "no site exists" is distinguishable from "a site that reads poorly".
- `TowerView` meshes are strictly under `HexMath.TOWER_MAX_HEIGHT = 1.5`.
- **Authored towers are a base + bolted-on upgrade modules (`AuthoredTowerModels`, `res://scripts/world/authored_tower_models.gd`).** A registered tower mounts ONE fitted base GLB (the T1 emplacement) plus one module GLB per upgrade node at an authored anchor, so an upgrade *builds on* the model instead of replacing it. Visibility is read from the instance's own `unlocked_upgrade_ids`, never from tier/branch arithmetic. The base is fitted LOW so the modules grow the emplacement along the branch toward the 1.45 ceiling. Any tower with no registry entry keeps the procedural `PlaceholderModels` stack, loudly. Guarded by `tests/test_authored_tower_models.gd`; the pipeline is the `create-tower-asset` skill.
- **The Congregation's summoned blockers are authored too (`AuthoredBlockerModels`, `res://scripts/world/authored_blocker_models.gd`).** One mob GLB per upgrade **branch** (SHARED / REVEALED / RIGGED / RITE) plus a translucent **wraith** token for the Revealed T4's `martyrs_chorus` ghosts — which the sim tracked but never drew. A blocker is a **unit, not a hex occupant**, so it is normalized by **height alone** (`AuthoredTileModels.fit_into_hex` with `fit_radius = 0.0`) at 0.55, because several stand shoulder to shoulder on one path hex; and it carries **no `yaw`**, because a blocker is stationary and so faces the fixed camera rather than the lane. `TowerView` mounts a token per blocker and per live ghost, falling back loudly to the procedural `PlaceholderModels` token. Guarded by `tests/test_authored_blocker_models.gd`; the record is `graphics_generation/blockers/README.md`.
- **Authored towers and their mobs are ALIVE between shots (`TowerIdleAnimation`, `res://scripts/world/tower_idle_animation.gd`).** The base emplacement sways, every mounted upgrade module swings about its own bracket, summoned blocker mobs breathe, and the Hexed Nail Gun sweeps its own front while it has no target. A generated GLB is ONE baked mesh, so there is no skeleton to pose: the vocabulary is whole objects, applied per frame by `TowerView._step_idle`. A module therefore hangs off a pivot at its own anchor — the mesh is baked in the tower's local space, so rotating the node itself would swing a bell around the middle of the hex — and the sweep is an offset ADDED to the aimed heading, never a replacement, so it can never take a gun off a target (it is armed by the time since the last aim, so a tower that is shooting never also scans). Ambient motion runs on its own clock: pause-aware, deliberately NOT speed-scaled, because a 6 s sway becoming 2 s at 3x reads as a fault rather than as life. Each tower's phase comes from its hex (`hash(hex)`, well spread over a small patch), so a skyline never sways as one body. **A blocker's HP label is a SIBLING of its animated token**, not its child: the token is scaled by its breath, and a `Label3D` that inherited that scale would pulse in size every few seconds. Amplitudes are capped and guarded so tuning cannot turn an idle loop into a shaking tower. Guarded by `tests/test_tower_idle_animation.gd`; plates and the live-path check are in `graphics_generation/idle/`.
- **An authored tower can TRAIN onto what it fires at.** A `aim_forward_deg` key in its registry entry — the model's **measured** muzzle bearing — opts it in; `TowerView` then rotates `_model_root` (the body only; labels, rings and blockers stay put) toward the bearing of the last enemy it damaged, smoothly and rate-limited, driven off `_process` wall-clock **never** `SimClock.tick`, so gameplay determinism and replays are untouched. A tower with no such key never rotates. The whole emplacement turns, not just the mount (the base is one baked mesh), which is why every state's bounding circle is guarded to stay inside the hex at any heading.
- **The Sanctum compound is REPROPORTIONED at load (`SanctumModel`, `res://scripts/world/sanctum_model.gd`).** The base landmark is an AI image-to-3D model, and the estimator rebuilds an organic silhouette from one three-quarter painting: both takes measured **1.91x / 1.96x** between their shortest and longest radial reach against the 7-hex union's 1.14x, so no scale fits it — matched at its widest it leaves a crescent of its own plot bare, and filled to its narrowest it overhangs a full unit onto a neighbouring hex — and it arrives **2.13 u** tall against the 1.45 budget. `normalize_footprint()` therefore **imposes** the plan instead of measuring it: a radial warp `r' = r * union_r(theta) / model_r(theta)` onto the union of the base's seven hexes (`FOOTPRINT_FILL = 0.97`), one uniform vertical squash to `TARGET_HEIGHT = 1.45`, grounded at Y = 0 and centred on the base hex, baked into an `ArrayMesh` hung under a `MeshInstance3D` named `SanctumFootprint` — the GLB's own nodes are **hidden, never freed**, so the raw geometry stays measurable. Azimuths survive the warp, which is what keeps the gate bearing below meaningful after it. The 7-hex union is a **scalloped outline, not a clean hexagon** (2.646 u at its outer corners, 1.96 u at the notches where two outer hexes meet). `SANCTUM_GATE_MODEL_DEG` is the gate's bearing on the RAW model, found by **vertex sparsity in the kerb band** (85 deg carries 11 vertices where every other azimuth carries 200-900) — a low compound's gate is a gap in its kerb, not a recess in a rampart — and `get_sanctum_mount_rotation()` derives the mount from it so the entrance lands on `BASE_EXIT_DIR`. Held by `tests/test_sanctum_footprint.gd` (6) and `tests/test_base_gate_alignment.gd` (3); the capture harness normalizes and surfaces the model before shooting, because a capture of the raw GLB judges a plan the game never draws.
- `EnemyMoverView` & `EnemyVisualPool` pool enemy nodes, apply a depth-disabled occlusion silhouette pass, aim projectiles at elevated Air unit models (`get_aim_world_position()`), and offload visual interpolation/label formatting to `WorkerThreadPool` when `>= 32` enemies are active.
- **Audio System (`res://scripts/audio/`):**
- Pure-logic `AudioCueSystem` + `AudioBalanceData` (`res://data/audio_balance.tres`) + `AudioSettings` (`user://audio_settings.cfg`) + `SoundManager` node pool.
- Enforces per-cue `min_interval` cooldowns, per-cue `max_voices`, global voice cap (`max_global_sfx_voices = 8`), high-speed/density interval scaling at `2x/3x` speed, and polyphony volume ducking.
- **UI & Controls (`res://scripts/ui/`):**
- `MainMenu` (`res://scenes/main_menu.tscn`) -> `Main` (`res://scenes/main.tscn`).
- `SettingsMenu` & `DisplaySettings` (`user://display_settings.cfg`): machine-bounded resolution & aspect-ratio filtering, PC window modes (hidden on Steam Deck), 5-second confirmation with auto-revert, and `0..100` Background/FX audio sliders.
- `BuildPalette`: Toggle with `B`, inspect with `1–9` or single click, confirm build with `Enter`, a second click, or double-click.
- `TowerPanel`: **Selling takes two presses** — the first arms the button (`_sell_armed_for`, keyed by `tower_id`, so changing selection disarms), the second sells. Confirming a Rite tower's sale states that the Rite is **not** refunded. Selling is irreversible and Rites are never returned, so a single misclick used to destroy both the tower and a drawn Rite.
- `IntelPanel` & `TelegraphLayer`: Pre-wave Intel preview; post-boss "BOSS SLAIN / Next Faction" banners automatically clear when the next wave starts. The Intel panel **folds away on demand** (`HIDE`/`SHOW` in its header; session state, survives refreshes and waves): every content row hides, but the header and the Reckoning/Ledger warning line stay on screen — a minimised panel must never hide `THE DEBT IS CALLED` (guarded by `tests/test_intel_panel_collapse.gd`).
- `ForkDecisionPanel`: The COMPANY DROP route decision (see §4) — a left-rail window that opens expanded when a fork is surveyed, holds the wave until a route is picked, then minimizes to a one-line bar. Its frame is fitted ONCE to the free space between the intel panel and the wave controls (and held for the life of that decision), so the two left-rail windows can never overlap as the intel panel grows with the wave's warnings; the route cards scroll inside it. The frame is sized to what the decision NEEDS (`DECISION_BASE_HEIGHT + DECISION_CARD_HEIGHT * routes`, capped by the rail and by `EXPANDED_HEIGHT`), so a two-route survey is a small window rather than a full-rail slab.
- `CameraRig`: Orthographic (`size 7..48`, default `18`), WASD/arrow pan, middle-mouse drag pan, single-finger touchscreen drag pan, mouse-wheel & two-finger pinch zoom, `Home` (focus base), `End` (focus spawn/preview).
- **Background input:** The `PlayerInput` autoload (`WindowInputGate`) gates viewport input and polled camera controls on game-window focus and minimize state. Losing focus cancels mouse/touch gestures, but never pauses or changes SimClock speed. The gate re-derives focus from the LIVE window every frame (`_process` polls `has_focus()`), so a dropped `focus_entered` — which the editor can swallow for an embedded game after a minimize/maximize — self-heals next frame instead of leaving the game ignoring ALL input. (`Engine.is_embedded_in_editor()` is NOT usable as an exemption: the headless test harness reports it true, so the focus tests must keep passing.)
- **HUD window consistency (rules — keep them):**
- **One fixed frame per window.** A HUD window has a single size for its whole life, set by constants (`TowerPanel.PANEL_WIDTH` x `PANEL_HEIGHT`), never derived from its content, so it cannot resize as the player interacts with it. `TowerPanel` is the same size for all 11 towers and every state (build preview, T1, T2 fork, T3, T4).
- **Variable content scrolls vertically, never horizontally.** Anything whose height can grow (readouts, the upgrade ladder, site auras) lives in a `ScrollContainer` inside the fixed frame with `horizontal_scroll_mode = SCROLL_MODE_DISABLED`; overflow scrolls up/down instead of growing or clipping the window. A HUD window never shows a horizontal scrollbar — wide content is wrapped, not scrolled sideways.
- **Text never sets width.** A `Button` does not wrap and its minimum width is the full width of its longest line, so buttons carry only short, pre-broken labels and never a description; all variable text is a wrapping `Label`. A side-by-side pair (the T3 fork) gives each column half the inner width and its buttons must fit that half. Enforced by `test_build_menu_ui.gd::test_04`.
- **HUD scale is bounded.** The whole UI is authored at `DisplaySettings.UI_BASE_SIZE` (1152x648) and scaled by `clampf(window_height / 648, UI_MIN_SCALE, UI_MAX_SCALE)` via the `UiScale` autoload; never set `content_scale_size` from the chosen resolution.

---

## 10. Playtest Telemetry, Command Logs & StrategyTracker Director API

Full reference and future `WaveDirector` integration recipes live in `res://PLAYTEST_TELEMETRY_AND_DIRECTOR_API.md`.

- **Cloud Telemetry (`ZivaAnalytics` Autoload — `res://addons/ziva_analytics/ziva_analytics.gd`):**
- Coordinated by `PlaytestRecorder` (`res://scripts/telemetry/playtest_recorder.gd`, attached at `GameState.playtest_recorder`).
- Emits `run_started`, `wave_completed`, `boss_outcome`, `settlement_called`, `reckoning_triggered`, and `run_ended` (followed by `ZivaAnalytics.flush()`) during live interactive runs; automatically suppressed during headless tests, bot simulations, and `replay_command_log()`. `wave_completed` carries the CYCLE state at wave end (`settlements`, `ledger_reckonings`, `rite_debt`, `settlement_pending`), so differencing `settlements` across waves gives the run's cycle length; `run_ended` reads `rites_drawn` from `TowerSystem.rites_drawn_total` (authoritative — `rites_changed` fires on spends too) and adds `settlements` / `ledger_reckonings`.
- Optional Playtester Handle on `MainMenu` is persisted in `user://playtest_profile.cfg` and passed to `ZivaAnalytics.identify()`.
- **Silent-death forensics (`RunDiagnostics` — `res://scripts/core/run_diagnostics.gd`, one node under `MainSceneController`):**
  - A run can die leaving *no* trace: the recorder only saves on a clean exit, and on 2026-12-06 a 55-wave run ended with no engine error, no WER entry, no minidump, no reboot, and memory flat by measurement — nothing in the project could say what it had been doing. `RunDiagnostics` closes that hole by appending one flushed line to `user://run_diagnostics.log` at three moments: a **crumb** written *before* each heavy or risky operation (`path_preview:ext=10:w53`, `post_boss:commit_growth:w51`, `wave_start:tower_system:w51`, `settlement_collect:w51`, `roster_lock:w51`), a **STALL** line when a frame gap passes `STALL_WARN_MS` (1.5 s) naming the open crumb path, and a **HEARTBEAT** every 5 s carrying seed, wave, state, lives, corruption, tower/unit counts, the event log's tail and static memory. Crumbs nest (`wave_start:tower_system:w51 > settlement_collect:w51`); the file is size-bounded (`MAX_BYTES`, trimmed with a `[trim]` marker) and inert headless, so tests, bot harnesses and replays never write. **When a run dies silently, read this file first.**
- Any F3 `DebugPanel` cheat or `--start-*` launch override marks `GameState.debug_tainted = true` and logs a `debug_action` event so debug runs are distinguishable from organic playtest data.
- **Stopgap Collector Mirror (`AnalyticsMirror` Autoload — `res://scripts/telemetry/analytics_mirror.gd`):**
- Dual-send companion to `ZivaAnalytics`. When `playtest/collector/endpoint` is set, `PlaytestRecorder` mirrors every telemetry event (`track` / `identify` / `flush`) to that collector too, using the identical `{key, sdk, events:[...]}` wire format, so a collector built for either channel ingests both. `playtest/collector/key` is an optional shared secret.
- Empty `playtest/collector/endpoint` (the default) leaves the mirror **inert**: no network, safe to ship dormant. It is suppressed in headless runs and during replays, like the recorder.
- A ready-to-deploy Cloudflare Worker + D1 collector (CORS-safe for web builds) lives in `res://tools/analytics-collector/`. Remove the mirror once Ziva's own ingest is healthy.
- **Persistent Command Logs & Deterministic JSON Replay (`user://playtest_logs/*.json`):**
- `GameState._log_command()` records `tick`, `wave`, `state`, and spatial placement context (`is_overlap_hex`, `min_path_dist`, `path_progress_ratio`).
- `PlaytestRecorder` auto-saves full run JSON files to `user://playtest_logs/` on Game Over, run restart, Quit to Main Menu, and window close, and provides **"Copy Run Log"** buttons on `GameOverScreen`, `InGameMenu`, and `DebugPanel`.
- `GameState.export_command_log_dict()` and `GameState.import_and_replay_json(json_str)` (or **"Replay Clip"** in `F3` `DebugPanel`) round-trip hex coordinates (`{"q": x, "r": y}`) through JSON with 100% deterministic fidelity via `replay_command_log()`.
- **The rolling diagnostic logs are BOUNDED (`event_log`, `spend_log`).** An endless run must not grow memory without bound: measured on a real headless run, `event_log` + `spend_log` were the dominant per-wave growth (~200 KB/wave, ~2/3 of all growth), exactly because they were kept for the whole run. Past `MAX_EVENT_LOG_ENTRIES` (60000) / `MAX_SPEND_LOG_ENTRIES` (20000) the OLDEST entries are dropped (keeping `LOG_TRIM_KEEP_RATIO` = 0.8), and the event log leaves a visible `log_trimmed` marker so a trimmed run is never mistaken for a complete one. **`command_log` is deliberately NOT capped** — it is the deterministic replay INPUT, and trimming it would silently break `replay_command_log()`.
- **Quarterly Report + Director Dossier (shipped, Roadmap §§10–11):** `GameOverScreen` presents one fixed-frame, vertically scrollable debrief: Run Summary (wave reached, fatal breach, executive outcomes, and Reckoning survival/rogue casualties), Director Dossier (up to two plain-language reasons for units that actually deployed), and Tower Ledger. `QuarterlyReport` reads the deterministic event log; wave-start entries snapshot Director rationale and fairness swaps. Notes exclude fairness-swap types and undeployed picks, distinguish absent scouting history from low measured coverage, and describe factors rather than claiming they caused the loss. The tower ledger aggregates effective HP/shield damage (no overkill) and finishing blows per instance, including previously removed towers; auxiliary targets and unknown sources are not credited. Indirect support attribution and live coverage Intel are deferred. Copy Run Log keeps the raw loss report, strategy digests, command/spend logs and deterministic event log; analytics payloads are unchanged.
- **Strategy & Director-Invalidation Detection (`StrategyTracker` — `res://scripts/telemetry/strategy_tracker.gd`):**
- Pure-logic (`RefCounted`) analyzer owned by `GameState.strategy_tracker`; emits `GameState.wave_strategy_evaluated(wave_number, digest)` at the end of every wave.
- Detects 9 strategy/exploit flags: `spawn_camp_invalidation`, `unscouted_backline_hiding`, `intel_retcon_churn`, `counter_pick_neutralized`, `t2_unbranched_spam`, `cap_dodging`, `monoculture_spam`, `rite_brinkmanship`, and `cc_killbox_stall`.
- Exposes `StrategyTracker.get_director_feedback_profile(tower_system, window_waves)` returning rolling `[0.0..1.0]` strategy scores, `extended_branch_mix`, `potential_tag_coverage` (including unscouted towers), and `counter_unit_efficacy` ready to feed into `WaveDirector.generate_wave()`.

---

## 11. Engineering Conventions & Project Layout

- **Data-Driven Resources:** All game data lives in `.tres` files under `res://data/` (`data/towers/`, `data/upgrades/`, `data/units/`, `data/units/bosses/`, `data/biomes/`, and `data/*_balance.tres`). Never scatter balance numbers through logic.
- **Pure Logic vs. Nodes:** Core systems (`HexGrid`, `HexMath`, `HexSpatialIndex`, `PathGenerator`, `TowerSystem`, `TowerInstance`, `CombatUnit`, `UnitLeveling`, `WaveDirector`, `WaveRoster`, `CoverageTracker`, `StrategyTracker`, `AudioCueSystem`, `DisplaySettings`, `AudioSettings`) extend `RefCounted` so they can be tested headlessly without a scene tree.
- **Deterministic RNG:** All randomness uses seeded `RandomNumberGenerator` instances passed into systems. Never call global `randf()` or `randi()`.
- **Typing:** Always use `class_name` and explicit static type annotations on every `var`, parameter, return type, and signal.
- **Cross-System Signals (`GameState` & `TowerSystem`):**
- `wave_started(wave_number)`
- `wave_ended(wave_number)`
- `wave_strategy_evaluated(wave_number, digest)`
- `command_recorded(entry)`
- `enemy_spawned(unit)`
- `enemy_died(unit_id)`
- `enemy_leaked(unit_id, leak_cost)`
- `boss_killed(wave_number)`
- `boss_leaked(wave_number)`
- `path_extended(growth_result)`
- `fork_decision_changed(pending, chosen_index)` — a fork survey opened (the wave is now held), was answered, or was re-opened
- `fork_decision_attention_requested(reason)` — the open route decision needs the player now: `"wave_blocked"`, `"button"` or `"hotkey"` (hotkey `R`)
- `tower_damaged_enemy(tower_id, tower_type, unit_id, unit_tags, amount, damage_tag)`
- `event_triggered(event_id, display_name, category, banner_text, banner_color)`
- `settlement_called(rogue_count, severity, leak_cost)` — the meter reached its ceiling and the call is now sealed; the pack and its per-leak cost are frozen at this moment and collected at the next wave start.
- `tower_jammed(tower_id, hex)` — a Rigged tower actually went dark this moment (a scheduled jam or a LOAD SHEDDING roll at wave start), not merely a jam roll.
- `grid_overdrawn_called(overage, next_wave)` / `load_shedding_started(wave_number)` / `load_shedding_settled(wave_number)` — THE GRID: the block tripped (sealed), the outage itself, and the settle (Jank back to each rig's baseline, account cleared).
- `tower_keep_changed(tower)` — a rig joined or left the KEEP contract (per-rig toggle or the auto-keep policy).
- `doctrine_draft_opened(options)` / `doctrine_taken(doctrine_id, owned_count)` — the DOCTRINE DRAFT opened (the intermission after a survived reckoning; `options` are card ids) and a policy was sworn. From that moment its bill is standing settlement debt.
- `doctrine_draft_reminder(wave_number)` — a draft is STILL face-up (one reminder per intermission while it waits). The pick never holds the wave; the reminder is the anti-inattention half of that deal (added after the first Phase C playtest left a draft open from wave 25 to its death at wave 47).
- `reckoning_started(rogue_count, severity, leak_cost, spawn_world_pos, kind)` — `kind` is `"corruption"` (the meter's settlement was collected) or `"ledger"` (THE LEDGER came due, Corruption-independent). The HUD names the two differently, so the alert must carry the distinction rather than infer it.

### Directory Structure

```text
res://
├── AGENTS.md
├── TOWERS.md            # Register: all 11 towers + 77 upgrade nodes (ids, costs, effects, node index)
├── UNITS.md             # Register: all 16 units + 5 bosses + Rogue Entity + ability reference
├── PLAYTEST_TELEMETRY_AND_DIRECTOR_API.md
├── data/
│   ├── audio_balance.tres
│   ├── director_balance.tres
│   ├── path_balance.tres
│   ├── tower_balance.tres
│   ├── unit_balance.tres
│   ├── visual_theme.tres
│   ├── biomes/         # BiomeData resources (urban_center.tres)
│   ├── directives/     # 8 Corporate Directive notices (DirectiveData)
│   ├── doctrines/      # 12 DoctrineData resources (run-long policies, each with its bill)
│   ├── towers/         # 11 TowerData resources
│   ├── upgrades/       # 77 UpgradeNode resources
│   └── units/          # 16 regular UnitData + rogue_entity.tres + bosses/ (5 Boss UnitData)
├── scenes/
│   ├── main_menu.tscn              # Main entry scene (MainMenu + SettingsMenu)
│   ├── main.tscn                   # Primary gameplay scene (MainSceneController)
│   └── benchmark_300_enemies.tscn  # 3D performance benchmark scene
├── scripts/
│   ├── audio/          # AudioBalanceData, AudioCueSystem, AudioSettings, SoundManager
│   ├── core/           # SimClock, GameState, HexMath, HexSpatialIndex, DisplaySettings, VisualThemeData
│   ├── director/       # WaveDirector, WaveRoster, CoverageTracker, DirectorBalanceData, DirectorSimulator, DirectiveData, DirectiveLibrary
│   ├── doctrines/      # DoctrineData, DoctrineLibrary, DoctrineSystem (run-long policies drafted after survived reckonings)
│   ├── events/         # RunEventSystem, EventData, EventBalanceData, EventLibrary
│   ├── objectives/     # ObjectiveSystem, ObjectiveInstance, ObjectiveData, ObjectiveBalanceData, ObjectiveLibrary
│   ├── path/           # HexGrid, PathGenerator, PathConstants, PathBalanceData
│   ├── telemetry/      # StrategyTracker, PlaytestRecorder
│   ├── towers/         # TowerData, UpgradeNode, TowerInstance, CombatUnit, TowerSystem, TowerLibrary, TowerBehaviorRegistry, TowerBalanceData
│   ├── ui/             # MainMenu, InGameMenu, SettingsMenu, TopBar, BuildPalette, TowerPanel, IntelPanel, ForkDecisionPanel, WaveControls, BossBar, TelegraphLayer, GameOverScreen, DebugPanel, PlaceholderIcons
│   ├── units/          # UnitData, AbilityData, UnitAbilityRegistry, UnitLeveling, UnitLibrary, UnitBalanceData, LossReport
│   └── world/          # MainSceneController, TerrainView, PathView, RoadTileModels, SanctumModel, AuthoredTowerModels, OverlayView, TowerFactory, TowerView, EnemyVisualPool, EnemyMoverView, CombatEffectsView, CameraRig, BiomeData, BiomeLibrary, BiomeTileModels, AuthoredTileModels, PlaceholderModels, Benchmark300Enemies
└── tests/              # Headless & scene test suites (run via run_tests on res://tests)
```
