## Tests for the bounded rolling diagnostic logs.
##
## An endless run must not grow memory without bound. Measured on a real headless run, `event_log`
## and `spend_log` are the dominant per-wave growth (~200 KB/wave) because they are kept for the
## whole run by design; these tests pin the overflow behaviour that caps them, and that the cap
## leaves a VISIBLE marker rather than silently truncating a run.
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


func _filled(n: int) -> Array:
	var arr: Array = []
	for i in range(n):
		arr.append({"i": i})
	return arr


# --- Test 1: an overflowing log keeps the NEWEST entries ----------------------

func test_01_trim_keeps_newest_and_drops_oldest() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	gs.start_new_run(1001)

	var cap: int = 20
	var arr: Array = _filled(cap + 5)
	# A non-event log leaves no marker; this is the pure mechanism.
	gs._trim_rolling_log(arr, cap, "spend_log")

	var keep: int = int(float(cap) * gs.LOG_TRIM_KEEP_RATIO)
	assert(arr.size() == keep, "A trimmed log must keep LOG_TRIM_KEEP_RATIO of the cap, got %d" % arr.size())
	assert(arr.size() < cap, "A trimmed log must end up BELOW its cap")
	assert(
		int((arr[arr.size() - 1] as Dictionary)["i"]) == cap + 4,
		"Trimming must keep the NEWEST entries (last index must be the newest)"
	)
	assert(int((arr[0] as Dictionary)["i"]) == cap + 5 - keep, "Trimming must drop the OLDEST entries first")


# --- Test 2: trimming the event log leaves a visible marker -------------------

func test_02_event_log_trim_is_visible() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	gs.start_new_run(1002)

	gs._log_event("canary", {"n": 1})
	var before: int = gs.event_log.size()

	var cap: int = 10
	var arr: Array = _filled(cap + 2)
	var expected_dropped: int = arr.size() - int(float(cap) * gs.LOG_TRIM_KEEP_RATIO)
	gs._trim_rolling_log(arr, cap, "event_log")

	assert(
		gs.event_log.size() == before + 1,
		"A trimmed event_log must leave ONE visible marker entry"
	)
	var marker: Dictionary = gs.event_log[gs.event_log.size() - 1]
	assert(String(marker["event"]) == "log_trimmed", "The marker must be a 'log_trimmed' event")
	var payload: Dictionary = marker["payload"] as Dictionary
	assert(int(payload.get("dropped", -1)) == expected_dropped, "The marker must report how many entries were dropped")
	assert(String(payload.get("log", "")) == "event_log", "The marker must name the log it trimmed")


# --- Test 3: the caps are sane, and command_log is exempt --------------------

func test_03_caps_are_sane_and_command_log_is_untouched() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	gs.start_new_run(1003)

	assert(gs.MAX_EVENT_LOG_ENTRIES > 0, "event_log cap must be positive")
	assert(gs.MAX_SPEND_LOG_ENTRIES > 0, "spend_log cap must be positive")
	assert(
		gs.LOG_TRIM_KEEP_RATIO > 0.5 and gs.LOG_TRIM_KEEP_RATIO < 1.0,
		"Keep ratio must sit above half (so trims are rare) and below 1.0"
	)

	# The command log is the deterministic replay INPUT and must never be trimmed by these logs.
	var cmd_before: int = gs.command_log.size()
	gs._log_event("some_event", {})
	gs._trim_rolling_log(_filled(50), 10, "spend_log")
	assert(
		gs.command_log.size() == cmd_before,
		"command_log must be untouched by event/spend log trimming (it is the replay input)"
	)
