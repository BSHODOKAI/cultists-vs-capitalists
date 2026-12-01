# towers/ — authored cult tower assets

The **authored 3D cult towers**: the pipeline, the record, and the verification harnesses.
Started with the **Hexed Nail Gun**; the remaining ten towers follow the same shape.

**Entry point for authoring one: the `create-tower-asset` skill**
(`.ziva/skills/create-tower-asset/SKILL.md`). It carries the budgets, the base+module contract, the
pipeline and the traps. The general per-asset skill is `create-3d-asset`; the identical pipeline for
terrain is `create-biome-tile`.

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

## Measured, for the Hexed Nail Gun (2026)

Read off the boot/capture lines, not guessed:

| | |
|---|---|
| Base fit | scale **1.306** → height **1.000**, half-diag **0.785** (height-bound; the cap is 0.866) |
| Growth ladder | T1 **1.000** → T2 1.000 → Revealed T4 **1.200** / Rigged T4 **1.100** / Rite T4 **1.140** |
| Widest state | Rite T4 half-diag **0.800** — inside the hex flat at 0.866 |
| Triangles | 40k per base, ~40k per module (the same class the tiles and the Rogue Entity ship) |
| Render | mean RGB ≈ (0.24, 0.17, 0.14), **R/B ≈ 1.7** — warm, matching the concept's own 1.63 |
| Lighting | read from `main.tscn`: key `(1, 0.95, 0.86)` @ 1.2, ambient `(0.62, 0.57, 0.50)` @ 0.62, linear tonemap |

The **scaling ladder** is deliberate: the base is built low (1.00 of the 1.5 budget) so the modules have
room to grow the emplacement toward the cap. A T4 must read as a built-up T1, not a different tower.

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
| `capture_tower.gd` / `.tscn` | Renders T1 and each branch taken to T4 from the game camera under **game lighting read out of `main.tscn`**, each shot drawing the hex outline and a 1.5-tall reference pole so the budget is visible in the plate. Also shoots an **aim sweep** — four real `TowerView`s trained to 0/90/180/270° through the real `set_aim_world_position` API. `BUILD_TAG`-versioned (`captures/`). |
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

## Status

- **Hexed Nail Gun — authored.** Base + all 7 module GLBs, derived maps, rendered icon, **13 guard
  tests**, and an opt-in aim (trains onto its target).
- **The other 10 towers** still render procedurally (`PlaceholderModels`). They are unchanged by design:
  `TowerView` falls back to the procedural stack, loudly, when a tower is not registered.
