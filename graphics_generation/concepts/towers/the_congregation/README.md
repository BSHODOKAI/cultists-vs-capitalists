# The Congregation — base + upgrade-path concept art (fresh pass, 2026)

The cult's **blocker tower**: it must sit directly **adjacent to the path** and summons robed cultist
bodies onto the road hex to physically body-block the enemy. It is the one tower whose *product* is
bodies, and its three upgrade branches drag it in three very different directions — so this pass
generated **three candidate base directions** before committing to one, on the reasoning that the base
has to host all three branches without already looking like one of them.

Generated 2026 · `generate_image` (kind `sprite`, finish `smooth`, 768×768).

> **The .gdignore note (same as `../chanting_choir/`):** `graphics_generation/concepts/` is
> `.gdignore`d — art here is **never imported** — so the generator is fed the byte-identical working
> copies under `assets/generated/`, and the PNGs in *this* folder are the **record**.

---

## 1. The tower, and the problem the base has to solve

| | |
|---|---|
| Placement | **adjacent to the path** (`range_hexes = 1`) — the only tower with a placement constraint |
| Job | summons `summon_count = 2` cultist **blockers** (60 HP, 2 Kinetic/s) onto the adjacent path hex; resummons 10 s after death |
| Constraint | the *blockers* are separate units that live **on the road** — they are not part of the tower's hex |

Two consequences fell out of that and drove the whole design:

1. **The tower is the place the bodies are called FROM, not the wall itself.** The hex shows the
   *gathering that summons*, so the hero read is a **preacher and a congregation**, and the summoned
   bodies appear out on the lane on their own.
2. **The base must be neutral.** T3/T4 are exclusive, and the three branches are tonally miles apart
   (martyrs / picket line / flesh-ledger), so the base is the *constant* — a bare, unbranded
   congregation at a salvaged roadside pulpit — and every branch is a **thing bolted onto its frame**.

## 2. Three directions were generated, one was taken

The three hero takes live here; the taken one was then closed in on. The rejected two are kept as the
record of the options (they remain valid if this direction is ever revisited).

| File | Direction | Why it was or wasn't taken |
|---|---|---|
| `base_sermon_pulpit_a.png` / `base_sermon_pulpit_b.png` | **TAKEN — the roadside sermon:** a salvaged drum-and-bench pulpit, one hooded preacher with raised arms, a kneeling ring of six around a painted summoning sigil, twin banner poles, a bus-shelter frame and a lifted turnstile woven into the ring. | Most literal "congregation" read (preacher + flock); best **module anchors** (banner poles, shelter frame, pulpit, bench); pre-empts **none** of the three branches — the flock is bare and neutral. |
| `alt_direction_brazier_a.png` | a central oil-drum **fire barrel** belching a red-orange smoke column, the ring kneeling around it. | Strong silhouette, but the hero becomes a *fire* that is nowhere in the tower's data, it collides with `fever_shrine`'s heat/candle identity, and a smoke plume is not modellable geometry. |
| `alt_direction_barricade_a.png` | a packed ring of **standing** cultists leaning on a chain-link-and-turnstile **barricade**. | The best *mechanical* read (a wall of bodies = a barricade) — but it already looks like the **Rigged** branch's Picket Line, so it pre-empts a branch instead of hosting it. |

### Prompt — take `a` (verbatim)

> Isometric 3/4 view (orthographic feel, matching yaw 45 / pitch 35) of a single hexagonal platform
> standing alone on a pure black background. A scrappy occult cult's improvised emplacement, built by
> occupying abandoned modern urban infrastructure — the subject is a STREET-CORNER SUMMONING: a crude
> roadside PULPIT made from a rusted steel oil drum and a bolted salvaged bus-stop bench, an open
> grimoire on its lectern and a caged sodium work-lamp clamped above it; ONE tall hooded cultist
> PREACHER stands at the lectern with both arms raised in summoning; before the pulpit, gathered on
> their knees in a packed inward-facing arc, six hooded cultists in long stained robes bearing white
> eye-sigils on the back, arms raised toward the pulpit, around a great hand-painted white-and-red
> SUMMONING SIGIL chalked and sprayed on the stained concrete; two tall telescopic banner poles with
> hanging narrow red cult banners rise from the ring; behind the pulpit the galvanised steel frames and
> glassless panels of a salvaged BUS SHELTER and a lifted rusted TURNSTILE arm are woven into the ring.
> This is ONE tight emplacement on one hex — do not add extra figures, tents, buildings or scattered
> scenery. *[+ the shared style block from `../README.md`]* Square composition, centered hero view.

