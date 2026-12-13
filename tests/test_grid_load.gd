## Headless test suite for RIGGED 2.0 -- HEAT & THE GRID.
##
## The Rigged branch used to be a set-and-forget upgrade line: pick it, roll a flat jam chance,
## and the only upkeep was an optional per-tower Maintenance click. It now carries the Scrap
## path's own ledger, mirroring the Corruption Settlement cycle on the Revealed side:
##   * WEAR & HEAT -- Jank accrues per wave, and a worn rig runs HOT (bonus to its own stat),
##     so Rigged is a bargain with a meter rather than a one-off set value.
##   * KEEP -- per-rig policy flags + auto-service at the intermission (paid in Scrap through
##     the single spend() choke point). "Policy, not procedure": no micro-chores.
##   * THE GRID -- every rig draws feed; substations carry capacity; draw above capacity accrues
##     OVERDRAW; at the line the block is OVERDRAWN (sealed, announced) and the next eligible
##     wave suffers LOAD SHEDDING (rigs unreliable); then Jank settles to each rig's built-in
##     set value. The bill is paid in downtime, never in lives.
##   * Guardrails -- dormant with zero rigs, defers on any other danger beat (boss / settlement /
##     LEDGER) rather than stacking, suppresses that wave's Corporate Directives, and every knob
##     at 0 / 1.0 restores the legacy behaviour exactly (ablation).
extends Node

const _C = preload("res://scripts/path/path_constants.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")
const _WaveDirector = preload("res://scripts/director/wave_director.gd")
const _WaveRoster = preload("res://scripts/director/wave_roster.gd")
const _TopBar = preload("res://scripts/ui/top_bar.gd")
const _IntelPanel = preload("res://scripts/ui/intel_panel.gd")
const _TowerPanel = preload("res://scripts/ui/tower_panel.gd")
const _Telegraph = preload("res://scripts/ui/telegraph_layer.gd")


func _get_game_state() -> GameStateNode:
	var gs: GameStateNode = get_node_or_null("/root/GameState") as GameStateNode
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


func _get_sim_clock() -> SimClockNode:
	var clock: SimClockNode = get_node_or_null("/root/SimClock") as SimClockNode
	if clock == null:
		clock = _SimClock.new()
		clock.name = "SimClock"
		get_tree().root.add_child(clock)
	return clock


static func _make_test_system() -> TowerSystem:
	var grid := _HexGrid.new(42, _C.CHUNK_RADIUS, 0.0) # 0% blocked terrain for clean test layouts
	var path: Array[Vector2i] = []
	for i in range(12):
		path.append(Vector2i(i, 0))
	var sys := _TowerSystem.new(grid, path)
	sys.offerings = 5000
	sys.scrap = 5000
	return sys


## Places a hexed nail gun and forks it into the RIGGED branch (T3 `drone_feeder` -> Jank 10).
static func _rig_a_nail_gun(sys: TowerSystem, hex: Vector2i) -> TowerInstance:
	var rig: TowerInstance = sys.place_tower(hex, "hexed_nail_gun")
	sys.upgrade_tower(rig, "rapid_cycling")
	sys.upgrade_tower(rig, "drone_feeder")
	return rig


static func _find_buildable(gs: GameStateNode, tower_id: String) -> Vector2i:
	for q: int in range(-4, 5):
		for r: int in range(-4, 5):
			var h := Vector2i(q, r)
			if gs.tower_system.can_place_tower(h, tower_id):
				return h
	return Vector2i(99, 99)


# --- Test 1: HEAT -- a worn rig's own stat scales with its Jank --------------------------------

