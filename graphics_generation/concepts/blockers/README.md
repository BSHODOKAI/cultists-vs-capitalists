# The Congregation's summoned blockers — concept + reference record

The **mobs** The Congregation summons onto the path: robed cultists that stand on the lane and
body-block the enemy. Four models — one per upgrade **branch** — plus a spectral **wraith** for the
Revealed T4. They replace a procedural token that had only two distinct looks.

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, 768×768) → `generate_3d_model`.
The assets and their measurements live in [`../../../blockers/README.md`](../../../blockers/README.md).

> **For a mob, the reference IS the concept.** The tower pipeline needs two images per part — a concept
> *scene* to sign off, then a clean single-subject reference to feed the generator, because a tower
> concept is a whole yard that has to be stripped. A blocker is **one object**, so there is no scene to
> strip: the single-subject image is both the design sign-off and the generator input. These four PNGs
> in this folder are the record; the byte-identical working copies under `assets/generated/` are what
> the tools read (`graphics_generation/concepts/` is `.gdignore`d and never imported).

---

## 1. What these things actually are (from the data, not from taste)

| | |
|---|---|
| Count | `summon_count = 2` → **3** with T2 `bigger_flock` → **5** with the Rite branch's two `+1` nodes (`MAX` alive: 5) |
| Stats | 60 HP, 2 Kinetic/s, resummon 10 s after death; `picket_line` gives +100% HP and −30% damage taken, `audit_of_the_flock` +60% HP, and the Rite nodes scale HP with Corruption |
| Where they stand | on the **path hex adjacent to the tower** (the tower itself must be adjacent to the path), in a ring of radius ~0.26 |
| Height | **0.55** — the unit budget's "small (~0.5-0.6) so 60 units on one path still read" (`create-3d-asset` §2) |

**Why four models and not one.** The tower's three branches diverge hard, and each one changes what the
blockers *are*: Revealed blockers detonate into Void and then rise as ghosts; Rigged blockers are handed
improvised riot shields; Rite blockers are the tower's "paid in flesh" ledger made countable. The
procedural token distinguished **only two** of those (Revealed violet, Rigged brown) and drew a **scrap
shield on every branch**, which meant the shield could not read as the Rigged tell it is. Splitting the
mob set per branch fixes both problems, and it is the same rule the tower art follows: *a branch must be
legible from the board* — see [`../towers/the_congregation/README.md`](../towers/the_congregation/README.md).

**Facing.** A blocker is a **stationary** token, unlike an enemy that turns to face its travel, so it is
built to be read by the fixed game camera rather than to face the lane. The generator's Blender −Y front
lands on Godot +Z, which is the camera side, so **no `yaw` is applied** and every mob presents its front
to the player. (The procedural token put its shield on −Z, i.e. away from the camera.)

## 2. The four looks

| File | Branch | The read |
|---|---|---|
| `blocker_shared.png` | **SHARED** (T1–T2) | The plain congregant: long stained grey-brown hooded robe, hood up and face in shadow, a white **eye-sigil** on the chest, a rope belt with an iron nail-charm, and a short rusted **baton** in a crude guard. No shield — the shield belongs to Rigged. |
| `blocker_revealed.png` | **REVEALED** (T3/T4) | The martyr-to-be: rust-red robe, a deep-violet **void sigil** on the chest, a pale ash-grey hem, thin ash wisps off the shoulders, bone charms on a cord, both arms open and palms turned out. Already dead and burning. |
| `blocker_rigged.png` | **RIGGED** (T3/T4) | The picket: a huge improvised **riot shield** beaten from a road sign and scrap plate, painted with an eye-sigil and bold red-and-white **hazard stripes**, hazard tape and bare wire looped through a welded handle; a scrap shoulder plate wired on, and a hand-painted **picket sign** in the other hand. |
| `blocker_rite.png` | **RITE** (T3/T4) | The offering: a heavy stained canvas **butcher's apron** over the robe, the robe chalked with rows of **body-shaped tally strokes**, a heavy iron **meat hook** and coil of twine at the belt with a tin tag, one hand resting on a rusted **cleaver**. Grim; **no blood, no wound** (dread, not splatter — `DESIGN_BIBLE.md`). |

### Prompts (verbatim — every one is the whole prompt, generated from text alone)

**`blocker_shared.png`**
> Clean, sharp image-to-3D reference of ONE isolated cult figure: A HOODED CULTIST BLOCKER of a street occult congregation. A stocky robed figure standing firmly with its feet planted apart and facing the viewer, wearing a long stained grey-brown hooded robe with the hood pulled up so the face is only a dark shadow, a crudely painted white EYE-SIGIL on the chest of the robe, a coil of rope at its belt with a small iron nail-charm hung from it, and a frayed mud-stained hem pooled on the ground. In one hand it holds a short rusted iron BATON raised diagonally across its body in a crude guard. It is a summoned blocker for a cult roadside summoning pulpit: heavy weathered salvage, improvised and hand-crimped, no armour, no uniform, no weapons beyond the scrap baton. Show ONLY this one figure, whole, fully visible and standing upright, vertically centred on a plain flat neutral mid-grey background with a small margin. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with no warm golden cast, no coloured rim light, no coloured bounce and no dramatic shadows, so the figure's own colours read true — faded grey-brown cloth, rust orange, chalk white, bare metal. Maximum sharpness: crisp hard edges, clean readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no UI, no ground, no scenery, no other figures.

