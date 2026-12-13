## TowerBalanceData
##
## Central balance Resource for the Tower Library, Upgrade Trees, Corruption,
## Jank, Placement, and Anti-All-In mechanics. Stored at res://data/tower_balance.tres
## per engineering conventions. All balance numbers live in named constants and
## exported properties on this resource.
class_name TowerBalanceData
extends Resource

# --- Placement & Economy constants -------------------------------------------
const DEFAULT_STARTING_OFFERINGS: int = 150
const DEFAULT_STARTING_SCRAP: int = 40
const DEFAULT_STARTING_LIVES: int = 20
const DEFAULT_BUILD_DISTANCE: int = 2
const DEFAULT_SELL_REFUND_RATIO: float = 0.70
## Fraction of a crushed tower's invested Offerings/Scrap paid into the lane bounty pool when the
## path grows over it (fork condemnation OR a starving main-lane condemn). 0.70 matches the sell
## ratio, so being condemned costs the same 30% loss as selling -- deliberately less than 100% so
## carpet-building is not a risk-free way to bank value into a bounty pool.
const DEFAULT_CONDEMN_BOUNTY_RATIO: float = 0.70
const DEFAULT_COST_ESCALATION_PER_COPY: float = 0.10
const DEFAULT_COST_ESCALATION_START_COPIES: int = 10

# --- Width (tower COUNT) escalation ------------------------------------------
## Per-type escalation (above) only taxes a MONOCULTURE; a diverse carpet of 11 tower types never
## trips it. These add a GLOBAL tax on total tower count, so width is expensive regardless of
## diversity -- the observed run (198 towers across all 11 types) is exactly the build it targets.
## Additive per tower past `start`, clamped to `max_mult` so it is a brake, not an impassable wall.
const GLOBAL_COST_ESCALATION_START_TOWERS: int = 20
const GLOBAL_COST_ESCALATION_PER_TOWER: float = 0.07
const GLOBAL_COST_ESCALATION_MAX_MULT: float = 8.0
## The T2 node (the cheap shared node that a wide-shallow net actually spams) escalates with how
## many towers of that type already own it. T3/T4 stay flat, so depth remains the affordable path.
const T2_COST_ESCALATION_START_COPIES: int = 4
const T2_COST_ESCALATION_PER_COPY: float = 0.10

# --- Upgrade Tree Cost & Side-Effect constants -------------------------------
const T2_COST_MULTIPLIER: float = 0.6
const T3_COST_MULTIPLIER: float = 1.0
const T4_COST_MULTIPLIER: float = 1.8

const REVEALED_T3_CORRUPTION_ADD: int = 4
const REVEALED_T4_CORRUPTION_ADD: int = 8

const RIGGED_T3_JANK_SET: int = 10
const RIGGED_T4_JANK_SET: int = 25

