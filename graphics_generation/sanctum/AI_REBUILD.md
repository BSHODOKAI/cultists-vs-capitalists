# The Sanctum, rebuilt through the tile pipeline

The Sanctum was a hand-built Blender compound, and its own `RESULTS.md` is candid about where it
stopped: *"this is still flat-shaded low-poly geometry with tiled image textures, NOT a sculpt with
hand-painted maps... Closing that gap is a much denser asset, not another material tweak."* The
terrain tiles then shipped through Ziva's AI image-to-3D generator (`generate_3d_model`) and came
back with surface detail that a Blender build of that size cannot pay for. The Sanctum has now taken
the same route.

**Shipped (rebuild 2 — see the last section):**
`res://assets/generated/models/sanctum_compound_v4.glb` — 39,958 tris, one mesh, a baked albedo plus
derived normal/ORM — **reproportioned onto the 7-hex union at load** by
`SanctumModel.normalize_footprint`, so `PathView` mounts it at `SANCTUM_MODEL_SCALE = 1.00` in world
units.

**Superseded:** `sanctum_compound_v2.glb` (rebuild 1), the walled compound that rebuild 2 replaced.

The Blender compound (`graphics_generation/sanctum/assets/sanctum_compound.glb`) is deliberately
**kept**: the capture harness still shoots it as the before/after pair, and it is the fallback if
this direction is rejected.

---

## Step 1 — the reference, which is a design step

The concept art (`graphics_generation/concepts/sanctum_subway_concept.png`, the confirmed target art
direction) is a **single-hex** shrine. The game's base is a **7-hex compound** (`disk(base, 1)` minus
the hex the path exits through) and the model has to fill it, so the concept could not be fed
straight in. A widened reference was authored from it, in its own design language:

```
generate_image: kind "sprite", finish "smooth", quality "medium", 1024x768,
  reference_images: ["res://graphics_generation/concepts/sanctum_subway_concept.png"]
  name: "sanctum_compound_ref_v1"
```

> Convert this concept art into a clean, sharp image-to-3D reference of ONE walled shrine COMPOUND, in
> a three-quarter view. It is the same cult's reclaimed subway shrine built up into a wide, LOW,
> sprawling walled courtyard — roughly three times as wide as it is tall.
>
> Keep exactly: rough grey chipped stone masonry, a rusty corrugated metal lean-to roof on rusty pipe
> posts, a stone stair descending into a dark open stairwell shaft, painted dark red-brown occult
> sigil marks (an eye-and-tally mark), hanging caged lanterns glowing warm amber, a torn olive-drab
> canvas banner, a red-and-white hazard-striped board, white candles with wax drips, a brass valve
> wheel and rusty pipes, scattered rubble.
>
> Layout: a long low stone wall with raised piers and buttresses rings a paved stone courtyard, with
> ONE open gateway at the front; inside the courtyard stand the stair shaft, the lean-to shelter, a
> coursed stone well and a shaded workshop. A wide low octagonal stone platform forms the whole base.
>
> Remove completely: the hexagonal display base and plinth, the surrounding ground, all neighbouring
> buildings, the street, and every other piece of city scenery. Show ONLY the compound, whole, fully
> visible, vertically centred on a plain flat neutral mid-grey background with a small margin.
>
> Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with no warm golden cast, no coloured
> rim light, no coloured bounce and no dramatic shadows, so the subject's own colours read true:
> rough grey stone, rust-brown corrugated metal, olive canvas, dark red-brown painted marks, brass and
> steel pipe, warm amber glass. Maximum sharpness: crisp hard edges, clean readable geometry, high
> micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no UI,
> no characters.

