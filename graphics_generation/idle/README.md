# idle/ — what the authored towers do when nothing is happening

The **idle vocabulary** for the three towers that have authored (image-to-3D) art and the mobs The
Congregation summons: a slow sway on the emplacement, a hinged swing on each upgrade module, a breath
on each blocker, and — for the Hexed Nail Gun — a slow **sentry sweep** of its own front while it has no
target.

**Entry point:** [`scripts/world/tower_idle_animation.gd`](../../scripts/world/tower_idle_animation.gd)
is the whole vocabulary (one table, pure data) and
[`scripts/world/tower_view.gd`](../../scripts/world/tower_view.gd) applies it. The guard is
[`tests/test_tower_idle_animation.gd`](../../tests/test_tower_idle_animation.gd) (14 tests).

## 1. Why it is all whole-object motion

A generated tower GLB is **one baked mesh** — the pipeline joins everything into a single `ArrayMesh` so
a tower is one draw call — so there are no limbs to pose and no `AnimationPlayer` to play. (The Rogue
Entity is the counter-example: it ships a *rigged* GLB with an `idle_loop` clip, because it is a single
humanoid. A tower is seven figures and a bus shelter joined into one surface, so it never will be.)

The objects a view CAN move are therefore: the base emplacement, each mounted upgrade module, and each
summoned blocker token. That is the entire vocabulary, and it is enough — a bell is a pendulum, banners
are a long lever, and a crowd is a sway.

## 2. The three mechanisms

| Mechanism | Where | Why it is like that |
|---|---|---|
| **Per-hex phase** | `TowerIdleAnimation.phase_for_hex` | Towers that never move relative to each other must not move in unison: a skyline that sways as one body reads as a rendering glitch. Uses `hash(hex)` — the usual hand-rolled `(q*73856093) ^ (r*19349663)` collapses a 13x13 patch onto **84** distinct phases where this gives **159** (of 169), and a small patch is exactly where a board is crowded. |
| **Module pivots** | `TowerView._sync_modules` creates a `Node3D` at the module's own `at` and hangs the mesh off it at `-at` | A module's mesh is baked **in the tower's local space**, so the node itself sits at the origin. Rotating it directly would swing the bell around the middle of the hex on a half-metre arm. The pivot puts the hinge where the bracket is. |
| **The sweep rides the aim** | `TowerView._step_aim` writes `_aim_yaw`; the node gets `_aim_yaw + _scan_yaw` | The sweep is an **offset on top of** the trained heading, never a replacement, so it cannot take the gun off a target. `get_aim_yaw()` reports the servo, so the aim contract is unchanged. It is armed by `_since_aim` (reset by `set_aim_world_position`), so a tower that is actually shooting never also scans. |

**Two clocks.** `MainSceneController._process` passes `aim_delta` (`_delta * speed_multiplier`) *and*
`idle_delta` (plain `_delta`, zero while paused). The aim must speed up at 3x; an ambient sway must not —
a tower that fidgets three times as fast reads as a fault, not as life — but it should still freeze with
everything else.

## 3. Amplitudes are a legibility budget, not taste

The default camera is orthographic **size 18 over 648 px ≈ 36 px per hex unit** (`CameraRig` is 7..48), so
a tower is ~36 px tall and a blocker ~20 px. At the closest zoom a player has (7) it is 93 px/unit:

| Where | Amplitude | Reads as |
|---|---|---|
| Base emplacement | 0.5–1.6° | ~1 px at size 7 — felt, not seen |
| A long-lever module (bells, siren, banners) | 7–8° | ~4 px at size 7 — the modules that carry a tower |
| The nail gun's sweep | ±35° | the one idle read that registers at any zoom |
| A blocker mob | 2.6° + 4.5% breath | ~1.4 px + ~2.4 px at size 7 |

The mob is the **smallest** thing animated, so it carries the **largest** amplitudes: a figure the size of
a blocker needs more degrees than a tower to register at all. Its `bob` stays small (0.012) on purpose —
scale grows upward from the feet, where a symmetric bob would push its feet through the tarmac.

## 4. Captures — reading them

`capture_idle.gd`/`.tscn` (editor play button) writes to `captures/` under `BUILD_TAG`. Bump the tag on
every rebuild: `view_image` caches by path.

