# blockers/ — The Congregation's authored mobs

The **summoned blockers**: the robed cultists The Congregation stands on the path to body-block the
lane. Four models — one per upgrade branch — plus a spectral wraith token for the Revealed T4.

They replace a procedural token (`PlaceholderModels.get_blocker_mesh`) that had **two** distinct looks
and drew a riot shield on every branch, so the shield could not read as the Rigged tell it is.

**Entry point:** the same pipeline as the towers — `.ziva/skills/create-tower-asset/SKILL.md` — except
that a mob is a **unit, not a hex occupant**, so the hex fit is replaced by a height-only fit (§3).
The unit budget lives in `.ziva/skills/create-3d-asset/SKILL.md` §2. The concept + prompt record is
[`../concepts/blockers/README.md`](../concepts/blockers/README.md).

## What ships

```
assets/generated/models/blocker_congregation_<branch>.glb          # the mob (branch: shared/revealed/rigged/rite)
assets/generated/models/blocker_congregation_<branch>_normal.png   # derived from the albedo
assets/generated/models/blocker_congregation_<branch>_orm.png
assets/generated/blocker_ref_congregation_<branch>.png             # generation INPUT, not a runtime asset
```

The wraith ships **no asset of its own**: it reuses the Revealed blocker's mesh (see §4).

| File | Read by |
|---|---|
| `scripts/world/authored_blocker_models.gd` | `TowerView` (blocker + ghost tokens), the guard test |
| `scripts/world/tower_view.gd` | mounts one token per branch, one wraith per live ghost |

## 1. The registry contract

`AuthoredBlockerModels.BRANCHES` maps a branch to `{ glb, albedo, normal, orm }`. Keys are
[code]UpgradeNode.Branch[/code] values — **0 SHARED, 1 REVEALED, 2 RIGGED, 3 RITE** — and all four are
authored. `get_blocker(branch)` returns `{ mesh, material, height }`, cached per branch; `get_ghost()`
returns the wraith template.

**Adding a mob is one table row** — the loader, the material contract and the caches are shared.

## 2. Height-only normalization (the one thing that differs from a tower)

A tower is fitted into its hex with a **width cap**, because geometry past the apothem is inside a
neighbouring hex. A blocker must not be: several stand shoulder to shoulder on one path hex, and there
is no hex to fit. So the loader calls the *same* fitter with the width term disabled:

```gdscript
var fit: Dictionary = _AuthoredTileModels.fit_into_hex(parts, BLOCKER_HEIGHT, 0.0, 0.0)
```

`fit_radius = 0.0` means "no width cap", so the scale is set by `BLOCKER_HEIGHT` (0.55) alone and the
model is still **grounded at Y = 0 and centred on its own origin** — the same normalization code the
terrain tiles and the towers use, rather than a second definition of "grounded and centred" written
here. Measured, the four mobs land at exactly **0.550** tall with half-diagonals 0.166–0.187, so they
comfortably fit the ring the sim arranges them in.

## 3. No `yaw`

An enemy turns to face its travel; a blocker is **stationary**. The generator's Blender −Y front lands
on Godot +Z, which is the camera side, so yaw 0.0 already presents every mob's front to the player — the
branch tells (the picket's shield, the devotee's void sigil, the offering's apron and tally brands) are
what the player actually sees. The procedural token did the opposite and put its shield on −Z, away
from the camera.

## 4. The wraith

`get_ghost()` returns the **Revealed** blocker's mesh plus a translucent, `UNSHADED`, emissive violet
material, because that is precisely what the tower's own `martyrs_chorus` concept shows (translucent
hooded wraiths rising). `TowerView` **duplicates that material per token** — the alpha is animated as
each ghost fades, and a shared material would fade every ghost on the board together (guarded).

Each wraith drifts apart from its neighbours, rises ~0.1 as its timer runs down, swells slightly, and
fades from ~0.58 to ~0.16 alpha. `active_ghosts` is only populated while `martyrs_chorus` is owned, so
nothing special-cases the branch.

## 5. Mounting, and the fallback

`TowerView._sync_blocker_meshes()` asks the registry first and **falls back loudly** to the procedural
token (with its vertex-colour material) when a branch has no authored model — the same shape as the
tower's authored/procedural split. `_sync_ghost_meshes()` runs beside it.

Blocker materials are **shared per branch** and never tinted per instance (the same rule as tower
materials): per-instance colour is the branch ring's job, not the mob's.

## 6. The capture harness

```
graphics_generation/blockers/capture_blockers.tscn   # run live; writes to captures/, then quits
graphics_generation/blockers/captures/               # BUILD_TAG-versioned plates (gitignored)
```

It reads the lighting out of `scenes/main.tscn` (never hand-tuned), draws the hex outline and a
1.5-tall reference pole, and shoots three plates:

| Plate | What it answers |
|---|---|
| `blockers_branches` | the four branch mobs side by side at true scale, with +X/+Y/+Z axes drawn beside the first — **is the facing right, and are the branch reads distinct?** |
| `blockers_closeup` | the same row tight, to judge the surface detail that ships |
| `blockers_in_context` | **real `TowerView`s on real `TowerInstance`s**, with their blockers stood on a real hex and a wraith over the lane — the arrangement the game produces, not a mock-up |

Measured on `blocker_v1` (boot line + plate):

| | |
|---|---|
| Heights | all four exactly **0.550** (budget 0.35–0.70) |
| Half-diagonals | 0.166 (shared) / 0.176 (revealed) / 0.187 (rigged) / 0.166 (rite) |
| Triangles | 39,978–40,000 each |
| Source proportions | every mob arrives ~1.05–1.12 units tall, i.e. one target height fits all four |

## 7. The guard test

`tests/test_authored_blocker_models.gd` (7 tests): every branch loads, each token is grounded and
inside the unit budget, the triangle budget holds, the albedo + normal + ORM stack is wired (read
**through the registry**, so a retired model take cannot stay green), the wraith is translucent and
unshaded, the procedural fallback still exists for all four branches, and end to end the view draws the
**authored** mob and gives each live ghost its **own** material.

## 8. Bump `BUILD_TAG` on every rebuild

`captures/` is cached by path, so a reused `BUILD_TAG` shows the previous shot. Same rule as the tower
harness.
