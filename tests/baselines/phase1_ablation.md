# Phase 1 — Scaling Ablation Matrix

Real headless runs, one scaling term flattened per preset. `lift` = mean wave
reached minus baseline (averaged over archetypes balanced, mono_kinetic). Higher lift = that term is
a bigger driver of the death curve.
- Seeds: [1337] | Max wave (cap): 26

## Ranked by survival lift

| Rank | Preset | Mean wave reached | Lift vs baseline |
| --- | --- | --- | --- |
| 1 | no_leveling | 25.5 | +5.0 |
| 2 | no_interval_floor | 25.5 | +5.0 |
| 3 | no_late_ramp | 25.5 | +5.0 |
| 4 | no_rogues | 25.5 | +5.0 |
| 5 | baseline | 20.5 | +0.0 |
| 6 | flat_budget | 17.5 | -3.0 |

## Per-archetype detail

| Preset | Archetype | Mean reached | Median WOD | Deaths | Stalls | Censored |
| --- | --- | --- | --- | --- | --- | --- |
| baseline | balanced | 26.0 | 26.0 | 1 | 0 | 0 |
| baseline | mono_kinetic | 15.0 | 15.0 | 1 | 0 | 0 |
| no_leveling | balanced | 26.0 | -1.0 | 0 | 0 | 1 |
| no_leveling | mono_kinetic | 25.0 | 25.0 | 1 | 0 | 0 |
| no_interval_floor | balanced | 26.0 | -1.0 | 0 | 0 | 1 |
| no_interval_floor | mono_kinetic | 25.0 | 25.0 | 1 | 0 | 0 |
| no_late_ramp | balanced | 26.0 | -1.0 | 0 | 0 | 1 |
| no_late_ramp | mono_kinetic | 25.0 | 25.0 | 1 | 0 | 0 |
| flat_budget | balanced | 10.0 | 10.0 | 1 | 0 | 0 |
| flat_budget | mono_kinetic | 25.0 | 25.0 | 1 | 0 | 0 |
| no_rogues | balanced | 26.0 | -1.0 | 0 | 0 | 1 |
| no_rogues | mono_kinetic | 25.0 | 25.0 | 1 | 0 | 0 |
