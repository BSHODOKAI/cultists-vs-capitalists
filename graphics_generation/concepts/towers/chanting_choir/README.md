# Chanting Choir — base + upgrade-path concept art

The cult's **second authored 3D tower** (after the Hexed Nail Gun). Two things live here:

- the tower's **base** concept (the T1 emplacement), taken from the existing
  [`../concept_tower_chanting_choir_b.png`](../concept_tower_chanting_choir_b.png) concept art, and
- the **seven upgrade-node** concepts, each showing *the same emplacement with one thing added* —
  because an upgrade **builds on** the base model rather than replacing it.

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, 768×768). Every node take was
generated with `reference_images: ["res://assets/generated/choir_base_b.png"]`.

> **Why the node takes reference the copy in `assets/generated/` and not the archived take here:**
> `graphics_generation/concepts/` is `.gdignore`d — art in it is **never imported** — so the
> generator reads the byte-identical copy under `assets/generated/`. The PNGs in this folder are
> the *record*; `assets/generated/` is what the pipeline actually feeds the tools.

---

## 1. The base — a salvaged public-address horn pulpit

The shipped concept (take `b`, the tower's whole-scene art) is a ring of **eight or more** choristers
around a horn pole in a full yard: tarps, lean-to, banners, fences, rails, candles, rubble. Fed
straight to the 3D generator, all of that becomes the model — and a tower that needs a paragraph to
explain where each part came from is a *scene*, not an asset (the correction that sank the first
Nail Gun pass).

The base take keeps the tower's identity and drops the scene: **a horn mast, and the cultists who
sing into it**. Two things carry the identity, and both are load-bearing for the game's data:

| The tell | Why it is in the base |
|---|---|
| The **flared horn cluster** on a standpipe mast | `concepts/towers/README.md`: an *attacker* carries its emitter as the hero mass. The choir's weapon is the sound. |
| **Exactly three hooded choristers** | `chanting_choir.tres` has `starting_members = 3`, and damage is *per member*. The base ships three figures because the tower starts with three members. |

| File | What it is |
|---|---|
| `base_horn_pulpit_a.png` | Centred hero view (take `a`) — the full hex. |
| `base_horn_pulpit_b.png` | **The working base** (take `b`): close, low three-quarter, the horn mast and the three choristers dominating the frame. Every node concept below was generated from this take. |

### Prompt — take `a` (verbatim)

> Isometric 3/4 view (orthographic feel, matching yaw 45 / pitch 35) of a single hexagonal platform
> standing alone on a pure black background. A scrappy occult cult's improvised emplacement, built
> by occupying abandoned modern urban infrastructure — the subject is a SALVAGED PUBLIC-ADDRESS HORN
> PULPIT: a rusted steel standpipe mast rising from a low welded steel plate footing set in cracked
> concrete, carrying a cluster of three mismatched flared horn loudspeakers aimed outward on short
> welded arms, one horn dented and torn at the rim, bare copper speaker cable lashed down the mast
> with wire, a caged sodium work-lamp clamped to the mast; gathered in a tight close arc at the foot
> of the mast, exactly three hooded cultists in long stained robes bearing a red-violet cult sigil on
> the back, mouths open mid-chant, hymn sheets gripped in gloved hands; a small welded iron reading
> stand with clipped hymn sheets, a low cluster of dripping votive candles, loose hymn papers
> underfoot, a rusted red propane cylinder standing beside them. This is ONE tight emplacement — do
> not add extra figures, tents, buildings or fences. *[+ the shared style block from `../README.md`]*
> Square composition, centered hero view.

### Prompt — take `b` (verbatim, the working base)

Same subject and style block, under the take-`b` framing, with
`reference_images: ["res://graphics_generation/concepts/towers/concept_tower_chanting_choir_b.png"]`:

> Close three-quarter isometric view, lower camera angle (yaw 45 / pitch ~30), tight and dramatic,
> the subject dominating the frame. Single hexagonal platform, orthographic feel, pure black
> background. A scrappy occult cult's improvised emplacement of occupied abandoned urban
> infrastructure — the subject is a SALVAGED PUBLIC-ADDRESS HORN PULPIT: a rusted steel standpipe
> mast rising from a low welded steel plate footing set in cracked concrete, carrying a cluster of
> three mismatched flared horn loudspeakers aimed outward on short welded arms, one horn dented and
> torn at the rim, bare copper speaker cable lashed down the mast with wire, a caged sodium work-lamp
> clamped to the mast; gathered in a tight close arc at the foot of the mast, exactly three hooded
> cultists in long stained robes bearing a red-violet cult sigil on the back, mouths open mid-chant,
> hymn sheets gripped in gloved hands; a small welded iron reading stand with clipped hymn sheets, a
> low cluster of dripping votive candles, loose hymn papers underfoot, a rusted red propane cylinder
> standing beside them. This is ONE tight emplacement — do not add extra figures, tents, buildings or
> fences. *[+ the shared style block from `../README.md`]*

### Prompt — the clean single-subject reference (`tower_ref_chanting_choir.png`)

A concept is a **whole scene**; fed straight to the 3D generator the hex, kerbs, rails, lean-to, tarp
and rubble become part of the model. The reference is generated **from take `b`**
(`reference_images: ["res://assets/generated/choir_base_b.png"]`) with every scenery clause removed:

> Convert this concept into a clean, sharp image-to-3D reference of ONE salvaged PUBLIC-ADDRESS HORN
> PULPIT emplacement on a steel mast. Keep the whole emplacement together as one object: the rusted
> steel standpipe mast on its low welded steel plate footing, the cluster of three mismatched flared
> horn loudspeakers on short welded arms, the caged sodium work-lamp on the mast, the bare copper
> speaker cable lashed down the mast, the three hooded cultists in long stained robes with
> red-violet cult sigils standing in a tight arc at the foot of the mast with hymn sheets in their
> hands, the small welded iron reading stand with clipped hymn sheets, the low cluster of dripping
> votive candles, the loose hymn papers underfoot and the rusted red propane cylinder. **Remove
> completely:** the hexagonal display base and plinth, the concrete kerbs and parapets, the pipe
> railings and chain-link fence, the corrugated sheet lean-to, the olive tarp with its sprayed
> sigils, the red banners, the flags, the ground, the puddles, the rubble, the pebbles and every
> other piece of scenery and neighbouring structure. Show ONLY the horn-pulpit emplacement, whole,
> fully visible, vertically centred on a plain flat neutral mid-grey background with a small margin.
> Exactly three hooded figures — no more. Lighting must be **FLAT, EVEN and NEUTRAL**: uniform studio
> light with no warm golden cast, no coloured rim light, no coloured bounce and no dramatic shadows,
> so the subject's own colours read true — weathered grey steel, rust orange, chipped paint, faded
> brown robes, brass. Maximum sharpness: crisp hard edges, clean readable geometry, high micro-detail,
> no blur, no soft focus, no bloom or glow bleed, no painterly softness. No text, no UI, no
> characters beyond the three hooded cultists.

---

## 2. The upgrade paths — one addition, on the same emplacement

**The rule for these:** the emplacement is the *same tower*. Every image keeps the base **exactly**
(its prompt names the base as the reference image and says so explicitly) and adds **one subtle but
noticeable change** that reads the node's effect and flavour.

Each node has **two** images, and they do different jobs:

| Kind | File | Job |
|---|---|---|
| **Applied concept** | `t2_deeper_harmony.png`, `revealed_t3_…`, … (in this folder) | Design sign-off: how the addition reads *on the tower*. |
| **Isolated module reference** | `assets/generated/tower_mod_ref_chanting_choir_<node_id>.png` | The 3D generator's input: **only the added part**, centred, flat neutral light, so the model is a mountable object rather than another whole emplacement. |

Every module reference also asks for a **short welded mounting bracket** (or, for the chorister
modules, a small welded footing plate), so the part reads as *bolted on* rather than floating — the
cult roping salvage onto what it found.

| Branch | Tier | Node | In-game effect | The added object (the module) |
|---|---|---|---|---|
| Shared | T2 | `deeper_harmony` | +2 choir members (3 → 5) | **Two more hooded choristers** on a welded footing plate. |
| Revealed | T3 | `dissonant_hymn` | Stacking Fear (max 5): −6% speed, +3% damage taken per stack | A heavy **rusted iron alarm bell** hung from a welded crossbar, rim smeared with a violet sigil, faint violet underglow in its mouth. |
| Revealed | T4 | `the_unspoken_verse` | At 5 Fear stacks an enemy flees backward 2 s | A larger **cracked iron bell** on its own bracket, mouth split wide, deep violet glow, spectral open-mouthed wraiths trailing out. |
| Rigged | T3 | `bullhorn_array` | +1 range; can hit Air | **Two salvaged megaphone bullhorns** lashed to the mast on a bracket, aimed up and out, wired to a small salvaged amplifier box. |
| Rigged | T4 | `jammer_choir` | Stuns Air and Cybernetic enemies; interrupts Hacker channels | An **illegal jammer rig**: gutted speaker cabinet on a scaffold-tube bracket, stacked amplifiers, whip antenna, coiled ground wire, hazard plate, blue-white interference arcs. |
| Rite | T3 | `the_song_is_billed` | +25% damage, +1 member; +0.4%/Corruption, +1 Corruption/kill | A **salvaged mechanical adding machine** (crank register, paper-tape slot) on a welded shelf, a tin coin box, red tally strokes climbing the mast, **+1 chorister** with a tally board. |
| Rite | T4 | `unspoken_receipts` | +45% damage, +1 member, +1 range; +2 Corruption and +1 Offering/kill | **Receipt tape** spilling from the machine and coiling on the concrete, a chained heap of ledgers and receipt books, a tin strongbox, one dim dark-red glass eye, **+1 chorister**. |

**Why these read the theme.** Revealed = Corruption made visible (a bell that rings dread, then a
bell that breaks open and lets the fear out); Rigged = the cult's scrapyard improvisation (horns in
the sky, an illegal jammer — jank and Scrap); **Rite** = the game's debt/ledger thesis — bookkeeping
as black magic, and the choir's price is paid per hymn.

