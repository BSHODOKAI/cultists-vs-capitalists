# ROADMAP — Ideas to Ponder

> **These are not commitments.** This file is a parking lot for forward-looking ideas so the
> timeless reference in [`DESIGN_BIBLE.md`](DESIGN_BIBLE.md) stays clean. Nothing here is
> promised or dated — with one exception: **§14 (Now / Next / Later) carries the current working
> order and the systems shortlist.** Everywhere else, treat every line as a conversation starter.
> Names in quotes are working titles in the game's own voice.
>
> **Shipped work moves out.** The full record of what is done — measurements, tables, the lessons
> each pass cost, and the follow-ups it left — lives in [`COMPLETED.md`](COMPLETED.md). When work
> ships, move its detail there and leave a one-line `✅` here pointing at it, so this file stays
> something a human can scan.
>
> **Historical context:** runs are endless, and the intended audience remains the developer and
> close friends, so large content lifts (new factions, new cults) stay deferred.
>
> When an idea here becomes real design, move its **flavor** into the design bible and its
> **mechanics** into `AGENTS.md`.

---

## 1. Player-Side: More Cults, More Occultisms

The current cult is Lovecraftian. The design's *shape* (see Design Bible §8) is built to host
other traditions without losing the game's identity. Ideas to think about:

- **What traditions fit the "scrappy underdog repurposing junk" mold?** Candidates worth pondering:
  folk-saint / Santa Muerte devotionalism, hoodoo and rootwork, Norse runecraft, Theosophy and
  séance culture, urban shamanism, cargo-cult millenarianism (the game already has a cargo-cult
  windfall event — is that a seed?).
- **What is the shared meter called per cult?** Corruption/Rites/Reckoning is the Lovecraftian
  framing. Another cult might call the same bargain by a different theological name. Question to
  settle before building: **generalize Corruption behind a per-faction abstraction**, or clone it
  with new flavor? (Generalizing is cleaner; cloning is faster but risks drift.)
- **How does the cult choose at run start?** A faction-select screen, a seed-driven assignment, or
  an unlock progression?
- **Do cults share towers or have their own rosters?** Shared roster = less content, less identity.
  Own roster = the full tower pipeline (`data/towers`, upgrades, models, icons, cues) per cult.
- **Do enemy factions react differently to different cults?** The Wave Director already
  counter-picks by tag; a different cult presents a different coverage profile for free.

---

## 2. Corporate-Side Expansion

- **A fifth corpo faction** — the modern-capitalism angles not yet used: surveillance/social media,
  pharma, creditors/debt collectors, regulators, privatized utilities, media/propaganda. Each wants
  a distinct combat identity (Design Bible §8).
- **Sub-brands and subsidiaries** — bosses as *executives* invites named individuals and
  departments under the existing factions. Cheap way to add character without a new faction.
- **Event-deck growth** — the run-events deck is already a shuffled, non-repeating rotation
  (§8 of `AGENTS.md`). More buff/debuff cards, especially ones that reference corpo activity
  ("Hostile Audit", "New Subscription Tier", "Regulatory Capture"). Keep debuffs **soft** — no
  instant life loss.

---

## 3. Systems the Bible Now Implies

These are consequences of writing the bible down, not features anyone requested:

- **A per-faction "bargain" interface** — if more cults arrive, Corruption/Rites/Reckoning likely
  needs to become a pluggable shape so each cult supplies its own names and flavor without
  duplicating logic.
- **A content-lint for theme** — a lightweight check (a test, a skill step, or a checklist app) that
  flags new content failing the Design Bible §9 pre-flight (name pattern, emoji/register in
  strings, missing "bill" on a power-granting node). Optional, but it would stop drift.
- **Faction identity in the data layer** — today factions are mostly strings + colors. If cults
  multiply, a `FactionData` resource (name, voice line, palette, altar/UX flavor) would centralize
  what's currently spread across constants.

---

## 4. Presentation Polish

