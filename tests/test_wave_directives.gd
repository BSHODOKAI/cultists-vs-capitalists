## Headless test suite for CORPORATE DIRECTIVES: the wave-scoped rule notices the Adaptive Wave
## Director serves from wave 20 onward (see [DirectiveData] / [DirectiveLibrary] /
## `WaveDirector._pick_wave_directives`), and the TowerSystem hooks that apply them.
##
## Covers:
##   1. Gating & ramp: no notice before the start wave, never on a boss wave, never more than the
##      depth-gated slot count, a global cooldown between notice waves, and one notice per family
##      per wave.
##   2. Determinism: two fresh directors on one seed serve the identical schedule and modifiers.
##   3. Suppression: `suppress_directives` stands every notice down (the one-danger-beat-per-wave
##      rule GameState uses for settlement / Ledger waves).
##   4. First-contact softening, then full strength on re-serve.
##   5. TowerSystem application: Kinetic resistance shift, per-hit cap, kill payout multipliers,
##      Corruption feed, slow softening, and speed multipliers -- and that clearing the wave puts
##      every field back to neutral.
##   6. BLACKOUT halves continuous detection range while reveal PULSES are untouched.
##   7. The roster / intel payload carries the notices for the HUD and telemetry.
##   8. The HUD surfaces themselves: the IntelPanel notices block and the wave-start banner.
extends Node

