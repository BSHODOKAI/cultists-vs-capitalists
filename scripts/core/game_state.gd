## GameState
##
## Central Run State Machine, Economy Choke Point, System Coordinator, and
## Deterministic Command/Event Logger.
##
## States:
##   RUN_SETUP -> INTERMISSION -> WAVE_ACTIVE -> INTERMISSION ...
##   Boss wave: WAVE_ACTIVE -> POST_BOSS -> INTERMISSION.
##   Any state -> GAME_OVER.
class_name GameStateNode
extends Node

const _C = preload("res://scripts/path/path_constants.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _HexSpatialIndex = preload("res://scripts/core/hex_spatial_index.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _PathGen = preload("res://scripts/path/path_generator.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _TowerLibrary = preload("res://scripts/towers/tower_library.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")
const _WaveDirector = preload("res://scripts/director/wave_director.gd")
const _WaveRoster = preload("res://scripts/director/wave_roster.gd")
const _CoverageTracker = preload("res://scripts/director/coverage_tracker.gd")
const _DirectorBalance = preload("res://scripts/director/director_balance_data.gd")
const _UnitLibrary = preload("res://scripts/units/unit_library.gd")
const _UnitLeveling = preload("res://scripts/units/unit_leveling.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _RevealField = preload("res://scripts/world/reveal_field.gd")
const _PatchLayout = preload("res://scripts/world/patch_layout.gd")
const _EventLibrary = preload("res://scripts/events/event_library.gd")
const _RunEventSystem = preload("res://scripts/events/run_event_system.gd")
const _ObjectiveLibrary = preload("res://scripts/objectives/objective_library.gd")
const _ObjectiveSystem = preload("res://scripts/objectives/objective_system.gd")
const _ObjectiveData = preload("res://scripts/objectives/objective_data.gd")
const _StrategyTracker = preload("res://scripts/telemetry/strategy_tracker.gd")
const _PlaytestRecorder = preload("res://scripts/telemetry/playtest_recorder.gd")

enum RunState {
	RUN_SETUP = 0,
	INTERMISSION = 1,
	WAVE_ACTIVE = 2,
	POST_BOSS = 3,
	GAME_OVER = 4,
}

enum Currency {
	OFFERINGS = 0,
	SCRAP = 1,
}

const INITIAL_PATH_LENGTH: int = 18
const OFFERINGS_PER_COST: float = 1.0
const ROGUE_ENTITY_PATH: String = "res://data/units/rogue_entity.tres"

# --- Cross-system signals (per engineering conventions) ----------------------
signal state_changed(old_state: int, new_state: int)
signal wave_started(wave_number: int)
signal wave_ended(wave_number: int)
signal enemy_spawned(unit: CombatUnit)
signal enemy_died(unit_id: int)
signal enemy_leaked(unit_id: int, leak_cost: int)
signal boss_killed(wave_number: int)
signal boss_leaked(wave_number: int)
signal path_extended(growth_result: Dictionary)
signal path_preview_ready(preview_result: Dictionary)
signal fork_preview_ready(candidates: Array, selected_index: int)
signal fork_candidate_selected(selected_index: int, candidate: Dictionary)
## The COMPANY DROP route decision changed state. `pending` is true while a fork preview is live and
## NO route has been picked yet -- and the next wave will not launch until one is (see start_wave).
## `chosen_index` is the route currently held (-1 when no fork preview is active).
signal fork_decision_changed(pending: bool, chosen_index: int)
## The route decision needs the player's attention this instant: the wave start was refused
## ("wave_blocked"), the Decide button was pressed ("button"), or the hotkey was used ("hotkey").
signal fork_decision_attention_requested(reason: String)
signal towers_crushed_by_fork(lane_id: int, crushed_towers: Array, bounty_offerings: int, bounty_scrap: int)
## Emitted when a MAIN-lane growth had to condemn (crush) towers that blocked it entirely
## (the spawn end was carpeted). `condemn_bounty_ratio` (default 70%) of their invested value
## feeds the lane bounty pool.
signal towers_crushed_by_growth(lane_id: int, crushed_towers: Array, bounty_offerings: int, bounty_scrap: int)
signal lane_bounty_claimed(lane_id: int, unit_id: int, offerings_paid: int, scrap_paid: int)
signal tower_damaged_enemy(tower_id: int, tower_type: String, unit_id: int, unit_tags: Array, amount: float, damage_tag: int)

# --- Economy & UI signals ----------------------------------------------------
signal currencies_changed(offerings: int, scrap: int)
signal currency_spent(currency: int, amount: int, reason: String)
signal currency_earned(currency: int, amount: int, reason: String)
signal currency_flow_recorded(source: String, offerings_delta: int, scrap_delta: int, hex: Vector2i, unit_id: int, tower_id: int)
signal lives_changed(lives: int, max_lives: int)
signal corruption_changed(corruption: int)
signal intel_updated(intel: Dictionary, roster: WaveRoster)
signal next_faction_announced(faction_id: String, faction_logo: String)
signal event_triggered(event_id: String, display_name: String, category: int, banner_text: String, banner_color: Color)
## Emitted when an Objective is placed on newly opened ground.
signal objective_placed(instance: ObjectiveInstance)
## Emitted when a site flips UNCLAIMED/CLAIMED/CAPTURED.
signal objective_state_changed(instance: ObjectiveInstance, old_state: int, new_state: int)
## Emitted whenever the objective set or its states change (UI/overlay refresh).
signal objectives_changed(objective_system: ObjectiveSystem)
## Emitted when Rites are drawn; attention is Corruption + cumulative Rite spending.
signal rites_changed(rites: int, attention: int)
## Emitted at wave start when Corruption crosses into a new stage of the ladder. `omen` is true
## for stages that should announce themselves (so the danger meter teaches itself).
signal corruption_stage_changed(stage_index: int, stage_name: String, omen: bool)
signal ability_telegraphed(event: Dictionary)
## Emitted the moment Rogue Entities wake (a RECKONING). Carries everything the danger alert
## needs so the HUD never has to reach back into TowerSystem: how many, the Rite-debt severity
## behind them, the per-leak life cost (the actual danger), where they entered so an off-screen
## arrow can point at them, and `kind` -- "corruption" when the meter hit its line, or "ledger"
## when the Corruption-independent late-game tax came due (the HUD names the two differently).
signal reckoning_started(rogue_count: int, severity: int, leak_cost: int, spawn_world_pos: Vector3, kind: String)
## Emitted the moment the Corruption meter reaches its ceiling: the settlement is CALLED and sealed.
## Collected at the next wave start; the count and per-leak cost named here are the FROZEN pack, so
## the HUD can announce exactly what is coming long before it arrives.
signal settlement_called(rogue_count: int, severity: int, leak_cost: int)
## Emitted at wave start when the locked roster carried Corporate Directive notices. The entries
## mirror the Intel panel's list (id/display_name/description/counter_text/first_seen), so the
## on-screen alert names exactly what the player already read during the build phase.
signal wave_directives_served(entries: Array)
signal loss_report_ready(report: LossReport)
signal tower_placed_on_hex(tower: TowerInstance)
signal tower_upgraded_on_hex(tower: TowerInstance, node_id: String)
signal tower_sold_from_hex(tower_id: int, hex: Vector2i, refund: Dictionary)
signal tower_maintained(tower: TowerInstance)
## A rig's KEEP flag changed (auto-serviced at each intermission) or the auto-keep policy did.
signal tower_keep_changed(tower: TowerInstance)
## THE GRID (the Scrap path's collector -- see scripts/grid/grid_system.gd): the overdraw
## reached the line and the block is OVERDRAWN (sealed); the outage itself; and the settle.
signal load_shedding_called(overage: int, next_wave: int)
signal load_shedding_started(wave_number: int)
signal load_shedding_settled(wave_number: int)
## The KEEP contract was serviced this intermission: `rigs` rigs cooled for `cost` Scrap.
signal keep_contract_applied(rigs: int, cost: int)
## A DOCTRINE DRAFT opened (the intermission after a survived reckoning): the options array holds
## the card ids. The wave is NOT held -- the pick waits until the player is ready.
signal doctrine_draft_opened(options: Array)
## A doctrine was sworn: its id, and how many the book now carries.
signal doctrine_taken(doctrine_id: String, owned_count: int)
## A draft is STILL face-up (one reminder per intermission while it waits). The pick never holds the
## wave -- but it must not be possible to lose it to inattention either.
signal doctrine_draft_reminder(wave_number: int)
## A Rigged tower actually went dark this moment (scheduled jam or a shed roll at wave start).
signal tower_jammed(tower_id: int, hex: Vector2i)
signal tower_cooldown_used(tower_id: int, tower_type: String, ability_id: String, hex: Vector2i)
signal penance_performed(corruption: int)
signal selected_tower_changed(tower: TowerInstance)
signal build_mode_changed(tower_def: TowerData)
signal camera_focus_requested(world_pos: Vector3, label: String)
signal biome_changed(biome: BiomeData)
## The district the run's FRONT (the main lane's spawn end) stands in has changed — the run has grown
## into another place. `biome` is that district's data, or null when the district has none.
##
## Separate from [signal biome_changed], which is the run-wide biome: a run keeps its biome (the ground it
## started in, and the fallback for anything that asks), while the FRONT travels. The ambience mix follows
## this one, because the score belongs to the ground the fighting is on.
signal front_district_changed(district_id: String, biome: BiomeData)
signal command_recorded(entry: Dictionary)
signal wave_strategy_evaluated(wave_number: int, digest: Dictionary)
signal run_about_to_restart(previous_wave: int)

# --- Core Systems (RefCounted pure logic) ------------------------------------
var hex_grid: HexGrid
var path_generator: PathGenerator
var tower_system: TowerSystem
var director: WaveDirector
var coverage_tracker: CoverageTracker
var unit_leveling: UnitLeveling
var spatial_index: RefCounted
var strategy_tracker: StrategyTracker = null
var playtest_recorder: PlaytestRecorder = null

## Run-Event scheduler (deck of cards). Rebuilt on each start_new_run.
var run_event_system: RunEventSystem = null
## Event scheduled for the upcoming wave (resolved at intermission, revealed at
## wave start). Null when the wave has no event.
var _pending_event: EventData = null

## THE DROP ROUTE DECISION. While a fork preview is live the run stands at a fork in the road, so the
## next wave is HELD until the player picks one (see [method is_fork_decision_pending]). This flag is
## UI-facing only: the simulation always has a selected candidate (the generator previews index 0), so
## a replay that never selects one still commits the same path and no run state depends on it.
var _fork_route_confirmed: bool = false

## KEEP contract policy: newly unlocked rigs join the KEEP contract automatically. Player-set
## (a logged command, so replays reproduce it), reset with the run.
var auto_keep_new_rigs: bool = false

## Objective sites on newly opened ground (claimable buffs / corporate threats).
var objective_system: ObjectiveSystem = null
## Objective catalog, loaded once per run.
var objective_catalog: Array[ObjectiveData] = []

# --- Run State ---------------------------------------------------------------
var current_state: int = RunState.RUN_SETUP
var run_seed: int = 1337
var pending_seed_override: int = -1
## Dev/testing overrides for starting funds (-1 = use the normal starting amounts).
## Set via the F3 DebugPanel "Restart w/ Funds", or launch args:
##   --start-offerings=N   --start-scrap=N   --start-funds=N (sets both)
## Applied on every start_new_run() and kept until cleared.
var debug_start_offerings: int = -1
var debug_start_scrap: int = -1
var current_wave: int = 0
var current_interval: int = 1
var active_faction: String = "swarm_syndicate"
var active_biome_id: String = _BiomeLibrary.DEFAULT_BIOME_ID
var active_biome: BiomeData = null
## Which district (biome) each hex belongs to, for the whole run. A PURE function of [member run_seed]
## (see [DistrictMap]): it is never mutated by gameplay, so a replay reproduces it exactly, and it is
## safe for the terrain view, the camera and the director's affinity roll to read the same instance.
var district_map: DistrictMap = null
## Which ground the player has mapped. Derived from the committed lanes + the current preview, and
## **presentation only**: nothing in the simulation reads it, so it cannot affect determinism. It
## lives here rather than in the view because more than one view needs it (terrain, camera bounds).
var reveal_field: RevealField = null
## The district the run's FRONT stood in at the last check — the main lane's spawn end. See
## [signal front_district_changed].
var front_district_id: String = ""
var max_lives: int = _C.STARTING_LIVES
var god_mode: bool = false
var auto_start_waves: bool = false
## True when any debug cheat / override was used during this run.
var debug_tainted: bool = false
## True while `replay_command_log()` is stepping a deterministic replay.
var is_replaying: bool = false
## The run's doctrine book (run-long policies drafted after survived reckonings). Created and
## reset in `start_new_run`, driven by the `take_doctrine` command.
var doctrine_system: DoctrineSystem = null
## True while a reckoning pack was collected on the CURRENT wave: the intermission that follows a
## SURVIVED reckoning is the doctrine draft's one trigger.
var _reckoning_collected_this_wave: bool = false
## Optional playtester handle set from MainMenu (persisted via PlaytestRecorder).
var playtester_handle: String = ""

## Locked roster for the upcoming or active wave.
var locked_roster: WaveRoster = null
## Spawn cursor inside locked_roster.spawn_schedule during WAVE_ACTIVE.
var _spawn_cursor: int = 0
var _all_scheduled_spawned: bool = false
var _lives_at_wave_start: int = _C.STARTING_LIVES
var _boss_died_this_wave: bool = false
var _post_boss_timer_ticks: int = 0
var _combat_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _in_sim_tick: bool = false

## Previous tick positions of units for smooth 30Hz -> render interpolation:
## unit_id (int) -> float path_position
var prev_unit_positions: Dictionary = {}

# --- Selection & Build Interaction State -------------------------------------
var selected_build_tower: TowerData = null
var selected_placed_tower: TowerInstance = null
var hovered_hex: Vector2i = Vector2i.ZERO
var has_hovered_hex: bool = false

# --- Deterministic Run Log (Commands & Events) -------------------------------
var command_log: Array[Dictionary] = []
var event_log: Array[Dictionary] = []
var spend_log: Array[Dictionary] = []


func _get_sim_clock_node() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/SimClock")


func _ready() -> void:
	_parse_dev_args()
	ensure_playtest_recorder()
	var clock: Node = _get_sim_clock_node()
	if clock != null and not clock.is_connected("tick", Callable(self, "_on_sim_tick")):
		clock.connect("tick", Callable(self, "_on_sim_tick"))
	# The route decision opens and closes with the preview that creates and commits it, so it is
	# wired to the preview signals themselves rather than to the one place that normally emits them:
	# the debug panel's "Preview Fork" fakes a preview through the same signal, and would otherwise
	# leave the wave ungated (or the panel pointing at a route that no longer exists).
	if not path_preview_ready.is_connected(_on_path_preview_ready):
		path_preview_ready.connect(_on_path_preview_ready)
	if not path_extended.is_connected(_on_path_extended_clear_fork_decision):
		path_extended.connect(_on_path_extended_clear_fork_decision)


func ensure_playtest_recorder() -> PlaytestRecorder:
	if playtest_recorder == null:
		playtest_recorder = _PlaytestRecorder.new()
		playtest_recorder.name = "PlaytestRecorder"
		add_child(playtest_recorder)
		playtest_recorder.bind_to_game_state(self)
	return playtest_recorder


## Parses dev-only launch args (after the bare `--`) that override starting funds.
func _parse_dev_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--start-offerings="):
			debug_start_offerings = maxi(0, arg.get_slice("=", 1).to_int())
		elif arg.begins_with("--start-scrap="):
			debug_start_scrap = maxi(0, arg.get_slice("=", 1).to_int())
		elif arg.begins_with("--start-funds="):
			var v: int = maxi(0, arg.get_slice("=", 1).to_int())
			debug_start_offerings = v
			debug_start_scrap = v


# --- Property proxies --------------------------------------------------------

var offerings: int:
	get:
		return tower_system.offerings if tower_system != null else _C.STARTING_OFFERINGS
	set(value):
		if tower_system != null:
			tower_system.offerings = maxi(0, value)
			currencies_changed.emit(tower_system.offerings, tower_system.scrap)

var scrap: int:
	get:
		return tower_system.scrap if tower_system != null else _C.STARTING_SCRAP
	set(value):
		if tower_system != null:
			tower_system.scrap = maxi(0, value)
			currencies_changed.emit(tower_system.offerings, tower_system.scrap)

var lives: int:
	get:
		return tower_system.lives if tower_system != null else _C.STARTING_LIVES
	set(value):
		if tower_system != null:
			tower_system.lives = maxi(0, value)
			lives_changed.emit(tower_system.lives, max_lives)

var corruption: int:
	get:
		return tower_system.corruption if tower_system != null else 0
	set(value):
		if tower_system != null:
			tower_system.set_corruption(value)
			corruption_changed.emit(tower_system.corruption)


## Switches the active map biome by ID and emits [signal biome_changed].
func set_biome(biome_id: String) -> void:
	active_biome_id = biome_id if not biome_id.is_empty() else _BiomeLibrary.DEFAULT_BIOME_ID
	active_biome = _BiomeLibrary.get_biome(active_biome_id)
	biome_changed.emit(active_biome)


# --- FSM Transitions ---------------------------------------------------------

static func is_valid_transition(from_state: int, to_state: int) -> bool:
	if to_state == RunState.RUN_SETUP:
		return true
	if to_state == RunState.GAME_OVER:
		return from_state != RunState.GAME_OVER
	match from_state:
		RunState.RUN_SETUP:
			return to_state == RunState.INTERMISSION
		RunState.INTERMISSION:
			return to_state == RunState.WAVE_ACTIVE
		RunState.WAVE_ACTIVE:
			return to_state == RunState.INTERMISSION or to_state == RunState.POST_BOSS
		RunState.POST_BOSS:
			return to_state == RunState.INTERMISSION
		RunState.GAME_OVER:
			return false
	return false


func transition_to(new_state: int) -> bool:
	if not is_valid_transition(current_state, new_state):
		_log_event("illegal_fsm_transition", {"from": current_state, "to": new_state})
		return false
	var old_state: int = current_state
	current_state = new_state
	_log_event("state_changed", {"from": old_state, "to": new_state, "wave": current_wave})
	state_changed.emit(old_state, new_state)
	return true


# --- Run Setup & Bootstrap ---------------------------------------------------

## Starts a new run with [param seed_val]. If < 0, uses the pending override; if
## none is set (blank menu seed input, direct scene launch), rolls a fresh random
## seed so every unspecified run is different rather than repeating a fixed default.
func start_new_run(seed_val: int = -1) -> void:
	if current_wave > 0 or not command_log.is_empty():
		run_about_to_restart.emit(current_wave)

	if seed_val >= 0:
		run_seed = seed_val
	elif pending_seed_override >= 0:
		run_seed = pending_seed_override
		pending_seed_override = -1
	else:
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.randomize()
		run_seed = seed_rng.randi_range(1, 9999999)

	var clock: Node = _get_sim_clock_node()
	if clock != null and clock.has_method("reset"):
		clock.call("reset")

	command_log.clear()
	event_log.clear()
	spend_log.clear()
	prev_unit_positions.clear()
	selected_build_tower = null
	selected_placed_tower = null
	_fork_route_confirmed = false
	auto_keep_new_rigs = false
	_reckoning_collected_this_wave = false
	if doctrine_system == null:
		doctrine_system = DoctrineSystem.new()
	doctrine_system.reset(run_seed)
	if tower_system != null:
		tower_system.clear_doctrine_state()
	if active_biome == null or active_biome.id != active_biome_id:
		set_biome(active_biome_id)
	locked_roster = null
	_spawn_cursor = 0
	_all_scheduled_spawned = false
	_boss_died_this_wave = false
	# The front belongs to the RUN, not to the process: without this a new run would inherit the previous
	# run's district, keep the previous score, and stay silent about the change (`test_district_transition`
	# caught it, and it is exactly the kind of state that only shows up on the second run).
	front_district_id = ""
	current_wave = 0
	current_interval = 1
	debug_tainted = god_mode or debug_start_offerings >= 0 or debug_start_scrap >= 0

	current_state = RunState.RUN_SETUP
	strategy_tracker = _StrategyTracker.new()
	_log_command("start_run", {"seed": run_seed})

	# Initialize pure-logic systems with run_seed
	hex_grid = _HexGrid.new(run_seed)
	path_generator = _PathGen.new(run_seed, hex_grid)

	# Bootstrap the initial path (INITIAL_PATH_LENGTH hexes) as extension 0
	path_generator.generate_initial_path(Vector2i.ZERO, INITIAL_PATH_LENGTH)

	# The district field and the mapped ground, both derived (never authored, never mutated):
	# `district_map` is a pure function of the seed AND of the opening path (which is itself derived
	# from the seed), and `reveal_field` is refreshed below and at every growth/preview. Both are
	# presentation, so a replay rebuilds them identically.
	#
	# The opening path is passed as the core's anchors, so the district the run opens in is the city on
	# every seed — see `MapBalanceData.core_anchor_radius`.
	district_map = _DistrictMap.from_library(run_seed, null, path_generator.path_hexes)
	reveal_field = _RevealField.new()
	# Growth reads the same field, so the road follows the city out (see `PathGenerator._score_candidate`
	# term 5). A null map — every headless harness — leaves growth exactly as it was.
	path_generator.district_map = district_map
	# The Sanctum's footprint is reserved before anything renders or steps a tick, so terrain never
	# draws a district under the base and the path can never run through it.
	_sync_base_footprint()
	refresh_reveal()

	unit_leveling = _UnitLeveling.new()
	coverage_tracker = _CoverageTracker.new()
	director = _WaveDirector.new(run_seed, null, [], unit_leveling, coverage_tracker)
	# The run OPENED somewhere, and the first interval should already know where: `refresh_reveal` above
	# ran before the director existed, so the claims are pushed once here as well as on every commit.
	_sync_director_district_claims()
	run_event_system = _RunEventSystem.new(
		_RunEventSystem.compute_event_seed(run_seed),
		_EventLibrary.load_events(),
		_EventLibrary.load_balance()
	)
	_pending_event = null

	# Objective sites: placement is deterministic from the run seed.
	var obj_rng := RandomNumberGenerator.new()
	obj_rng.seed = run_seed ^ 0x0B7EC715
	objective_system = _ObjectiveSystem.new(_ObjectiveLibrary.load_balance(), obj_rng)
	objective_catalog = _ObjectiveLibrary.load_all()
	objective_system.objective_placed.connect(_on_objective_placed)
	objective_system.objective_state_changed.connect(_on_objective_state_changed)
	# Sites are named after the district they settle in (see ObjectiveLandmarkLibrary). The
	# resolver is the district map's own pure lookup, so a replayed run names its sites identically.
	objective_system.set_biome_resolver(_biome_id_at_hex)

	tower_system = _TowerSystem.new(hex_grid, path_generator.path_hexes)
	tower_system.leveling = unit_leveling
	tower_system.offerings = _C.STARTING_OFFERINGS
	tower_system.scrap = _C.STARTING_SCRAP
	tower_system.lives = _C.STARTING_LIVES
	if debug_start_offerings >= 0:
		tower_system.offerings = debug_start_offerings
	if debug_start_scrap >= 0:
		tower_system.scrap = debug_start_scrap
	tower_system.corruption = 0
	max_lives = _C.STARTING_LIVES

	# Register Rogue Entity placeholder in tower_system.unit_defs if present
	var rogue_res := load(ROGUE_ENTITY_PATH) as UnitData
	if rogue_res != null:
		tower_system.unit_defs[rogue_res.id] = rogue_res

	spatial_index = _HexSpatialIndex.new()
	_wire_system_signals()
	sync_derived_interval()

	_log_event("run_setup_complete", {
		"seed": run_seed,
		"initial_path_length": path_generator.path_hexes.size(),
		"lives": lives,
		"offerings": offerings,
		"scrap": scrap,
	})

	currencies_changed.emit(offerings, scrap)
	lives_changed.emit(lives, max_lives)
	corruption_changed.emit(corruption)

	_enter_intermission()


func _wire_system_signals() -> void:
	tower_system.tower_damaged_enemy.connect(_on_tower_damaged_enemy)
	tower_system.tower_cooldown_used.connect(_on_tower_system_cooldown_used)
	tower_system.enemy_died.connect(_on_tower_system_enemy_died)
	tower_system.enemy_leaked.connect(_on_tower_system_enemy_leaked)
	tower_system.boss_killed.connect(_on_tower_system_boss_killed)
	tower_system.boss_leaked.connect(_on_tower_system_boss_leaked)
	tower_system.ability_telegraphed.connect(_on_tower_system_ability_telegraphed)
	tower_system.loss_report_generated.connect(_on_tower_system_loss_report)
	tower_system.lane_bounty_paid.connect(_on_tower_system_lane_bounty_paid)
	tower_system.currency_flow_recorded.connect(_on_tower_system_currency_flow_recorded)
	tower_system.corruption_stage_changed.connect(_on_corruption_stage_changed)
	tower_system.settlement_called.connect(_on_settlement_called)
	tower_system.tower_jammed.connect(_on_tower_system_tower_jammed)
	tower_system.grid_overdrawn_called.connect(_on_grid_overdrawn_called)
	tower_system.load_shedding_started.connect(_on_load_shedding_started)
	tower_system.load_shedding_settled.connect(_on_load_shedding_settled)


## The meter reached its ceiling mid-wave: the settlement is CALLED and sealed until it is collected
## at the next wave start. Relay it to the HUD and the telemetry NOW -- the count and per-leak cost
## named here are the FROZEN pack, i.e. exactly what will spawn.
func _on_settlement_called(rogue_count: int, severity: int, leak_cost: int) -> void:
	_log_event("settlement_called", {
		"wave": current_wave,
		"count": rogue_count,
		"severity": severity,
		"leak_cost": leak_cost,
		"corruption": tower_system.corruption if tower_system != null else 0,
	})
	settlement_called.emit(rogue_count, severity, leak_cost)
	corruption_changed.emit(tower_system.corruption)


## Re-emits the TowerSystem's stage-crossing as a GameState signal so the HUD/telegraph can
## announce a new stage of the Corruption ladder (the "omen").
func _on_corruption_stage_changed(stage_index: int, stage_name: String, omen: bool) -> void:
	corruption_stage_changed.emit(stage_index, stage_name, omen)


## SINGLE SOURCE OF TRUTH for the boss interval.
##
## The interval used to be shadowed by four independent values -- the director's
## `waves_per_interval`, `EventBalanceData.boss_wave_interval` + `first_boss_wave`,
## `PathGenerator.boss_wave_interval` (a bare path_constants constant), and
## `TowerBalanceData.boss_wave_interval` -- none of them derived. Shortening the
## interval by editing only the director therefore desynced the path previews/commits
## (still every 10 waves) from the bosses (now every 5): a boss would commit a growth
## with no preview, breaking the "commit exactly the previewed extension" invariant.
##
## This derives the other three from `director.balance.waves_per_interval`. The event
## and tower balances are DUPLICATED before mutation so the shared .tres instances are
## never changed. Call this after any change to `waves_per_interval` (it is called for
## you at run setup, and by the BalanceBaseline tuning path).
func sync_derived_interval() -> void:
	if director == null or director.balance == null:
		return
	var interval: int = maxi(1, director.balance.waves_per_interval)
	var first_boss: int = maxi(1, director.balance.first_boss_wave)

	if path_generator != null:
		path_generator.boss_wave_interval = interval
		path_generator.first_boss_wave = first_boss

	if run_event_system != null and run_event_system.balance != null:
		var eb: EventBalanceData = run_event_system.balance
		if eb.boss_wave_interval != interval or eb.first_boss_wave != first_boss:
			eb = eb.duplicate() as EventBalanceData
			eb.boss_wave_interval = interval
			eb.first_boss_wave = first_boss
			run_event_system.balance = eb

	if tower_system != null and tower_system.balance != null:
		if tower_system.balance.boss_wave_interval != interval or tower_system.balance.first_boss_wave != first_boss:
			var tb: TowerBalanceData = tower_system.balance.duplicate() as TowerBalanceData
			tb.boss_wave_interval = interval
			tb.first_boss_wave = first_boss
			tower_system.balance = tb


# --- INTERMISSION, WAVE_ACTIVE, POST_BOSS, GAME_OVER -------------------------

## Recomputes which hexes a district's FABRIC composition stands on and tells the grid, so the rules
## follow the display instead of the display quietly covering ground the player was offered.
##
## Derived from the REVEALED area rather than from drawn chunks: the player can only build on ground they
## have mapped, so that is the complete set of hexes where this can matter, and it keeps a rules fact
## from depending on where the camera happens to be. Runs where a reveal refresh runs (wave start,
## growth, preview) rather than per frame, and drops the patch memos first — "clear of the build band"
## is one of the anchor tests, so a grown lane can dissolve a composition outright, and its hexes must
## go back into the buildable pool when it does.
func _refresh_fabric_reserves() -> void:
	if district_map == null or hex_grid == null or reveal_field == null or path_generator == null:
		return
	if district_map.patches.is_empty():
		return
	district_map.clear_patch_cache()
	var reserved: Array[Vector2i] = []
	for h: Vector2i in reveal_field.revealed_hexes():
		if not district_map.patch_candidate_at(h, hex_grid, path_generator, reveal_field):
			continue
		var kit: PatchKitData = district_map.patch_anchor_at(h, hex_grid, path_generator, reveal_field)
		if kit != null:
			reserved.append_array(_PatchLayout.footprint(h, kit))
	hex_grid.set_composition_hexes(reserved)


func _enter_intermission() -> void:
	if current_state == RunState.GAME_OVER:
		return
	transition_to(RunState.INTERMISSION)

	var next_wave: int = current_wave + 1
	current_interval = director.compute_interval_index(next_wave)
	active_faction = director.get_faction_for_wave(next_wave)

	# At the intermission before wave 8 of each interval (8, 18, 28...), request path preview
	if path_generator.is_preview_wave(next_wave):
		var upcoming_boss_wave: int = next_wave + path_generator.preview_lead_waves
		# Breadcrumb: this runs the whole growth search (up to `max_candidates` walks with an
		# H4 lookahead each), which is the single most expensive thing an intermission does.
		RunDiagnostics.crumb("path_preview:ext=%d:w%d" % [path_generator.extension_index, next_wave])
		var preview_res: Dictionary = path_generator.preview_next_extension(upcoming_boss_wave)
		# The preview is a SURVEY: mapping its band here is what makes the destination a place the
		# player can look at before committing to it. Inside the crumb, because mapping walks every
		# committed lane hex against a reveal disk.
		refresh_reveal()
		RunDiagnostics.end_crumb()
		_log_event("path_preview_generated", {
			"wave": next_wave,
			"is_fork": path_generator.preview_is_fork,
			"candidate_count": path_generator.fork_candidates.size(),
			"ghost_len": path_generator.ghost_path_hexes.size(),
			"preview_overlaps": path_generator.preview_overlap_hexes.size(),
		})
		path_preview_ready.emit(preview_res)
		if path_generator.preview_is_fork:
			fork_preview_ready.emit(path_generator.fork_candidates, path_generator.selected_fork_candidate_index)

	# Director builds and LOCKS the next wave's roster
	var branch_mix: Dictionary = _compute_tower_branch_mix()
	var path_summary: Dictionary = _compute_path_layout_summary()
	# Resolve (but do NOT advertise) the upcoming wave's Run-Event so its budget
	# modifier is baked into the locked roster.
	_pending_event = run_event_system.get_event_for_wave(next_wave) if run_event_system != null else null
	RunDiagnostics.crumb("roster_lock:w%d" % next_wave)
	locked_roster = director.generate_wave(next_wave, {
		"tower_branch_mix": branch_mix,
		"path_layout_summary": path_summary,
		"event_budget_mult": _pending_event.budget_mult if _pending_event != null else 1.0,
		"event_id": _pending_event.id if _pending_event != null else "",
		# One danger beat per wave: a Corporate Directive stands down when the next wave start
		# already collects a called settlement or THE LEDGER (boss waves are suppressed inside
		# the director, which knows the schedule itself). A LOAD SHEDDING night is a danger beat
		# like any other, so a notice never stacks on top of the rigs going dark either.
		"suppress_directives": tower_system != null and (
			tower_system.is_settlement_called()
			or tower_system.is_at_reckoning_brink()
			or tower_system.is_late_reckoning_wave(next_wave)
			or _grid_shed_would_collect(next_wave)
		),
	})
	RunDiagnostics.end_crumb()
	_log_event("roster_locked", {
		"wave": next_wave,
		"faction": locked_roster.active_faction,
		"budget": snappedf(locked_roster.budget, 0.01),
		"spent": snappedf(locked_roster.total_cost, 0.01),
		"unspent": snappedf(locked_roster.unspent_budget, 0.01),
		"units": locked_roster.get_total_regular_unit_count(),
		"is_boss": locked_roster.is_boss_wave,
		"is_stars": locked_roster.is_stars_are_right,
		"directives": locked_roster.directives.duplicate(),
	})
	if strategy_tracker != null:
		strategy_tracker.on_intermission_started(next_wave, tower_system, locked_roster)
	intel_updated.emit(locked_roster.intel, locked_roster)

	# THE KEEP CONTRACT ("policy, not procedure"): KEPT rigs are auto-serviced here, at the top
	# of the build phase, so the player SEES the cooled Jank while they can still act on it.
	_apply_keep_contract()

	# DOCTRINE DRAFT: the intermission after a SURVIVED reckoning is the one moment the cult
	# swears a new run-long policy. The draft does not hold the wave -- it is a reward moment,
	# and the cards (each with its bill line) wait until the player picks.
	var draft_was_waiting: bool = doctrine_system != null and doctrine_system.pending
	_open_doctrine_draft_if_earned()
	# A draft that is STILL waiting re-announces itself once per intermission. The pick never holds
	# the wave (nobody is rushed into a signature), but it must never be possible to LOSE the draft
	# to inattention either: on the first shipped Phase C run a draft opened at wave 25 and was
	# still face-up, unpicked, when the run died at wave 47 -- seven reckonings went unpaid-forward.
	if draft_was_waiting:
		_log_event("doctrine_draft_reminder", {"wave": get_upcoming_wave_number()})
		doctrine_draft_reminder.emit(get_upcoming_wave_number())


## THE GRID helpers ---------------------------------------------------------------

## True when the wave with this number would collect a sealed GRID call -- i.e. the call is
## sealed AND the wave is not already carrying another danger beat (boss / settlement / LEDGER).
func _grid_shed_would_collect(wave_number: int) -> bool:
	if tower_system == null or tower_system.power_grid == null:
		return false
	if not tower_system.balance.grid_enabled:
		return false
	if not tower_system.power_grid.called:
		return false
	return not _is_danger_beat_wave(wave_number)


## One danger beat per wave, checked across systems: a boss wave, a wave that collects a called
## settlement (or reaches the brink in the same night), or a due LEDGER. LOAD SHEDDING defers on
## these rather than stacking, exactly the way the Ledger defers to a settlement.
func _is_danger_beat_wave(wave_number: int, roster: WaveRoster = null) -> bool:
	if roster != null and roster.is_boss_wave:
		return true
	if director != null and director.is_boss_wave(wave_number):
		return true
	if tower_system == null:
		return false
	if tower_system.is_settlement_called() or tower_system.is_at_reckoning_brink():
		return true
	return tower_system.is_late_reckoning_wave(wave_number)


## HUD query: does the run stand an outage on the next wave? (False while it defers on a beat.)
func will_grid_shed_next_wave() -> bool:
	if locked_roster != null and current_state == RunState.INTERMISSION:
		return _grid_shed_would_collect(locked_roster.wave_number)
	return _grid_shed_would_collect(current_wave + 1)


## Services every KEPT rig at this intermission: -cool Jank each for `cost` x rigs, paid through
## the single spend() choke point. ALL-OR-NOTHING: if the run cannot afford the whole bill nothing
## is serviced (and the attempt is logged), because a partial service would silently reward
## skipping the contract on the cheap.
func _apply_keep_contract() -> bool:
	if tower_system == null or tower_system.power_grid == null:
		return false
	var contract: Dictionary = tower_system.get_keep_contract()
	var rigs: int = int(contract.get("rigs", 0))
	if rigs <= 0:
		return false
	var cost: int = int(contract.get("cost", 0))
	# Doctrine NIGHT SHIFT discounts servicing; the multiplier is rounded HERE so the charged
	# amount, the logged amount and the spend event are always the same number.
	if doctrine_system != null:
		var keep_mult: float = float(doctrine_system.get_effects().get("keep_cost_mult", 1.0))
		cost = maxi(0, roundi(float(cost) * keep_mult))
	if not spend(Currency.SCRAP, cost, "keep_contract:%d_rigs" % rigs):
		_log_event("keep_contract_unaffordable", {
			"rigs": rigs,
			"cost": cost,
			"scrap": tower_system.scrap,
		})
		return false
	var cooled: int = tower_system.apply_keep_cooling()
	_log_event("keep_contract_applied", {"rigs": rigs, "cost": cost, "cooled": cooled})
	keep_contract_applied.emit(rigs, cost)
	return true


# --- Doctrines ---------------------------------------------------------------

## Opens the doctrine draft when the intermission follows a survived reckoning. A draft that is
## already open is left alone -- cards never re-roll under the player's hand.
func _open_doctrine_draft_if_earned() -> void:
	if not _reckoning_collected_this_wave or doctrine_system == null:
		return
	_reckoning_collected_this_wave = false
	if doctrine_system.pending:
		return
	if not doctrine_system.open_draft():
		return
	_log_event("doctrine_draft_opened", {
		"wave": get_upcoming_wave_number(),
		"options": doctrine_system.current_draft.duplicate(),
	})
	doctrine_draft_opened.emit(doctrine_system.current_draft.duplicate())


## Player or replay command to take the open draft's card at [param index]. Logged, so a replay
## reads the same deck (state) and takes the same card (input).
func request_take_doctrine(index: int) -> bool:
	if doctrine_system == null or not doctrine_system.pending:
		return false
	_log_command("take_doctrine", {"index": index})
	return _apply_take_doctrine(index)


## The take itself, shared by the live request and the replay case: adopts the card, pushes the
## book's aggregated effects and bills into TowerSystem, and books the moment for the HUD.
func _apply_take_doctrine(index: int) -> bool:
	var id: String = doctrine_system.take(index)
	if id == "":
		return false
	_sync_doctrine_effects()
	_log_event("doctrine_taken", {
		"doctrine": id,
		"index": index,
		"wave": get_upcoming_wave_number(),
		"owned": doctrine_system.owned.duplicate(),
		"bill": doctrine_system.get_bill(),
	})
	doctrine_taken.emit(id, doctrine_system.owned.size())
	return true


## Pushes the doctrine book's aggregated numbers into the systems that read them. Cheap and
## idempotent: call whenever the book may have changed (run start, take, wave start).
func _sync_doctrine_effects() -> void:
	if tower_system == null or doctrine_system == null:
		return
	tower_system.apply_doctrine_state(doctrine_system.get_effects(), doctrine_system.get_bill())


## The wave number the NEXT `start_wave()` will actually run. During INTERMISSION that is the wave
## the director has already LOCKED, so a pre-wave warning reads the wave that will really start
## rather than a guess -- and it stays correct across a debug wave jump, which sets `current_wave`
## directly without touching TowerSystem.
func get_upcoming_wave_number() -> int:
	if current_state == RunState.INTERMISSION and locked_roster != null:
		return locked_roster.wave_number
	return current_wave + 1


## Player or script command to start the locked wave from INTERMISSION.
func start_wave() -> bool:
	if current_state != RunState.INTERMISSION:
		return false
	if locked_roster == null:
		return false

	_log_command("start_wave", {"wave": locked_roster.wave_number})
	current_wave = locked_roster.wave_number
	_lives_at_wave_start = lives
	_boss_died_this_wave = false
	_reckoning_collected_this_wave = false
	_sync_doctrine_effects()
	_spawn_cursor = 0
	_all_scheduled_spawned = locked_roster.spawn_schedule.is_empty()

	transition_to(RunState.WAVE_ACTIVE)

	_combat_rng = RandomNumberGenerator.new()
	_combat_rng.seed = _WaveDirector.compute_wave_seed(run_seed, current_wave) ^ 0x5A17

	var pre_off: int = tower_system.offerings
	var pre_scrap: int = tower_system.scrap
	var pre_corr: int = tower_system.corruption

	# Objective state is re-evaluated BEFORE anything spawns, so captured-site enemy
	# buffs apply to this wave's spawns.
	if objective_system != null:
		objective_system.begin_wave(current_wave)
		_refresh_objective_claims()

	# THE GRID: a sealed call is collected on the next wave that is NOT already a danger beat
	# (boss / settlement / LEDGER). On a beat night the outage DEFERS, like the Ledger defers to
	# a settlement -- a standing outage is not cancelled, just queued behind the louder moment.
	if _grid_shed_would_collect(current_wave):
		tower_system.power_grid.begin_collection()

	# Breadcrumb: wave start is where the settlement is collected (Rogue pack spawn), Jank is
	# rolled and the roster's spawn schedule is armed -- the heaviest single call in a wave.
	RunDiagnostics.crumb("wave_start:tower_system:w%d" % current_wave)
	var wave_start_info: Dictionary = tower_system.start_wave(
		current_wave,
		_combat_rng,
		locked_roster.wave_time_window,
		_pending_event.get_duration_modifiers() if _pending_event != null else {},
		locked_roster.directive_mods
	)
	RunDiagnostics.end_crumb()

	# Corporate Directive notices are announced here -- BEFORE the Run-Event banner below -- so
	# that on the rare night where both land, the event (which was never advertised) is the one
	# left on screen, exactly as the Reckoning alert already defers to the event.
	if not locked_roster.directive_entries.is_empty():
		_log_event("directives_served", {
			"wave": current_wave,
			"ids": locked_roster.directives.duplicate(),
		})
		wave_directives_served.emit(locked_roster.directive_entries.duplicate(true))

	# Emit enemy_spawned for all Rogue Entities spawned at 100 Corruption, and gather
	# the data for the RECKONING danger alert (emitted further below).
	var rogue_list: Array = wave_start_info.get("rogue_entities", []) as Array
	if rogue_list.is_empty() and wave_start_info.get("rogue_entity") != null:
		rogue_list = [wave_start_info["rogue_entity"]]
	var rogue_def := load(ROGUE_ENTITY_PATH) as UnitData
	var reckoning_count: int = 0
	var reckoning_leak: int = 0
	var reckoning_spawn_world: Vector3 = Vector3.ZERO
	for r_var: Variant in rogue_list:
		var rogue: CombatUnit = r_var as CombatUnit
		if rogue == null:
			continue
		if rogue_def != null:
			rogue.unit_data = rogue_def
		prev_unit_positions[rogue.unit_id] = rogue.path_position
		_log_event("rogue_entity_spawned", {
			"wave": current_wave,
			"unit_id": rogue.unit_id,
			"level": rogue.spawn_level,
			"hp": snappedf(rogue.max_hp, 0.1),
		})
		if strategy_tracker != null:
			strategy_tracker.on_unit_spawned(rogue, tower_system)
		enemy_spawned.emit(rogue)
		if reckoning_count == 0:
			var lane_hexes: Array[Vector2i] = tower_system.get_lane_hexes(rogue.lane_id)
			reckoning_spawn_world = _HexMath.path_position_to_world(lane_hexes, rogue.path_position, 0.6)
		reckoning_count += 1
		reckoning_leak = maxi(reckoning_leak, rogue.leak_cost)

	if tower_system.offerings != pre_off or tower_system.scrap != pre_scrap:
		currencies_changed.emit(tower_system.offerings, tower_system.scrap)
	if tower_system.corruption != pre_corr:
		corruption_changed.emit(tower_system.corruption)

	coverage_tracker.on_wave_started(current_wave)
	if strategy_tracker != null:
		strategy_tracker.on_wave_started(current_wave, tower_system, coverage_tracker, locked_roster)
	path_generator.on_wave_started(
		current_wave,
		locked_roster.spawn_schedule.size(),
		locked_roster.is_boss_wave
	)

	_apply_pending_event()

	# The RECKONING alert fires AFTER the wave's Run Event so that on the rare wave where
	# both happen, the danger warning is the one left on screen. This is the ONLY moment
	# the player learns Rogues are on the board -- they carry no BOSS tag, so nothing else
	# (BossBar included) announces them.
	if reckoning_count > 0:
		var reckoning_kind: String = String(wave_start_info.get("reckoning_kind", "corruption"))
		# A reckoning was COLLECTED this wave: if the wave is survived, the intermission that
		# follows opens the doctrine draft. Set here, consumed in `_enter_intermission`.
		_reckoning_collected_this_wave = true
		_log_event("reckoning_started", {
			"wave": current_wave,
			"kind": reckoning_kind,
			"count": reckoning_count,
			"severity": int(wave_start_info.get("rogue_severity", 0)),
			"leak_cost": reckoning_leak,
		})
		reckoning_started.emit(
			reckoning_count,
			int(wave_start_info.get("rogue_severity", 0)),
			reckoning_leak,
			reckoning_spawn_world,
			reckoning_kind
		)

	_log_event("wave_started", {
		"wave": current_wave,
		"pick_rationales": locked_roster.pick_rationales,
		"fairness_swaps": locked_roster.fairness_swaps,
	})
	wave_started.emit(current_wave)

	# Immediately spawn any units scheduled at t <= 0.0
	_process_wave_spawns()
	return true


func _on_sim_tick(dt: float, _tick_index: int) -> void:
	if current_state == RunState.GAME_OVER:
		return

	if current_state == RunState.POST_BOSS:
		_post_boss_timer_ticks -= 1
		if _post_boss_timer_ticks <= 0:
			_complete_post_boss_transition()
		return

	if current_state != RunState.WAVE_ACTIVE:
		return

	# Snapshot previous unit path positions for smooth render interpolation
	prev_unit_positions.clear()
	for u: CombatUnit in tower_system.units:
		if u != null and u.is_alive():
			prev_unit_positions[u.unit_id] = u.path_position
	if strategy_tracker != null:
		strategy_tracker.update_unit_positions(tower_system.units)

	var pre_off: int = tower_system.offerings
	var pre_scrap: int = tower_system.scrap
	var pre_corr: int = tower_system.corruption
	var pre_unit_count: int = tower_system.units.size()

	# Spawn scheduled units up to current wave_elapsed_time
	_process_wave_spawns()

	# Step combat simulation by fixed dt
	_in_sim_tick = true
	tower_system.step(dt, _combat_rng)
	_in_sim_tick = false

	# Detect any mid-wave ability-spawned units (SpawnOnTimer, Restructuring escorts, Bid Drone, Supply Pod)
	if tower_system.units.size() > pre_unit_count:
		for u: CombatUnit in tower_system.units:
			if u != null and u.is_alive() and not prev_unit_positions.has(u.unit_id):
				prev_unit_positions[u.unit_id] = u.path_position
				if strategy_tracker != null:
					strategy_tracker.on_unit_spawned(u, tower_system)
				enemy_spawned.emit(u)

	if tower_system.offerings != pre_off or tower_system.scrap != pre_scrap:
		currencies_changed.emit(tower_system.offerings, tower_system.scrap)
	if tower_system.corruption != pre_corr:
		corruption_changed.emit(tower_system.corruption)

	_note_objective_contest()

	# Check wave completion
	if current_state == RunState.WAVE_ACTIVE and _all_scheduled_spawned and _count_living_enemies() == 0:
		_on_wave_cleared()


## Applies the pending Run-Event's one-shot effects and reveals it to the player.
## Called at wave start (never before), so events are never advertised in advance.
func _apply_pending_event() -> void:
	if _pending_event == null:
		return
	var ev: EventData = _pending_event
	var scale: float = 1.0 + ev.instant_scaling_per_wave * float(maxi(0, current_wave - 1))

	if ev.instant_offerings > 0:
		add_currency(Currency.OFFERINGS, maxi(1, roundi(float(ev.instant_offerings) * scale)), "event:" + ev.id)
	if ev.instant_scrap > 0:
		add_currency(Currency.SCRAP, maxi(1, roundi(float(ev.instant_scrap) * scale)), "event:" + ev.id)
	if ev.instant_offerings_pct > 0.0:
		_drain_currency(Currency.OFFERINGS, ev.instant_offerings_pct, ev.id)
	if ev.instant_scrap_pct > 0.0:
		_drain_currency(Currency.SCRAP, ev.instant_scrap_pct, ev.id)
	if ev.instant_corruption != 0:
		tower_system.add_corruption(ev.instant_corruption)
		corruption_changed.emit(tower_system.corruption)
	if ev.instant_rigged_jank != 0:
		for t: TowerInstance in tower_system.towers.values():
			if t.is_rigged():
				t.jank = clampi(
					t.jank + ev.instant_rigged_jank,
					tower_system.balance.jank_min,
					tower_system.balance.jank_cap
				)

	_log_event("run_event", {"wave": current_wave, "event_id": ev.id, "category": ev.category})
	event_triggered.emit(ev.id, ev.display_name, ev.category, ev.get_banner_text(), ev.banner_color)
	if run_event_system != null:
		run_event_system.on_event_fired(current_wave)
	_pending_event = null


## Drains [param pct] of the currently held amount of [param currency] (clamped to >= 0).
func _drain_currency(currency: int, pct: float, event_id: String) -> void:
	if tower_system == null or pct <= 0.0:
		return
	var current: int = tower_system.offerings if currency == Currency.OFFERINGS else tower_system.scrap
	var amount: int = mini(current, maxi(0, roundi(float(current) * pct)))
	if amount <= 0:
		return
	if currency == Currency.OFFERINGS:
		tower_system.offerings = current - amount
		tower_system.record_currency_flow("events", -amount, 0, Vector2i.ZERO, -1, -1)
	else:
		tower_system.scrap = current - amount
		tower_system.record_currency_flow("events", 0, -amount, Vector2i.ZERO, -1, -1)
	_log_event("event_currency_drained", {"currency": currency, "amount": amount, "reason": "event:" + event_id})
	currencies_changed.emit(tower_system.offerings, tower_system.scrap)


func _process_wave_spawns() -> void:
	if locked_roster == null or _all_scheduled_spawned:
		return
	var schedule: Array[Dictionary] = locked_roster.spawn_schedule
	var now_t: float = tower_system.wave_elapsed_time
	while _spawn_cursor < schedule.size():
		var item: Dictionary = schedule[_spawn_cursor]
		var spawn_t: float = float(item.get("spawn_time", 0.0))
		if spawn_t > now_t + 1e-5:
			break
		_spawn_scheduled_item(item)
		_spawn_cursor += 1
	if _spawn_cursor >= schedule.size():
		_all_scheduled_spawned = true


func _spawn_scheduled_item(item: Dictionary) -> CombatUnit:
	var uid: String = String(item.get("unit_id", ""))
	var is_boss: bool = bool(item.get("is_boss", false))
	var b_idx: int = maxi(1, int(item.get("boss_index", 1)))
	# Wave-anchored boss tier: Boss HP and telegraph shortening derive from the WAVE the boss
	# arrives on (see WaveDirector.compute_boss_tier), so the interval controls how OFTEN bosses
	# come, not how hard each one is. Pass -1 for the cycle override so the tier drives the
	# boss's timing multiplier (at the reference interval this equals completed_cycles exactly).
	var b_tier: float = float(item.get("boss_tier", -1.0))
	var lid: int = 0 if is_boss else int(item.get("lane_id", 0))
	var unit: CombatUnit = tower_system.spawn_unit_from_data(
		uid,
		-1.0,
		b_idx,
		_combat_rng,
		-1,
		lid,
		b_tier
	)
	if unit == null:
		return null

	# Apply Offerings per kill = round(unit cost * OFFERINGS_PER_COST)
	if unit.unit_data != null:
		unit.offerings_reward = maxi(1, roundi(float(unit.unit_data.cost) * OFFERINGS_PER_COST))

	# If Director spent excess budget on bonus spawn levels, apply that spawn_level snapshot
	var target_lvl: int = int(item.get("spawn_level", unit.spawn_level))
	if not is_boss and target_lvl > unit.spawn_level and unit.unit_data != null:
		unit.spawn_level = target_lvl
		var hp_mult: float = _UnitLeveling.compute_health_multiplier(target_lvl, unit_leveling.balance)
		var spd_mult: float = _UnitLeveling.compute_speed_multiplier(target_lvl, unit_leveling.balance)
		unit.max_hp = unit.unit_data.base_hp * hp_mult * tower_system.get_wave_enemy_hp_mult()
		unit.hp = unit.max_hp
		unit.speed = unit.unit_data.speed * spd_mult * tower_system.get_wave_enemy_speed_mult()

	prev_unit_positions[unit.unit_id] = unit.path_position
	path_generator.on_enemy_spawned(is_boss)
	_log_event("unit_spawned", {
		"wave": current_wave,
		"unit_id": unit.unit_id,
		"type": unit.unit_type_id,
		"level": unit.spawn_level,
		"hp": snappedf(unit.max_hp, 0.1),
		"is_boss": is_boss,
	})
	if strategy_tracker != null:
		strategy_tracker.on_unit_spawned(unit, tower_system)
	enemy_spawned.emit(unit)
	return unit


func _count_living_enemies() -> int:
	var cnt: int = 0
	for u: CombatUnit in tower_system.units:
		if u != null and u.is_alive():
			cnt += 1
	return cnt


func _on_wave_cleared() -> void:
	if current_state != RunState.WAVE_ACTIVE:
		return

	var duration: float = maxf(1.0, tower_system.wave_elapsed_time)
	coverage_tracker.on_wave_ended(current_wave, duration)
	tower_system.end_wave(current_wave)

	var lives_lost: int = maxi(0, _lives_at_wave_start - lives)
	director.update_rubber_factor(lives_lost)

	# Objective capture resolves at wave end from this wave's contest record.
	if objective_system != null:
		objective_system.end_wave(current_wave)
		_sync_objective_effects()

	_log_event("wave_ended", {
		"wave": current_wave,
		"duration": snappedf(duration, 0.01),
		"lives_lost": lives_lost,
		"rubber_factor": snappedf(director.rubber_factor, 0.01),
	})
	if strategy_tracker != null:
		var digest: Dictionary = strategy_tracker.on_wave_ended(
			current_wave, duration, tower_system, locked_roster
		)
		wave_strategy_evaluated.emit(current_wave, digest)
	wave_ended.emit(current_wave)

	if locked_roster != null and locked_roster.is_boss_wave:
		_enter_post_boss()
	else:
		path_generator.on_wave_ended(current_wave)
		_enter_intermission()


func _enter_post_boss() -> void:
	transition_to(RunState.POST_BOSS)
	_post_boss_timer_ticks = 1 # Completes on next tick or immediately in scripted runs

	# 1. Emit boss_killed if not already emitted when the boss unit died
	if not _boss_died_this_wave:
		_boss_died_this_wave = true
		boss_killed.emit(current_wave)

	# 2. Commit the previewed growth (extension or fork) exactly as previewed
	RunDiagnostics.crumb("post_boss:commit_growth:w%d" % current_wave)
	var growth_res: Dictionary = _commit_growth_and_crush()
	RunDiagnostics.end_crumb()
	_log_event("path_extended", {
		"wave": current_wave,
		"is_fork": bool(growth_res.get("is_fork", false)),
		"lane_id": int(growth_res.get("lane_id", 0)),
		"lane_count": path_generator.get_lane_count(),
		"added_hexes": (growth_res.get("new_hexes", []) as Array).size(),
		"total_path_length": path_generator.path_hexes.size(),
	})
	path_extended.emit(growth_res)

	# 2b. Objectives settle on the newly opened ground.
	RunDiagnostics.crumb("post_boss:objectives:w%d" % current_wave)
	_settle_objectives_on_growth(growth_res)
	RunDiagnostics.end_crumb()

	# 3. Ask the director for the next interval's faction
	RunDiagnostics.crumb("post_boss:faction:w%d" % current_wave)
	var fac_info: Dictionary = director.on_boss_killed(current_wave)
	RunDiagnostics.end_crumb()
	var next_fac: String = String(fac_info.get("next_faction_id", ""))
	var next_logo: String = String(fac_info.get("next_faction_logo", ""))
	_log_event("next_faction_revealed", {
		"wave": current_wave,
		"next_faction": next_fac,
		"next_logo": next_logo,
	})
	next_faction_announced.emit(next_fac, next_logo)

	# 4. Move the camera to the new path section (or new fork drop spawn)
	var new_hexes_committed: Array = growth_res.get("new_hexes", []) as Array
	if not new_hexes_committed.is_empty():
		var spawn_hex: Vector2i = new_hexes_committed[new_hexes_committed.size() - 1] as Vector2i
		var focus_label: String = "Company Drop Spawn" if bool(growth_res.get("is_fork", false)) else "New Path Section"
		camera_focus_requested.emit(_HexMath.hex_to_world(spawn_hex), focus_label)
	elif not path_generator.path_hexes.is_empty():
		var spawn_hex: Vector2i = path_generator.path_hexes[path_generator.path_hexes.size() - 1]
		camera_focus_requested.emit(_HexMath.hex_to_world(spawn_hex), "New Path Section")

	# Transition to INTERMISSION
	_complete_post_boss_transition()


func _complete_post_boss_transition() -> void:
	if current_state != RunState.POST_BOSS:
		return
	_enter_intermission()


func _trigger_game_over(reason: String, report: LossReport = null) -> void:
	if current_state == RunState.GAME_OVER:
		return
	transition_to(RunState.GAME_OVER)
	tower_system.game_over = true
	path_generator.game_over = true
	if report == null:
		report = tower_system.last_loss_report
	if report == null:
		var base_hex: Vector2i = path_generator.path_hexes[0] if not path_generator.path_hexes.is_empty() else Vector2i.ZERO
		report = tower_system.build_loss_report(null, base_hex, 0)
		tower_system.last_loss_report = report
	_log_event("game_over", {
		"reason": reason,
		"wave": current_wave,
		"leaked_unit_id": report.leaked_unit_id,
		"leaked_hex": report.leaked_path_hex,
	})
	loss_report_ready.emit(report)


# --- Economy Choke Point -----------------------------------------------------

## Single economy spending choke point: validates funds, deducts currency,
## syncs with TowerSystem, emits signals, and records to the deterministic log.
func spend(currency: int, amount: int, reason: String) -> bool:
	if amount < 0 or tower_system == null:
		return false
	if amount == 0:
		_record_spend(currency, 0, reason, true)
		return true

	if currency == Currency.OFFERINGS:
		if tower_system.offerings < amount:
			_record_spend(currency, amount, reason, false)
			return false
		tower_system.offerings -= amount
	elif currency == Currency.SCRAP:
		if tower_system.scrap < amount:
			_record_spend(currency, amount, reason, false)
			return false
		tower_system.scrap -= amount
	else:
		return false

	_record_spend(currency, amount, reason, true)
	currency_spent.emit(currency, amount, reason)
	currencies_changed.emit(tower_system.offerings, tower_system.scrap)
	return true


func add_currency(currency: int, amount: int, reason: String = "grant") -> void:
	if amount <= 0 or tower_system == null:
		return
	if currency == Currency.OFFERINGS:
		tower_system.offerings += amount
		if reason.begins_with("event:"):
			tower_system.record_currency_flow("events", amount, 0, Vector2i.ZERO, -1, -1)
	elif currency == Currency.SCRAP:
		tower_system.scrap += amount
		if reason.begins_with("event:"):
			tower_system.record_currency_flow("events", 0, amount, Vector2i.ZERO, -1, -1)
	_log_event("currency_earned", {"currency": currency, "amount": amount, "reason": reason})
	currency_earned.emit(currency, amount, reason)
	currencies_changed.emit(tower_system.offerings, tower_system.scrap)


func _record_spend(currency: int, amount: int, reason: String, ok: bool) -> void:
	var clock: Node = _get_sim_clock_node()
	var tick_idx: int = int(clock.get("tick_count")) if clock != null else 0
	var entry: Dictionary = {
		"tick": tick_idx,
		"currency": currency,
		"amount": amount,
		"reason": reason,
		"ok": ok,
		"offerings_after": offerings,
		"scrap_after": scrap,
	}
	spend_log.append(entry)
	if spend_log.size() > MAX_SPEND_LOG_ENTRIES:
		_trim_rolling_log(spend_log, MAX_SPEND_LOG_ENTRIES, "spend_log")
	_log_event("spend", entry)


# --- Placement & Player Actions (Routed through GameState.spend) -------------

## Reserves the Cult Sanctum's footprint: the SINGLE base hex (`path_hexes[0]`).
##
## The Sanctum was once a 7-hex compound ("a radius-1 disc minus the exit hex", leaving 6). It is now
## a ONE-hex landmark -- a tall tower the cult seized and defaced -- which is both the design ("bound
## to a single hex like the skyscraper tiles", so it can no longer make the 1-hex towers and tiles
## beside it read undersized) and a simplification: its six neighbours are ordinary ground again.
##
## The base hex is `path_hexes[0]` -- and it is also the leak point -- so the path STARTS on it by
## construction rather than stepping into it. Reserving it is what stops terrain drawing a district
## under the Sanctum (TerrainView draws the cleared street lot instead), and every guard already
## covers it via `is_reserved()` without having been taught about the footprint. Later path hexes
## still cannot reach it: H3 rejects any path hex adjacent to a non-consecutive one.
##
## Called from start_new_run, so live runs and replays both get it.
func _sync_base_footprint() -> void:
	if hex_grid == null or path_generator == null:
		return
	var footprint: Array[Vector2i] = []
	if not path_generator.path_hexes.is_empty():
		footprint.append(path_generator.path_hexes[0])
	hex_grid.set_base_hexes(footprint)


## Re-maps the ground around everything the player can currently see: every committed lane, the
## Sanctum's footprint, and the current preview (which is the survey of where the road would go).
##
## [RevealField.refresh] is monotone, so calling this more often than strictly needed is harmless —
## which is why it is called after each growth and after each preview selection rather than being
## threaded through the path generator. It is PRESENTATION ONLY: nothing in the simulation reads it.
func refresh_reveal() -> void:
	if reveal_field == null or path_generator == null or hex_grid == null:
		return
	var committed: Array = path_generator.get_all_path_hexes()
	var ghost: Array = path_generator.ghost_path_hexes
	var base: Array = hex_grid.get_base_hexes()
	reveal_field.refresh(committed, ghost, base)
	_refresh_fabric_reserves()
	_sync_director_district_claims()


## Tells the director which district each lane's ground stands in, so its faction rolls are weighted
## toward the operator of the ground the run has grown into (`ROADMAP.md` §16).
##
## Called from [method refresh_reveal], which runs at run start, at every growth commit and at the
## preview — i.e. exactly the moments the committed ground changes. The director is handed FACTIONS,
## never districts: what it needs to know is "this lane's ground prefers these two", and the weighting
## stays the director's own business.
##
## Determinism: the claims are a pure function of the committed path, which is a pure function of the
## seed plus the player's logged commands, so a replay re-derives the identical claims at the identical
## moment — the interval roll happens at POST_BOSS, after the commit it is weighted by.
func _sync_director_district_claims() -> void:
	if director == null or district_map == null or path_generator == null:
		return
	var claims: Dictionary = {}
	for lane_id: int in range(path_generator.get_lane_count()):
		var lane: Array = path_generator.lanes[lane_id] as Array
		if lane.is_empty():
			continue
		var spawn_hex: Vector2i = lane[lane.size() - 1] as Vector2i
		var district_id: String = district_map.district_id_at(spawn_hex)
		if district_id.is_empty():
			continue
		claims[lane_id] = {
			"district": district_id,
			"operator": district_map.operator_for(district_id),
			"secondary": district_map.secondary_operator_for(district_id),
		}
	director.set_lane_district_claims(claims)
	_announce_front_district()


## Emits [signal front_district_changed] when the MAIN lane's ground has moved to another district. The
## front is the lane the player is watching, and the one whose budget carries the wave.
func _announce_front_district() -> void:
	var front: String = get_front_district_id()
	if front == front_district_id:
		return
	front_district_id = front
	var b: BiomeData = null
	if district_map != null:
		b = district_map.biome_at(get_front_hex())
	front_district_changed.emit(front, b)


## The main lane's spawn end: the hex the run's frontier is at, and the one the front queries read.
func get_front_hex() -> Vector2i:
	if path_generator == null or path_generator.lanes.is_empty():
		return Vector2i.ZERO
	var lane: Array = path_generator.lanes[0] as Array
	if lane.is_empty():
		return Vector2i.ZERO
	return lane[lane.size() - 1] as Vector2i


## The district the run's front (the main lane's spawn end) stands in, or "" when there is none. The
## identity query the HUD, telemetry and the audio mix ask; the RENDERED ground is
## `TerrainView.resolve_display_biome_for_hex`, which may wear a neighbour's look at a seam.
func get_front_district_id() -> String:
	if district_map == null or path_generator == null or path_generator.lanes.is_empty():
		return ""
	var lane: Array = path_generator.lanes[0] as Array
	if lane.is_empty():
		return ""
	return district_map.district_id_at(lane[lane.size() - 1] as Vector2i)

## How much MAPPED ground each district has, as `{ district_id: hex_count }`.
##
## The one place a run can answer "which places did I actually visit, and for how long" — telemetry reads
## it at run end. O(mapped hexes), so it is for reporting moments only, never per frame.
func get_district_composition() -> Dictionary:
	var out: Dictionary = {}
	if district_map == null or reveal_field == null:
		return out
	for h: Vector2i in reveal_field.revealed_hexes():
		var id: String = district_map.district_id_at(h)
		out[id] = int(out.get(id, 0)) + 1
	return out


## The district's biome id at [param hex], for presentation callers (site landmark names). Pure and
## seed-derived, so it can never disagree with what the world draws there.
func _biome_id_at_hex(hex: Vector2i) -> String:
	if district_map == null:
		return ""
	var b: BiomeData = district_map.biome_at(hex)
	return b.id if b != null else ""


## Validates placement at [param hex] for [param tower_id_or_def] and returns
## { "ok": bool, "reason": String, "cost": int }.
func validate_placement(hex: Vector2i, tower_id_or_def: Variant = null) -> Dictionary:
	if tower_system == null or path_generator == null or hex_grid == null:
		return {"ok": false, "reason": "not_initialized", "cost": 0}
	if current_state == RunState.GAME_OVER:
		return {"ok": false, "reason": "game_over", "cost": 0}

	if tower_system.towers_by_hex.has(hex) or hex_grid.is_tower_occupied(hex):
		return {"ok": false, "reason": "occupied_hex", "cost": 0}
	if hex_grid.is_path_hex(hex) or path_generator.path_hexes.has(hex):
		return {"ok": false, "reason": "path_hex", "cost": 0}
	# is_reserved() also reports the base footprint; name it precisely instead.
	if hex_grid.is_base_hex(hex):
		return {"ok": false, "reason": "base_hex", "cost": 0}
	if hex_grid.is_reserved(hex):
		return {"ok": false, "reason": "reserved_hex", "cost": 0}
	if hex_grid.is_blocked(hex):
		return {"ok": false, "reason": "blocked_hex", "cost": 0}
	if not path_generator.is_in_build_zone(hex) and not tower_system.is_within_build_distance_of_path(hex):
		return {"ok": false, "reason": "out_of_build_range", "cost": 0}

	var def: TowerData = tower_system._resolve_tower_def(
		tower_id_or_def if tower_id_or_def != null else selected_build_tower
	)
	if def == null:
		return {"ok": true, "reason": "", "cost": 0}

	if def.id == "the_congregation" and not tower_system.is_adjacent_to_path(hex):
		return {"ok": false, "reason": "not_adjacent_to_path", "cost": 0}

	var cost: int = tower_system.get_tower_build_cost(def)
	if def.is_scrap_build_cost():
		if tower_system.scrap < cost:
			return {"ok": false, "reason": "insufficient_scrap", "cost": cost}
	else:
		if tower_system.offerings < cost:
			return {"ok": false, "reason": "insufficient_offerings", "cost": cost}

	return {"ok": true, "reason": "", "cost": cost}


## Player command: place a tower of [param tower_id_or_def] at [param hex].
func request_place_tower(hex: Vector2i, tower_id_or_def: Variant = null) -> TowerInstance:
	var def: TowerData = tower_system._resolve_tower_def(
		tower_id_or_def if tower_id_or_def != null else selected_build_tower
	)
	if def == null:
		return null
	var check: Dictionary = validate_placement(hex, def)
	if not bool(check["ok"]):
		return null

	var cost: int = int(check["cost"])
	var build_curr: int = Currency.SCRAP if def.is_scrap_build_cost() else Currency.OFFERINGS
	if not spend(build_curr, cost, "build_tower:" + def.id):
		return null

	_log_command("place_tower", {"hex": hex, "tower_id": def.id, "cost": cost})
	var inst: TowerInstance = tower_system.place_tower(hex, def, true)
	if inst != null:
		if def.is_scrap_build_cost():
			inst.total_scrap_spent = cost
			inst.total_offerings_spent = 0
		else:
			inst.total_offerings_spent = cost
			inst.total_scrap_spent = 0
		path_generator.place_tower(hex, inst)
		_log_event("tower_placed", {"tower_id": inst.tower_id, "type": def.id, "hex": hex, "cost": cost})
		tower_placed_on_hex.emit(inst)
		_refresh_objective_claims()
	return inst


## Player command: unlock upgrade [param node_id] on [param tower_or_hex].
func request_upgrade_tower(tower_or_hex: Variant, node_id: String) -> bool:
	var inst: TowerInstance = tower_system._resolve_placed_tower(tower_or_hex)
	if inst == null:
		return false
	var check: Dictionary = tower_system.can_upgrade_tower(inst, node_id, false)
	if not bool(check["ok"]):
		return false
	var node: UpgradeNode = check["node"] as UpgradeNode
	# Rite nodes are paid from the Rites bank that TowerSystem owns (Rites are Corruption spent as
	# a resource, not a routed currency), so they bypass spend() and let upgrade_tower charge the
	# bank itself. Routing EVERY non-Offering currency to Scrap here charged Rite upgrades in Scrap
	# and never touched the bank: spend() rejects RITES, and upgrade_tower was then called with
	# ignore_cost = true, skipping its own Rites deduction. One drawn Rite bought the branch on
	# every tower, and the top bar's Rites readout never moved.
	var is_rite: bool = node.currency == _UpgradeNode.Currency.RITES
	if not is_rite:
		var curr: int = Currency.OFFERINGS if node.currency == _UpgradeNode.Currency.OFFERINGS else Currency.SCRAP
		if not spend(curr, node.cost, "upgrade_tower:%s:%s" % [inst.get_type_id(), node_id]):
			return false
	var pre_rites: int = tower_system.rites

	_log_command("upgrade_tower", {"hex": inst.hex, "tower_id": inst.tower_id, "node_id": node_id, "cost": node.cost})
	var pre_corr: int = tower_system.corruption
	var ok: bool = tower_system.upgrade_tower(inst, node_id, not is_rite)
	if ok:
		if tower_system.corruption != pre_corr:
			corruption_changed.emit(tower_system.corruption)
		if tower_system.rites != pre_rites:
			rites_changed.emit(tower_system.rites, tower_system.get_rogue_attention())
		_log_event("tower_upgraded", {
			"tower_id": inst.tower_id,
			"hex": inst.hex,
			"node_id": node_id,
			"tier": inst.tier,
			"branch": inst.branch,
		})
		# Auto-keep policy: a rig that just came online joins the KEEP contract by itself, so a
		# player who set the policy once never has to ride each new rig's Jank manually.
		if ok and auto_keep_new_rigs and inst.is_rigged() and not inst.keep_enabled:
			tower_system.set_tower_keep(inst, true)
			_log_event("tower_keep_changed", {"tower_id": inst.tower_id, "enabled": true, "auto": true})
			tower_keep_changed.emit(inst)
		tower_upgraded_on_hex.emit(inst, node_id)
	return ok


## Player command: sell tower at [param tower_or_hex].
func request_sell_tower(tower_or_hex: Variant) -> Dictionary:
	var inst: TowerInstance = tower_system._resolve_placed_tower(tower_or_hex)
	if inst == null:
		return {"sold": false, "offerings_refund": 0, "scrap_refund": 0}
	var tid: int = inst.tower_id
	var hex: Vector2i = inst.hex
	_log_command("sell_tower", {"hex": hex, "tower_id": tid})
	var res: Dictionary = tower_system.sell_tower(inst)
	if bool(res.get("sold", false)):
		path_generator.remove_tower(hex)
		if selected_placed_tower == inst:
			select_placed_tower(null)
		_log_event("tower_sold", {
			"tower_id": tid,
			"hex": hex,
			"offerings_refund": int(res["offerings_refund"]),
			"scrap_refund": int(res["scrap_refund"]),
		})
		currencies_changed.emit(offerings, scrap)
		tower_sold_from_hex.emit(tid, hex, res)
		_refresh_objective_claims()
	return res


## Player command: global Penance (pay 40 Offerings to remove 5 Corruption).
func request_penance() -> bool:
	if tower_system == null or not tower_system.can_perform_penance():
		return false
	var cost: int = tower_system.balance.penance_offerings_cost
	if not spend(Currency.OFFERINGS, cost, "penance"):
		return false
	_log_command("penance", {"cost": cost})
	tower_system.add_corruption(-tower_system.balance.penance_corruption_reduction)
	# Penance buys TIME under the accrual model: it is the one lever that pays the cycle's clock
	# down. A Rite draw deliberately does not (see TowerSystem.cycle_accrued).
	tower_system.reduce_cycle_accrued(tower_system.balance.penance_corruption_reduction)
	_log_event("penance_performed", {"corruption": tower_system.corruption})
	corruption_changed.emit(tower_system.corruption)
	penance_performed.emit(tower_system.corruption)
	return true


## True when the cult may draw Rites right now: it needs enough Corruption, and nothing else.
## A held Corruption Reservoir is a DISCOUNT on the draw, not a gate -- gating Rites behind a
## site that appears at random meant the Rite branch could die to map RNG (some seeds rolled no
## Reservoir, or the player never held one), which is the accidental dead branch this removes.
func can_draw_rites(count: int = 1) -> bool:
	if tower_system == null:
		return false
	return tower_system.can_draw_rites(count)


## Player command: draw [param count] Rites, spending Corruption as a resource.
## Drawing needs Corruption only; a held Corruption Reservoir merely cheapens it. Every Rite
## drawn adds permanent Corporate Attention, which is what wakes the Rogue Entities -- so this
## trades a spike of risk for a steady one rather than dodging the danger.
func request_draw_rites(count: int = 1) -> bool:
	if tower_system == null:
		return false
	var n: int = maxi(1, count)
	if not can_draw_rites(n):
		return false
	if not tower_system.draw_rites(n):
		return false
	_log_command("draw_rites", {"count": n})
	_log_event("rites_drawn", {
		"count": n,
		"rites": tower_system.rites,
		"corruption": tower_system.corruption,
		"attention": tower_system.get_rogue_attention(),
	})
	corruption_changed.emit(tower_system.corruption)
	rites_changed.emit(tower_system.rites, tower_system.get_rogue_attention())
	return true


## Player command: Rigged tower maintenance (pay 15 Scrap to lower Jank by 10).
func request_maintenance(tower_or_hex: Variant) -> bool:
	var inst: TowerInstance = tower_system._resolve_placed_tower(tower_or_hex)
	if inst == null or not tower_system.can_perform_maintenance(inst):
		return false
	var cost: int = tower_system.balance.maintenance_scrap_cost
	if not spend(Currency.SCRAP, cost, "maintenance:%d" % inst.tower_id):
		return false
	_log_command("maintenance", {"hex": inst.hex, "tower_id": inst.tower_id, "cost": cost})
	inst.jank = clampi(
		inst.jank - tower_system.balance.maintenance_jank_reduction,
		tower_system.balance.jank_min,
		tower_system.balance.jank_cap
	)
	_log_event("maintenance_performed", {"tower_id": inst.tower_id, "jank": inst.jank})
	tower_maintained.emit(inst)
	return true


## Player command: toggle one Rigged tower's KEEP flag -- KEPT rigs are auto-serviced at every
## intermission (-10 Jank for 15 Scrap each, paid through spend()), so staying cool is a POLICY
## the player sets once rather than a chore they repeat. [param forced] >= 0 sets the flag
## explicitly (used by replay, so the same logged command always lands the same way).
func request_toggle_keep(tower_or_hex: Variant, forced: int = -1) -> bool:
	var inst: TowerInstance = tower_system._resolve_placed_tower(tower_or_hex)
	if inst == null or not inst.is_rigged():
		return false
	var enabled: bool = (not inst.keep_enabled) if forced < 0 else (forced != 0)
	tower_system.set_tower_keep(inst, enabled)
	_log_command("toggle_keep", {"hex": inst.hex, "tower_id": inst.tower_id, "enabled": enabled})
	_log_event("tower_keep_changed", {"tower_id": inst.tower_id, "enabled": enabled})
	tower_keep_changed.emit(inst)
	return true


## Player command: policy toggle -- a newly unlocked rig joins the KEEP contract automatically.
func request_toggle_auto_keep() -> bool:
	auto_keep_new_rigs = not auto_keep_new_rigs
	_log_command("toggle_auto_keep", {"enabled": auto_keep_new_rigs})
	_log_event("auto_keep_changed", {"enabled": auto_keep_new_rigs})
	return auto_keep_new_rigs


func _on_tower_system_tower_jammed(tower_id: int, hex: Vector2i) -> void:
	tower_jammed.emit(tower_id, hex)


func _on_grid_overdrawn_called(overage: int, next_wave: int) -> void:
	_log_event("grid_overdrawn", {"wave": current_wave, "overage": overage})
	load_shedding_called.emit(overage, next_wave)


func _on_load_shedding_started(wave_number: int) -> void:
	var rigs: int = 0
	if tower_system != null:
		for t: TowerInstance in tower_system.towers.values():
			if t.is_rigged():
				rigs += 1
	_log_event("load_shedding_started", {"wave": wave_number, "rigs": rigs})
	load_shedding_started.emit(wave_number)


func _on_load_shedding_settled(wave_number: int) -> void:
	_log_event("load_shedding_settled", {"wave": wave_number})
	load_shedding_settled.emit(wave_number)


## Player command: pay 50% of tower base cost in Offerings to cleanse enemy conversion/channel early.
func request_cleanse_tower(tower_or_hex: Variant) -> bool:
	var inst: TowerInstance = tower_system._resolve_placed_tower(tower_or_hex)
	if inst == null:
		return false
	if not inst.converted_by_enemy and inst.being_channeled_by_unit_id < 0:
		return false
	var cost: int = inst.get_cleanse_cost()
	if not spend(Currency.OFFERINGS, cost, "cleanse_tower:%d" % inst.tower_id):
		return false
	_log_command("cleanse_tower", {"hex": inst.hex, "tower_id": inst.tower_id, "cost": cost})
	var ok: bool = tower_system.cleanse_tower(inst, true)
	if ok:
		_log_event("tower_cleansed", {"tower_id": inst.tower_id, "hex": inst.hex})
		tower_maintained.emit(inst)
	return ok


# --- Selection & Build Mode Helpers ------------------------------------------

func set_build_tower(tower_def: TowerData) -> void:
	selected_build_tower = tower_def
	if tower_def != null:
		select_placed_tower(null)
	build_mode_changed.emit(selected_build_tower)


func cancel_build_mode() -> void:
	if selected_build_tower != null:
		selected_build_tower = null
		build_mode_changed.emit(null)


func select_placed_tower(tower: TowerInstance) -> void:
	if selected_placed_tower == tower:
		return
	selected_placed_tower = tower
	selected_tower_changed.emit(selected_placed_tower)


func get_tower_at_hex(hex: Vector2i) -> TowerInstance:
	if tower_system == null:
		return null
	return tower_system.towers_by_hex.get(hex, null) as TowerInstance


# --- Signal Handlers from TowerSystem ----------------------------------------

func _on_tower_damaged_enemy(
	tower_id: int,
	tower_type: String,
	unit_id: int,
	unit_tags: Array,
	amount: float,
	damage_tag: int
) -> void:
	coverage_tracker.on_tower_damaged_enemy(
		tower_id, tower_type, unit_id, unit_tags, amount, damage_tag, current_wave
	)
	if tower_system != null and tower_system._in_continuous_dot_tick:
		return
	tower_damaged_enemy.emit(tower_id, tower_type, unit_id, unit_tags, amount, damage_tag)


func _on_tower_system_cooldown_used(
	tower_id: int,
	tower_type: String,
	ability_id: String,
	hex: Vector2i
) -> void:
	tower_cooldown_used.emit(tower_id, tower_type, ability_id, hex)


func _on_tower_system_enemy_died(unit_id: int) -> void:
	path_generator.on_enemy_died(unit_id)
	if strategy_tracker != null:
		var last_pos: float = float(prev_unit_positions.get(unit_id, -1.0))
		strategy_tracker.on_unit_died(unit_id, last_pos)
	_log_event("enemy_died", {"unit_id": unit_id, "wave": current_wave})
	if not _in_sim_tick:
		currencies_changed.emit(offerings, scrap)
		# Rite nodes convert their own kills into Corruption, so the meter can move mid-wave.
		# Same guard as the currency readout above, so the top bar's Corruption/Rites readout
		# does not lag all the way to the next wave boundary.
		corruption_changed.emit(corruption)
	enemy_died.emit(unit_id)


func _on_tower_system_enemy_leaked(unit_id: int, leak_cost: int) -> void:
	if god_mode:
		tower_system.lives = max_lives
		lives_changed.emit(tower_system.lives, max_lives)
		enemy_leaked.emit(unit_id, 0)
		return
	path_generator.on_enemy_leaked(unit_id, leak_cost)
	if strategy_tracker != null:
		strategy_tracker.on_unit_leaked(unit_id, leak_cost)
	_log_event("enemy_leaked", {"unit_id": unit_id, "leak_cost": leak_cost, "lives": lives})
	lives_changed.emit(lives, max_lives)
	currencies_changed.emit(offerings, scrap)
	enemy_leaked.emit(unit_id, leak_cost)
	if lives <= 0:
		_trigger_game_over("lives_depleted", tower_system.last_loss_report)


func _on_tower_system_boss_killed(wave_num: int) -> void:
	_boss_died_this_wave = true
	path_generator.on_boss_killed(wave_num)
	_log_event("boss_killed", {"wave": wave_num})
	boss_killed.emit(wave_num)


func _on_tower_system_boss_leaked(wave_num: int) -> void:
	if god_mode:
		tower_system.game_over = false
		tower_system.lives = max_lives
		lives_changed.emit(tower_system.lives, max_lives)
		return
	path_generator.on_boss_leaked(wave_num)
	_log_event("boss_leaked", {"wave": wave_num})
	lives_changed.emit(0, max_lives)
	boss_leaked.emit(wave_num)
	_trigger_game_over("boss_leaked", tower_system.last_loss_report)


func _on_tower_system_ability_telegraphed(ev: Dictionary) -> void:
	if strategy_tracker != null:
		strategy_tracker.on_ability_telegraphed(ev)
	_log_event("ability_telegraphed", {
		"ability_id": String(ev.get("ability_id", "")),
		"event": String(ev.get("event", "")),
		"unit_id": int(ev.get("unit_id", -1)),
	})
	ability_telegraphed.emit(ev)


## ---- THE DROP ROUTE DECISION ---------------------------------------------------------------
##
## The fork preview is the one moment a run's ground changes shape, and the lane the next drop cuts
## decides where the fighting will happen and which towers it crushes. It used to be a row of buttons
## the player could simply never notice: the generator silently previewed route A, the wave started
## anyway, and the route was committed from a pick nobody made.
##
## So the decision is BURNED IN: while a fork preview is live the next wave is held (see
## [method start_wave]) until the player picks a route. The state is UI-facing only -- the simulation
## always holds a selected candidate, so replays and headless harnesses are untouched -- and it is
## reported through [signal fork_decision_changed] so every HUD surface can answer it.

## True while a fork preview is live and no route has been picked: the wave is held.
func is_fork_decision_pending() -> bool:
	return (
		not _fork_route_confirmed
		and path_generator != null
		and path_generator.preview_is_fork
		and not path_generator.fork_candidates.is_empty()
	)


## True once the player has picked the route the next drop will cut.
func is_fork_route_confirmed() -> bool:
	return _fork_route_confirmed


## The route the run is holding, or -1 when no fork preview is active.
func get_chosen_fork_route_index() -> int:
	if path_generator == null or not path_generator.preview_is_fork:
		return -1
	if path_generator.fork_candidates.is_empty():
		return -1
	return clampi(path_generator.selected_fork_candidate_index, 0, path_generator.fork_candidates.size() - 1)


## Player command: PICK the route the next drop will cut (the decision panel's action, or a click on
## the route on the map). Picking is what releases the wave; the route still commits after the boss.
func request_confirm_fork_route(candidate_index: int) -> bool:
	return _choose_fork_route(candidate_index, "confirm_fork_route")


## Player command: re-open a settled decision, so the cult can look at the other routes again. The
## wave is held again until a route is re-picked -- an open question is not a decision.
func request_reopen_fork_decision() -> bool:
	if path_generator == null or not path_generator.preview_is_fork or not _fork_route_confirmed:
		return false
	_fork_route_confirmed = false
	_log_command("reopen_fork_decision", {})
	_log_event("fork_decision_reopened", {"wave": current_wave})
	_emit_fork_decision_state()
	return true


## Asks every HUD surface to point the player at the open route decision (expands the panel, sounds
## the refusal, flashes the banner). A no-op when there is nothing to decide.
func request_fork_decision_attention(reason: String = "button") -> void:
	if not is_fork_decision_pending():
		return
	fork_decision_attention_requested.emit(reason)


## Player command: start the locked wave (Space, or the Start Wave button).
##
## THIS is the seam the drop-route decision holds: while a fork is surveyed and no route is held, the
## wave waits for the pick and asking is what raises the decision. `start_wave()` itself stays
## unconditional on purpose -- it is what replays, the balance harnesses and the debug panel drive, and
## holding those on a decision a bot cannot answer would silently stall every headless run at the first
## fork (measured: the ablation presets all stopped at wave 18, the first wave a fork can hold).
func request_start_wave() -> bool:
	if is_fork_decision_pending():
		_log_event("wave_start_held_by_fork_decision", {
			"wave": get_upcoming_wave_number(),
			"candidates": path_generator.fork_candidates.size(),
		})
		fork_decision_attention_requested.emit("wave_blocked")
		return false
	return start_wave()


func _choose_fork_route(candidate_index: int, command_name: String) -> bool:
	if path_generator == null or not path_generator.preview_is_fork:
		return false
	if not path_generator.select_fork_candidate(candidate_index):
		return false
	_log_command(command_name, {"index": candidate_index})
	var cand: Dictionary = path_generator.fork_candidates[path_generator.selected_fork_candidate_index]
	_log_event("fork_route_chosen", {
		"index": path_generator.selected_fork_candidate_index,
		"label": String(cand.get("label", "")),
		"is_new_lane": bool(cand.get("is_new_lane", false)),
		"condemned_count": (cand.get("condemned_hexes", []) as Array).size(),
	})
	# The pick IS the confirmation: the route now commits after the boss unless the player re-opens
	# the decision, and the wave no longer waits on it.
	_fork_route_confirmed = true
	fork_candidate_selected.emit(path_generator.selected_fork_candidate_index, cand)
	# Switching routes re-surveys: the newly selected candidate's band is now the ground the player is
	# being shown. Reveal only ever ADDS, so the abandoned route's band stays mapped.
	refresh_reveal()
	# NOTE: this deliberately does NOT re-emit `path_preview_ready`. That signal means "a preview was
	# GENERATED", and it is what opens (and re-opens) the route decision -- emitting it on a pick would
	# immediately un-pick the route the player just chose. `fork_candidate_selected` above is the
	# change notification the world and the panel refresh from.
	_emit_fork_decision_state()
	return true


## Player command: pick the route for the next drop (a click on a route on the map).
func request_select_fork_candidate(candidate_index: int) -> bool:
	return _choose_fork_route(candidate_index, "select_fork_candidate")


func _on_path_preview_ready(_preview_result: Dictionary) -> void:
	# A fresh survey re-opens the question: whatever route the previous cycle settled on is gone.
	_fork_route_confirmed = false
	_emit_fork_decision_state()


func _on_path_extended_clear_fork_decision(_growth_result: Dictionary) -> void:
	# The drop landed: the decision is answered by the ground itself.
	_fork_route_confirmed = false
	_emit_fork_decision_state()


func _emit_fork_decision_state() -> void:
	fork_decision_changed.emit(is_fork_decision_pending(), get_chosen_fork_route_index())


## Commits path growth (extension or fork), crushes any towers on the committed fork hexes
## into that lane's 100% Kill Bounty Pool, and syncs all lanes to TowerSystem.
func _commit_growth_and_crush() -> Dictionary:
	var growth_res: Dictionary = path_generator.commit_extension()
	# Committed ground is mapped ground: the road's arrival is what opens the district it entered.
	refresh_reveal()
	var is_fork: bool = bool(growth_res.get("is_fork", false))
	var lid: int = int(growth_res.get("lane_id", 0))
	var new_hexes: Array[Vector2i] = []
	for h_var: Variant in (growth_res.get("new_hexes", []) as Array):
		new_hexes.append(h_var as Vector2i)

	# A fork commit crushes EVERY tower on the committed fork hexes; a main-lane condemn commit
	# crushes only the towers its starving route had to pass through.
	var condemned_towers: Array[Vector2i] = []
	if is_fork:
		condemned_towers = new_hexes
	else:
		for cv: Variant in (growth_res.get("condemned_tower_hexes", []) as Array):
			condemned_towers.append(cv as Vector2i)

	if tower_system != null and not condemned_towers.is_empty():
		var crush_res: Dictionary = tower_system.crush_towers_on_hexes(condemned_towers, lid)
		var crushed_list: Array = crush_res.get("crushed", []) as Array
		var bounty_off: int = int(crush_res.get("bounty_offerings_added", 0))
		var bounty_scr: int = int(crush_res.get("bounty_scrap_added", 0))
		growth_res["crushed_towers"] = crushed_list
		growth_res["bounty_offerings_added"] = bounty_off
		growth_res["bounty_scrap_added"] = bounty_scr
		for c_var: Variant in crushed_list:
			var c_info: Dictionary = c_var as Dictionary
			var c_tid: int = int(c_info.get("tower_id", -1))
			var c_hex: Vector2i = c_info.get("hex", Vector2i.ZERO) as Vector2i
			path_generator.remove_tower(c_hex)
			if selected_placed_tower != null and selected_placed_tower.tower_id == c_tid:
				select_placed_tower(null)
			tower_sold_from_hex.emit(c_tid, c_hex, {
				"sold": true,
				"crushed": true,
				"offerings_refund": 0,
				"scrap_refund": 0,
			})
		if not crushed_list.is_empty():
			if is_fork:
				_log_event("towers_crushed_by_fork", {
					"wave": current_wave,
					"lane_id": lid,
					"crushed_count": crushed_list.size(),
					"bounty_offerings": bounty_off,
					"bounty_scrap": bounty_scr,
				})
				towers_crushed_by_fork.emit(lid, crushed_list, bounty_off, bounty_scr)
			else:
				_log_event("towers_crushed_by_growth", {
					"wave": current_wave,
					"crushed_count": crushed_list.size(),
					"bounty_offerings": bounty_off,
					"bounty_scrap": bounty_scr,
				})
				towers_crushed_by_growth.emit(lid, crushed_list, bounty_off, bounty_scr)

	if tower_system != null:
		tower_system.set_lanes(path_generator.lanes)
	_refresh_objective_claims()
	return growth_res


func _on_tower_system_lane_bounty_paid(
	lane_id: int,
	unit_id: int,
	offerings_paid: int,
	scrap_paid: int,
	offerings_remaining: int,
	scrap_remaining: int
) -> void:
	_log_event("lane_bounty_claimed", {
		"wave": current_wave,
		"lane_id": lane_id,
		"unit_id": unit_id,
		"offerings_paid": offerings_paid,
		"scrap_paid": scrap_paid,
		"offerings_remaining": offerings_remaining,
		"scrap_remaining": scrap_remaining,
	})
	lane_bounty_claimed.emit(lane_id, unit_id, offerings_paid, scrap_paid)


func _on_tower_system_currency_flow_recorded(
	source: String,
	offerings_delta: int,
	scrap_delta: int,
	hex: Vector2i,
	unit_id: int,
	tower_id: int
) -> void:
	currency_flow_recorded.emit(source, offerings_delta, scrap_delta, hex, unit_id, tower_id)


func _on_tower_system_loss_report(report: LossReport) -> void:
	if not god_mode and current_state != RunState.GAME_OVER:
		_trigger_game_over("loss_report", report)


# --- Summaries for Director --------------------------------------------------

func _compute_tower_branch_mix() -> Dictionary:
	var rev: int = 0
	var rig: int = 0
	var rite_cnt: int = 0
	var t1_cnt: int = 0
	var t2_shared_cnt: int = 0
	var cong: int = 0
	if tower_system != null:
		for t: TowerInstance in tower_system.towers.values():
			if t.is_revealed():
				rev += 1
			elif t.is_rigged():
				rig += 1
			elif t.is_rite():
				rite_cnt += 1
			elif t.tier >= 2:
				t2_shared_cnt += 1
			else:
				t1_cnt += 1
			if t.get_type_id() == "the_congregation":
				cong += 1
	return {
		"revealed": rev,
		"rigged": rig,
		"rite": rite_cnt,
		"t1": t1_cnt,
		"t2_shared": t2_shared_cnt,
		"congregation": cong,
	}


## True when [param hex] is within the effective range of at least one placed tower.
func _is_hex_covered_by_tower(hex: Vector2i) -> bool:
	if tower_system == null:
		return false
	for t: TowerInstance in tower_system.towers.values():
		if t == null:
			continue
		if _HexMath.distance(hex, t.hex) <= tower_system.get_effective_tower_range_hexes(t):
			return true
	return false


# --- Objective integration ----------------------------------------------------

func _on_objective_placed(instance: ObjectiveInstance) -> void:
	_log_event("objective_placed", {
		"wave": current_wave,
		"objective_id": instance.get_id(),
		"hex": instance.hex,
	})
	objective_placed.emit(instance)
	objectives_changed.emit(objective_system)


func _on_objective_state_changed(instance: ObjectiveInstance, old_state: int, new_state: int) -> void:
	_log_event("objective_state_changed", {
		"wave": current_wave,
		"objective_id": instance.get_id(),
		"hex": instance.hex,
		"from": old_state,
		"to": new_state,
	})
	objective_state_changed.emit(instance, old_state, new_state)
	objectives_changed.emit(objective_system)
	_sync_objective_effects()


## Settles objective sites on the ground a growth just opened. Shared by POST_BOSS
## and the debug growth command so the two can never drift apart -- a bare
## commit_extension() leaves the new ground empty and hides the whole system.
func _settle_objectives_on_growth(growth_res: Dictionary) -> void:
	if objective_system == null:
		return
	var raw_new: Array = growth_res.get("new_hexes", []) as Array
	var new_hexes: Array[Vector2i] = []
	for h: Vector2i in raw_new:
		new_hexes.append(h)
	objective_system.place_for_growth(
		new_hexes, hex_grid, tower_system, current_wave, objective_catalog
	)
	_refresh_objective_claims()


## Debug only: grows the path AND settles objectives on it, exactly as POST_BOSS
## does, so debug tooling reaches the same state real play would.
func debug_force_growth() -> Dictionary:
	if path_generator == null:
		return {}
	var growth_res: Dictionary = _commit_growth_and_crush()
	path_extended.emit(growth_res)
	_settle_objectives_on_growth(growth_res)
	return growth_res


## Attaches the ObjectiveSystem to the TowerSystem (so objective effects are
## evaluated as REGION AURAS at the queried hex) and pushes the one genuinely
## global effect, the Corruption ceiling. Must run BEFORE a wave spawns anything.
func _sync_objective_effects() -> void:
	if objective_system == null or tower_system == null:
		return
	tower_system.objective_system = objective_system
	tower_system.apply_objective_effects(
		objective_system.get_revealed_damage_bonus(),
		objective_system.get_corruption_cap_bonus(),
		objective_system.get_jam_duration_mult(),
		objective_system.get_rite_cost_discount()
	)


## Re-evaluates which sites the cult holds (live tower presence), then syncs effects.
func _refresh_objective_claims() -> void:
	if objective_system == null or tower_system == null:
		return
	objective_system.refresh_claims(tower_system, current_wave)
	_sync_objective_effects()


## Feeds live enemy positions to the capture tracker. Near-free when nothing is unclaimed.
func _note_objective_contest() -> void:
	if objective_system == null or tower_system == null:
		return
	if not objective_system.has_unclaimed_sites():
		return
	var hexes: Array[Vector2i] = []
	for u: CombatUnit in tower_system.units:
		if u != null and u.is_alive():
			hexes.append(tower_system.get_unit_hex(u))
	objective_system.note_contested(hexes)


## Builds the path-layout signal consumed by the Adaptive Wave Director.
##
## Emitted keys (all real, derived from the committed path and placed towers):
##   path_length, overlap_count, dense_overlap_zones               — geometry
##   undefended_preview_hexes, has_undefended_preview_stretch      — preview coverage
##   long_exposed_stretches, longest_exposed_stretch               — longest uncovered run
##   wave_time_window                                             — fixed spawn window
## Threshold-based flags (has_long_exposed_stretch, has_dense_overlap_zones) are
## intentionally NOT emitted: the director derives them from its own balance
## thresholds so those stay tunable.
func _compute_path_layout_summary() -> Dictionary:
	if path_generator == null:
		return {}

	# Preview coverage: ghost hexes with no tower in range.
	var undefended_preview: int = 0
	for gh: Vector2i in path_generator.ghost_path_hexes:
		if not _is_hex_covered_by_tower(gh):
			undefended_preview += 1

	# Longest contiguous run of committed path hexes with no tower coverage.
	var longest_exposed: int = 0
	var current_run: int = 0
	for ph: Vector2i in path_generator.path_hexes:
		if _is_hex_covered_by_tower(ph):
			current_run = 0
		else:
			current_run += 1
			longest_exposed = maxi(longest_exposed, current_run)

	# NOTE: no max_deliverable_units is emitted. A unit-count cap below
	# MAX_UNITS_PER_WAVE silently disables the director's excess-budget -> bonus-level
	# compensation (it gates on total_units >= max_units_per_wave), which makes waves
	# WEAKER, not denser: e.g. wave 25 went from 60 units @ +19 levels (321/321 budget)
	# to 44 units @ +4 levels (184/321). Path length must not cap unit count.
	var path_length: int = path_generator.path_hexes.size()

	# Unclaimed golden strongholds: overlap hexes not yet occupied by a tower.
	var unclaimed_overlaps: int = 0
	for oh: Vector2i in path_generator.persistent_overlap_hexes:
		if tower_system == null or not tower_system.towers_by_hex.has(oh):
			unclaimed_overlaps += 1

	var lane_cnt: int = path_generator.get_lane_count()
	var lane_ages: Array[int] = []
	for lid in range(lane_cnt):
		lane_ages.append(path_generator.get_lane_age_waves(lid, current_wave + 1))

	return {
		"path_length": path_length,
		"lane_count": lane_cnt,
		"lane_ages": lane_ages,
		"overlap_count": path_generator.persistent_overlap_hexes.size(),
		"dense_overlap_zones": unclaimed_overlaps,
		"undefended_preview_hexes": undefended_preview,
		"has_undefended_preview_stretch": undefended_preview > 0,
		"long_exposed_stretches": longest_exposed,
		"longest_exposed_stretch": longest_exposed,
		"wave_time_window": _DirectorBalance.DEFAULT_WAVE_TIME_WINDOW,
	}


# --- Deterministic Command & Event Logging -----------------------------------

func _current_tick() -> int:
	var clock: Node = _get_sim_clock_node()
	return int(clock.get("tick_count")) if clock != null else 0


func _log_command(command_name: String, payload: Dictionary = {}) -> void:
	var enriched: Dictionary = payload.duplicate(true)
	if command_name == "place_tower" and enriched.has("hex") and path_generator != null:
		var h: Vector2i = _parse_hex_variant(enriched["hex"])
		var spatial: Dictionary = _StrategyTracker.compute_hex_spatial_context(h, path_generator.path_hexes)
		enriched["is_overlap_hex"] = bool(spatial.get("is_overlap_hex", false))
		enriched["min_path_dist"] = int(spatial.get("min_path_dist", 0))
		enriched["path_progress_ratio"] = float(spatial.get("path_progress_ratio", 0.5))
	var entry: Dictionary = {
		"tick": _current_tick(),
		"wave": current_wave,
		"state": current_state,
		"command": command_name,
		"payload": enriched,
	}
	command_log.append(entry)
	if strategy_tracker != null:
		strategy_tracker.on_command_recorded(entry, tower_system)
	command_recorded.emit(entry)


## Marks the current run as tainted by a debug cheat/command and logs it.
func record_debug_action(action_name: String, details: Dictionary = {}) -> void:
	debug_tainted = true
	var p: Dictionary = details.duplicate(true)
	p["action"] = action_name
	_log_event("debug_action", p)


## Hard ceiling on the rolling DIAGNOSTIC logs. An endless run must not grow memory without
## bound: measured on a real headless run, `event_log` + `spend_log` are the dominant per-wave
## growth (~200 KB/wave, ~2/3 of all growth), exactly because they are kept for the whole run by
## design. Past the cap the OLDEST entries are dropped, which is what every live consumer actually
## reads (the HUD, the post-run debrief, telemetry). See [method _trim_rolling_log].
##
## [member command_log] is deliberately NOT capped: it is the deterministic replay INPUT, so
## trimming it would silently break `replay_command_log()` -- a long-run memory trade-off that is
## the caller's to make, not ours to make behind their back.
const MAX_EVENT_LOG_ENTRIES: int = 60000
const MAX_SPEND_LOG_ENTRIES: int = 20000
## Fraction of a capped log kept when it overflows. Kept well above half so a trim happens rarely
## (the trim itself is O(n)) while still leaving generous headroom before the next one.
const LOG_TRIM_KEEP_RATIO: float = 0.8


func _log_event(event_name: String, payload: Dictionary = {}) -> void:
	var entry: Dictionary = {
		"tick": _current_tick(),
		"event": event_name,
		"payload": payload.duplicate(true),
	}
	event_log.append(entry)
	if event_log.size() > MAX_EVENT_LOG_ENTRIES:
		_trim_rolling_log(event_log, MAX_EVENT_LOG_ENTRIES, "event_log")


## Drops the oldest entries of a rolling log when it overflows its cap, keeping the newest
## [constant LOG_TRIM_KEEP_RATIO] of it. Mutates [param entries] IN PLACE (an Array is a reference,
## but re-assigning the parameter would only rebind the local), and leaves a visible `log_trimmed`
## marker on the event log so a trimmed run is never mistaken for a complete one.
func _trim_rolling_log(entries: Array, cap: int, label: String) -> void:
	var keep: int = maxi(1, int(float(cap) * LOG_TRIM_KEEP_RATIO))
	var dropped: int = entries.size() - keep
	if dropped <= 0:
		return
	entries.assign(entries.slice(dropped))
	if label == "event_log":
		_log_event("log_trimmed", {"log": label, "dropped": dropped, "cap": cap})


## Replays a recorded command log deterministically from [param seed_val].
func replay_command_log(seed_val: int, recorded_commands: Array[Dictionary], total_ticks: int) -> void:
	var clock: Node = _get_sim_clock_node()
	if clock != null:
		clock.set("manual_mode", true)

	is_replaying = true
	start_new_run(seed_val)

	# Group commands by tick
	var by_tick: Dictionary = {}
	for cmd: Dictionary in recorded_commands:
		var cname: String = String(cmd.get("command", ""))
		if cname == "start_run":
			continue
		var t: int = int(cmd.get("tick", 0))
		if not by_tick.has(t):
			by_tick[t] = []
		(by_tick[t] as Array).append(cmd)

	# Execute tick 0 commands before stepping
	if by_tick.has(0):
		for cmd: Dictionary in (by_tick[0] as Array):
			_execute_replayed_command(cmd)

	for step_i in range(1, total_ticks + 1):
		if clock != null and clock.has_method("step_ticks"):
			clock.call("step_ticks", 1)
		else:
			_on_sim_tick(1.0 / 30.0, step_i)
		if by_tick.has(step_i):
			for cmd: Dictionary in (by_tick[step_i] as Array):
				_execute_replayed_command(cmd)
	is_replaying = false


func _execute_replayed_command(cmd: Dictionary) -> void:
	var cname: String = String(cmd.get("command", ""))
	var p: Dictionary = cmd.get("payload", {}) as Dictionary
	match cname:
		"place_tower":
			request_place_tower(_parse_hex_variant(p.get("hex", Vector2i.ZERO)), String(p.get("tower_id", "")))
		"upgrade_tower":
			request_upgrade_tower(_parse_hex_variant(p.get("hex", Vector2i.ZERO)), String(p.get("node_id", "")))
		"sell_tower":
			request_sell_tower(_parse_hex_variant(p.get("hex", Vector2i.ZERO)))
		"start_wave":
			start_wave()
		"penance":
			request_penance()
		"maintenance":
			request_maintenance(_parse_hex_variant(p.get("hex", Vector2i.ZERO)))
		"take_doctrine":
			request_take_doctrine(int(p.get("index", -1)))
		"toggle_keep":
			request_toggle_keep(
				_parse_hex_variant(p.get("hex", Vector2i.ZERO)),
				1 if bool(p.get("enabled", true)) else 0
			)
		"toggle_auto_keep":
			request_toggle_auto_keep()
		"cleanse_tower":
			request_cleanse_tower(_parse_hex_variant(p.get("hex", Vector2i.ZERO)))
		"select_fork_candidate":
			request_select_fork_candidate(int(p.get("index", 0)))
		"confirm_fork_route":
			request_confirm_fork_route(int(p.get("index", 0)))
		"reopen_fork_decision":
			request_reopen_fork_decision()
		"draw_rites":
			request_draw_rites(int(p.get("count", 1)))


## Converts any hex representation (Vector2i, {"q","r"}, {"x","y"}, [q, r], or "(q, r)")
## back into a Vector2i so JSON-deserialized command logs replay identically.
static func _parse_hex_variant(raw_hex: Variant) -> Vector2i:
	if raw_hex is Vector2i:
		return raw_hex as Vector2i
	if raw_hex is Vector2:
		var v2: Vector2 = raw_hex as Vector2
		return Vector2i(roundi(v2.x), roundi(v2.y))
	if raw_hex is Dictionary:
		var d: Dictionary = raw_hex as Dictionary
		if d.has("q") or d.has("r"):
			return Vector2i(int(d.get("q", 0)), int(d.get("r", 0)))
		return Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))
	if raw_hex is Array:
		var a: Array = raw_hex as Array
		if a.size() >= 2:
			return Vector2i(int(a[0]), int(a[1]))
	if raw_hex is String:
		var s: String = (raw_hex as String).strip_edges().trim_prefix("(").trim_suffix(")")
		var parts: PackedStringArray = s.split(",")
		if parts.size() >= 2:
			return Vector2i(parts[0].strip_edges().to_int(), parts[1].strip_edges().to_int())
	return Vector2i.ZERO


