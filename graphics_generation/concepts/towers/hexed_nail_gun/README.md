# Hexed Nail Gun — base + upgrade-path concept art

The cult's first **authored 3D tower**. Two things live here:

- the tower's **base** concept (the T1 emplacement), and
- the **seven upgrade-node** concepts, each showing *the same emplacement with one thing added* —
  because an upgrade **builds on** the base model rather than replacing it.

> **Superseded takes.** `superseded_tripod_*.png` are the previous node concepts, drawn on the older
> **tripod gatling** base. They were retired with the base itself: the tower read as a two-man machine-gun
> nest, not a built emplacement (see `base_flak_emplacement_b.png` for the replacement direction). Kept
> only as a record.

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, 768×768).

---

## 1. The base — a salvaged field-gun carriage

The earlier concept's tripod gatling read as an MG nest. The brief was **"a built emplacement —
something with the mass and pose of a Flak 30/38"** — but the design bible forbids giving the *cult*
clean, mass-produced, military-grade hardware (`DESIGN_BIBLE.md` §7). So the Flak is taken as a
**silhouette and posture**, realized entirely in the cult's own vocabulary: a wrecked towed
anti-aircraft gun the cult dragged in, re-purposed, welded, defaced.

| File | What it is |
|---|---|
| `base_flak_emplacement_a.png` | Centred hero view (take a) — the full hex. |
| `base_flak_emplacement_b.png` | **The working base** (take b): close, low three-quarter, subject dominant. Every node concept below and the 3D model were generated from this take. |

### Prompt — take `b` (verbatim)

> Close three-quarter isometric view, lower camera angle (yaw 45 / pitch ~30), tight and dramatic, the
> subject dominating the frame. Single hexagonal platform, orthographic feel, pure black background. A
> scrappy occult cult's improvised emplacement of occupied abandoned urban infrastructure — the subject
> is a **SALVAGED INDUSTRIAL PNEUMATIC NAIL GUN re-mounted on a heavy welded FIELD-GUN CARRIAGE**: a
> scrap-steel trail carriage with two splayed outrigger trail legs and small iron wheels, a trunnion
> cradle that elevates the gun, and a crude patchwork plate gun-shield of rusted welded steel bolted in
> front, improvised from a wrecked towed anti-aircraft gun the cult dragged in and defaced — the barrel
> stripped and rewired with bare copper, a coiled air hose running from a rusted propane-tank
> compressor, iron nails bundled in an open wooden ammo crate beside the breech. *[+ the shared style
> block from `../README.md`]*

Take `a` is the same subject block under the take-`a` framing.

### Prompt — the clean single-subject reference (`tower_ref_hexed_nail_gun.png`)

A concept is a **whole scene**; fed straight to the 3D generator the hex, fence, tarp and neighbours
become part of the model. The reference is generated **from take `b`** (`reference_images`) with every
scenery clause removed, per `create-biome-tile` §3:

> Convert this concept into a clean, sharp image-to-3D reference of ONE salvaged pneumatic NAIL-GUN
> EMPLACEMENT on a welded field-gun carriage. Keep the whole gun and carriage together as one object:
> the rusted scrap-steel trail carriage with two splayed outrigger trail legs and small iron spoked
> wheels, the trunnion cradle elevating mount, the large patchwork welded steel plate gun-shield
> bearing red hand-sprayed cult sigils, the multi-barrel nail gun with its chipped ochre-yellow
> housing, the coiled orange air hose, the salvaged rusted compressor bottle, and an open wooden crate
> of iron nails. **Remove completely:** the hexagonal display base and plinth, the concrete kerbs, the
> chain-link fence and pipe railings, the corrugated sheet lean-to, the olive tarp, the red banners,
> the sodium work-lamp, the candles, the puddles, the rubble, the ground, and every other piece of
> scenery and neighbouring structure. Show ONLY the gun emplacement, whole, fully visible, vertically
> centred on a plain flat neutral mid-grey background with a small margin. Lighting must be **FLAT,
> EVEN and NEUTRAL**: uniform studio light with no warm golden cast, no coloured rim light, no coloured
> bounce and no dramatic shadows, so the subject's own colours read true — weathered grey steel, rust
> orange, chipped ochre-yellow paint, bare copper. Maximum sharpness: crisp hard edges, clean readable
> geometry, high micro-detail, no blur, no soft focus, no bloom or glow bleed, no painterly softness.
> No text, no UI, no characters.

