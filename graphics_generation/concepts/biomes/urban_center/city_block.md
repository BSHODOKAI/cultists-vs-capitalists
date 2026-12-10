# The patch block — a city block that is not a hexagon

The first asset authored for the **superimposed grid** direction (`ROADMAP.md` §17): the ground stopped
being drawn a hex at a time, and this is the first *object* that stops being one too.

**Image:** `res://assets/generated/city_block_concept_a.png` (1024x768, smooth sprite).
**Purpose:** the approved read **and** the reference image for `generate_3d_model` — it is deliberately
generated clean (no base, no ground, no neighbours) because the generator bakes whatever it is shown
into the model, and a hexagon in the reference becomes a hexagon in the geometry.

## Why a plate first

Every tile in `AuthoredTileModels` is normalized into ONE hex (`FIT_RADIUS = 0.823`, with the comment
"every terrain tile is ONE hex, and geometry past the hex inradius is inside a neighbour"), placed at its
hex centre, with a per-hex yaw, and its GLB bakes its own hex-shaped ground pad. Three locks, and the pad
is the one that makes the whole city read as a board: two offset tiles would show two overlapping pads.

So this asset has to do three things at once, and the plate is where they get checked before modelling
minutes are spent:

1. **No ground pad.** The walls run straight down and stop. Contact with grade is a thin flush apron at
   most, so the continuous surface runs under and around the block.
2. **Authored to a PATCH, not to the apothem.** The block is a short street row, wider than it is deep,
   and its silhouette is free to cut across hex edges.
3. **The city's own register.** Corporate mid-rise: poured concrete, dark glass, rooftop plant. Not the
   cult's salvage vocabulary (`DESIGN_BIBLE.md` §7 forbids giving the corporation the cult's register,
   and vice versa).

## The prompt, verbatim

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, 1024x768).

**Reference images** (style/palette only — the shared style block below is `concepts/biomes/README.md`'s,
with its "single regular hexagonal map tile" clause **inverted**, since the hexagon is the thing this
asset exists to escape):

- `res://graphics_generation/concepts/biomes/urban_center/uc_commercial_district.png`
- `res://graphics_generation/concepts/biomes/urban_center/uc_residential_district.png`

**Style:**

> Painterly realism matching the existing Urban Center tile concepts: muted grey and slate concrete,
> desaturated warm neutrals, dark window glass with a few cyan-lit panes, clean game-asset lighting.

**Prompt:**

> A single city BLOCK of mid-rise corporate buildings seen from a high three-quarter angle: two adjoining
> eight-storey office buildings sharing a party wall, flat roofs carrying rooftop plant (HVAC units, an
> elevator penthouse, a slim water tank on legs), regular grids of windows with a few lit cyan panes, a
> recessed service slot between the two masses with a roll-up loading door and a steel canopy, and a low
> flush concrete apron where the block meets the ground. The block is clearly WIDER than it is deep — a
> short street row, not a tower. Modern poured concrete and glass, painted steel, industrial rooftop
> clutter, no ornament. Modular game environment asset, isometric 3/4 view at the game camera angle (yaw
> 45 degrees, pitch 35 degrees), orthographic feel, presented as a single free-standing object with NO
> ground plane, NO base, NO plinth, NO hexagonal tile and no scenery around it — the walls run straight
> down and simply stop. Painterly realism, highly detailed and crisp, clean game-asset lighting — a warm
> golden key light from the upper left with a warm ambient fill and soft moderate shadows, so the block
> reads at its own true value and is never darkened. No characters, no creatures, no towers, no UI, no
> text.

## What the plate gives, and what the model step must preserve

Present and to be kept: the **party wall** between two masses, a **recessed service slot** with a
roll-up door, **rooftop plant** (units, penthouse, water tank, mast), regular window grids with a few
cyan panes, and **no base of any kind**.

To watch in the model step: the **ground floor must not become a slab** (the reference's planters and
awning are building features, not paving), and the **silhouette must stay wider than deep** so the
block can sit in a row without its neighbours' walls colliding.

## What the first placement measured (2026-12)

Placed in the city and shot (`districts_v39`/`v40_patch_blocks_*`). The pipeline works: the block fits
to its authored 2.2-unit width with no hex clamp, stands with no pad, crosses hex edges, and reads as a
block rather than a hexagon. Two findings from looking at it beside the shipped tiles:

1. **The windows are the mismatch, and a tint cannot fix them.** Untinted, the block renders visibly
   hotter than every neighbour; tinted to `Color(0.85, 0.86, 0.89)` (mid-range for the city kit, which
   runs 0.74–0.92) it changes by nothing the eye can find, and the reason is mechanical: `albedo_tint`
   is `StandardMaterial3D.albedo_color`, a MULTIPLY, and near-white lit windows survive any multiply.
   The generator lit **every** window on the plate, where the city's own concepts say "regular grids of
   windows with **a few** lit cyan panes" — and every shipped city tile is grey with dark glass. So the
   plate wants regenerating with the clause pushed hard (windows mostly DARK, two or three lit), and the
   model regenerated from it. This is a redraw of the same subject, not a new design.
2. **The strongest hex read at play zoom is not the art — it is the build-zone cue.** In
   `v40_patch_blocks_mid` the green kerb ring around every buildable hex dominates the hexagon reading,
   far more than any building does. It is a *gameplay* cue and has to stay legible, so the question for
   the composition work is whether it can be expressed on the continuous ground (a tinted band, an
   edge-line) instead of as a ring drawn per tile. Worth deciding deliberately rather than by default.