## Converts a Variant (including nested Dictionaries/Arrays with Vector2i) into JSON-safe values.
static func to_json_safe(val: Variant) -> Variant:
	if val is Vector2i:
		var v: Vector2i = val as Vector2i
		return {"q": v.x, "r": v.y}
	if val is Vector2:
		var v2: Vector2 = val as Vector2
		return {"x": snappedf(v2.x, 0.01), "y": snappedf(v2.y, 0.01)}
	if val is Vector3:
		var v3: Vector3 = val as Vector3
		return {"x": snappedf(v3.x, 0.01), "y": snappedf(v3.y, 0.01), "z": snappedf(v3.z, 0.01)}
	if val is Color:
		return (val as Color).to_html()
	if val is Dictionary:
		var out_d: Dictionary = {}
		var src_d: Dictionary = val as Dictionary
		for k: Variant in src_d.keys():
			out_d[str(k)] = to_json_safe(src_d[k])
		return out_d
	if val is Array:
		var out_a: Array = []
		for item: Variant in (val as Array):
			out_a.append(to_json_safe(item))
		return out_a
	return val


## Exports a JSON-serializable Dictionary containing the seed, total_ticks, and command_log
## that can be saved to disk or copied to the clipboard and replayed via `import_and_replay_dict()`.
func export_command_log_dict() -> Dictionary:
	var max_cmd_tick: int = _current_tick()
	var serialized_cmds: Array[Dictionary] = []
	for cmd: Dictionary in command_log:
		var t: int = int(cmd.get("tick", 0))
		if t > max_cmd_tick:
			max_cmd_tick = t
		serialized_cmds.append(to_json_safe(cmd) as Dictionary)
	return {
		"seed": run_seed,
		"total_ticks": max_cmd_tick,
		"reached_wave": current_wave,
		"debug_tainted": debug_tainted,
		"command_log": serialized_cmds,
	}