const _C = preload("res://scripts/path/path_constants.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _WaveDirector = preload("res://scripts/director/wave_director.gd")
const _WaveRoster = preload("res://scripts/director/wave_roster.gd")
const _DirectiveLibrary = preload("res://scripts/director/directive_library.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")
const _IntelPanel = preload("res://scripts/ui/intel_panel.gd")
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

const _MOD_NUMERIC_KEYS: Array[String] = [
	"enemy_speed_mult",
	"enemy_hp_mult",
	"kill_offering_mult",
	"kill_scrap_mult",
	"corruption_per_kill",
	"slow_strength_mult",
	"detection_range_mult",
	"kinetic_resist_mult",
	"hit_damage_cap",
]


static func _make_test_system() -> TowerSystem:
	var grid := _HexGrid.new(42, _C.CHUNK_RADIUS, 0.0) # 0% blocked terrain for clean test layouts
	var path: Array[Vector2i] = []
	for i in range(12):
		path.append(Vector2i(i, 0))
	var sys := _TowerSystem.new(grid, path)
	sys.offerings = 5000
	sys.scrap = 5000
	return sys


# --- Test 1: gating, slot ramp, family exclusivity, payload shape ------------------------------

func test_01_notice_gating_and_slot_ramp() -> void:
	var director := _WaveDirector.new(90001)
	var balance: DirectorBalanceData = director.balance
	var last_notice_wave: int = -1000000
	var first_wave: int = -1
	var notices_seen: int = 0
	var checked_payload: bool = false

	for w in range(1, 81):
		var roster: WaveRoster = director.generate_wave(w, {})
		var slots: int = balance.get_directive_slots_for_wave(w)
		assert(
			roster.directives.size() <= slots,
			"Wave %d served %d notices > %d slots" % [w, roster.directives.size(), slots]
		)
		if roster.directives.is_empty():
			continue

		notices_seen += 1
		if first_wave < 0:
			first_wave = w
		assert(w >= balance.directives_start_wave, "A notice was served before the start wave: w%d" % w)
		assert(not roster.is_boss_wave, "A boss wave must never carry a notice: w%d" % w)
		assert(
			w - last_notice_wave >= balance.directive_global_cooldown_waves,
			"Notice waves %d and %d violate the global cooldown" % [last_notice_wave, w]
		)
		last_notice_wave = w
		assert(
			roster.directive_entries.size() == roster.directives.size(),
			"Wave %d entries/ids mismatch" % w
		)

		var families: Dictionary = {}
		for d_var: Variant in roster.directive_entries:
			var d: Dictionary = d_var as Dictionary
			var fam: int = int(d.get("family", -1))
			assert(not families.has(fam), "Wave %d served two notices of family %s" % [w, d.get("family_name", "?")])
			families[fam] = true
			assert(String(d.get("display_name", "")).length() > 0, "A notice must be named")
			assert(String(d.get("description", "")).length() > 0, "A notice must say what it does")
			assert(String(d.get("counter_text", "")).length() > 0, "A notice must name its answer")
		for did: String in roster.directives:
			assert(_DirectiveLibrary.get_directive(did) != null, "Unknown directive id %s" % did)

		if not checked_payload:
			checked_payload = true
			var payload: Dictionary = roster.intel
			assert(payload.has("directives"), "Intel payload must carry the served notices")
			assert(
				int(payload.get("directive_count", -1)) == roster.directives.size(),
				"Intel directive_count must match the served notices"
			)
			var dumped: Dictionary = roster.to_dict()
			assert(
				(dumped.get("directives", []) as Array).size() == roster.directives.size(),
				"roster.to_dict() must carry the served notice ids"
			)

	assert(notices_seen > 0, "No notice was ever served across 80 waves")
	assert(
		first_wave >= balance.directives_start_wave and first_wave <= balance.directives_start_wave + 5,
		"First notice wave out of band: %d" % first_wave
	)


# --- Test 2: determinism -----------------------------------------------------------------------

func test_02_same_seed_serves_identical_schedule() -> void:
	var a := _WaveDirector.new(555)
	var b := _WaveDirector.new(555)
	for w in range(1, 61):
		var ra: WaveRoster = a.generate_wave(w, {})
		var rb: WaveRoster = b.generate_wave(w, {})
		assert(ra.directives == rb.directives, "Wave %d directive ids diverged between identical seeds" % w)
		assert(ra.directive_mods == rb.directive_mods, "Wave %d directive mods diverged between identical seeds" % w)


# --- Test 3: suppression (one danger beat per wave) --------------------------------------------

func test_03_suppression_stands_notices_down() -> void:
	var director := _WaveDirector.new(777)
	for w in range(1, 81):
		var roster: WaveRoster = director.generate_wave(w, {"suppress_directives": true})
		assert(roster.directives.is_empty(), "Suppressed wave %d served a notice" % w)


# --- Test 4: first-contact softening, then full strength ---------------------------------------

func test_04_first_contact_softening_then_full_strength() -> void:
	var director := _WaveDirector.new(90001)
	var balance: DirectorBalanceData = director.balance

	var first: WaveRoster = null
	for w in range(balance.directives_start_wave, balance.directives_start_wave + 8):
		var r: WaveRoster = director.generate_wave(w, {})
		if not r.directives.is_empty():
			first = r
			break
	assert(first != null, "Expected a notice in the first eligible window")
	for d_var: Variant in first.directive_entries:
		assert(bool((d_var as Dictionary).get("first_seen", false)), "The first serve of an id must be marked first_seen")

	# With a single notice, the aggregate IS that notice's softened modifier set.
	if first.directives.size() == 1:
		var expected_soft: Dictionary = (
			_DirectiveLibrary.get_directive(first.directives[0]).get_wave_modifiers(0.5)
		)
		for key: String in _MOD_NUMERIC_KEYS:
			assert(
				is_equal_approx(float(first.directive_mods.get(key, 0.0)), float(expected_soft[key])),
				"Softened %s mismatch: %s vs %s" % [key, first.directive_mods.get(key), expected_soft[key]]
			)

	# Re-serve: the id must come back NOT first_seen, at full strength when alone.
	var first_id: String = first.directives[0]
	var reappeared: bool = false
	for w in range(first.wave_number + 1, 61):
		var r: WaveRoster = director.generate_wave(w, {})
		if not r.directives.has(first_id):
			continue
		reappeared = true
		for d_var: Variant in r.directive_entries:
			var d: Dictionary = d_var as Dictionary
			if String(d.get("id", "")) == first_id:
				assert(not bool(d.get("first_seen", true)), "A re-served notice must not be first_seen")
		if r.directives.size() == 1:
			var expected_full: Dictionary = (
				_DirectiveLibrary.get_directive(first_id).get_wave_modifiers(1.0)
			)
			for key: String in _MOD_NUMERIC_KEYS:
				assert(
					is_equal_approx(float(r.directive_mods.get(key, 0.0)), float(expected_full[key])),
					"Full-strength %s mismatch: %s vs %s" % [key, r.directive_mods.get(key), expected_full[key]]
				)
		break
	assert(reappeared, "Directive %s never re-served within 40 waves" % first_id)


# --- Test 5: TowerSystem applies, combines and clears ------------------------------------------

func test_05_tower_system_applies_and_clears() -> void:
	var sys := _make_test_system()
	var tags: Array[int] = [_C.UnitTag.GROUND]

	# REINFORCED + INSURED
	sys.apply_directive_modifiers({
		"ids": ["reinforced", "insured"],
		"kinetic_resist_mult": 0.75,
		"hit_damage_cap": 60.0,
	})
	var u: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 4.0)
	assert(u != null, "Unit must spawn")
	assert(
		is_equal_approx(sys.get_effective_resistance_multiplier(u, _C.DamageTag.KINETIC), 0.75),
		"REINFORCED must settle Kinetic 25%% lower"
	)
	assert(
		is_equal_approx(sys.calculate_hit_damage(null, u, 100.0, _C.DamageTag.KINETIC), 60.0),
		"INSURED must cap a single hit at 60"
	)
	assert(
		is_equal_approx(sys.calculate_hit_damage(null, u, 100.0, _C.DamageTag.CORROSIVE), 60.0),
		"INSURED caps every damage tag, not only Kinetic"
	)
	# The throughput trade the notice asks for: many small hits pass the cap untouched.
	assert(
		is_equal_approx(sys.calculate_hit_damage(null, u, 12.0, _C.DamageTag.KINETIC), 12.0 * 0.75),
		"Small hits keep their full (resisted) damage under the cap"
	)

	# NON-REFUNDABLE + COMPOUND INTEREST feed/pay.
	sys.apply_directive_modifiers({
		"ids": ["non_refundable", "compound_interest"],
		"kill_offering_mult": 0.0,
		"corruption_per_kill": 2,
	})
	var victim: CombatUnit = sys.spawn_unit(50.0, tags, 1.0, 4.0)
	victim.offerings_reward = 10
	var pre_off: int = sys.offerings
	var pre_corr: int = sys.corruption
	sys._handle_unit_death(victim, null, false)
	assert(sys.offerings - pre_off == 0, "NON-REFUNDABLE must pay no Offerings for a kill")
	assert(sys.corruption - pre_corr == 2, "COMPOUND INTEREST must feed 2 Corruption per kill")

	# DEREGULATED: slows at half strength, snapshotted at spawn.
	sys.apply_directive_modifiers({"ids": ["deregulated"], "slow_strength_mult": 0.5})
	var slowed: CombatUnit = sys.spawn_unit(50.0, tags, 1.0, 4.0)
	assert(is_equal_approx(slowed.incoming_slow_strength_mult, 0.5), "DEREGULATED must snapshot onto the spawn")
	slowed.drain_slow_strength = 0.5
	assert(
		is_equal_approx(slowed.get_effective_speed_multiplier(), 0.75),
		"A 50%% slow at half strength must move at 75%% speed"
	)
	slowed.incoming_slow_strength_mult = 1.0
	assert(
		is_equal_approx(slowed.get_effective_speed_multiplier(), 0.5),
		"A 50%% slow at full strength must move at 50%% speed"
	)

	# OVERTIME speed combines with the Run-Event multiplier instead of replacing it.
	sys.apply_event_modifiers({"event_id": "test", "enemy_speed_mult": 1.5})
	sys.apply_directive_modifiers({"ids": ["overtime"], "enemy_speed_mult": 1.25})
	assert(
		is_equal_approx(sys.get_wave_enemy_speed_mult(), 1.875),
		"Wave speed must be event * directive"
	)
	var boosted: CombatUnit = sys.spawn_unit(50.0, tags, 1.0, 4.0)
	assert(is_equal_approx(boosted.speed, 1.875), "Spawned speed must carry the combined multiplier")

	# end_wave clears both channels back to neutral.
	sys.end_wave(5)
	assert(is_equal_approx(sys.get_wave_enemy_speed_mult(), 1.0), "end_wave must clear the speed multiplier")
	assert(is_equal_approx(sys.directive_hit_damage_cap, 0.0), "end_wave must clear the hit cap")
	assert(sys.active_directive_ids.is_empty(), "end_wave must clear the active notice ids")