func test_01_heat_scales_the_rigs_own_stat_and_is_ablative() -> void:
	var sys := _make_test_system()
	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))
	assert(rig.jank == 10, "Rigged T3 must set Jank 10")
	assert(rig.jank_baseline == 10, "The set value is also the rig's BASELINE (what a shed settles back to)")

	# +0.4%/pt: 10 Jank -> +4%.
	assert(is_equal_approx(sys.get_jank_stat_multiplier(rig), 1.04), "10 Jank must be +4% heat")
	sys.set_tower_jank(rig, 60)
	assert(is_equal_approx(sys.get_jank_stat_multiplier(rig), 1.24), "The 60-Jank cap must be +24% heat")

	# A plain (non-Rigged) tower has Jank 0 and is untouched.
	var plain: TowerInstance = sys.place_tower(Vector2i(5, 1), "hexed_nail_gun")
	assert(is_equal_approx(sys.get_jank_stat_multiplier(plain), 1.0), "A non-Rigged tower must have no heat")

	# The heat reaches real damage: same tower, same target, only Jank differs.
	var unit: CombatUnit = sys.spawn_unit(100000.0, [_C.UnitTag.GROUND], 0.0, 5.0)
	sys.set_tower_jank(rig, 0)
	var cold: float = sys.calculate_hit_damage(rig, unit, 100.0, _C.DamageTag.KINETIC)
	sys.set_tower_jank(rig, 60)
	var hot: float = sys.calculate_hit_damage(rig, unit, 100.0, _C.DamageTag.KINETIC)
	assert(is_equal_approx(hot / cold, 1.24), "A red-lined rig must deal 1.24x the damage of the same rig cold (got %.3f)" % (hot / cold))

	# Ablation: heat knob 0 = no heat at all.
	var bal: TowerBalanceData = sys.balance.duplicate()
	sys.balance = bal
	bal.jank_heat_per_point = 0.0
	assert(is_equal_approx(sys.get_jank_stat_multiplier(rig), 1.0), "jank_heat_per_point = 0 must disable heat")


# --- Test 2: wear -- Jank accrues every wave the rig is held -----------------------------------

func test_02_jank_accrues_per_wave_and_ablation_zeroes_it() -> void:
	var sys := _make_test_system()
	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	var info: Dictionary = sys.start_wave(1, rng, 30.0)
	assert(rig.jank == 16, "One wave of wear must take a 10-Jank rig to 16, got %d" % rig.jank)
	assert(int(info.get("jank_accrued", 0)) == 6, "wave_start_info must report the accrual")
	sys.end_wave(1)

	# Clamps at the cat: 60 stays 60.
	sys.set_tower_jank(rig, 60)
	sys.start_wave(2, rng, 30.0)
	assert(rig.jank == 60, "Accrual must clamp at the Jank cap")
	sys.end_wave(2)

	# Ablation: accrual 0 restores the legacy "set value only" behaviour exactly.
	var bal: TowerBalanceData = sys.balance.duplicate()
	sys.balance = bal
	bal.jank_accrual_per_wave = 0
	var before: int = rig.jank
	sys.start_wave(3, rng, 30.0)
	assert(rig.jank == before, "jank_accrual_per_wave = 0 must mean no wear")
	sys.end_wave(3)


# --- Test 3: the KEEP contract -- pure summary + servicing -------------------------------------

func test_03_keep_contract_summary_and_cooling() -> void:
	var sys := _make_test_system()
	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))
	sys.set_tower_jank(rig, 25)

	# A rig that is not KEPT is not in the contract.
	var contract: Dictionary = sys.get_keep_contract()
	assert(int(contract.get("rigs", -1)) == 0, "An un-KEPT rig must not be in the contract")

	rig.keep_enabled = true
	contract = sys.get_keep_contract()
	assert(int(contract.get("rigs", -1)) == 1, "A KEPT worn rig must be in the contract")
	assert(int(contract.get("cost", -1)) == 15, "The contract must price 15 Scrap per rig")
	assert(int(contract.get("cool_amount", -1)) == 10, "The contract must cool 10 Jank per rig")

	assert(sys.apply_keep_cooling() == 1, "The service must cool exactly the eligible rigs")
	assert(rig.jank == 15, "The KEEP service must lower Jank by 10 (25 -> 15), got %d" % rig.jank)

	# A cooled-to-floor rig leaves the contract rather than burning Scrap for nothing.
	sys.apply_keep_cooling()
	assert(rig.jank == 5, "A second service must cool again")
	sys.set_tower_jank(rig, 0)
	assert(int(sys.get_keep_contract().get("rigs", -1)) == 0, "A rig at the Jank floor must leave the contract")


# --- Test 4: THE GRID -- draw, capacity, overdraw, the CALL, and the settle --------------------