**The member count is the model's own readout.** `chanting_choir.tres` starts at
`starting_members = 3`; `deeper_harmony` adds 2, and each Rite node adds 1. The base ships **three**
choristers and those modules ship their own, so a player can literally count the choir the damage is
computed from (3 → 5 → 6 → 7).

### Applied-concept prompts (recorded verbatim — skill §7)

Every image = **this wrapper + the node's ADDITION**, with
`reference_images: ["res://assets/generated/choir_base_b.png"]`. The wrapper:

> THIS IS THE *<tier/branch>* UPGRADE "*<Name>*" (*<effect>*). Keep the emplacement in the reference
> image EXACTLY as it is — the same salvaged horn-pulpit mast, the same cluster of flared horn
> loudspeakers, the same three hooded choristers, the same reading stand, candles and hymn papers,
> completely unchanged — and add only one subtle but noticeable change: *<ADDITION>*. Hand-built and
> improvised, NEVER medieval masonry, NEVER clean or mass-produced; warm golden key light from the
> upper left, deep near-black shadows, faint cool ambient; wet reflective concrete, votive candles,
> red and violet spray sigils. Close three-quarter isometric view, lower camera angle (yaw 45 /
> pitch ~30), tight and dramatic, single hexagonal platform, orthographic feel, pure black background.

