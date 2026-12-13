## DirectorBalanceData
##
## Central balance Resource for the Adaptive Wave Director.
## Stored at res://data/director_balance.tres per engineering conventions.
## Every tunable number in the director specification lives here as a named
## constant and an exported property.
class_name DirectorBalanceData
extends Resource

# --- Schedule & Faction Constants --------------------------------------------
## Bosses recur every this many waves (the first at FIRST_BOSS_WAVE). Shortened from 10 to 5:
## measured to roughly double the bosses a run meets while staying within ~1 wave of the
## 10-wave cadence's survival -- a denser but still readable ramp, with no early first-boss wall.
const WAVES_PER_INTERVAL: int = 5
const INTERVALS_PER_CYCLE: int = 5
const MIXED_INTERVAL_IN_CYCLE: int = 5
## The wave of the FIRST boss. Boss waves are `first_boss_wave`, then every `waves_per_interval`
## after it (10, 20, 30... at the default cadence). Decoupling these lets a shorter interval add
## MORE bosses without dragging the first boss earlier -- a base-HP boss only 5 waves into a run
## is an unwinnable wall (a boss leak is an instant GAME_OVER).
const FIRST_BOSS_WAVE: int = 10

# --- Budget & Wave Cap Constants ---------------------------------------------
## B(w) = (10 + 5w + 0.06 w^2) * (1 + 0.10 * completed_cycles) * rubber_factor
const BUDGET_BASE: float = 10.0
const BUDGET_LINEAR_PER_WAVE: float = 5.0
const BUDGET_QUADRATIC_PER_WAVE: float = 0.06
const BUDGET_CYCLE_SCALING: float = 0.10
const BOSS_ESCORT_BUDGET_RATIO: float = 0.60
const BOSS_WITHHELD_BUDGET_RATIO: float = 0.40
## Hard ceiling on regular units delivered per wave. Raised from 60 to 120 so late waves can
## actually SPEND their budget as bodies instead of dumping the excess into bonus levels -- the
## old 60 cap flat-lined the threat curve from ~wave 30 (see UPGRADE_AUDIT.md / the run analysis).
## Paired with the delivery window below: path_delivery_cap = floor(window / min_spawn_interval)
## must be >= this, or the window silently becomes the real cap.
const MAX_UNITS_PER_WAVE: int = 120
## Boss-wave escort ceiling. Raised from 24 (which made boss waves the LIGHTEST in bodies) to 60.
const MAX_BOSS_ESCORT_UNITS: int = 60

## Late-wave difficulty ramp starting after wave 15 so mid-to-late waves (20..50+) scale sharply.
const LATE_RAMP_START_WAVE: int = 15
const LATE_RAMP_LINEAR_PER_WAVE: float = 0.02
const LATE_RAMP_QUADRATIC_PER_WAVE: float = 0.0008

# --- Rubber-Banding Constants ------------------------------------------------
const RUBBER_FACTOR_DEFAULT: float = 1.0
const RUBBER_FACTOR_MIN: float = 0.80
const RUBBER_FACTOR_MAX: float = 1.25
const RUBBER_LEAK_THRESHOLD: int = 2
const RUBBER_LEAK_REDUCTION: float = 0.10
const RUBBER_ZERO_LEAK_STREAK_REQUIRED: int = 3
const RUBBER_ZERO_LEAK_BONUS: float = 0.10
const RUBBER_RECOVERY_STEP: float = 0.05

# --- Hard Constraint Constants -----------------------------------------------
const MAX_SINGLE_UNIT_BUDGET_SHARE: float = 0.50
const MIN_DISTINCT_TYPES_WAVE: int = 6
const MIN_DISTINCT_UNIT_TYPES: int = 3
const MAX_AIR_BUDGET_SHARE: float = 0.40
const MAX_SPAWNERS_PER_WAVE: int = 2
const MAX_HEALERS_PER_WAVE: int = 2
## Spawn window (seconds) a wave's units are delivered across. Raised from 36 so the delivery cap
## (`floor(window / min_spawn_interval)`) is large enough for MAX_UNITS_PER_WAVE to bind rather
## than the window: 60 / 0.5 = 120, matching the unit cap above.
const DEFAULT_WAVE_TIME_WINDOW: float = 60.0
const MIN_SPAWN_INTERVAL: float = 0.50
const DEFAULT_SPAWN_INTERVAL: float = 0.60
const BOSS_SPAWN_LEAD_GAP: float = 1.50
const FIRST_SECOND_THRESHOLD: float = 1.0

