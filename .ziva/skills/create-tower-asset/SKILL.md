---
name: create-tower-asset
description: Use when authoring or replacing the 3D model of a cult tower in cultists-vs-capitalists — a base emplacement plus one bolted-on module per upgrade node — from the tower concept art, using Ziva's AI image-to-3D generator. Covers the base+module contract, the hex/height budgets and the growth ladder, concept and reference prompts, model generation, derived maps, the AuthoredTowerModels registry and its anchor table, mounting in TowerView with a loud fallback, opting a tower into aiming (the measured muzzle bearing), the rendered palette icon, the capture harness and the guard tests. The Hexed Nail Gun is the worked example.
---

# Authoring an authored tower

Replaces the **procedural** tower (`scripts/world/placeholder_models.gd`) with a real authored asset,
one tower at a time, from the concept art in `graphics_generation/concepts/towers/`.

Read first, in this order:

- **`graphics_generation/towers/README.md`** — the worked example (Hexed Nail Gun): measurements, the
  registry, the traps. Written by doing it.
- **`graphics_generation/concepts/towers/hexed_nail_gun/README.md`** — the concept + prompt record.
- **`create-biome-tile`** — the same image-to-3D pipeline for terrain; §3/§4/§5 are shared verbatim.
- **`create-3d-asset`** — the general per-asset skill (budgets, textures, verification doctrine).
- **`create-tower-type`** — the tower's *data* (TowerData + 7 UpgradeNodes + `TOWERS.md`). A tower
  asset must match the tower the data describes.

**Why image-to-3D and not hand-modelling:** a tower needs believable surface detail at a small scale,
and the generator bakes that from a concept render in one call. Blender remains the right tool for
*fixing* an upstream artifact (decimating, unwrapping).

---

## 1. The shape: a base, plus modules bolted on

**A tower is ONE base GLB plus ONE small module GLB per upgrade node.**

```
T1  = base
T2  = base + rapid_cycling
T3  = base + rapid_cycling + <branch>_t3
T4  = base + rapid_cycling + <branch>_t3 + <branch>_t4
```

This is the whole point: an upgrade **builds on** the base model instead of being a new tower. It is
also the cult's own vocabulary — it does not build, it *ropes salvage onto what it found* — so a module
arriving with its own welded mounting bracket reads as intentional rather than as a bolted-on mistake.

**Never generate one model per tier.** A T4 is a T1 that has grown, and the player must be able to see
the T3 tell under the T4.

```mermaid
flowchart LR
    A["Concept art<br/>concepts/towers/&lt;id&gt;/"] --> B["Base reference<br/>generate_image (stripped)"]
    A --> C["Module references<br/>generate_image (one part each)"]
    B --> D["generate_3d_model<br/>→ tower_&lt;id&gt;.glb"]
    C --> E["generate_3d_model<br/>→ tower_&lt;id&gt;_&lt;node&gt;.glb (x7)"]
    D --> F["derive_tower_maps.gd<br/>normal + ORM"]
    E --> F
    F --> G["Register in<br/>AuthoredTowerModels.TOWERS"]
    G --> H["TowerView mounts base<br/>+ owned modules"]
    H --> I["Verify: capture_tower.tscn,<br/>render_icons.tscn, guard test, run_scene"]
```

---

## 2. Budgets — read them from code, never from memory

| Rule | Value |
|---|---|
| Footprint | **1 hex.** Geometry inside the **0.866** apothem (`HexMath.HEX_SIZE = 1.0` is centre-to-corner). The shared fit caps the model's XZ bounding **circle** against `fit_radius` (0.83), so rotation cannot defeat it. |
| Height | **`HexMath.TOWER_MAX_HEIGHT = 1.5`, measured from z = 0 UP.** Aim the top state at **≤ 1.45**. Depth below 0 is free and is not counted. |
| Grounded | Base bottom at **Y = 0**; the fit puts it there regardless. |
| Facing | The camera never orbits (yaw 45, pitch 35). Mount `yaw = PI * 0.25` to present a Blender **−Y front**. |
| Material | Metallic **0** — `main.tscn` has no reflection source, so a metallic surface renders black. |
| Growth | The base is built **low (~1.00)** so the modules can grow the emplacement toward the cap. T1 ≈ 1.00 → T4 ≈ 1.20–1.45. |

