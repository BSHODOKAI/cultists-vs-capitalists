---
name: create-biome-tile
description: Use when authoring or replacing a TERRAIN / TILESET tile in cultists-vs-capitalists — a skyscraper obstacle, a district block, a street lot, or the road — from the biome concept art, using Ziva's AI image-to-3D generator. Covers the whole proven pipeline: concept image → clean single-subject reference → textured GLB → derived normal/ORM → load-time normalization into the hex → mounting in TerrainView with a loud fallback → capture-harness verification. Far faster and higher-fidelity than hand-modelling a tile in Blender.
---

# Authoring a biome (tileset) tile

Replaces the **placeholder** procedural terrain (`scripts/world/biome_tile_models.gd`) with a real
authored asset, one tile at a time, from the concept art in `graphics_generation/concepts/biomes/`.

The worked example — read it before starting — is **`skyscraper_monolith`**:
`graphics_generation/biome_tiles/README.md` (prompts, measurements, the traps).
The general per-asset skill is `create-3d-asset`; its §2 budgets and §4.3 texture rules still apply.

**Why this beats hand-modelling a tile:** a tile needs believable surface detail at a small scale,
and image-to-3D bakes that from the concept render in one call. Blender remains the right tool for
the Sanctum-class compound, and for *fixing* an upstream artifact (unwrapping, decimating).

---

## 1. The pipeline

```mermaid
flowchart LR
    A["Concept art<br/>concepts/biomes/&lt;biome&gt;/&lt;tile&gt;.png"] --> B["Clean single-subject<br/>reference (generate_image)"]
    B --> C["generate_3d_model<br/>→ textured .glb"]
    C --> D["Derive normal + ORM<br/>(sources/derive_tile_maps.gd)"]
    D --> E["Register the tile<br/>(AuthoredTileModels.TILES)"]
    E --> F["TerrainView mounts it<br/>on a procedural foundation"]
    F --> G["Verify: capture_tile.tscn<br/>+ guard test"]
```

## 2. Budgets — read them from code, never from memory

| Rule | Value |
|---|---|
| Footprint | **1 hex.** Keep geometry inside the **0.866** apothem (`HexMath.HEX_SIZE = 1.0` is centre-to-corner) or it steals buildable ground from its neighbours. |
| Height | Skyscrapers/districts are **terrain**, so `HexMath.TOWER_MAX_HEIGHT = 1.5` does **not** bind them. The placeholder monolith reads ~**2.25** — match the thing you replace. A base/tile must stay LOW (the guard test asserts it). |
| Grounded | The model's bottom sits at **Y = 0**; the normalization puts it there regardless. |
| Facing | The camera never orbits (yaw 45, pitch 35). `yaw = PI * 0.25` presents a Blender **−Y front** to it. |
| Material | Metallic **stays 0** — `main.tscn` has no reflection source, so metal renders black. |

## 3. Step 1 — the clean single-subject reference

**A concept image is a whole SCENE** (a hex plinth, neighbours, ground). Fed straight to the 3D
generator, the plinth and scenery become part of the model. Generate a clean intermediate first:

```
generate_image: kind "sprite", finish "smooth", 512x512,
  reference_images: ["<the concept>"]
```

Prompt template — keep every clause; each one fixes a real failure:

> Convert this concept into a clean, sharp image-to-3D reference of ONE `<subject>`. Keep
> `<the design, named precisely>`. Remove completely: the hexagonal display base and plinth, the
> ground, all neighbouring buildings, the street, and every other piece of city scenery. Show ONLY
> `<the subject>`, whole, fully visible, vertically centred on a plain flat neutral mid-grey
> background with a small margin. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with
> no warm golden cast, no coloured rim light, no coloured bounce and no dramatic shadows, so the
> subject's own colours read true, `<its actual colours>`. Maximum sharpness: crisp hard edges, clean
> readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly
> softness. No text, no UI, no characters.

- **"Remove the plinth"** — else the hexagon ships inside your tile.
- **"flat/even/neutral light"** — image-to-3D bakes the *reference render's* lighting into the
  albedo. A dramatic warm key makes a permanently gold building. (Take 1 of the monolith shipped
  gold for exactly this reason.)
- **"no bloom / maximum sharpness"** — the bake inherits the reference's softness.
- Read the subject's colours **off the concept**, do not guess. A concept's overall warmth may come
  from the surrounding city while the subject itself is cool.

## 4. Step 2 — the model

### FIRST, force the reference through the importer

**`generate_3d_model` cannot read a reference PNG that Godot has not imported yet, and it fails by
TIMING OUT: silently, after minutes, with nothing written and no error.** It is indistinguishable
from a service outage — a whole kit was lost to seven attempts of it. The tell is a **missing
`.import`** beside the PNG, and `Can't find file … during file reimport` in the editor log.

