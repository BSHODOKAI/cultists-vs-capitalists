# ROADMAP — Ideas to Ponder

> **These are not commitments.** This file is a parking lot for forward-looking ideas so the
> timeless reference in [`DESIGN_BIBLE.md`](DESIGN_BIBLE.md) stays clean. Nothing here is
> promised or dated — with one exception: **§14 (Now / Next / Later) carries the current working
> order and the systems shortlist.** Everywhere else, treat every line as a conversation starter.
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

The pipeline now ships alongside the placeholders — **not** a mandate to replace systems that work:

- ✅ **DONE — Authored 3D meshes.** The pipeline exists and has shipped the Cult Sanctum (now the
  fidelity baseline), the Urban Center terrain kit, the Cooling Basin kit, the Rogue Entity, The
  Congregation's blocker mobs, and the first cult towers. See the subsection below.
- ✅ **DONE — Title/menu identity pass.** Boot splash, main-menu background, the title logotype and
  `menu_theme.tres` are all wired; see
  [`concepts/menu/README.md`](graphics_generation/concepts/menu/README.md). **One caveat stands:**
  the logotype is a generated raster — reproduce it as real type before shipping, so it cannot
  garble and can be localised.
- ✅ **DONE — Music/ambience.** Per-biome movement **playlists** (three movements each, for Urban
  Center, Cooling Basin, Greenbelt and Write-Off Belt) crossfaded by `SoundManager`
  (`AudioBalanceData.biome_environment_playlists`, 5 s `environment_crossfade_duration`), so the
  corporate and occult registers sit against each other per district.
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
- Localization-ready strings (the two-register voice in Design Bible §4 should survive translation).

### The 3D asset pipeline (established; the Sanctum is its first result)

The "visual spike" folder is now the project's real graphics pipeline. Use it, don't rebuild it.

- **The concepts are the target, at their own value.** The eleven images in
  [`graphics_generation/concepts/`](graphics_generation/concepts/) define what "finished" looks
  like. The shipped Sanctum is an approximation of them. Match the concept; never darken an asset
  to suit a terrain tile, and never restyle a tile to suit an asset.
  [`concepts/README.md`](graphics_generation/concepts/README.md) carries the reconstructed style
  brief — **and the story of why it had to be reconstructed** (the original prompts were never
  recorded; recording them is now a hard rule in the skill).
- **The entry point for a new asset is the `create-3d-asset` skill**
  (`.ziva/skills/create-3d-asset/SKILL.md`): the Blender → GLB pipeline, per-asset scale and
  height budgets read from code, the cult's salvaged-infrastructure vocabulary and its banned
  medieval forms, texture generation and map derivation, the self-checking build, the capture
  harness, and the traps. `graphics_generation/sanctum/BUILD.md` documents the one worked
  example it was derived from, and `RESULTS.md` there is the revision record.
- **Rules that are not negotiable, because ignoring them already cost hours:** measure the
  artifact that ships rather than the scene that built it; a height cap measured from z = 0 up
  (depth below is free); metallic ≤ 0.10 (there is no reflection source, so metal renders black);
  a normal map derives from its own albedo; one constant for the asset path; bump `BUILD_TAG` on
  every rebuild.

### The 4096² albedos — ✅ DONE 2026-12-10 (the pass, the numbers, and what it left)

The authoring pipeline bakes every albedo at **4096²** and nothing has ever needed that. The albedo *is*
the asset's weight: the mesh is ~1.2 MB, the derived maps now ship at 512², and the albedo is the rest.

