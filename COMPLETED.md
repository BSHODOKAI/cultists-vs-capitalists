# COMPLETED — the shipped record

> **Everything in this file is DONE.** It was split out of [`ROADMAP.md`](ROADMAP.md) on 2026-12-11 so
> the roadmap stays scannable: the roadmap keeps the ideas, the open questions and the current
> working order, and every `✅` line there links here for the full record.
>
> **How to read it:** headings carry the number of the ROADMAP.md section the work came from, so `§N`
> stays searchable in both files — this file holds the shipped record for §N, the roadmap holds what
> is still open. A `§N` inside the text here means "the same section in this file" unless it names
> the roadmap. Measurements, tables and lessons are kept **verbatim** (dates as recorded): they are
> the record of what was tried, what it cost, and what it left behind.

---

## 4. Presentation Polish (shipped record)

### 4.1 Authored 3D meshes

- ✅ **DONE — Authored 3D meshes.** The pipeline exists and has shipped the Cult Sanctum (now the
  fidelity baseline), the Urban Center terrain kit, the Cooling Basin kit, the Rogue Entity, The
  Congregation's blocker mobs, and the first cult towers. See the pipeline subsection below (§4.4).

### 4.2 Title and menu identity

- ✅ **DONE — Title/menu identity pass.** Boot splash, main-menu background, the title logotype and
  `menu_theme.tres` are all wired; see
  [`concepts/menu/README.md`](graphics_generation/concepts/menu/README.md). **One caveat stands:**
  the logotype is a generated raster — reproduce it as real type before shipping, so it cannot
  garble and can be localised.

### 4.3 Music and ambience

- ✅ **DONE — Music/ambience.** Per-biome movement **playlists** (three movements each, for Urban
  Center, Cooling Basin, Greenbelt and Write-Off Belt) crossfaded by `SoundManager`
  (`AudioBalanceData.biome_environment_playlists`, 5 s `environment_crossfade_duration`), so the
  corporate and occult registers sit against each other per district.

### 4.4 The 3D asset pipeline (established; the Sanctum is its first result)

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

### 4.5 The 4096 albedo pass (2026-12-10)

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

**First steps (done — §14.2 item 1 in this file):** always re-measure the exported PCK, because that — not
the local cache — is what a download costs (a figure of ~183 MB for a web export is on file, but measure
it fresh). Then compare a downscaled albedo against 4096 on a capture before committing to a size.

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
they can come down in the same pass. *(Resolved by the pass above: the four maps went to 512².)*

---

## 7. Pacing (shipped record)

**Shipped:** the candidate A scaling changes and five-wave boss cadence, with the first boss still at
wave 10 and boss HP anchored to wave number. See the [candidate experiments](tests/baselines/phase2_candidates.md)
and [interval experiment](tests/baselines/interval_experiment.md). Those are historical measurements,
not current human reach targets. Next is reliability and pacing verification (§14), not another tuning
pass by default. The roadmap's options are retained as design history or future ideas.

---

## 10. Director legibility (shipped record)

**Shipped: Post-run Dossier.** The Quarterly Report explains up to two picks for units that deployed,
using the Director's recorded reasons. It distinguishes low measured damage from lack of an answer and
does not claim a pick caused the loss.

---

## 11. Quarterly Report (shipped record)

**Shipped: Quarterly Report.** One Game Over debrief with wave reached, cause of loss, boss and
Reckoning outcomes, and directly attributable damage and finishing blows by tower instance.

---

## 14. The systems week and the dev-report turn (shipped record)

### 14.1 Shipped from earlier ladders

- ✅ **Raider/Bid Drone stall** — fixed; `test_enemy_library.gd::test_07` guards it; fresh seeded
  baseline (9 archetypes × 2 seeds), 0 stalls.
- ✅ **Quarterly Report + Dossier (§§10–11)** — the Game Over debrief ships (wave reached, cause of
  loss, executive and Reckoning outcomes, up to two verified deployment notes, tower ledger).
  Indirect support attribution and the live coverage readout remain deferred (§10).
- ✅ **Cooling Basin district slice (§16)** — substantially shipped: the district field, reveal
  layer, per-hex biome resolution, district affinity, the Basin kit, seam props, landmarks and
  names are built and guarded. The half that needs a human is in item 4 below.

### 14.2 The systems week (week of 2026-12-10)

The seven systems picked 2026-12-10, in execution order. Items 1–5 are code and measurement work;
items 6–7 are decision briefs first, implementation only after the call is made.

