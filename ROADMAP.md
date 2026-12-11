# ROADMAP — Ideas to Ponder

> **These are not commitments.** This file is a parking lot for forward-looking ideas so the
> timeless reference in [`DESIGN_BIBLE.md`](DESIGN_BIBLE.md) stays clean. Nothing here is
> scheduled, promised, or scoped. Treat every line as a conversation starter.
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

Long-term, the visual/audio layer is placeholder-driven (procedural meshes, icons, and sounds).
Ideas to ponder — **not** a mandate to replace systems that work:

- ✅ **DONE (first asset) — Authored 3D meshes.** The pipeline exists and has produced one
  shipped asset, the Cult Sanctum, which is now the fidelity baseline. See the subsection below.
  The remaining work is bringing towers, units and bosses up to that level.
- **Authored meshes for the rest of the roster**, keeping the existing silhouette rules
  (towers < 1.5 height, units grounded and facing travel).
- A **title/menu identity pass** — the menu is a plain centered VBox; the theme is strong enough to
  carry a more atmospheric title screen.
- Music/ambience that sits the *corporate* and *occult* registers against each other.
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

### The 4096² albedos — the last big weight to trim (future work, measured and deferred)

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

**Why it is deferred:** the map pass was a *re-derivation*; this is not. The albedo is the generator's own
bake, so it is a decision (target size, per-platform formats), an in-place downscale, a forced re-import
and a visual re-verify. Worth doing when build size starts to matter — not before.

**First step when it comes:** always re-measure the exported PCK, because that — not the local cache — is
what a download costs (a figure of ~183 MB for a web export is on file, but measure it fresh). Then
compare a downscaled albedo against 4096 on a capture before committing to a size.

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

## 14. Now / Next / Later (recommended order, not a commitment)

### Now — Run reliability and pacing verification

- ✅ **DONE — Raider/Bid Drone stall.** Reproduced (balanced bot, seed 4242, wave 20; an orphaned speed-0 `bid_drone` at full HP pinned the wave open). Fixed the helper lifecycle: when a boss dies, `TowerSystem._destroy_owned_helpers()` destroys every living helper it owns (Bid Drone, Supply Pod) through the normal death path. Regression `test_enemy_library.gd::test_07` kills the boss and asserts zero living enemies remain. Stalls already tracked separately from losses by `BalanceBaseline` (`outcome: "stalled"`, its own column/section, excluded from wave means). Fresh seeded baseline re-taken: 9 archetypes × 2 seeds, 0 stalls, "Stalls" reads "(none)".
- Pair that baseline with a small human playtest: record time to first boss, first meaningful growth decision, and Coalition reach. Preserve the fast early economy. Only reopen tuning if completed runs show a repeatable problem.

### Next — Explain the run, then test whether geography changes it

1. ✅ **DONE — Quarterly Report + Dossier (§§10–11).** The Game Over debrief shows wave reached, cause of loss, executive and Reckoning outcomes, up to two verified deployment notes, and a ledger of directly attributable tower damage and kills. Raw logs and analytics remain available. Indirect support attribution (auras, slows, blockers) and live coverage Intel are still deferred. See `AGENTS.md` §10.
2. **Cooling Basin vertical slice (§16):** Keep the boss-growth preview, terrain seam, local objectives, operator signage, main-lane Skyline affinity, and confirmed attacker Intel in one playtestable package. Use the debrief to distinguish district-influenced faction assignment from adaptive unit counter-picks. Validate deterministic preview and commit across routes from day one, but defer secondary-lane affinity, the Greenbelt, and the Write-Off Belt until the main-lane slice proves the hook. Include the art and UI polish needed to read the slice; keep unrelated menu, music, and asset work separate.

### Later — Run identity, then something worth unlocking

