# graphics_generation — authored 3D assets

The project's 3D asset pipeline. This was born as a "visual spike" for one asset and is now the
real pipeline: it has shipped the **Sanctum**, the **Urban Center terrain kit**, and — starting with
the Hexed Nail Gun — the **authored cult towers**.

**Entry point for generating a new asset: the `create-3d-asset` skill**
(`.ziva/skills/create-3d-asset/SKILL.md`). It carries the pipeline, the per-asset scale and
height budgets, the cult's visual vocabulary, and the traps — each of which cost real hours to
learn. Read it before starting.

Two vetted specialisations of it: **`create-biome-tile`** (terrain) and **`create-tower-asset`**
(towers).

## What is here

```
graphics_generation/
├── concepts/            # THE FIDELITY TARGET (README has the brief). .gdignore — never imported.
├── sanctum/             # the shipped Sanctum asset + the Blender pipeline that first built it
│   ├── BUILD.md         # how to build, verify and judge it; the traps
│   ├── RESULTS.md       # the revision record: what was wrong, what fixed it
│   ├── PLAN.md          # the original plan
│   ├── assets/          # sanctum_compound.glb (SHIPPED, retired from the game) + texture tiles
│   ├── sources/         # build_sanctum_compound.py (the source of truth), derive_maps.gd
│   │                    # (+ sanctum_compound.blend, which the script saves: untracked build output)
│   └── capture_*.gd/.tscn, lighting_ab.*   # verification harnesses
├── biome_tiles/         # the Urban Center terrain kit (image-to-3D); README + capture_tile harness
├── towers/              # the authored cult towers (image-to-3D); README + capture_tower,
│   │                    # render_icons, and sources/derive_tower_maps.gd
│   └── captures/        # BUILD_TAG-versioned plates
└── blockers/            # The Congregation's summoned mobs (image-to-3D); README + capture_blockers
    └── captures/        # BUILD_TAG-versioned plates
```

## What ships, and what only looks like it ships

Loaded at runtime — **do not delete, do not move without updating the reader**:

| File | Read by |
|---|---|
| `assets/generated/models/sanctum_skyscraper_v2.glb` | `scripts/world/path_view.gd` (`SANCTUM_GLB_PATH`) — the Sanctum that ships |
| `assets/generated/models/tower_<id>.glb` + `tower_<id>_<node_id>.glb` | `scripts/world/authored_tower_models.gd` (registry) → `tower_view.gd` — the authored cult towers |
| `assets/generated/models/blocker_congregation_<branch>.glb` | `scripts/world/authored_blocker_models.gd` (registry) → `tower_view.gd` — The Congregation's summoned mobs, one per branch |
| `assets/generated/icons/tower_<id>.png` | `scripts/ui/placeholder_icons.gd` — the build-palette icon |
| `assets/generated/tower_ref_*` / `tower_mod_ref_*` | `generate_3d_model` only — generation INPUTS, not runtime assets |
| `assets/generated/blocker_ref_congregation_*` | `generate_3d_model` only — generation INPUTS, not runtime assets |
| `sanctum/assets/spike_cult_seal.res` | `scripts/world/tower_view.gd` |
| `sanctum/assets/spike_iron_board.res` | `scripts/world/enemy_mover_view.gd` |

`sanctum/assets/sanctum_compound.glb` is **not** loaded by the game any more — the base is the
single-hex AI-built skyscraper above — but it is still deliberately shipped: `tests/test_sanctum_glb.gd`
guards it and `.github/workflows/release.yml` fails the release if it is missing from the PCK. It is the
retained Blender-pipeline record; see [`sanctum/BUILD.md`](sanctum/BUILD.md).

`sanctum/assets/avenue.gdshader` was **removed (2026-12)**: nothing had read it since the road stopped
running through an unshaded shader. The roadway is now built as shaded geometry by
`scripts/world/road_tile_models.gd`.

The `spike_*` files date from the original spike and are named like leftovers, but two of them
are **load-bearing runtime textures**. Grep before deleting anything here.

Everything else in `sanctum/assets/` is either an input to the Blender build
(`tex_*`, `mr_*`, `hgt_*`, `decal_*`) or a **generated artifact** — Godot's glTF importer
extracts the GLB's embedded textures into `sanctum_compound_tex_*` / `_mr_*` PNGs and the
imported scene references those. Never hand-edit them; they regenerate on import.

## Rules of the road

1. **`HexMath.TOWER_MAX_HEIGHT = 1.5`, measured from z = 0 upward. Depth below is free.**
2. **Read the budget from code, never from a doc** — this one included.
3. **The camera never orbits.** Fixed yaw 45°, pitch 35°. Only the +X/+Z face is ever visible.
4. **Verify the artifact that ships**, not the scene that produced it.
5. **Bump `BUILD_TAG` on every rebuild** — captures are cached by path.
6. **The first run after clearing the import cache always fails.** Run it again.
7. **Record the generation prompt** next to any image you generate. See `concepts/README.md`
   for why this is now a hard rule.
8. **The albedo ships at 2048², downscaled from the generator's 4096 bake** (LANCZOS, in place,
   with the `.ctex` + `.md5` cleared so the editor re-imports — `ROADMAP.md` §4, done 2026-12).
   The 4096 bake still rides inside the GLB. The texel math: models are cube-projected at ~0.55
   world units per texture tile and the closest zoom is ~93 px/unit, so 2048 is ~40x oversampled —
   measured indistinguishable from 4096 on capture plates (`tower_v18`/`v19`; pixel diffs at or
   below run noise). Downscale BEFORE registering a new asset.

## History

The folder was `initial_visual_spike/` and held four model iterations (`cult_sanctum`,
`sanctum_subway`, `sanctum_massing`, `sanctum_compound`), ~2250 versioned capture PNGs, and
their `.blend` sources. It was consolidated to `sanctum/` with the three superseded models, all
captures, and the orphaned files removed; the concepts moved up to `concepts/`. What is left is
the pipeline, the harnesses, the record, and the one asset that ships.