Measured in `.godot/imported` of one checkout — **all platform variants, so an upper bound** (an export
ships one platform's variant, and a PCK is not the same number as a cache):

| group | cached |
|---|---|
| towers (2 authored) | **554 MB** |
| terrain tiles (11) | **452 MB** |
| Sanctum + Rogue Entity | **487 MB** |
| everything else (menu art, procedural ground) | **333 MB** |
| **total** | **1 826 MB** |

**1 118 MB of that — 61 % — is the 4096² albedos**: 121 variant files, ~19–21 MB for a single desktop
`.ctex`. Halving the resolution quarters each one; the texel math says even 2048 is generous (models are
cube-projected at roughly 0.55 world units per texture tile and the closest zoom is ~93 px per world
unit, so 4096 resolves far more texels than the screen has pixels).

**Why it is safe to revisit at any time:** all **30 of 30** authored GLBs embed their own albedo PNG in a
bufferView — verified, zero external URIs — so the full-resolution bake stays inside the shipped model
even if the standalone map is reduced, and the derived normal/ORM are a pure function of the albedo.

**Why it waited until now — and why that flipped (2026-12-10):** the map pass was a *re-derivation*; this
is not. The albedo is the generator's own bake, so it is a decision (target size, per-platform formats),
an in-place downscale, a forced re-import and a visual re-verify. It was worth doing "when build size
starts to matter — not before" — and it matters now: the map look overhaul (§19) is about to **multiply
the authored asset count**, so the decision is being made once, before the batch, instead of being
retrofitted onto it.

**First steps (done — §14 Now item 1):** always re-measure the exported PCK, because that — not the
local cache — is what a download costs (a figure of ~183 MB for a web export is on file, but measure it
fresh). Then compare a downscaled albedo against 4096 on a capture before committing to a size.

**The pass itself (2026-12-10), measured —**

- **Target: 2048².** Chosen on a capture A/B (`tower_v18`/`tower_v19` plates): the difference on the
  close plates measures 0.05–0.16 of 255 mean — **at or below the run-to-run capture noise** — and is
  invisible at gameplay zoom (the plates are ~3.7x closer than the closest play zoom).
- **58 albedos downscaled in place** (LANCZOS) **+ the 4 Sanctum/Rogue Entity derived maps to 512²**,
  matching every other authored normal/ORM. Tracked PNG weight **1261 → 422 MB** (zero PNGs remain at
  4096²); the editor import cache **4 370 → 1 969 MB**.
- **Guards re-run green** (tower, blocker, tile, sanctum, rogue and district-kit suites). Two suites
  were stale against the fabric slice of the same day and are fixed: `test_biome_authored_tiles` now
  encodes the PATCH contract (no pad; measures its declared width), and `test_district_kit` allows the
  city's deliberately flat `city_paving` and proves the no-surface-stays-flat contract synthetically.
- **The standard is recorded where authors read it:** `graphics_generation/README.md` rule 8, plus a
  downscale step in the `create-biome-tile` / `create-tower-asset` skills. New assets ship light from
  day one, which was the point.

**What it left — follow-ups, not done in this pass:**

- **The GLBs each still embed their own 4096² bake** (the deliberate recovery copy). Measured: the
  ~60 GLBs are ~**1.1 GB** of `assets/generated`, ~95 % of each file. Re-embedding the 2048² albedo
  would save a further ~0.8 GB of tracked + shipped weight — a §19 Phase 0 decision, because the
  overhaul is what multiplies the count.
- **`city_block_a`** — a superseded take with **zero references** (GLB + albedo + maps, ~41 MB).
  Policy says superseded takes are removed, not archived in place; it awaits the owner's nod.
- **The wallpapers** (`assets/generated/*wallpaper*`, `*_bargain_*`, ~37 MB) have zero code
  references and sit in an exported folder — they ship in every build unless moved or excluded.
- **The exported PCK is still un-measured**; the numbers above are tracked sources and the editor
  cache. Re-measure on the next export.

**Loose end either way:** the Sanctum's and Rogue Entity's derived maps are still 2048² — they use their
own derive tools rather than the tile batch, and the Sanctum's also re-colours and re-shades its maps, so
they can come down in the same pass.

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



Addendum:

# ROADMAP Additions: Pacing, Run Identity & Meta-Progression

*Draft sections to append to ROADMAP.md, numbered 7 onward to follow the existing sections. Same rules as the rest of that file: these are ideas to ponder, not commitments. Names in quotes are working titles in the game's own voice.*

**Historical context:** This addendum predates the shipped pacing changes. Runs are endless; the intended audience remains the developer and close friends, so large content lifts (new factions, new cults) stay deferred.

---

## 7. Pacing: Difficulty Curve and Boss Interval

**Shipped:** the candidate A scaling changes and five-wave boss cadence, with the first boss still at wave 10 and boss HP anchored to wave number. See the [candidate experiments](tests/baselines/phase2_candidates.md) and [interval experiment](tests/baselines/interval_experiment.md). Those are historical measurements, not current human reach targets. Next is reliability and pacing verification (§14), not another tuning pass by default. The options below are retained as design history or future ideas.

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

**Shipped: Post-run Dossier.** The Quarterly Report explains up to two picks for units that deployed, using the Director's recorded reasons. It distinguishes low measured damage from lack of an answer and does not claim a pick caused the loss.

**Still deferred**
- **Live coverage readout.** A small intel view of the player's current coverage by enemy tag, so the player can see the gap before the director exploits it.
- **Events stay hidden.** Legibility applies to the director's reasoning, not to the event deck. Event cards remain unadvertised, in keeping with the design bible.

**Risks**

- Showing the player the director's formula makes it gameable. The Dossier should explain outcomes after the fact, and the live readout should show the player's own coverage, not the director's scoring.

---

## 11. Scoring, the "Quarterly Report", and Tower Stats

**Shipped: Quarterly Report.** One Game Over debrief with wave reached, cause of loss, boss and Reckoning outcomes, and directly attributable damage and finishing blows by tower instance.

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

### Shipped from earlier ladders (kept as the record)

- ✅ **Raider/Bid Drone stall** — fixed; `test_enemy_library.gd::test_07` guards it; fresh seeded
  baseline (9 archetypes × 2 seeds), 0 stalls.
- ✅ **Quarterly Report + Dossier (§§10–11)** — the Game Over debrief ships (wave reached, cause of
  loss, executive and Reckoning outcomes, up to two verified deployment notes, tower ledger).
  Indirect support attribution and the live coverage readout remain deferred (§10).
- ✅ **Cooling Basin district slice (§16)** — substantially shipped: the district field, reveal
  layer, per-hex biome resolution, district affinity, the Basin kit, seam props, landmarks and
  names are built and guarded. The half that needs a human is in item 4 below.

### Now — the systems week (week of 2026-12-10)

The seven systems picked 2026-12-10, in execution order. Items 1–5 are code and measurement work;
items 6–7 are decision briefs first, implementation only after the call is made.

| # | System | State / next step |
|---|---|---|
| 1 | **Asset weight — the 4096² albedos** (§4) | ✅ **DONE (2026-12-10).** 58 albedos → 2048² (capture-verified: differences at/below run noise) and 4 derived maps → 512²; tracked PNGs **1261 → 422 MB**, import cache **4 370 → 1 969 MB**; the standard is in `graphics_generation/README.md` rule 8. Follow-ups parked in §4: the GLB-embedded 4096 bakes (~1.1 GB), `city_block_a`, the wallpapers, the PCK re-measure. |
| 2 | **Legal-ground cue design** (§18) | ✅ **DONE (2026-12-10).** The ground carries the ambient cue now: a **ribbon** around the lane (band tint + edge line, `ContinuousGround.cue_at`) sampled per vertex from the hex metric — full over the build band, `0.5` on the line half a hex out, gone a hex beyond — with the **ambient per-hex ring layer retired** and the build overlay remaining the formal, exact cue. Guarded by `test_continuous_ground::test_05/06` and the updated `test_build_menu_ui`. Costs ~1 ms on a lane-crossing chunk, nothing elsewhere. Plates: the corridor reads as a green swath with a smooth hexagon-free boundary at play zoom; the edge LINE does not yet separate from the equally-green per-hex kerbs — recorded as a hard requirement on §19's re-authored tiles (§19.3). Also fixed a third stale fabric-slice guard suite found in the pass (`test_terrain_biome_resolution`: the crossing GATE piece, and the frontier slab's flush-at-GRADE_SINK contract). |
| 3 | **Performance backbone** (§16, §18) | ✅ **DONE (2026-12-10).** `ground_blend_at` **22.4 → 8.0 µs** (boundary points; core-interior 1.1 µs), with the field's exactness held against the pre-change recording (`test_district_map::test_10`, 1,560 points). The §16 pan recipe re-ran at **99 avg / 51 P1 / 33.5 ms worst** (baseline on the same editor today: 63/31/36.5). Wave-45 re-measured at **17.26 ms (sim 15.64 / render 1.62)** — sim-bound, unchanged by this render-side fix; it stays the tracked residual in §16. |
| 4 | **Playtest follow-ups** | ✅ **DONE (2026-12-11) → [`PLAYTEST_FINDINGS.md`](PLAYTEST_FINDINGS.md).** The channel is live and complete (5,138 events, last receipt 2026-12-11 16:44) and the **fresh-run protocol has been executed**: 9 handle-tagged untainted runs, two on post-systems-week builds — **w62** (`pre-world-overhaul-17-ge0c366e`: 3 settlements / 4 Ledgers / 114 Rites) and **w35 on the accrual build** (`…-18-g069970f`: 2 / 1 / 30). Headlines: the wave curve still flattens by w13 and stays ≈0 through w55; the w62 run died to a **`siege_walker`** — the first deep death to a regular unit — and the accrual run died to its own correctly-sized settlement (its w34 call fired at standing corruption **18**; the pre-fix run was `cap_dodging` on 20 waves, the post-fix one on none). `the_prime_dispatcher` remains the leaking boss (4/28). |
| 5 | **Analytics path** | Keep the Cloudflare mirror as the source of truth while Ziva's hosted ingest is broken; `BUG_REPORT_ANALYTICS.md` is filled (version + repro). **Only remaining action: the dev sends it with the `/export-logs` zip.** Ziva's channel resumes when fixed. |
| 6 | **Late-game growth freeze** (§16 check 4) | **Decision brief WRITTEN — see §14.6 below.** The call to take: accept + announce the freeze, or fund a designed answer. |
| 7 | **District gameplay identity** (§16 deferred ideation) | **Design brief WRITTEN — see §14.7 below.** Spec only; sequencing (after the map overhaul) and the first lever are the calls to take. |