func test_04_grid_draw_capacity_overdraw_call_and_settle() -> void:
	var sys := _make_test_system()
	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))

	# Draw = flat connection cost + a quarter of the rig's Jank (shipped: 6 + 0.25 x 10 -> 6 + 3).
	assert(
		sys.power_grid.draw_for(sys.towers, sys.balance) == 9,
		"One 10-Jank rig must draw 6 + ceil(0.25 x 10) = 9 (got %d)"
			% sys.power_grid.draw_for(sys.towers, sys.balance)
	)

	# Pin the arithmetic window explicitly: draw 14, capacity 8, line 12, cooldown off, so the
	# call/settle flow below is isolated from the shipped calibration knobs.
	var bal: TowerBalanceData = sys.balance.duplicate()
	sys.balance = bal
	bal.grid_draw_per_rig = 14
	bal.grid_draw_per_jank_point = 0.0
	bal.grid_base_capacity = 8
	bal.grid_overdraw_threshold = 12
	bal.grid_shed_cooldown_waves = 0
	assert(sys.power_grid.draw_for(sys.towers, bal) == 14, "The pinned draw must be 14")
	assert(sys.power_grid.capacity_for(sys.towers, bal) == 8, "Base capacity with no infrastructure")

	var first: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 1)
	assert(int(first.get("overage", 0)) == 6, "A 14-draw against 8 capacity must accrue 6 overdraw")
	assert(not bool(first.get("called_now", false)), "One wave over the line must not call yet")
	assert(sys.power_grid.overdraw == 6, "Overdraw must carry")

	# Second wave over: 6 + 6 >= 12 seals the call.
	var second: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 2)
	assert(bool(second.get("called_now", false)), "Reaching the line must seal the call")
	assert(sys.power_grid.called, "The call must be sealed")
	assert(sys.power_grid.get_pending_overage() == 12, "The promise freezes at the call")

	# The call is collected: the wave after is the outage, and the wave end SETTLES back to baseline.
	assert(sys.power_grid.begin_collection(), "A sealed call must be collectible")
	assert(sys.power_grid.shedding_active, "The outage must be active")
	rig.jank = 42
	var settle_res: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 3)
	assert(bool(settle_res.get("settled", false)), "The outage wave end must settle the account")
	assert(rig.jank == rig.jank_baseline, "The settle must drop Jank to the rig's built-in set value")
	assert(sys.power_grid.overdraw == 0 and not sys.power_grid.called and not sys.power_grid.shedding_active, "The account must clear")
	assert(sys.power_grid.last_shed_wave == 3, "The settle must book the outage wave for the cooldown")

	# A substation carries capacity -- `grid_substation_capacity` installed feed (its own system,
	# so the call math above stays untouched by the extra feed).
	var sys2 := _make_test_system()
	sys2.place_tower(Vector2i(3, 1), "substation_effigy")
	var sub_cap: int = sys2.balance.grid_substation_capacity
	assert(
		sys2.power_grid.capacity_for(sys2.towers, sys2.balance) == sys2.balance.grid_base_capacity + sub_cap,
		"One substation must add its grid capacity (got %d)" % sys2.power_grid.capacity_for(sys2.towers, sys2.balance)
	)
	var rig2: TowerInstance = _rig_a_nail_gun(sys2, Vector2i(5, 1))
	assert(
		sys2.power_grid.capacity_for(sys2.towers, sys2.balance) == sys2.balance.grid_base_capacity + sub_cap,
		"A rigged tower that is NOT a substation must add no capacity"
	)
	assert(rig2.is_rigged(), "Substation-capacity system must still hold a rig for draw symmetry")


# --- Test 5: LOAD SHEDDING -- every rig runs unreliable, and the wave end books the settle ------

func test_05_load_shedding_floors_the_jam_roll_and_books_signals() -> void:
	var sys := _make_test_system()
	var bal: TowerBalanceData = sys.balance.duplicate()
	sys.balance = bal
	bal.grid_shed_jam_chance = 1.0

	var rig_a: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))
	var rig_b: TowerInstance = _rig_a_nail_gun(sys, Vector2i(5, 1))
	sys.set_tower_jank(rig_b, 0) # even a COLD rig is unreliable on a shed night

	var jammed_signals: Array[int] = []
	sys.tower_jammed.connect(func(tower_id: int, _hex: Vector2i) -> void: jammed_signals.append(tower_id))
	var settled_signals: Array[int] = []
	sys.load_shedding_settled.connect(func(w: int) -> void: settled_signals.append(w))

	sys.power_grid.called = true
	assert(sys.power_grid.begin_collection(), "Sealed call must begin collection")

	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	# window 0.0 arms every jam at t = 0, so the jam is observable immediately.
	var info: Dictionary = sys.start_wave(5, rng, 0.0)
	assert(bool(info.get("load_shedding", false)), "wave_start_info must carry the shed flag")
	var jammed_ids: Array = info.get("jammed_tower_ids", []) as Array
	assert(jammed_ids.has(rig_a.tower_id) and jammed_ids.has(rig_b.tower_id), "Every rig must be jammed on a shed night")
	assert(rig_a.jam_timer > 0.0 and rig_b.jam_timer > 0.0, "Shed jams must be dark immediately at t = 0")
	assert(jammed_signals.size() >= 2, "tower_jammed must fire for each rig that goes dark")

	sys.end_wave(5)
	assert(settled_signals.size() == 1, "The outage wave end must emit load_shedding_settled")
	assert(rig_a.jank == rig_a.jank_baseline, "The settle must land on the baseline")
	assert(not sys.power_grid.called and not sys.power_grid.shedding_active and sys.power_grid.overdraw == 0, "Account cleared")