# --- Corruption constants ----------------------------------------------------
const CORRUPTION_MIN: int = 0
const CORRUPTION_MAX: int = 100
const CORRUPTION_DAMAGE_BONUS_PER_POINT: float = 0.0025
const CORRUPTION_MISFIRE_LOW_THRESHOLD: int = 50
const CORRUPTION_MISFIRE_LOW_CHANCE: float = 0.10
const CORRUPTION_MISFIRE_HIGH_THRESHOLD: int = 75
const CORRUPTION_MISFIRE_HIGH_CHANCE: float = 0.20
const CORRUPTION_ROGUE_ENTITY_THRESHOLD: int = 100
const ROGUE_ENTITY_LEAK_LIVES: int = 3
const ROGUE_ENTITY_KILL_OFFERINGS: int = 10
const ROGUE_ENTITY_BASE_HP: float = 550.0
const ROGUE_ENTITY_BASE_SPEED: float = 1.25
const ROGUE_ENTITY_HP_SCALE_PER_KILL: float = 1.28
## Reckoning severity knobs (formerly hardcoded in TowerSystem.spawn_rogue_entity).
const ROGUE_ENTITY_SPAWN_BASE_COUNT: int = 1
## Rogue levels required per extra spawned Rogue (floor(level / this)).
const ROGUE_ENTITY_LEVELS_PER_EXTRA_SPAWN: int = 3
## First wave past which the per-wave spawn bonus begins, and its period.
const ROGUE_ENTITY_WAVE_EXTRA_START_WAVE: int = 10
const ROGUE_ENTITY_WAVE_EXTRA_PERIOD: int = 15
const ROGUE_ENTITY_SPEED_PER_LEVEL: float = 0.04
const ROGUE_ENTITY_SPEED_MAX: float = 1.85
const ROGUE_ENTITY_WAVE_HP_RAMP_PER_WAVE: float = 0.05
const ROGUE_ENTITY_RESIST_BASE: float = 0.75
const ROGUE_ENTITY_RESIST_PER_LEVEL: float = 0.02
const ROGUE_ENTITY_RESIST_MIN: float = 0.50
## Rogue levels per +1 leak life (floor(level / this)).
const ROGUE_ENTITY_LEAK_LIVES_PER_LEVELS: int = 3
const ROGUE_ENTITY_KILL_OFFERINGS_PER_LEVEL: int = 5
## Fraction of the Rogue Entity kill level that SURVIVES a meter settlement. `0.0` = the settlement
## writes the Rogues' compounding off entirely, so a pack's strength is the debt actually signed
## (severity) plus the run's depth, never the run's ACCUMULATED kills; `1.0` = legacy behavior that
## never writes it down. A partial ratio does not converge low: the pack's own SIZE scales with the
## level (`ROGUE_ENTITY_LEVELS_PER_EXTRA_SPAWN`), so `0.5` still settles around level 18-24. Leave
## this at 0.0 unless deliberately retuning the whole Rogue curve.
const ROGUE_ENTITY_LEVEL_SETTLE_KEPT_RATIO: float = 0.0
const PENANCE_OFFERINGS_COST: int = 40
const PENANCE_CORRUPTION_REDUCTION: int = 5

# --- Rites & Corporate Attention ---------------------------------------------
## Corruption paid to draw a single Rite.
const RITE_CORRUPTION_COST: int = 10
## Corporate Attention gained per Rite drawn. Debt accrues SINCE the last reckoning
## and scales how bad the next Rogue wave is; it resets when that wave arrives, so a
## single spending spree cannot snowball into an unrecoverable spiral.
const RITE_DEBT_PER_RITE: int = 10
## Rite debt per point of extra Rogue severity.
const RITE_DEBT_PER_ROGUE_LEVEL: int = 25
## Settlement debt per point of Corruption actually PAID to draw a Rite. At 1.0 an undiscounted
## Rite (10 Corruption) adds the classic 10 debt, and a Corruption Reservoir's discount cheapens
## the bill with it -- the creditor charges by VALUE drawn, not by signature count.
const SETTLEMENT_DEBT_PER_CORRUPTION: float = 1.0
## When true, collecting a settlement resets Corruption to `corruption_min` and Rite debt to 0 --
## the cycle's EBB. False keeps the legacy "the meter stays where it is" behavior (experiment switch).
const SETTLEMENT_RESETS_CORRUPTION: bool = true
## Maximum Corruption a single wave may take from RITE-TOWER KILLS (0 = uncapped). The ledger only
## accepts so much per night: one enormous wave cannot fill a whole cycle by itself. Revealed
## purchases and event effects are bargains the player chose, not a kill firehose, and bypass this.
const SETTLEMENT_FEED_PER_WAVE_CAP: int = 12
## Hard ceiling on how many Rogues one reckoning can send.
const MAX_ROGUE_ENTITY_SPAWN_COUNT: int = 8
## How many Corruption points below the Rogue threshold count as "near the line".
## The HUD warns as the meter enters this band, so the player learns where the cliff is
## while there is still time to spend Corruption down (draw Rites / pay Penance) --
## instead of only finding out when the Rogues are already at the gate.
const RECKONING_BRINK_MARGIN: int = 10
## The FIRST reckoning a run ever faces is a WARNING SHOT, not the killing blow: it sends at
## most this many Rogues regardless of Rite debt, and caps the Rite-debt severity they carry.
## Mirrors how the Corruption ladder and the wave-10 boss are deliberately gentle on first
## contact -- the design teaches the mechanic before it can kill you with it. Later reckonings
## are full strength, so the grace softens FIRST CONTACT only, never the threat curve.
const FIRST_RECKONING_MAX_ROGUES: int = 2
const FIRST_RECKONING_MAX_SEVERITY: int = 1