Result: `res://assets/generated/sanctum_compound_ref_v1.png`. The clauses are the tile skill's and
each one earns its place — "remove the plinth" (or the display base ships inside the model), "flat
even neutral light" (image-to-3D bakes the *reference render's* lighting into the albedo, which is
why take 1 of the monolith shipped gold), "no bloom / maximum sharpness" (the bake inherits the
reference's softness), and **naming the layout** rather than trusting the words "walled compound":
without the explicit courtyard inventory the generator returns a single building.

## Step 2 — the model

```
generate_3d_model: name "sanctum_compound_v2", image "<the reference above>"
```

**Force the reference through Godot's importer first.** `generate_3d_model` cannot read a PNG Godot
has not imported and fails by **timing out silently, writing nothing** — indistinguishable from an
outage. `generate_image` writes the PNG, the editor writes the `.import` later, so load the reference
once (`execute_script`) and only then generate. Confirm with `FileAccess.file_exists(ref + ".import")`.

Measured on the result, rather than assumed:

| | |
|---|---|
| triangles | 39,716 (one `MeshInstance3D`) |
| global size | 0.993 × 0.868 across, **0.274** tall |
| grounded | min-Y = **0.0** — already sits on the origin plane |
| centred | XZ centre within 0.003 of the origin |
| albedo | 4096², mean RGB **(0.43, 0.36, 0.31)** — mid warm grey, not the near-white its preview render suggests |

## Step 3 — fitting it to the footprint

One uniform scale, `PathView.SANCTUM_MODEL_SCALE = 5.30`, from the height: `0.274 × 5.30 = 1.45`,
just under `HexMath.TOWER_MAX_HEIGHT = 1.5`. That cap binds here for a real reason — `path_hexes[0]`
is the leak point, so enemies arrive *at* the base and a tall landmark would hide them — and it is
also why the footprint lands at 5.26 × 4.60 against a 5.5-wide reserved footprint: the model fills
the court without overhanging it. No non-uniform squashing was needed, which is worth checking
rather than assuming: this model's own h/w is 0.276 against the 0.265 the footprint demands.

## Step 4 — the ground beneath it, and the coupling that had to go

Until now the base hexes drew **no ground tile at all** (`TerrainView.get_hex_tile_archetype`
returned `""`): the Blender compound's platform was seven hex prisms of radius 1.005, i.e. the exact
7-hex outline, and *was* the ground. That made every future model swap a **hole in the world**, and
the generated model cannot stand in for anything: its outline is irregular, with a narrowest radial
reach of 0.33 against a widest of 0.50.

So the base hexes now always draw their street lot. They are reserved hexes, so the buildings have
been cleared off them — which is exactly what a street lot is — and wherever the model does cover the
ground the tile beneath it is simply not visible. The coupling is gone: the model is now content
standing on ground, the same way every authored tile stands on a procedural foundation.

## Step 5 — the gate

The road has to leave through the gate rather than out of a wall (see
`tests/test_base_gate_alignment.gd`). The Blender compound carried `GATE_ANG` in its build script and
the test parsed it; a generated model has no such declaration, so the angle is now **measured**:

```
execute_script: load("res://graphics_generation/sanctum/sources/measure_gate.gd").new().run()
```

It slices the model by azimuth in a band of heights that only the wall occupies and reports the wall
profile. Result:

```
119148 vertices, height 0.2737, band 0.082..0.137, median slice radius 0.465
    305 deg  r=0.049   <- no wall
    315 deg  r=0.052   <- no wall
    310 deg  r=0.053   <- no wall
    100 deg  r=0.312   <- no wall
    ...
opening: 12 shallow slices running 65..120 deg, centre 92.5 deg, width 60 deg
```

`SANCTUM_GATE_MODEL_DEG = 120`, and the mount is **derived** from it and `BASE_EXIT_DIR` rather than
typed in (`PathView.get_sanctum_mount_rotation()`, also read by the capture harness so the capture
cannot judge a facing the game never uses). With the mount at 60 the road's own 60 lands on the arch,
and `tests/test_base_gate_alignment.gd` passes 3/3.

**The trap, and it cost a detour:** ranking candidate openings by *depth* picks the wrong one. This
model has a second gap where the ring is very nearly absent (r ≈ 0.05 over 15 degrees) — an internal
void, a stairwell or a roof gap — while the entrance is the *wide shallow* run, which is what a
generator told to put "one open gateway at the front" actually produces: a broad low rampart between
two piers with an apron of open platform in front of it. A deep narrow run is a void; a shallow wide
one is a front.

**And the front is not the gate.** The arc runs 65..120 deg, and its centre (92.5) is the rampart: a
first pass set the bearing to the arc's centre and put the road *beside* the arch, which the player
reported as *"ensure the gate lines up with the opening of the road, otherwise it looks off"*. The
doorway sits at the arc's **trailing edge**, 120 deg, and it is not separable by any radius band —
within this front the whole wall is recessed and the arch's own geometry sits inside the recess, so
every band looks the same across the arc. `measure_gate.gd` therefore locates the FRONT and says so;
the doorway is confirmed against the harness's `*_ingame_*` capture, where the arch reads at the
compound's lower-left and the road exits from the bottom. One corroboration worth having: the lantern
this pass had already picked off the top-down capture as "the gate lantern" turns out to sit at model
azimuth 117 deg — beside the arch.

## Refinement pass — palette, relief, and the doorway

Three reports, three causes, all measured rather than guessed:

**"It sticks out somewhat obtrusively."** Meant to be the albedo, and half was: the model's albedo
mean is **(0.43, 0.36, 0.31)** against **(0.36, 0.31, 0.28)** averaged over 14 city tiles. But only
half, and the smaller half. A 20% albedo gap reads far wider than 20% on this model because it is
mostly a large **horizontal platform**: the key light lands squarely on it while the city's tiles are
mostly vertical facades catching that light at a grazing angle. `SANCTUM_ALBEDO_TINT` (0.86, 0.89,
0.95) closes the colour gap and shifts the stone cool, which is what the concept's stone is.

**"The walls are very plain, there's no depth to the texture."** The generator bakes one soft albedo
and **no surface maps at all**. With no normal, a wall is a slab — and a slab also takes the key light
uniformly, which is the other half of the brightness problem. Fixed with the tile pipeline's own tool:
`derive_tile_maps.gd` derives a normal and an ORM from the albedo (never a separate height source, so
the two cannot disagree), and `PathView.apply_sanctum_surface()` hangs them on the model along with
the tint. `SANCTUM_NORMAL_SCALE` is 1.6 against the tiles' 1.0 — this model's walls carry far less
painted detail for the Sobel to bite on than a district tile does. The harness calls the same
function, because a capture that judged the raw GLB would be judging a surface that never ships.

**"Use lighting to make it stand out."** With the albedo sitting ON the city's value, the warm lantern
pools are what make the player's base findable — the job the pale stone was doing badly. The three
omnis were raised to match the darker surface (1.9 / 1.2 / 1.7, up from 1.5 / 0.9 / 1.3).

Verified together in one in-game render at the gameplay zoom: the compound reads as part of the city,
carries coursed masonry and textured paving, and the road's lane markings run up into the arch.

## What is NOT verified

- The gate bearing is a **measurement**, and the test that reads it cannot tell a good measurement
  from a stale one. Regenerating the model means re-running `measure_gate.gd`; nothing fails if you
  do not.
- The lantern light rig (`PathView`, three `OmniLight3D`s) was re-aimed at lanterns read off the
  model's top-down capture. It reads correctly in game, but it is hand-placed, not derived.
- The model is one welded mesh with one texture: there is no per-part material control any more, so
  the Blender-era tricks (tone variants per stone course, a decal quad for grime) are gone. That is
  the price of the pipeline, and it is the same price the terrain tiles pay.

## Traps hit here, worth not re-hitting

1. **`MeshInstance3D.get_aabb()` is in LOCAL space.** The GLB's root carries a rotation (glTF maps
   Blender Z-up onto Godot Y-up), so a naïve AABB reports 0.993 × 0.868 × 0.274 with height and depth
   swapped. Walk the transform chain, or add the node to the tree first — and note that calling
   `global_transform` on an unparented node returns the IDENTITY with only an error line to tell you.
