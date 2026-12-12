# Growth footprint baseline — how far does a run's road actually travel?

**Measured 2026-12** with [`scripts/balance/growth_footprint.gd`](../../scripts/balance/growth_footprint.gd)
(`class_name GrowthFootprint`), 10 seeds × 20 boss waves (waves 10 → 105), no combat.

    var probe := GrowthFootprint.new()
    probe.carpet_towers = true      # model a real, tower-filled board
    var report: Dictionary = probe.run_suite([1, 7, 48, 57, 117, 163, 4242, 12345, 424242, 4624212], 20)

Seeds: `1, 7, 48, 57, 117, 163, 4242, 12345, 424242, 4624212`.

## Why this exists

The multi-biome plan (`ROADMAP.md` §16) needs to know **how big a run's territory is and how fast its
frontier travels**, because a district field has to be sized against those numbers. Path LENGTH is not
the answer: the walk deliberately coils (S-hook modes, a loop-back score term, and the H3 separation
rule), so a 200-hex road occupies a ~35-hex-wide patch.

Two quantities are reported per wave, both in hexes:

- **main** — lane 0's spawn hex distance from the Sanctum.
- **reach** — the farthest spawn end of ANY lane. A fork lane does **not** start at the frontier: it
  branches off lane 0 near the Sanctum (`FORK_MAX_JOIN_INDEX`, measured join index 1–14) and extends
  outward from there, so it often out-reaches the main lane.

## The board shape matters, and the empty map is the WRONG model

Two runs, same seeds, same growth code — only the board differs:

| | empty map | ramped tower carpet |
|---|---|---|
| reach at wave 10 | 7.3 | 10.5 |
| reach at wave 30 | 17.2 | 19.4 |
| reach at wave 85 | 16.4 | 21.6 |
| reach travel per growth (w25→75) | 0.45 | 0.41 |
| main travel per growth (w25→75) | 0.36 | 0.21 |
| first stall (mean) | ~wave 65 | **wave 73** |
| seeds that stall by wave 105 | 10/10 | **9/10** |

The empty map is *more* constrained than a full one: with nothing built, growth is boxed in by its own
H3 separation rule, and the road coils tighter. Towers **push the road outward** — they block the clean
route near home, so the search falls back to the condemnation pass, which may clear obstacles and
therefore reaches ground the clean pass cannot. The ramped carpet (2 towers/wave from the spawn end,
capped at 220 — a real run carpeted ~198) is the faithful model and is what the sizing below uses.

## The ramped-carpet series (mean of 10 seeds)

| wave | main | reach | reach→centroid | drift cap | lanes | path hexes | path chunks | stalls |
|---|---|---|---|---|---|---|---|---|
| 10 | 10.5 | 10.5 | 7.5 | 24.0 | 1 | 34 | 4 | 0 |
| 15 | 11.0 | 11.0 | 9.2 | 23.3 | 1 | 49 | 4 | 0 |
| 20 | 11.3 | 14.3 | 8.7 | 21.0 | 1 | 60 | 4 | 0 |
| 25 | 16.0 | 17.4 | 10.9 | 19.5 | 1 | 70 | 4 | 0 |
| 30 | 17.4 | 19.4 | 12.3 | 18.0 | 2 | 78 | 4 | 0 |
| 35 | 19.3 | 20.1 | 12.9 | 17.5 | 2 | 88 | 4 | 0 |
| 40 | 17.5 | 18.3 | 10.7 | 16.5 | 3 | 95 | 4 | 1 |
| 50 | 15.5 | 18.0 | 11.2 | 16.5 | 3 | 117 | 4 | 1 |
| 60 | 17.0 | 19.4 | 12.4 | 17.0 | 3 | 143 | 4 | 2 |
| 65 | 18.1 | 21.1 | 12.3 | 16.9 | 3 | 153 | 4 | 3 |
| 70 | 19.1 | 22.0 | 12.9 | 16.7 | 3 | 163 | 4 | 3 |
| 75 | 18.1 | 21.5 | 12.8 | 16.8 | 3 | 175 | 4 | 4 |
| 80 | 18.2 | 21.7 | 12.7 | 16.8 | 3 | 175 | 4 | 6 |
| 85–105 | 16.9 | ~21.6 | ~12.8 | 16.8 | 3 | 175 | 4 | 9 |