| Node | ADDITION (the changing part) |
|---|---|
| `deeper_harmony` | TWO MORE HOODED CULTISTS have joined the ring, two extra hooded choristers in stained robes bearing red-violet cult sigils standing shoulder to shoulder with the existing three, hymn sheets held up, their feet on a small welded steel footing plate bolted to the concrete. |
| `dissonant_hymn` | a HEAVY RUSTED IRON ALARM BELL now hangs on a short chain from a small welded iron crossbar bolted to the mast above the choristers, its rim smeared with a violet spray sigil, the inside of its mouth carrying a faint violet psychic underglow, with thin wavering violet sound-ripples curling out of it toward the crowd. The bell is old, dented and salvaged. Quiet and ominous, a dim underglow, not a blaze. |
| `the_unspoken_verse` | a LARGER CRACKED IRON BELL now hangs higher on its own welded bracket on the mast, its side split open in a long crack, its mouth hanging wide and black inside with a deep violet glow, and thin translucent open-mouthed spectral wraith faces trailing out of the crack and drifting down toward the choristers. The violet underglow across the mast and horns deepens a little. Ominous and quiet. |
| `bullhorn_array` | TWO MORE SALVAGED MEGAPHONE BULLHORNS have been lashed to the mast on a short welded steel bracket, aimed upward and outward into the sky, duct-taped and hand-wired to a small salvaged amplifier box clamped just below them, with bare copper wire and a coiled cable hanging down. The extra horns are mismatched and dented, sprayed with a small red sigil. Scrapyard improvising, not mass-produced. |
| `jammer_choir` | AN ILLEGAL SALVAGED JAMMER RIG has been bolted to the mast — a gutted loudspeaker cabinet mounted on a scaffold-tube bracket, a stack of scavenged amplifiers with exposed circuit boards, a tall thin whip antenna rising from it, a coiled ground wire, a red-and-white hazard warning plate, black tape and dangling wires, and thin blue-white electric interference arcs crackling between the terminals. Cobbled together, illegal and improvised, not military hardware. |
| `the_song_is_billed` | a SALVAGED MECHANICAL ADDING MACHINE — a heavy old black-and-brass crank register with round keys and a paper-tape slot — now sits on a small welded steel shelf bolted to the mast, with a battered tin coin box and its coin slot beside it, and thin red tally strokes climbing the mast above them as if every hymn were being counted. ONE MORE HOODED CHORISTER has joined the ring, holding a hymn sheet and a small wooden tally board. Quiet and bureaucratic, quietly sinister. |
| `unspoken_receipts` | a salvaged mechanical adding machine sits on a welded shelf on the mast with a LONG STRIP OF PAPER RECEIPT TAPE spilling out of it and coiling down onto the concrete, a chained heap of closed ledgers and receipt books piled against the mast with a battered tin strongbox beside them, a scatter of loose coins and paper slips around the pile, and a single small dark-red glass eye glowing dimly among the papers. ONE MORE HOODED CHORISTER has joined the ring, reading a sheet. Quiet, sinister, a creditor quietly collecting. |

