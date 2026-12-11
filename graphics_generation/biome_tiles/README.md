# Biome tiles — authored 3D from the district concept art

The **whole Urban Center kit**: all 12 terrain archetypes are authored GLBs built from the biome
concept art in [`../concepts/biomes/urban_center/`](../concepts/biomes/README.md) via Ziva's
**AI image-to-3D** generator (`generate_3d_model`), replacing the placeholder procedural tiles.

The biome README is explicit that the shipped procedural models are **placeholder** and the concepts
are the target **at their own value** — do not darken a model to suit the tiles, or vice versa.

| | |
|---|---|
| Registry | [`scripts/world/authored_tile_models.gd`](../../scripts/world/authored_tile_models.gd) — `TILES` |
| Mounted by | [`scripts/world/terrain_view.gd`](../../scripts/world/terrain_view.gd) — authored model + a procedural **foundation** for ground |
| Ground meshes | [`scripts/world/biome_tile_models.gd`](../../scripts/world/biome_tile_models.gd) — `block_foundation`, `street_foundation`, `road_tile` |
| Guard test | [`tests/test_biome_authored_tiles.gd`](../../tests/test_biome_authored_tiles.gd) — registry-driven, 6 tests |
| Capture harness | `capture_tile.{gd,tscn}` — the whole kit in one hex block, under the game's real light |

Generator: Ziva's **AI (cloud)** image-to-3D. This required switching **Settings → Pro Features →
3D Model Generator** off **Blender (local)** (that mode removes the AI tools entirely) **and
starting a new chat** — a chat's tool surface is fixed when the chat begins.

## The kit

| Archetype | Model | Height | Foundation |
|---|---|---|---|
| `skyscraper_monolith` | `tile_skyscraper_monolith_v2` | 2.25 | `block_foundation` |
| `skyscraper_stepped` | `tile_skyscraper_stepped` | 2.05 | `block_foundation` |
| `skyscraper_twin_spire` | `tile_skyscraper_twin_spire` | 2.35 | `block_foundation` |
| `skyscraper_helipad` | `tile_skyscraper_helipad` | 1.95 | `block_foundation` |
| `commercial_district` | `tile_commercial_district` | 0.90 | `street_foundation` |
| `industrial_district` | `tile_industrial_district` | **0.30** (width-capped) | `street_foundation` |
| `residential_district` | `tile_residential_district` | 0.98 | `street_foundation` |
| `plaza_district` | `tile_plaza_district` | 0.85 | `street_foundation` |
| `street_lot_crosswalk` | `tile_street_lot_crosswalk` | **0.20** (width-capped) | `street_foundation` |
| `street_lot_plaza` | `tile_street_lot_plaza` | **0.80** (width-capped) | `street_foundation` |
| `street_lot_utility` | `tile_street_lot_utility` | **0.15** (width-capped) | `street_foundation` |
| ~~`road_tile`~~ | *(retired — see "The roadway" below)* | — | — |

> **The roadway is neither authored nor a slab any more (2026-12).** The old `road_tile` GLB was a
> narrow Z-aligned band whose baked cyan lane markings were the loudest thing on the board — and path
> hexes are never rotated, so its band never followed the road. The procedural `road_tile`
> (`BiomeTileModels._build_road_tile`) is now the **pavement** a path hex is floored with, sitting at
> the districts' ground value; the **carriageway** is laid over it per hex by
> `PathView` + `RoadTileModels`, shaped by the hex's own road edges (straight / bend / terminus apron
> / open junction) with **3 deterministic surface variants**. `AuthoredTileModels.TILES` no longer
> contains `road_tile`, and the other **11** archetypes remain authored.

Every model is ~38–40k triangles, one textured surface, 4096² baked albedo, plus a derived 2048
normal + ORM. #### A tile is a BUILDING plus GROUND

`AuthoredTileModels` normalizes the model into the hex at load time (uniform scale, recentre,
ground at Y = 0) and **bakes the transform into the vertices**, so it drops into the existing
MultiMesh bucket path. The model supplies the **content**; the hex's **ground** is still drawn from
a procedural `BiomeTileModels` archetype named in the entry's `"foundation"`.

- `block_foundation` — the constructed plaza base under a BLOCKED landmark (plinth, paved surface,
  band, kerb, three rim planters), drawn with the triplanar `uc_plaza_paving` texture.
- `street_foundation` — ground-only street slab for a buildable (district) or tower-occupied (lot)
  hex. **Deliberately keeps `_chunk_material`** so it keeps the build-zone tint that marks buildable
  ground.
- `road_tile` — the GROUND of a path hex: the pavement (sidewalk) the carriageway is cut into. The
  carriageway itself is not a tile — `PathView`/`RoadTileModels` lays it per hex, shaped by that hex's
  road edges (straight, bend, terminus, junction), so it can follow the road at all.

## Provenance (prompts recorded — `create-3d-asset` skill §7)

The generator wants **one subject on a plain background**, but a concept shows a whole hexagonal
display tile with neighbouring city — so, exactly as the Rogue Entity did
([`../rogue_entity/README.md`](../rogue_entity/README.md)), a **clean single-subject intermediate**
was generated first and fed to `generate_3d_model`.

### Step 1 — the reference (`generate_image`, `kind "sprite"`, `finish "smooth"`, 512x512)

The recurring template, verbatim, with the per-tile subject dropped into `‹…›`:

> Convert this concept into a clean, sharp image-to-3D reference of ONE ‹SUBJECT›. Keep ‹the design,
> named precisely›. Remove completely: the hexagonal display base and plinth, the ground, all
> neighbouring buildings, the street, and every other piece of city scenery. Show ONLY ‹SUBJECT›,
> whole, fully visible, vertically centred on a plain flat neutral mid-grey background with a small
> margin. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with no warm golden cast, no
> coloured rim light, no coloured bounce and no dramatic shadows, so the subject's own colours read
> true, ‹its actual colours›. Maximum sharpness: crisp hard edges, clean readable geometry, high
> micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no
> UI, no characters.