### Prompt — take `b` (verbatim, **the working base**)

Same subject, under the take-`b` framing, with
`reference_images: ["res://assets/generated/congregation_base_sermon_a.png"]`:

> Close three-quarter isometric view, lower camera angle (yaw 45 / pitch ~30), tight and dramatic, the
> subject dominating the frame. Single hexagonal platform, orthographic feel, pure black background. A
> scrappy occult cult's improvised emplacement of occupied abandoned urban infrastructure — the subject
> is a STREET-CORNER SUMMONING: a crude roadside PULPIT made from a rusted steel oil drum and a bolted
> salvaged bus-stop bench, an open grimoire on its lectern with a caged sodium work-lamp clamped above
> it; ONE tall hooded cultist PREACHER stands at the lectern with both arms raised in summoning; before
> the pulpit, gathered on their knees in a packed inward-facing arc, six hooded cultists in long
> stained robes bearing white eye-sigils on the back, arms raised toward the pulpit, around a great
> hand-painted white-and-red SUMMONING SIGIL chalked and sprayed on the stained concrete; two tall
> telescopic banner poles with hanging narrow red cult banners rise from the ring; behind the pulpit
> the galvanised steel frames and glassless panels of a salvaged BUS SHELTER and a lifted rusted
> TURNSTILE arm are woven into the ring. This is ONE tight emplacement on one hex — do not add extra
> figures, tents, buildings or scattered scenery. *[+ the shared style block]* Warm golden key light
> from upper-left, deep near-black shadows, faint cool ambient. Hand-built and improvised, NEVER
> medieval masonry, NEVER clean or mass-produced. Highly detailed game asset, painterly realism.

### Alternative-direction prompts (verbatim)

Both used the take-`a` framing + the shared style block; only the SUBJECT changed.

**`alt_direction_brazier_a.png`**
> … the subject is a SUMMONING BRAZIER CIRCLE: a rusted steel oil-drum FIRE BARREL burning at the
> centre of a great hand-painted white-and-red summoning sigil chalked and sprayed on the stained
> concrete, thick red-orange smoke and sparks curling upward from the drum; around it a tight
> inward-facing ring of six hooded cultists in long stained robes kneeling shoulder to shoulder with
> arms raised toward the fire; two tall telescopic banner poles with hanging narrow red cult banners
> rise from the ring; a heavy rusted iron grate lies flat at the ring's edge, a salvaged glassless BUS
> SHELTER steel panel leans against the ring with a lifted rusted TURNSTILE arm propped beside it, and
> dripping votive candles ring the sigil. …

**`alt_direction_barricade_a.png`**
> … the subject is a BARRICADE RING: a packed closed ring of eight hooded cultists in long stained
> robes standing shoulder to shoulder, hands resting on and reaching over a salvaged BARRICADE woven
> from a laid-down galvanised chain-link fence panel, two cast-concrete kerb blocks and a lifted rusted
> TURNSTILE arm, all lashed together with wire and duct tape; the standing ring leans inward over a
> great hand-painted white-and-red summoning sigil chalked and sprayed on the stained concrete, with
> dripping votive candles ringed around it; two tall telescopic banner poles with hanging narrow red
> cult banners rise from the ring; a splintered wooden crate and a rusted red propane cylinder sit at
> the ring's edge. …

---

## 3. The upgrade paths — one addition, on the same emplacement