# --- Unit Cost & Boss Scaling Constants --------------------------------------
## effective_cost = cost * (1 + 0.03 * level)
const UNIT_LEVEL_COST_MULTIPLIER: float = 0.03
## Maximum +bonus spawn levels the excess-budget phase may add to a SINGLE unit type.
## Bounds late-game level escalation: with no cap, leftover budget pumped units to
## +86..+152 spawn levels (an HP multiplier in the thousands), which is not a
## difficulty curve so much as a wall.
const MAX_BONUS_LEVELS_PER_UNIT: int = 5
## Boss HP = base_hp * (1 + 0.55 * (n - 1) + 0.15 * (n - 1)^2)
const BOSS_HP_SCALING_PER_INDEX: float = 0.55
const BOSS_HP_QUADRATIC_PER_INDEX: float = 0.15
## Reference boss cadence for wave-anchored boss scaling. Boss HP and telegraph shortening
## are derived from the WAVE (not the boss index) against this cadence, so changing
## waves_per_interval changes how OFTEN bosses appear without inflating each boss's HP at a
## given wave. See WaveDirector.compute_boss_tier().
const BOSS_REFERENCE_INTERVAL: int = 10

# --- Scoring, Coverage, Diversity & Noise Constants --------------------------
const HISTORY_WAVE_WINDOW: int = 5
const COVERAGE_MEASUREMENT_WAVE_WINDOW: int = 2
const DEFAULT_WAVE_DURATION_SECONDS: float = 30.0
const NOISE_MIN: float = 0.80
const NOISE_MAX: float = 1.20
const MIN_COVERAGE: float = 5.0

# --- Faction Weight Constants ------------------------------------------------
const MIXED_FACTION_WEIGHT: float = 1.0

## Swarm Syndicate favors Swarm/Fast (1.3-1.5)
const SWARM_SYNDICATE_SWARM_WEIGHT: float = 1.50
const SWARM_SYNDICATE_FAST_WEIGHT: float = 1.35

## Iron Board favors Armored/Tank/Shielded (1.3-1.4)
const IRON_BOARD_TANK_WEIGHT: float = 1.40
const IRON_BOARD_SHIELDED_WEIGHT: float = 1.35
const IRON_BOARD_ARMORED_WEIGHT: float = 1.30

## Hostile Takeover favors Hacker/Electric/Anti-Magic/Cloaked (1.2-1.5)
const HOSTILE_TAKEOVER_HACKER_WEIGHT: float = 1.50
const HOSTILE_TAKEOVER_ANTI_MAGIC_WEIGHT: float = 1.40
const HOSTILE_TAKEOVER_CLOAKED_WEIGHT: float = 1.30
const HOSTILE_TAKEOVER_ELECTRIC_WEIGHT: float = 1.25

## Skyline Logistics favors Air/Spawner/Healer (1.3-1.4)
const SKYLINE_SPAWNER_HEALER_WEIGHT: float = 1.40
const SKYLINE_AIR_WEIGHT: float = 1.30

# --- Counter-Bias Constants (each multiplier <= 1.5x, never absolute) --------
const MAX_COUNTER_BIAS_MULTIPLIER: float = 1.50
const REVEALED_HEAVY_ANTI_MAGIC_MAX_BIAS: float = 1.50
const RIGGED_HEAVY_HACKER_ELECTRIC_MAX_BIAS: float = 1.50
const CONGREGATION_HEAVY_BREAKTHROUGH_MAX_BIAS: float = 1.40
const HEAVY_CONGREGATION_COUNT_THRESHOLD: int = 2

const PATH_EXPOSED_FAST_RANGED_BIAS: float = 1.25
const PATH_OVERLAP_ARMORED_SPAWNER_BIAS: float = 1.25
const PATH_PREVIEW_UNDEFENDED_BIAS: float = 1.15
const LONG_EXPOSED_STRETCH_THRESHOLD: int = 5
const DENSE_OVERLAP_ZONES_THRESHOLD: int = 3

# --- Fork Budget & Multi-Lane Constants --------------------------------------
const FORK_SINGLE_LANE_BUDGET_SHARE: float = 0.25
const FORK_MULTI_LANE_BUDGET_SHARE_EACH: float = 0.20
const FORK_READINESS_RAMP_WAVE_1: float = 0.65
const FORK_READINESS_RAMP_WAVE_2: float = 0.85
const FORK_SECONDARY_FACTION_START_WAVE: int = 50