| # | System | State / next step |
|---|---|---|
| 1 | **Asset weight — the 4096² albedos** (§4) | ✅ **DONE (2026-12-10).** 58 albedos → 2048² (capture-verified: differences at/below run noise) and 4 derived maps → 512²; tracked PNGs **1261 → 422 MB**, import cache **4 370 → 1 969 MB**; the standard is in `graphics_generation/README.md` rule 8. Follow-ups parked in §4.5 of this file and the roadmap's §4: the GLB-embedded 4096 bakes (~1.1 GB), `city_block_a`, the wallpapers, the PCK re-measure. |
| 2 | **Legal-ground cue design** (§18) | ✅ **DONE (2026-12-10).** The ground carries the ambient cue now: a **ribbon** around the lane (band tint + edge line, `ContinuousGround.cue_at`) sampled per vertex from the hex metric — full over the build band, `0.5` on the line half a hex out, gone a hex beyond — with the **ambient per-hex ring layer retired** and the build overlay remaining the formal, exact cue. Guarded by `test_continuous_ground::test_05/06` and the updated `test_build_menu_ui`. Costs ~1 ms on a lane-crossing chunk, nothing elsewhere. Plates: the corridor reads as a green swath with a smooth hexagon-free boundary at play zoom; the edge LINE does not yet separate from the equally-green per-hex kerbs — recorded as a hard requirement on §19's re-authored tiles (§19.3). Also fixed a third stale fabric-slice guard suite found in the pass (`test_terrain_biome_resolution`: the crossing GATE piece, and the frontier slab's flush-at-GRADE_SINK contract). |
| 3 | **Performance backbone** (§16, §18) | ✅ **DONE (2026-12-10).** `ground_blend_at` **22.4 → 8.0 µs** (boundary points; core-interior 1.1 µs), with the field's exactness held against the pre-change recording (`test_district_map::test_10`, 1,560 points). The §16 pan recipe re-ran at **99 avg / 51 P1 / 33.5 ms worst** (baseline on the same editor today: 63/31/36.5). Wave-45 re-measured at **17.26 ms (sim 15.64 / render 1.62)** — sim-bound, unchanged by this render-side fix; it stays the tracked residual (§16.3 here, and the roadmap's §14 open residuals). |
| 4 | **Playtest follow-ups** | ✅ **DONE (2026-12-11) → [`PLAYTEST_FINDINGS.md`](PLAYTEST_FINDINGS.md).** The channel is live and complete (5,138 events, last receipt 2026-12-11 16:44) and the **fresh-run protocol has been executed**: 9 handle-tagged untainted runs, two on post-systems-week builds — **w62** (`pre-world-overhaul-17-ge0c366e`: 3 settlements / 4 Ledgers / 114 Rites) and **w35 on the accrual build** (`…-18-g069970f`: 2 / 1 / 30). Headlines: the wave curve still flattens by w13 and stays ≈0 through w55; the w62 run died to a **`siege_walker`** — the first deep death to a regular unit — and the accrual run died to its own correctly-sized settlement (its w34 call fired at standing corruption **18**; the pre-fix run was `cap_dodging` on 20 waves, the post-fix one on none). `the_prime_dispatcher` remains the leaking boss (4/28). |
| 5 | **Analytics path** | Keep the Cloudflare mirror as the source of truth while Ziva's hosted ingest is broken; `BUG_REPORT_ANALYTICS.md` is filled (version + repro). **Only remaining action: the dev sends it with the `/export-logs` zip.** Ziva's channel resumes when fixed. |
| 6 | **Late-game growth freeze** (§16 check 4) | **Decision brief WRITTEN — see the roadmap's §14.6.** The call to take: accept + announce the freeze, or fund a designed answer. |
| 7 | **District gameplay identity** (§16 deferred ideation) | **Design brief WRITTEN — see the roadmap's §14.7.** Spec only; sequencing (after the map overhaul) and the first lever are the calls to take. |

### 14.3 The dev-report turn (same week) — the reckoning gets a clock, the first build stops stuttering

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
   + `TowerView` build — pre-existing, noted in §16 here).
3. **✅ LATE-GAME STUTTERS — wave 53 is the preview intermission.** 53 is a preview wave
   (8, 13, … 53): the §16.4 one-frame extension search (27–45 ms) lands exactly there. No new cause was
   found behind it in this build. For the next recurrence the diagnostic is now
   `user://run_diagnostics.log`: its `STALL` lines name the open crumb (`path_preview:ext=…`,
   `wave_start:…`), which is what that file exists for.

---

## 16. Biomes (measured record)

### 16.1 Prototype and acceptance checks