# --- THE LEDGER (late-game, Corruption-INDEPENDENT reckoning) ------------------
## THE LEDGER is the cult's standing debt made flesh: past a certain depth, Rogues come due on a
## FIXED cadence no matter how clean the meter is, as the penance for every bargain taken (Rites
## drawn and the Corruption the cult still carries). It is deliberately SOFTER than a Corruption
## reckoning -- a small, hard-capped pack -- because it is a tax on a long run, not a cliff.
##
## `start_wave` and `period`: THE LEDGER first comes due at `start_wave` and every `period` waves
## after. The period is a multiple of the boss interval AND offset from it (both land on
## `wave % 5 == 2`), so a Ledger wave NEVER coincides with a boss wave: the two danger beats stay
## separate instead of stacking into one unsurvivable wave.
const LATE_RECKONING_START_WAVE: int = 32
const LATE_RECKONING_PERIOD: int = 10
## Rogues a Ledger reckoning sends at zero Attention. Never fewer than this: the run's depth alone
## is the debt. Kept at 1 so a pure, un-bargained cult still feels the first late-game sting.
const LATE_RECKONING_BASE_COUNT: int = 1
## Hard ceiling on a Ledger pack -- deliberately BELOW MAX_ROGUE_ENTITY_SPAWN_COUNT, so the
## standing tax can never be as punishing as actually standing at the Corruption line.
const LATE_RECKONING_MAX_ROGUES: int = 3
## Bargain Attention needed per extra Rogue level a Ledger pack carries, and the cap on that.
const LATE_RECKONING_ATTENTION_PER_LEVEL: int = 40
const LATE_RECKONING_MAX_SEVERITY: int = 3

# --- Staged Corruption ladder -------------------------------------------------
## The danger meter as a GRADUATED LADDER rather than a 0-to-death cliff. Each entry is a step,
## keyed by the Corruption value at which it becomes ACTIVE (the highest threshold <= Corruption):
##   threshold        : Corruption at/above which this stage applies.
##   name             : player-facing label for the stage.
##   misfire_chance   : per-wave chance ONE random Revealed tower misfires while in this stage.
##   payoff_per_point : additive Revealed-tower damage bonus per point of Corruption in this stage.
##   omen             : true when ENTERING this stage announces itself (a wave-start banner).
## Design intent: the first Revealed node (Corruption +4) lands in "Taint" -- pure upside, no
## penalty -- so taking the bargain is safe at first and the meter TEACHES itself as it climbs.
## The payoff also RAMPS with the stages, so the climb feels rewarding before it feels dangerous.
## Stages MUST be sorted ascending by threshold; `[0].threshold` should be 0.
const DEFAULT_CORRUPTION_STAGES: Array = [
    {"threshold": 0, "name": "Taint", "misfire_chance": 0.0, "payoff_per_point": 0.0025, "omen": false},
    {"threshold": 25, "name": "Omens", "misfire_chance": 0.0, "payoff_per_point": 0.0030, "omen": true},
    {"threshold": 50, "name": "Whispers", "misfire_chance": 0.10, "payoff_per_point": 0.0035, "omen": true},
    {"threshold": 75, "name": "Withering", "misfire_chance": 0.20, "payoff_per_point": 0.0040, "omen": true},
]

# --- Jank constants ----------------------------------------------------------
const JANK_MIN: int = 0
const JANK_CAP: int = 60
const JANK_DISABLE_DURATION: float = 10.0
const MAINTENANCE_SCRAP_COST: int = 15
const MAINTENANCE_JANK_REDUCTION: int = 10