# --- Test 6: dormant with zero rigs ------------------------------------------------------------

func test_06_grid_is_dormant_without_rigged_towers() -> void:
	var sys := _make_test_system()
	sys.place_tower(Vector2i(3, 1), "hexed_nail_gun") # revealed-path tower only
	assert(not sys.power_grid.has_any_rigs(sys.towers), "No rigged towers = dormant")
	assert(sys.power_grid.draw_for(sys.towers, sys.balance) == 0, "No rigs = no draw")

	# Even a stale state (e.g. every rig sold after a call) resets rather than punishing nobody.
	sys.power_grid.called = true
	sys.power_grid.overdraw = 90
	sys.power_grid.evaluate_wave_end(sys.towers, sys.balance, 7)
	assert(not sys.power_grid.called and sys.power_grid.overdraw == 0, "Dormant state must forget a stale call")


# --- Test 7: the ablation -- every knob back to legacy ----------------------------------------

func test_07_ablation_restores_legacy_jank_exactly() -> void:
	var sys := _make_test_system()
	var bal: TowerBalanceData = sys.balance.duplicate()
	sys.balance = bal
	bal.jank_accrual_per_wave = 0
	bal.jank_heat_per_point = 0.0
	bal.jank_jam_duration_min_mult = 1.0
	bal.jank_jam_duration_max_mult = 1.0
	bal.grid_enabled = false
	bal.grid_overdraw_decay_per_wave = 0.0
	bal.grid_shed_cooldown_waves = 0

	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))
	assert(rig.jank == 10, "Legacy: set value only")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	sys.start_wave(1, rng, 30.0)
	assert(rig.jank == 10, "Legacy ablation: no wear")
	assert(is_equal_approx(sys.get_jank_stat_multiplier(rig), 1.0), "Legacy ablation: no heat")
	assert(is_equal_approx(sys.get_effective_jam_duration(rig), 10.0), "Legacy ablation: flat 10 s jam")
	sys.end_wave(1)

	# grid_enabled = false: over capacity draws nothing and can never call.
	bal.grid_base_capacity = 1
	for w in range(1, 6):
		var res: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, w)
		assert(int(res.get("overage", 0)) == 0 and not bool(res.get("called_now", false)), "Disabled grid must never accrue or call")
	assert(not sys.power_grid.called and sys.power_grid.overdraw == 0, "Disabled grid must stay at zero")


# --- Test 8: GameState -- KEEP commands, policy, payment through spend() ------------------------

