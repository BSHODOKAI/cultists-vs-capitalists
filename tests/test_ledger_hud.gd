## Tests for THE LEDGER's HUD surface -- the pre-warning the player reads BEFORE starting a wave.
##
## The Ledger follows the project's "warn before a near-unrecoverable consequence, but QUIETLY"
## rule: it is a persistent readout (TopBar + IntelPanel), never a screen banner, and it must be
## distinguishable from the meter's own settlement, which is a different debt with a different fix.
## The pre-warning reads the SAME helpers that spawn, so the promise cannot drift and these tests
## pin the words the player actually sees.
extends Node

const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")
const _TopBar = preload("res://scripts/ui/top_bar.gd")
const _IntelPanel = preload("res://scripts/ui/intel_panel.gd")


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


## Parks the run in the INTERMISSION that LOCKS the first Ledger wave, with a clean meter -- the
## exact moment the pre-warning must speak up. Mirrors the F3 "Jump Wave" cheat's mechanism.
func _park_at_ledger_wave(gs: GameStateNode, seed_val: int) -> TowerSystem:
	gs.start_new_run(seed_val)
	var ts: TowerSystem = gs.tower_system
	gs.set("current_wave", ts.balance.late_reckoning_start_wave - 1)
	gs.call("_enter_intermission")
	ts.set_corruption(0)
	return ts


func _make_top_bar() -> TopBar:
	var tb: TopBar = _TopBar.new()
	add_child(tb)
	return tb


func _make_intel_panel() -> IntelPanel:
	var ip: IntelPanel = _IntelPanel.new()
	add_child(ip)
	return ip


# --- Test 1: TopBar pre-warns the Ledger --------------------------------------

func test_01_top_bar_pre_warns_the_ledger() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _park_at_ledger_wave(gs, 246)
	assert(gs.get_upcoming_wave_number() == ts.balance.late_reckoning_start_wave, "Precondition: the Ledger wave is locked")

	var tb: TopBar = _make_top_bar()
	await get_tree().process_frame
	tb.refresh()

	var expected: String = "LEDGER NEXT WAVE (%d)" % ts.get_next_ledger_rogue_count()
	assert(
		tb._attention_label.text == expected,
		"TopBar must pre-warn the Ledger as '%s', got '%s'" % [expected, tb._attention_label.text]
	)
	assert(
		tb._attention_label.get_theme_color("font_color") == tb.LEDGER_COLOR,
		"The Ledger readout must carry its own amber, distinct from the Corruption red"
	)
	assert(
		tb._attention_label.tooltip_text.findn("LEDGER") != -1,
		"The readout must explain itself on hover"
	)
	tb.queue_free()


# --- Test 2: IntelPanel explains it, and says Penance will not cancel it ------

func test_02_intel_panel_explains_the_ledger() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _park_at_ledger_wave(gs, 247)

	var ip: IntelPanel = _make_intel_panel()
	await get_tree().process_frame
	ip._refresh_brink_only()

	assert(ip._brink_label.visible, "The Ledger pre-warning must be visible in the panel")
	assert(
		ip._brink_label.text.findn("THE LEDGER comes due") != -1,
		"IntelPanel must name the Ledger, got: %s" % ip._brink_label.text
	)
	assert(
		ip._brink_label.text.findn("%d" % ts.get_next_ledger_rogue_count()) != -1,
		"The pre-warning must name the SAME pack the Ledger would send"
	)
	assert(
		ip._brink_label.text.findn("Penance lowers the meter, not the Ledger") != -1,
		"The panel must say the one thing that separates it from the Corruption reckoning"
	)
	ip.queue_free()


# --- Test 3: the meter still wins the readout --------------------------------

func test_03_corruption_warning_outranks_the_ledger_readout() -> void:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	var ts: TowerSystem = _park_at_ledger_wave(gs, 248)

	# A Ledger wave AND the meter at its ceiling: the meter's own settlement is the more imminent
	# danger (it is what will actually be collected), so it must take BOTH readouts -- and the
	# Ledger is deferred, not cancelled (it comes due the following wave).
	ts.set_corruption(ts.get_rogue_entity_threshold())

	var tb: TopBar = _make_top_bar()
	var ip: IntelPanel = _make_intel_panel()
	await get_tree().process_frame
	tb.refresh()
	ip._refresh_brink_only()

	assert(
		tb._attention_label.text.begins_with("SETTLEMENT PENDING"),
		"A sealed call must take the TopBar readout, got '%s'" % tb._attention_label.text
	)
	assert(ts.is_settlement_called(), "Precondition: the call must be sealed")
	assert(
		ip._brink_label.text.begins_with("THE DEBT IS CALLED"),
		"The IntelPanel must state the sealed call, got: %s" % ip._brink_label.text
	)
	tb.queue_free()
	ip.queue_free()