# --- Test 6: BLACKOUT halves detector auras; reveal pulses are untouched -----------------------

func test_06_blackout_halves_detection_auras() -> void:
	var sys := _make_test_system()
	sys.place_tower(Vector2i(3, 1), "watcher_in_the_billboard") # range 6, detects Cloaked
	var tags: Array[int] = [_C.UnitTag.GROUND, _C.UnitTag.CLOAKED]
	# Path index 7 -> hex (7,0): distance 4 from the Watcher (inside 6, outside 6/2).
	var far_unit: CombatUnit = sys.spawn_unit(100.0, tags, 0.0, 7.0)
	var near_unit: CombatUnit = sys.spawn_unit(100.0, tags, 0.0, 2.0)

	sys.update_detection_auras()
	assert(far_unit.is_cloak_revealed(), "At full range the Watcher must reveal a unit 4 hexes out")
	assert(near_unit.is_cloak_revealed(), "At full range the Watcher must reveal a unit 2 hexes out")

	sys.apply_directive_modifiers({"ids": ["blackout"], "detection_range_mult": 0.5})
	sys.update_detection_auras()
	assert(not far_unit.is_cloak_revealed(), "BLACKOUT must halve the aura below a 4-hex reach")
	assert(near_unit.is_cloak_revealed(), "BLACKOUT must leave a 2-hex reach standing")

	sys.clear_directive_modifiers()
	sys.update_detection_auras()
	assert(far_unit.is_cloak_revealed(), "Clearing the notice must restore the full detection range")