### Module-reference prompts (verbatim)

Same skeleton for all seven, with the part swapped in:

> Clean, sharp image-to-3D reference of ONE isolated salvaged *<machine part | cult object>*:
> *<PART>*. It is a bolt-on module for a cult horn-pulpit emplacement: heavy rusted steel, weathered
> salvage, improvised and hand-crimped. Show ONLY this part, whole, fully visible, centred on a plain
> flat neutral mid-grey background with a small margin. No hexagon, no ground, no scenery, no other
> objects, no characters. Lighting must be FLAT, EVEN and NEUTRAL: uniform studio light, no warm
> golden cast, no coloured rim light, no dramatic shadows. Maximum sharpness: crisp hard edges, clean
> readable geometry, high micro-detail, no blur, no soft focus, no bloom or glow. No text, no UI.

| Node | PART |
|---|---|
| `deeper_harmony` | a PAIR OF HOODED CHORISTERS in long stained robes with red-violet cult sigils, mouths open mid-chant, hymn sheets gripped in their hands, standing side by side on a short welded mild-steel footing plate. *(no other figures)* |
| `dissonant_hymn` | a HEAVY RUSTED IRON ALARM BELL with a short chain and a small welded iron crossbar mounting bracket, its rim smeared with a faint violet sigil. |
| `the_unspoken_verse` | a LARGER CRACKED IRON BELL with a long split in its side and a short welded steel mounting bracket, its rim and crack carrying a deep violet tint. |
| `bullhorn_array` | TWO MISMATCHED SALVAGED MEGAPHONE BULLHORNS bolted side by side on a short welded steel bracket, aimed upward, with a small salvaged amplifier box, bare copper wire, duct tape and a coiled cable, on a flat steel mounting bracket underneath. |
| `jammer_choir` | AN ILLEGAL SALVAGED JAMMER RIG — a gutted loudspeaker cabinet with a stack of scavenged amplifiers and exposed circuit boards, a tall thin whip antenna, a coiled ground wire, a red-and-white hazard warning plate and dangling wires, on a scaffold-tube mounting bracket. |
| `the_song_is_billed` | a SALVAGED MECHANICAL ADDING MACHINE — a heavy old black-and-brass crank register with round keys and a paper-tape slot — with a battered tin coin box beside it, both standing on a short welded steel shelf bracket. |
| `unspoken_receipts` | a LONG STRIP OF PAPER RECEIPT TAPE coiling out of a small mechanical register, a chained heap of closed ledgers and receipt books, a battered tin strongbox, scattered coins and paper slips, and a single small dark-red glass eye, all on a short welded steel bracket and plate. |