1. ✅ **DONE (2026-12) — the seam is proven: Urban Center → Cooling Basin.** Seeded district lookup per hex (`DistrictMap`), the chunk renderer batching by biome plus archetype, and the minimal kit (a canal roadbed and connectors as a *crossing*, salt flats, intake works, cleared pads, an urban-edge seam with real props) all shipped and are guarded (`test_district_map`, `test_reveal_field`, `test_terrain_biome_resolution`, `test_district_transition`). Path arrows, construction overlays and objective glyphs stayed legible (checked in the capture plates). **Still open: physical operator signage** — the intel line carries the naming today, and the prop belongs to §19's vocabulary.
2. ✅ **DONE (2026-12) — the director hook is proven.** District affinity (the main interval *and* per-lane forks) ships and is guarded (`test_district_affinity`): the local operator is weighted over every eligible faction, exclusions and Coalition still win, assignments lock once per interval, and a preview query cannot perturb them. The remaining half — the *live* read on whether players recognise the landmarks and react to the confirmed assignment — rides on the playtest follow-ups (executed 2026-12-11 — §14.2 here and [`PLAYTEST_FINDINGS.md`](PLAYTEST_FINDINGS.md)).
3. ✅ **DONE (2026-12) — districts are sized from the measurement.** A run's territory is
   small — roughly 35 hexes across, with the frontier ~20 hexes from the Sanctum, and a lattice wider
   than ~20 hexes never gets crossed at all. Measured in
   [`tests/baselines/growth_footprint.md`](tests/baselines/growth_footprint.md): the Sanctum's core is
   pinned as a disc of ~12–14 hexes (first crossing lands around wave 20), and 4–6 districts fit
   inside the reach — not a tour of the whole map.
4. **Growth stops at depth — PROMOTED to a decision (2026-12-10 — the roadmap's §14.6).** From ~wave 73 the
   growth search exhausts its fallbacks (clean → lower overlap → shorter extension → condemn →
   `skip_growth`) on 9 of 10 seeds and the path freezes: no new ground, no new overlaps, no new sites.
   That is **pre-existing and unrelated to biomes** (an empty map stalls earlier), and
   `test_growth_condemnation.gd::test_05` misses it only because it stops testing 12 growths in. It was
   documented, not fixed, in this workstream — an honest reading of a map that is full (H3 separation is
   a hard constraint by design) — but an **endless** mode wants a deliberate answer, so it now carries a
   decision brief: a designed late-game growth path vs an accepted, legible wall.
5. **Expand after the slice reads well — now re-homed into §19.** The Greenbelt (canopy/firebreak contrast) then the Write-Off Belt are still the order, but their kits are authored in the **map overhaul's footprint taxonomy**, not as more hex-tile kits. Defer biome-wide hazards and unique faction-site rules. If districts still need more tactical identity, that is the roadmap's §14.7 brief, and one bespoke site is prototyped before a whole biome is modified.

### 16.2 Art pass: the Cooling Basin kit (approved 2026-12; items 1–5 done — item 6 re-homed to §19)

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

### 16.3 Status (2026-12)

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
  **Tracked among the roadmap's §14 open residuals.**

### 16.4 Stutter: panning and the growth moment (2026-12, measured)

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
ARMED/selected is now warm (see §14.3 in this file).

### 16.5 Faction affinity (the shipped rules)

- For the next eligible **regular** interval, bias the roll using the committed biome at the **main-lane spawn**, not whichever fork opened most recently. Trial weights: **3** for the local operator, **2** for a listed secondary contractor, **1** for other eligible factions. Exclude the previous regular faction first. Keep early urban scheduling unchanged; leave unassigned affinities neutral. The Coalition slot always wins.
- When the existing secondary lane assignments activate, apply the preference using each fork's own spawn district. Keep the current distinct-faction exclusions and readiness/budget rules. Don't bring this behavior forward into early forks.
- Lock assignments once per interval, using a seeded draw that preview and UI queries cannot perturb. The Director currently caches future schedule entries; a prototype must resolve the affected assignment from committed ground before the post-boss announcement or first roster of that interval. A speculative schedule lookup must never bind the choice, and a committed route must never rewrite a locked wave.
- Keep budgets, boss cadence, tower rules, events, terrain blockage, and roster constraints unchanged. The effect should be a planning signal (e.g. consider anti-air in the Basin), not a guarantee or an additional enemy stat bonus.

---

## 17. The World Renderer (shipped)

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

## 18. The Visible Grid (measurements and history)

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

### 18.1 Pan profile: what a chunk build costs (measured)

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