## Imports and deterministically replays a Dictionary produced by `export_command_log_dict()`
## or a full PlaytestRecorder JSON payload.
func import_and_replay_dict(data: Dictionary) -> bool:
	if data == null or data.is_empty():
		return false
	var seed_val: int = int(data.get("seed", -1))
	if seed_val < 0 and data.has("meta") and data["meta"] is Dictionary:
		seed_val = int((data["meta"] as Dictionary).get("seed", -1))
	if seed_val < 0:
		return false

	var raw_cmds: Array = data.get("command_log", []) as Array
	var typed_cmds: Array[Dictionary] = []
	var max_tick: int = int(data.get("total_ticks", 0))
	if max_tick <= 0 and data.has("meta") and data["meta"] is Dictionary:
		max_tick = int((data["meta"] as Dictionary).get("total_ticks", 0))

	for item: Variant in raw_cmds:
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			typed_cmds.append(d)
			var t: int = int(d.get("tick", 0))
			if t > max_tick:
				max_tick = t

	replay_command_log(seed_val, typed_cmds, max_tick)
	return true


## Parses a JSON string (from file or clipboard) and replays the run deterministically.
func import_and_replay_json(json_str: String) -> bool:
	if json_str.strip_edges().is_empty():
		return false
	var parsed: Variant = JSON.parse_string(json_str)
	if parsed is Dictionary:
		return import_and_replay_dict(parsed as Dictionary)
	return false