2. **A GLB's albedo comes back VRAM-compressed**, so `Image.get_pixel()` fails and `resize()` is
   refused. `decompress()` first.
3. **First load of a 40k-tri GLB with 4K textures is slow** (it is importing). Split a measurement
   script into "geometry" and "texture" passes rather than timing out on both.
4. **`camera_zoom_in` is one discrete step per press event**, not a held value
   (`CameraRig._unhandled_input`). Driving a zoom in `run_scene` needs a series of short presses; a
   single long hold moves it one step. This is why two earlier attempts "did not zoom".

## Verification

- `tests/test_base_gate_alignment.gd` 3/3 — the gate, the road and the mount agree.
- `tests/test_sanctum_footprint.gd` 6/6 — the mounted model's outline IS the hex union, the raw model
  fails that same check, nothing overhangs, the height budget holds, it is centred and grounded, and
  the union profile's own values are sane.
- Capture harness: `graphics_generation/sanctum/capture_sanctum.tscn`, tag `v64`, which shoots both
  models at the game's light, from eight azimuths, plus the exact in-game camera
  (`*_ingame_*`). The pair `sanctum_compound_*` vs `sanctum_ai_*` is the before/after, and the
  `sanctum_ai` variant normalizes and surfaces the model first, so it judges what ships.
