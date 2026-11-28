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
`res://assets/generated/models/rogue_entity.glb` (static, one textured surface).

## Integration (`res://scripts/world/enemy_mover_view.gd`)

- `_ROGUE_MODEL` preloads the GLB; `EnemyMoverView.bind_unit()` lazily instantiates it as a
  child of `_body_mesh` on the **first** rogue bind and reuses it thereafter (the mover view
  is pooled). The placeholder mesh is set to `null` for rogues — not hidden, because it
  parents the authored model.
- **Facing.** The generated front is local **+Z**, but `EnemyMoverView` drives a **−Z**-facing
  body (its yaw is `atan2(-dir.x, -dir.z)`, tuned for the `PlaceholderModels` capsule).
  `_ROGUE_BASE_YAW = PI` spins the model so the face leads the walk. Verified with
  `capture_rogue.gd`: the `minus_z` view shows the face, the `plus_z` view shows the back.
- **No occlusion silhouette pass.** Every placeholder unit gets the flat magenta
  `_occlusion_mat` as a `next_pass`. On an authored, full-size model that unshaded pass films
  over the whole creature and buries its texture (it read as a solid purple blob). Authored
  surfaces are duplicated **without** a `next_pass`.
- **Procedural life.** The GLB has no skeleton, so `_animate_rogue()` layers a heavy floating
  bob plus a slow tentacle-drag sway (yaw/x/z) on top of the base facing each frame.

## Capture / verification harness

`capture_rogue.tscn` + `capture_rogue.gd` render the model under the game's real lighting on
two axis-aligned cameras (`minus_z` / `plus_z`) and write BUILD_TAG-tagged PNGs to
`captures/`. Bump `BUILD_TAG` on every rebuild — `view_image` caches by path.

## In-game demo

`res://scenes/rogue_entity_demo.tscn` — run with **F6**. Starts a seeded run, raises
Corruption to the Reckoning threshold, and frames the road close-up so a Rogue Entity is
visible and moving.