- Try a small **Creeds** pack (§8). If players want more decisions between waves, try **Subcontracts** (§12) as the first mid-run bargain. Keep their implementations separate: one affects setup and the other affects wave locking. Don't build a shared framework before the ideas prove themselves.
- Group **Firsts, codex, and unlocks** (§9) as one progression package once there is meaningful content to unlock. Fine Print can follow. Defer base-tower gating, cross-run debt, and corporate memory.
- Keep new factions, bosses, events, affixes, and playable cults out of the Basin experiment. Revisit additional air-control towers only if playtests identify a roster gap rather than an Intel or balance problem.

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

1. **Prove the seam: Urban Center → Cooling Basin.** Use seeded district lookup per hex rather than the current run-wide biome. Keep the existing chunk renderer and batch by biome plus archetype where they meet. Build a minimal kit: dry canal roadbed and matching connectors, open salt flats, blocked intake works, cleared tower pad, an urban-edge transition, three site landmarks, and Skyline freight signage. Keep path arrows, construction overlays, and objective state glyphs legible at normal zoom; don't spawn a node per tile.
2. **Prove the director hook in the same slice.** Compare identical seeds with affinity on and off. Skyline should appear more often at eligible Basin spawns, never bypass a faction exclusion or replace Coalition, and the Intel assignment must match the locked roster. Check roster constraints, early-wave parity, and seeded replay across preview, commit, and fork selections. In a live playtest, check whether players recognize the Basin's landmarks and consider anti-air because of the confirmed assignment rather than assuming every Basin wave is Skyline.
3. **Work inside the growth window, and size districts from the measurement.** A run's territory is
   small — roughly 35 hexes across, with the frontier ~20 hexes from the Sanctum, and a lattice wider
   than ~20 hexes never gets crossed at all. Measured 2026-12 in
   [`tests/baselines/growth_footprint.md`](tests/baselines/growth_footprint.md): pin the Sanctum's core
   as a disc of ~12–14 hexes (first crossing lands around wave 20), and expect 4–6 districts inside the
   reach, not a tour of the whole map.
4. **Growth stops at depth, and the slice must degrade honestly past it.** From ~wave 73 the growth
   search exhausts its fallbacks (clean → lower overlap → shorter extension → condemn →
   `skip_growth`) on 9 of 10 seeds and the path freezes: no new ground, no new overlaps, no new sites.
   That is **pre-existing and unrelated to biomes** (an empty map stalls earlier), and
   `test_growth_condemnation.gd::test_05` misses it only because it stops testing 12 growths in. **Decided
   2026-12: documented, not fixed in this workstream** — a deep run's ground has stopped changing, which
   is an honest reading of a map that is full (H3 separation is a hard constraint by design). The
   district system is therefore built to work inside the growth window (waves 10–75) and to freeze
   *legibly* after it — the reveal frontier simply stops advancing, and nothing in the slice assumes the
   road always travels. Revisit only if a designed late-game answer is wanted.
5. **Expand after the slice reads well.** Greenbelt next for canopy/firebreak contrast; Write-Off Belt after its inhabited salvage look is unmistakable next to the Basin. Defer biome-wide hazards and unique faction-site rules. If districts still need more tactical identity, prototype one bespoke site before modifying a whole biome.

**Later candidate:** **The Premium Floodplain** — rooftop roads and breakwater shadows in a district that flooded because private levees rerouted the water downhill.

### Art pass: the Cooling Basin kit (approved 2026-12, in progress)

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
2. **The Basin look pack, before any 3D spend.** Six references judged on three axes: same place as the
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
6. **Then** the seam/transition with real tiles on both sides, Greenbelt, the Belt, and per-district road
   *geometry* (a canal roadbed, a dirt track) — in that order, and only after the slice has been played.

### Status (2026-12)

Built and guarded: the district field (`DistrictMap`, `MapBalanceData`), the reveal layer
(`RevealField`, the `unmapped` tile), per-hex biome resolution with biome-scoped authored tiles, direction
bias in growth, the anchored core, camera bounds that follow the mapped ground, the seam band, the
district affinity (main interval + per-lane forks), per-district ambience movement sets, district telemetry
and diagnostics. Guards: `test_district_map`, `test_reveal_field`, `test_terrain_biome_resolution`,
`test_district_growth_bias`, `test_camera_reveal_bounds`, `test_district_affinity`,
`test_district_transition`, plus `test_audio_system::test_10`.