- Live board: the compound reads as a landmark at the gameplay zoom, the road meets it, and there is
  no hole under it.

---

# Rebuild 2 — the concept pass, and the constraint the estimator cannot hold

Rebuild 1 was rejected on two counts, both from the player: the compound read as **walled masonry** —
the single banned form in the cult's vocabulary (`concepts/README.md`: *"the cult does not build walls
— it occupies infrastructure and ropes it off with a knee-high kerb and a pipe railing"*) — and there
was **no entrance to align the road to**, so the path left through whatever happened to face it.

## The concepts

Six new concepts were generated at the true 7-hex footprint and filed in
`graphics_generation/concepts/sanctum_v3/` (prompts verbatim in its `README.md`). Two were taken to
model: `a_sigil_totem` -> `v3` (a tarpaulin over the dug shaft, no wall) and `sanctum_v3_f_hex_slab`
-> `v4`, the same vocabulary with the hexagon explicit. **v4 is what ships.**

## What the generator cannot do, measured twice

Both models were measured against the union of the seven base hexes. Neither has a hex plan:

| take | shortest : longest radial reach |
|---|---|
| `v3` | **1.96x** |
| `v4` | **1.91x** |
| the 7-hex union itself | 1.14x |

An image-to-3D estimator rebuilds an organic silhouette from one three-quarter painting: it does not
preserve a plan, and no amount of prompting in the reference changes that. There is also no scale that
fits — matched at its widest the model leaves a crescent of its own plot bare, and filled to its
narrowest it overhangs a full unit onto the neighbouring hexes. It arrives 2.13 u tall against the
1.45 budget, too.

## So the plan is IMPOSED

`scripts/world/sanctum_model.gd` (`class_name SanctumModel`) reproportions the model at load, before
anything reads it:

1. **Radially** about the plan centre: every vertex's radius is scaled by `union_r(theta) /
   model_r(theta)`, so the outline becomes the union's own scalloped shape and nothing overhangs.
   Azimuths survive the warp, which is what keeps a bearing measured on the raw model meaningful
   afterwards — and therefore keeps the gate mount meaningful.
2. **Vertically** by one uniform factor to `TARGET_HEIGHT = 1.45`. Squashing was the player's call,
   against raising `TOWER_MAX_HEIGHT`: the cap binds because `path_hexes[0]` is the leak point, so
   enemies arrive *at* the base and a tall landmark would hide them.
3. **Grounded** at Y = 0 and centred on the base hex, baked into a fresh `ArrayMesh` hung as a
   `MeshInstance3D` named `SanctumFootprint`. The GLB's own nodes are **hidden, not freed**, so the
   original geometry is still there to measure against.

`FOOTPRINT_FILL = 0.97` keeps a hairline inside the plot so no neighbouring tile can be touched by a
rounding error. The union's own profile, for the record: **2.646 u** at its outer corners, **1.96 u**
at the notches where two outer hexes meet — a 1.35x ratio. The 7-hex plot is a **scalloped outline,
not a clean hexagon**, and the compound's kerb now follows it.

## The entrance, measured

The gate on a low compound is a **gap in its kerb**, not a recess in a rampart, so the tool that finds
it slices the model in a band only the kerb occupies and counts vertices per azimuth:

| azimuth | vertices in the kerb band |
|---|---|
| 85 deg | **11** |
| 90 deg | 88 |
| every other azimuth | 200-900 |

`SANCTUM_GATE_MODEL_DEG = 86.0`. The mount stays **derived** (`PathView.get_sanctum_mount_rotation()`),
so the gate lands on `BASE_EXIT_DIR` (+60 deg) exactly and `tests/test_base_gate_alignment.gd` passes
3/3. Confirmed visually in the game-camera capture: the kerb breaks at the compound's
bottom-centre-right with a plank ramp leading down — world azimuth 60, which is where the road leaves.
(A +Y rotation of +26 deg moves a bearing *down* by 26 deg, so model 86 deg -> world 60 deg.)

## Traps, rebuild 2

1. **A geometry bug can express itself as a HANG, not an error.** The first union profile was a
   hand-written ray/polygon clip that returned **0 for every azimuth**. Nothing failed: the profile
   still had 360 entries, so every size check passed. The damage was downstream — `k` became 0, every
   normal became NaN, and `add_surface_from_arrays` on that geometry *never returned*. The symptom was
   a headless run that timed out with **no output at all**, which reads like an infrastructure problem.
   `test_06` now asserts the profile's own values (a 2.646-u peak, a ~1.96-u notch), which is the
   check that would have named it in milliseconds.
2. **The editor's file writes are asynchronous.** An `edit_file` batched into the same response as a
   run does not take effect for that run. Edit, then run in a later response.
3. **The capture harness has to normalize too.** A capture of the raw GLB judges a plan the game never
   draws — the same trap as shooting an asset at a facing the game never uses. The `sanctum_ai`
   variant now normalizes and surfaces the model before its first frame.
4. **`generate_3d_model` needs an already-imported reference PNG**, and `generate_image` references are
   capped at **1.5 MB base64**, so the concept PNGs had to be filed alongside as compressed
   `_refs/*.jpg`.

---

# Rebuild 3 — the single-hex OCCUPIED SKYSCRAPER

Rebuilds 1 and 2 were both **low, wide, 7-hex compounds** — a fenced yard over a dug shaft. The user
came back with a different lens: *"instead of the more discrete underground ... maybe something more
ostentatious, the cult has taken over a skyscraper as a means of showing their defiance to the corp
overlords."* And, decisively: the multi-hex footprint was itself the problem — *"the adding of multiple
hexes ... has led to scaling problems where the other hexes, and towers end up looking mismatched
against the sanctum."*

So the design turned over completely:

- **ONE hex** (like the `uc_skyscraper_*` block tiles), not seven.
- **The height rules are waived.** The Sanctum is the centrepiece the player defends, so it takes the
  majority of its hex and stands as tall as it needs to. It is a landmark, not a buildable tower.
- **On-theme because the cult does not BUILD it — it takes it.** A corporate glass tower, seized and
  defaced: the enemy's own symbol of power worn as defiance (Pillar A salvage-made-sacred, using
  Pillar B's artifact). Clean glass + steel stays; warm sodium lamps, violet sigils, red banners, tarps
  and candles are painted over it.
- **A "taken over" landmark per biome** (the Sanctum is the district's starting zone): Urban Center =
  the skyscraper; Write-Off Belt / Greenbelt / Cooling Basin / Floodplain have concepts only.

Concepts, prompts and the pick: `graphics_generation/concepts/sanctum_occupations/README.md`
(`urban_center/uc_skyscraper_a_defaced_crown.png` was chosen).

## The model

`res://assets/generated/models/sanctum_skyscraper_v2.glb` — **39,304 tris**, one `MeshInstance3D`, one
4096² baked albedo, plus a derived normal + ORM (`biome_tiles/sources/derive_tile_maps.gd`, same
`NORMAL_STRENGTH`; metallic 0). The reference was
`res://assets/generated/sanctum_skyscraper_ref2.png` — take A re-shot as ONE tall slender tower on a
plain background.

**Two takes were rejected, and WHY matters:** the estimator **squares a model up whenever its base is
wide.** `sanctum_skyscraper.glb` (from the raw concept, wide candle-ring base) measured
0.65 x 0.99 x 0.62; `sanctum_skyscraper_v3.glb` (a deliberate wide podium under the tower) measured
0.85 x 0.85 x 0.84 — a cube. Fitting either into the hex would make a Sanctum barely 1.8 u tall,
shorter than the 2.25-u skyscraper tiles. Only a reference that is **narrow, with no wide base** keeps
the tower's proportions (`v2` measured 0.27 x 1.15 x 0.29, ~5.8x tall-for-its-half-diagonal). A wide
base is simply not something this estimator will give you.

## The fit — one rule, shared with the tiles

`SanctumModel` no longer reproportions onto a 7-hex union. It now calls
`AuthoredTileModels.fit_into_hex()` — **the same** uniform-scale-to-target-height-with-a-hex-width-cap
every terrain tile uses — so "fits in one hex" has exactly one definition in the project. Then
`AuthoredTileModels.bake_parts()` bakes it into a fresh `ArrayMesh` under `SanctumFootprint`.

| | |
|---|---|
| `TARGET_HEIGHT` | **4.0** u (over the 1.5 tower cap on purpose; over the 2.35 tallest tile) |
| `FIT_RADIUS` | **0.82** (the 0.866 apothem minus a hair) |
| measured result | scale 3.475, height **4.000**, half-diag **0.693** |
| uniform? | yes — x3.472 / y3.475 / z3.471. **Never stretch it:** a vertical stretch turns the circular spray sigil on the glass into an ellipse, which `test_04` now guards. |

## The base footprint is ONE hex now

`GameState._sync_base_footprint()` reserves `[path_hexes[0]]` — the base hex only (was a radius-1 disc
of 6). The base hex still draws its street lot; its six neighbours are ordinary ground again, so
towers may now be built beside the Sanctum. The path already starts on the base hex, and H3 still
stops a later path hex touching it.

## The entrance, measured

`SANCTUM_GATE_MODEL_DEG = 180.0`, read off the capture harness's **angle sweep** rather than the old
kerb-profile tool (a tower's entrance is a lit lobby doorway, not a gap in a kerb). The sweep camera
sits level at the model's mid-height looking at it, so the face pointing at world +Z is the one it
sees; the **sigil-and-doorway front is the face at `angle_090`**, which puts it at model azimuth 180.
The mount stays derived (`PathView.get_sanctum_mount_rotation()` = 180 - 60 = 120), so the road runs
into the doorway at +60, confirmed on `v66_mounted_ingame` and in the live board.

`graphics_generation/sanctum/sources/measure_gate.gd` is repointed at the shipped GLB, but its
kerb-profile band does not suit a tower — the sweep is the measurement for this asset.

## The lights

Three `OmniLight3D`s, parented to the model (so they inherit the mount), on the palette's warm-vs-
eldritch split: `SanctumEntranceLight` (warm, at the doorway), `SanctumFacadeLight` (warm, mid-height),
`SanctumCrownLight` (the one violet light, in the crown — what makes the Sanctum legible as the
player's from the far end of the board). `SANCTUM_ALBEDO_TINT` is now near-white (0.94, 0.95, 0.99):
the tower's glass is already cool, so it earns its prominence from height and light, not from a tint.

## Verification

- `tests/test_sanctum_footprint.gd` **5/5** — in-hex containment, centred & grounded, at target height
  and over the tower cap, uniform scale, and the raw model is not already the target.
- `tests/test_base_gate_alignment.gd` **3/3**; `tests/test_integration.gd::test_13` **1/1**
  (footprint is one hex); `tests/test_biome_authored_tiles.gd` **6/6** (the shared fit still serves the
  tiles); `tests/test_path_generation.gd` **12/12**; `tests/test_sanctum_glb.gd` **3/3** (the retained
  Blender fallback).
- Capture harness `capture_sanctum.tscn` (tag `v66`): gameplay-distance, top-down, an 8-azimuth sweep
  and the mounted in-game view, all under `main.tscn`'s real light.
- Live board: the Sanctum towers over the city tiles on one hex, and the road's lane markings run up
  into its doorway.

## Traps, rebuild 3

1. **The estimator squares up a wide base** (see above) — a reference with a wide podium gives a cube.
2. **`generate_3d_model` reported "could not download or save it (TimeoutError)" once — billed, no
   file.** Re-run the same call; the second attempt landed.
3. **Superseded takes were left in `assets/generated/models/`, and are now REMOVED (2026-12).** Each
   was ~40k tris + a 4096 texture, and together they were **~119 MB** of nothing the game loads:
   `sanctum_skyscraper.glb` and `sanctum_skyscraper_v3.glb` with their textures, the earlier compounds
   `sanctum_compound_v2/v3/v4.glb` with their albedo/normal/ORM maps, and the superseded references
   `sanctum_skyscraper_ref.png`, `sanctum_skyscraper_ref3.png` and `sanctum_compound_ref_v1.png`. What
   remains is `sanctum_skyscraper_v2.glb` (what ships), its reference `sanctum_skyscraper_ref2.png`,
   and its derived normal + ORM. **The take measurements above are kept deliberately** — they are the
   reason the shipped reference is a narrow, base-less tower, so do not re-generate from a wide podium.