# --- Corporate Directives (wave-scoped rule notices) --------------------------
## Master switch: false keeps the director from serving any notice at all (ablation lever).
const DIRECTIVES_ENABLED: bool = true
## First wave a directive notice may be served at all. Past the first boss (wave 10) and below the
## run's first settlement (~wave 25), so the notice is learned on ground the player already knows.
const DIRECTIVES_START_WAVE: int = 20
## Wave from which a second notice may be served on the same night.
const DIRECTIVE_SLOT_2_WAVE: int = 35
## Wave from which a third notice may be served.
const DIRECTIVE_SLOT_3_WAVE: int = 50
## Waves that must pass after a directive wave before another may be served.
const DIRECTIVE_GLOBAL_COOLDOWN_WAVES: int = 2
## Waves before the SAME directive id may be served again.
const DIRECTIVE_REPEAT_COOLDOWN_WAVES: int = 10
## First-contact softening: the first time an id is ever served, its effects are lerped from
## neutral by this, so every directive teaches before it bites (the same doctrine the first
## settlement and the first Ledger follow).
const DIRECTIVE_FIRST_SEEN_SCALE: float = 0.5

# --- Exported tunable properties (defaulting to named constants) -------------
@export var waves_per_interval: int = WAVES_PER_INTERVAL
@export var intervals_per_cycle: int = INTERVALS_PER_CYCLE
@export var mixed_interval_in_cycle: int = MIXED_INTERVAL_IN_CYCLE
@export var first_boss_wave: int = FIRST_BOSS_WAVE

@export var budget_base: float = BUDGET_BASE
@export var budget_linear_per_wave: float = BUDGET_LINEAR_PER_WAVE
@export var budget_quadratic_per_wave: float = BUDGET_QUADRATIC_PER_WAVE
@export var budget_cycle_scaling: float = BUDGET_CYCLE_SCALING
@export var boss_escort_budget_ratio: float = BOSS_ESCORT_BUDGET_RATIO
@export var boss_withheld_budget_ratio: float = BOSS_WITHHELD_BUDGET_RATIO
@export var max_units_per_wave: int = MAX_UNITS_PER_WAVE
@export var max_boss_escort_units: int = MAX_BOSS_ESCORT_UNITS
@export var late_ramp_start_wave: int = LATE_RAMP_START_WAVE
@export var late_ramp_linear_per_wave: float = LATE_RAMP_LINEAR_PER_WAVE
@export var late_ramp_quadratic_per_wave: float = LATE_RAMP_QUADRATIC_PER_WAVE

@export var rubber_factor_default: float = RUBBER_FACTOR_DEFAULT
@export var rubber_factor_min: float = RUBBER_FACTOR_MIN
@export var rubber_factor_max: float = RUBBER_FACTOR_MAX
@export var rubber_leak_threshold: int = RUBBER_LEAK_THRESHOLD
@export var rubber_leak_reduction: float = RUBBER_LEAK_REDUCTION
@export var rubber_zero_leak_streak_required: int = RUBBER_ZERO_LEAK_STREAK_REQUIRED
@export var rubber_zero_leak_bonus: float = RUBBER_ZERO_LEAK_BONUS
@export var rubber_recovery_step: float = RUBBER_RECOVERY_STEP

@export var max_single_unit_budget_share: float = MAX_SINGLE_UNIT_BUDGET_SHARE
@export var min_distinct_types_wave: int = MIN_DISTINCT_TYPES_WAVE
@export var min_distinct_unit_types: int = MIN_DISTINCT_UNIT_TYPES
@export var max_air_budget_share: float = MAX_AIR_BUDGET_SHARE
@export var max_spawners_per_wave: int = MAX_SPAWNERS_PER_WAVE
@export var max_healers_per_wave: int = MAX_HEALERS_PER_WAVE
@export var default_wave_time_window: float = DEFAULT_WAVE_TIME_WINDOW
@export var min_spawn_interval: float = MIN_SPAWN_INTERVAL
@export var default_spawn_interval: float = DEFAULT_SPAWN_INTERVAL
@export var boss_spawn_lead_gap: float = BOSS_SPAWN_LEAD_GAP
@export var first_second_threshold: float = FIRST_SECOND_THRESHOLD