The pipeline now ships alongside the placeholders — **not** a mandate to replace systems that work.
The passes that have already shipped (authored meshes, title/menu identity, music/ambience, and the
4096² albedo pass) are recorded in
[COMPLETED.md §4](COMPLETED.md#4-presentation-polish-shipped-record).

- ✅ **Authored 3D meshes** — the Cult Sanctum (now the fidelity baseline), the Urban Center and
  Cooling Basin terrain kits, the Rogue Entity, the Congregation's blocker mobs, the first cult
  towers. → [record](COMPLETED.md#41-authored-3d-meshes)
- ✅ **Title/menu identity pass** — boot splash, main-menu background, logotype and
  `menu_theme.tres`. **One caveat stands:** the logotype is a generated raster — reproduce it as
  real type before shipping, so it cannot garble and can be localised.
  → [record](COMPLETED.md#42-title-and-menu-identity)
- ✅ **Music/ambience** — per-biome movement playlists, crossfaded by `SoundManager`.
  → [record](COMPLETED.md#43-music-and-ambience)
- ✅ **The 4096² albedos (2026-12-10)** — 58 albedos → 2048², tracked PNGs **1261 → 422 MB**,
  import cache **4 370 → 1 969 MB**.
  → [record](COMPLETED.md#45-the-4096-albedo-pass-2026-12-10)

- **The remaining roster work — the live inventory (2026-12-10):**
  - **Towers 3/11 authored** (`hexed_nail_gun`, `chanting_choir`, `the_congregation`); all 11 have
    concept takes. The other 8 render procedurally, loudly, by design.
  - **Units 0/16 modelled; concepts 4/16** (`sponsor_mech`, `gig_van`, `acquisitions_rep`,
    `drone_carrier`) — 12 need concepts first. **Bosses 0/5 modelled; concepts 5/5.** The Rogue
    Entity and the blocker mobs are done.
  - **Objective landmarks 3/15 mounted** (the Basin's, 2026-12); 12 concepts await models.
  - **Projectiles + impact bursts: 100 % procedural** (`PlaceholderModels.get_projectile_mesh`) —
    11 tower signatures plus damage-tag fallbacks.
  - **Banners: procedural text panels** (`TelegraphLayer` StyleBoxFlat + Label) — no art yet.
- **Open follow-ups left by the albedo pass**
  ([record](COMPLETED.md#45-the-4096-albedo-pass-2026-12-10)):
  - **The GLBs still embed their own 4096² bake** (~1.1 GB of `assets/generated`, ~95 % of each
    file); re-embedding the 2048² albedo would save a further ~0.8 GB of tracked + shipped weight —
    a §19 Phase 0 decision, because the overhaul is what multiplies the count.
  - **`city_block_a`** — a superseded take with zero references (~41 MB); policy says superseded
    takes are removed, not archived in place, so it awaits the owner's nod.
  - **The wallpapers** (`assets/generated/*wallpaper*`, `*_bargain_*`, ~37 MB) have zero code
    references and sit in an exported folder — they ship in every build unless moved or excluded.
  - **The exported PCK is still un-measured** — re-measure on the next export.
- Localization-ready strings (the two-register voice in Design Bible §4 should survive translation).
- **The 3D asset pipeline is established — use it, don't rebuild it.** The entry point for a new
  asset is the `create-3d-asset` skill (`.ziva/skills/create-3d-asset/SKILL.md`); the concepts are
  the target at their own value ([`concepts/README.md`](graphics_generation/concepts/README.md));
  the pipeline's non-negotiable rules and the traps that already cost hours are in
  [COMPLETED.md §4.4](COMPLETED.md#44-the-3d-asset-pipeline-established-the-sanctum-is-its-first-result).

---

## 5. Open Questions to Settle Before Big Moves

- **How central is the Corruption bargain?** If it's the game's thesis (the bible argues it is),
  new cults and systems should orbit it. Confirm.
- **Is "the cult" ever the player's *enemy*?** Rogue Entities already imply the player's own rot can
  turn on them. Worth pondering whether a future mode leans into that.
- **Multiplayer?** Out of scope here, but if co-op is ever considered, the faction/cult split and
  the deterministic seeded systems are assets — note it and move on.
- **Pacing:** What are the target waves and minutes for new and experienced players? Where should a smooth rise become an intentional endless-mode wall? Verify against the current build (§§7, 14).
- **Progression:** Should any unlock gate content the Director can field? Keep base-tower gating deferred until threat coverage is proven (§13).
- **Competition:** Is sharing a seed with friends enough, or is a leaderboard worth building?

---

## 6. Air Control: Beyond the Dead Air Altar

`dead_air_altar` (see `AGENTS.md` §5) shipped as the first tower to reach **Air** at all — a
continuous slow aura with an Electric "Grounding" synergy. Two further air-control designs were
scoped and deliberately deferred:

- **Skyline Anchor — hard-CC anti-air.** A bolas / harpoon / net emplacement that pins drones:
  periodic `root` / `stun` and, most interestingly, **path displacement against Air** (dragging
  drones *backward* along the skyway). Displacement against air is engine-supported today
  (`CombatUnit.displace_along_path` carries no ground restriction) but no tower uses it —
  `propane_pulse` and `deep_grasp` are both ground-only. Subject to the usual 3× DR budget and
  Boss immunity, so a boss fight is unaffected. Distinct niche: a burst "stop the swarm now"
  answer rather than an attrition slow.
- **Weather Modification Array — full hybrid air-control tower.** A flagship rig pairing a slow
  aura with a periodic AoE hard CC, branching Revealed (mass root, "the sky is commanded") vs
  Rigged (overvolted Electric static-stun), plus a Rite branch. Reuses the `dead_air_altar`
  groundwork (the `AIR_CONTROL` mode and grounding plumbing) and would be the most content-heavy
  option (7 nodes, new models / icons / cues).

Both were set aside so v1 could ship the smallest change that closes the air-control gap without
overlapping `tentacle_storm_drain` (ground-only control) or `jammer_choir` (stun byproduct).
Revisit if air ever needs a harder counter than a slow.

---

## 7. Pacing: Difficulty Curve and Boss Interval

✅ **Shipped:** the candidate A scaling changes and five-wave boss cadence (first boss still at wave
10, boss HP anchored to wave number). The measurements are the
[candidate experiments](tests/baselines/phase2_candidates.md) and the
[interval experiment](tests/baselines/interval_experiment.md); the full shipped note is
[COMPLETED.md §7](COMPLETED.md#7-pacing-shipped-record). Those are historical measurements, not
current human reach targets. Next is reliability and pacing verification (§14), not another tuning
pass by default. The options below are retained as future ideas.

**Ideas to ponder**

- **Shorter intervals (5 to 7 waves between bosses).** Path growth, objectives, and faction rotation all hang off the boss, so more bosses means more of the game's best decisions per run. The Coalition finale becomes reachable inside a normal run.
- **Keep 10 waves, add a mid-interval beat.** An elite wave, objective event, or director "audit" at wave 5 of each interval, so the long stretch stops being monotonous.
- **Variable interval length.** Short early (so new players see variety quickly), longer later.
- **Shape, not height.** The goal is a death curve that rises smoothly, so players can say why they died, rather than a cliff where income stops mattering. A spiral is acceptable as an endpoint; an unreadable one is not.
- **Fiscal framing as the unit of progress.** One interval is a **quarter**, one cycle is a **fiscal year**, and the Coalition interval is the **annual shareholder meeting**. Pacing a year to fit a typical run makes the framing real.

**Things that would need re-anchoring if the interval changes**

- Event cadence (currently every 3 to 7 waves).
- Early-wave guards pinned to fixed wave numbers (Cloaked withheld until after the first boss, first objective, no event on the first boss wave).
- The director's adaptation lag, which becomes a larger share of each faction's stay.
- Boss scaling and telegraph shortening, which should key off boss index rather than wave number.

**Open questions**

- Is the spiral a designed wall or an accident of compounding scaling terms? (The test plan isolates this.)
- What run length in real minutes is the target?

*Companion: Balance & Pacing Test Plan.*

---

## 8. Run Identity: "Creeds"

Every run currently starts identically: same resources, same full roster, same options. A **Creed** is a starting rule set chosen before wave 1 that changes the shape of the bargain for that run.

**Examples to ponder**

- A Creed that locks out the Rigged branch in exchange for a higher Corruption ceiling.
- A Creed that starts rich in Scrap and poor in Offerings.
- A Creed that opens with Rites available at a higher starting Corruption.
- A Creed that favors support and blocker towers at the cost of raw damage.

**Why it is attractive**

- Data-driven and cheap compared with new factions or rosters.
- Forces a build identity per run, which directly attacks run sameness.
- A low-cost way to learn which rule changes players enjoy before committing to full new cults (see section 1).
- Slots naturally into meta-progression as an unlock (section 9).

**Guardrail:** a Creed must change the bargain, not just hand out power. Every Creed should name what it costs.

**Open questions**

- How many Creeds before the choice becomes noise (3, 5, 8)?
- Can Creeds be combined, or is it strictly one per run?

---

## 9. Meta-Progression: Unlocks, "The Ledger", and "Fine Print"

**Design principles**

1. **No unbought power.** Permanent flat bonuses (global damage, extra lives) remove the bargain and are off-theme. Prefer breadth over raw power.
2. **Reachable within the real run length.** Unlock conditions must be achievable at the length runs actually last (see section 7).
3. **Leaderboard-fair.** Seeded runs should remain comparable between friends.

**Ideas to ponder**

- **Firsts and codex.** The existing content already forms a checklist: upgrade nodes, event cards, bosses, units, objectives. Completing a first (first Reckoning survived, first capstone on a branch, first Coalition boss) unlocks Creeds, Fine Print clauses, or codex entries. Codex entries double as intel for the player.
- **"The Ledger" (the thesis as meta).** At run start the player may borrow: a stronger opening in exchange for the next run starting with Reckoning pre-charged. Debt carries across runs and must have a reset rule so it cannot become a permanent spiral (mirror the in-run Reckoning debt reset).
- **Corporate memory (opt-in).** The director starts the next run already leaning against the player's most-used tags. Paired with the Dossier (section 10) it reads as an opponent with a file on you.
- **"Fine Print".** Optional difficulty clauses chosen before a run (larger budgets, elite affixes, fewer lives) that multiply score or payout. Unlocked progressively, in the style of ascension levels.
- **Sanctum hub (low priority).** A basement that grows into a cathedral as the flock grows; a presentation home for the other unlocks rather than a source of power.
- **Tower provenance (low priority).** Heavily used towers earn a name or scar as a late mastery layer.

**To avoid:** a permanent "+lives" or "+damage" track, and any payout so steep that deep runs are required to make progress.

**Open questions**

- What is the meta currency, and what is its in-fiction name?
- How many runs should it take a new friend to earn their first unlock?
- Should unlocks gate towers at all? (See section 13; the answer is probably not at first.)

---

## 10. Director Legibility: The "Dossier"

✅ **Shipped: Post-run Dossier** — the Quarterly Report explains up to two picks for units that
deployed, using the Director's recorded reasons, and does not claim a pick caused the loss.
→ [record](COMPLETED.md#10-director-legibility-shipped-record)

**Still deferred**
- **Live coverage readout.** A small intel view of the player's current coverage by enemy tag, so the player can see the gap before the director exploits it.
- **Events stay hidden.** Legibility applies to the director's reasoning, not to the event deck. Event cards remain unadvertised, in keeping with the design bible.

**Risks**

- Showing the player the director's formula makes it gameable. The Dossier should explain outcomes after the fact, and the live readout should show the player's own coverage, not the director's scoring.

---

## 11. Scoring, the "Quarterly Report", and Tower Stats

✅ **Shipped: Quarterly Report** — one Game Over debrief with wave reached, cause of loss, boss and
Reckoning outcomes, and directly attributable damage and finishing blows by tower instance.
→ [record](COMPLETED.md#11-quarterly-report-shipped-record)

**Still deferred:** quarters as a score, additional run metrics, and role-aware tower accounting below.

**Per-tower stats, shown as two numbers**

- **Contribution:** damage, kills, and damage per resource invested. For support and control towers, **attributed** contribution: damage taken by slowed or buffed enemies, bonus damage added by auras. Without attribution the four non-attacking towers always look worthless.
- **Bill:** what the tower cost the run in Corruption fed, Scrap spent on Jank, Rites drawn. This is the thesis as a statistic: a Rite tower may top the damage chart and also top the bill chart.
- Efficiency is compared within a role, not across the whole roster.
- Flavor: "Most Valuable Asset" and "Underperforming Asset, flagged for restructuring."

**Also useful for balance:** aggregated across runs these stats are pick rate, contribution, and bill data for tuning.

**Open questions**

- Should the debrief show seeds so friends can replay the same run?
- How is role defined for towers that straddle roles?

---

## 12. Mid-Run Bargains: "Pacts", "Subcontracts", and Enemy Affixes

- **Pacts.** After each boss (the same beat as path growth), offer one of three powers, each with a bill. A draft that shapes the build mid-run and counters the solved-meta problem.
- **Subcontracts.** At intermission the player may accept a larger wave budget in exchange for a payout. An optional bargain between waves with no new system.
- **Enemy affixes.** Elite modifiers ("Insured", "Outsourced", "Compliant") that give existing units new behavior without adding units.

**Guardrail:** debuffs and contracts stay soft; none should be an instant loss.

---

## 13. Tower Unlock Gating: Deferred, With Guardrails

Starting with a smaller roster would help onboarding and give early runs an arc. It also interacts dangerously with the adaptive director, in two ways:

1. **Hole punishment.** A gated roster leaves coverage gaps, and the director's job is to exploit gaps. A player without an answer to a threat the director can already field is simply losing.
2. **Niche starvation.** The director avoids what the player can handle. A player who unlocks an air-capable tower may find the director quietly stops fielding air, so the unlock appears to have been wasted.

**Principles to adopt before any gating**

- **No threat before its answer.** Maintain one table linking the first appearance of each enemy tag or ability to the towers that can answer it. The unlock schedule and the director's introduction schedule must both obey it.
- **Punish monoculture, not adoption.** Counter-pressure should scale with how concentrated the player's coverage is, not with whether it exists. A single new tower should not be able to make a whole enemy tag disappear.
- **Gate depth before breadth.** Prefer gating upgrade nodes, Creeds, Pacts, and codex entries over base towers; those cannot create coverage holes.

**Candidate mitigations to test**

- **Faction signature floors:** each faction's waves guarantee a minimum share of its signature tag.
- **Counter-bias saturation:** counter-pressure on a tag stops growing past a point.
- **"Honeymoon" window:** coverage from towers built in the last few waves is hidden from the director, so a new tower's niche appears at least once.
- **Showcase wave:** after a new tower is built, the director deliberately includes the tag it answers once.
- **Role-complete unlock pairs:** unlock towers so that no single unlock is the only answer to a threat.

**Status:** hold gating until the test plan's unlock-safety experiments pass.

---

## 14. Now / Next / Later (the current working order — updated 2026-12-11)

> This is the one section that carries a working order. Still not a promise — but it *is* what is
> being worked on; the other sections remain the parking lot.

### Now — the open calls

The 2026-12-10 systems week shipped in full (items 1–4 and 6–7), and the dev-report turn that
followed it is closed — the record is
[COMPLETED.md §14](COMPLETED.md#14-the-systems-week-and-the-dev-report-turn-shipped-record). What is
left of it is calls to make and one action to send:

1. **Analytics path** — keep the Cloudflare mirror as the source of truth while Ziva's hosted ingest
   is broken; `BUG_REPORT_ANALYTICS.md` is filled (version + repro). **Only remaining action: send it
   with the `/export-logs` zip.**
2. **Late-game growth freeze** — decision brief **§14.6**: accept + announce the freeze, or fund a
   designed answer.
3. **District gameplay identity** — design brief **§14.7**: confirm post-overhaul sequencing and
   density as the first experiment.

**Open performance residuals** (the record, and the recipes to re-measure them, are in
[COMPLETED.md §16.4](COMPLETED.md#164-stutter-panning-and-the-growth-moment-2026-12-measured)):

- The first tower **PLACE** costs ~54 ms (terrain chunk rebuild + `TowerView` build); the first
  tower ARMED/selected is warm now.
- The **wave-45 three-lane scenario** is over budget and sim-bound (18.83 ms against a 16.67 ms
  assertion) — pre-existing.
- The **preview intermission's** one-frame extension search (27–45 ms, once per five waves) is a
  deliberate load-style cost, kept single-frame for determinism.

### 14.6 — Late-game growth freeze (decision brief)

**Evidence** (the §16 acceptance check 4 —
[record](COMPLETED.md#161-prototype-and-acceptance-checks)): the extension search refuses on ~9/10
seeds from **~wave 73** — every
candidate fails the H1–H5 hard constraints and the ordered fallbacks (lower overlap → shorter
extension → condemn → skip and log). **No run in the data has reached it yet** (deepest ended W58,
deepest live W55), so it is a *future cliff* in a mode whose promise is endless — and today it would
arrive silently, as an error-logged skip.

- **A — Accept, and make the wall legible (recommended now).** The map's growth becomes a surveyed end
  state: spawns stay on the mature lanes; bosses, the Ledger and the waves continue. Wire it as
  PRESENTATION, not silence: a one-time `TelegraphLayer` banner + Intel line (`THE MAP IS FULLY
  SURVEYED — the roads will grow no further`), plus a `RunDiagnostics`/event entry so telemetry can
  see when it happens. Cost: ~a day, touches no rule.
- **B — Fund a designed answer.** Loosen the search progressively with depth (raise
  `CONDEMN_MAX_HEXES` past a commit threshold, shrink `MIN_LANE_LENGTH_FLOOR`, or allow a mid-lane
  fork). Each touches a rule with its own guard suite (H1–H5, condemnation), changes lane count, and
  ripples into delivery windows and performance expectations; needs re-taken baselines. Weeks of work,
  and unverifiable today — nothing reaches W73.
- **C — Middle.** A last-resort "extend an existing lane from its own spawn end" pass (no new fork,
  relaxed overlap only). Smaller than B, still rule-touching.

**Recommendation:** take **A** now — cheap, honest, and testable today via the `--start-wave`
override (push a run to 73 and watch the banner); re-open the decision in fresh data when a run
actually reaches the freeze. **Decision needed: approve A (and its banner copy), or fund B/C.**

### 14.7 — District gameplay identity (design brief, spec only)

**Context:** §16 shipped districts as place + operator affinity + ground, and left the mechanical
levers deferred. Guardrails (§8 creeds, §13 gating): an effect must name its cost, may never be
unbought power, and may never open a coverage hole the director can exploit. **Data note**
([`PLAYTEST_FINDINGS.md`](PLAYTEST_FINDINGS.md)): the director counter-picks on measured coverage, and
the only threat killing deep runs today is the settlement cycle — so any potency lever touches the one
working danger first.

**First lever to try — per-district buildable density** (`blocked_fraction` by district: the Belt is
tight, the Basin open). Geography is the district's own promise, it is VISIBLE — it is the ground —
and it turns placement tactical rather than numeric. Manage two costs: coverage holes (the director's
counter-picks must see legal-ground coverage; `StrategyTracker.potential_tag_coverage` already models
it) and the delta cap (±0.04 around the global 12%, so no district becomes untowerable).

**Rejected for now:** income/potency/tax passives (flat value, not a bargain; they also duplicate
site effects) and any per-district Corruption interaction (the Corruption Reservoir owns that
identity).

**Sequencing: after the map overhaul.** A district effect is only honest once its district is
READABLE off the ground; the art pass is what makes "the Belt is tight" a fact the player knows before
any number changes. Acceptance for any future lever: readable on the ground without Intel, and a
bargain (a cost and a gift in the same place).

**Decision needed: confirm post-overhaul sequencing and density as the first experiment. No
implementation now.**

### Next — the map look overhaul (§19)

The one big asset push: footprint-authored built mass and cleared ground, the build cue moved onto
the continuous surface, and the hexagon art retired — district by district. **Token-gated:** it is
heavy image + 3D generation, so it **starts at the start of a week** (a Monday), when a fresh weekly
budget covers the batch; the date is deliberately TBD. Scope, the open "hex stuff" and the
acceptance test live in §19.

### Then — the art queue (in this order)

1. **Finish the towers** — 8 of 11 remain (`gutter_ritual_circle`, `tentacle_storm_drain`,
   `watcher_in_the_billboard`, `rust_censer`, `fever_shrine`, `tithe_box`, `substation_effigy`,
   `dead_air_altar`); all concepts exist; one tower per commit through the `create-tower-asset`
   skill. **A usage signal exists after all** (`run_ended.tower_counts_by_type` — `branch_counts`
   on `wave_completed` is only the branch mix): across the 9 handle-tagged runs the most-built
   remaining towers are **tentacle_storm_drain (100) → gutter_ritual_circle (93) →
   substation_effigy (92) → rust_censer (78) → watcher_in_the_billboard (69) →
   fever_shrine (68) → dead_air_altar (63) → tithe_box (35)** (pooled builds, one dev's style —
   adjacency, not precision; [`PLAYTEST_FINDINGS.md`](PLAYTEST_FINDINGS.md) §4).
2. **Unit models** — concepts for the 12 missing regular units first (a light batch), then the 16
   unit models and 5 boss models through the pipeline.
3. **Projectile + impact art** — replace the procedural signatures (11 towers, damage-tag
   fallbacks, impact bursts).
4. **Banner / presentation overhaul** — give `TelegraphLayer`'s banners (wave, event, Reckoning,
   boss) a designed look instead of a styled panel.

### Later — run identity, then something worth unlocking

- Try a small **Creeds** pack (§8). If players want more decisions between waves, try
  **Subcontracts** (§12) as the first mid-run bargain. Keep their implementations separate: one
  affects setup and the other affects wave locking. Don't build a shared framework before the
  ideas prove themselves.
- Group **Firsts, codex, and unlocks** (§9) as one progression package once there is meaningful
  content to unlock. Fine Print can follow. Defer base-tower gating, cross-run debt, and
  corporate memory.
- Keep new factions, bosses, events, affixes, and playable cults out of the district work.
  Revisit additional air-control towers only if playtests identify a roster gap rather than an
  Intel or balance problem.

---

## 15. Open Questions

Consolidated in §5.

---

## 16. Biomes: Follow the Corporate Roads Out of the City

**Design draft, not a production commitment.** The Sanctum stays in Urban Center. Post-boss path growth reveals the same metropolis's outskirts: where the city discards its equipment, whose land it takes, and what it drains to stay online. These are neighboring districts in one run, not map skins or mandatory stages. A run need not visit all of them.

> **Shipped (2026-12):** the district field, the reveal layer, per-hex biome resolution, growth
> bias, camera bounds, district affinity, per-district ambience and telemetry — all guarded — plus
> the Urban Center → Cooling Basin seam slice and the Basin's art pass. The measured records
> (acceptance checks, the art pass, the panning/growth stutter work) are in
> [COMPLETED.md §16](COMPLETED.md#16-biomes-measured-record).

### Districts and corporate operators

| District | Terrain kit and silhouette | Usual operator and pressure |
|---|---|---|
| **Urban Center** (existing) | Neon avenues, glass towers, loading courts, and cramped street lots. | **Iron Board** runs property security. Branded checkpoints and armor fit the district, but the opening faction roll stays unchanged. |
| **The Write-Off Belt** (Wastelander) | Rust-orange vehicle stacks, open salvage markets, patched settlements, buckled freight asphalt, and cleared work pads. Inhabited and improvised; people make a living from assets the companies wrote off but still claim. | **Swarm Syndicate** pays per recovered asset; **Iron Board** handles high-value repossessions. Dispatch boards, gig vans, and fast couriers make the freight road feel active. |
| **The Unceded Greenbelt** (Forest) | Dark canopy clusters, open glades, ranger cabins, survey stakes, and a readable, continuous firebreak. Survivalists and separatists live here; they aren't a new enemy faction. | **Hostile Takeover Inc.** buys access on paper and sends contractors to enforce it. Easement notices foreshadow cloak and tower disruption; the canopy itself never makes an enemy untargetable or grants Cloak. |
| **The Cooling Basin** (Desolate Landscape) | Chalk-white lakebed, dead intake canals, and immaculate cooling works that still hum. Where the Belt is crowded with reused equipment, the Basin is empty because extraction is still running. | **Skyline Logistics** supplies a water-starved data campus by air; **Iron Board** guards the intake works. Drone pads marked `SURFACE DELIVERY SUSPENDED` foreshadow the air threat without creating a terrain rule. |

**Coalition:** a joint enforcement order, not a biome. Companies own different pieces of the same corridor. Preserve the existing mixed interval and Holding Company boss even when the ground has a clear operator.

### Objectives: local landmarks, familiar rules

Use the existing three mechanical kinds in the first pass. Give each district a distinct physical landmark, name, description, and seizure message for each kind; keep the kind glyph and ownership colors consistent. Put a plain effect line in site intel (e.g. `Reservoir · Enables Draw Rite while held`). Seizure text says `corporate` or describes what the site does; it never names a company that may not be attacking.

| District | Ley Line: local Revealed damage | Data Center: shorter local Rigged jams | Reservoir: Corruption headroom and Draw Rite access |
|---|---|---|---|
| Urban Center | **Ley Line** | **Converted Data Center** | **Corruption Reservoir** |
| Write-Off Belt | **Axle-Bone Cairn** — stacked wrecks over a fault that hums when engines idle. | **Salvage Relay** — a dispatch mast built from repossessed truck radios. | **The Black Sump** — a lined salvage pit collecting something absent from the manifests. |
| Unceded Greenbelt | **Witness Grove** — a stand of trees older than the deeds that claim it. | **Firewatch Exchange** — a lookout tapped into the local radio network. | **The Root Cistern** — an old water collector whose roots draw up more than water. |
| Cooling Basin | **The Subsidence Fault** — a fracture opened when the aquifer collapsed. | **Emergency Failover Yard** — a switchyard that keeps patched rigs running or reroutes corporate traffic. | **Spent Coolant Well** — a sealed disposal shaft the cult can draw from and the corporation can pump. |

The same upkeep applies: keep a tower in claim range to hold the site. Under corporate capture, the Ley Line variants make local enemies tougher, the Data Center variants make them faster, and Reservoir variants do both. Neither owning nor attacking factions get a special site multiplier. Resolve the variant from the **actual site hex** after choosing a legal placement, not from the lane name or spawn district: a site on the urban side of a seam still looks urban. Separate the seeded effect-kind draw from presentation so adding another landmark doesn't change effect odds or turn two consecutive rolls of the same kind into false variety. Preserve reservoir recognition and access wherever the site looks different.

### How a district enters play

1. **Survey at the existing growth preview.** For the first transition, target the wave-10 clear or the next successful eligible growth if the route stays in settled city ground. Annotate the ghost route with its destination and local operator, e.g. `COOLING BASIN · SKYLINE FREIGHT CORRIDOR`. The operator is a fact about the land, not a roster promise. Don't move a legal route to force a reveal or promise an exact site before placement.
2. **Commit the selected route, then settle the district.** Reveal a coherent patch around newly opened ground, not just the road. Use a short seam of shared props (loading yards into salvage, street edges into firebreaks, storm drains into intake canals). Once revealed, ground keeps its identity across growths, fork selection, and chunk streaming. Preserve building and path legality. No successful growth means no new district or site.
3. **Keep fork choices honest.** If viable candidates reach different districts, report that alongside condemnation and bounty in Intel. Keep route buttons short and put district/operator details in wrapping copy. Two valid routes can lead to the same district. Switching the preview must not repaint ground, consume a faction roll, or create a site.
4. **Confirm the attacker after commit.** Use the actual locked assignment in post-boss intel, e.g. `SKYLINE LOGISTICS ASSIGNED — REVIEW AIR COVERAGE`. If the next interval is Coalition, say so even if the route crosses Skyline property. A Greenbelt route can likewise stay under a different faction's current contract.

### Faction affinity: test as a preference, not a lock

✅ **Shipped and guarded** (`test_district_affinity`) — the full shipped rules are in
[COMPLETED.md §16.5](COMPLETED.md#165-faction-affinity-the-shipped-rules). The shape to preserve
when extending it: the local operator is a **preference, not a lock** (weights **3 / 2 / 1**, the
previous regular faction excluded first, the Coalition slot always wins), assignments lock once per
interval from a seeded draw that preview and UI queries cannot perturb, and budgets, boss cadence,
tower rules, events, terrain blockage and roster constraints stay unchanged — the effect is a
planning signal (e.g. consider anti-air in the Basin), not a guarantee or an additional enemy stat
bonus.

### Slice progress and what is left

✅ The seam is proven in pixels and guarded, the director hook ships, and districts are sized from
the measurement (a run's territory is roughly **35 hexes across**; 4–6 districts fit inside the
reach) — [COMPLETED.md §16.1](COMPLETED.md#161-prototype-and-acceptance-checks).

Still open:

- **Physical operator signage** — the intel line carries the naming today; the prop belongs to §19's
  vocabulary.
- **The Greenbelt, then the Write-Off Belt** — their kits are authored in §19's footprint taxonomy,
  not as more hex-tile kits (which also completes the districts).
- **No kit is a clean slate:** the Belt and the Greenbelt have none (palette and operator only,
  reusing the Urban Center's archetype ids), and every kit, old or new, is still drawn as hexagons
  per hex — §19's problem, not a patch to apply here.
- **Growth stops at depth** from ~wave 73 — the call is §14.6.
- **The wave-45 three-lane perf scenario** is over budget and sim-bound — §14's open residuals.

### Do districts touch the cult's own towers? (deferred ideation)

**The current call on these levers is §14.7's brief** — density first, after the map overhaul; what
follows is the fuller inventory, each lever with what it would cost.

The first slice ships a district as **place + operator affinity + ground**: it changes what the player
sees and who is likelier to arrive, and deliberately leaves the cult's tools alone. These are the
levers to revisit once the seam reads well, each with what it would cost. **None of them is a
commitment**, and the guardrails from §8 (Creeds) and §13 (gating) apply to all of them: a district
effect must name what it costs, it may never be unbought power, and it may never open a coverage hole
the director can exploit.

- **Per-district buildable density** (`blocked_fraction` by district) — chokepoints in the Belt, open
  ground in the Basin. The most promising of these, because it makes geography *tactical* rather than
  decorative. It is also the most expensive: it edits the simulation (path generation, tower
  placement, `CoverageTracker`, every pacing baseline), so it needs its own balance pass and a re-take
  of the phase-2 baselines rather than a value tweak.
- **A district that runs the ritual hot or cold** — Corruption per kill scaled up or down by place.
  The most on-theme lever available: the bargain itself changes with the ground. It moves the
  settlement cycle's arithmetic, so it has to be priced against `settlement_feed_per_wave_cap` and the
  cycle length, not bolted on.
- **Per-district potency of the three site kinds** — a stronger ley line in the Greenbelt, a weaker
  reservoir in the Basin. Attractive, but it hands build power to map RNG, which is exactly why §16's
  first slice forbids a site multiplier and keeps the site's *kind* separate from its presentation.
- **District income: a tax or a payout** (salvage Scrap in the Belt, an Offering skim downtown). Cheap
  to reason about because every currency already routes through `GameState.spend`, and easy to make
  anti-fun if it is large.
- **Small range/accuracy nudges** (dust in the Basin, canopy in the Greenbelt, salt haze). The only
  version of a combat effect that does not touch targeting. Anything that changes what a tower can
  *see* runs into §13's hole punishment and the bible's rule that no terrain makes an enemy
  untargetable.

**Open questions.** Does a district effect need to be visible on the ground to be fair (i.e. can the
player read it without the Intel panel)? Should a district effect be a *bargain* (a cost and a gift in
the same place) rather than a flat modifier? And does per-district density make the director's
counter-picking unfair, since coverage depends on ground the player does not choose?

**Later candidate:** **The Premium Floodplain** — rooftop roads and breakwater shadows in a district that flooded because private levees rerouted the water downhill.

---

## 17. The World Renderer: Hexes as Rules, Ground as a Surface

> **✅ SHIPPED (2026-12).** The continuous ground is the default renderer, the crossings and the
> district fabric compose off the hex grid, and the reserved channel is the doctrine every guard
> consults. What is left of the visible grid is the ART — §18's arms (a) and (b), now scheduled as
> the map look overhaul (§19). The full record — what landed, the measurements, and the two lessons
> play reported back — is in [COMPLETED.md §17](COMPLETED.md#17-the-world-renderer-shipped).

---

## 18. The Visible Grid: what still draws it, and the plan to stop

**Verdict (updated 2026-12-10).** Not done, and it is the last thing standing between the map and
§17's promise. Two of the four sources of a visible grid are gone; the other two are ART, and no
code change can retune them away — they are the map look overhaul's job (§19).

- **(a) Every authored tile is a HEXAGON, in its art.** The shape is in the GLB and its texture, and
  a hex prism casts a hexagon even where the ground beneath it is continuous — the dominant source.
  **Scheduled: §19** (built mass becomes footprint-authored).
- **(b) The cleared-ground vocabulary is hex-fitted too** — the street lots and the pads, and
  therefore the floor under a tower's hex and under a composition. **Scheduled: §19** (authored to a
  WIDTH, so a plate crosses hex edges exactly as a block does).
- ✅ **(c) The frontier joins the surface, unlit** — flat, flush with the ground it meets, covering
  its whole cell (`tests/test_frontier_ground.gd`).
- ✅ **(d) Flat ground no longer casts** — `GROUND_DRESSING_MAX_HEIGHT` (0.30); tall things still
  cast, and everything still receives.

**Acceptance** (restated as §19's end state): overlay OFF, a viewer cannot count hexes from the
ground, the silhouettes, or the shadows; overlay ON in build mode, every legal hex is unmistakable.

**The full analysis, the backlog history and the pan profile** (what a chunk build cost, and the
three fixes that paid) are in
[COMPLETED.md §18](COMPLETED.md#18-the-visible-grid-measurements-and-history).

---

## 19. The Map Look Overhaul (planned; starts on a week boundary, date TBD)

**The decision (2026-12-10).** §18's analysis stands, and the order of operations has flipped: the grid
cannot be retuned away in code, and more art authored in the hexagon vocabulary would only be more to
undo. The map's look is now *the* blocker for the game's look, so it gets its own workstream — the
biggest art push in the project so far, and the reason the art queue behind it (towers, units,
projectiles, banners — §14 "Then") waits.

**Token-gated by design.** This is heavy image + 3D generation. It **starts at the start of a week**
(a Monday), so a fresh weekly budget covers the generation batch. Do not start it mid-week. The date is
deliberately TBD.

### The goal, stated as an acceptance test

Overlay OFF, a viewer cannot count hexes from the ground, the silhouettes, or the shadows; overlay ON in
build mode, every legal hex is unmistakable. (The same test the fabric slice uses, restated as the end
state.)

### What must change (the scope)

1. **Built mass becomes footprint-authored.** A district's buildings/blocks are authored to a footprint
   and placed by a kit — the `PatchKitData` / `PatchLayout` machinery already ships two kits, and
   `city_block` is the first authored footprint object. Compositions cross hex edges, carry no pad, and
   reserve every hex they touch through the reserved channel.
2. **Cleared ground becomes footprint-authored.** The street-lot / tower-pad vocabulary is authored to a
   WIDTH so one plate can cross hex edges exactly as a block does. That retires the hex-fitted lots and
   most of the procedural hex-prism pads in one pass.
3. **The build cue moves onto the continuous ground — PROTOTYPED (2026-12-10 —
   [record](COMPLETED.md#142-the-systems-week-week-of-2026-12-10)).** The
   loudest hex read at play zoom was the green kerb ring around every buildable hex — a *gameplay* cue,
   so it cannot simply be deleted. It now lives on the continuous surface: a **ribbon** around the lane
   (`ContinuousGround.cue_at`) sampled per vertex from the hex metric — full over the build band, `0.5`
   on the line half a hex outside it, gone a hex out — drawn by the ground shader as a band tint plus an
   edge line (colours in `VisualThemeData`, `ambient_build_zone_color` / `..._border_color`). The
   per-hex ambient ring layer is retired; the build overlay remains the formal, exact per-hex cue.
   Verified on the 2026-12-10 play-zoom plates: the corridor reads as a green swath with a smooth,
   hexagon-free boundary, and it costs ~1 ms on a lane-crossing chunk. **What the plates also show —
   and what this item must deliver: the edge LINE does not yet separate from the equally-green per-hex
   kerbs, so the re-authored tiles DROP their own cue greens and kerb rings** (the in-zone tint in
   `BiomeTileModels._build_street_foundation` and the baked kerb rings in the authored albedos). Until
   then the two cue languages compete for the same colour.
4. **The hexagon art in the kits is retired district by district.** The 11 Urban Center tiles, the 6
   Cooling Basin tiles, the seam props and the landmark props are all drawn as one hex with a rim — the
   shape is in the GLB and its albedo, and a hex prism's shadow is a hexagon. Each district's kit is
   replaced by the new vocabulary (surfaces, props, compositions), and only then is its old per-hex art
   removed.
5. **Shadow policy holds.** Flat ground does not cast (`GROUND_DRESSING_MAX_HEIGHT = 0.30`); objects keep
   casting. New pieces inherit the rule.

### The hex stuff to figure out (Phase 0 — the spec)

1. **Taxonomy: surface / prop / composition.** What each existing archetype becomes; how `BiomeData`,
   `AuthoredTileModels`, the foundations and the patch kits evolve; what happens while a district's
   vocabulary is half-authored (a mixed district reads as two games — plan the swap per district, not
   per asset).
2. **Seed conformance, reservation and reveal.** Footprint pieces are placed by the deterministic field
   (kits at authored offsets/rotations from an anchor hex); they reserve every hex they touch through the
   one `is_reserved` channel; the reveal gate is part of the anchor test, all-or-nothing on the
   footprint; preview/commit and chunk streaming never change a committed piece. Extend the composition
   doctrine to the whole vocabulary, and guard it.
3. **Performance.** Compositions and footprint plates vs the MultiMesh batching path; the §16 pan recipe
   ([COMPLETED.md §16.4](COMPLETED.md#164-stutter-panning-and-the-growth-moment-2026-12-measured)) and the
   wave-45 scenario are the acceptance measurements. The seam-chunk residual (§18, taken in the
   systems week) is the floor to improve on.
4. **The art skill.** `create-biome-tile` still describes a one-hex tile; rewrite it for the
   surface / prop / composition taxonomy (a hex is no longer the unit of authorship) and carry the
   budgets, prompts and traps into the new shape. `create-3d-asset` §7's record-the-prompt rule stands.
5. **Weight.** The 4096² albedo decision (**done 2026-12-10** —
   [COMPLETED.md §4.5](COMPLETED.md#45-the-4096-albedo-pass-2026-12-10)) landed before the
   batch, so the new assets ship light from day one. The GLB-embedded 4096 bakes (§4) are the one
   weight decision Phase 0 should still take before the count multiplies.

### The phases

- **Phase 0 — spec + the gates (cheap, no generation).** The five items above. The build-cue prototype
  and the albedo decision land in the systems week; the rest is the first days of the overhaul week.
- **Phase 1 — author the vocabulary, district by district. THE HEAVY BATCH.** Urban Center first (every
  run starts there and it shares the screen most), then the Cooling Basin (its slice is the proof), then
  the Greenbelt and the Write-Off Belt (which also completes §16's districts). One district per batch.
  Each piece: clean footprint reference → plate approved → model → derived maps → registry entry.
- **Phase 2 — integrate, verify, retire.** Mount through the kits; capture plates at play zoom and
  close, in both overlay states; run the pan recipe and the perf checks; then delete that district's
  superseded hex art. Acceptance is the test above.

### Constraints (keep them)

- Start on a week boundary; batch the generation; confirm plates before modelling.
- Keep the existing art working until its district's replacement is complete — no half-and-half map.
- Do not mix the overhaul's weeks with the other art queues (the towers/units/banners wait in §14).
- When it ships: §17's doctrine (the world built first, the hexes a rule grid over it) moves into
  `DESIGN_BIBLE.md`, and the mechanics (taxonomy, reservation, cue) into `AGENTS.md` §9.