# --- Rigged 2.0: heat, the keep contract & THE GRID --------------------------
## Jank a Rigged tower accrues per wave while the run holds it: the rig wears in. 0 = legacy
## (Jank then only ever moves on a `jank_set` node or a player Maintenance).
const JANK_ACCRUAL_PER_WAVE: int = 6
## HEAT: bonus to the rig's OWN stat per point of Jank, read through
## `TowerSystem.get_jank_stat_multiplier()` exactly like the Rite branch reads Corruption.
## 0.004 = +10% at 25 Jank, +24% at the 60 cap. 0.0 = no heat (legacy).
const JANK_HEAT_PER_POINT: float = 0.004
## The KEEP contract ("policy, not procedure"): a KEPT rig is auto-serviced at each
## intermission -- Jank -= cool amount, paid from the run's Scrap. The Maintenance button
## survives as a spot fix only.
const JANK_KEEP_COOL_AMOUNT: int = 10
const JANK_KEEP_SCRAP_COST: int = 15
## Jam DURATION scales between these multipliers across 0..jank_cap (a stone-cold rig cuts
## out briefly; a red-lined one is dark for a long time). 1.0/1.0 = legacy flat duration.
const JANK_JAM_DURATION_MIN_MULT: float = 0.6
const JANK_JAM_DURATION_MAX_MULT: float = 1.5

## THE GRID -- the Scrap path's own collector, so a rigged-heavy run carries a bill of its
## own (the Corruption Settlement watches the Revealed path; the Grid watches this one).
## Every Rigged tower draws feed; capacity is what the cult's substations carry. Draw above
## capacity accrues as OVERDRAW; at the threshold the block is OVERDRAWN (sealed, announced)
## and the next wave suffers LOAD SHEDDING -- the rigs go unreliable -- after which Jank
## settles back to each rig's built-in set value and the account clears. The bill is paid in
## DOWNTIME, never in lives. Disable (`grid_enabled = false`) = legacy exactly.
##
## CALIBRATED 2026-12-13 from the first deep Rigged 2.0 playtest (seed 3570443, w51): the
## original numbers (4 + FULL Jank per rig, 100 base, +30/substation, overdraw never decays,
## no cooldown) called LOAD SHEDDING every 2-3 waves for the whole back half of the run and
## capacity could never catch up (9 substations built; draw 1095 vs capacity 370), so the
## "bill" was weather rather than a debt the player could answer. The draw now weighs the
## CONNECTION more than the wear (cooling halves a rig's draw), one substation covers ~2-3
## unmanaged rigs, the clock DECAYS while the draw fits (the missing lever -- cool rigs, sell
## rigs or add feed and the meter visibly comes back down), and a settlement buys at least
## `grid_shed_cooldown_waves` of quiet before the block can trip again.
const GRID_ENABLED: bool = true
## Feed capacity with no infrastructure at all: a modest rigged build (~10 rigs) fits untouched.
const GRID_BASE_CAPACITY: int = 150
## Draw of one Rigged tower: a flat connection cost plus a quarter of its Jank (a hot rig pulls
## more, a kept-cool rig barely adds). Cooling a rig is therefore also a grid fix.
const GRID_DRAW_PER_RIG: int = 6
const GRID_DRAW_PER_JANK_POINT: float = 0.25
## Capacity one operational `substation_effigy` contributes (its nodes' `grid_capacity`
## behavior params add on top, data-driven, so an upgrade can route more current). Sized so a
## substation covers roughly 2-3 unmanaged rigs: feed is an answer that can keep pace.
const GRID_SUBSTATION_CAPACITY: int = 50
## Accrued overdraw that seals the call.
const GRID_OVERDRAW_THRESHOLD: int = 100
## While the draw FITS capacity, unsealed overdraw decays by this fraction each wave (0 = the
## legacy "never comes down"). This is the Grid's answer to Penance: the player's lever.
const GRID_OVERDRAW_DECAY_PER_WAVE: float = 0.5
## Minimum waves between an outage (the settle wave) and the next call being sealed, so a build
## that cannot catch up is still billed at a bounded rate rather than every other wave. 0 = off.
const GRID_SHED_COOLDOWN_WAVES: int = 3
## Jam chance every Rigged tower rolls on a LOAD SHEDDING wave, regardless of its own Jank.
const GRID_SHED_JAM_CHANCE: float = 0.8

# --- DoT / plague constants ---------------------------------------------------
## Hard bound on the TOTAL DoT stacks one unit may carry from plague spread (rust_censer's
## Revealed branch, `plague_incense`). A corpse spreads ONE stack per distinct source tower to
## each ground enemy within 1 hex and never past this cap (at it, the shortest-remaining stack is
## refreshed). It was once unbounded -- every eligible stack cloned onto every neighbour -- so a
## dense scrum multiplied stacks exponentially: one live run froze 22 s in a SINGLE w54 tick with
## ~2 GB of stack Dictionaries (reproduced headless from its command log; guarded by
## `tests/test_dot_stack_bounds.gd`). Raise it deliberately to embolden the plague branch; the
## per-tick cost stays bounded by units x this cap. Direct censer application keeps honouring the
## tower's own `dot_max_stacks`.
const PLAGUE_SPREAD_CAP_PER_UNIT: int = 3