---

## 2. The upgrade paths — one addition, on the same emplacement

**The rule for these:** the emplacement is the *same tower*. Every image keeps the base **exactly**
(its prompt names `base_flak_emplacement_b.png` as the reference image and says so explicitly), and
adds **one subtle but noticeable change** that reads the node's effect and flavour.

Each node has **two** images, and they do different jobs:

| Kind | File | Job |
|---|---|---|
| **Applied concept** | `t2_rapid_cycling.png`, `revealed_t3_…`, … | Design sign-off: how the addition reads *on the tower*. |
| **Isolated module reference** | `tower_mod_ref_hexed_nail_gun_<node_id>.png` in `assets/generated/` | The 3D generator's input: **only the added part**, centred, flat neutral light, so the model is a mountable object rather than another whole emplacement. |

Every module reference also asks for a **short welded mounting bracket**, so the part reads as *bolted
on* rather than floating — the cult roping salvage onto what it found.

| Branch | Tier | Node | In-game effect | The added object (the module) |
|---|---|---|---|---|
| Shared | T2 | `rapid_cycling` | +30% fire rate | A salvaged ratchet-and-flywheel cycling gear on a bracket, extra air line, queued nails at the breech. |
| Revealed | T3 | `whispering_nails` | Nails home; 25% pierce resistances | A bundle of iron nails bound with bare copper wire, hung from a welded hook — a nail-charm. Plus a faint violet sheen on the nails and coils. |
| Revealed | T4 | `nails_that_remember` | Each nail returns for a second hit | A welded iron hoop threaded with nails, on a post — plus a spectral nail loop from the muzzle. |
| Rigged | T3 | `drone_feeder` | +40% fire rate; never reloads | A reclaimed-motor drum feeder clamped on with a steel band, duct tape and exposed wires. |
| Rigged | T4 | `pneumatic_belt_rig` | 5-round bursts; +50% vs Armored | An oversized hopper with a linked nail belt through a gearbox, a pressure gauge, a heavier compressor. |
| Rite | T3 | `nail_of_accounting` | **The Ledger:** +8% per consecutive hit; +0.5%/Corruption | An open ledger chained on a welded reading stand, tally marks, a brass pen. |
| Rite | T4 | `the_audit_comes_due` | +45% dmg, +30% rate; +2 Offerings/kill | Chained ledgers and an iron abacus on a bracket, with one dim dark-red glass eye. |

**Why these read the theme.** Revealed = Corruption made visible; Rigged = the cult's scrapyard
improvisation (Scrap, jank); **Rite** = the game's debt/ledger thesis — bookkeeping as black magic.

### Applied-concept prompts (recorded verbatim — skill §7)

Every image = **this wrapper + the node's ADDITION**, with
`reference_images: ["base_flak_emplacement_b.png"]`. The wrapper:

> THIS IS THE *<tier/branch>* UPGRADE "*<Name>*" (*<effect>*). Keep the emplacement in the reference
> image EXACTLY as it is — the same salvaged nail gun, the same welded field-gun carriage, the same
> shield, the same yard, completely unchanged — and add only one subtle but noticeable change:
> *<ADDITION>*. *[+ the shared style block from `../README.md`]* Close three-quarter isometric view,
> lower camera angle (yaw 45 / pitch ~30), tight and dramatic, single hexagonal platform, orthographic
> feel, pure black background.