## What this means for district sizing

1. **The run's territory is small: ~35 hexes across, reach ~20 hexes from the Sanctum.** It reaches
   that size by wave 30 and then mostly wanders inside it. A district field is therefore sized in
   tens of hexes, not hundreds.
2. **Pin the Sanctum's core district as a DISC of radius ~12–14.** Reach passes 12 between waves 15
   and 20 and 14 by wave 20–25, so that is where a first crossing lands — late enough that the
   opening is unambiguously city, early enough to be a beat inside a normal run.
3. **A lattice spacing of ~16–20 then puts 4–6 districts inside the run's reach**, so an endless run
   cycles through the district set rather than repeating one. Wider spacing (38, 48) never crosses
   within 20 boss waves — the road simply cannot travel that far.
4. **The drift cap is NOT the limiter.** It is exceeded in only 5 of 200 samples, so the existing
   containment term does not need relaxing to let a run travel; the terrain does that.
5. **`reach→centroid` stays ~11–13 against a cap of ~17**, so the frontier is not being pushed back
   by the drift penalty either.

## The limiter is the growth stall, and it is PRE-EXISTING

Past ~wave 73 (mean) on **9 of 10 seeds**, `generate_extension_candidate` exhausts its falls back —
clean → lower overlap min → shorter extension → condemn → **`skip_growth`** — and the commit adds NO
hexes. From then on the path is frozen: no new ground, no new overlap hexes, no new objectives, no
district change. `path hexes` flatlines at 175 and the error log fills with *"no valid candidate found
after 600 tries; skipping growth"*.

This is not caused by towers and not caused by biomes: the empty-map run stalls too (earlier, ~wave
65). It is the road eventually boxing itself in, and H3 separation is a hard constraint that is never
relaxed by design.

**`tests/test_growth_condemnation.gd::test_05` does not catch it**: it asserts 12 growths on a fully
carpeted map, and 12 growths is wave ~70 — right before the stall begins. The guard is correct and its
subject is real; it simply stops testing 13 growths short of where the behaviour changes.

**Open question for the roadmap, not a biome blocker:** after the stall, an endless run's ground has
stopped changing. That may be acceptable (the map is full), or it may want a designed answer — but the
biome slice must be built so it *works inside the growth window* (waves 10–75) and degrades honestly
after it, rather than assuming growth never stops.

## Chosen sizing (what the measurement settled)

| Tunable | Value | Why |
|---|---|---|
| `core_radius` | **12** | Bounded from both sides: at least the initial 18-hex path's own reach (~10–11, or a seam would cut the Sanctum's neighbourhood on wave 1), and small enough that reach passes it at wave 15–20 rather than at the end of the run. |
| `lattice_spacing` | **14** | Also bounded from both sides. Large enough to read as a place (at default zoom the view is ~12 hexes tall, so a 14-hex cell fills most of a screen), small enough that several fit in the outer band: at 18 hexes of spacing a run saw exactly ONE district outside the city; at 14 it sees three or four of the ~13 places inside its reach. |
| `site_jitter` | **0.28** | Organic boundaries, while keeping a hex's nearest site inside the 3×3 cell neighbourhood (exactness, not approximation). |

Measured on the resulting map (`tests/test_district_map.gd`, 6 seeds): **13 places inside a run's reach**,
boundary share **16–20%** of the hexes within radius 20, and every hex inside 12 of the Sanctum wears the
core district.

One content consequence worth naming: with only **two** biomes registered, those 13 places alternate
between the same two, so a run sees the same district several times. The layout supports four or five
distinct districts per run; the catalogue is what has to supply them.

**Updated 2026-12 (four districts).** The catalogue now holds `urban_center` (core) plus
`cooling_basin`, `greenbelt` and `write_off_belt`, and the layout is anchored rather than disc-only:

- **The core is a disc ∪ the run's opening path (±2 hexes).** The disc alone was not enough and this was
  measured, not assumed: over 200 seeds the initial path's spawn end sits **2–17 hexes** from the Sanctum
  (median 14; 62 seeds at 17), so a 12-hex disc left the opening route — and the spawn end the first
  growth extends *from* — in whatever district the lattice rolled (seeds 1 and 12345 opened in the
  Cooling Basin). With the anchors, every seed opens in the city.
