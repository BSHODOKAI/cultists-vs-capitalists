# towers/ — authored cult tower assets

The **authored 3D cult towers**: the pipeline, the record, and the verification harnesses.
Started with the **Hexed Nail Gun**, then the **Chanting Choir**, then **The Congregation**; the
remaining eight towers follow the same shape.

**Entry point for authoring one: the `create-tower-asset` skill**
(`.ziva/skills/create-tower-asset/SKILL.md`). It carries the budgets, the base+module contract, the
pipeline and the traps. The general per-asset skill is `create-3d-asset`; the identical pipeline for
terrain is `create-biome-tile`.

**Idle animation is a separate, view-layer feature on top of these assets** — the base sway, the bell
swings, the siren turning, and the Hexed Nail Gun's sweep: `scripts/world/tower_idle_animation.gd`,
recorded in [`../idle/README.md`](../idle/README.md). A new tower needs one row in that table (and a
module's `at` anchor doubles as the hinge it swings about).

## What ships for one tower

```
assets/generated/models/tower_<id>.glb                # the T1 base emplacement
assets/generated/models/tower_<id>_<node_id>.glb      # one mounted module per upgrade node
assets/generated/models/tower_<id>_normal.png         # derived from the albedo
assets/generated/models/tower_<id>_orm.png
assets/generated/icons/tower_<id>.png                 # the palette icon, rendered from the base
```

plus the **generation inputs**, which are NOT runtime assets:

```
assets/generated/tower_ref_<id>.png                   # clean single-subject base reference
assets/generated/tower_mod_ref_<id>_<node_id>.png     # clean single-subject module reference
```

and the code that mounts them:

| File | Read by |
|---|---|
| `scripts/world/authored_tower_models.gd` | `TowerView`, `PlaceholderModels` (ghost), `PlaceholderIcons`, `render_icons.gd`, the guard test |
| `scripts/world/tower_view.gd` | mounts the base + shows/hides the owned modules |

## The shape: a base, plus modules bolted on

A tower is **one base GLB** (the T1 emplacement, fitted into its hex exactly as a terrain tile or the
Sanctum is — `AuthoredTileModels.fit_into_hex`) **plus one small module GLB per upgrade node**, mounted
at an authored anchor. The tower is literally the same emplacement with a thing clamped on, which is
both what the design asks for (an upgrade *builds on* the model) and what the cult's vocabulary is.

**Module visibility is read from `TowerInstance.unlocked_upgrade_ids` — the data — never from
tier/branch arithmetic**, so the model cannot drift from what the player actually bought. The exclusive
T3 fork makes that load-bearing: a Reached tower must never show a Rigged module.

## Measured (2026)

Read off the boot/capture lines, not guessed.

**Hexed Nail Gun**

| | |
|---|---|
| Base fit | scale **1.306** → height **1.000**, half-diag **0.785** (height-bound; the cap is 0.866) |
| Growth ladder | T1 **1.000** → T2 1.000 → Revealed T4 **1.200** / Rigged T4 **1.100** / Rite T4 **1.140** |
| Widest state | Rite T4 half-diag **0.800** — inside the hex flat at 0.866 |
| Triangles | 40k per base, ~40k per module (the same class the tiles and the Rogue Entity ship) |
| Render | mean RGB ≈ (0.24, 0.17, 0.14), **R/B ≈ 1.7** — warm, matching the concept's own 1.63 |
| Lighting | read from `main.tscn`: key `(1, 0.95, 0.86)` @ 1.2, ambient `(0.62, 0.57, 0.50)` @ 0.62, linear tonemap |

**Chanting Choir**

| | |
|---|---|
| Base fit | scale **1.090** → height **1.000**, half-diag **0.503** (height-bound; a **compact** emplacement that uses about half its hex) |
| Growth ladder | T1 **1.000** → T2 1.000 → Revealed T3/T4 **1.000** / Rigged T3 1.000, **T4 1.240** / Rite T3/T4 **1.000** |
| Widest state | Rite T3/T4 half-diag **0.716** — inside the hex flat at 0.866 |
| Triangles | 40k base, ~40k per module |
| Render | T1 mean RGB ≈ (0.190, 0.153, 0.160), **R/B 1.19**, luminance **0.167** — a charcoal-robed subject, so markedly cooler and darker than the Nail Gun's rusted machinery. Not drift: the **flat-neutral reference** the model was built from measures **R/B 1.59**, while the concept take `b` measures **2.73** under its own golden key light. The albedo bakes the *reference's* light, so the model carries the material's own warmth rather than the concept's *lighting* — which the game's own warm key then re-applies. |
| Lighting | same read out of `main.tscn` as the Nail Gun |

The **scaling ladder** is deliberate: the base is built low (1.00 of the 1.5 budget) so the modules have
room to grow the emplacement toward the cap. A T4 must read as a built-up T1, not a different tower.

### The Choir's ladder grows sideways, not upward — measured, not sloppy

Only the Choir's **Rigged** T4 rises (1.240, on its whip antenna). The Revealed and Rite T4s sit at the
base's **1.000**, for two structural reasons worth not re-litigating:

- **A hanging bell needs a support ABOVE it**, and the mast's top *is* its horn cluster — there is nothing
  above ~1.0 to hang from. So the bells hang **beside** the horns with their bracket arms reaching the
  mast (the arm is what makes the attachment read), adding mass and drama at the horn line rather than
  height. The first pass anchored by where the *bell* looked right (`at.y` ≈ 0.86) and floated a bell
  0.32 above the mast top — plainly visible in `captures/tower_v6_choir_revT4.png`.
- The **Rite modules stand on the ground**: each is a machine *plus a chorister whose feet are the
  module's own bottom*, so raising one would levitate a cultist.

What a player reads on those branches is added **mass** — a bigger cracked bell with wraiths, a chained
ledger heap with receipt tape — and, for the Choir, the member figures the nodes add to the model. Judge
it on `capture_tower`'s per-state plates, not on the top number alone.

**The Congregation**

| | |
|---|---|
| Base fit | scale **1.291** → height **0.795**, half-diag 0.887 on the AABB (**WIDTH-CAPPED**; the real verts reach **0.701**, well inside the 0.866 apothem) |
| Growth ladder | T1/T2/T3 **0.795** → Revealed T4 **0.900** / Rigged T4 **1.000** / Rite T4 **0.795** |
| Widest state | Rigged T4 half-diag 0.921 on the AABB; real reach 0.72 — inside the hex flat |
| Triangles | 39,896 base; ~40k per module |
| Render | mean RGB ≈ (0.246, 0.164, 0.145), **R/B ≈ 1.73** — the warmest of the three, matching a rust-red robed crowd |
| Lighting | same read out of `main.tscn` as the other two |

### The Congregation is the only WIDTH-CAPPED base — and its ladder therefore grows sideways

A ring of seven figures plus a salvaged bus shelter is a **wide** model, so at `fit_radius` 0.83 the
**width** binds and the base lands at **0.795** against a 1.00 target (the fit itself prints
`WIDTH-CAPPED`). That is a design consequence, not a defect: the Congregation is the roster's only
*crowd*, and a low wide mass is what a crowd looks like. But it means the ladder cannot grow the way
the Nail Gun's and the Choir's do — the base already fills the hex, so a module at the perimeter has
little height left to spend. Measured: **0.795 → 0.795 (T2, T3) → 0.900 / 1.000 / 0.795**.

Two things follow, and both are worth doing for the next wide tower:

- **Measure the base's azimuthal occupancy; do not eyeball it.** 24 sectors × the ground-band max
  radius off the *fitted* mesh shows the kneeling ring occupies azimuth ~7–180° and the shelter
  ~200–340°, leaving genuine empty gaps at **~37°, ~187° and ~352°**. Every one of the seven anchors
  came from that table — then was checked on a plate.
- **In the camera's NEAR half, a tall module occludes the pulpit.** The camera looks from azimuth 45,
  so a 1.0-tall module near the front covered the preacher outright (measured on the v13 plate). The
  tall module ends up on the far side; only the low ones stand near. `authored_tower_models.gd` records
  which branch owns which slot and why.

### Surface maps: the shipped normal/ORM resolution is **512**

Every authored tower derives its normal + ORM at **512²** (`sources/derive_tower_maps.gd`; the terrain
tiles came down from 2048 in the same pass). The number is set by **texel density, not taste**: a model is
UV'd at roughly one texture tile per world unit, and the closest the camera gets (ortho size 7) is ~93 px
per world unit — so 512 is still several texels per screen pixel, and 1024 bought no pixel anyone could
see while doubling the shipped file.

Measured on the move, not estimated: **74 MB** of tracked source PNGs (86 → 12 MB) and ~0.9 MB of imported
`.ctex` per mesh (the Choir base normal is 1,070,584 → 323,242 bytes). The renders are unchanged —
`captures/tower_v11_choir_t1.png` against `tower_v10_choir_t1.png` is the same read to the mean-RGB digit
(0.190, 0.153, 0.160) and every fit/height/top line is identical. The **albedo is untouched** at 4096² and
still embedded in the GLB, so a resolution can always be raised again later: the maps are a pure function
of the albedo.

**Re-deriving over a map that already exists does NOT rewrite its `.import`** — the imported file name
hashes the source *path and params*, never the pixels — so Godot can go on serving the previous `.ctex`,
`load()` reports the OLD resolution, and a fresh capture looks untouched. Clear that `.ctex` and its `.md5`
and leave the `.import` alone: the re-import then reuses the shipped params. Delete or edit the `.import`
instead and it re-imports at the importer's defaults (VRAM), silently diverging from the lossless maps the
tiles ship with.

## Facing — it trains onto what it fires at

An authored tower can turn to face the enemy it is shooting. It is **opt-in per tower** through one
registry key, the model's **measured muzzle bearing**:

```gdscript
"aim_forward_deg": 141.8,   # Hexed Nail Gun: measured, not guessed (see below)
```

`TowerView` then rotates `_model_root` — the tower **body only**, so status labels, the range ring and
the branch marker stay put — toward the bearing of the last enemy that tower damaged, smoothly and
rate-limited (`AIM_TURN_RATE_DEG = 220.0`, short way round). A tower with no such key never rotates,
which is right for the roster that has no barrel to point.

**The Chanting Choir deliberately has no `aim_forward_deg`.** Its emitter is a *cluster* of horns aimed
at several bearings at once and its base is a *ring* of cultists, so there is no single muzzle to train —
and turning the emplacement would read as the crowd sliding around the hex. A tower of this shape is
exactly why the key is opt-in rather than universal.

The **whole emplacement** turns rather than just a mount, because the authored base is ONE baked mesh —
there is no separate turret. That is why `test_10` asserts every state's bounding circle stays inside
the hex apothem **at any heading**: worst reach measured 0.650 against the 0.866 apothem, so the margin
is comfortable.

### Measuring the muzzle bearing (do not guess)

Profile the **fitted** base mesh and take the mean XZ direction of its topmost vertices — the barrel is
what sticks up and out. Raise the height floor band by band (0.85 → 0.92 → 0.97 of the height) and
confirm the value converges:

| Tower | Measured muzzle (`atan2(z, x)`) | `aim_forward_deg` |
|---|---|---|
| Hexed Nail Gun | 141.8° | **141.8** |
| Chanting Choir | — (a multi-horn ring: no muzzle) | **none — it never rotates** |

**The same measurement mounts a module, not just a barrel.** A module's *mounting* bearing is measured the
same way — the mean XZ direction of its **top 15% of vertices** relative to its own bbox centre (the top of
a hanging bell is its bracket; the top of a shelf is its arm) — added back to the yaw it was baked with to
recover its **local** bearing, then solved as `yaw = local_bearing − bearing_to_the_mast`. That is what
aims each Choir module's bracket at the mast; guessing it by eye cost a render pass on every module.

141.8° is exactly what a Blender −Y front (→ Godot +Z, raw 90°) presented at `yaw = PI * 0.25` should
give (90° + 45° = 135–142°), which cross-checks the fit as well as the measurement. The transform is
`solved` in the view as `yaw = aim_forward_rad − atan2(dz, dx)`, and `test_11` validates it against the
*engine's own* `Basis(Vector3.UP, yaw)` rotating the measured muzzle vector, so a sign error cannot pass.

Turning is driven off `_process` wall-clock (scaled by `SimClock.speed_multiplier`, zero while paused) —
**never** `SimClock.tick` — so aimed towers stay deterministic and replay-identical. The goal is set
*per shot* from the damage signal, so an idle tower holds its last bearing.

## Harnesses

| File | What it does |
|---|---|
| `capture_tower.gd` / `.tscn` | Renders each authored tower's upgrade ladder from the game camera under **game lighting read out of `main.tscn`**, each shot drawing the hex outline and a 1.5-tall reference pole so the budget is visible in the plate. **Registry-driven**: a `TOWERS` table gives each tower its own state ladder, so a newly authored tower is capturable without editing the harness. Shoots an auto-width ladder plate plus a **close plate per state** (the Choir's row is T1, T2, and every branch's T3 *and* T4), and an **aim sweep** only for a tower that has a bearing — four real `TowerView`s trained to 0/90/180/270° through the real `set_aim_world_position` API. `BUILD_TAG`-versioned (`captures/`). |
| `render_icons.gd` / `.tscn` | Renders each registered tower's T1 base into the build-palette icon (`assets/generated/icons/`). Re-run it whenever a base is re-taken. |
| `sources/derive_tower_maps.gd` | Registry-driven batch derivation of the normal + ORM maps. |

## Traps this tower hit (all real)

1. **A freshly generated reference PNG has no `.import`, and `generate_3d_model` then fails** —
   silently, minutes later, with nothing written. Force one import pass first (`create-biome-tile` §4).
2. **A freshly derived normal/ORM is also a new PNG with no `.import`.** `ResourceLoader.exists()` is
   false, so `_build_material` silently skips it and the tower renders flat *for every tower* until an
   import pass runs. This is exactly what `test_04_surface_stack_is_wired` caught.
3. **The first run after clearing the import cache always fails** (`No loader found for resource`).
   Run it a second time.
4. **A wide reference gives a wide, short model.** The base arrived 0.99 × 0.77 × 0.72 — wider than
   tall — so it is width-bound at any sensible `target_height` and lands at 1.00 rather than a tall
   silhouette. Pick the reference for the *shape* you want, not just the subject.
5. **An instantiated GLB root is a leak.** `Node` is not reference-counted: instantiate the scene to
   read its geometry, then `free()` it once baking is done. Skipping this leaked 32 resources and made
   the headless suite report a failure with every assertion green.
6. **`Node3D.look_at` needs the node in the tree** — call `add_child` first, or use
   `look_at_from_position`, or the render is silently from the wrong angle.
7. **`mv` will not overwrite.** Superseded concept takes are renamed, not deleted.
8. **The camera's zoom is wheel-only** (`_unhandled_input`), so `Input.action_press("camera_zoom_in")`
   never zooms it — useful to know when judging a screenshot. At gameplay zoom the tower is ~30 px, too
   small to judge a barrel's heading: use the capture harness's aim-sweep plate (and the guard test) for
   that, not an in-game screenshot.
9. **Never aim off the simulation tick.** The turn is a *visual*; putting it in `SimClock.tick` would put
   it in `command_log`/replays and break determinism. The goal comes from the damage signal
   (`_on_tower_damaged_enemy`, which already holds both the tower and the enemy), never from the view
   re-selecting a target.

### Traps the Chanting Choir hit (all real)

10. **A hanging object's module TOP is its bracket.** Anchoring a bell by where the *bell* should sit
    floats it: the module's bottom is the bell's mouth, so `at.y + height` is the bracket. Set `at.y` from
    where the **bracket** has to be. A number cannot catch this — the plate can.
11. **A module with no bracket still has a FRONT that matters.** A pair of figures, a shelf, an antenna
    each have a side that must face the mast. Guessing the yaw by eye cost a render pass per module; the
    fix is to measure the mounting bearing (see the Facing section — the `top_band` of vertices, not the
    `top` of the mesh).
12. **The generator appends `_2` rather than overwriting.** A retaken model leaves BOTH takes on disk, so
    the registry must name the one it means. Four Choir modules are `*_2` takes.
13. **A prop can arrive in the wrong ATTITUDE.** The first T3 bell baked in lying on its side, mouth
    horizontal; a bell must hang mouth-down. The registry has a `yaw` and no pitch, so this is not an
    anchor fix — it is a **retake** (`tower_mod_ref_chanting_choir_dissonant_hymn_v2.png`).
14. **Ask the reference for the count and the colour you need.** Two Rite modules shipped the ledger alone
    with no chorister, silently dropping the branch's "+1 member" tell from the model, and the first
    `deeper_harmony` arrived in **cream** robes on a charcoal-robed tower — two choirs on one hex. Both
    retakes name the figure explicitly *and* pass the base take as `reference_images` so the robes match.
15. **A crowded 1-hex composition needs the anchors measured, not eyeballed.** The Choir is a mast, three
    figures, a lectern, a bottle and (at T4) three to four more modules inside a 0.866 apothem. Every
    anchor here was set from a render with `SHOW_AXES := true`, and the widest state still only reaches
    **0.716**.

### Traps The Congregation hit (all real)

16. **A 768² take can be too big to pass as a `reference_images` INPUT.** The node concepts reference
    the chosen base take, and that input is capped at **1,500,000 base64 chars**: the base take is
    1,147,032 bytes → **1,529,376** chars, so all seven node calls failed at once while the sibling take
    (1,448,697) passed. Fix by **downscaling the reference to 512²** (`Image.load_from_file` →
    `resize(512, 512, INTERPOLATE_LANCZOS)` → `save_png`) and pointing every node call at that copy.
    Also recorded in the `create-tower-asset` skill §3.
17. **Re-running `render_icons` rewrites EVERY registered tower's icon**, so authoring one tower leaves
    byte-churn on the others' tracked icons. Restore the untouched ones (`git checkout --`) rather than
    committing churn — the render is deterministic, so nothing is lost.
18. **A WIDTH-CAPPED base cannot be "made taller" by raising `target_height`.** When the width binds,
    the scale is fixed by the width cap and the height is whatever falls out (0.795 here). The only
    levers are a narrower model or a larger `fit_radius`; check the `WIDTH-CAPPED` flag in the boot line
    before assuming the ladder has room.

## Status

- **Hexed Nail Gun — authored.** Base + all 7 module GLBs, derived maps, rendered icon, **13 guard
  tests**, and an opt-in aim (trains onto its target).
- **Chanting Choir — authored.** Base + all 7 module GLBs, derived maps, rendered icon, covered by the
  same 13 guard tests (they iterate the registry, so a newly registered tower is covered on registration).
  **No aim** — a multi-horn ring of choristers has no muzzle. Its **chorister count is the model's own
  readout of the tower's data**: three in the base (`starting_members = 3`), +2 on `deeper_harmony`, +1 on
  each Rite node, so the choir a player can count is the choir the damage is computed from.
- **The Congregation — authored.** Base + all 7 module GLBs, derived maps, rendered icon, covered by the
  same 13 guard tests. **No aim** (there is no muzzle: the preacher's raised arms are not a barrel, and
  rotating a ring of kneeling figures would read as the crowd sliding round the hex). Its **flock's
  posture is the branch readout** — the Rigged module puts four cultists **on their feet** as a picket
  line, which is why that module legitimately carries figures while no other node does. Base is the
  pipeline's only **width-capped** one (0.795 tall); see the ladder note above. Concept record and
  prompts: `concepts/towers/the_congregation/`.
- **Superseded takes are REMOVED, not archived in place.** Once the `_2` takes were verified, the four
  first `tower_chanting_choir_{deeper_harmony,dissonant_hymn,the_song_is_billed,unspoken_receipts}.glb`
  takes, their `_texture_20250901.png`, their `tower_mod_ref_*` inputs and the working `choir_*` concept
  copies were deleted (16 files + 19 `.import` sidecars, ~160 MB). Everything under
  `res://assets/generated/` ships in an export, so a superseded take left on disk is build weight, not an
  archive — the RECORD is the concepts README's Retakes table and traps 12–14 above.
- **The other 9 towers** still render procedurally (`PlaceholderModels`). They are unchanged by design:
  `TowerView` falls back to the procedural stack, loudly, when a tower is not registered.
- **The towers' and tiles' surface maps ship at 512; the Sanctum's and Rogue Entity's are still 2048.**
  Left alone deliberately: those two keep their own derive tools rather than the tile batch, and the
  Sanctum's tool also re-colours and re-shades its maps (`sources/derive_maps.gd` carries a RECOLOR list),
  so re-running it is a different and riskier pass than a pure re-derivation. Neither is a close-up subject.