func test_08_game_state_keep_contract_and_commands() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777001)
	var ts: TowerSystem = gs.tower_system
	ts.offerings = 5000
	ts.scrap = 5000

	var hex: Vector2i = _find_buildable(gs, "hexed_nail_gun")
	assert(hex.x != 99, "Test must find a buildable hex")
	var inst: TowerInstance = gs.request_place_tower(hex, "hexed_nail_gun")
	assert(inst != null, "Tower must place")
	assert(gs.request_upgrade_tower(hex, "rapid_cycling"), "T2 must apply")
	assert(gs.request_upgrade_tower(hex, "drone_feeder"), "Rigged T3 must apply")
	assert(inst.is_rigged(), "Tower must be rigged")

	# KEEP is a LOGGED command, so replays reproduce the policy.
	assert(gs.request_toggle_keep(hex), "KEEP toggle must apply")
	assert(inst.keep_enabled, "KEEP must be on")
	var found_keep_cmd: bool = false
	for c_var: Variant in gs.command_log:
		var c: Dictionary = c_var as Dictionary
		if String(c.get("command", "")) == "toggle_keep":
			found_keep_cmd = true
	assert(found_keep_cmd, "toggle_keep must be recorded in the command log")

	# Replay dispatch lands the same way (explicit enabled, no double-toggle ambiguity).
	gs.call("_execute_replayed_command", {
		"command": "toggle_keep",
		"payload": {"hex": {"q": hex.x, "r": hex.y}, "enabled": false},
	})
	assert(not inst.keep_enabled, "Replayed toggle_keep must obey the logged flag")
	gs.request_toggle_keep(hex)

	# Auto-keep policy: logged, and newly unlocked rigs join by themselves.
	assert(gs.request_toggle_auto_keep(), "Auto-keep must toggle on")
	assert(gs.auto_keep_new_rigs, "Policy flag must be set")
	var hex2: Vector2i = _find_buildable(gs, "hexed_nail_gun")
	assert(hex2.x != 99, "Test must find a second buildable hex")
	var inst2: TowerInstance = gs.request_place_tower(hex2, "hexed_nail_gun")
	assert(gs.request_upgrade_tower(hex2, "rapid_cycling"), "Second T2 must apply")
	assert(gs.request_upgrade_tower(hex2, "drone_feeder"), "Second rigged T3 must apply")
	assert(inst2.keep_enabled, "A new rig must join the KEEP contract automatically under the policy")

	# The contract pays through spend() and cools at the intermission.
	ts.scrap = 5000
	inst.jank = 25
	inst2.keep_enabled = false
	gs.set("current_wave", 1)
	gs.call("_enter_intermission")
	assert(inst.jank == 15, "The intermission must service the kept rig (25 -> 15), got %d" % inst.jank)
	assert(ts.scrap == 4985, "Servicing one rig must cost exactly 15 Scrap (got %d)" % ts.scrap)
	assert(_event_logged(gs, "keep_contract_applied"), "The service must be logged")

	# All-or-nothing: broke means nothing is serviced (no partial, silent reward).
	inst.jank = 25
	ts.scrap = 10
	gs.set("current_wave", 2)
	gs.call("_enter_intermission")
	assert(inst.jank == 25, "An unaffordable contract must service NOTHING")
	assert(ts.scrap == 10, "An unaffordable contract must spend nothing")
	assert(_event_logged(gs, "keep_contract_unaffordable"), "The failed contract must be logged")


func _event_logged(gs: GameStateNode, kind: String) -> bool:
	for e_var: Variant in gs.event_log:
		var e: Dictionary = e_var as Dictionary
		if String(e.get("event", "")) == kind:
			return true
	return false


# --- Test 9: GameState -- collecting the call, deferral on beats, directive suppression ---------

func test_09_game_state_collects_deferns_and_suppresses_directives() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777002)
	var ts: TowerSystem = gs.tower_system
	ts.offerings = 5000
	ts.scrap = 5000

	var hex: Vector2i = _find_buildable(gs, "hexed_nail_gun")
	gs.request_place_tower(hex, "hexed_nail_gun")
	gs.request_upgrade_tower(hex, "rapid_cycling")
	gs.request_upgrade_tower(hex, "drone_feeder")

	var shed_starts: Array[int] = []
	gs.load_shedding_started.connect(func(w: int) -> void: shed_starts.append(w))

	# A sealed call defers on a BOSS wave...
	ts.power_grid.called = true
	ts.power_grid.called_overage = 42
	gs.set("current_wave", 9)
	gs.call("_enter_intermission")
	assert(gs.locked_roster.wave_number == 10 and gs.locked_roster.is_boss_wave, "Wave 10 must be the first boss")
	assert(not gs.call("_grid_shed_would_collect", 10), "A boss wave must make the outage defer")
	assert(not gs.will_grid_shed_next_wave(), "The HUD must read the deferral")
	assert(ts.power_grid.called, "Deferral must not cancel the call")

	# ...and a called settlement defers it too.
	ts._settlement_called = true
	assert(not gs.call("_grid_shed_would_collect", 12), "A settlement collection wave must make the outage defer")
	ts._settlement_called = false

	# On the next CLEAN wave the outage collects.
	gs.set("current_wave", 10)
	gs.call("_enter_intermission")
	assert(gs.locked_roster.wave_number == 11 and not gs.locked_roster.is_boss_wave, "Wave 11 must be clean")
	assert(gs.will_grid_shed_next_wave(), "The HUD must promise the outage on the clean wave")
	# The GRID's own beat also suppresses that wave's Corporate Directives.
	assert(gs.call("_grid_shed_would_collect", 11), "The clean wave must collect")
	assert(gs.start_wave(), "The clean wave must start")
	assert(ts.power_grid.shedding_active, "Starting the clean wave must begin the outage")
	assert(shed_starts == [11], "load_shedding_started must fire once, for wave 11")

	# Settlement wave end books the settle through GameState's relayed signals.
	var settled: Array[int] = []
	gs.load_shedding_settled.connect(func(w: int) -> void: settled.append(w))
	ts.end_wave(11)
	assert(settled == [11], "load_shedding_settled must relay")
	assert(_event_logged(gs, "load_shedding_settled"), "The settle must be logged for telemetry")