`generate_image` writes the PNG but the editor writes the `.import` later. Force one import pass and
confirm every reference loads (an `execute_script` that `load()`s them is enough — the editor replies
*"made sure the editor imported …"*). Only then generate.

```
generate_3d_model: name "tile_<tile_id>", image "<the reference>"
```

Requires the **3D Model Generator set to AI (cloud)**. With it set to Blender (local) the tool is
absent — and **a chat's tool surface is fixed when the chat begins**, so switching needs a NEW CHAT.
A 2-4 minute generation; expect ~40k tris and a 4096x4096 baked albedo. **Downscale the albedo to
2048² before shipping** — the shipped standard since 2026-12 (`graphics_generation/README.md`
rule 8): LANCZOS in place, clear the `.ctex` + `.md5`, let the editor re-import.

A second failure mode: the tool reports *"could not download or save it (TimeoutError)"* — billed,
but no file. Re-run that tile. (Do **not** re-run a tile just because its texture looks missing:
the texture can flush a minute *after* the GLB.)

## 5. Step 3 — surface maps and import

```
derive_tile_maps.gd: set `src` / `out_normal` / `out_orm`, then run() via execute_script
```

Derives the normal and ORM **from the albedo itself** (never a separate height source, or the two
disagree) at 2048. Keep NORMAL_STRENGTH moderate (~1.4) and **roughness HIGH** (~0.66-0.94): with no
reflection source a low-roughness surface renders near-black.

Then set the `.import` for the **albedo and normal** to BC7 — `compress/high_quality=true`,
`compress/lossy_quality=1.0` — and the normal to `compress/normal_map=1`.

## 6. Step 4 — register the tile

ONE entry in `scripts/world/authored_tile_models.gd`. The GLB **and its three textures** live in the
same entry, so a re-taken model cannot leave a stale side file pointing at the previous take:

```gdscript
"<archetype_id>": {
    "glb": "res://assets/generated/models/tile_<id>.glb",
    "albedo": "..._texture_20250901.png",
    "normal": "..._normal.png",
    "orm": "..._orm.png",
    "target_height": 2.25,     # the height of the placeholder it replaces
    "yaw": PI * 0.25,          # present a Blender -Y front to the fixed camera
    "foundation": "block_foundation",   # procedural GROUND drawn under it ("" = none)
    "flat_normals": true,      # SURFACES only: force up-normals (see §7a)
    "albedo_tint": Color(0.60, 0.62, 0.66),   # optional value trim (see §7a)
},
```