# --- Special Wave & Synergy constants ----------------------------------------
const BOSS_WAVE_INTERVAL: int = 5
## Wave of the FIRST boss; bosses recur every BOSS_WAVE_INTERVAL after it. Kept in sync with
## DirectorBalanceData.first_boss_wave via GameState.sync_derived_interval().
const FIRST_BOSS_WAVE: int = 10

const VARIETY_BONUS_RADIUS_HEXES: int = 3
const VARIETY_BONUS_PER_DISTINCT_TYPE: float = 0.03
const VARIETY_BONUS_MAX: float = 0.12

const ENTANGLED_GUTTER_PULSE_BONUS: float = 0.25
const ARMOR_SHRED_BONUS_PER_STACK: float = 0.05
const ARMOR_SHRED_DEFAULT_MAX_STACKS: int = 5

const GUTTER_PULSE_REVEAL_SECONDS: float = 3.0
const BOSS_SLOW_AND_DOT_STRENGTH: float = 0.50

# --- Crowd Control Diminishing Returns constants -----------------------------
const CC_MAX_LOCKS_PER_CATEGORY: int = 3
const CC_DR_STEP_1_MULT: float = 1.00
const CC_DR_STEP_2_MULT: float = 0.50
const CC_DR_STEP_3_MULT: float = 0.25

# --- Exported tunable properties (defaulting to named constants) -------------
@export var starting_offerings: int = DEFAULT_STARTING_OFFERINGS
@export var starting_scrap: int = DEFAULT_STARTING_SCRAP
@export var starting_lives: int = DEFAULT_STARTING_LIVES
@export var build_distance: int = DEFAULT_BUILD_DISTANCE
@export var sell_refund_ratio: float = DEFAULT_SELL_REFUND_RATIO
@export var condemn_bounty_ratio: float = DEFAULT_CONDEMN_BOUNTY_RATIO
@export var cost_escalation_per_copy: float = DEFAULT_COST_ESCALATION_PER_COPY
@export var cost_escalation_start_copies: int = DEFAULT_COST_ESCALATION_START_COPIES
@export var global_cost_escalation_start_towers: int = GLOBAL_COST_ESCALATION_START_TOWERS
@export var global_cost_escalation_per_tower: float = GLOBAL_COST_ESCALATION_PER_TOWER
@export var global_cost_escalation_max_mult: float = GLOBAL_COST_ESCALATION_MAX_MULT
@export var t2_cost_escalation_start_copies: int = T2_COST_ESCALATION_START_COPIES
@export var t2_cost_escalation_per_copy: float = T2_COST_ESCALATION_PER_COPY

@export var t2_cost_multiplier: float = T2_COST_MULTIPLIER
@export var t3_cost_multiplier: float = T3_COST_MULTIPLIER
@export var t4_cost_multiplier: float = T4_COST_MULTIPLIER

@export var revealed_t3_corruption_add: int = REVEALED_T3_CORRUPTION_ADD
@export var revealed_t4_corruption_add: int = REVEALED_T4_CORRUPTION_ADD
@export var rigged_t3_jank_set: int = RIGGED_T3_JANK_SET
@export var rigged_t4_jank_set: int = RIGGED_T4_JANK_SET