Two things to know before extending it:

- **The three new districts have no tile KIT yet** (palette and operator only, reusing the Urban Center's
  archetype ids). The seam reads in pixels — verified with `graphics_generation/districts/capture_districts`
  — because the palette and the seam blend do the work, but the silhouettes are still the city's. That is
  the deferred art pass, not a bug.
- **The wave-45 three-lane perf scenario is over budget, and was before this workstream** (18.77 ms against
  a 16.67 ms assertion). After the stutter work below it measures **18.83 ms** (down from 21.04 ms with the
  districts in, and sim-bound: sim 17.25 ms vs render 1.57 ms). See
  [`tests/baselines/growth_footprint.md`](tests/baselines/growth_footprint.md) for the attribution table.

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

---

## 17. The World Renderer: Hexes as Rules, Ground as a Surface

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

**What landed (2026-12, opt-in, `MapBalanceData.continuous_ground`, default OFF):**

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

**Verdict.** Not done, and it is the last thing standing between the map and §17's promise. The grid is
still *visible* in four ways, and only one of them is the ground surface — which is why §17's fix did not
already remove it:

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

- **(a) No authored entry is a hexagon.** A district's built mass comes from compositions
  (footprint-authored blocks); what is left per hex is GROUND, and ground is the continuous surface.
  Already started: `city_block` and the three `*_block` patch entries are the first footprint-authored
  assets, and the art skill's taxonomy (§17's last line) is the tool.
- **(b) The cleared-ground vocabulary becomes footprint-authored** — a lot or a pad authored to a WIDTH so
  a plate can cross hex edges exactly as a block does. That kills (3) and most of (2) in one asset pass.
- **(c) DONE — the frontier joins the surface, unlit.** The district's own texture at
  `FRONTIER_GROUND_TINT`, flat, flush, covering its cell. It still draws one plate per hex: the LOOK of a
  grid is gone and the geometry can be merged later without anything visible changing.
- **(d) DONE for flat ground — a plate no longer casts.** `GROUND_DRESSING_MAX_HEIGHT` (0.30): a few
  centimetres of salt pan was throwing a full hexagon of shadow onto the chalk beside it, which reads as a
  black hex that is not there. Tall things still cast, and everything still RECEIVES.

**Why it is BACKLOGGED rather than next.** While the rules are still moving, the grid lines are
*informative*: they are how a player finds the legal ground before the build overlay is the habit. It is a
presentation pass for late polish, and it wants doing as ONE pass — half-removed, the map reads as two
different games stitched together.

**Trigger to start it:** the district fabric is present in every shipped district (§16's remaining kits),
and the build overlay has been playtested as the sole legal-ground cue.

**Acceptance (the same test the fabric slice uses, restated as the end state):** overlay OFF, a viewer
cannot count hexes from the ground, the silhouettes, or the shadows; overlay ON in build mode, every legal
hex is unmistakable.

**Where it stands right now (measured on `districts_v43`):** the city **passes** at play zoom, the
**frontier passes** — it is ground, unlit, and the frames carried it from 0.33 to 0.42 mean with no
hexagon left in it — and the **basin now passes on its GROUND** (district paving under the pads, cleared
ground on compositions, no tile shadows). What the basin still shows is its own authored tile kit: arm
**(a)**, the art, not the renderer. Arms (a) and (b) are what the remaining pass is for.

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

**The residual, quantified:** a chunk that *does* straddle a district boundary still pays the field per
vertex — ~1,500 x 24 µs ≈ 35 ms on the frame it builds, which is where the 40.8 ms worst frame comes
from. Two ways out when it is worth taking: evaluate the boundary blend only for the vertices inside the
blend band (a neighbour-district test, memoised, ~1-2 µs) instead of all of them, or fold the softmin into
cheaper arithmetic. Both are contained to `ground_blend_at` and are only felt when the camera first
reaches a seam.
