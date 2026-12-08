# Upper-Limit (Wall) Probe

Real headless combat via `BalanceBaseline.run_run`, high ceiling MAX_WAVE=120, 
wall-clock budget 240 s (elapsed 145.3 s). Seeds: [1337].

`died @ Wn` = found the wall. `time_capped` = outran the budget (NOT a survival;
wall unknown). `not_run` = budget was already exhausted before it started.

| Archetype | Outcome | Wall (wave) | Reached | Bosses | Growths | Max towers | Cause |
| --- | --- | --- | --- | --- | --- | --- | --- |
| naive | death | 6 | 6 | 0 | 0 | 3 | lives_depleted |
| mono_electric | death | 25 | 25 | 4 | 2 | 18 | boss_leaked |
| rite_gambler | death | 38 | 38 | 6 | 4 | 21 | lives_depleted |
| mono_corrosive | death | 23 | 23 | 3 | 2 | 18 | lives_depleted |
| turtle | death | 25 | 25 | 4 | 2 | 24 | lives_depleted |
| mono_kinetic | death | 15 | 15 | 2 | 1 | 18 | boss_leaked |
| mono_psychic | death | 10 | 10 | 1 | 0 | 17 | boss_leaked |
| balanced | death | 26 | 26 | 4 | 3 | 21 | lives_depleted |
| mono_void | death | 26 | 26 | 4 | 3 | 18 | lives_depleted |
| balanced_uncapped | death | 41 | 41 | 7 | 4 | 124 | lives_depleted |

Deaths found: 10 | Censored by budget: 0 | Runs: 10