### Retakes (four module references were re-generated)

The first pass produced four module inputs that were wrong in ways only the *render* showed, so the
**reference** was retaken (not the anchor, and not the model's placement):

| Node | What was wrong | The retake reference |
|---|---|---|
| `deeper_harmony` | the two extra choristers arrived in **cream** robes on a charcoal-robed tower — two choirs on one hex | `tower_mod_ref_chanting_choir_deeper_harmony_v2.png`, naming the dark grey-black robes and passing `tower_ref_chanting_choir.png` as `reference_images` |
| `dissonant_hymn` | the bell baked in **lying on its side**, mouth horizontal; a bell must hang mouth-down, and the registry has no pitch to fix it with | `..._dissonant_hymn_v2.png`, asking for the bell hanging **UPRIGHT, mouth down** |
| `the_song_is_billed` | shipped the adding machine **alone, with no chorister**, so the Rite branch's "+1 member" tell vanished from the model | `..._the_song_is_billed_v2.png`, adding one hooded chorister in the base's own robes |
| `unspoken_receipts` | same as above | `..._unspoken_receipts_v2.png`, ditto |

The generator writes a **new** file rather than overwriting, so the retaken models are the `*_2.glb`
takes in `assets/generated/models/` (the registry names those). The superseded first takes were then
**deleted** (~160 MB, and anything under `res://assets/generated/` ships in an export) — the record of
what they were is the table above, not the files.

---

## 3. Decisions taken here (do not relitigate without evidence)

| Decision | Because |
|---|---|
| **No `aim_forward_deg`.** The choir never rotates. | Its emitter is a *cluster* of horns aimed at several bearings at once, and the base is a ring of cultists — there is no single muzzle to point, and a rotating ring of figures would read as the crowd sliding around the hex. Contrast the Nail Gun, which has one barrel and trains onto its target. |
| Base built **low** (`target_height ≈ 0.98` of the 1.5 cap). | The modules have to be able to *grow* the emplacement: T4 states land ~1.25–1.35. A tall T1 would leave the ladder nowhere to go. |
| Three choristers in the base, not eight. | `starting_members = 3`. A base with eight figures would misreport the tower's own damage, and no module could read as "more of them". |
| The scene (tarps, lean-to, banners, fence, rubble) is **stripped at the reference**, not at the take. | The take is the *design sign-off* and may show the yard; the model is one emplacement. Same two-step as the Nail Gun. |

---

## Reference

- Base tower concepts (a/b/c, all 11 towers): [`../README.md`](../README.md)
- The built asset, its measurements and the pipeline: [`../../../towers/README.md`](../../../towers/README.md)
- Skill: `.ziva/skills/create-tower-asset/SKILL.md`
- Full roster & per-node effects: [`../../../../TOWERS.md`](../../../../TOWERS.md)
- Tone/voice: `res://DESIGN_BIBLE.md`