| Node | ADDITION (the changing part) |
|---|---|
| `rapid_cycling` | a salvaged ratchet-and-flywheel cycling gear bolted to the gun's receiver, an extra coiled air line, and a short strip of queued iron nails feeding into the breech. Chipped ochre-yellow and greasy steel, hand-crimped with wire. So it reads as the same tower, just faster-cycling. |
| `whispering_nails` | a bundle of long iron nails bound with bare copper wire hangs from a welded hook on the gun shield, the nail heads and the gun's coils now carry a faint violet psychic sheen, a few nails float slightly above the crate, and thin ghostly open-mouthed whisper shapes trail toward the barrel. The violet is a quiet underglow, not a blaze. |
| `nails_that_remember` | a welded iron hoop threaded all around with long iron nails and bound with copper wire now hangs on a welded steel post on the gun shield, the violet sheen is a little deeper, and a thin closed loop of translucent spectral nails arcs from the muzzle back down toward the nail crate, leaving a faint trailing after-image. |
| `drone_feeder` | a salvaged electric nail-drum feeder clamped onto the gun's receiver with a welded steel band, duct tape and a spinning feed drum, driven by a small reclaimed fan motor, exposed dangling wires, fed from an oil drum of iron nails. Industrial grey and rust-orange, cobbled together and clattering. |
| `pneumatic_belt_rig` | a linked disintegrating belt of iron nails snakes from an oversized salvaged metal hopper through a belt-drive gearbox into the receiver, with a round brass pressure gauge and a heavier greasy compressor replacing the old bottle. Chipped ochre-yellow paint, oil-stained rusted steel, patched with scrap plate. |
| `nail_of_accounting` | an open ledger book with pages crowded with dense tally marks sits chained flat on a welded iron reading stand bolted to the carriage, a slim brass pen resting across it, a few nail heads stood up in rows beside it like tally strokes, and thin red tally-mark sigils spiralling faintly up the barrel. |
| `the_audit_comes_due` | a heap of chained-together closed ledgers and an iron abacus of wooden counting beads is mounted on a welded steel bracket on the carriage, a single vast unblinking dark-red eye of dim light glows quietly beneath the lean-to above the gun, loose coins and paper receipts spill from a split canvas sack, and thin golden threads are drawn upward from the nail crate as if being counted. |

### Module-reference prompts (verbatim)

Same skeleton for all seven, with the part swapped in:

> Clean, sharp image-to-3D reference of ONE isolated salvaged *<machine part | cult object>*:
> *<PART>*. *[+ "It is a bolt-on module for a cult field-gun emplacement: heavy rusted steel, chipped
> ochre-yellow paint, greasy and improvised."]* Show ONLY this part, whole, fully visible, centred on a
> plain flat neutral mid-grey background with a small margin. No hexagon, no ground, no scenery, no
> other objects, no characters. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light, no warm
> golden cast, no coloured rim light, no dramatic shadows. Maximum sharpness: crisp hard edges, clean
> readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow. No text, no UI.

| Node | PART |
|---|---|
| `rapid_cycling` | a RATCHET-AND-FLYWHEEL CYCLING GEAR — a toothed iron ratchet wheel with a flywheel on a short axle, a small greasy gearbox and a hand-crank lever, all hand-crimped together with wire and welded onto a short flat steel mounting bracket, with a short strip of iron nails feeding out of it. |
| `whispering_nails` | a BUNDLE OF LONG IRON NAILS bound tightly together with bare copper wire and hung from a short welded iron hook on a small flat steel mounting bracket — a nail-charm fetish. |
| `nails_that_remember` | a WELDED IRON HOOP RING with long iron nails threaded around its rim and bound with bare copper wire, fixed on a short welded steel mounting post and bracket — a hanging nail-ring talisman. |
| `drone_feeder` | a CRUDE ELECTRIC NAIL-DRUM FEEDER — a cylindrical sheet-metal feed drum mounted on a small reclaimed electric fan motor, clamped with a welded steel band and duct tape, with a short drive belt, exposed dangling wires, and a flat steel mounting bracket underneath. |
| `pneumatic_belt_rig` | an OVERSIZED METAL AMMUNITION HOPPER with a LINKED IRON NAIL BELT snaking out of it through a small belt-drive gearbox, a round brass pressure gauge on top, and a flat steel mounting bracket underneath. |
| `nail_of_accounting` | an OPEN LEDGER BOOK with pages dense with hand-scratched tally marks, chained flat onto a small welded iron reading stand with a slim brass pen resting across it, the stand on a flat steel mounting bracket. |
| `the_audit_comes_due` | a HEAPED CLUSTER OF CHAINED-TOGETHER CLOSED LEDGERS and an IRON ABACUS of wooden counting beads, piled and chained on a welded steel mounting bracket, with a single large dark-red dimly glowing glass eye set among the books. |

---

## Reference

- Base tower concepts (a/b/c, all 11 towers): [`../README.md`](../README.md)
- The built asset, its measurements and the pipeline: [`../../../towers/README.md`](../../../towers/README.md)
- Skill: `.ziva/skills/create-tower-asset/SKILL.md`
- Full roster & per-node effects: [`../../../../TOWERS.md`](../../../../TOWERS.md)