@export var corruption_min: int = CORRUPTION_MIN
@export var corruption_max: int = CORRUPTION_MAX
@export var corruption_damage_bonus_per_point: float = CORRUPTION_DAMAGE_BONUS_PER_POINT
@export var corruption_misfire_low_threshold: int = CORRUPTION_MISFIRE_LOW_THRESHOLD
@export var corruption_misfire_low_chance: float = CORRUPTION_MISFIRE_LOW_CHANCE
@export var corruption_misfire_high_threshold: int = CORRUPTION_MISFIRE_HIGH_THRESHOLD
@export var corruption_misfire_high_chance: float = CORRUPTION_MISFIRE_HIGH_CHANCE
@export var corruption_rogue_entity_threshold: int = CORRUPTION_ROGUE_ENTITY_THRESHOLD
@export var rogue_entity_leak_lives: int = ROGUE_ENTITY_LEAK_LIVES
@export var rogue_entity_kill_offerings: int = ROGUE_ENTITY_KILL_OFFERINGS
@export var penance_offerings_cost: int = PENANCE_OFFERINGS_COST
@export var penance_corruption_reduction: int = PENANCE_CORRUPTION_REDUCTION
@export var rite_corruption_cost: int = RITE_CORRUPTION_COST
@export var rite_debt_per_rite: int = RITE_DEBT_PER_RITE
@export var rite_debt_per_rogue_level: int = RITE_DEBT_PER_ROGUE_LEVEL
## The Settlement cycle: whether a collection resets the meter and the debt, settlement debt per
## Corruption PAID on a draw, and the per-wave cap on kill-fed Corruption (0 = uncapped).
@export var settlement_debt_per_corruption: float = SETTLEMENT_DEBT_PER_CORRUPTION
@export var settlement_resets_corruption: bool = SETTLEMENT_RESETS_CORRUPTION
@export var settlement_feed_per_wave_cap: int = SETTLEMENT_FEED_PER_WAVE_CAP
@export var max_rogue_entity_spawn_count: int = MAX_ROGUE_ENTITY_SPAWN_COUNT
## Corruption band below the threshold counted as "near the line" (see RECKONING_BRINK_MARGIN).
@export var reckoning_brink_margin: int = RECKONING_BRINK_MARGIN
## First-reckoning grace: hard cap on Rogues the FIRST reckoning may send (see
## FIRST_RECKONING_MAX_ROGUES).
@export var first_reckoning_max_rogues: int = FIRST_RECKONING_MAX_ROGUES
## First-reckoning grace: cap on Rite-debt severity applied to the FIRST reckoning.
@export var first_reckoning_max_severity: int = FIRST_RECKONING_MAX_SEVERITY
## THE LEDGER cadence: the wave the Corruption-independent late-game reckoning first comes due and
## how often after that (see LATE_RECKONING_START_WAVE / _PERIOD).
@export var late_reckoning_start_wave: int = LATE_RECKONING_START_WAVE
@export var late_reckoning_period: int = LATE_RECKONING_PERIOD
## The Ledger pack: its floor and ceiling, and how Bargain Attention converts to extra Rogue levels.
@export var late_reckoning_base_count: int = LATE_RECKONING_BASE_COUNT
@export var late_reckoning_max_rogues: int = LATE_RECKONING_MAX_ROGUES
@export var late_reckoning_attention_per_level: int = LATE_RECKONING_ATTENTION_PER_LEVEL
@export var late_reckoning_max_severity: int = LATE_RECKONING_MAX_SEVERITY
## Graduated Corruption ladder (see DEFAULT_CORRUPTION_STAGES). Data-driven so the stages and
## the ramp they carry can be retuned without touching logic.
@export var corruption_stages: Array[Dictionary] = [
    {"threshold": 0, "name": "Taint", "misfire_chance": 0.0, "payoff_per_point": 0.0025, "omen": false},
    {"threshold": 25, "name": "Omens", "misfire_chance": 0.0, "payoff_per_point": 0.0030, "omen": true},
    {"threshold": 50, "name": "Whispers", "misfire_chance": 0.10, "payoff_per_point": 0.0035, "omen": true},
    {"threshold": 75, "name": "Withering", "misfire_chance": 0.20, "payoff_per_point": 0.0040, "omen": true},
]
@export var rogue_entity_base_hp: float = ROGUE_ENTITY_BASE_HP
@export var rogue_entity_base_speed: float = ROGUE_ENTITY_BASE_SPEED
@export var rogue_entity_hp_scale_per_kill: float = ROGUE_ENTITY_HP_SCALE_PER_KILL
@export var rogue_entity_spawn_base_count: int = ROGUE_ENTITY_SPAWN_BASE_COUNT
@export var rogue_entity_levels_per_extra_spawn: int = ROGUE_ENTITY_LEVELS_PER_EXTRA_SPAWN
@export var rogue_entity_wave_extra_start_wave: int = ROGUE_ENTITY_WAVE_EXTRA_START_WAVE
@export var rogue_entity_wave_extra_period: int = ROGUE_ENTITY_WAVE_EXTRA_PERIOD
@export var rogue_entity_speed_per_level: float = ROGUE_ENTITY_SPEED_PER_LEVEL
@export var rogue_entity_speed_max: float = ROGUE_ENTITY_SPEED_MAX
@export var rogue_entity_wave_hp_ramp_per_wave: float = ROGUE_ENTITY_WAVE_HP_RAMP_PER_WAVE
@export var rogue_entity_resist_base: float = ROGUE_ENTITY_RESIST_BASE
@export var rogue_entity_resist_per_level: float = ROGUE_ENTITY_RESIST_PER_LEVEL
@export var rogue_entity_resist_min: float = ROGUE_ENTITY_RESIST_MIN
@export var rogue_entity_leak_lives_per_levels: int = ROGUE_ENTITY_LEAK_LIVES_PER_LEVELS
@export var rogue_entity_kill_offerings_per_level: int = ROGUE_ENTITY_KILL_OFFERINGS_PER_LEVEL
## See ROGUE_ENTITY_LEVEL_SETTLE_KEPT_RATIO: 0 = the settlement writes the Rogues' level off.
@export var rogue_entity_level_settle_kept_ratio: float = ROGUE_ENTITY_LEVEL_SETTLE_KEPT_RATIO