# --- Test 11: the HUD surfaces speak the same numbers the outage uses --------------------------

func test_11_hud_surfaces_show_draw_keep_and_the_call() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777004)
	var ts: TowerSystem = gs.tower_system
	ts.offerings = 5000
	ts.scrap = 5000

	var top_bar: TopBar = _TopBar.new()
	add_child(top_bar)
	var intel: IntelPanel = _IntelPanel.new()
	add_child(intel)

	# Dormant: no rigs, no grid readout at all (an early run sees no meter it cannot feed).
	top_bar.refresh()
	assert(not top_bar._grid_label.visible, "No rigs must mean no GRID readout")
	assert(not intel._grid_line_label.visible, "No rigs must mean no grid line in the Intel panel")

	var hex: Vector2i = _find_buildable(gs, "hexed_nail_gun")
	var inst: TowerInstance = gs.request_place_tower(hex, "hexed_nail_gun")
	gs.request_upgrade_tower(hex, "rapid_cycling")
	gs.request_upgrade_tower(hex, "drone_feeder")
	top_bar.refresh()
	intel._refresh_brink_only()
	assert(top_bar._grid_label.visible, "A rig must surface the GRID readout")
	assert(top_bar._grid_label.text.begins_with("GRID "), "The fitted readout must read GRID d/c (got '%s')" % top_bar._grid_label.text)
	assert(not intel._grid_line_label.visible, "A healthy feed must not nag in the Intel panel")

	# Over capacity: the chip shows the accrued clock and the amber state; the panel names the fix.
	ts.balance = ts.balance.duplicate()
	ts.balance.grid_base_capacity = 4
	ts.power_grid.evaluate_wave_end(ts.towers, ts.balance, 1)
	top_bar.refresh()
	intel._refresh_brink_only()
	assert(top_bar._grid_label.text.contains("(+"), "Over capacity must show the accrued overdraw (got '%s')" % top_bar._grid_label.text)
	assert(intel._grid_line_label.visible, "Over capacity must be stated in the Intel panel")
	assert(intel._grid_line_label.text.contains("Substation"), "The fix must name the capacity source")

	# The CALL: the chip states it outright; the panel states the consequence.
	ts.power_grid.called = true
	ts.power_grid.called_overage = 40
	top_bar.refresh()
	intel._refresh_brink_only()
	assert(top_bar._grid_label.text.contains("OVERDRAWN"), "A sealed call must be stated on the chip")
	assert(intel._grid_line_label.text.contains("OVERDRAWN"), "A sealed call must be stated in the panel")

	# The outage: the chip says what is happening right now.
	ts.power_grid.shedding_active = true
	top_bar.refresh()
	intel._refresh_brink_only()
	assert(top_bar._grid_label.text.contains("LOAD SHEDDING"), "The outage must be stated on the chip")
	assert(intel._grid_line_label.text.contains("LOAD SHEDDING"), "The outage must be stated in the panel")
	ts.power_grid.shedding_active = false
	ts.power_grid.called = false

	# The rig row in the TowerPanel: HEAT, jam, and the KEEP policy controls.
	var panel: TowerPanel = _TowerPanel.new()
	add_child(panel)
	gs.selected_placed_tower = inst
	panel.refresh()
	assert(panel._rig_box.visible, "A rigged tower must show the rig row")
	assert(panel._rig_line_label.text.contains("HEAT"), "The rig row must name the heat bonus (got '%s')" % panel._rig_line_label.text)
	assert(not panel._keep_check.button_pressed, "KEEP must mirror the rig's flag")
	panel._keep_check.button_pressed = true
	assert(inst.keep_enabled, "Toggling KEEP in the panel must reach the rig")
	assert(gs.request_toggle_auto_keep(), "Auto-keep policy must toggle")
	panel.refresh()
	assert(panel._auto_keep_check.button_pressed, "The auto-keep checkbox must mirror the policy")


# --- Test 12: the TelegraphLayer states both beats, and the jam cue resolves ---------------------