**The rule:** the emplacement is *the same tower*. Every image keeps the base **exactly** (its prompt
names the reference image and says so) and adds **one subtle but noticeable change** that reads the
node's effect and flavour. Each node will also get an **isolated module reference**
(`tower_mod_ref_the_congregation_<node_id>.png`) for the 3D generator — *only the added part*, centred,
flat neutral light, on a short welded mounting bracket — so the model is a bolt-on object, not another
whole scene.

### The branch divergence (the design question this pass had to answer)

| Branch | Doctrine | The flock becomes… | Physical signature |
|---|---|---|---|
| **Revealed** | eldritch / void / blood | **martyrs** — they detonate into Void and then rise as ghosts | a bolted **reliquary** of bones and ash → opened into a **chained bier** trailing wraiths. Violet. |
| **Rigged** | overvolted / scrapyard / jank | a **picketed union** — the flock **rises to its feet** into a standing picket line with its own shield wall and a siren, facing down the corporate Pinkertons | **standing pickets** holding **placards** (a suited boss struck out in red) and beaten-together **shields** → a hand-cranked **siren**, a gantry strike banner and a picket captains' stand. Orange, hazard-striped. |
| **Rite** | power bought with the Corruption meter | **an offering of flesh** — the wall is *paid for in bodies* | a **sacrifice block** with a driven cleaver and a body-tally board → a **hook rail** with a shrouded bundle and a **butcher's beam scale**. Crimson, bureaucratic. |

These are deliberately *not* three flavours of one object: a reliquary, a picket line and an abattoir
share no silhouette. That is exactly why the **base is bare** — the divergence lives entirely in the
seven bolt-on modules, and the neutral preacher-and-flock reading survives under all of them.

| Branch | Tier | Node | In-game effect (`TOWERS.md` §8) | The added object (the module) |
|---|---|---|---|---|
| Shared | T2 | `bigger_flock` | summons up to 3 blockers; +30 HP each | **The recruit muster.** A washing line of spare robes, hoods and stoles strung between the banner poles, and a heap of new kit on the concrete — folded corrugated breastplates, padded canvas jackets, sandbags, a bundle of iron palings, rope — with a spare hooded figure propped on a stake among it. *(variant `…_v2_muster_posts` = three iron mustering posts with plates, corrugated sheets and sandbags strapped on.)* |
| Revealed | T3 | `devoted` | blockers **detonate for 40 Void** in radius 1 on death | An **iron reliquary**: a riveted ossuary box of martyr bones and ash, bolted to the shelter frame, its lid bearing a violet void sigil that breathes a dim glow. |
| Revealed | T4 | `martyrs_chorus` | fallen blockers **rise as ghosts** for 8 s (10 Psychic/s) | The reliquary **opened into a chained bier** with a violet void-ash thurible, and three translucent hooded **wraiths** rising out of it. |
| Rigged | T3 | `picket_line` | blockers get **riot shields** (+100% HP, −30% damage taken) | **The flock rises into a standing picket line:** four cultists are now **on their feet** across the ring's front — two holding up **placards** (a white eye-sigil above a white-suited boss struck through in red), two carrying improvised **shields** (a dented road sign, corrugated iron) with hazard bars — under a cloth **strike banner** between the poles. |
| Rigged | T4 | `union_strike` | blockers **taunt** enemies into melee and **slow 30%** | **The strike is called:** the standing picket line holds; a hand-cranked cast-iron **siren** on a scaffold post behind it, a big **strike banner** on a gantry overhead, **hazard tape** strung between the pickets' placards, and a crate as a picket captains' stand with a bell, spare placards, mugs and a battery box. |
| Rite | T3 | `paid_in_flesh` | +1 blocker; +0.4% blocker HP per Corruption; +1 Corruption/kill | **The sacrifice block:** a chopping block bound with iron, a big rusted **cleaver** driven into it, a captive-bolt stunner and a leather gauntlet, a stained canvas **apron** hung on the frame, and a hooked iron **body-tally board** with a tin box. |
| Rite | T4 | `audit_of_the_flock` | +1 blocker, +60% blocker HP; +2 Corruption/kill | **The flock is weighed and counted:** a rusted **hook rail** across the frame with a **shrouded bundle** hanging from it, a **butcher's beam scale** (a wrapped bundle on one pan, chained ledgers on the other), a taller **body-tally frame**, chained ledgers, a strongbox, spilled coins and one dim dark-red glass eye. |