| Plate | What it answers |
|---|---|
| `<tower>_strip_default` | can you tell the tower is alive while managing a city (size 18)? |
| `<tower>_strip_close` | the same, at the closest zoom the player has (size 7) |
| `nail_gun_sweep` | four bearings across the 26 s sweep |
| `mobs_phases_close` / `_default` / `_inspect` | the mob's pose range at 7 / 18 / inspection zoom |
| `mobs_branches_engaged` | the four branch weights — **inspection zoom deliberately**, see §5 |
| `mobs_ring_live` / `_inspect` / `mobs_engaged_live` | the real arrangement, from a live `TowerView` |

Two rules this harness learned the hard way:

* **A legibility plate must stay inside the camera's own range (7..48).** The first pass shot "close"
  plates at size 1.4 — a magnification the game never has — which made crowded blockers look broken and
  would have justified a fix for a view no player can reach. `INSPECT_SIZE` is still available for
  judging an asset, but no plate taken there may be used to argue something is legible in play.
* **A strip samples a sine at four instants, so sample spacing and a part's period interact.** Four frames
  a quarter-period apart show the whole swing; four frames 0.2 of a period apart show four nearly equal
  poses. The towers use a 0.9 s spacing (which happens to be a quarter of the congregation's 3.6 s base
  sway, so that strip reads); the mobs needed their own `MOB_TIMES` at a quarter of *their* 4.6 s period.
  Every plate prints the pose it drew, so a suspiciously still strip can be told from a still tower.

## 5. What is deliberately NOT here

* **The other eight towers are still.** They render procedurally (no authored GLB) and have no idle entry;
  adding one is a single row in `TowerIdleAnimation.IDLE` and they will breathe. The guard test fails a
  *newly authored* tower with no entry, so a future model pass cannot silently ship the only still tower.
* **The branch weighting on mobs is a nuance, not a readout.** Revealed sways 1.25x a Shared mob, Rite
  0.70x — a fraction of a degree on a 0.55 u figure, which is invisible at every zoom the game has. It is
  kept and tested because it stops the four branch mobs from being byte-identical in pose, but
  `mobs_branches_engaged` is shot at inspection zoom precisely so nobody mistakes it for a game read.
* **Blockers crowd into a clump at size 7, and that is intended.** They stand shoulder to shoulder on one
  path hex — that is what a wall of bodies body-blocking the lane looks like — and the ring radius
  (0.22 engaged / 0.28 idle) has been unchanged since the procedural token. Seen at inspection zoom it
  looks like a pile; seen at any zoom the game has, it is a rank on the lane.

## 6. Verifying it live

`verify_live.gd`/`.tscn` (editor play button, ~14 s) is the check that the *running game* feeds the idle
clock: it instances the real `scenes/main.tscn`, funds the run with `debug_start_*`, builds towers through
the real player commands, stands blockers on the lane, and samples every view twice, 1.5 s apart. It prints
`PASS: 3/3 towers advanced their idle clock AND changed pose`, plus each mob HP label's scale — which must
read `1.000`, because a label that inherited the token's breath would pulse its text (see §7).

## 7. Traps

* **A blocker's HP label is a SIBLING of its token, not its child.** The token is scaled by its breath, and
  a `Label3D` parented to it would pulse in size every few seconds. `TowerView._blocker_label_container`
  holds the labels; `test_11` fails if they are ever re-parented.
* **Shared materials cannot be tinted per instance.** An idle *emissive* pulse is therefore impossible on
  authored geometry (the material is shared by every tower of the type). Only `_branch_ring`, the wraith
  material (duplicated per token) or a purpose-built per-view node may be pulsed.
* **Amplitudes are capped and guarded** (`MAX_BASE_TILT_DEG` 3, `MAX_MODULE_TILT_DEG` 9,
  `MAX_BLOCKER_TILT_DEG` 8 — the *sum* of the standing sway and the engaged lurch, since they use
  different periods and can peak together — `MAX_OFFSET` 0.04, `MAX_BREATH` 0.06, `MAX_SCAN_DEG` 45). A
  tuning pass cannot quietly turn an idle loop into a shaking tower.
* **Every term is a sine**, so `t = 0` is exactly the rest pose and nothing carries a constant offset into
  where a tower stands. Variety comes from per-axis *periods* and the per-hex phase, never from a phase
  shift inside one axis.