func test_12_telegraph_states_the_beats_and_the_jam_cue_resolves() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777005)

	var telegraph: TelegraphLayer = _Telegraph.new()
	add_child(telegraph)
	telegraph._on_grid_overdrawn_called(40, 12)
	assert(telegraph._banner_label.text.contains("OVERDRAWN"), "The call banner must state is overdrawn")
	assert(telegraph._banner_label.text.contains("40"), "The call banner must carry the overage")
	telegraph._on_load_shedding_started(12)
	assert(telegraph._banner_label.text.contains("LOAD SHEDDING"), "The outage banner must state the outage")
	telegraph._on_load_shedding_settled(12)
	assert(telegraph._banner_label.text.contains("SETTLED"), "The settle beat must be announced")

	# The jam cue resolves through the real cue system (so the wiring, not just the entry, works).
	var cue_system: AudioCueSystem = AudioCueSystem.new()
	var verdict: Dictionary = cue_system.on_tower_jammed(7, Vector2i(1, 1))
	assert(String(verdict.get("cue_id", "")) == "tower_jammed", "tower_jammed must resolve to its cue")
	var grid_verdict: Dictionary = cue_system.on_grid_overdrawn(40)
	assert(String(grid_verdict.get("cue_id", "")) == "grid_overdrawn", "grid_overdrawn must resolve to its cue")
	var shed_verdict: Dictionary = cue_system.on_load_shedding(12)
	assert(String(shed_verdict.get("cue_id", "")) == "load_shedding", "load_shedding must resolve to its cue")

func test_10_shedding_wave_suppresses_corporate_notices() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777003)
	var ts: TowerSystem = gs.tower_system

	# Find a wave the director WOULD serve notices on (fresh mirror of the run's own director).
	# Ledger waves are skipped: they are danger beats themselves, so the outage would defer there
	# rather than suppress the notices.
	var serving_wave: int = -1
	for w: int in range(21, 46):
		if gs.director.is_boss_wave(w) or ts.is_late_reckoning_wave(w):
			continue
		var probe := _WaveDirector.new(gs.run_seed)
		var rd: WaveRoster = probe.generate_wave(w, {})
		if not rd.directives.is_empty():
			serving_wave = w
			break
	assert(serving_wave > 0, "Test seed must serve at least one notice in waves 21..45")

	ts.power_grid.called = true
	ts.power_grid.called_overage = 30
	gs.set("current_wave", serving_wave - 1)
	gs.call("_enter_intermission")
	assert(gs.locked_roster.wave_number == serving_wave, "The intermission must lock the probed wave")
	assert(gs.locked_roster.directives.is_empty(), "A LOAD SHEDDING night must serve no Corporate Directives (one beat per wave)")


# --- Test 13: the two levers -- decay under the line, cooldown after an outage ------------------

func test_13_overdraw_decays_under_the_line_and_calls_respect_the_cooldown() -> void:
	var sys := _make_test_system()
	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 1))
	assert(rig.is_rigged(), "Fixture must hold a rig")
	var bal: TowerBalanceData = sys.balance.duplicate()
	sys.balance = bal
	bal.grid_draw_per_rig = 14
	bal.grid_draw_per_jank_point = 0.0
	bal.grid_base_capacity = 8
	bal.grid_overdraw_threshold = 100

	# Build unsealed overdraw: 6/wave, well under the line.
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 1)
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 2)
	assert(sys.power_grid.overdraw == 12, "Two waves over must accrue 12")

	# THE LEVER: add feed so the draw fits, and the clock comes DOWN by half each wave.
	bal.grid_base_capacity = 40
	var d3: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 3)
	assert(int(d3.get("decayed", 0)) == 6 and sys.power_grid.overdraw == 6, "Back under the line the clock must halve (12 -> 6)")
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 4)
	assert(sys.power_grid.overdraw == 3, "The decay must keep working (6 -> 3)")
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 5)
	assert(sys.power_grid.overdraw == 1, "The decay must floor (3 -> 1)")
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 6)
	assert(sys.power_grid.overdraw == 0, "The decay must reach zero (1 -> 0)")
	assert(not sys.power_grid.called, "A decayed clock must never have called")

	# THE COOLDOWN: a build that cannot catch up is still billed at a bounded rate.
	bal.grid_base_capacity = 8
	bal.grid_overdraw_threshold = 12
	bal.grid_shed_cooldown_waves = 3
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 7)
	var c8: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 8)
	assert(bool(c8.get("called_now", false)), "First crossing of the line must call")
	assert(sys.power_grid.begin_collection(), "The call must collect")
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 9)
	assert(sys.power_grid.last_shed_wave == 9, "The outage wave must be booked")
	assert(not sys.power_grid.called and sys.power_grid.overdraw == 0, "The settle must clear the account")

	# Immediately over again: 6, then 12 >= 12, but the cooldown holds the call until wave 12.
	sys.power_grid.evaluate_wave_end(sys.towers, bal, 10)
	var c11: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 11)
	assert(sys.power_grid.overdraw == 12, "The clock must still accrue during the cooldown")
	assert(not bool(c11.get("called_now", false)), "No call within `grid_shed_cooldown_waves` of the last outage")
	assert(bool(c11.get("cooldown_held", false)), "The held call must be visible to the caller")
	assert(not sys.power_grid.called, "A held call is not sealed")
	var c12: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 12)
	assert(bool(c12.get("called_now", false)), "Once the cooldown expires the call must seal again")
	assert(sys.power_grid.get_pending_overage() == 18, "The frozen promise carries the accrued clock")