### Applied-concept prompts (recorded verbatim — skill §7)

Every image = **this wrapper + the node's ADDITION**, with
`reference_images: ["res://assets/generated/congregation_base_ref.png"]`. The wrapper:

> THIS IS THE *<tier/branch>* UPGRADE "*<Name>*" (*<effect>*). Keep the emplacement in the reference
> image EXACTLY as it is — the same salvaged drum pulpit with its open grimoire, the same lone hooded
> preacher with both arms raised, the same six kneeling hooded cultists and painted white-and-red
> summoning sigil on the concrete, the same twin telescopic banner poles with narrow red cult banners,
> the same galvanised bus-shelter frame and lifted turnstile arm — completely unchanged — and add only
> one subtle but noticeable change: *<ADDITION>*. Hand-built and improvised, NEVER medieval masonry,
> NEVER clean or mass-produced; warm golden key light from the upper left, deep near-black shadows,
> faint cool ambient; wet reflective concrete, votive candles, red and violet spray sigils. Close
> three-quarter isometric view, lower camera angle (yaw 45 / pitch ~30), tight and dramatic, single
> hexagonal platform, orthographic feel, pure black background.

#### Round 1 (Revealed shipped as-is; T2/Rigged/Rite superseded — see §3a)

| Node | ADDITION (the changing part) |
|---|---|
| `bigger_flock` *(superseded)* | a TALL WELDED IRON CANDELABRA, a salvaged steel post carrying a wrought-iron candelabra of three thick dripping consecrated candles all burning with warm flame, bolted to the frame beside the pulpit, with a bundle of folded spare grey cult robes, a coil of rope and a heap of loose white candles at its foot — one candle lit for every soul newly sworn to the wall, so the muster of the flock has visibly grown. |
| `devoted` | a SALVAGED IRON RELIQUARY, a riveted iron ossuary box of martyr bones and grey ash welded shut and bolted against the bus-shelter frame beside the pulpit, its lid bearing a deep violet void sigil that breathes a faint violet glow, with a few small bone charms on the frame above it and pale ash spilled at its foot. The devotees are already dead and burning. Quiet — a dim underglow, not a blaze. |
| `martyrs_chorus` | the reliquary opened into a CHAINED IRON BIER, a heavy rusted iron thurible of violet void-ash burning on chains above it, and THREE THIN TRANSLUCENT HOODED WRAITH FIGURES in spectral shrouds rising up out of the open box trailing faint violet ectoplasm; the violet glow across the concrete deepens a little. The martyrs rising, not an explosion. |
| `picket_line` *(superseded)* | a RACK OF SALVAGED RIOT SHIELDS leaning against the shelter frame beside the pulpit — three battered tall shields beaten out of a dented road sign, a steel shelter panel and a sheet of scrap plate, hand-painted with white eye-sigils and crudely striped red-and-white hazard bars, lashed to a short scaffold-tube rack with wire and duct tape. Improvised, not military hardware. |
| `union_strike` *(superseded)* | a SALVAGED HAND-CRANKED INDUSTRIAL SIREN, a rusted cast-iron air-raid siren with a small hand crank, standing on a tall scaffold-tube post beside the pulpit, with a crude hand-painted placard on a stick lashed to the post, a line of red-and-white hazard tape strung through the kneeling ring, and a tangle of bare wire and a small salvaged battery box at the post's foot. The strike has been called. |
| `paid_in_flesh` *(superseded)* | an IRON FLESH-TALLY FRAME bolted beside the pulpit — a flat rusted steel board on a short post chalked with dense rows of crude body-shaped tally strokes in red and white chalk, a row of heavy iron butcher's hooks hanging below it each with a small paper tag on string, and a battered tin coin box at its foot. The congregation has begun settling its account in bodies rather than coin. |
| `audit_of_the_flock` *(superseded)* | a heavy BUTCHER'S BEAM SCALE hanging from a welded iron gallows arm beside the pulpit, one pan loaded with a chained stack of closed ledgers and the other with a bundle of scrap; below it a taller iron tally frame crowded with body-shaped chalk tally strokes and two rows of iron hooks with paper tags, standing among a chained heap of closed ledgers, a battered tin strongbox and scattered spilled coins, with one small dark-red glass eye glowing dimly in the heap. The flock is counted twice and charged for both. |