**`blocker_revealed.png`**
> Clean, sharp image-to-3D reference of ONE isolated cult figure: A HOODED CULTIST DEVOTEE — a robed figure standing facing the viewer with both arms hanging open at its sides and its palms turned outward, in a long stained rust-red hooded robe with the hood pulled up so the face is a dark void. A large deep-violet VOID SIGIL is painted on the chest of the robe, a faint violet glow gathers inside the hood's shadow and along the frayed hem, and thin wisps of pale grey ash-smoke curl off its shoulders. Small bone charms and a strand of bent iron nails hang on a cord from its belt, and its hem is stained with pale ash. It is a devotee summoned by a cult roadside summoning pulpit who is already dead and burning — eldritch, quiet and ominous, a dim underglow rather than a blaze. Improvised and hand-crimped, no armour, no uniform. Show ONLY this one figure, whole, fully visible and standing upright, vertically centred on a plain flat neutral mid-grey background with a small margin. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with no warm golden cast, no coloured rim light, no coloured bounce and no dramatic shadows, so the figure's own colours read true — rust-red cloth, chalk white, dull bone, rust orange. Maximum sharpness: crisp hard edges, clean readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no UI, no ground, no scenery, no other figures.

**`blocker_rigged.png`**
> Clean, sharp image-to-3D reference of ONE isolated cult figure: A HOODED CULTIST PICKET — a robed figure braced behind a large improvised RIOT SHIELD, facing the viewer, in a long stained grey-brown hooded robe with the hood pulled up so the face is only a dark shadow. The shield is a battered tall rectangle crudely beaten out of a dented road sign and a sheet of scrap steel, hand-painted with a white cult eye-sigil above bold red-and-white hazard stripes, with lengths of red-and-white hazard tape and a bare copper wire looped through a crude welded handle. A scrap-steel shoulder plate is tied to one shoulder with wire, and its other hand grips a short hand-lettered picket sign on a wooden stick. It is a striking cultist with beaten-together street gear for a cult roadside summoning pulpit — scrapyard improvised, never military hardware, no uniform. Show ONLY this one figure and its shield, whole, fully visible and standing upright, vertically centred on a plain flat neutral mid-grey background with a small margin. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with no warm golden cast, no coloured rim light, no coloured bounce and no dramatic shadows, so the figure's own colours read true — faded grey-brown cloth, rust orange, chalk white, red and white paint, bare metal. Maximum sharpness: crisp hard edges, clean readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no UI, no ground, no scenery, no other figures.

**`blocker_rite.png`**
> Clean, sharp image-to-3D reference of ONE isolated cult figure: A HOODED CULTIST OFFERING — a heavy-set robed figure standing facing the viewer with its feet planted apart, in a long stained grey-brown hooded robe with the hood pulled up so the face is only a dark shadow, and worn over the robe a heavy stained canvas BUTCHER'S APRON tied at the waist. The front of the robe is chalked with dense rows of crude little BODY-SHAPED TALLY STROKES in white and red chalk. A heavy iron MEAT HOOK and a coil of butcher's twine hang from the apron's belt with a small tin tag on a string, and one hand rests on a heavy rusted CLEAVER held point-down against its leg. It is a devotee paid for in flesh at a cult roadside summoning pulpit — grim, weighed and counted, appetite and debt, dread rather than gore, no blood, no wound, no armour. Show ONLY this one figure and its cleaver, whole, fully visible and standing upright, vertically centred on a plain flat neutral mid-grey background with a small margin. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light with no warm golden cast, no coloured rim light, no coloured bounce and no dramatic shadows, so the figure's own colours read true — faded grey-brown cloth, stained off-white canvas, chalk white and red, rust orange, bare metal. Maximum sharpness: crisp hard edges, clean readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no UI, no ground, no scenery, no other figures.

## 3. The wraith (no image — it reuses one)

The Revealed T4 `martyrs_chorus` makes every fallen blocker **rise as a ghost for 8 s** dealing 10
Psychic/s. The simulation has always tracked those ghosts; **nothing ever drew them**. Rather than
author a fifth model, the token reuses the **Revealed blocker's silhouette** in a translucent, unshaded,
self-lit violet material — which is exactly what the tower module's own `martyrs_chorus` concept shows
(three translucent hooded wraiths rising out of the opened reliquary), so the mob and the tower agree.
The token drifts apart as it rises, swells and fades as its timer runs out.

## 4. Status

- **Authored and shipping:** the four mobs + the wraith token; registry
  [`scripts/world/authored_blocker_models.gd`](../../../scripts/world/authored_blocker_models.gd).
- Guarded by `tests/test_authored_blocker_models.gd` (7 tests) and judged on
  `graphics_generation/blockers/captures/`.
- The procedural token (`PlaceholderModels.get_blocker_mesh`) is still the fallback and is still
  exercised by `tests/test_build_menu_ui.gd`.

## Reference

- The tower these mobs belong to: [`../towers/the_congregation/README.md`](../towers/the_congregation/README.md)
- The assets, the registry contract and the harness: [`../../../blockers/README.md`](../../../blockers/README.md)
- The pipeline: `.ziva/skills/create-tower-asset/SKILL.md` (the same base+module procedure, minus the
  hex fit) and `.ziva/skills/create-3d-asset/SKILL.md` §2/§10 (the unit budget, the image-to-3D route)
