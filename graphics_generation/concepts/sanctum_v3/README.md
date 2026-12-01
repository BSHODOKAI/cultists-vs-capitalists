# Sanctum v3 — the compound re-concept at true scale

Four new concepts for the cult's Sanctum base, made to replace the **walled-castle** reading of the
then-shipped `res://assets/generated/models/sanctum_compound_v2.glb` (that model was removed in
2026-12 along with the rest of the superseded compound takes; the base is now a single-hex AI-built
skyscraper — see [`../../sanctum/AI_REBUILD.md`](../../sanctum/AI_REBUILD.md)).

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, **768×768**, `medium`).

## Why a new pass

The v2 model is a **tall pale walled courtyard** with blank wall panels and a gatehouse. Against the
house brief ([`../README.md`](../README.md), which is *the fidelity target*) that is the banned form
twice over:

1. **Wrong dimensions.** The Sanctum is **low and wide** — height ≈ **0.26 × width**. v2 reads nearly
   as tall as it is wide, which is what made it feel wrong against the city hexes.
2. **Wrong vocabulary.** *"Tall coursed masonry is the single **banned** form … The cult **does not
   build walls** — it occupies infrastructure and ropes it off with a knee-high kerb and a pipe
   railing."* v2 has curtain walls, ashlar-adjacent courses, corner piers with caps and a gatehouse
   assembly — every item on the banned list.

The v3 pass therefore keeps only what the brief allows: a **knee-to-waist kerb + pipe railing with
chain-link**, salvage, tarps, banners, caged sodium lamps, candles, and sigils — all **low and wide**.

## References used

Every prompt drew on the same four project references, downscaled to 640 px first — the raw PNGs
exceed the generator's 1.5 MB per-reference limit. The downscaled copies live in [`_refs/`](_refs)
and are the exact input.

| Reference | What it supplied |
|---|---|
| [`../reskin_a_occupied_concrete.png`](../reskin_a_occupied_concrete.png) | **The fidelity reference.** The compound's scale, vocabulary, palette and value. |
| `assets/menu/menu_background.png` (load-screen art) | Near-black + warm amber pooling light, red banners with white sigils, and the **glowing sigil beacon** at the compound's centre that makes it obvious from a distance. |
| [`../menu/title_keyart_b.png`](../menu/title_keyart_b.png) | Keyart: the cult's warm amber and violet against the cool cyan corporate skyline. |
| [`../sanctum_subway_concept.png`](../sanctum_subway_concept.png) | The core motif: a headhouse over a shaft descending into darkness. |

## The takes

| File | Centrepiece | Read |
|---|---|---|
| `a_sigil_totem.png` | The keyart's beacon: a salvaged steel-tube totem topped by a caged iron eye-sigil burning amber, ringed by red banners, with a huge violet sigil on the floor and a violet under-glow. | **The most obvious from across the board** — but the totem towers well above the 1.5 u cap, so a 3D build must shorten it to about lantern-pier height, which is where it stops being a beacon. |
| `b_the_shaft.png` | The ground opens: a wide stairwell descending into **genuine blackness** with a violet glow and coiled shapes in the dark, sigil-painted rim, candle-lined lip, rusted corrugated lean-to in one corner. | **The best fit.** Fixes the stair complaint outright — the void is truly dark *and* sinister — and the pit is a natural focal point that still sits low and wide. |
| `c_headhouse.png` | The cult has moved into a salvaged transit headhouse: squat corrugated-and-concrete structure, chain-link gate, open door spilling violet light, banners and lanterns. | **The most literal occupation** — it reads as "someone lives in this". The structure eats a large share of the platform but stays under the cap. |
| `d_tarp_court.png` | The whole yard roofed by a great frayed camo tarp on scaffold tubes, daubed with a huge white sigil, hanging banners and lamps, over a candle-ringed dais and a violet-glowing pit. | **The most striking silhouette** and the most cult. The roof shadows the rear half of the interior from the fixed camera (the front still reads); check the gameplay-distance read before shipping. |
| `e_mix.png` | **★ CHOSEN** — d's tarp over b's shaft. A camo tarp on scaffold tubes crowns the rear of the yard; the front is open to the sky above a shaft descending into genuine blackness with a violet under-glow; the perimeter carries the compound's **single entrance** (gap in the kerb, two lamp piers, a gate leaf folded open, a banner and a hazard barrier). | **The build target.** Low & wide, one obvious focal point, one unambiguous gate, and the tarp's open front keeps the interior readable from the fixed camera. |
| `e_mix_gameplay_distance.png` | The same compound pulled back to gameplay distance (the `b_gameplay_distance` treatment). | The scale check: the flat hexagonal outline and the low, sprawling proportions read at board distance, and the entrance is still findable. |