#### Round 2 (T2 shipped; the Rigged pair superseded by Round 3)

| Node | ADDITION (the changing part) |
|---|---|
| `bigger_flock` — **variant B, SHIPPED** (`…_v3_recruit_line`) | NEW RECRUITS ARE MUSTERING — a sagging WASHING LINE strung between the two banner poles above the kneeling ring, hung with four spare grey cult robes, two spare hoods and a pair of stoles; and on the concrete below it a heap of newly salvaged kit laid out ready: folded corrugated-iron breastplates, padded canvas chest jackets, a stack of filled sandbags, a bundle of short iron palings tied with twine and a coil of rope, with a spare hooded figure of sacking and grey robe propped upright on a stake among them. More bodies for the wall, and the kit to make them last longer. |
| `bigger_flock` — variant A (`…_v2_muster_posts`) | THREE IRON MUSTERING POSTS driven into the concrete in a short row at the ring's outer edge — three squat rusted iron stakes, each with a salvaged steel plate, a sheet of corrugated iron and a strapped bundle of sandbags wired to it, a crudely painted white cult eye-sigil on each plate, and a short length of chain and a spare hood hung on each — a standing place marked out and armoured for each body the congregation will send into the street. |
| `picket_line` | THE PICKET LINE HAS FORMED — four salvaged PICKET PLACARDS on rough wooden sticks planted in a line across the ring's outer edge, each board hand-painted with a crudely daubed white cult eye-sigil above a crude white-suited businessman figure struck through with a bold red cross; a long hand-painted cloth STRIKE BANNER with a white cult sigil lashed between the two banner poles above the kneeling ring; and beside the pulpit a rack of four improvised SHIELDS leaning on a short scaffold-tube stand — a dented road sign, a bus-shelter steel panel, a sheet of corrugated iron and a plate of scrap steel, hand-painted with white cult sigils and crudely striped red-and-white hazard bars, lashed on with wire and duct tape. Striking cultists with beaten-together street gear — improvised, never military hardware. |
| `union_strike` | THE STRIKE HAS BEEN CALLED — a salvaged HAND-CRANKED CAST-IRON INDUSTRIAL SIREN on a small hand crank standing on a tall scaffold-tube post beside the pulpit; a big hand-painted cloth STRIKE BANNER with a white cult sigil and a bold red cross strung on a scaffold gantry over the kneeling ring; a line of red-and-white hazard tape strung through the cultists from the post; and at the post's foot a salvaged wooden crate used as a picket captains' stand, with a small brass hand bell, a stack of spare placards, tin mugs, a coil of rope and a small salvaged battery box with a tangle of bare wire. A whole union hall's worth of scrapyard gear, cobbled together and loud. |
| `paid_in_flesh` | A CRUDE SACRIFICE BLOCK beside the pulpit — a heavy salvaged wooden chopping block bound with iron bands, a large rusted butcher's CLEAVER driven upright into its top, a rusted captive-bolt stunner and a thick leather butcher's gauntlet laid beside it, and a stained canvas apron and a coil of butcher's twine hanging from a hook on the frame above; in front of the block a flat rusted iron TALLY BOARD on a short post chalked with dense rows of crude little body-shaped tally strokes in red and white chalk, with a row of heavy iron hooks and a battered tin coin box below it. The congregation is paying for its wall in flesh — dread, appetite and debt, quietly sinister, no gore. |
| `audit_of_the_flock` | THE FLOCK IS BEING WEIGHED AND COUNTED — a heavy rusted iron HOOK RAIL across the bus-shelter frame with four big iron meat hooks, one carrying a shrouded canvas-wrapped bundle; below it a butcher's BEAM SCALE hanging from a welded iron gallows arm, one pan loaded with a shrouded canvas-wrapped bundle and the other with a chained stack of closed ledgers; and beside it a tall iron tally frame crowded with body-shaped chalk tally strokes and two rows of iron hooks with paper tags standing in a chained heap of closed ledgers, a battered tin strongbox and scattered spilled coins, with one small dark-red glass eye glowing dimly in the pile. The congregation pays by the body and is billed for it twice — dread and greedy bookkeeping, no gore. |