@export var unit_level_cost_multiplier: float = UNIT_LEVEL_COST_MULTIPLIER
@export var max_bonus_levels_per_unit: int = MAX_BONUS_LEVELS_PER_UNIT
## Bonus spawn levels the director may buy with leftover budget, per unit type, at wave 1. It
## GROWS with the wave (see [method get_max_bonus_levels_for_wave]) because the unit cap is a
## delivery/performance ceiling, not a difficulty one: measured on the 2026-12-06 run, every
## non-boss wave past ~wave 48 was pinned at the 120-unit cap with 0-3% of the budget spent, and
## by wave 61 a third to a half of the (quadratically growing) budget had nowhere to go. A flat
## cap therefore DISCARDED the whole late-game budget ramp while only the interval level floor
## still raised toughness. Units are still bought first (Phase 2b fills to the cap before any
## level is purchased); this decides only what the remainder buys.
const BONUS_LEVELS_PER_WAVE_DIVISOR: float = 8.0
## Hard ceiling on the above, so an endless run cannot scale bonus levels without bound.
const MAX_BONUS_LEVELS_PER_UNIT_CEILING: int = 40
@export var bonus_levels_per_wave_divisor: float = BONUS_LEVELS_PER_WAVE_DIVISOR
@export var max_bonus_levels_per_unit_ceiling: int = MAX_BONUS_LEVELS_PER_UNIT_CEILING
## Price growth for a bonus spawn level: level k of a type costs its line cost times
## [member unit_level_cost_multiplier] times `max(1, budget / this)`. Without it the sink cannot
## absorb the budget it is meant to spend -- a level costs the same at wave 100 as at wave 1 (3%
## of the unit's line cost), so past ~wave 61 the quadratic budget outran even a wave-scaled level
## cap and 25-55% of every wave's rating was still discarded. Tying the price to the BUDGET makes
## the sink's capacity track the budget exactly, at every depth, while the level CAP keeps the
## resulting HP a curve rather than a wall (late HP is simply more expensive to buy). The budget
## is spent to buy the wave's threat; it is no longer dropped. The reference is about the wave-30
## budget, so the early ramp is untouched (levels cost their flat price while the budget is small).
const BONUS_LEVEL_COST_REFERENCE_BUDGET: float = 200.0
@export var bonus_level_cost_reference_budget: float = BONUS_LEVEL_COST_REFERENCE_BUDGET


## Multiplier on the cost of one bonus spawn level at a wave whose spendable budget is
## [param spendable_budget]. Exactly 1.0 until the budget outgrows the reference.
func get_bonus_level_cost_multiplier(spendable_budget: float) -> float:
	if bonus_level_cost_reference_budget <= 0.0:
		return 1.0
	return maxf(1.0, spendable_budget / bonus_level_cost_reference_budget)


## Bonus spawn levels per unit type for [param wave_number]: [member max_bonus_levels_per_unit]
## plus one level per [member bonus_levels_per_wave_divisor] waves, clamped to
## [member max_bonus_levels_per_unit_ceiling]. A base of 0 keeps bonus levels disabled outright
## (the `no_bonus_levels` ablation depends on that), and a divisor of 0 restores the flat cap.
func get_max_bonus_levels_for_wave(wave_number: int) -> int:
	var base: int = maxi(0, max_bonus_levels_per_unit)
	if base <= 0:
		return 0
	if bonus_levels_per_wave_divisor <= 0.0:
		return base
	var scaled: int = base + int(float(maxi(0, wave_number)) / bonus_levels_per_wave_divisor)
	return clampi(scaled, base, maxi(base, max_bonus_levels_per_unit_ceiling))


## Directive notice slots available on [param wave_number] (0 = no notice may be served).
## Depth is the only slot ramp: one notice from wave 20, a second from 35, a third from 50 --
## the pressure grows by how many RULES can stack, never by how big any one rule is.
func get_directive_slots_for_wave(wave_number: int) -> int:
	if not directives_enabled:
		return 0
	if wave_number < directives_start_wave:
		return 0
	if wave_number >= directive_slot_3_wave:
		return 3
	if wave_number >= directive_slot_2_wave:
		return 2
	return 1
@export var boss_hp_scaling_per_index: float = BOSS_HP_SCALING_PER_INDEX
@export var boss_hp_quadratic_per_index: float = BOSS_HP_QUADRATIC_PER_INDEX
@export var boss_reference_interval: int = BOSS_REFERENCE_INTERVAL

@export var history_wave_window: int = HISTORY_WAVE_WINDOW
@export var coverage_measurement_wave_window: int = COVERAGE_MEASUREMENT_WAVE_WINDOW
@export var default_wave_duration_seconds: float = DEFAULT_WAVE_DURATION_SECONDS
@export var noise_min: float = NOISE_MIN
@export var noise_max: float = NOISE_MAX
@export var min_coverage: float = MIN_COVERAGE