## Prompts (recorded verbatim — [`../README.md`](../README.md) requires this)

All four share this frame; only the centrepiece block differs.

> Orthographic isometric three-quarter view from a fixed game camera (yaw 45, pitch ~35), the whole
> compound standing alone on a pure black background. This is a cult's Sanctum base AS IT APPEARS IN
> GAME: a LOW AND WIDE improvised encampment occupying a hexagonal footprint — a flower of seven
> hexes, about FIVE hexes across — and only about ONE AND A HALF hexes tall: dramatically wider than
> it is tall, flat and sprawling, NEVER a walled castle. Its boundary is a knee-to-waist-high
> board-formed pale grey cast-concrete kerb with chamfered top edges, topped by a galvanised steel
> pipe railing with chain-link panels — low enough to see straight over into the yard. Pale weathered
> mid-value concrete, stained, mossy, wet and reflective. Around the yard: rusted propane cylinders,
> wooden crates, a red-and-white striped hazard barrier, an electrical junction box with conduit, a
> frayed olive tarp with a sprayed white sigil, rubble and leaf litter, puddles. Red and violet spray
> sigils and tally marks painted on the wet concrete. **[CENTREPIECE]** Warm amber sodium lamplight
> pooling with a red-orange halo bloom, deep near-black shadows, faint cool ambient, and an eerie
> violet eldritch glow. Hand-built and improvised from occupied modern urban infrastructure, NEVER
> medieval masonry, NEVER clean or mass-produced, no branding. Highly detailed game asset, painterly
> realism.

**`a_sigil_totem.png` — [CENTREPIECE]**
> At the CENTRE OF THE YARD stands the compound's only tall element: a crude totem of salvaged steel
> scaffold tube and rusted sheet, topped by a caged iron sigil shaped like a staring eye, burning
> bright amber, hung with tattered narrow red banners bearing white cult marks and wrapped in votive
> candles; its lower faces are lit by an eerie violet glow, and a huge violet spiralling sigil is
> sprayed on the wet concrete around its foot. Beside it a wide staircase with steel handrails
> descends into genuine pitch blackness.

**`b_the_shaft.png` — [CENTREPIECE]**
> At the CENTRE the ground opens: a wide rectangular stairwell with damp streaked concrete walls and
> steel pipe handrails descends into GENUINE PITCH BLACKNESS — the treads vanish into a void with no
> visible bottom — and a faint eerie VIOLET glow rises from deep below, with the suggestion of
> something coiled in the dark; a huge violet and red sigil is sprayed around the shaft's rim, and
> dripping votive candles line the lip. A rusted corrugated lean-to on steel-pipe posts shelters one
> corner of the shaft, hung with a frayed olive tarp painted with a white sigil and a caged sodium
> lamp glowing warm orange.

**`c_headhouse.png` — [CENTREPIECE]**
> The cult has moved into a salvaged transit headhouse: a low squat structure of weathered
> board-formed concrete and heavily rusted corrugated sheet with a sagging flat roof, a chain-link
> gate and steel-pipe frame, a frayed olive tarp lashed over one end, narrow red banners with white
> cult marks hanging beside its doorway. Its door stands open onto a dark interior from which an
> eerie violet glow spills across the wet concrete; caged sodium lanterns glow warm orange either
> side of the door and dripping votive candles crowd the threshold. A staircase beside the structure
> descends into genuine blackness between steel handrails.

**`d_tarp_court.png` — [CENTREPIECE]**
> The whole yard is roofed by a great frayed olive-camo tarp stretched over a forest of salvaged
> steel scaffold tubes, torn, patched and daubed with a huge sprayed white cult sigil, its edges hung
> with narrow red banners and caged sodium lamps glowing warm orange. Beneath it, banks of dripping
> votive candles ring a low concrete dais piled with salvaged junk — an idol of rusted scrap and
> carved stone, its eyes painted red — lit by candle flame and an eerie VIOLET glimmer rising from a
> stairwell that descends into genuine blackness beside the dais. Scaffold-tube railing with
> chain-link panels closes the gaps between the posts, easy to see over.

## Requirements added with the pick (2026)

The user picked the mix and attached two **standing requirements** — recorded as the memory
`feedback-concepts-must-show-alignable-gate`:

1. **One explicit entrance.** The concept must show a single unmistakable opening, so the gate bearing
   can be measured off the built asset and the path aligned to it. `e_mix.png` carries it on the front
   flat edge: a gap in the kerb, two concrete piers each with a caged sodium lamp, a chain-link gate
   leaf folded open, a red banner over the opening, a red-and-white hazard barrier beside it.
2. **True hex dimensions.** The footprint follows the real 7-hex union (≈5.32–5.49 u wide, kerb on the
   outer hex edges) and the entrance sits on a flat hex **edge** — an edge direction (multiple of 60°),
   never a corner (30/90/…/330°). The road exits through `PathConstants.BASE_EXIT_DIR =
   Vector2i(0, 1)` = `HEX_DIRECTIONS[5]`, which `hex_to_world` maps to world **+60°**; `PathView`
   derives the mount from that and the measured gate bearing.

Why the entrance matters mechanically: `SANCTUM_GATE_MODEL_DEG` is a hand-measured constant, and a
regeneration silently invalidates it. On the walled v2 model a uniform perimeter gave
`sources/measure_gate.gd` only the recessed FRONT (65–120°) — not the doorway. A real gap in the
kerb is what gives the wall-ring azimuth profile something to find.

**`e_mix.png` — [CENTREPIECE]**
> …Pale weathered mid-value concrete, stained, mossy, wet and reflective. The yard is crowned by a
> great frayed olive-camo tarpaulin stretched over a forest of salvaged steel scaffold tubes, torn,
> patched and daubed with a huge sprayed white cult sigil, hung with narrow red banners and caged
> sodium lamps glowing warm orange, covering the rear half of the yard only. The front of the yard is
> OPEN TO THE SKY above a wide rectangular stairwell which descends into GENUINE PITCH BLACKNESS —
> damp streaked concrete walls, steel pipe handrails, treads vanishing into a void with no visible
> bottom — from which a faint eerie VIOLET glow rises with the suggestion of something coiled in the
> dark; a huge violet and red sigil is sprayed around the shaft's rim and dripping votive candles line
> its lip. Beyond the shaft, under the tarp, banks of dripping votive candles ring a low concrete dais
> piled with salvaged junk — an idol of rusted scrap and carved stone, its eyes painted red. Along ONE
> FLAT HEXAGONAL EDGE of the perimeter is the compound's SINGLE ENTRANCE: a wide gap in the concrete
> kerb and railing, unmistakable and the only opening, flanked by two concrete piers each carrying a
> caged sodium lamp, a chain-link gate leaf folded open against the railing, a red banner hung over the
> opening, a red-and-white striped hazard barrier laid beside it; the opening is clear and
> unobstructed, level with the ground outside it, with the violet sigil sprayed across its threshold.
> Scaffold-tube railing with chain-link panels runs the rest of the perimeter. Around the yard: rusted
> propane cylinders, wooden crates, an electrical junction box with conduit, rubble and leaf litter,
> puddles. Warm amber sodium lamplight pooling with a red-orange halo bloom, deep near-black shadows,
> faint cool ambient, and an eerie violet eldritch glow. Hand-built and improvised from occupied
> modern urban infrastructure, NEVER medieval masonry, NEVER clean or mass-produced, no branding.
> Highly detailed game asset, painterly realism.

**`e_mix_gameplay_distance.png`** — the same frame and centrepiece, opened with *"…pulled back to
gameplay distance so the WHOLE compound is small in frame on a pure black background, exactly how it
reads as a single hex-tile base on the game board… so the flat hexagonal outline and the low sprawling
proportions are UNMISTAKABLE from this distance"* and closing with *"the entrance … the only opening,
unmistakable even at this distance"*.

## Still to do on the chosen take

1. Re-check the pick at **gameplay distance** (the `b_gameplay_distance.png` treatment in
   [`../court_b_shrine/`](../court_b_shrine/README.md)) before committing to it.
2. Build the clean image-to-3D reference from the pick (single subject, whole body in frame).
3. Regenerate via `generate_3d_model`, then re-derive the gate bearing and mount — a regeneration
   silently invalidates `PathView.SANCTUM_GATE_MODEL_DEG`.
4. Revisit `SANCTUM_ALBEDO_TINT`: the brief says match the concept at its own value, so the low form
   plus lighting should carry the "sits in the city" read instead of a tint.

## Reference

- House brief / banned list: [`../README.md`](../README.md)
- The dimension source of truth: `res://graphics_generation/sanctum/sources/build_sanctum_compound.py`
  and [`../court_b_shrine/schematic.svg`](../court_b_shrine/schematic.svg)
- The provable plate: [`../court_b_shrine/blockout_provable.png`](../court_b_shrine/blockout_provable.png)
