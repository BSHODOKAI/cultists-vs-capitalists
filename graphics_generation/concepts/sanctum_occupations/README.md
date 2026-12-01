# The Occupied Sanctum — the cult takes over a landmark (one per biome)

**A re-concept of the cult's Sanctum base.** The previous Sanctum was a **low, wide, 7-hex
compound** (a fenced yard over a shaft). It read as *discrete* and *underground* — and, worse, at
~5 hexes across it made every 1-hex tower and tile beside it look undersized. This pass replaces it
with the opposite idea:

> **The cult seizes a landmark and makes it their Sanctum.** Not a hidden hole in the ground — the
> tallest thing on the board, taken from the corporations and defaced with the cult's own marks.

Two consequences the user asked for explicitly:

1. **Bound to a SINGLE HEX** (like the existing `uc_skyscraper_*` block tiles). One hex, tall — no
   more multi-hex footprint, so the Sanctum can no longer dwarf the towers and tiles around it.
2. **Not bound by the height rules.** The Sanctum is the centrepiece the player defends, so it takes
   the majority of its hex and stands as tall as it wants. It is a landmark, not a buildable tower.

**Facing.** Every concept carries the Sanctum's requirement from
`feedback-concepts-must-show-alignable-gate`: **one explicit entrance on a FLAT hex edge** (a
multiple of 60°), and the road leaves at `PathConstants.BASE_EXIT_DIR = (0,1)` = **+60°** — which is
also the fixed camera's best angle. The entrance sits low at the foot of the structure; the facade
above it is the "front".

**The theme read (why this is on-bible, not corporate).** Pillar B's artifact — sleek, branded,
mass-produced — is the *enemy's* aesthetic, and DESIGN_BIBLE §7 forbids giving it to the cult. So the
cult does not **build** a skyscraper; it **occupies and defaces** one. The tower stays the
corporation's (cold cyan glass, steel mullions), and the cult repaints it: warm sodium amber lamps
against the cold glass, eldritch **violet** sigils, red banners, tarps and candles. Defiance worn as
the enemy's own symbol of power.

**A "taken over" landmark per biome.** The Sanctum is the *starting zone*, so it should read as
native to the district it sits in. Each of the five districts gets its own occupied landmark. Only
**Urban Center** is being built this pass; the other four are concepts (`ROADMAP.md` §16 candidates).

> **Prompts ARE recorded below, verbatim.** Every image = *frame block + subject block + shared
> deface/lighting block*, concatenated exactly as sent (the same rule as the tower, unit, biome and
> objective concept sets; see the [`create-3d-asset`](../../../.ziva/skills/create-3d-asset/SKILL.md)
> skill §7). This is the rule the *original* Sanctum concepts violated — their prompts are gone.

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, 768×768). Urban Center takes were
shot at quality `medium`; the other biomes at `low` (a concept pass — re-shoot the pick at
`medium`/`high` before building).

---

## The shared frame block (identical in every prompt)

> Isometric three-quarter view from a fixed game camera (yaw 45 degrees, pitch 35 degrees),
> orthographic feel, presenting a single regular hexagonal map tile standing alone on a pure black
> background, cropped so the whole hexagon is visible with a small margin. A scrappy Lovecraftian
> street cult has SEIZED and occupied **[LANDMARK]** and made it their Sanctum — the cult does not
> build, it takes over and defaces what it finds. **[SUBJECT]** **[MATERIAL + DEFACE + LIGHTING +
> ENTRANCE]** Highly detailed game asset, painterly realism.

The gameplay-distance takes replace the frame's opening with:

> Wide isometric three-quarter view at gameplay distance from a fixed game camera (yaw 45 degrees,
> pitch 35 degrees), orthographic feel, the WHOLE subject small in frame standing alone on a pure
> black background, exactly how it reads as a single hex-tile base on the game board, so the flat
> hexagonal footprint and the tall defiant silhouette are unmistakable from this distance. …

---

## The shared deface / lighting / entrance block (Urban Center)

Identical in all four Urban Center prompts:

> The tower's own fabric stays cold corporation: dark curtain-wall glass, pale steel mullions,
> glowing cyan-white window bands and a minimal branded lobby canopy — but it is defaced everywhere
> by the cult: huge red and violet spray-painted sigils and tally marks across the glass, narrow red
> banners with white cult marks, tattered frayed olive tarps with sprayed white sigils lashed to the
> structure, salvaged scaffold tube and chain-link, rusted propane cylinders, a red-and-white striped
> hazard barrier, and clusters of dripping votive candles in pooled wax around the base. Warm sodium
> amber lamplight pools with a red-orange halo bloom against the cold cyan glass, deep near-black
> shadows, a faint cool ambient, and an eerie violet eldritch glow. At the foot of the tower, on ONE
> FLAT HEXAGONAL EDGE of the tile, is the Sanctum's SINGLE ENTRANCE — a wide unmistakable lit
> doorway, the only opening, level with the ground outside it, flanked by two caged sodium lamps with
> a chain-link gate leaf folded open and a red banner above. Hand-built and improvised over corporate
> architecture; NEVER medieval masonry, NEVER clean or mass-produced, no real brands, no logos, no
> text or lettering anywhere. Highly detailed game asset, painterly realism.

---

## Urban Center — `urban_center/` (the implementation target)

`LANDMARK` = *a sleek corporate cyberpunk skyscraper*. Four takes (`uc_skyscraper_*`):

| File | Take | `SUBJECT` block (verbatim) |
|---|---|---|
| `uc_skyscraper_a_defaced_crown.png` | **A — The Defaced Crown. ★ RECOMMENDED.** | The tower's upper floors are smashed open and rebuilt into the cult's temple: a crown of rusted scaffold tubes, corrugated sheet and frayed olive tarpaulins crowning the roof, topped by a caged iron idol shaped like a staring eye, burning bright amber, ringed with tattered narrow red banners, while a colossal violet spiralling sigil is sprayed down the entire glass facade and banks of dripping votive candles ring the glittering lit lobby entrance at its base. |
| `uc_skyscraper_b_beacon.png` | B — The Beacon. | The spire has been turned into the cult's signal altar: a lattice of salvaged broadcast antennas, wire, whip aerials and an old parabolic dish lashed to the roof and hung with tattered prayer flags and small cold-blue censers, a thin violet beam of eldritch light rising straight up out of a shaft cut into the building's heart, and every floor line strung with caged sodium lamps and narrow red banners running the full height of the tower. |
| `uc_skyscraper_c_burrow.png` | C — The Burrow. | The tower is swaddled and claimed: rusted scaffold-tube staging bolted up its full height, great frayed olive-camo tarpaulins and torn canvas lashed over its lower third and daubed with huge sprayed white sigils, laundry-lines of narrow red banners and strings of caged sodium lamps strung across the gaps, propane cylinders and cable drums jammed against the base, the whole glass mass looking tagged, patched and lived-in. |
| `uc_skyscraper_d_gameplay_distance.png` | D — scale check. | Take A's subject, opened at gameplay distance, closing with *"the entrance at its base is the only opening, unmistakable even at this distance."* |

**Why A is recommended:** the "defaced crown" is the clearest single silhouette, it carries the
cult's own landmark (the amber eye idol) at the top where it is unmistakable from anywhere on the
board, and the façade sigil makes the "taken over" read legible at gameplay zoom. It is the take
that reads most like *the cult lives in your tower now*.

---

## The other four districts — concepts only

Each is the cult's **starting zone** for that district. `LANDMARK` and the subject block differ; the
deface/lighting/entrance block is shared with Urban Center (adapted to the local material).

### The Write-Off Belt — `write_off_belt/` (wastelander / rust-orange salvage)

`LANDMARK` = *a tottering rust-orange salvage spire — a leaning tower of crushed cars bound with cable
and chain, stacked shipping containers and a freight gantry crane — in the Write-Off Belt, a
wastelander salvage district of packed ochre dirt, rust flakes and buckled freight asphalt.*
Material clause: *The spire's own fabric stays industrial salvage: rust-orange crushed car bodies,
corrugated sheet, a leaning steel gantry crane, weathered freight panels, scrap and chain hoists.*

| File | Take |
|---|---|
| `wob_hero.png` | Hero. |
| `wob_distance.png` | Gameplay distance. |

### The Unceded Greenbelt — `greenbelt/` (forest)