`fit_into_hex` has **two terms and the smaller wins**: height (`target_height / size.y`) and the width
cap (bounding circle vs `fit_radius`). A **tall** tower is height-bound; a **wide** model is
width-capped and comes out short — so pick the reference for the shape you want. The boot line says
`WIDTH-CAPPED` when the width bound.

---

## 3. Step 1 — concepts, and the two references

Generate the concepts into `graphics_generation/concepts/towers/<tower_id>/`. **Base first, then decide
the base take, then the node concepts** — every node concept uses the chosen base take as its
`reference_images`, and says so in its prompt ("Keep the emplacement in the reference image EXACTLY as
it is … and add only one subtle but noticeable change"). The shared style block lives in
`concepts/towers/README.md`; keep its **"NEVER medieval masonry, NEVER clean or mass-produced"** clause.

Then generate the **two kinds of generation input**, both on a plain neutral background with **flat,
even, neutral light** (the generator bakes the reference's lighting into the albedo — a dramatic warm
key makes a permanently gold model):

| File | Job |
|---|---|
| `assets/generated/tower_ref_<id>.png` | The **base**, whole, as one object. Strip the hex plinth, the fence, the tarp, the neighbours and all ground — a concept is a *whole scene* and the generator will model the scene. |
| `assets/generated/tower_mod_ref_<id>_<node_id>.png` | **One added part per node**, alone, centred, with a short welded mounting bracket. |

For each upgrade node, work out **what physical object carries the tell**. A node whose tell is purely
an aura ("a faint violet underglow") still needs a *physical* carrier — a nail-charm bundle, a hoop —
or it cannot be a module at all. The aura rides on top as emissive tint.

⚠️ **A 768² concept can be too big to pass as a `reference_images` input.** The node concepts reference
the chosen base take, and the tool caps a reference at **1,500,000 base64 chars** — a detailed 768² PNG
runs ~1.0–1.15 MB → ~1.45–1.53 M chars, so it fails *intermittently*: one take passes, its neighbour
fails with `reference_images[0] is 1529376 base64 chars; max 1500000`. Fix rather than re-roll:
downscale the reference to 512² (`Image.load_from_file` → `resize(512, 512, INTERPOLATE_LANCZOS)` →
`save_png`) and point every node call at that copy. It costs nothing visible and cannot fail.

⚠️ **Provenance is a hard rule.** Record every prompt verbatim next to the concept
(`concepts/towers/<id>/README.md`), with the tool args. The original concept prompts for this project
were lost and had to be reconstructed. Do not repeat that.

---

## 4. Step 2 — the models

### FIRST, force every reference through the importer

**`generate_3d_model` cannot read a reference PNG Godot has not imported, and it fails by TIMING OUT:
silently, minutes later, nothing written and no error.** A freshly `generate_image`d PNG has no
`.import`. Fix: run any `execute_script` that `load()`s the references — the editor replies *"made sure
the editor imported …"* — and only then generate. The same applies to the **derived maps** (§5).

```
generate_3d_model: name "tower_<id>",           image "tower_ref_<id>.png"
generate_3d_model: name "tower_<id>_<node_id>", image "tower_mod_ref_<id>_<node_id>.png"
```

Requires the **3D Model Generator set to AI (cloud)**. With it set to Blender (local) the tool is
absent, and **a chat's tool surface is fixed when the chat begins** — switching needs a NEW CHAT.
2–4 minutes each; expect ~40k tris and a 4096² baked albedo, one mesh, grounded at y = 0.
**Downscale the albedo to 2048² before shipping** — the shipped standard since 2026-12
(`graphics_generation/README.md` rule 8): LANCZOS in place, clear the `.ctex` + `.md5`, re-import.

A second failure mode: *"could not download or save it (TimeoutError)"* — billed, no file. Re-run it.
Do not re-run a model merely because its texture looks missing: the texture can flush a minute later.

---

## 5. Step 3 — surface maps and import

```
derive_tower_maps.gd: set work_size if you like, then run_all() via execute_script
```

It is **registry-driven**, so it derives the base and every module of every registered tower. It derives
the normal and ORM **from the albedo itself** (never a separate height source, or the two disagree).

Then **force another import pass** for the new PNGs. A derived map with no `.import` makes
`ResourceLoader.exists()` false, the material silently skips it, and **every tower renders flat** with
nothing in the log. The guard test §9 exists because that happened.

**Texture import settings: match the shipped tiles** — albedo `compress/mode=2` (VRAM), normal and ORM
`mode=0` (lossless), `normal_map` unset. Do not "improve" this to BC7 in isolation: diverging from the
11 shipped tiles is a bigger problem than the size it saves. If build size becomes the driver, change
**all** authored assets together, and consider `work_size = 512` first — 1024² on a ~0.8-unit object is
already ~10x over-sampled.

---

## 6. Step 4 — register the tower

ONE entry in `scripts/world/authored_tower_models.gd` (`TOWERS`). Everything the tower needs — the GLB,
its three textures, the fit, and the module anchor table — lives in that one entry, so a re-taken model
cannot leave a stale side file pointing at the previous take.

```gdscript
"<tower_id>": {
    "glb": ".../models/tower_<tower_id>.glb",
    "albedo": "..._texture_20250901.png", "normal": "..._normal.png", "orm": "..._orm.png",
    "target_height": 1.00,   # the T1 base height
    "fit_radius": 0.83,      # the hex inradius, pulled in a hair
    "yaw": 0.7853981634,     # PI * 0.25 — presents a Blender -Y front
    "aim_forward_deg": 141.8, # OPTIONAL, measured: rotate the emplacement toward what it fires at (§7a)
    "modules": {
        # id = the UpgradeNode id. `height` is the module's DESIRED WORLD HEIGHT: its own scale is
        # derived from it, so a re-taken module GLB cannot arrive at the wrong size.
        "<node_id>": {"glb": "...", "albedo": "...", "normal": "...", "orm": "...",
                      "height": 0.34, "at": Vector3(0.0, 0.58, 0.24), "yaw": 0.7853981634},
    },
},
```

Nothing else changes: `AuthoredTowerModels` fits the base with the same `fit_into_hex`/`bake_parts` the
tiles and the Sanctum use ("fits in one hex" keeps exactly ONE definition), and lands a module by its
**own base-centre** on the anchor. A missing GLB returns `{}` and the procedural tower stays, loudly.

---

## 7. The anchor table — find it on a render, do not guess

Anchors are in the tower's **FITTED local space**: grounded at Y = 0, centred on the hex, base height =
`target_height`. So a re-take of the raw GLB at different units does not invalidate them.

To place a module you must know **where the thing you are bolting onto is**. Do not reason about it from
the GLB's numbers — put it on screen:

1. Set `SHOW_AXES := true` in `capture_tower.gd` and run it. It draws +X (red), +Y (blue) and +Z
   (green) poles on the first tower, so you can read the model's local axes off the plate.
2. Read the base's features against those poles, pick `at`, `yaw` and `height` for each node.
3. Re-run with `SHOW_AXES := false` and judge the ladder.
4. Iterate. Aim for: **each module breaks the silhouette** (so it is legible at gameplay zoom), never
   floats, and the T4 states reach ~1.2–1.45 so the tower visibly grows.

`capture_tower.gd` prints `top` and `half-diag` per state — a state over the cap or outside the hex says
so in one line before you look at the picture.

### 7a. Facing — the muzzle bearing (opt-in, per tower)

A tower that shoots should point at what it shoots. That is **opt-in**: add

```gdscript
"aim_forward_deg": 141.8,
```

to the tower's registry entry and `TowerView` trains the emplacement onto the bearing of the last enemy
it damaged. **Omit the key and the tower never rotates** — most of the roster has no barrel to point (a
tithe box, a ritual circle, an altar), and turning one would be wrong.

**Measure it; do not guess.** Profile the *fitted* base and read the mean XZ direction of its topmost
vertices — that is the muzzle. Raise the height floor band by band (`0.85`, `0.92`, `0.97` of the
height) and check the value converges; if it keeps drifting, the barrel is not the tallest thing and
the heuristic needs hand-checking against the `capture_tower` render. It is reported in degrees as
`atan2(z, x)`.

Sanity check the number: a model whose front is Blender's −Y (→ Godot +Z) mounted at `yaw = PI * 0.25`
should measure **≈ 90° + 45° = 135–142°**, which is what the Hexed Nail Gun did (141.8°).

Two facts about the turn, both deliberate:

- **The WHOLE emplacement rotates, not just the mount** — the authored base is one baked mesh, so there
  is no separate turret to turn. That is exactly why every state's bounding circle must stay inside the
  hex apothem at *any* heading; `test_10` asserts it.
- It turns **smoothly and rate-limited** (`TowerView.AIM_TURN_RATE_DEG`, short way round), driven off
  `_process` wall-clock scaled by `SimClock.speed_multiplier`. **Never** drive it from `SimClock.tick`:
  aiming is a *visual*, and the simulation must stay deterministic and replay-identical.

---

## 8. Step 5 — the palette icon

```
render_icons.gd / .tscn → assets/generated/icons/tower_<id>.png
```

Renders each registered tower's T1 base from the game camera on the badge's own dark ground, under the
key/ambient read out of `main.tscn`. `PlaceholderIcons.get_tower_icon` prefers it and draws the tinted
border on top; without it the procedural drawing stays. **Re-run it whenever a base is re-taken** — an
icon against a retired model take is silent drift.

---

## 9. Step 6 — verify (never skip)

**Guard test:** `tests/test_authored_tower_models.gd` is **registry-driven** — it iterates `TOWERS` and
reads the real assets **through the registry** (a hardcoded path stays green against a retired take). It
asserts, and you should keep all of it true:

1. every base and every module GLB loads;
2. the base is grounded at Y ≈ 0 and **inside the hex on its ACTUAL VERTICES** (an AABB corner is
   usually empty space);
3. base and every base+module state are **under `MAX_HEIGHT`**;
4. the triangle budget holds;
5. the **surface stack is wired** (albedo + normal + ORM, metallic ≤ 0.10);
6. the authored and procedural stacks are **exclusive** — never both visible;
7. **only owned modules are visible**, driven by `unlocked_upgrade_ids` — the case the exclusive T3
   fork makes load-bearing;
8. the **branch marker** follows the branch;
9. the **build ghost** is the authored base;
10. every state stays inside the hex **at any heading** (aiming rotates the whole emplacement);
11. **aiming hits what it shoots at** — the transform is checked against the *engine's* rotation of the
    model's measured muzzle vector, so a sign error cannot pass;
12. the turn is **progressive and rate-limited**, not a snap;
13. a tower with **no bearing never rotates**.

**Capture:** `capture_tower.tscn` — the ladder and each branch at T4, under game lighting. Bump
`BUILD_TAG` on every rebuild (`view_image` caches by path).

**Then `run_scene` the real game** and actually build one: `B` → `1–9` / click to inspect → `Enter` →
click a hex. Confirm it places, renders, opens its panel and throws no errors. Note that the camera's
zoom is **wheel-only** (`_unhandled_input`), so `Input.action_press("camera_zoom_in")` will not zoom
it — place the tower near the camera focus if you want a close look.

---

## 10. Traps, collected

0. **A fresh reference PNG has no `.import` and the 3D call then times out silently.** §4. This is the
   first thing to check whenever the generator "is down".
1. **A fresh derived map has no `.import` either**, so the material skips it and the tower renders flat.
   §5. Forcing an import pass fixes it; the guard test is what notices.
2. **The first run after clearing the import cache always fails.** Run it again.
3. **A wide reference gives a wide, short model.** Pick the reference for the silhouette you want.
4. **An instantiated GLB root is a leak.** `Node` is not reference-counted — `free()` it after baking.
   Skipping this leaked 32 resources and failed the suite with every assertion green.
5. **`Node3D.look_at` needs the node in the tree.** `add_child` first, or the render is from the wrong
   angle with no error.
6. **The module material is SHARED by every instance.** Never tint it per tower — use the per-instance
   branch ring instead, or one tower's colour bleeds across the board.
7. **One integrated object, not a diorama.** The concept art is a *scene* (a whole hex of fence, tarp,
   lamps, rubble); the asset is *one emplacement*. A tower that needs a paragraph to explain where each
   part came from is still a scene. This is the correction that sank the first tower pass.
8. **Do not give the cult corporate hardware.** Sleek, mass-produced, military-grade kit is the
   *enemy's* aesthetic (`DESIGN_BIBLE.md` §7). Take a real weapon's *mass and pose*, build it from
   salvage.
9. **Do not darken a model to match the tiles, or restyle tiles to suit a model.** Match the concept at
   its own value; judge by measurement (mean RGB — is it warm, R > G > B? — p95, and p5–p95 spread).
10. **`mv` will not overwrite a file.** Rename superseded takes rather than deleting them.
11. **Bump `BUILD_TAG`** on every capture.
12. **Never aim off the simulation tick.** The turn is a visual; putting it in `SimClock.tick` would
    put it in `command_log`/replays and break determinism. Read the goal from the *damage* signal
    (`_on_tower_damaged_enemy` already has both the tower and the enemy), never by re-selecting a
    target in the view.
13. **Aims per SHOT, not continuously** — the goal is set when the tower damages something, so an idle
    tower holds its last bearing instead of snapping back or hunting. That is intended.

---

## 11. Promoting the next tower — the checklist

1. Concept: base takes into `concepts/towers/<id>/`, pick one, then the 7 node concepts on it.
2. References: `tower_ref_<id>.png` + 7 × `tower_mod_ref_<id>_<node_id>.png`, flat neutral light.
3. **Force an import pass** on the references.
4. `generate_3d_model` × 8 (base + 7 modules).
5. `derive_tower_maps.gd` → **force an import pass** on the 16 derived maps.
6. Add the `TOWERS` entry: fit + the module anchor table.
7. `capture_tower.tscn` with `SHOW_AXES := true` → read the axes → set the anchors → `SHOW_AXES := false`
   → iterate until every state is in budget and the ladder visibly grows. The same run also prints an
   **aim sweep** (four bearings, driven through the real `TowerView` API).
8. If the tower shoots, **measure its muzzle bearing** (§7a), add `aim_forward_deg`, and re-run the
   capture to check the sweep.
9. `render_icons.tscn` → the palette icon.
10. `run_tests` on `tests/test_authored_tower_models.gd`; then `run_scene` and build one in the game.
11. **Give it an idle entry.** One row in `scripts/world/tower_idle_animation.gd` (`base`, per-module,
    and a `scan` only if it has a muzzle) — see `graphics_generation/idle/README.md` for the amplitude
    budget and the capture rig. `tests/test_tower_idle_animation.gd` fails an authored tower with no
    entry, so a new model cannot ship as the only still thing on the board.
12. Update `graphics_generation/towers/README.md` (the record). This is **art, not data**: do not touch
    the `.tres` files or `TOWERS.md`.

Registering a tower is **idempotent and additive**: the ten towers not yet authored keep rendering
procedurally, because `TowerView` falls back loudly when `AuthoredTowerModels` has no entry.
