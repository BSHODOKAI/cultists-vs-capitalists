# Rogue Entity — generated 3D model

The first in-game unit built with Ziva's **image-to-3D** generator (`generate_3d_model`)
rather than the Blender pipeline. It replaces the procedural placeholder for the Rogue
Entity (`res://data/units/rogue_entity.tres`), the hostile entity the Reckoning spawns at
100 Corruption.

## Provenance (prompts recorded — the `create-3d-asset` skill §7 rule)

Source concept: `res://graphics_generation/concepts/units/unit_rogue_entity_a.png`
(one of three takes; A chosen for the clearest silhouette).

The generator wants **one subject on a plain background**, so a creature-only intermediate
was generated first to strip the concept's hexagonal display plinth and scenery:

- `res://assets/generated/rogue_entity_model_reference.png` — `generate_image`,
  `kind: "sprite"`, `finish: "smooth"`, 512×512, referenced `unit_rogue_entity_a.png`.
  Prompt:
  > Prepare this exact Rogue Entity concept for image-to-3D: preserve the full hunched
  > creature, red eyes and sigils, candle-studded salvaged shroud and curling tar-black
  > tentacles. Remove the entire hexagonal display base, ground, puddles, standalone
  > candles and scenery. Only the single creature, including the ends of its limbs and
  > tentacles, fully visible at a centered three-quarter angle on an isolated background.
  > Keep the original detailed dark occult concept style, with clear silhouette separation.

Model: `generate_3d_model`, `name: "rogue_entity"`, built from that reference. Output is
`res://assets/generated/models/rogue_entity.glb` (static, one textured surface, ~30k verts).

## Rigging (the animated export)

`rig_3d_model` on `rogue_entity.glb` → `res://assets/generated/models/rogue_entity_rigged.glb`,
`height_m: 1`, clips `idle` (4.03 s) / `walk` (1.07 s) / `run` (0.67 s), all looping, 25 tracks.
The rigger is humanoid-oriented and the Rogue is a hunched tentacled creature, so it maps the
tentacles onto limbs. The static GLB is kept beside it as the rig's source (do not delete;
`capture_rogue.gd` and the test both reference both files).

### The rig's limit — why the clip is `walk`, not a custom drag

`animate_3d_model` was used twice to author a creature-specific gait (`drag`, then `lurch`).
**Both tear the mesh apart**: because the rigger had to guess this creature's limbs from a
hunched blob, any strong limb-driven motion splits the tentacles and flattens the body into a
splayed fan (see `captures/rig_v2_*` and `rig_v3_*`). The `walk` preset survives because its
limb motion is small. So the clip is `walk`, and the "drag" is carried by the **body transform**
instead — a forward lean plus a slow heave and roll (`_ROGUE_LEAN`, `_animate_rogue`). The
`drag` / `lurch` clips remain in the GLB but are unusable; do not play them.

## Integration (`res://scripts/world/enemy_mover_view.gd`)

- `_ROGUE_MODEL` preloads the **rigged** GLB; `EnemyMoverView.bind_unit()` lazily instantiates
  it as a child of `_body_mesh` on the **first** rogue bind and reuses it thereafter (the mover
  view is pooled). The placeholder mesh is set to `null` for rogues — not hidden, because it
  parents the authored model.
- **Animation.** `_rogue_anim` is the model's `AnimationPlayer`. On each rogue bind it restarts
  the `walk` clip (a fresh spawn) with `speed_scale` scaled from the unit's speed — but slowed
  (`×0.6`) so the haul reads as heavy; `unbind_unit()` stops it. `_animate_rogue()` re-arms the
  clip if a pooled view was reused, and layers the forward lean + heave on the body.
- **Surface quality.** The model's surfaces are overridden with one shared material,
  `rogue_entity_material.tres`: the 4096 albedo plus a **derived normal map** and a
  **roughness map** (see below), no occlusion `next_pass`.
- **Facing.** The generated front is local **+Z**, but `EnemyMoverView` drives a **−Z**-facing
  body (its yaw is `atan2(-dir.x, -dir.z)`, tuned for the `PlaceholderModels` capsule).
  `_ROGUE_BASE_YAW = PI` spins the model so the face leads the walk. Verified with
  `capture_rogue.gd`: the `minus_z` view shows the face, the `plus_z` view shows the back.
- **No occlusion silhouette pass.** Every placeholder unit gets the flat magenta
  `_occlusion_mat` as a `next_pass`. On an authored, full-size model that unshaded pass films
  over the whole creature and buries its texture (it read as a solid purple blob). Authored
  surfaces are duplicated **without** a `next_pass`.


## Texture quality

The generator bakes a **4096×4096** albedo — high resolution, but *soft* content (painterly
streaks, no surface maps), and Godot was importing it as **S3TC/BC1 at lossy quality 0.7**,
which added blocky artifacting on top. Two independent fixes:

1. **BC7 import.** The albedo `.import` sets `compress/high_quality=true` and
   `compress/lossy_quality=1.0`. Per the docs, that selects **BPTC/BC7** (near-lossless) on
   desktop instead of BC1. Before/after: `captures/rogue_v4_minus_z.png` (BC1) vs
   `captures/rogue_v6_minus_z.png` (BC7) — the mottling is gone.
2. **Derived surface maps.** `sources/derive_rogue_maps.gd` builds `rogue_entity_normal.png`
   and `rogue_entity_orm.png` (2048) from the albedo itself, so the normal cannot disagree with
   the colour (the same rule the Sanctum's `derive_maps.gd` documents). They are wired into
   `rogue_entity_material.tres`, which reads roughness from the ORM map's **green** channel
   (`roughness` = 1.0, since `roughness_texture` multiplies it). Metallic is 0 — `main.tscn`
   has no reflection source, so metal renders black.

Re-running `derive_rogue_maps.gd` overwrites only the derived PNGs; the albedo is untouched.

**Import gotcha that cost real time:** editing a `.import` by hand leaves the `[remap]` path
pointing at the old codec (e.g. `path.s3tc`) while the new settings expect a different one
(`path.bptc`), so the texture fails to load with *"Unable to open file … .bptc.ctex"*. The fix
is to run the engine's own import pass — `Godot.exe --headless --path <project> --import` —
which rewrites the remap and regenerates the cache. `run_scene` alone does not.

## Capture / verification harness

`capture_rogue.tscn` + `capture_rogue.gd` render the **static** model under the game's real
lighting on two axis-aligned cameras (`minus_z` / `plus_z`) to prove the facing, and
`capture_rogue_rig.tscn` + `capture_rogue_rig.gd` seek the **rigged** `walk` clip across four
times to judge the deformation. Both write BUILD_TAG-tagged PNGs to `captures/`. Bump
`BUILD_TAG` on every rebuild — `view_image` caches by path.

`res://tests/test_rogue_entity_model.gd` guards the export: skeleton + looping idle/walk
clips present, mesh inside its hex/height budget, grounded at Y≈0, under the triangle cap, and
the surface stack wired up (≥2048 albedo + normal + roughness in the shared material).

## In-game demo

`res://scenes/rogue_entity_demo.tscn` — run with **F6**. Starts a seeded run, raises
Corruption to the Reckoning threshold, and frames the road close-up so a Rogue Entity is
visible and moving.