- **A run's reach holds 4 districts**, always (min over 20 seeds), and the largest single same-district
  cluster is **33.5%** of the reach on average, worst 75% (`test_district_map.gd::test_06`). The old
  "no two adjacent SITES share a district" rule was retired: with six lattice neighbours and a
  four-district pool it is unsatisfiable by any order-independent rule, and it had only ever passed
  because the catalogue held two districts.
- **The growth bias** (`PathGenerator._score_candidate` term 5, arrival-only, `SCORE_DISTRICT_NEW_GROUND`
  30) moves the first crossing from **2.75 growths to 1.00** over the 12 seeds the guard samples, at a
  measured cost of **6.48 vs 6.98** overlap hexes per growth. One seed crosses one growth later with the
  bias on, which the guard allows explicitly: the bias reorders which route is chosen, so a single growth
  of jitter is the cost of it being a tie-breaker rather than a rule
  (`test_district_growth_bias.gd`).

## Frame cost of the district layer (2026-12)

Measured with `run_scene` + `speed: true`, before and after, on identical inputs (see [`COMPLETED.md` §16.4 "Stutter"](COMPLETED.md#164-stutter-panning-and-the-growth-moment-2026-12-measured)). The district lookups are the one place the layer touches a per-frame path, so the numbers that
matter are: **`HexGrid.hex_distance` 5,479 calls/frame → single digits**, and **`BiomeData.hash_hex` 18,426
calls/frame → a few hundred**. The camera pan went from 12 FPS (1% low) / 284.7 ms worst to 66 FPS / 24.7 ms,
and the growth commit's own cost is ~1 ms of reveal halo plus a search that the shipped game pays at the
preview intermission (27-45 ms, once per five waves) rather than at the commit.
- **The seam is a band**, not a line: `MapBalanceData.seam_mix_percent = 35` of boundary hexes draw the
  neighbouring district's ground *and palette* (display biome), while the district a hex BELONGS to stays
  exact for identity queries. Verified in pixels with
  [`graphics_generation/districts/capture_districts.gd`](../graphics_generation/districts/capture_districts.gd).

## Re-baseline after the bias (2026-12)

The bias changes every seed's route, so the scaling harnesses were re-run. Measured on this machine, same
session, in this order:

| Tree | `test_integration.gd::test_12` (wave 45, 3 lanes, 3× speed) |
|---|---|
| **before this workstream** (tracked changes stashed) | **18.77 ms** (sim 17.23) — already over the 16.67 ms budget |
| growth bias OFF, everything else on | 20.32 ms (sim 18.58) |
| district affinity OFF, bias on | 21.40 ms (sim 19.60) |
| everything on | 21.04 ms (sim 19.41) |

Two findings, both worth stating plainly:

- **That perf assertion was failing before districts existed.** It encodes a real product budget (60 fps at
  3× speed on a wave-45 three-lane board), and the pre-change tree does not meet it either — so nothing
  here can be blamed on the district work, and "make it pass" is a separate piece of performance work on
  the combat loop.
- **The district work costs that scenario ≈ +2.3 ms (≈12%).** The growth bias's route accounts for most of
  it (bias off: 20.32 vs 21.40 with it on); the affinity's contribution is inside the ±0.5 ms spread
  between processes. The scenario fights 85 units against 57 T4 towers, so a route that runs the lane
  closer to more of them costs real time — this is a map-shape effect, not per-tick overhead in the new
  code (the reveal field, the claims sync and the director's weighting all run at growth time, once per
  boss wave).

`DirectorSimulator` (100 waves × 4 profiles, seed 1337) re-run after the change: **all profiles fair**,
leaks 34 / 2 / 15 / 20 for `all_nail_gun` / `balanced` / `all_revealed` / `all_rigged` — the same shape the
harness reported before, because it runs **unclaimed** ground and the affinity is inert there
(`test_district_affinity.gd::test_03` asserts that inertness directly).

## Reproducing

The harness prints the markdown above plus a `crossings` table (first crossing wave per candidate
lattice spacing). It is deterministic: the same seeds give the same table, byte for byte.