@export var mixed_faction_weight: float = MIXED_FACTION_WEIGHT
@export var swarm_syndicate_swarm_weight: float = SWARM_SYNDICATE_SWARM_WEIGHT
@export var swarm_syndicate_fast_weight: float = SWARM_SYNDICATE_FAST_WEIGHT
@export var iron_board_tank_weight: float = IRON_BOARD_TANK_WEIGHT
@export var iron_board_shielded_weight: float = IRON_BOARD_SHIELDED_WEIGHT
@export var iron_board_armored_weight: float = IRON_BOARD_ARMORED_WEIGHT
@export var hostile_takeover_hacker_weight: float = HOSTILE_TAKEOVER_HACKER_WEIGHT
@export var hostile_takeover_anti_magic_weight: float = HOSTILE_TAKEOVER_ANTI_MAGIC_WEIGHT
@export var hostile_takeover_cloaked_weight: float = HOSTILE_TAKEOVER_CLOAKED_WEIGHT
@export var hostile_takeover_electric_weight: float = HOSTILE_TAKEOVER_ELECTRIC_WEIGHT
@export var skyline_spawner_healer_weight: float = SKYLINE_SPAWNER_HEALER_WEIGHT
@export var skyline_air_weight: float = SKYLINE_AIR_WEIGHT

@export var max_counter_bias_multiplier: float = MAX_COUNTER_BIAS_MULTIPLIER
@export var revealed_heavy_anti_magic_max_bias: float = REVEALED_HEAVY_ANTI_MAGIC_MAX_BIAS
@export var rigged_heavy_hacker_electric_max_bias: float = RIGGED_HEAVY_HACKER_ELECTRIC_MAX_BIAS
@export var congregation_heavy_breakthrough_max_bias: float = CONGREGATION_HEAVY_BREAKTHROUGH_MAX_BIAS
@export var heavy_congregation_count_threshold: int = HEAVY_CONGREGATION_COUNT_THRESHOLD
@export var path_exposed_fast_ranged_bias: float = PATH_EXPOSED_FAST_RANGED_BIAS
@export var path_overlap_armored_spawner_bias: float = PATH_OVERLAP_ARMORED_SPAWNER_BIAS
@export var path_preview_undefended_bias: float = PATH_PREVIEW_UNDEFENDED_BIAS
@export var long_exposed_stretch_threshold: int = LONG_EXPOSED_STRETCH_THRESHOLD
@export var dense_overlap_zones_threshold: int = DENSE_OVERLAP_ZONES_THRESHOLD

@export var fork_single_lane_budget_share: float = FORK_SINGLE_LANE_BUDGET_SHARE
@export var fork_multi_lane_budget_share_each: float = FORK_MULTI_LANE_BUDGET_SHARE_EACH
@export var fork_readiness_ramp_wave_1: float = FORK_READINESS_RAMP_WAVE_1
@export var fork_readiness_ramp_wave_2: float = FORK_READINESS_RAMP_WAVE_2
@export var fork_secondary_faction_start_wave: int = FORK_SECONDARY_FACTION_START_WAVE

@export var directives_enabled: bool = DIRECTIVES_ENABLED
@export var directives_start_wave: int = DIRECTIVES_START_WAVE
@export var directive_slot_2_wave: int = DIRECTIVE_SLOT_2_WAVE
@export var directive_slot_3_wave: int = DIRECTIVE_SLOT_3_WAVE
@export var directive_global_cooldown_waves: int = DIRECTIVE_GLOBAL_COOLDOWN_WAVES
@export var directive_repeat_cooldown_waves: int = DIRECTIVE_REPEAT_COOLDOWN_WAVES
@export var directive_first_seen_scale: float = DIRECTIVE_FIRST_SEEN_SCALE

@export_group("District affinity")
## Weight given to the faction that OPERATES the district the run's front is standing in, when an
## interval's faction is rolled (`ROADMAP.md` §16).
##
## A PREFERENCE, never a lock: the roll is still over every eligible regular faction, so a Basin run can
## still meet the Syndicate and a run that never leaves the city still meets all four. What the weights
## change is the odds, so the ground a run grows into reads as somebody's territory — the place and the
## enemy agree instead of being two unrelated rolls.
@export var district_operator_weight: float = 3.0
## Weight for the district's second contractor (a weaker claim than the operator's).
@export var district_secondary_operator_weight: float = 2.0
## Weight for every other regular faction while a district is active. Never 0: an exclusion would turn
## a preference into a lock and make a run's enemies a function of its map.
@export var district_other_weight: float = 1.0
