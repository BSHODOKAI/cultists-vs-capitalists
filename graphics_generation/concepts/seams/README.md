# Seam props — district transitions

Concept plates for the **terrain seam**: the short band of shared props along a district BOUNDARY
(`ROADMAP.md` §16 — *"loading yards into salvage, street edges into firebreaks, storm drains into
intake canals"*). Four plates, two pairs.

**Status: APPROVED and MODELLED.** All four props are generated, derived, registered and wired
(`seam_city_storm_drain`, `seam_city_loading_bay`, `seam_basin_intake_canal`, `seam_belt_salvage_stack`).
`seam_marker_basin` — the temporary marker that proved the band's geometry — is retired from the Basin's
list and stays registered as the fallback for a seam prop whose GLB is missing. See also the "Terrain
seam channel" entry in memory and `graphics_generation/districts/capture_districts.gd` (`districts_v27`).

## What shipped

| archetype | biome | source → landed | target | fit | flat normals |
|---|---|---|---|---|---|
| `seam_city_storm_drain` | `urban_center` | 0.385 x 0.441 x 1.104 → 1.093 x 0.621 x 1.340 | 0.85 | WIDTH-CAPPED | yes |
| `seam_city_loading_bay` | `urban_center` | 0.941 x 0.381 x 0.704 → 1.579 x 0.534 x 1.574 | 0.90 | WIDTH-CAPPED | yes |
| `seam_basin_intake_canal` | `cooling_basin` | 0.595 x 0.483 x 0.947 → 1.434 x 0.712 x 1.475 | 0.75 | WIDTH-CAPPED | no |
| `seam_belt_salvage_stack` | `write_off_belt` | 0.754 x 0.754 x 0.709 → 1.247 x 1.050 x 1.250 | 1.05 | height binds | no |

Pipeline, per the `create-3d-asset` skill §10 and the kit's own recipe: `generate_3d_model` with
`image:` the plate → `derive_tile_maps.gd` at **1024** (relief tiles, not the 512 the flat kit uses) →
`compress/normal_map=1` on the four normal maps → entry in `AuthoredTileModels` →
`seam_pair_archetypes` in the two city/basin/belt `.tres` files.

**The storm drain is the narrow one**, and it is the model's own aspect rather than the fitter's
choice: its reference is a portrait composition (a headwall over a channel), so at its footprint limit
it lands ~1.1 of the hex's 1.73 width while the loading bay fills 1.58. The kit's standing lesson
applies in mirror — only a *broader reference* can fix a narrow model, `target_height` cannot. In the
frames it still reads as an object standing on the district's pancake, which is what the seam wants.

## Verified in frames (2026-12)

**`districts_v28`** — the city ↔ Cooling Basin boundary, picked because it is the nearest one that wears
props: `seam mid` shows the two regions meeting with the city's grey paving and the basin's cracked
chalk pan, and the tight shots show the storm drain (grey pad, hazard-striped kerb, barred grate) on the
city side and the intake canal (rusted handrail, open flume) on the pan, each filling its own hex and
blending with the ground it stands on.

**`districts_v29`** — shot with `SEAM_WANT_ID = "seam_belt_salvage_stack"` in
`graphics_generation/districts/capture_districts.gd` (a knob that lands the camera on a boundary
resolving to a named prop). It found the map's THREE-WAY junction, and the census printed all four:

```
seam at (6, 7): channel on, 25 band hexes in frame, 10 wear a seam prop
  { "seam_city_storm_drain": 2, "seam_basin_intake_canal": 3,
    "seam_city_loading_bay": 2, "seam_belt_salvage_stack": 3 }
```

So one frame holds both pairs, each end on the side it belongs to — which is the claim the pair layer
exists to make, and the thing a per-biome list alone could not have produced (a city boundary would have
worn a salvage loading bay on a cooling-basin border).

**What the middle frames show about the read**: at play-zoom-ish sizes the seam is legible as a change of
place rather than a palette cut — hazard stripes and clean concrete on the city side, rust/salt/bare
frames on the other — and `flat_normals` did its job (no near-black pads, the kit's seven-call trap).

---

## The idea

A seam is **the same piece of civil infrastructure at two stations of decay.** The city end is clean,
municipal, mass-produced; the neighbouring district's end is the same structure after the district
went wrong — silted and salt-crusted in the Cooling Basin, stripped and stacked in the Write-Off Belt.
Both ends are *infrastructure*, not buildings and not cult furniture: this is the ground saying **the
place changed**, so it reads at a glance without a single word.

Two rules carried over from the art direction:

- **Concrete is pale, mid-value and cast**, never coursed masonry, never dark. It reads as poured, with
  seams, staining and moss at the base.
- **The city side brands, the other side decays.** Corporate polish (stencilled markings, hazard
  stripes, clean bolts) on one end; rust, salt, oil and weeds on the other. No cult sigils on either —
  these are the *city's* objects, and the cult does not own them.

Each plate is a **single subject, whole and centred on a plain background, no plinth and no ground
tile** — so an approved plate is usable as the image-to-3D reference without a stripping pass. The
object must fit the hex footprint in game (width across flats 0.866, corners 1.0) and stay inside the
tile's height budget.

**Which prop a hex wears is keyed on WHICH boundary it is on** (`BiomeData.seam_pair_archetypes`,
neighbour district id → archetype id), because the city's border with the Basin is not its border with
the Belt. A neighbour not named in the map falls back to that biome's general `seam_archetypes`, so the
Basin's own edge object can stand on any of its borders while the city — which has three — names each
one. `seam_archetypes` may be empty on its own: a biome with only pairs still declares the channel.

---

## The plates and their prompts

All four: `generate_image`, kind **sprite**, finish **smooth**, **512x512**, quality **low**, **no
reference image** (drawn from the prompt text alone). Recorded here because the `create-3d-asset`
skill §7 makes it a hard rule.

| File | Pair | End |
|---|---|---|
| `seam_city_storm_drain.png` | city ↔ basin | The city end: a maintained storm drain outfall. |
| `seam_basin_intake_canal.png` | city ↔ basin | The basin end: the same outfall, salt-crusted over an open intake canal. |
| `seam_city_loading_bay.png` | city ↔ belt | The city end: a clean corporate loading bay. |
| `seam_belt_salvage_stack.png` | city ↔ belt | The belt end: the same bay under a salvage stack and crane claw. |

### `seam_city_storm_drain.png`

> Stylised low-poly game asset concept: a single small municipal storm-drain outfall, seen in
> isometric three-quarter view. A grey cast-concrete culvert headwall with a heavy barred steel trash
> grate set into its face, a short shallow kerbside channel curbing arriving from one side, a
> stencil-painted utility marking and a thin yellow-black hazard stripe along the kerb lip, two
> rust-flecked bolts, a damp dark stain below the grate. Clean, mass-produced, well-maintained civic
> civil engineering. Matte, non-reflective, desaturated concrete greys with a faint cold cyan cast.
> The OBJECT ONLY: no hexagonal display base, no plinth, no ground tile, no scenery, no people, no
> text. Whole object visible and centred on a plain flat neutral background.

### `seam_basin_intake_canal.png`

> Stylised low-poly game asset concept: an abandoned cooling-basin water intake structure, seen in
> isometric three-quarter view — the same municipal outfall after decades of disuse. Its concrete
> headwall is cracked and tilted, the barred grate half-swallowed by a thick lip of pale salt crust
> and cracked chalky pan, and a shallow open intake canal runs out of the throat into broken ground.
> Rust-bleeding bolt heads, a few pale mineral blooms, a sagging rusted handrail stub. Matte,
> non-reflective, pale chalk whites and cold greys with rust orange accents. The OBJECT ONLY: no
> hexagonal display base, no plinth, no ground tile, no scenery, no people, no text. Whole object
> visible and centred on a plain flat neutral background.

### `seam_city_loading_bay.png`

> Stylised low-poly game asset concept: a single small corporate loading bay, seen in isometric
> three-quarter view. A flat slab of poured concrete with a crisp yellow-and-black hazard-striped
> edge, two black rubber dock bumpers bolted to a low kerb, a steel dock plate lying flat, one wooden
> pallet carrying a strapped grey crate, a short steel bollard with reflective tape, faint painted bay
> markings. Clean, mass-produced, corporate logistics infrastructure, well maintained. Matte,
> non-reflective, cool concrete greys with a restrained corporate blue-grey accent. The OBJECT ONLY:
> no hexagonal display base, no plinth, no ground tile, no scenery, no vehicles, no people, no text.
> Whole object visible and centred on a plain flat neutral background.

### `seam_belt_salvage_stack.png`

> Stylised low-poly game asset concept: an abandoned write-off-belt salvage yard corner, seen in
> isometric three-quarter view — the same corporate loading bay after the district died. The concrete
> slab is cracked and oil-stained, its hazard stripes worn to faint ghosts, the dock bumpers torn away
> leaving bolt scars, and a shoulder-high stack of flattened scrap sheet and crushed car bodies stands
> on it with a rusted magnetic crane claw dangling from a short jib above. Weeds push through the
> cracks, a buckled pallet leans against the stack. Matte, non-reflective, rust browns, dull steel
> greys and oily blacks with faded yellow. The OBJECT ONLY: no hexagonal display base, no plinth, no
> ground tile, no scenery, no people, no text. Whole object visible and centred on a plain flat
> neutral background.

---

## What the modelled props have to satisfy (Phase B)

Read this before generating: it is what the placeholder marker was built to prove, and two of these
have already cost a pass each on a different tile.

1. **A seam prop is its OWN archetype.** Never also an entry of the same district's `district_types`,
   `unbuildable_variants`, `street_lot_variants` or `feature_archetypes` — otherwise "on the seam"
   cannot be told from "in the district", by a player or by the guard
   (`test_terrain_biome_resolution::test_08`).
2. **It replaces its hex's ground**, so it covers the hex itself: it needs `foundation: "district_ground"`
   or its own plate reaching the hex profile (a depth tile's exemption does not apply here).
3. **Height budget.** `MAX_TILE_HEIGHT` is 1.45 above grade. The salvage stack's crane jib is the
   element at risk; it is meant to read as a *short* jib, not a gantry.
4. **Metallic <= 0.10, matte.** There is no reflection source in the scene, so metal renders black.
5. **The city end and the decaying end are different archetypes on different biomes' lists** — and the
   seam prop is read from the biome the hex is DRAWN AS, so a border hex welded to the city palette
   wears the city end and one welded to the basin wears the basin end.
6. **Round-tripping a plate into the model**: generate a clean single-subject reference first if the
   plate is not already one (these are), then `generate_3d_model`, then derive the maps and fix the
   import — the `create-3d-asset` skill §10, as the Rogue Entity and the Basin tiles did.