### The dev-report turn (same week) — the reckoning gets a clock, the first build stops stuttering

Four reports came back from a live deep run (seed 7696744, full deterministic log read — the per-wave
evidence is in [`PLAYTEST_FINDINGS.md`](PLAYTEST_FINDINGS.md) §6): a first-select stutter, the Rogue
spawn rule "feeling off", late-game stutters at wave 53, and ultra-late boredom. What each became:

1. **✅ THE SETTLEMENT GETS A CLOCK (the Rogue report).** The report was correct, and the run's own
   telemetry proves the exploit: at w57 the run carried `rite_debt 336` with **6 Rite draws every
   intermission** while the meter stayed parked — the game's `StrategyTracker` had flagged it
   `cap_dodging`. The call read the STANDING meter, so spending deferred it forever. Now
   `TowerSystem.cycle_accrued` counts Corruption that has LANDED since the last settlement (gains
   only), `_check_settlement_call()` fires on the accrual, and a Rite draw cannot take an accrued
   point back. **Penance is the one lever that pays the clock down** (it reduces the accrual too), so
   "spending buys time" survives only where it was priced. Severity still follows Rite debt: **debt
   decides how bad it is, not whether it comes.** HUD: TopBar reads `Settlement: A/L (+N)`
   (accrued/line, plus the coming severity); tooltips, Intel copy, DESIGN_BIBLE §2.1 and AGENTS.md §5
   state the new rule. New guards: `test_rites::test_03/03b`, `test_settlement_cycle::test_10`
   (rewritten to pin the exploit, would fail on the old model); 49 tests across 6 suites green.
   **This is also the answer to report 4:** the deep game's real threat is no longer dodgeable, so a
   long run now has a clock running against it instead of a bill it can defer forever.
2. **✅ FIRST-TOWER SELECT STUTTER — fixed by warming, measured.** Reproduced once a mouse-hover step
   was added (59 ms on the select frame, reported as "compiled shaders or pipelines"). Cause:
   `get_tower_ghost_mesh` previews an authored tower as its real T1 base, so arming the ghost baked a
   40 k-tri GLB, materialised its maps and compiled the ghost materials inside the input frame. Fix:
   `AuthoredTowerModels.prewarm()` (24 entries, ~0.6 s) + the 11 tower ghost meshes + an off-screen
   `SubViewport` first-draw of every build-mode visual AND every authored mounted piece — all in the
   load phase, next to the existing tile prewarms. Same repro after: **select frame clean; 1% low
   29 → 62 FPS; worst 59.3 → 53.5 ms.** Residual: the first PLACE costs ~54 ms (terrain chunk rebuild
   + `TowerView` build — pre-existing, noted in §16).
3. **✅ LATE-GAME STUTTERS — wave 53 is the preview intermission.** 53 is a preview wave
   (8, 13, … 53): the §16 one-frame extension search (27–45 ms) lands exactly there. No new cause was
   found behind it in this build. For the next recurrence the diagnostic is now
   `user://run_diagnostics.log`: its `STALL` lines name the open crumb (`path_preview:ext=…`,
   `wave_start:…`), which is what that file exists for.

### 14.6 — Late-game growth freeze (decision brief)

**Evidence** (§16 check 4): the extension search refuses on ~9/10 seeds from **~wave 73** — every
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

- For the next eligible **regular** interval, bias the roll using the committed biome at the **main-lane spawn**, not whichever fork opened most recently. Trial weights: **3** for the local operator, **2** for a listed secondary contractor, **1** for other eligible factions. Exclude the previous regular faction first. Keep early urban scheduling unchanged; leave unassigned affinities neutral. The Coalition slot always wins.
- When the existing secondary lane assignments activate, apply the preference using each fork's own spawn district. Keep the current distinct-faction exclusions and readiness/budget rules. Don't bring this behavior forward into early forks.
- Lock assignments once per interval, using a seeded draw that preview and UI queries cannot perturb. The Director currently caches future schedule entries; a prototype must resolve the affected assignment from committed ground before the post-boss announcement or first roster of that interval. A speculative schedule lookup must never bind the choice, and a committed route must never rewrite a locked wave.
- Keep budgets, boss cadence, tower rules, events, terrain blockage, and roster constraints unchanged. The effect should be a planning signal (e.g. consider anti-air in the Basin), not a guarantee or an additional enemy stat bonus.