# --- Test 14: the shipped calibration (the 2026-12-13 playtest retune) --------------------------

func test_14_shipped_calibration_makes_a_modest_build_fit() -> void:
	var sys := _make_test_system()
	var bal: TowerBalanceData = sys.balance

	# The knobs as shipped (calibrated from the first deep Rigged 2.0 run, seed 3570443): the draw
	# weighs the CONNECTION more than the wear, one substation covers ~2-3 unmanaged rigs, the
	# clock decays under the line, and an outage buys quiet waves.
	assert(bal.grid_base_capacity == 150, "Shipped base capacity must be 150")
	assert(bal.grid_draw_per_rig == 6, "Shipped draw per rig must be 6")
	assert(is_equal_approx(bal.grid_draw_per_jank_point, 0.25), "Shipped draw per Jank point must be 0.25")
	assert(bal.grid_substation_capacity == 50, "Shipped substation capacity must be 50")
	assert(bal.grid_overdraw_threshold == 100, "Shipped overdraw threshold must be 100")
	assert(is_equal_approx(bal.grid_overdraw_decay_per_wave, 0.5), "Shipped overdraw decay must be 0.5/wave")
	assert(bal.grid_shed_cooldown_waves == 3, "Shipped shed cooldown must be 3 waves")

	# A modest build fits the base feed untouched: 10 rigs at the T3 baseline (Jank 10) draw
	# 10 x (6 + 3) = 90 against 150 -- the early/mid game never meets the Grid by accident.
	var placed: int = _place_rigs(sys, 10)
	assert(placed == 10, "Fixture must place ten rigs (got %d)" % placed)
	var draw: int = sys.power_grid.draw_for(sys.towers, bal)
	var capacity: int = sys.power_grid.capacity_for(sys.towers, bal)
	assert(draw == placed * 9, "Ten 10-Jank rigs must draw 9 each (got %d for %d rigs)" % [draw, placed])
	assert(draw < capacity, "A modest rigged build must fit the base feed (draw %d < capacity %d)" % [draw, capacity])

	# ...and the same build crossed by a bigger fleet DOES trip, so the Grid still collects.
	placed += _place_rigs(sys, 18)
	var draw_big: int = sys.power_grid.draw_for(sys.towers, bal)
	assert(placed == 28, "Fixture must place twenty-eight rigs (got %d)" % placed)
	assert(draw_big > capacity, "A big uncooled fleet must go over capacity (draw %d vs %d)" % [draw_big, capacity])
	var res: Dictionary = sys.power_grid.evaluate_wave_end(sys.towers, bal, 1)
	assert(int(res.get("overage", 0)) > 0, "Over the line the clock must accrue")


## Places up to [param count] more rigged nail guns on any legal hex the test system has room
## for, and returns how many were placed. Scanning rather than hardcoding hexes keeps the test
## honest about which hexes the build rules actually accept.
static func _place_rigs(sys: TowerSystem, count: int) -> int:
	var placed: int = 0
	for r: int in range(-2, 3):
		for q: int in range(0, 15):
			if placed >= count:
				return placed
			var h := Vector2i(q, r)
			if not sys.can_place_tower(h, "hexed_nail_gun"):
				continue
			var rig: TowerInstance = _rig_a_nail_gun(sys, h)
			if rig != null and rig.is_rigged():
				placed += 1
	return placed