#### Round 3 (shipped — the Rigged picket line stands up)

The one thing still wrong with the Rigged branch was its **posture**: a picket line is people *on
their feet*, and round 2 still had the flock on its knees with placards planted in the concrete. The
rework puts **four pickets standing upright** across the ring's front — plainly taller than the
kneeling ring behind them, which is exactly what makes the branch read at gameplay zoom.

| Node | ADDITION (the changing part) |
|---|---|
| `picket_line` | THE FLOCK HAS RISEN TO ITS FEET INTO A PICKET LINE — FOUR MORE hooded cultists in stained robes now STANDING UPRIGHT, on their feet, in a short shoulder-to-shoulder picket line across the front of the ring, standing tall and facing outward, plainly taller than the kneeling ring behind them: the two outer pickets each hold up a large salvaged PICKET PLACARD on a rough wooden stick — a board hand-painted with a crudely daubed white cult eye-sigil above a crude white-suited businessman figure struck through with a bold red cross — and the two inner pickets each carry a tall beaten-together SHIELD, one a dented road sign and one a sheet of corrugated iron, hand-painted with a white cult sigil and crudely striped red-and-white hazard bars; a long hand-painted cloth STRIKE BANNER with a white cult sigil lashed between the two banner poles above the whole gathering; and a spare placard and a plate of scrap steel leaning on a short scaffold-tube stand beside the pulpit. Striking cultists with beaten-together street gear — improvised, never military hardware. |
| `union_strike` | … AND KEEP THE PICKET LINE: four hooded cultists STANDING UPRIGHT on their feet in a shoulder-to-shoulder picket line across the front of the ring, two holding up large salvaged picket placards (a white eye-sigil above a white-suited businessman struck through in red) and two holding tall beaten-together signs of a dented road sign and corrugated iron with red-and-white hazard bars — and THE STRIKE HAS BEEN CALLED: a salvaged HAND-CRANKED CAST-IRON INDUSTRIAL SIREN on a small hand crank standing on a tall scaffold-tube post just behind the standing picket line; a big hand-painted cloth STRIKE BANNER with a white cult sigil and a bold red cross strung on a scaffold gantry over the picket line; a line of red-and-white hazard tape strung between the pickets' placards; and at the foot of the siren post a salvaged wooden crate serving as a picket captains' stand, with a small brass hand bell, a stack of spare placards, tin mugs, a coil of rope and a small salvaged battery box with a tangle of bare wire. A whole union hall's worth of scrapyard gear, cobbled together and loud, the pickets standing firm on their feet. |

**Why these read the theme.** Revealed = Corruption made visible (the dead-devotee box, then the
martyrs physically rising); **Rigged = the cult as a picket line** — striking cultists with beaten-together
shields and a stolen siren, standing up to the corporate Pinkertons, which is the game's own class
conflict (scrappy cult vs branded corporation) made literal on one hex; **Rite = the debt thesis paid
in bodies** — the tower's own flavour text (*"settled up in bodies rather than coin"*, *"counted twice
and charged for both"*) turned into a butcher's block, a hook rail and a beam scale. Bookkeeping as
black magic, and appetite as the price.

### 3a. Retakes (rounds 2 and 3 — five nodes reworked on the user's direction)

The first pass shipped a Revealed branch that landed, and three that did not read clearly enough; a
fourth fix (the Rigged posture) followed in round 3. All **seven** superseded takes are kept here
prefixed `superseded_` (not deleted), per the Hexed Nail Gun precedent.