### Do districts touch the cult's own towers? (deferred ideation)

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

### Prototype and acceptance checks

1. ✅ **DONE (2026-12) — the seam is proven: Urban Center → Cooling Basin.** Seeded district lookup per hex (`DistrictMap`), the chunk renderer batching by biome plus archetype, and the minimal kit (a canal roadbed and connectors as a *crossing*, salt flats, intake works, cleared pads, an urban-edge seam with real props) all shipped and are guarded (`test_district_map`, `test_reveal_field`, `test_terrain_biome_resolution`, `test_district_transition`). Path arrows, construction overlays and objective glyphs stayed legible (checked in the capture plates). **Still open: physical operator signage** — the intel line carries the naming today, and the prop belongs to §19's vocabulary.
2. ✅ **DONE (2026-12) — the director hook is proven.** District affinity (the main interval *and* per-lane forks) ships and is guarded (`test_district_affinity`): the local operator is weighted over every eligible faction, exclusions and Coalition still win, assignments lock once per interval, and a preview query cannot perturb them. The remaining half — the *live* read on whether players recognise the landmarks and react to the confirmed assignment — rides on the playtest follow-ups (§14 Now item 4).
3. ✅ **DONE (2026-12) — districts are sized from the measurement.** A run's territory is
   small — roughly 35 hexes across, with the frontier ~20 hexes from the Sanctum, and a lattice wider
   than ~20 hexes never gets crossed at all. Measured in
   [`tests/baselines/growth_footprint.md`](tests/baselines/growth_footprint.md): the Sanctum's core is
   pinned as a disc of ~12–14 hexes (first crossing lands around wave 20), and 4–6 districts fit
   inside the reach — not a tour of the whole map.
4. **Growth stops at depth — PROMOTED to a decision (2026-12-10, §14 Now item 6).** From ~wave 73 the
   growth search exhausts its fallbacks (clean → lower overlap → shorter extension → condemn →
   `skip_growth`) on 9 of 10 seeds and the path freezes: no new ground, no new overlaps, no new sites.
   That is **pre-existing and unrelated to biomes** (an empty map stalls earlier), and
   `test_growth_condemnation.gd::test_05` misses it only because it stops testing 12 growths in. It was
   documented, not fixed, in this workstream — an honest reading of a map that is full (H3 separation is
   a hard constraint by design) — but an **endless** mode wants a deliberate answer, so it now carries a
   decision brief: a designed late-game growth path vs an accepted, legible wall.
5. **Expand after the slice reads well — now re-homed into §19.** The Greenbelt (canopy/firebreak contrast) then the Write-Off Belt are still the order, but their kits are authored in the **map overhaul's footprint taxonomy**, not as more hex-tile kits. Defer biome-wide hazards and unique faction-site rules. If districts still need more tactical identity, that is §14 Now item 7's brief, and one bespoke site is prototyped before a whole biome is modified.

**Later candidate:** **The Premium Floodplain** — rooftop roads and breakwater shadows in a district that flooded because private levees rerouted the water downhill.

### Art pass: the Cooling Basin kit (approved 2026-12; items 1–5 done — item 6 re-homed to §19)

The districts read as *the city repainted* at play zoom — the procedural kit is a placeholder that earns
its keep at territory scale and fails at close scale, because a district reuses the city's silhouettes
(glass towers, neon ad totems, street trees) in its own palette. Concepts for all four future districts
and all 15 objective landmarks already exist; the pipeline (`create-biome-tile`) is proven on the 11-tile
city kit. The approved order:

1. **Plumbing** (done): district ground + procedural pads (`district_ground`, `pad_poured_concrete` /
   `pad_gravel` / `pad_packed_dirt`), prewarm covering every biome with authored entries rather than only
   the active one, per-district carriageway materials, and a kit capture with a play-zoom shot. The prewarm
   is a real **startup** cost, measured per biome: urban 323, basin 310, greenbelt 263, belt 287 ms (~1.2 s
   for four). Paid once, deliberately, so a district's kit is never built mid-play on the frame the road
   grows into it. **Ground surfaces** (2026-12): a district's ground and pads were drawn with the chunk
   material, which has no texture at all, so a district read as flat off-white hexes with props on them —
   the props were authored, the ground under them was not. `BiomeData.ground_surface` now names a
   triplanar surface (`TerrainView.GROUND_SURFACES`, palette-tinted so the build cues survive); the
   Cooling Basin ships `basin_salt_pan`. Additive and guarded (`test_district_kit` 7-8).
2. **The Basin look pack, before any 3D spend** *(done 2026-12)*. Six references judged on three axes: same place as the
   concept, silhouette legible **at the play zoom**, and pipeline-legal (subject only, flat neutral light,
   sharp). A weak concept is replaced at the *reference* stage — one call, not concept-then-reference.
   Presented to the user as a plate for confirmation, the way the Congregation's concepts were.
3. **The kit** (done 2026-12): 3 ground + 3 structure tiles, each entry naming `district_ground`, its own
   `biome`, and `flat_normals` on the three surfaces. Landed: salt plates 0.33, gravel flats 0.26, intake
   ring 0.46, cooling works 0.72, intake canal 0.62, pump gantry 1.15 — **six of six bound on the width
   cap**, because a reference composed as a hex tile arrives on a wide base; the two single-subject
   landmark references bound by height and hit their targets exactly. Verified in pixels
   (`kit_v18_*`): the Basin no longer reads as the city repainted.
4. **Landmarks**: `AuthoredObjectiveModels` + a site model layer resolved from the site hex's own
   district, and the Basin's three landmarks as LOW props (~0.5–0.8) — a site hex stays buildable, which
   is what guarantees a site is claimable, so a tower built there hides the prop. *(Done 2026-12: three
   GLBs mounted and shot in the Basin — `districts_v7_site_*`. `capture_districts` seeds one site of each
   kind in a district that has landmarks, because a fixed seed's own sites may all land in a district that
   has none — and the seed must be chosen for a fully-interior neighbourhood, or `debug_force_site`'s
   candidates leak back into the neighbouring district.)*