| Tile | Subject clause |
|---|---|
| `skyscraper_stepped` | `one building` — stepped glass-and-steel skyscraper: a tiered tower of stacked setback volumes in dark glass and pale steel, glowing window bands, rooftop plant and antennas, and a vertical LED light strip up one corner |
| `skyscraper_twin_spire` | `one building` — twin-spire skyscraper: two slender dark glass towers rising from one shared podium base, glowing window columns, antenna tips with red aircraft warning lights, and a small paved plaza with planters at the base |
| `skyscraper_helipad` | `one building` — helipad skyscraper: a dark glass curtain-wall tower with an outrigger rooftop landing pad marked with a painted circle and landing mark, blue-white perimeter lights, a beacon on a mast, and a lit podium below |
| `commercial_district` | `one group of buildings` — the commercial block: glazed storefronts and mid-rise commercial buildings with bright neon signage and holographic advertising, an awning, and a few planters with bare street trees. *Remove the paved forecourt too; show only the buildings.* |
| `industrial_district` | `one group of buildings` — the industrial block: low corrugated warehouses and loading bays with roller doors, stacked shipping containers, chain-link security fencing, warm sodium work-lamps, and a parked flatbed truck |
| `residential_district` | `one group of buildings` — the residential block: stacked tenement apartments with balconies and fire escapes, laundry lines, satellite dishes and air-conditioning boxes, warm lit windows, and a small ground-floor shop with a glowing sign |
| `plaza_district` | `one small group of plaza furniture` — benches, planters, a dry stone fountain, a tall advertising totem carrying a glowing holographic billboard, and a few low steps. *Remove the open paving.* |
| ~~`road_tile`~~ | *retired 2026-12, model and reference deleted* — the recorded prompt was `one stretch of roadway ONLY` (wet dark asphalt, glowing cyan-white lane markings, a painted bus lane, two round cast-iron manhole covers, raised concrete kerbs). The roadway is no longer an authored tile at all: see "The roadway" above. |
| `street_lot_utility` | `one cleared street-level utility lot` — the flat paved lot surface with exposed utility covers and ducting, the grey transformer box, the wooden cable spools, and the orange safety barriers |

Two lots have **no concept art**, so their references were drawn from the procedural builders'
identities, with the prompt written instead of a `reference_images` entry (the tool reports this, so
do not claim they match a concept):
`street_lot_crosswalk` — a flat square of dark wet road asphalt with two zebra crosswalk stripe sets
across opposite edges, a round cast-iron manhole cover at the centre, six short grey steel bollards
around the rim; `street_lot_plaza` — a flat cleared lot of pale grey stone paving with a low raised
paving ring, dark storm grates at two opposite edges, two steel-edged benches, and a tall slim grey
street lamp at one corner.

### Step 2 — the model (`generate_3d_model`, `name "tile_<id>"`)

One call per tile, `image:` the reference above → `res://assets/generated/models/tile_<id>.glb`,
~38-40k triangles, one textured surface, a 4096² baked albedo **downscaled to 2048² for shipping**
(2026-12 — `graphics_generation/README.md` rule 8).

### Step 3 — the derived maps

`sources/derive_tile_maps.gd` is a **batch** tool: fill `jobs` with
`[albedo, out_normal, out_orm]` triples and call `run_all()`. The shipped `work_size` is **512** (~1 s per
tile), down from 2048 — the towers came down with it, and the job list can be read straight out of
`AuthoredTileModels.TILES`, so there is no second list to keep.

512 is chosen by texel density: tiles are cube-projected at `UV_TILE` 0.55 (world units per texture tile),
so 512 still spans ~930 texels per world unit ≈ **10 texels per screen pixel** at the closest zoom (ortho
size 7 ≈ 93 px per unit). 2048 was 16x the pixels of the shipped map for detail no zoom can resolve, and
the reduction is most of a **74 MB** cut in tracked source PNGs across the kit and the towers. The albedo
now ships at **2048²** (downscaled in place, 2026-12); the full 4096² bake still rides inside each GLB,
which is the recovery copy — raising a tile back up stays a single re-derivation.

**A re-derivation in place is the trap:** a PNG's content changing does **not** change its `.import` (the
imported name hashes path + params, not pixels), so the editor can keep serving the previous `.ctex` and
`load()` keeps reporting the old size. Delete that `.ctex` and its `.md5`, leave the `.import` — the
re-import then keeps the shipped lossless params instead of falling back to the importer's defaults.

The normal is derived from the albedo **itself** (never a separate height source) so the two cannot
disagree. `NORMAL_STRENGTH` stays low (1.4) and roughness **high** (~0.66-0.94): with no reflection
source a low-roughness surface renders near-BLACK, not glossy. Metallic stays 0.

## THE TRAP THAT COST SEVEN CALLS: import the reference FIRST

**`generate_3d_model` cannot read a reference PNG that Godot has not imported yet, and it fails by
TIMING OUT — silently, after several minutes, with nothing written.**

A `generate_image` call writes the PNG, but its `.import` sidecar is written later by the editor's
scan. Firing `generate_3d_model` at it immediately (especially in the same turn) meant every attempt
returned `The operation timed out.`, with no file, no error, and no hint. It looks exactly like a
service outage; it is not. The tell is in the editor log: *"Can't find file … during file reimport"*
and a missing `.import` beside the PNG.