`target_height` alone is wrong for a **ground** tile: a roadway model is ~4:1 wide-for-its-height, so
"scale to 0.2 tall" throws a 2.7-unit slab across three hexes. The width cap
(`AuthoredTileModels.FIT_RADIUS`, the model's XZ bounding **circle**, so rotation cannot defeat it)
takes over for a flat model — the boot line says `WIDTH-CAPPED`. If a **tall** ground model instead
shrinks into the middle of its hex, the height term is binding: raise `target_height` until the cap
takes over.

The archetype id must be the string `TerrainView.get_hex_tile_archetype()` returns:
`skyscraper_*` for BLOCKED hexes, `*_district` for buildable ones, `street_lot_*`, `road_tile`.

**Nothing else changes.** `AuthoredTileModels` normalizes the model at load time (uniform scale to
`target_height`, recentre on the hex, ground at Y = 0) and **bakes the transform into the vertices**,
so it drops into the existing MultiMesh bucket path. A missing GLB returns `{}` and terrain keeps
drawing the procedural tile, loudly.

## 7. Step 5 — the foundation (a tile is a building; the ground is separate)

The authored model is the *content*; the hex's **ground** still comes from a procedural
`BiomeTileModels` archetype, or the hex is a hole. Three shipped:

- `block_foundation` — a plinth + paved plaza + kerb + planters under a BLOCKED landmark, drawn with
  the triplanar `uc_plaza_paving` material (a textured base needs **light tints**: see the trap below).
- `street_foundation` — the ground-only street slab for a buildable (district) or tower-occupied
  (lot) hex. It **must keep the untextured chunk material** so it keeps the build-zone tint that
  tells the player the ground is buildable.

Name the one you want in the entry's `"foundation"`.

**THE TRAP THAT COSTS A PASS: vertex colours under a TEXTURED material are TINTS multiplied INTO
the texture and must sit near WHITE.** The procedural street palette is a final albedo (~0.13
linear asphalt) because it multiplies nothing; multiplied into a dark paving texture (~0.10 linear)
it lands **near-BLACK**. The road tile shows the pattern: it tints its asphalt texture with LIGHT
colours. If an authored tile's ground renders black, this is why.

### 7a. A SURFACE tile ships INVERTED up-normals — check it, do not assume

The flat image-to-3D ground models (road, lots) come back with their **up-facing normals pointing
DOWN**, so the pad renders near-BLACK while its small props (benches, a lamp post) shade correctly.
One line fixes it: `"flat_normals": true`, which forces every normal to `Vector3.UP`. The relief is
not lost — it comes from the **derived normal map**, applied on top of the geometric normal.

Because a `flat_normals` tile is fully lit *by construction*, a surface whose concept is **dark wet
asphalt** then bounces pale and out-shines the buildings. `"albedo_tint"` trims it back to its own
value (`Color(0.60, 0.62, 0.66)` for wet asphalt).

**How to find it, when a tile renders dark.** Test these in order and do not stop at a plausible
one — colour, shadowing and culling were all wrong answers here:

1. **Measure the albedo's mean luminance.** A tile's albedo being *brighter* than a working tile's
   rules out "the colour is too dark" in one line.
2. **Turn shadows off** and re-capture. Unchanged pixels rule out coplanar self-shadowing.
3. **Try `cull_mode = CULL_DISABLED`.** Byte-identical pixels rule out inverted winding.
4. **The probe that actually found it:** render the tile **alone, no foundation**, first with its own
   material and then with a **plain uniform 0.8 grey** one. If the plain material is *also* dark
   (~0.22 where a lit horizontal surface should read ~0.6) the shading is wrong, not the texture —
   and if props in the same image shade correctly while the pad does not, it is the normals.

`capture_tile.gd` ships that probe behind `RUN_PROBES`.

## 8. Step 6 — verify (never skip)

```
capture_tile.tscn / capture_tile.gd   # tile + 6 district neighbours, game light, mean RGB / R-B
```

It reads lighting **out of `main.tscn`** (never hand-tuned — a hand-tuned key once made a whole
asset pass read amber) and renders on black so the stats measure model pixels. Bump `BUILD_TAG` on
every rebuild; `view_image` caches by path.

Then: `run_scene` the real game, and extend `tests/test_biome_authored_tiles.gd` — it asserts the
entry loads, the mesh fits the hex and is grounded, the triangle budget, the surface stack, and the
unauthored-fallback contract. **Read assets through the registry, never hardcoded paths**: a
hardcoded path stays green against a retired model take.

## 9. Traps, collected

0. **A fresh reference has no `.import`, and the 3D call then times out silently.** See §4 — this is
   the first thing to check whenever `generate_3d_model` "is down".
1. **Judge the RENDER, not the albedo, and not the concept's overall tone.** A concept is a rendered
   *scene* (its warmth is often the surrounding city) and an albedo has *no lighting*. Compare a
   capture under the game's light against the concept.
2. **A SURFACE's up-normals may be inverted** — §7a. Do not chase colour, shadows or culling first;
   measure them out, then probe alone with a plain material.
3. **A flat model must be sized by its FOOTPRINT, not its height** — `FIT_RADIUS`, §6.
4. **Resolution is usually NOT the lever.** Measure texel density first (`sqrt(uv_area * tex_size^2
   / world_area)`). A shipped tile measured **2,368 texels/world-unit against 164 px/unit** at the
   closest zoom — 14x over-sampled. Raising it costs memory and changes nothing.
5. **A uniform unwrap may already be fine.** p95/p5 texel density of 1.2x is uniform (a stretched one
   is >6x). Measure before proposing a Blender re-unwrap, and re-baking a good texture is risk for
   no gain.
6. **A hand-written `.import` may never be completed** (no `[remap]` written), so `load()` fails and
   the material silently falls back. `touch` the PNG to force a rescan.
7. **Don't darken a model to match the tiles, or restyle tiles to suit a model.** Match the concept.
8. **The first run after a reimport can fail**; run it again.
9. **Guard tests: read assets THROUGH the registry**, never a hardcoded path — a hardcoded path stays
   green against a retired model take. And test hex containment on the **actual vertices**: a
   rotated model's AABB corner is usually empty space, and the diagonal rule rejects tiles that fit.
10. **Bump `BUILD_TAG`** on every capture — `view_image` caches by path.

## 10. Provenance — a hard rule

**Record the prompt, the tool args and the output path next to the asset, in the same change**
(`graphics_generation/biomes/<biome>.md` or the tile's README). The original concept prompts for
this project were lost; `concepts/README.md` had to be reconstructed. Do not repeat that.