5. **The place's NAME** (done): `ObjectiveLandmarkData` + `ObjectiveLandmarkLibrary`
   (`data/objective_landmarks/`, 3 kinds x 4 districts = 12 records), stamped onto the instance **at
   placement** from the site hex's own district and surfaced where the player actually reads a site: the
   tower panel's site line and the seizure banner's `seizure_message`. Two rules worth keeping:
   - A district with **no** record is not an error and not a nameless site — the instance keeps the generic
     mechanic name ("Corruption Reservoir"), so a new district renders a plain site, never an anonymous one.
   - The pair-coverage test (`test_objective_landmark_data::test_01`) demands a record for **every**
     (kind, district) pair, so shipping a biome fails there until its three places are written. The
     Floodplain's three are already named in `graphics_generation/concepts/objectives/README.md`.
   Keyed by `ObjectiveData.id` (a string), **not** `kind` (the int): every other presentation layer — glyphs,
   landmark models, telemetry — keys on the id, and an int would tie a place's name to enum order.
   `capture_districts` also gained a `site_seized` shot: it drives the **real** capture path
   (`note_contested` → `end_wave`) with the real `TelegraphLayer` mounted, so the banner's wording, wrap
   and fit are verified in pixels rather than asserted in text.
6. **Then** the remaining districts — **re-homed into §19.** The seam itself already reads in pixels
   (real props on both sides, guarded by `test_district_transition`); what follows — the Greenbelt and
   Belt kits, per-district road *geometry* (a canal roadbed, a dirt track), and the replacement of the
   hex-shaped kits — is authored in the map overhaul's footprint taxonomy instead of as another hex
   tile kit, once the slice has been played.

### Status (2026-12)

Built and guarded: the district field (`DistrictMap`, `MapBalanceData`), the reveal layer
(`RevealField`, the `unmapped` tile), per-hex biome resolution with biome-scoped authored tiles, direction
bias in growth, the anchored core, camera bounds that follow the mapped ground, the seam band, the
district affinity (main interval + per-lane forks), per-district ambience movement sets, district telemetry
and diagnostics. Guards: `test_district_map`, `test_reveal_field`, `test_terrain_biome_resolution`,
`test_district_growth_bias`, `test_camera_reveal_bounds`, `test_district_affinity`,
`test_district_transition`, plus `test_audio_system::test_10`.

Two things to know before extending it:

- **The Basin's kit is AUTHORED (2026-12); the Belt and the Greenbelt still have none** (palette and
  operator only, reusing the Urban Center's archetype ids). The seam reads in pixels — verified with
  `graphics_generation/districts/capture_districts` — because the palette and the seam blend do the work.
  But **every kit, old or new, is still drawn as hexagons per hex** (the shape is baked into the GLBs and
  their albedos), which is now the map overhaul's problem (§19), not a patch to apply here: the remaining
  district kits are authored in §19's footprint taxonomy.
- **The wave-45 three-lane perf scenario is over budget, and was before this workstream** (18.77 ms against
  a 16.67 ms assertion). After the stutter work below it measures **18.83 ms** (down from 21.04 ms with the
  districts in, and sim-bound: sim 17.25 ms vs render 1.57 ms). See
  [`tests/baselines/growth_footprint.md`](tests/baselines/growth_footprint.md) for the attribution table.
  **Tracked as §14 Now item 3.**

### Stutter: panning and the growth moment (2026-12, measured)

The reported symptoms were stuttering while scrolling the camera and occasionally at a wave boundary. Both
were measured with `run_scene` + `speed: true` before anything was changed, and re-measured with the
identical inputs after — the numbers below are those runs, not estimates.

| Scenario | Before | After |
|---|---|---|
| Camera pan, 14 s (7 timed inputs) | 73 FPS avg, **12 FPS** 1% low, **284.7 ms** worst, 5 stutters | **99** avg, **66** 1% low, **24.7 ms** worst, none |
| Idle 26 s (the run that froze mid-run) | 91 avg, 42 1% low, **840.9 ms** worst | **99** avg, **69** 1% low, **22.4 ms** worst, none |
| Two waves started + ended at 3× | 69 avg, 31 1% low, 66.9 ms worst | **99** avg, **68** 1% low, **37.5 ms** worst, none |

**Re-measured on a quiet box (2026-12, after the district kit plumbing):** the pan reproduces at **99 avg,
65 1% low, 37.2 ms worst, no stutters** — the fix holds. (The earlier numbers in this session were taken
while a game held ~4 GB and 8,000 s of CPU, which cost every run ~34 FPS at an *empty* script profile; those
runs are void, not regressions.) The 24.7 → 37.2 ms worst-frame delta is run-to-run variance, not drift: the
game seeds a fresh map per launch, so a pan crosses a different number of chunk builds each time, and no
stutter crossed the report's threshold in either run.

**The pan recipe, so the next re-measure is literal rather than remembered** — `run_scene` on
`res://scenes/main.tscn` with `speed: true`, `target_fps: 60`, `duration_ms: 14000`, and these seven
`action` inputs (all verified delivered):

| # | action | at (ms) | hold (ms) |
|---|---|---|---|
| 1 | `camera_right` | 1500 | 1500 |
| 2 | `camera_down` | 3500 | 1500 |
| 3 | `camera_left` | 5500 | 2000 |
| 4 | `camera_up` | 8000 | 1500 |
| 5 | `camera_zoom_out` | 10000 | 80 |
| 6 | `camera_zoom_out` | 10500 | 80 |
| 7 | `camera_right` | 11000 | 2000 |

Four causes, each fixed where it actually was:

1. **The district resolver, per hex, several times per hex.** `is_core` looped every core anchor with a
   `hex_distance` each (5,479 calls/frame while panning), and `district_id_at` re-ran a 9-cell nearest-site
   search for the same hex (and its neighbours) on every ask — 18,426 `hash_hex` calls/frame. Fixed with a
   precomputed anchor SET, a memoised `district_id_at` (`MAX_ID_CACHE_ENTRIES`), a single-pass
   `seam_direction(hex, start)` replacing the boundary test plus a second direction scan, and a chunk
   builder that resolves each hex's display biome **once** instead of twice.
2. **Whole chunk blocks built inside one frame.** A camera crossing a boundary asks for a 3×3 block and a
   growth asks for every drawn chunk its new ground reached; both were built synchronously. `TerrainView`
   now QUEUES them and spends a per-frame budget (`MAX_CHUNK_BUILDS_PER_FRAME` + `CHUNK_BUILD_BUDGET_MSEC`,
   nearest-to-camera first), with `build_all_pending_chunks()` as the explicit harness escape hatch — a
   capture or benchmark still gets a complete world in one call. Guarded by
   `test_terrain_chunk_amortization` (4).
3. **Authored tile meshes built lazily inside chunk frames** — 366 ms cold for the Urban Center's eleven
   archetypes, 21–102 ms each, which no between-chunks budget can bound. Now prewarmed once when the world
   is first drawn (`BiomeTileModels.prewarm_biome`, logged when it costs over 50 ms) — the same work during
   the load that is already happening instead of inside a pan.
4. **Enemy meshes built lazily inside the spawn frame** (~10 ms per unit type; a four-type wave start was a
   60–67 ms frame). `MainSceneController._prewarm_roster_unit_models()` warms the locked roster's meshes
   during the intermission — deferred, because `_enter_intermission` emits the state change before it locks
   the roster.

**The growth commit itself is not the hitch**, which is worth knowing before optimizing it: the extension
SEARCH is 27–45 ms, but the shipped game runs it at the PREVIEW intermission (2 waves before the boss) and
`commit_extension` reuses `_pending_preview_result`. The reveal halo is ~1 ms (0.02 ms per committed hex).
A harness that forces growth with no pending preview pays the search inline — that is a harness artifact,
not the game's frame.

**Still open:** the wave-45 assertion above (sim-bound combat cost, pre-existing), and the preview
intermission's one-frame search (27–45 ms, once per five waves, at a quiet moment — deliberately left as a
load-style cost rather than split across frames, which would put determinism at risk for a single frame).

