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
~38-40k triangles, one textured surface, 4096² baked albedo.

### Step 3 — the derived maps

`sources/derive_tile_maps.gd` is a **batch** tool: fill `jobs` with
`[albedo, out_normal, out_orm]` triples and call `run_all()`. The shipped `work_size` is **512** (~1 s per
tile), down from 2048 — the towers came down with it, and the job list can be read straight out of
`AuthoredTileModels.TILES`, so there is no second list to keep.

512 is chosen by texel density: tiles are cube-projected at `UV_TILE` 0.55 (world units per texture tile),
so 512 still spans ~930 texels per world unit ≈ **10 texels per screen pixel** at the closest zoom (ortho
size 7 ≈ 93 px per unit). 2048 was 16x the pixels of the shipped map for detail no zoom can resolve, and
the reduction is most of a **74 MB** cut in tracked source PNGs across the kit and the towers. The albedo
stays 4096² — it is the recovery copy — so raising one tile back up is a single re-derivation.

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

## Remaining / housekeeping

- The other five biomes (`write_off_belt`, `greenbelt`, `cooling_basin`, `premium_floodplain`) still
  have concepts but only procedural tiles. The `.ziva/skills/create-biome-tile` skill is the recipe.
- Two take-1 leftovers were deleted: the `tile_street_lot_crosswalk_2.*` **superseded duplicate** (the
  first crosswalk generation completed fine, its texture just flushed a minute after the GLB, and it
  was re-generated before that was visible — nothing referenced the `_2` set) and the take-1
  `tile_ref_skyscraper_monolith.png` reference (superseded by `_v2`).