`LANDMARK` = *an old timber forest firewatch tower — a tall lookout cabin crowning a steep timber
trestle stalk — deep in the Unceded Greenbelt, a dark-canopy forest district of moss, ferns, leaf
litter and dark earth.* Material clause: *The tower's own fabric stays old forestry: weathered timber
boards, a shingled lookout cabin with glazed windows, a steel guy-wired trestle and rusted rungs.*

| File | Take |
|---|---|
| `gb_hero.png` | Hero. |
| `gb_distance.png` | Gameplay distance. |

### The Cooling Basin — `cooling_basin/` (desolate / chalk-white)

`LANDMARK` = *a squat immaculate concrete cooling-works chimney stack — a pale concrete cooling tower
with banks of louvred vents, a rusted fan housing and steel pipework — in the Cooling Basin, a
desolate drained-reservoir district of cracked chalk-white lakebed and salt dust.* Material clause:
*The structure's own fabric stays cold industry: pale immaculate cast concrete, louvred vents, rusted
steel access ladders, pipework and a wisp of faint steam.*

| File | Take |
|---|---|
| `cb_hero.png` | Hero. |
| `cb_distance.png` | Gameplay distance. |

### The Premium Floodplain — `premium_floodplain/` (flooded)

`LANDMARK` = *a drowned luxury glass building half-submerged in still shallow flood water — its
glazed curtain-wall frontage below the waterline, a rooftop terrace with a steel railing and planting
above — in the Premium Floodplain, a flooded cyberpunk district where green-brown standing water
reflects distant glass towers.* Material clause: *The building's own fabric stays corporate luxury:
dark flooded glass curtain wall, pale steel mullions, an immaculate rooftop terrace above the
waterline.* The entrance sits on the **dry platform above the floodline**, and the take carries the
district's **"NEVER historical / NEVER medieval masonry"** clause (the floodplain drifted to stone on
its first terrain pass).

| File | Take |
|---|---|
| `fp_hero.png` | Hero. |
| `fp_distance.png` | Gameplay distance. |

---

## Palette (matches `DESIGN_BIBLE.md` §6)

- **Warm sodium amber** — the cult's warmth; the entrance/lobby pool, caged lamps, candlelight
  (reads as Rigged orange).
- **Eldritch violet** — Revealed purple / Void violet; the defacing sigils and the beacon/shaft glow.
- **Rite crimson** — the red banners and tally marks.
- **Cold corporate cyan-white** — the tower's own glass, deliberately kept, because the point is that
  the cult is squatting the enemy's building, not painting it over.

## Building these

- **The 3D route is the biome-tile pipeline** (Ziva AI image-to-3D): a clean single-subject reference
  (`generate_image`) → `generate_3d_model` → derive normal + ORM from the model's own albedo → BC7
  import → normalize into **one hex** at load. The Sanctum stays mounted as a single `PathView`
  landmark (it needs a derived mount and its own omni lights), not a MultiMesh tile.
- The concepts are the **target at their own value** — do not darken the model to suit the tiles, and
  do not restyle the tiles to suit it (`create-3d-asset` §3).

## CHOSEN AND BUILT: Urban Center take A

**`uc_skyscraper_a_defaced_crown.png` is the pick**, and it now ships as
`res://assets/generated/models/sanctum_skyscraper_v2.glb` — the Sanctum for the Urban Center.
Full record: [`../../sanctum/AI_REBUILD.md`](../../sanctum/AI_REBUILD.md) (Rebuild 3). Headlines:

- **The reference had to be re-shot as ONE tall slender tower.** Feeding the concept's wide candle-ring
  base to the generator returns a near-cube (the estimator squares up any wide-based subject), which
  cannot be made tall inside one hex. `concept_sanctum_uc_a_defaced_crown.png` → (clean single-subject
  reference) `sanctum_skyscraper_ref2.png` → the model.
- **One hex, ~4.0 u tall** (`SanctumModel.TARGET_HEIGHT`), fitted uniformly so the circular spray
  sigil never stretches.
- **The base is a SINGLE hex now**: `GameState._sync_base_footprint()` reserves only the base hex, so
  the six neighbours are ordinary ground and the Sanctum can no longer dwarf the towers beside it.
- **The entrance faces the road** (`SANCTUM_GATE_MODEL_DEG = 180`, mount 120) — the road runs into the
  doorway at +60.

The other four districts remain **concepts only**.
