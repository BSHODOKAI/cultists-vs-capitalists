## Guard suite for the Intel panel's COLLAPSE toggle: the player-requested way to fold the wave
## intel box away in the late run, when notices, boss notes and site lines stack up over the left
## rail. Two invariants matter:
##   1. Collapsing hides the CONTENT rows and nothing else -- the header (wave, faction) stays.
##   2. A collapsed panel stays collapsed through refreshes, and it NEVER hides the Reckoning /
##      Ledger warning line: "THE DEBT IS CALLED" behind a minimised panel would be a trap.
extends Node

const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")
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


## Parks the run in an intermission where the panel has real content rows (a locked roster).
func _get_panel_at_intermission(seed_val: int) -> IntelPanel:
	var gs: GameStateNode = _get_game_state()
	_get_sim_clock().manual_mode = true
	gs.start_new_run(seed_val)
	gs.set("current_wave", 15)
	gs.call("_enter_intermission")
	var ip: IntelPanel = _IntelPanel.new()
	add_child(ip)
	ip.refresh()
	return ip


# --- Test 1: collapse hides content, keeps the header; SHOW restores ---------------------------

func test_01_collapse_hides_content_and_keeps_the_header() -> void:
	var ip: IntelPanel = _get_panel_at_intermission(73001)
	await get_tree().process_frame

	assert(ip._categories_label.visible, "Precondition: the panel starts expanded with content")
	ip._toggle_collapsed()
	assert(not ip._categories_label.visible, "Collapsing must hide the content rows")
	assert(not ip._unit_icons_row.visible, "Collapsing must hide the unit-icon row")
	assert(ip._header_label.visible, "The header must stay: it says which wave and faction")
	assert(ip._collapse_button.visible, "The toggle itself must stay reachable")
	assert(ip._collapse_button.text == "SHOW", "The toggle must offer the way back")

	ip._toggle_collapsed()
	assert(ip._categories_label.visible, "Expanding must restore the content rows")
	assert(ip._collapse_button.text == "HIDE", "The toggle must return to its folding label")
	ip.queue_free()


# --- Test 2: collapse survives refreshes; the danger warning still shows -----------------------

func test_02_collapsed_panel_stays_collapsed_and_still_warns() -> void:
	var ip: IntelPanel = _get_panel_at_intermission(73002)
	await get_tree().process_frame

	ip._toggle_collapsed()
	# A refresh happens on live signals all through the build phase; it must not pop the panel open.
	ip.refresh()
	assert(not ip._categories_label.visible, "A refresh must not un-fold a collapsed panel")
	assert(not ip._unit_icons_row.visible, "A refresh must not un-fold the icon row either")

	# Push the meter to its ceiling: the panel must still announce the sealed CALL while collapsed.
	var gs: GameStateNode = _get_game_state()
	var ts: TowerSystem = gs.tower_system
	for i in range(12):
		ts.add_corruption(25)
	assert(ts.is_settlement_called(), "Precondition: the settlement call is sealed")
	ip._refresh_brink_only()
	assert(ip._brink_label.visible, "The sealed CALL must show even when the panel is collapsed")
	assert(
		ip._brink_label.text.findn("THE DEBT IS CALLED") != -1,
		"The collapsed warning must state the sealed call, got: %s" % ip._brink_label.text
	)

	ip.refresh()
	assert(ip._brink_label.visible, "The warning must survive a refresh too")
	assert(not ip._categories_label.visible, "And the panel must still be collapsed")
	ip.queue_free()