@export var jank_min: int = JANK_MIN
@export var jank_cap: int = JANK_CAP
@export var plague_spread_cap_per_unit: int = PLAGUE_SPREAD_CAP_PER_UNIT
@export var jank_disable_duration: float = JANK_DISABLE_DURATION
@export var maintenance_scrap_cost: int = MAINTENANCE_SCRAP_COST
@export var maintenance_jank_reduction: int = MAINTENANCE_JANK_REDUCTION
@export var jank_accrual_per_wave: int = JANK_ACCRUAL_PER_WAVE
@export var jank_heat_per_point: float = JANK_HEAT_PER_POINT
@export var jank_keep_cool_amount: int = JANK_KEEP_COOL_AMOUNT
@export var jank_keep_scrap_cost: int = JANK_KEEP_SCRAP_COST
@export var jank_jam_duration_min_mult: float = JANK_JAM_DURATION_MIN_MULT
@export var jank_jam_duration_max_mult: float = JANK_JAM_DURATION_MAX_MULT
@export var grid_enabled: bool = GRID_ENABLED
@export var grid_base_capacity: int = GRID_BASE_CAPACITY
@export var grid_draw_per_rig: int = GRID_DRAW_PER_RIG
@export var grid_draw_per_jank_point: float = GRID_DRAW_PER_JANK_POINT
@export var grid_substation_capacity: int = GRID_SUBSTATION_CAPACITY
@export var grid_overdraw_threshold: int = GRID_OVERDRAW_THRESHOLD
@export var grid_overdraw_decay_per_wave: float = GRID_OVERDRAW_DECAY_PER_WAVE
@export var grid_shed_cooldown_waves: int = GRID_SHED_COOLDOWN_WAVES
@export var grid_shed_jam_chance: float = GRID_SHED_JAM_CHANCE

@export var boss_wave_interval: int = BOSS_WAVE_INTERVAL
@export var first_boss_wave: int = FIRST_BOSS_WAVE

@export var variety_bonus_radius_hexes: int = VARIETY_BONUS_RADIUS_HEXES
@export var variety_bonus_per_distinct_type: float = VARIETY_BONUS_PER_DISTINCT_TYPE
@export var variety_bonus_max: float = VARIETY_BONUS_MAX

@export var entangled_gutter_pulse_bonus: float = ENTANGLED_GUTTER_PULSE_BONUS
@export var armor_shred_bonus_per_stack: float = ARMOR_SHRED_BONUS_PER_STACK
@export var armor_shred_default_max_stacks: int = ARMOR_SHRED_DEFAULT_MAX_STACKS
@export var gutter_pulse_reveal_seconds: float = GUTTER_PULSE_REVEAL_SECONDS
@export var boss_slow_and_dot_strength: float = BOSS_SLOW_AND_DOT_STRENGTH