**Do this:** after generating a reference, force one import pass and confirm the textures load
(`execute_script` loading each reference is enough — the editor reports *"made sure the editor
imported …"*). Only then call `generate_3d_model`. Once the references were imported, every
generation succeeded first time.

A second, unrelated failure mode: the tool can report *"could not download or save it
(TimeoutError)"* — it was billed but no file landed. Re-run that one tile.

## THE TRAP THAT COST A WRONG DIAGNOSIS: flat models ship INVERTED UP-NORMALS

The four **ground** tiles (road + three lots) rendered as **near-BLACK plates** while the eight
building tiles looked right. Five theories were tested and killed before the real one:

| Theory | Test | Result |
|---|---|---|
| The albedo is too dark | measured mean luminance of every albedo | **No** — the road's (0.417) is *brighter* than the monolith's (0.309) |
| Coplanar self-shadowing on the foundation | re-rendered the whole kit with shadows **off** | **No** — identical pixels |
| Inverted triangle winding | `cull_mode = CULL_DISABLED` | **No** — byte-identical pixels, so nothing was back-facing |
| Missing/duplicated normals, bad UVs | dumped normals, tangents, UV range, Y range per mesh | **No** — all present, UVs span 0..1, grounded at Y=0 |
| A blue-dominant / wrong-coloured bake | — | **No** — R/B is 1.19 for every tile |

**What found it** was the probe in `capture_tile.gd` (`RUN_PROBES`): render the tile **alone, no
foundation**, with its own material, and again with a **plain uniform 0.8 grey material**. The plain
material still measured **0.225** where a lit horizontal surface should read ~0.6 — so the shading,
not the texture, was wrong. In the same image the benches and the lamp post shaded *correctly* while
the pad stayed dark. That is the signature: **the models' up-facing normals point DOWN.**

The fix is one line, and it is measured: forcing every normal to `Vector3.UP` for a ground tile
takes the plain-material probe from **0.225 → 0.621** and each tile's own render up 2.4–3.4x:

| Tile | own material, before | after |
|---|---|---|
| `road_tile` | 0.099 | **0.350** |
| `street_lot_crosswalk` | 0.095 | **0.324** |
| `street_lot_plaza` | 0.148 | **0.411** |
| `street_lot_utility` | 0.191 | **0.453** |

Set `"flat_normals": true` on any tile whose model is a **surface** rather than an object. The
relief detail is not lost: it comes from the **derived normal map**, applied on top of the geometric
normal.

### …and the value trim that follows from it

A `flat_normals` tile is fully lit *by construction*, so a surface whose concept is **dark wet
asphalt** bounces pale and out-shines the buildings. `"albedo_tint"` trims it back to its own value
without touching any other tile: `street_lot_crosswalk` carries `Color(0.74, 0.76, 0.80)`.

## The width cap: a flat tile is sized by its FOOTPRINT

`target_height` alone is wrong for ground tiles. A roadway model is ~4:1 wide-for-its-height, so
"scale to 0.20 tall" meant **scale x1.36**, which throws a 2.7-unit slab across three hexes.
`AuthoredTileModels.FIT_RADIUS` (0.823 = the 0.866 apothem * 0.95) caps the model's **XZ bounding
circle**, so it cannot rotate a corner out past the cap. A tower is unaffected — its height term is
the smaller of the two — and the boot line says `WIDTH-CAPPED` when the cap bound instead.

`street_lot_plaza` needed the *opposite* nudge: its lamp post makes it tall for its width, so a low
target let the height term bind and shrank the whole pad into the middle of the hex. Raising its
target to 0.90 lets the width cap take over and the pad fills its hex (the lamp lands ~0.8).

## The guard test is REGISTRY-DRIVEN

`tests/test_biome_authored_tiles.gd` iterates `AuthoredTileModels.TILES`, so a newly registered tile
is covered the moment it is added and a **retired model take cannot stay green**. It reads every
asset **through the registry**, never a hardcoded path.

One test had to be corrected: containment in a hex is **two flat half-planes**
(`|x| <= 0.866` and `0.5|x| + 0.866|z| <= 0.866`), measured on the **actual vertices**. The original
diagonal-corner rule is a conservative envelope — the AABB corner of a rotated model is usually empty
space, and it wrongly rejected an elongated tile that fits with room to spare.

## Capture harness

`capture_tile.tscn` lays **every registered tile** on its own declared foundation in one hex block
and captures a whole-kit overview plus a close shot per tile, under lighting **read out of
`main.tscn`** (warm key 1.2 + warm ambient 0.62, linear tonemap) — never hand-tuned, because a
hand-tuned key once made a whole asset pass read amber. `RUN_PROBES` adds the alone-on-black probes
described above.

Bump `BUILD_TAG` on every rebuild: `view_image` caches by path, so a reused name shows the old shot.

## Budgets (read from code, never from a doc — `create-3d-asset` skill §2)

| Rule | Value |
|---|---|
| Footprint | 1 hex: inside the **0.866** apothem. `HexMath.HEX_SIZE = 1.0` is centre-to-corner. |
| Height | Terrain is **not** bound by `HexMath.TOWER_MAX_HEIGHT = 1.5` (that caps player towers); the guard caps tiles at 2.60. The tallest landmark here is 2.35. |
| Grounded | Model bottom at **Y = 0** (the foundation's top is Y = 0). |
| Facing | Camera never orbits (fixed yaw 45°, pitch 35°). `yaw = PI * 0.25` presents a Blender **−Y front**. |
| Material | Metallic **≤ 0.10** — `main.tscn` has no reflection source, so metal renders black. |

## The ground under every tile

Every archetype draws its ground from a `BiomeTileModels` foundation, and all three of them are
TEXTURED — a first pass left districts and street lots on the untextured `_chunk_material`, which
showed up in game as a flat grey hex ringing each block (only the skyscraper bases had paving):

| Foundation | Used by | Painted with |
|---|---|---|
| `block_foundation` | BLOCKED landmarks | triplanar `uc_plaza_paving`, **street-value tints** (see note) |
| `street_foundation` | districts and street lots | the same paving, but **street-value** tints |
| `road_tile` | the path hex GROUND (the sidewalk) | the same paving, **street-value** tints |

**The two paved foundations must sit at the SAME value (2026-12).** `block_foundation` used to carry
**near-white** tints so the paving read "at its own value" — which made every BLOCKED (skyscraper)
hex roughly **twice** as bright as a district hex, so the board read as though the light were
confined to the skyscraper tiles. The user's report: *"the skyscrapers have much more well lit hexes,
the lighting should be organic and not limited to the hexes."* `block_foundation`'s tints are now at
the street foundation's value, and what distinguishes a plaza is its **kerb band, paving band and rim
planters** — *shape, not brightness*. **Never re-raise one foundation's tints above the other's.**
`street_foundation` still carries the **buildable-ground cue** in its tints — very slightly green
inside the 2-hex build band, very slightly cool outside it, with a clearly green kerb ring at the rim.
**Every foundation's tints multiply the paving texture, so reusing the procedural street palette
instead makes the paving multiply down to near-black** — pick the tint by target VALUE, not by feel.

## Tile spread — a PAIR is allowed, a run of three is not

Districts used to be picked from a coarse **3×3 zone**, so up to NINE identical districts sat
adjacent and the map read as a few huge blocks; skyscrapers and street lots hashed each hex
independently, so runs of three happened by chance. Rotation was never enough to hide it.

The requirement is **"no run of three"**, which is exactly **"no hex has two identical neighbours"**
(a chain a-b-c gives b two, and so does an L). `BiomeData.pick_constrained_variant` enforces that
directly, and deliberately lets a **pair** of identical tiles touch: a map where nothing ever touches
anything reads as a weave rather than a city.

**Why the fourth variant is the pair variant.** The hex grid is 3-chromatic, so the three unreserved
variants run a closed-form proper colouring, `(q - r) mod 3`, which no two neighbours share. A pair
must then take a value that no neighbour of either member wears — and for two *adjacent* hexes that is
**always the fourth variant**, so a pair is the only place two identical tiles ever meet. The other
three cannot be paired: the two members have different classes and their neighbours between them use
all three colouring variants, leaving nothing. A 3-variant list (the street lots) therefore has no
spare variant and stays strict. One consequence to know about: the reserved variant appears at ~15%
of the map rather than ~28% like the others, so each run has one district that reads as the "twin"
tile.

**Keeping pairs apart.** A paired hex already has its one counterpart, so a second paired neighbour
would give it two identical neighbours and a run of three — which is why two kept pairs may not
*touch*. Two pairs one hex apart are fine: the hex between them wears a colouring variant, so it is
identical to neither. Every hex belongs to exactly one candidate domino (rows are tiled as even-q /
odd-q), so a pair's identity is a pure function of a coordinate and both members reach the same
verdict without knowing anyone else's answer; a hashed rank settles a head-on clash. Measured: **~14%
of the map** wears a pair, the largest identical group is exactly 2, and no hex has two identical
neighbours. Two mistakes are worth not repeating — widening the clash range from one hex to two
rejects *every* candidate (the map silently reverts to the strict colouring, at 1% paired), and
ranking pairs by coordinate (instead of by hash) turns "outranks" into a half-plane test, so only the
top-left corner of the map ever keeps a pair.

`tests/test_biome_tile_spread.gd` measures the largest identical group per variant list over four
seeds, checks no variant is starved and that the pick is order-independent, and `test_04` asserts the
pairs **really appear** and never grow.

**A "seeded hash, then repair the runs" scheme was built and does not work here.** A hex's variant
must be a **pure function of its own coordinate** — terrain chunks are built lazily, in whatever order
the camera wanders — and a pure *local* function cannot know its neighbours' final picks. A
window-based repair was measured: the hex being asked about is the centre of its own window but an
edge of every neighbour's window, so it is resolved against a configuration that never ships. The
largest identical group stayed at **10–16 tiles** over a 33×33 sample (target: 2), both with plain
sweeps and with repair-only sweeps that lock in whatever is already legal.

**A derived map that the editor has not imported is dropped SILENTLY.** `_build_material` enables the
normal and roughness maps behind `ResourceLoader.exists(...)`, so a freshly derived `_normal.png` with no
`.import` sidecar (the derive run is a subprocess) leaves the model rendering **albedo-only** with no
warning anywhere. The kit's own guard is what caught it: `test_biome_authored_tiles::test_04` asserts the
material actually enables the normal map, and it failed on the first Basin tile until the maps were
imported. Derive → import → *then* capture; a capture taken before the import is a capture of a surface
stack the game will never draw.

## The Cooling Basin kit (2026-12) — the first DISTRICT kit

Six tiles, the first kit that is not the Urban Center's: `biome: "cooling_basin"` on every entry (the
biome filter would otherwise leave the kit unused and the district drawn from the procedural fallback).
The district's identity in one sentence — "empty, because extraction is still running" — decides the
whole kit's *shape*: **buildable dressing is GROUND, never buildings**, and the blocked hexes are
industry rather than glass.

| archetype | role | target_height | landed | flat_normals |
|---|---|---|---|---|
| `basin_salt_plates` | buildable ground | 0.60 (unreachable) | 0.33 h, WIDTH-CAPPED | yes |
| `basin_gravel_flats` | buildable ground | 0.50 (unreachable) | 0.26 h, WIDTH-CAPPED | yes |
| `basin_intake_ring` | buildable ground | 0.70 (unreachable) | 0.46 h, WIDTH-CAPPED | yes |
| `basin_cooling_works` | blocked hex | 1.40 | **0.72 h**, WIDTH-CAPPED | no |
| `basin_intake_canal` | blocked hex | 0.62 | 0.62 h (height binds) | no |
| `basin_pump_gantry` | blocked hex | 1.55 | 1.15 h, WIDTH-CAPPED | no |

**Six of the six structures bound on the WIDTH cap, and that is the kit's real lesson.** A reference
composed as a *hex tile* — the subject on its own slab, apron or plinth — teaches the generator to put
the whole composition on a wide base, so the model arrives ~1.7:1 wide for its height and cannot be tall
inside a 0.823 radius. The two models whose references were **single subjects** (the landmark props)
bound by height and landed exactly on their targets. `target_height` therefore cannot fix a squat model;
only a slimmer *reference* can. Before re-referencing, LOOK: the cooling works at 0.72 reads correctly at
close range and at play zoom, because the district's blocked hexes are meant to be infrastructure you can
see over, not landmarks you navigate by.

`district_ground` is the foundation for every entry (the district's own ground), and the three buildable
variants keep the district's ground palette rather than the city's plaza paving.

## The ground a district stands on: `BiomeData.ground_surface` (2026-12)

A district's kit supplies the **objects** on its hexes. It did not supply the **surface** they stood on,
and that turned out to be what a player actually looks at: a district's ground and pads were drawn with
the CHUNK material, which carries **no texture at all** — its vertex colour *is* the albedo. The result,
reported from play: *"they read as plain offwhite hexes with 'stuff' on them, and the textures feel a
little flat."* The city never had this problem because its ground is authored paving
(`FOUNDATION_PAVING_TEX`), and it is the ground the eye spends most of its time on.

The fix is the paving's own trick, per district:

- `BiomeData.ground_surface` (a string, default empty) names a surface. **Empty changes nothing**, so
  this is additive for the city and for every district that has not authored one.
- `TerrainView.GROUND_SURFACES` maps that id to `albedo` / `normal` / `orm` / `uv_scale` / `value`.
  `value` is the same lever the paving's 1.35 lift uses: the paving is mid-dark and needs lifting, the
  Basin's pan is already bright (mean luminance **0.736**) and needs 0.98.
- The material is built **once per biome** (cached), is **triplanar world-scaled** (a chunk mesh carries
  no UVs), keeps `vertex_color_use_as_albedo` so the district palette tints it — which is what keeps the
  per-district **build-zone cue** alive — and is used for `district_ground` **and the three pads**.
- It is loaded during `_prewarm_tile_models()`, not on the frame a district's first chunk is built.

Authoring a surface is: `generate_image` (`kind "tile"`, 512², seamless) → `derive_tile_maps.gd`
(normal + ORM) → **import all three** → add the id to `GROUND_SURFACES` and name it in the district's
`.tres`. Only one district ships one so far (`cooling_basin` → `basin_salt_pan_chalk`).

**Two takes exist, and the chalk one ships.** Both were generated from the same prompt with one change —
the warm take allowed sand and rust stains, the chalk take asked for a cool neutral monochrome:

| take | mean luminance | warmth (R−B) | ships |
|---|---|---|---|
| `basin_salt_pan` | 0.736 | +0.054 | no (kept for reference) |
| `basin_salt_pan_chalk` | **0.815** | **+0.008** | **yes** |

The district is described as a "chalk-white cracked lakebed", and the warm take drifted off that
description into pale sand — brighter and neutral is both truer to the description and cleaner against
the neighbouring city's grey.

**The jitter is part of the design, not a flourish.** A surface is a *repeating tile*: at the shipped
`uv_scale` one tile spans ~0.87 world units, so it repeats about twice inside a single 1.73-wide hex, and
without help every hex of a district stamps the identical pattern — which reads as exactly the "plain
hexes" complaint the surface was added to fix. So a hex standing on a district surface multiplies its
vertex colour by a deterministic per-hex value (`TerrainView.GROUND_JITTER`, ±6%, seeded from the run seed
*and* the hex so a replay draws the same board). It rides the *same* vertex colours that carry the
build-zone cue, which is why the magnitude is capped and guarded
(`test_district_kit::test_09`: non-zero, ≤10%, and the hash must spread across ≥50 distinct values over
900 hexes — a salt that folded every hex onto one value would look exactly like no jitter).

**Provenance note on the relief maps (temporary).** `basin_salt_pan_chalk` currently points its `normal`
and `orm` at the *warm* take's maps. This take's own derived maps exist on disk
(`surface_basin_salt_pan_chalk_normal.png` / `_orm.png`) but the editor had not imported them when this
was written, and `ResourceLoader.exists` is what gates a map into the material — so reusing the pan's
relief is what made the take renderable at all. The two share a crack scale, so the mismatch is a few
pixels at play zoom. When those imports land, point the two keys at the `_chalk_` files; nothing else
changes.

**A TRAP THAT COSTS A WRONG CONCLUSION: `capture_tile` builds its own materials.** It paints the kit with
locally-built materials rather than the game's, so a `TerrainView` material change leaves its frames
byte-identical — the first post-change capture looked like nothing had happened. `capture_districts`
constructs a real `TerrainView` and is the harness that can show it. Before concluding "no change", check
which harness paints the pixels.

**Open, for whoever tunes the tone:** the pan's albedo is warm (sand, rust stains, grey gravel), so
multiplied by the district palette the ground now reads **pale sand** where the district is described as
"chalk-white cracked lakebed". The three levers, cheapest first: the surface's `value`, the palette's
`street_asphalt_color` (that is the tint's source), or regenerating the texture cooler.

## Remaining / housekeeping

- The other four biomes (`write_off_belt`, `greenbelt`, `premium_floodplain`) still have concepts but only
  procedural tiles — the Cooling Basin's six (2026-12) are the worked example of a district kit above. The
  `.ziva/skills/create-biome-tile` skill is the recipe.
- **Observed on the Basin's first play-zoom frames (not a bug, a choice to revisit):** three buildable
  variants over ~170 hexes makes the *feature* variant (`basin_intake_ring`, an intake collar) exactly as
  common as the flat ground, so a long street of them reads as a stamped motif. The spread rule is a
  *colouring*, not a weighted pick (`test_biome_tile_spread`), and a 4-variant list reserves its 4th slot
  for deliberate PAIRS — so weighting needs either a fourth ground variant or a real weighted pick, and
  either one is its own change to a guarded mechanism. Left as-is deliberately.
- Two take-1 leftovers were deleted: the `tile_street_lot_crosswalk_2.*` **superseded duplicate** (the
  first crosswalk generation completed fine, its texture just flushed a minute after the GLB, and it
  was re-generated before that was visible — nothing referenced the `_2` set) and the take-1
  `tile_ref_skyscraper_monolith.png` reference (superseded by `_v2`).

## Depth below grade, and why a cavity must be authored

Two capabilities arrived together with the Basin's intake shaft, and they answer different questions.

**`fit_into_hex(parts, target_height, fit_radius, yaw, grade_y, lift)`** — a tile may descend BELOW its
own ground plane. Three things about the fit are load-bearing:

- **The scale comes from what stands above the declared grade**, not from the model's full extent. With
  the old rule a deep tile ate its own height budget: a 0.6-tall tile with a 0.5-deep hole scaled as if
  it were 1.1 tall, so its surface landed at half the intended height.
- **The declared grade plane lands on Y = 0**, not the model's lowest point. Grounding the lowest point
  floats the whole tile up by the depth of its hole — measured on a synthetic fixture at **0.273** of
  lift-off — which is exactly how a shaft or a rift renders as a decal lying on the ground.
- **A tile with depth must not draw a foundation.** A foundation is a solid slab whose top face sits at
  Y = 0, so over a hole it CAPS it. `AuthoredTileModels._build_entry` drops it and says so, because the
  wrong picture is otherwise silent. `lift` (≥ 0.005) raises the depth tile's own ground plate clear of
  the hex's ground, since two coincident up-facing surfaces z-fight.

`MAX_TILE_DEPTH = 0.60`; `measure_grade_hint()` logs the widest horizontal slice of every tile — the
number an author pastes as `grade_y` instead of guessing model-space coordinates. Guards:
`test_biome_authored_tiles::test_07` (the fit's math, on a synthetic pillar-on-a-shaft) and `test_08`
(registry-driven: depth needs an empty foundation, a lift, and a mesh that actually reaches −depth).

**A cavity can never come from image-to-3D.** The interior of a shaft is *occluded* geometry, so a
single-view reconstruction closes it and puts the depth OUTSIDE the object instead. Measured three times
on this tile:

| take | what came back |
|---|---|
| narrow reference (hole ≈ 1/3 of the plate) | a SOLID pipe under the plate: one 39 982-tri mesh, 1.07 tall, nothing below Y=0, bore capped 0.28 under the rim |
| hole-dominant reference (hole ≈ 2/3) | a barrel with a shallow dish on top — the depth became exterior volume |
| the shipped `basin_intake_ring` GLB | a real opening (bore r 0.235) but its own baked grate spans it (a dense plate r 0.013→0.47 at y 0.23) with the floor at y 0.03 — the collar read as plugged and dead-ended |

So a cavity is authored: **`TileCavityBuilder`** (`scripts/world/tile_cavity_builder.gd`), reached from
the registry by `"procedural": "<builder id>"` — geometry written in **tile-local units** (Y up, hex
floor at Y = 0, apothem 0.866), so it needs no fit pass at all. Three rules cost real iterations:

- **The mouth has to dominate the tile.** At 33% of its footprint a bore read as a dimple at play zoom;
  the guard (`test_09`) bars a bore under 45% of the rim's own apothem.
- **An interior must be in shadow.** The wall's vertex colour multiplies a pale chalk albedo, and at 0.62
  it rendered as a bright bucket; it starts at 0.30 and reaches 0.07 at the water.
- **Planar UVs are degenerate on a vertical face** — the collar's skirt first rendered as vertical
  smears. UVs are now chosen by facing: `(x, z)` when the normal is up, arc-length × height on a wall,
  which also lets rust and mineral streaks run *down* a wall the way they should.

`test_09` also measures the thing the art exists for: **inside the bore, above the water, there is no
large upward-facing surface** — a cap or grate is exactly that, and it is what made the old collar
dead-ended.

### Shipped: `basin_intake_shaft`

Replaces `basin_intake_ring` in the Basin's `district_types` (the ring stays registered; its plug is its
own bake). **640 tris** against the ring's 39 988, a 0.76-wide mouth, **0.465** of visible descent from
rim to water, a chipped crust rim whose breakage can only ever *remove* material (a circular ring
jittered both ways reached 0.883 against the hex's 0.866 flat, which the registry's inside-the-hex guard
caught), 5 stacked pipe segments with lips, 5 steel rungs, and black-green water as the floor. It borrows
the district's own **chalk pan** albedo/normal/orm, so the collar reads as a pad of this district's
ground with a hole in it; the interior's darkening, rust and water are vertex colours on the one
material, so it stays a single MultiMesh with no second surface.

That also un-blocked the pan's own derived maps: `GROUND_SURFACES["basin_salt_pan_chalk"]` had been
documented as pointing at the warm take's `_normal`/`_orm` because the `_chalk_` ones would not import.
They import now, and it points at them.

## A landmark can own its hex's floor

`AuthoredObjectiveModels.SITES` entries take `"owns_ground": true`, and `ObjectiveSystem.hides_ground_at(hex)`
answers it. Where the answer is true, `TerrainView` draws **no ground tile and no foundation** for that hex
(`set_ground_suppressor`), so the landmark's own plate IS the ground there — which is what lets a landmark
descend below grade: a foundation's top face sits at exactly Y = 0, so it caps any cavity under it, and the
district's tile would cover the landmark's plate.

In the running scene `MainSceneController` installs the predicate and calls `TerrainView.refresh_hex` for each
objective hex (on `objective_placed`, and once at ready for sites that already existed). **A harness that
builds its own views has to mirror that contract itself** — `graphics_generation/districts/capture_districts.gd`
does. It did not, at first: the district's tile drew over the rift's plate and the rift was invisible in the
frame, with no error anywhere. `test_objective_landmarks::test_05` now asserts the rule over the whole
registry — *a landmark that reaches below grade must own its ground* — so the next deep landmark cannot forget
it. `districts_v12` is that first, wrong-looking frame; `v13`/`v14` are the fixed ones.

### Shipped: `ley_line@cooling_basin`, the Subsidence Fault

Authored (`TileCavityBuilder.build("ley_line_rift")`, **752 tris**): a crust plate filling the hex (clamped
per vertex to the apothem, so the plate meets its neighbours edge to edge instead of leaving a hole in the
board), split by a jagged tapering fissure, with blocky walls stepping down through two lighting courses to a
**floor at −0.42 — below grade**, read back as the survey tripod standing on the intact crust. It wears the
district's cracked `basin_salt_plates` maps, not the smooth pan: as a plate that *is* the ground, a bare flat
pad read as a cleared lot beside its speckled neighbours.

Two ratios were tuned from pixels, exactly as the shaft's bore was: the mouth first rendered as a **hairline**
(`rift_half` 0.085 → 0.155, with harder jag on the edges so the break reads as crust rather than as a slot),
and `v12` is the frame where the ground was still drawn over the plate.

## The Basin's ground, second pass: what a playtest frame changed

The kit shipped, and the district read wrong in the running game. The frame said it plainly: **fat pale
"hex nuts"** on every third hex, and **random debris scattered** on the rest. Three separate causes, all
of them in the kit rather than in the pipeline.

**1. The shaft was a raised collar because it had no depth path.** Its first version kept every bit of
its drop above the hex floor — the only way to be deep before `grade_y` existed — which forced a 0.52-high,
0.78-apothem bucket with a 0.76 mouth. On a board of flat pan, that is a **nut**. It now uses the depth
path properly: a **0.16 lip filling the hex** (clamped to the apothem, so no foundation slab is needed and
none is drawn) with the shaft descending to **−0.40** underneath. Lower *and* deeper than what it replaced.
640 tris. It no longer declares a foundation — a depth tile that did would be capped by it — and the
registry's guards now express that rule as *"a depth tile carries its own ground, so its plate must cover
its hex"* rather than *"every tile declares a foundation"*.

**2. Rarity needed its own channel.** `BiomeData.pick_district_type` is a **proper 3-colouring**
(`posmod(hex.x - hex.y, 3)` plus a seeded rotation), which is why no two neighbours ever share a variant —
and also why *every* entry in `district_types` is exactly as common as every other. A distinct FEATURE
cannot live there without becoming a third of the district. `BiomeData` now has a second, independent
channel: `feature_archetypes` + `feature_chance_per_mille` (+ optional `feature_weights`), rolled by its
own pure hash. The Basin's open intake shafts are a **feature at 70‰** (measured 6.1% over 6561 hexes):
present along any long street, never a motif. `test_biome_tile_spread::test_07` guards that a feature is
rarer than an even colouring variant, is a pure function of the hex, and names a registered archetype.

**3. "Debris" was a fit problem, and the fix is `squash_y`.** The plate and gravel tiles are hex-scaled
content — a hex's worth of broken plates, a spread of scree — and **one uniform fit can be hex-filling OR
low, never both**: aimed low the pieces shrink into a clump in the middle of the hex (which reads as
debris), hex-filling they are a pile across it (which reads as debris). `fit_into_hex(..., squash_y)`
breaks the trade by scaling Y only: the width cap still sizes the footprint, and the relief flattens into
a sheet. Legitimate exactly for tiles with `flat_normals`, where a non-uniform scale cannot skew anything —
and ground tiles are flat-normal by rule. The plates land **hex-filling at 0.15**, the gravel at **0.09**.

They also now **wear the district's own chalk pan maps** instead of their own bakes, so they read as relief
in the same material as the ground they stand in rather than as a darker patch of something else dropped on
top. `test_04` accepts a 512 map for exactly two kinds of tile: an authored cavity, and a tile that wears a
map out of `TerrainView.GROUND_SURFACES` (checked through the registry's constant map, not by filename).

### Trap: a `#` comment in a `.tres` ate the property under it

`cooling_basin.tres` gained three `#` comment lines above `feature_archetypes`, and that property loaded
**empty** while the very next line (`feature_chance_per_mille = 70`) loaded fine — so the district silently
had no features at all and `has_features()` was false. `.tres` files in this project carry no comments for
that reason. If a resource property ever loads as its default, read the raw file before suspecting the code.

## Third pass: the ground has to be READABLE, not just textured

The second pass made the ground *textured* and that was not enough — the frame said so: hex-sized
features still read as pale plates on a soft grey nothing, and a third of the tiles read as **empty**.

**The pan was a fine-grain speckle repeating once per hex.** At play zoom that is a soft grey murk with
no structure, and every feature sitting on it looks like an object on a plate. It is now a **crack
network**: `surface_basin_salt_pan_chalk.png` was repainted as big dark mud-cracks in long polygon runs
with bright chalk plates between them, at 1024, and `uv_scale` dropped **1.15 → 0.33** — a repeat every
~3 hexes instead of every hex. Because the ground is sampled **triplanar in world space**, its cracks run
straight across hex boundaries; that is what makes a board of hexes read as one lakebed instead of a
patchwork of tiles, and it is why "empty" hexes now have something to look at.

**A tile that wears the district's surface map must sample it the way the ground does.** `uv_scale` alone
was not enough: an authored tile's UVs come from its own vertices, and a GLB's span 0..1 over the whole
model, so the crack image got stretched across a hex and read as a pale blur (frame `districts_v18`). The
entry key `world_uv: true` switches a tile's material to the ground's own projection
(`uv1_triplanar` + **`uv1_world_triplanar`** + `uv1_scale`), so the district's cracks run *through* the
tile's relief. The property is `uv1_world_triplanar` — `triplanar_use_world_space` is a Godot 3 name whose
assignment fails at runtime with a remap warning and silently leaves the feature off.

**The kit's derived maps were 512 and that is the "soft" read.** The albedo bakes are 4096 but the
normal/ORM draped over them shipped at `work_size 512`. Everything in the district with relief is
re-derived at **1024** (`derive_tile_maps.gd`, no 3D spend).

**The other two districts had no ground surface at all** — a district with no `ground_surface` draws a
vertex-coloured slab, which is what those plain grey hexes were. Both are staged now, from the same
recipe: `write_off_belt` → `belt_packed_yard` (compacted yard dirt, broad tyre ruts, oil soaks, rust and
rubble) and `greenbelt` → `greenbelt_worn_meadow` (patchy worn grass with broad bare earth). The city
keeps no surface on purpose: its hexes are authored paving, so it never showed the problem.

### Trap: a repainted texture of the same name does not re-import

`cp` a new 1024 PNG over an existing imported one and the loader keeps serving the cached 512 from
`.godot/imported` — the sizes in the *loaded* textures are the only way to see it (`ResourceLoader.exists`
says yes either way, and the file looks correct on disk). Deleting the sibling `*.png.import` files forces
the rebuild; the re-derived maps and the repainted pan both needed it this pass. Verify by size, not by
assumption.

### The seam band, and the one ground that is still flat on purpose

A seam hex may borrow a NEIGHBOUR's look, but it must not borrow a floor it does not have. Measured in
`districts_v21`: the band at a district's edge held flat pale-grey hexes, because the seam blend handed
those hexes the city's display biome, and the city names no ground surface — so the hex that stood on the
Basin's cracked pan drew the city's bare vertex-coloured slab. `TerrainView`'s chunk builder now re-resolves
the GROUND to the hex's IDENTITY biome in exactly that case (the same rule the objective sites follow: a
thing standing on a boundary looks like the ground it stands on), while the buildings around it still
blend. Guarded by `test_terrain_biome_resolution` (7/7).

**Measured result, stated honestly:** in `districts_v22` that rule fired nowhere — the site frame's
printed mean is byte-identical to `districts_v21` (0.406, 0.388, 0.358). The flat grey hexes still visible
there are the CITY's own ground: `urban_center` is the last biome with no `ground_surface`, so its bare
ground draws the flat slab by design (its paved archetypes take `_foundation_material` instead, and
`test_district_kit::test_08` holds the no-surface case flat). The one-line change, IF wanted, is a
`GROUND_SURFACES` entry pointing at the existing `FOUNDATION_PAVING_TEX` plus
`ground_surface = "..."` in `urban_center.tres` — zero new art, but it changes the shipped city's look,
so it waits on the art gate rather than being taken unilaterally.

Also fixed while measuring the "warm patches": the tile material now matches the ground's exactly
(`uv1_scale = Vector3.ONE * uv_scale` on all three components, `roughness 0.88`). That is a correctness
alignment, NOT a visual fix — before/after warmth is identical (+7.7 both), because the warmth is the
repainted pan's own beige chalk, not a cast.

## Fourth pass: three complaints, three ROOT CAUSES (not three more art tweaks)

After three passes of surface work the same three things were still visible in a playtest frame. They
were not three art problems. Each had a mechanical cause, and none of them was in the layer the previous
passes had been editing.

### 1. "The textures are soft" — it was the FILTER, never the resolution

Nothing in this project set `BaseMaterial3D.texture_filter`. Godot's
`rendering/textures/default_filters/anisotropic_filtering_level` (default 4x) does **nothing** unless the
material opts in with `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` — its own docs say so. The camera
here is fixed at ~35 degrees, so a tile's ground and every face of its buildings are heavily oblique and
were being blurred along one axis. That is also why re-deriving the kit's maps from 512 to 1024 in the
third pass changed nothing visible: the filter, not the resolution, was the binding constraint. The five
textured materials now opt in (tiles, towers, blockers, the city's paving foundation, the district ground
surfaces). The project-level level can be raised too; it will now actually apply.

The imports were also lossy in a way nothing was looking at: `compress/mode=2` (VRAM) with
`compress/high_quality=false` (fast encoder) and, for the **normal maps**, no `compress/normal_map` flag at
all — that flag is what tells Godot to compress a normal map as two channels and reconstruct Z. 161
`*.png.import` files were rewritten (`high_quality=true`, plus `normal_map=1` on the 54 normal maps) and
their cached `.ctex` deleted to force the rebuild.

**Trap, again:** deleting the `.ctex` makes the asset unloadable until the EDITOR re-imports it —
importing is an editor-side step, so a headless test or a capture run in between sees "failed to load
... keeping the procedural tile" and draws fallbacks. The harness in `capture_tile.gd` even prints
"rerun (the first run after an import)" for exactly this. Budget for one wasted run.

### 2. "Tiles where nothing is rendered" — the district has an archetype with no kit, on purpose

`cooling_basin.tres` lists `district_types = [basin_salt_plates, basin_gravel_flats, district_ground]`.
Only the first two are authored; `district_ground` is **not a key in `AuthoredTileModels.TILES` at all**,
so `get_entry` returns `{}` and the hex takes `BiomeTileModels.get_tile_mesh`'s `_:` branch — which, in a
DISTRICT, deliberately degrades to `_build_district_ground`: a flat prism with a rim in
`build_zone_curb_color`. Because `pick_district_type` is a proper 3-colouring, that is **one hex in three**
of the district's buildable ground, and the only thing marking the cell is a green cue ring on a bare
slab — which is why it reads as "content missing" rather than "empty". In the city the same branch lands
on `_build_commercial_district` (a BUILDING), so the city never shows a bare cell.

The third slot is not accidental: `BiomeData.MIN_SPREAD_VARIANT_COUNT = 3` needs three entries so no
three-run repeats, and the district has only two authored ground reliefs. **Decision (user, 2026-12): the
Cooling Basin stays "emptyish" by design** — the empty buildable band is intended, not a defect to fill.
If it is ever revisited, the lever is a third authored ground relief (a 3D spend), not a logic change.

### 3. "The hex-nut is still there" — the OUTLINE was the washer, and it took a fourth pass to see it

The shaft's first three passes changed the tile's SURFACE: its tint, its texture's scale and projection,
the direction of its normals. The fourth added a taper with no plate edge and a broken, off-centre mouth —
and a capture of the tile rendered in flat white (its material fails to `null` when the map is missing,
which is the best way to judge a SHAPE) finally showed the thing all four passes had in common: **the
outline was a HEXAGON.** This tile fills its own hex — no ground tile is drawn under it — so the crust
ring was laid on the hex's own boundary, and *a hexagon with a hole in it is a washer whatever its surface
is doing*. Nothing about the surface treatment could ever have changed that.

The shape that fixed it separates the two jobs the crust was doing at once:

- **coverage** is now a FLAT PLATE of the district's own pan (`base_h` 2 mm), cut to the hex's own profile
  so nothing is bare — and because it wears the same world-space pan as the ground around it, the hex has
  **no outline at all** in game;
- **the read** is a crust MOUND on top of that plate (`_mound_ring`), an **irregular blob** of three
  scales of lobe that carries no coverage duty at all and is free to be any shape — with an offset,
  per-vertex-broken mouth, and a pipe wall sized under the mouth's smallest radius so its joint lips can
  never outgrow the break and re-cap the hole with a collar.

`test_biome_authored_tiles::test_10` guards seven of those rules by name — offset, broken rim, low edge,
pipe clearance, *the mound is not a hexagon* (its reach must vary around the ring), *the mound still
leaves a rim*, and *the plate still covers the hex* — so the next pass cannot quietly revert to any of
the four shapes that failed.

**The general lesson, restated:** when a tile reads as a manufactured object, ask whether the complaint is
about its COVERAGE (which hexes get an object), its SILHOUETTE (the outline it draws — and for a tile that
fills a hex, the hex lattice IS an outline), or its DELIVERY (filtering, compression). Every one of these
three complaints lived in those layers, and four surface passes could not reach them.