| Node | What was wrong | The retake |
|---|---|---|
| `bigger_flock` | The candelabra read as *misc scenery*, not "more and tougher blockers". | Two takes generated: **the recruit muster** (SHIPPED — the washing line of spare robes + a heap of new kit and a hooded stand-in makes "more bodies, better kitted" unmistakable) and **the muster posts** (kept as the alternative — three armoured standing places, but it merges with the ring's fence and reads muddy). |
| `picket_line` | A rack of shields alone read as generic "improvised armour"; the **union** angle was missing. | The picket line: planted placards, each with a suited boss struck out in red, plus a strike banner — union vs Pinkertons on sight, shields demoted to the shield wall they are. |
| `union_strike` | The siren alone was a single prop; it did not read *"the strike has been called"*. | Siren + strike banner + hazard tape through the ring + a picket captains' crate (bell, placards, mugs). It now reads as an organised strike, not a noise machine. |
| `paid_in_flesh` | A tally board with meat hooks read as bureaucratic bookkeeping, not **flesh**. | A sacrifice block: a bound chopping block, a driven cleaver, a captive-bolt stunner, a gauntlet and a hung apron — the abattoir read — with the body-tally kept underneath. |
| `audit_of_the_flock` | The scale and ledgers read as an audit but not as *bodies*. | A hook rail with a **shrouded bundle** hanging from it, and a second shrouded bundle on the scale pan. Now the audit is visibly counting *people*. |
| `picket_line` *(round 3)* | Placards planted in the concrete while the flock **knelt** — but a picket line is people *standing*. | **Four standing pickets** across the ring's front, holding the placards and shields themselves, plainly taller than the kneeling ring behind them. |
| `union_strike` *(round 3)* | The kneel-plus-props read carried over from round 2. | Same standing picket line, with the siren, gantry banner, hazard tape and captains' crate arranged *behind and through* the standing line. |

### A recorded trap from this pass

**A 768² take can exceed the `reference_images` base64 limit.** Take `b` is 1,147,032 bytes →
**1,529,376** base64 chars, over the tool's **1,500,000** limit, so every node generation failed with
`reference_images[0] is 1529376 base64 chars; max 1500000`. Take `a` (1,086,523 B → 1,448,697) passed.
**Fix:** a downscaled **512²** copy, `assets/generated/congregation_base_ref.png` (551,005 B → 734,676),
generated by `Image.load_from_file` → `resize(512, 512, INTERPOLATE_LANCZOS)` → `save_png`, and used as
the reference for all node takes. Re-scaling a reference for the generator costs nothing visible;
failing 7 calls costs minutes. (Also now recorded in the `create-tower-asset` skill, §3.)

---

## 4. Decisions taken here (do not relitigate without evidence)

| Decision | Because |
|---|---|
| **The sermon/pulpit direction**, not the brazier or the barricade. | Only it hosts all three branches; the barricade already reads as the Rigged Picket Line, and the brazier's fire hero is not in the tower's data (and collides with `fever_shrine`'s heat/candle identity). |
| The base shows the **congregation that summons**, not the wall it summons. | Blockers are separate units on the *path*; the tower hex is the place they are called from. |
| **Six kneeling cultists + one preacher** in the base. | The tower's identity *is* a crowd, and the ring has to read as a congregation at gameplay zoom. The ring is **not** a count of the summoned blockers (those are 2 → 3 → 5 and live on the road); it is the constant. |
| **A branch may add figures only when the figure IS the branch's tell.** | The "more blockers" nodes are *told* (more robes on the line, a stand-in on a stake, a tally board, a scale) rather than growing the ring, so the base stays a stable read and the extra bodies stay where they actually are — on the lane. The **Rigged** branch is the deliberate exception: a picket line *is* people standing, so its module adds the standing pickets. The one figure T2 adds is the sack-cloth stand-in, which is explicitly not a person. |
| **Posture differentiates the flock per branch: Rigged rises, Revealed and Rite stay kneeling.** | The congregation kneels to pray and to offer; only *striking* is something you do standing. It gives the three branches three different silhouette heights — free legibility at gameplay zoom — and it is why the Rigged rework was worth two extra passes. |
| The **Rigged** branch is a **union picket line** (striking cultists vs corporate Pinkertons), not generic improvised armour. | The game's whole class conflict is scrappy cult vs branded corporation; the picket reads the tower's own faction theme, and the placard's struck-out suited boss says "Pinkerton" with no text at all. |
| The **Rite** branch is an **abattoir** (block, cleaver, hook rail, scale), not a ledger alone. | "Paid in flesh" / "audit of the flock" is about *bodies*, and the first pass showed only the accounting. Grim, but **no gore** — shrouded bundles, hooks and a stained apron, per `DESIGN_BIBLE.md` (dread, not splatter). |
| **No `aim_forward_deg`.** | There is no muzzle. The tower has no weapon; the preacher's raised arms are not a barrel to train, and rotating a ring of kneeling figures would read as the crowd sliding round the hex. Contrast the Hexed Nail Gun (one barrel, trains). |
| Base to be built **low** (≈1.00 of the 1.5 cap) with the **banner poles** as the vertical hero. | The modules bolt onto the frame and the poles must have room to grow the emplacement toward the cap; a T4 has to read as a built-up T1. |
| Concepts are generated at **768²**, the working base reference at **512²**. | §3's trap. |

---

## 5. Status

- **Concept art: DONE** (this folder) — 4 base takes (1 taken, 2 alternatives + the chosen pair) and
  **7 node applied concepts** (T2/T3/T4 per branch), after a round-2 rework of T2, Rigged and Rite and
  a round-3 rework that put the Rigged picket line **on its feet**. T2 shipped as the **recruit muster**
  (`…_v3_recruit_line`); the muster-posts take is kept as the alternative.
- **The tower is AUTHORED (2026).** Base + 7 module GLBs, derived normal/ORM maps, the rendered palette
  icon and the `AuthoredTowerModels.TOWERS` entry all ship; the 13 guard tests cover it. Measurements,
  the ladder and the traps are recorded in [`../../../towers/README.md`](../../../towers/README.md).
- **Its summoned MOBS are authored too (2026).** The blockers that stand on the lane — one model per
  branch, plus the martyr wraith the Revealed T4 raises — are their own asset set and their own
  concept/prompt record: [`../../blockers/README.md`](../../blockers/README.md).
- **Still procedural?** No — `TowerView` mounts the authored base and the modules the instance owns
  (`unlocked_upgrade_ids`).
- **Build-weight note — PRUNED (2026).** The *design* intermediates of this pass (the two base takes,
  the base ref, the two direction alternatives and the 11 applied node concepts — **37 files, ~21 MB**)
  were generated into `assets/generated/` because that is where `generate_image` writes. Their **record
  copies live here**; the `assets/generated/` copies have been **deleted**, as the Choir's were —
  everything under `res://assets/generated/` ships in an export. What remains there for this tower is
  exactly `tower_ref_the_congregation.png` and the seven `tower_mod_ref_the_congregation_*.png`, which
  are the committed generation INPUTS. (`congregation_base_ref.png`, cited in §3's trap, is a casualty
  of that prune — re-create it from the base take here if the node concepts ever need re-generating.)
- **NOT yet done — deliberately, pending sign-off:** the clean single-subject reference
  (`assets/generated/tower_ref_the_congregation.png`), the seven isolated module references, the eight
  GLBs, the derived maps, the palette icon and the `AuthoredTowerModels.TOWERS` entry. The working
  concept copies in `assets/generated/` are **kept for those steps** and should be pruned at the end of
  the pipeline, as the Choir's were (`../../../towers/README.md` §Status).
- The tower still renders **procedurally** (`PlaceholderModels`) until the models land.

## Reference

- Base tower concepts (a/b/c, all 11 towers): [`../README.md`](../README.md)
- The pipeline, budgets and traps: `.ziva/skills/create-tower-asset/SKILL.md`
- The built assets and their measurements: [`../../../towers/README.md`](../../../towers/README.md)
- Full roster & per-node effects: [`../../../../TOWERS.md`](../../../../TOWERS.md) §8
- Tone/voice: `res://DESIGN_BIBLE.md`
