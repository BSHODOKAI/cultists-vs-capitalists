## Tests for the RECKONING danger alert and THE LEDGER (the Corruption-independent late-game
## reckoning).
##
## Rogue Entities carry no BOSS tag, so nothing else in the game announces them.
## GameState.reckoning_started is the one signal that tells the HUD/audio "they are
## here, this many, each leak costs this many lives, this is where they entered, and which
## debt brought them". These tests pin that contract, its trigger condition, and the Ledger's
## own cadence/severity rules.
extends Node

const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")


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


func _fresh_tower_system(gs: GameStateNode, seed_val: int) -> TowerSystem:
	gs.start_new_run(seed_val)
	return gs.tower_system


func _rng(seed_val: int = 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	return r


# --- Test 1: the alert fires, once, with the danger data ----------------------

func test_01_reckoning_alert_fires_when_rogues_wake() -> void:
	var gs: GameStateNode = _get_game_state()
	var clock: SimClockNode = _get_sim_clock()
	clock.manual_mode = true

	gs.start_new_run(4242)
	assert(gs.current_state == _GameState.RunState.INTERMISSION, "Run must start in INTERMISSION")

	# Sit the cult exactly on the Rogue line, then start the wave.
	gs.tower_system.set_corruption(gs.tower_system.get_rogue_entity_threshold())

	var captured: Array[Dictionary] = []
	var cb := func(count: int, sev: int, leak: int, pos: Vector3, kind: String) -> void:
		captured.append({"count": count, "severity": sev, "leak": leak, "pos": pos, "kind": kind})
	gs.reckoning_started.connect(cb)

	assert(gs.start_wave(), "start_wave() from INTERMISSION must succeed")
	gs.reckoning_started.disconnect(cb)

	assert(
		captured.size() == 1,
		"Exactly one reckoning_started must fire when Rogues wake, got %d" % captured.size()
	)
	var ev: Dictionary = captured[0]
	assert(int(ev["count"]) >= 1, "Reckoning must report at least one Rogue")
	assert(
		int(ev["leak"]) >= 3,
		"A Rogue leak is the danger: leak_cost must be >= 3, got %d" % int(ev["leak"])
	)
	assert(int(ev["severity"]) >= 0, "Severity must be non-negative")
	assert(
		(ev["pos"] as Vector3) != Vector3.ZERO,
		"Reckoning must carry a non-zero spawn world position for the off-screen marker"
	)
	assert(
		String(ev["kind"]) == "corruption",
		"A meter-at-the-line reckoning must be reported as kind 'corruption', got '%s'" % String(ev["kind"])
	)


# --- Test 2: no alert below the threshold, off the Ledger cadence -------------

func test_02_no_reckoning_alert_below_threshold() -> void:
	var gs: GameStateNode = _get_game_state()
	var clock: SimClockNode = _get_sim_clock()
	clock.manual_mode = true

	gs.start_new_run(5150)
	gs.tower_system.set_corruption(0)

	var fired: int = 0
	var cb := func(_c: int, _s: int, _l: int, _p: Vector3, _k: String) -> void:
		fired += 1
	gs.reckoning_started.connect(cb)

	# Wave 1 is not a Ledger wave and Corruption is clean, so nothing must fire.
	assert(gs.start_wave(), "start_wave() from INTERMISSION must succeed")
	gs.reckoning_started.disconnect(cb)

	assert(fired == 0, "A quiet cult on a non-Ledger wave must get no reckoning alert, got %d" % fired)


# --- Test 3: THE LEDGER comes due on its cadence with a CLEAN meter -----------

func test_03_ledger_comes_due_regardless_of_corruption() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _fresh_tower_system(gs, 90210)

	ts.set_corruption(0)
	assert(not ts.is_at_reckoning_brink(), "Precondition: Corruption must be far under the line")

	var start_wave: int = ts.balance.late_reckoning_start_wave
	assert(
		ts.is_late_reckoning_wave(start_wave),
		"Wave %d must be a Ledger wave" % start_wave
	)

	var info: Dictionary = ts.start_wave(start_wave, _rng(11), 30.0, {})
	assert(
		String(info["reckoning_kind"]) == "ledger",
		"The Ledger must fire at wave %d with a clean meter, got kind '%s'" % [start_wave, String(info["reckoning_kind"])]
	)
	var rogues: Array = info["rogue_entities"] as Array
	assert(rogues.size() >= 1, "The Ledger must send at least one Rogue, got %d" % rogues.size())
	assert(
		rogues.size() <= ts.balance.late_reckoning_max_rogues,
		"The Ledger pack must be capped at late_reckoning_max_rogues=%d, got %d" % [ts.balance.late_reckoning_max_rogues, rogues.size()]
	)
	for r_var: Variant in rogues:
		var rogue: CombatUnit = r_var as CombatUnit
		assert(rogue != null and rogue.is_rogue_entity, "Every Ledger spawn must be a Rogue Entity")
		assert(rogue.is_alive(), "A Ledger Rogue must spawn alive")

	# Softer than the meter's own reckoning, by construction.
	assert(
		ts.balance.late_reckoning_max_rogues < ts.balance.max_rogue_entity_spawn_count,
		"The Ledger ceiling must be BELOW the corruption reckoning's ceiling"
	)
	assert(
		ts.get_next_ledger_leak_cost() >= ts.balance.rogue_entity_leak_lives,
		"A Ledger Rogue leak must cost at least the base Rogue leak cost"
	)
	# The pre-warning must name the SAME pack the spawn sent.
	assert(
		ts.get_next_ledger_rogue_count() == rogues.size(),
		"The Ledger pre-warning (%d) must match what actually spawned (%d)"
			% [ts.get_next_ledger_rogue_count(), rogues.size()]
	)


# --- Test 4: cadence, and never landing on a boss wave -----------------------

func test_04_ledger_cadence_is_off_boss_waves() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _fresh_tower_system(gs, 31337)

	var start_wave: int = ts.balance.late_reckoning_start_wave
	var period: int = ts.balance.late_reckoning_period

	assert(not ts.is_late_reckoning_wave(start_wave - 1), "The wave before the start must not be a Ledger wave")
	assert(ts.is_late_reckoning_wave(start_wave), "The start wave must be a Ledger wave")
	assert(ts.is_late_reckoning_wave(start_wave + period), "The cadence must repeat every period")
	assert(not ts.is_late_reckoning_wave(start_wave + 1), "Off-cadence waves must not be Ledger waves")

	# A Ledger wave must never coincide with a boss wave, or the two danger beats stack into one.
	for w in range(1, 200):
		if ts.is_late_reckoning_wave(w):
			assert(
				(w % ts.balance.boss_wave_interval) != 0,
				"Ledger wave %d must not land on a boss wave" % w
			)

	# get_next_late_reckoning_wave must agree with the predicate.
	for w in range(1, 200):
		var nxt: int = ts.get_next_late_reckoning_wave(w)
		assert(nxt >= w, "Next Ledger wave must not be in the past (from %d got %d)" % [w, nxt])
		assert(ts.is_late_reckoning_wave(nxt), "Next Ledger wave from %d (%d) must be a Ledger wave" % [w, nxt])
		# From the first start wave onward the next one is always within a single period.
		if w >= start_wave:
			assert(nxt - w < period, "Next Ledger wave from %d must be within one period" % w)


# --- Test 5: severity is the cult's BARGAINS, capped ------------------------

func test_05_ledger_severity_scales_with_bargains_and_is_capped() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _fresh_tower_system(gs, 24680)

	ts.rites_drawn_total = 0
	ts.set_corruption(0)
	assert(ts.get_bargain_attention() == 0, "No bargains must mean zero Attention")
	assert(ts.get_late_reckoning_severity() == 0, "Zero Attention must mean zero Ledger severity")

	# One Rite drawn is a permanent bargain even after Corruption is spent down.
	var per_rite: int = ts.balance.rite_debt_per_rite
	ts.rites_drawn_total = 1
	assert(
		ts.get_bargain_attention() == per_rite,
		"One Rite must bank %d Attention, got %d" % [per_rite, ts.get_bargain_attention()]
	)

	# Enough bargains to exceed the cap must still clamp to the cap.
	ts.rites_drawn_total = 999
	assert(
		ts.get_late_reckoning_severity() == ts.balance.late_reckoning_max_severity,
		"Runaway bargains must clamp Ledger severity to the cap"
	)
	assert(
		ts.compute_late_reckoning_spawn_count(999) <= maxi(1, ts.balance.late_reckoning_max_rogues),
		"Ledger pack must never exceed late_reckoning_max_rogues regardless of severity"
	)


# --- Test 6: the Ledger does NOT write off Rite debt ------------------------

func test_06_ledger_does_not_clear_rite_debt() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _fresh_tower_system(gs, 777)

	ts.set_corruption(0)
	ts.rite_debt = 50
	var info: Dictionary = ts.start_wave(ts.balance.late_reckoning_start_wave, _rng(3), 30.0, {})
	assert(String(info["reckoning_kind"]) == "ledger", "Precondition: the Ledger must have fired")
	assert(
		ts.rite_debt == 50,
		"The Ledger is not paid for by Rite debt, so it must NOT clear it (debt=%d)" % ts.rite_debt
	)
	assert(ts.ledger_reckonings == 1, "The Ledger must count the reckoning it sent")
	assert(ts.rogue_reckonings == 1, "A Ledger reckoning also counts as the run having met Rogues")


# --- Test 7: the two never stack into one pack ------------------------------

func test_07_corruption_reckoning_takes_precedence_on_a_ledger_wave() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _fresh_tower_system(gs, 13579)

	# A ledger wave AND the meter at the line: only the meter's reckoning must fire.
	ts.set_corruption(ts.get_rogue_entity_threshold())
	assert(ts.is_late_reckoning_wave(ts.balance.late_reckoning_start_wave), "Precondition: a Ledger wave")
	var info: Dictionary = ts.start_wave(ts.balance.late_reckoning_start_wave, _rng(5), 30.0, {})
	assert(
		String(info["reckoning_kind"]) == "corruption",
		"When the meter is at the line the corruption reckoning must be the one reported, got '%s'"
			% String(info["reckoning_kind"])
	)
	assert(ts.ledger_reckonings == 0, "The Ledger must not also fire on a corruption reckoning wave")
	var rogues: Array = info["rogue_entities"] as Array
	assert(
		rogues.size() <= ts.balance.max_rogue_entity_spawn_count,
		"Packs must not be doubled by both reckonings firing"
	)
	# The Ledger is NOT cancelled by the meter's settlement -- it is DEFERRED one wave, so the
	# standing debt still comes due (a creditor does not care that your own account cleared).
	assert(ts.ledger_reckonings == 0, "Precondition: the Ledger has not fired yet")
	var info_next: Dictionary = ts.start_wave(ts.balance.late_reckoning_start_wave + 1, _rng(6), 30.0, {})
	assert(
		String(info_next["reckoning_kind"]) == "ledger",
		"A Ledger deferred by the meter's settlement must come due the next wave, got '%s'"
			% String(info_next["reckoning_kind"])
	)
	assert(ts.ledger_reckonings == 1, "The deferred Ledger must count when it finally fires")


# --- Test 8: the HUD's "upcoming wave" is the wave that will really start ----

func test_08_upcoming_wave_number_matches_the_locked_roster() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	gs.start_new_run(555)

	# In INTERMISSION the upcoming wave is the roster the director has ALREADY locked, so a pre-wave
	# promise reads the wave that will actually be started.
	assert(
		gs.get_upcoming_wave_number() == gs.locked_roster.wave_number,
		"Upcoming wave must be the locked roster's wave"
	)

	# Jump ahead exactly the way the F3 debug cheat does, then re-enter the intermission: the
	# pre-warning must still name the wave that is about to start (32 = the first Ledger wave).
	gs.set("current_wave", 31)
	gs.call("_enter_intermission")
	assert(gs.get_upcoming_wave_number() == 32, "Jumped intermission must be locking wave 32")
	var ts: TowerSystem = gs.tower_system
	ts.set_corruption(0)
	assert(
		ts.is_late_reckoning_wave(gs.get_upcoming_wave_number()),
		"Wave 32 must be a Ledger wave, so the HUD pre-warning must show for it"
	)


# --- Test 9: TelegraphLayer names the two reckonings DIFFERENTLY ---------------

func test_09_telegraph_layer_distinguishes_ledger_from_corruption() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var tl := TelegraphLayer.new()
	add_child(tl)
	await get_tree().process_frame

	# The Ledger's banner must not read as the meter's reckoning: same threat, different cause.
	tl._on_reckoning_started(2, 1, 4, Vector3(3.0, 0.0, 3.0), "ledger")
	var ledger_text: String = tl._banner_label.text
	assert(tl._banner_root.visible, "A reckoning alert must show the banner")
	assert(
		ledger_text.begins_with("!! THE LEDGER COMES DUE !!"),
		"A Ledger alert must be named as the Ledger, got: %s" % ledger_text
	)
	assert(
		ledger_text.findn("Penance will not stop") != -1,
		"A Ledger alert must say Penance does not cancel it (it is a standing debt)"
	)
	assert(
		tl._banner_label.text.findn("CORRUPTION") == -1,
		"A Ledger alert must not tell the player to fix the meter, which would not help"
	)

	# The corruption reckoning keeps its own words.
	tl._on_reckoning_started(4, 2, 6, Vector3(1.0, 0.0, 1.0), "corruption")
	var corr_text: String = tl._banner_label.text
	assert(
		corr_text.begins_with("!! THE SETTLEMENT !!"),
		"A meter settlement must keep its own banner, got: %s" % corr_text
	)
	assert(
		corr_text.findn("LEDGER") == -1,
		"A meter settlement must not be labelled as the Ledger"
	)
	assert(
		corr_text.findn("reset to 0") != -1,
		"The collection banner must state the ebb: the account settles"
	)
	tl.queue_free()


# --- Test 10: a run's FIRST reckoning is softened even when it is a Ledger ----

func test_10_first_ledger_is_a_softened_warning_shot() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _fresh_tower_system(gs, 8642)
	assert(ts.is_first_ledger(), "Precondition: this run has met no Ledger yet")

	# Pile on bargains so the RAW Ledger severity sits at its ceiling...
	ts.rites_drawn_total = 999
	ts.set_corruption(0)
	assert(
		ts.get_late_reckoning_severity() == ts.balance.late_reckoning_max_severity,
		"Raw severity should be at its ceiling with runaway bargains"
	)

	# ...and the FIRST Ledger must STILL be a warning shot, in count AND in levels. A run whose
	# first brush with Rogues happens to be a late Ledger must meet them as a lesson, not a wall.
	assert(
		ts.get_effective_ledger_severity() <= ts.balance.first_reckoning_max_severity,
		"First-contact grace must cap the Ledger's severity"
	)
	var info: Dictionary = ts.start_wave(ts.balance.late_reckoning_start_wave, _rng(9), 30.0, {})
	assert(String(info["reckoning_kind"]) == "ledger", "Precondition: the Ledger fired")
	# The meter's OWN first settlement is still softened: the grace is PER CHANNEL, so a Ledger
	# firing first can never spend the meter's warning shot (or vice versa).
	assert(
		ts.is_first_settlement(),
		"A Ledger firing first must NOT harden the meter's first settlement (per-channel grace)"
	)
	var rogues: Array = info["rogue_entities"] as Array
	assert(
		rogues.size() <= ts.balance.first_reckoning_max_rogues,
		"The first Ledger pack must be capped at %d, got %d" % [ts.balance.first_reckoning_max_rogues, rogues.size()]
	)
	for r_var: Variant in rogues:
		var rogue: CombatUnit = r_var as CombatUnit
		assert(
			rogue.spawn_level <= ts.balance.first_reckoning_max_severity,
			"First Ledger Rogues must be softened to first_reckoning_max_severity levels, got %d" % rogue.spawn_level
		)