**Confirmed as the wave-53 stutter (the dev-report turn):** 53 is a preview wave, so the report matches
this rectangle exactly; no new cause was found in that build. When one recurs, read
`user://run_diagnostics.log` first — its `STALL` lines name the operation that was open. **New residual:
the FIRST tower PLACED costs ~54 ms** (terrain chunk rebuild + `TowerView` build); the first tower
ARMED/selected is now warm (see §14's report block).

---

## 17. The World Renderer: Hexes as Rules, Ground as a Surface

> **✅ SHIPPED (2026-12).** The continuous ground is the default renderer, the crossings and the
> district fabric compose off the hex grid, and the reserved channel is the doctrine every guard
> consults. What is left of the visible grid is the ART — §18's arms (a) and (b), now scheduled as
> the map look overhaul (§19).

**The problem, stated in pixels.** §16 asks for districts, and districts ask for boundaries. A boundary
drawn a hex at a time can *only* be a stair of six-sided patches: the palette can cross-fade
(`seam_mix_percent`), but the ground cannot. Measured at the City↔Cooling Basin crossing (one hex, tight,
`districts_v31_seam_prop_-6_13`): the pan's hex patches **do not meet**, leaving dark wedges between them,
and the seam band scatters green-tinted neighbour ground across the city. Whole hexes of a district's
ground can also read as HOLES — a hex that draws no surface of its own is a hex-shaped absence on a board
where everything else is pale.

**The decision.** Keep the hex grid authoritative for RULES — path, buildability, reveal, ranges, district
identity, the seam band — and stop asking it to be the thing that draws the ground. The world is rendered
as though it had been built first and the hexes laid over it afterwards. For an endless map the generation
order cannot literally be inverted (the rules must stay a pure function of the seed), so the renderer
*composes* — it draws a continuous landscape from the same deterministic field the rules already use.

**What landed (2026-12; opt-in at first, now the shipped default):**

- **`DistrictMap.ground_blend_at(hex_f)`** — the continuous companion to `district_id_at`: the same
  jittered lattice, measured with the continuous form of the hex metric and weighted softly, defined at
  VERTICES (which sit between hexes) and continuous there. Three districts at most, because two weights
  cannot be continuous where three meet (measured: a two-weight field stepped `0.258` in one sample across
  a boundary; three steps by `< 0.01`). The core is a REGION, weighted by the signed distance to its own
  boundary rather than like a site — weighting it like a site painted hexes of city paving into the middle
  of the pan. Guarded by `test_district_map::test_09`.
- **`ContinuousGround`** — one mesh per chunk: six triangles per hex in world space, every vertex sampled
  from the field at its own position, which is what makes two hexes agree EXACTLY along the edge they
  share (`test_continuous_ground::test_01`). UVs and tangents so the three normal maps have a basis, and a
  2 cm sink so objects standing on the ground win against it.
- **`shaders/ground_blend.gdshader`** — one surface, sampled in world space (two hexes sample the same
  texture coordinate along a shared edge), blending up to three districts' surfaces by the weights in the
  vertex colour, with the build-zone cue in alpha. `debug_show_weights` draws the weights as colour, which
  is what separated "a weight that is not there" from "a texture that is not there" in one frame.
- **`TerrainView`** draws it per chunk, skips only the per-hex GROUND it covers, and leaves every OBJECT
  (authored tiles, street lots, the road, the frontier slab) exactly as it was.

**Measured (`run_scene` + `speed: true`, the §16 pan recipe verbatim, warm caches both ways):**

| Renderer | avg | 1% low | worst frame | stutters |
|---|---|---|---|---|
| Per-hex (shipped) | 99 FPS | 87 FPS | 108.6 ms | 1 (a one-off first-bake at 0.5 s) |
| Continuous ground | **100** | **88** | **29.9 ms** | none |

No regression: the continuous ground pays for the ground tiles it replaces. (A cold-cache first run of
either renderer shows a ~480 ms spike; that is GLB bake + pipeline compilation, not terrain.)

**What it fixes and what it does not.** Fixed: the dark wedges between ground hexes, the diagonal cut a
boundary made across the pan, the seam band's green neighbour-ground speckle, and the hex-shaped holes.
NOT fixed, and the next lever: **the city's own tiles are objects with their bases baked in**, so a city
block still ends at a hex edge. Thinning those toward a boundary (a district composition) is the piece
that follows. Also untouched: the Belt and Greenbelt crossings, reveal-order rebuilds, and the art skill —
which still describes a one-hex tile, and should now describe a surface, a prop, or a composition.

**Since §17 landed (2026-12), all of it shipped:**

- The continuous ground is the **shipped default** (`MapBalanceData.continuous_ground = true`). It cost a
  pan regression on the way — the crossing query on the hot path took 100 FPS down to 50 (p1) with
  `BiomeData.hash_hex` at 11,774 calls/frame — fixed by memoising the crossing/seam queries, which the
  §16 recipe confirms at 100 FPS again.
- **Crossings** (`CompositionData` / `CompositionField`): a boundary's organised form — a canal, an anchor
  and a city drain on ONE axis, each piece standing on its own district's ground. A crossing is a LINE,
  not a hex: it is enumerated from the pair's first district and its anchors are ranked over the range
  where two corridors would otherwise touch.
- **District fabric** (`PatchKitData` / `PatchLayout`): a composition is a GROUP of blocks placed by a kit
  at authored offsets and rotations from one anchor hex, drawn by the chunk that owns the anchor. It
  composes, so it does not use the hex grid either — a block is authored to a FOOTPRINT
  (`fit_into_patch`), crosses hex edges, and carries no pad. Two kits ship (a three-block hero row and a
  four-block mixed row built from the district tiles' own GLBs registered a second time as blocks).
- **The reserved channel** (`HexGrid._composition_hexes` folded into `is_reserved`) is doctrine, not a
  detail: every guard in the project already consults that one function, so a composition is off-limits to
  paths, previews, towers and objective sites at once, and a guard added later cannot forget about it.

**Two lessons worth the ink, both reported from play and both caused by the first pass being "simplest":**

- A composition ignored the **reveal**, so a block could stand in unexplored ground — and the reserve,
  derived from the revealed area, never knew it was there. The gate is now part of the anchor test,
  all-or-nothing on the footprint. With it came a second hole: the memos were keyed on the hex alone, so a
  different `RevealField` inherited the first one's answers; they now carry (field, revision) and drop
  themselves.
- A composition suppressed its tile **and its ground**, which made it the only hex in the city showing bare
  continuous surface — and in the city that surface is hidden under every other hex's own paving, so
  nothing had ever shown how it reads beside them. It read as a hole (measured with a new harness ground
  probe: **0.121** luminance against **0.441** beside it). A composition hex now draws CLEARED GROUND —
  the same object a tower's hex draws, from the district's own vocabulary — and the floor matches
  (**0.379**).

---

## 18. The Visible Grid: what still draws it, and the plan to stop

**Verdict (updated 2026-12-10).** Not done, and it is the last thing standing between the map and §17's
promise. The grid is still *visible* in four ways, and only one of them is the ground surface — which is
why §17's fix did not already remove it. **The decision to finish it has been taken** (2026-12-10), and
the remaining work is scheduled as the map look overhaul, **§19**.

1. **Every authored tile is a HEXAGON, in its art.** The district tiles, the skyscrapers, the basin's kit,
   the street lots and the seam props were all drawn as one hex with a rim, so the shape is in the GLB and
   its texture; no shading, tint or value change can reach it. Worse than the silhouette is the **shadow**:
   a hex prism casts a hexagon, so from the air a tiled district is a lattice of hexagonal shadows even
   where the ground beneath it is continuous. This is the dominant source.
2. **The procedural pads are hex prisms with a raised kerb ring** (`BiomeTileModels` foundations and
   `district_ground`): the ground each object stands on is six-sided by construction.
3. **The cleared-ground vocabulary is hex-fitted too** — the street lots and the basin's pads, and
   therefore the floor under a tower's hex and under a composition. This one is a *deliberate* trade from
   the fabric slice: a matching floor bought with a hex shape.
4. ~~**The unmapped frontier slab** is one tile per hex, by construction — the largest single grid pattern
   on screen.~~ **SHIPPED.** The frontier is the district's own ground surface carried *unlit*: flat, flush
   with the ground it meets, covering its whole cell, with the dim living in the instance colour instead of
   in the mesh (guarded by `tests/test_frontier_ground.gd`). It was a near-black prism (0.019) with its own
   inner plate, one per unrevealed hex, which is what a player reports as "a black hex".

**The plan, in the order it pays:**

- **(a) No authored entry is a hexagon — NOW SCHEDULED (§19).** A district's built mass comes from
  compositions (footprint-authored blocks); what is left per hex is GROUND, and ground is the continuous
  surface. Already started: `city_block` and the three `*_block` patch entries are the first
  footprint-authored assets, and the art skill's taxonomy (§17's last line) is the tool.
- **(b) The cleared-ground vocabulary becomes footprint-authored — NOW SCHEDULED (§19).** A lot or a pad
  authored to a WIDTH so a plate can cross hex edges exactly as a block does. That kills (3) and most of
  (2) in one asset pass.
- **(c) DONE — the frontier joins the surface, unlit.** The district's own texture at
  `FRONTIER_GROUND_TINT`, flat, flush, covering its cell. It still draws one plate per hex: the LOOK of a
  grid is gone and the geometry can be merged later without anything visible changing.
- **(d) DONE for flat ground — a plate no longer casts.** `GROUND_DRESSING_MAX_HEIGHT` (0.30): a few
  centimetres of salt pan was throwing a full hexagon of shadow onto the chalk beside it, which reads as a
  black hex that is not there. Tall things still cast, and everything still RECEIVES.

**Why it sat BACKLOGGED until now, and why that flipped (2026-12-10).** While the rules were still
moving, the grid lines were *informative*: they are how a player finds the legal ground before the build
overlay is the habit. It is a presentation pass, and it wants doing as ONE pass — half-removed, the map
reads as two different games stitched together. What changed: **the look is now the blocker** rather than
a polish item. The play-zoom plates show the loudest hex read is the **build-zone kerb ring**, and it is
baked into every authored tile's albedo (`concepts/biomes/urban_center/city_block.md`, finding 2) — no
code change can retune it away, and more art authored in the hexagon vocabulary is just more to undo. So
it gets its own workstream: **§19**, token-gated to start on a week boundary, **date TBD**.

**The trigger that *was* written here** — "the district fabric is present in every shipped district
(§16's remaining kits), and the build overlay has been playtested as the sole legal-ground cue" — is now
**the workstream's own Phase 0/2 gate** (§19): the fabric machinery is present, and moving the cue onto
the continuous ground (with the overlay as the formal cue) is item 2 of the systems week.

**Acceptance (the same test the fabric slice uses, restated as the end state):** overlay OFF, a viewer
cannot count hexes from the ground, the silhouettes, or the shadows; overlay ON in build mode, every legal
hex is unmistakable.

**Where it stands right now (measured on `districts_v43`):** the city **passes** at play zoom, the
**frontier passes** — it is ground, unlit, and the frames carried it from 0.33 to 0.42 mean with no
hexagon left in it — and the **basin now passes on its GROUND** (district paving under the pads, cleared
ground on compositions, no tile shadows). What the basin still shows is its own authored tile kit: arm
**(a)**, the art, not the renderer. Arms (a) and (b) are what the remaining pass is for — and the v43
play-zoom plates are the evidence for *why*: the green build-zone kerb ring around every buildable hex is
the single loudest hex read on the map, louder than any building.

### Pan profile: what a chunk build costs, measured

The stutter that opened this pass — four 50-56 ms frames while panning, `hash_hex` and
`patch_anchor_at` at the top of the script profile — was not the hash and not the fabric. It was the
**continuous ground evaluating the district field once per VERTEX**: `ground_blend_at` measures ~24 µs
per call (9 lattice cells, each a distance, a district id and a dictionary insert), and a chunk is ~220
hexes x 7 vertices, so a single build spent ~35 ms there. The `hash_hex` line was that cost's shadow.

Three fixes, in the order they paid:

- **A chunk that names ONE district has a constant blend.** `fold_weights` gives the whole share to the
  districts a chunk holds, so with a single name every vertex folds to `(1, 0, 0)` whatever the field
  says — a constant that was being computed ~1,500 times per chunk. Short-circuited in
  `ContinuousGround.vertex_colour`; only a chunk straddling a boundary reads the field now.
- **The fabric asked `placement_for` (a scan of every anchor within reach) to answer "am I an anchor"**
  — nineteen memo lookups per hex per build, ~2,100 `patch_anchor_at` calls in a measured frame, to
  answer what one memoised lookup answers. Now it asks `patch_anchor_at`.
- **The authored tiles were the last cold path**: a GLB is measured, fitted, baked and materialised on
  first use, which is the frame the camera first reaches that district. `AuthoredTileModels.prewarm()`
  builds all 31 at load (1,160 ms, with the other prewarms). The three functions the pan profile named —
  `measure_grade_hint`, `bake_parts`, `_build_material` — are gone from it.

Result, same recipe and inputs, three runs: **worst frame 55.6 / 140.5 -> 40.8 ms**, 1% low **26 -> 31
FPS**, and the remaining two dips are **draw-call** bound (156 -> 227 and 166 -> 297 as chunks arrive),
not script. `MAX_CHUNK_BUILDS_PER_FRAME` is 1: a full chunk is ~20-30 ms warm, so two in a frame is a
50 ms hitch and the ring filling a frame later is invisible.

**The residual, quantified — CLOSED (2026-12-10).** A chunk that *does* straddle a district boundary used
to pay the full field per vertex — ~1,500 x 24 µs ≈ 35 ms on the frame it builds, which is where the
40.8 ms worst frame came from. The field now takes two EXACT fast paths and an allocation-light fold,
contained to `ground_blend_at`: a point a temperature inside the core's edge is the core alone (the
lattice share is scaled by zero), and a point whose second-nearest district is farther than
`ln(1 / MIN_SHARE)` temperatures is its nearest district alone (the rival share is below `MIN_SHARE`, so
the fold would have dropped it anyway — measured against the pre-change field on 1,560 recorded points,
the ids are identical everywhere and no weight moved beyond the fixture's own 1e-6 quantisation). The
nine-cell scan reads a memoised per-cell candidate table and the per-vertex `fold_weights` is skipped for
single-name fields. Measured in isolation: **22.4 → 8.0 µs per call** on boundary points (interior 20.3 →
8.0; core-interior, which most of the early game is, **1.1 µs**). Re-run with the §16 pan recipe and the
same inputs: **avg 63 → 99, 1% low 31 → 51, worst frame 36.5 → 33.5 ms** (both runs today, editor
embedded; the quiet-box reference was 99/65/37.2, so the p1 spread is partly the editor — the worst frame
is the comparable number). The field read is no longer the straddling chunk's dominant item: a fully
in-band chunk is ~1,500 x 8 µs ≈ 12 ms against the ~35 it was. Drift is guarded by
`tests/test_district_map.gd::test_10` against `tests/baselines/district_field_4242.json`.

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
3. **The build cue moves onto the continuous ground — PROTOTYPED (2026-12-10, §14 Now item 2).** The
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
   and the wave-45 scenario are the acceptance measurements. The seam-chunk residual (§18, taken in the
   systems week) is the floor to improve on.
4. **The art skill.** `create-biome-tile` still describes a one-hex tile; rewrite it for the
   surface / prop / composition taxonomy (a hex is no longer the unit of authorship) and carry the
   budgets, prompts and traps into the new shape. `create-3d-asset` §7's record-the-prompt rule stands.
5. **Weight.** The 4096² albedo decision (**done 2026-12-10** — §4/§14 Now item 1) landed before the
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