# --- Test 7: the Intel panel shows the notices through the build phase -------------------------

func test_07_intel_panel_shows_the_served_notices() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	gs.start_new_run(90001)

	# Park at the intermission the real director locks the first notice wave on (20 is a boss
	# wave; the first eligible non-boss window is 21).
	var found_roster: WaveRoster = null
	for w in range(21, 30):
		gs.set("current_wave", w - 1)
		gs.call("_enter_intermission")
		var roster: WaveRoster = gs.get("locked_roster") as WaveRoster
		if roster != null and not roster.directives.is_empty():
			found_roster = roster
			break
	assert(found_roster != null, "Expected a notice-wave intermission within 21..29")

	var ip: IntelPanel = _IntelPanel.new()
	add_child(ip)
	await get_tree().process_frame
	ip.refresh()
	assert(ip._directives_label.visible, "The notices block must be visible when notices are served")
	var entry: Dictionary = found_roster.directive_entries[0]
	assert(
		ip._directives_label.text.findn(String(entry["display_name"])) != -1,
		"The panel must name the served notice, got: %s" % ip._directives_label.text
	)
	assert(
		ip._directives_label.text.findn(String(entry["description"])) != -1,
		"The panel must say what the notice does"
	)
	assert(
		ip._directives_label.text.findn(String(entry["counter_text"])) != -1,
		"A notice must carry its own answer on screen"
	)
	ip.queue_free()


# --- Test 8: the wave-start banner restates the notices ----------------------------------------

func test_08_wave_start_banner_lists_the_notices() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true

	var tee: TelegraphLayer = _Telegraph.new()
	add_child(tee)
	await get_tree().process_frame

	gs.wave_directives_served.emit([
		{
			"id": "insured",
			"display_name": "INSURED",
			"description": "No single hit may settle above 60 damage tonight.",
			"counter_text": "Answer: attrition.",
			"first_seen": true,
		},
		{
			"id": "overtime",
			"display_name": "OVERTIME",
			"description": "The city runs 25% faster.",
			"counter_text": "Answer: fast clears.",
			"first_seen": true,
		},
	])
	assert(tee._banner_root.visible, "The notice banner must be shown at wave start")
	assert(
		tee._banner_label.text.findn("NOTICE SERVED") != -1,
		"The banner must say a notice was served, got: %s" % tee._banner_label.text
	)
	assert(tee._banner_label.text.findn("INSURED") != -1, "The banner must name every notice")
	assert(tee._banner_label.text.findn("OVERTIME") != -1, "The banner must name every notice")
	tee.queue_free()
