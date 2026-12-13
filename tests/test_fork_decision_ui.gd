## Tests for THE DROP ROUTE DECISION (ForkDecisionPanel + the wave hold in GameState.start_wave).
##
## The fork preview used to be a row of bare "Route A / Route B" buttons in the intel panel: the
## generator silently previewed route A, the wave started anyway, and the route was committed from a
## pick nobody made. These tests pin the replacement contract:
##   1. a surveyed fork HOLDS the next wave until a route is held, and holding releases it;
##   2. re-opening the decision holds the wave again (an open question is not a decision);
##   3. the decision panel is a fixed frame in two user-toggled sizes, never content-sized;
##   4. holding a route never moves the camera, and "Show on Map" is the deliberate exception;
##   5. each route carries ONE colour (card, button, map ribbon, map label) and a two-line description;
##   6. a REPLAY is never held by a decision it cannot make.
extends Node

const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")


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


## Instantiates main.tscn, starts a deterministic run and surveys a fork, exactly the way the F3
## DebugPanel's "Preview Fork" does (generate, then announce through GameState's own preview signals).
## Awaited, because the HUD only has real rects once it has been laid out for a frame.
## Returns {main, gs, clock, pgen, panel, overlay, wave_controls, intel, tsys}.
func _open_a_fork_decision(seed_val: int) -> Dictionary:
	var gs: GameStateNode = _get_game_state()
	var clock: SimClockNode = _get_sim_clock()
	clock.manual_mode = true

	var main_packed := load("res://scenes/main.tscn") as PackedScene
	var main_inst: Node = main_packed.instantiate()
	add_child(main_inst)

	gs.start_new_run(seed_val)
	var pgen: PathGenerator = gs.path_generator
	var res: Dictionary = pgen.preview_fork(30, 2)
	gs.emit_signal("path_preview_ready", res)
	gs.emit_signal("fork_preview_ready", pgen.fork_candidates, pgen.selected_fork_candidate_index)
	assert(pgen.preview_is_fork, "Setup: the survey must be a fork (got a single-route extension)")
	# Two frames: the HUD lays itself out, and the decision panel fits its frame to the rail once the
	# intel panel above it has taken the height its own drop-route line needs.
	await get_tree().process_frame
	await get_tree().process_frame

	return {
		"main": main_inst,
		"gs": gs,
		"clock": clock,
		"pgen": pgen,
		"panel": main_inst.get_node("HUD/ForkDecisionPanel") as ForkDecisionPanel,
		"overlay": main_inst.get_node("GameWorld/OverlayView") as OverlayView,
		"wave_controls": main_inst.get_node("HUD/WaveControls") as WaveControls,
		"intel": main_inst.get_node("HUD/IntelPanel") as IntelPanel,
		"tsys": gs.tower_system as TowerSystem,
	}


func _close(setup: Dictionary) -> void:
	(setup["main"] as Node).queue_free()
	var clock: SimClockNode = setup["clock"] as SimClockNode
	clock.manual_mode = false


## 1. A surveyed fork holds the wave; holding a route releases it and answers the HUD.
func test_01_the_drop_route_holds_the_next_wave_until_a_route_is_held() -> void:
	var setup: Dictionary = await _open_a_fork_decision(90210)
	var gs: GameStateNode = setup["gs"] as GameStateNode
	var pgen: PathGenerator = setup["pgen"] as PathGenerator
	var panel: ForkDecisionPanel = setup["panel"] as ForkDecisionPanel
	var wave_controls: WaveControls = setup["wave_controls"] as WaveControls

	assert(gs.is_fork_decision_pending(), "A fork preview must open the route decision")
	assert(not gs.is_fork_route_confirmed(), "Nothing is held before the player picks")
	assert(panel.visible, "The decision panel must be visible while the question is open")
	assert(panel.is_expanded(), "A new decision must arrive EXPANDED — it is the loud moment")

	# The refusal is loud and specific, not a dead key: an attention request names the reason.
	var attentions: Array[String] = []
	gs.fork_decision_attention_requested.connect(func(reason: String) -> void: attentions.append(reason))
	var state_before: int = gs.current_state
	assert(not gs.request_start_wave(), "The player's Start Wave must be HELD while no route is held")
	assert(gs.current_state == state_before, "A refused start must not move the run state")
	assert(gs.current_wave == 0, "A refused start must not advance the wave")
	assert(attentions.has("wave_blocked"), "The refused wave start must ask for the decision")
	assert(
		wave_controls._start_button.text.contains("Choose Drop Route"),
		"The Start Wave button must say what is holding the wave (got '%s')" % wave_controls._start_button.text
	)
	# (The SCRIPT seam stays open by design -- replays and the balance harnesses drive `start_wave()`
	# directly, and holding them on a decision a bot cannot answer would stall every headless run at
	# the first fork. Test 6 pins that.)

	# Every surveyed route is offered as a card with its own actions.
	assert(
		panel._routes_box.get_child_count() == pgen.fork_candidates.size(),
		"The panel must offer one card per surveyed route"
	)
	var first_card: Node = panel._routes_box.get_child(0)
	var hold_labels: Array[String] = []
	var show_found: bool = false
	for b: Button in _collect_buttons(first_card):
		if b.text.contains("Hold"):
			hold_labels.append(b.text)
		if b.text == "Show":
			show_found = true
	assert(not hold_labels.is_empty(), "A route card must offer holding that route")
	assert(
		hold_labels[0].contains("A"),
		"The Hold button must NAME the route it takes (got '%s')" % hold_labels[0]
	)
	assert(show_found, "A route card must offer looking at that route on the map")

	# Holding a route settles the decision and gives the wave back.
	assert(gs.request_confirm_fork_route(1), "Holding route 1 must succeed")
	assert(not gs.is_fork_decision_pending(), "Holding a route must settle the decision")
	assert(gs.is_fork_route_confirmed(), "The held route must be reported as held")
	assert(pgen.selected_fork_candidate_index == 1, "The held route must be the one the drop will cut")
	assert(panel.is_expanded() == false, "Holding a route must minimize the survey off the field")
	assert(
		wave_controls._start_button.text.begins_with("Start Wave"),
		"The Start Wave button must return to normal once a route is held (got '%s')" % wave_controls._start_button.text
	)
	assert(gs.request_start_wave(), "The wave must start once a route is held")
	assert(gs.current_state == _GameState.RunState.WAVE_ACTIVE, "The wave must be running")

	_close(setup)


## 2. Re-opening the decision holds the wave again — an open question is not a decision.
func test_02_reopening_a_settled_route_holds_the_wave_again() -> void:
	var setup: Dictionary = await _open_a_fork_decision(31337)
	var gs: GameStateNode = setup["gs"] as GameStateNode
	var panel: ForkDecisionPanel = setup["panel"] as ForkDecisionPanel

	assert(gs.request_confirm_fork_route(0), "Setup: holding the default route must succeed")
	assert(not gs.is_fork_decision_pending(), "Setup: the decision must be settled")
	assert(gs.request_reopen_fork_decision(), "Re-opening a settled decision must succeed")
	assert(gs.is_fork_decision_pending(), "A re-opened decision must hold the wave again")
	assert(panel.is_expanded(), "Re-opening must bring the survey back up")
	assert(not gs.request_start_wave(), "The wave must be held again while the re-opened question stands")

	_close(setup)


## 3. The panel is a fixed frame, fitted once to the left rail, and never sized to its content.
func test_03_the_decision_panel_frame_is_fixed_and_minimizable() -> void:
	var view := Vector2(1152.0, 648.0)
	var rail_top: float = 276.0
	var expanded_h: float = ForkDecisionPanel.compute_expanded_height(view, rail_top)
	assert(
		expanded_h >= ForkDecisionPanel.MIN_EXPANDED_HEIGHT and expanded_h <= ForkDecisionPanel.EXPANDED_HEIGHT,
		"The fitted frame must stay inside its floor and ceiling"
	)
	var expanded: Rect2 = ForkDecisionPanel.compute_panel_rect(view, rail_top, expanded_h)
	var bar: Rect2 = ForkDecisionPanel.compute_panel_rect(view, rail_top, ForkDecisionPanel.BAR_HEIGHT)
	assert(
		expanded.size == Vector2(ForkDecisionPanel.PANEL_WIDTH, expanded_h),
		"The expanded frame must be the fitted size"
	)
	assert(bar.size == ForkDecisionPanel.BAR_SIZE, "The minimized frame must be the constant size")
	# The frame is fitted to what the DECISION needs, not to whatever the rail can spare: two routes are
	# a small window even on a huge screen, and only a survey with more routes than the ceiling allows
	# reaches the ceiling (and scrolls its cards inside it).
	assert(
		is_equal_approx(
			ForkDecisionPanel.compute_expanded_height(Vector2(3840.0, 2160.0), rail_top, 2),
			ForkDecisionPanel.DECISION_BASE_HEIGHT + 2.0 * ForkDecisionPanel.DECISION_CARD_HEIGHT
		),
		"Two routes must take the small frame they need, not the whole left rail"
	)
	assert(
		ForkDecisionPanel.compute_expanded_height(Vector2(3840.0, 2160.0), rail_top, 8)
		== ForkDecisionPanel.EXPANDED_HEIGHT,
		"More routes than the ceiling allows must reach the ceiling and scroll"
	)
	# The rail rules that keep it out of its neighbours' way: left-justified in the left column, and
	# never on top of the wave controls.
	assert(is_equal_approx(expanded.position.x, ForkDecisionPanel.PANEL_MARGIN), "The panel must be left-justified")
	assert(
		expanded.position.x + expanded.size.x <= 340.0,
		"The panel must stay in the left rail, clear of the field"
	)
	assert(expanded.position.y >= ForkDecisionPanel.PANEL_SAFE_TOP - 0.5, "The panel must never rise into the top bar")
	assert(
		expanded.position.y + expanded.size.y <= view.y - ForkDecisionPanel.PANEL_MARGIN - 62.0 + 0.5,
		"The panel must never sit on top of the wave controls"
	)
	assert(bar.position.y == expanded.position.y, "Minimizing must not slide the panel around")
	# A rail squeezed by a very tall intel panel shortens the frame instead of overlapping a neighbour.
	var squeezed: float = ForkDecisionPanel.compute_expanded_height(view, 420.0)
	assert(
		squeezed == ForkDecisionPanel.MIN_EXPANDED_HEIGHT,
		"A rail with little space must give the shortest legal frame, not an overlapping one"
	)

	var setup: Dictionary = await _open_a_fork_decision(24680)
	var panel: ForkDecisionPanel = setup["panel"] as ForkDecisionPanel
	var gs: GameStateNode = setup["gs"] as GameStateNode

	# The live frame was fitted to the LIVE rail -- the intel panel above it and the viewport it is
	# actually in -- not to a constant. (The rail is only wide enough for the full height when the
	# viewport is; the harness viewport is small, so what is checked here is the fitting, and the
	# "fits between its neighbours" rule is checked below against a real 1152x648 viewport.)
	var live_view: Vector2 = get_viewport().get_visible_rect().size
	assert(
		is_equal_approx(panel._frame_height, ForkDecisionPanel.compute_expanded_height(live_view, panel._rail_top())),
		"The live frame must be the one the live rail can hold"
	)
	# On a full-size viewport, an intel panel as tall as the one carrying the drop-route line leaves
	# room for the decision between itself and the wave controls -- and that room is the frame.
	var full_rail_top: float = 54.0 + 224.0 + 6.0
	var full_h: float = ForkDecisionPanel.compute_expanded_height(Vector2(1152.0, 648.0), full_rail_top)
	assert(
		full_h > ForkDecisionPanel.MIN_EXPANDED_HEIGHT and full_h <= ForkDecisionPanel.EXPANDED_HEIGHT,
		"A full-size rail must hold a frame well above the floor (got %.0f)" % full_h
	)
	assert(
		full_rail_top + full_h <= 648.0 - ForkDecisionPanel.PANEL_MARGIN - 62.0 + 0.5,
		"The decision must end above the wave controls"
	)
	assert(
		panel.custom_minimum_size == Vector2(ForkDecisionPanel.PANEL_WIDTH, panel._frame_height),
		"The open decision must pin its fitted frame (got %s)" % str(panel.custom_minimum_size)
	)
	# The structural guarantee that the cards can never widen or heighten the frame.
	assert(panel._scroll is ScrollContainer, "The route cards must live in a ScrollContainer")
	assert(
		panel._scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"Horizontal scrolling must be off, so wide content clips rather than stretching the frame"
	)
	assert(
		panel.get_combined_minimum_size().x <= ForkDecisionPanel.PANEL_WIDTH + 0.5,
		"The route cards must fit the fixed frame's width (content %s)" % str(panel.get_combined_minimum_size())
	)
	_assert_buttons_fit(_collect_buttons(panel), ForkDecisionPanel.PANEL_WIDTH - 20.0, "decision panel")

	# Minimize is a press, not a content reaction: the frame becomes the bar frame, and back.
	panel._on_minimize_pressed()
	assert(not panel.is_expanded() and not panel._body.visible and panel._bar.visible, "Minimize must leave the bar")
	assert(panel.custom_minimum_size == ForkDecisionPanel.BAR_SIZE, "The minimized bar must be its own fixed frame")
	panel._on_bar_button_pressed()
	assert(panel.is_expanded() and panel._body.visible, "The bar's own button must bring the decision back")

	# While the question stands the bar reports it as OPEN, and never as a settled route.
	gs.request_confirm_fork_route(0)
	assert(
		panel._bar_label.text.contains("held"),
		"A settled route must be named in the bar (got '%s')" % panel._bar_label.text
	)

	_close(setup)


## 4. Holding a route never moves the camera; "Show on Map" is the deliberate exception.
func test_04_holding_a_route_never_moves_the_camera() -> void:
	var setup: Dictionary = await _open_a_fork_decision(13579)
	var gs: GameStateNode = setup["gs"] as GameStateNode
	var panel: ForkDecisionPanel = setup["panel"] as ForkDecisionPanel
	var main_inst: Node = setup["main"] as Node
	var camera_rig: CameraRig = main_inst.get_node("GameWorld/CameraRig") as CameraRig

	var focuses: Array[Vector3] = []
	gs.camera_focus_requested.connect(func(pos: Vector3, _lbl: String) -> void: focuses.append(pos))

	var cam_before: Vector3 = camera_rig.global_position
	assert(gs.request_confirm_fork_route(1), "Setup: holding a route must succeed")
	assert(focuses.is_empty(), "Holding a route must not move the camera")
	assert(camera_rig.global_position.is_equal_approx(cam_before), "Holding a route must not move the camera")

	# ... while the card's own "Show on Map" still takes the player there on purpose.
	panel.refresh()
	panel._on_show_on_map_pressed(0)
	assert(focuses.size() == 1, "Show on Map must centre the camera on that route")
	var cand: Dictionary = gs.path_generator.fork_candidates[0]
	var nh: Array = cand.get("new_hexes", []) as Array
	assert(
		focuses[0].distance_to(_HexMath.hex_to_world(nh[nh.size() / 2], 0.0)) < 0.01,
		"Show on Map must centre on the route it names"
	)

	_close(setup)


## 5. Every card states what the route does in a few player words, and every route carries ONE colour
## -- the same colour on its card, its Hold button, its ribbon on the map and its label.
func test_05_every_route_has_its_own_colour_and_a_two_line_description() -> void:
	var setup: Dictionary = await _open_a_fork_decision(55555)
	var gs: GameStateNode = setup["gs"] as GameStateNode
	var panel: ForkDecisionPanel = setup["panel"] as ForkDecisionPanel
	var pgen: PathGenerator = setup["pgen"] as PathGenerator
	var tsys: TowerSystem = setup["tsys"] as TowerSystem

	for c_idx in range(pgen.fork_candidates.size()):
		var cand: Dictionary = pgen.fork_candidates[c_idx]
		var shape: String = panel._route_shape_line(cand, cand.get("new_hexes", []) as Array[Vector2i])
		if bool(cand.get("is_new_lane", false)):
			assert(shape.contains("New lane"), "A new-lane route must say it opens a lane (got '%s')" % shape)
		else:
			assert(shape.contains("Lane"), "A lane extension must say which lane it grows (got '%s')" % shape)
		assert(shape.contains("hexes"), "A route must state how many hexes it opens (got '%s')" % shape)

		var cost: String = panel._route_cost_line(cand.get("new_hexes", []) as Array[Vector2i], tsys)
		var summary: Dictionary = ForkDecisionPanel.route_summary(cand, tsys)
		var crushes: int = int(summary.get("crushes", 0))
		if crushes > 0:
			assert(
				cost.contains("Crushes %d" % crushes),
				"A route that crushes towers must say how many (got '%s')" % cost
			)
		else:
			assert(cost.contains("Crushes nothing"), "A clean route must say so (got '%s')" % cost)
		assert(
			int(summary.get("hexes", 0)) == (cand.get("new_hexes", []) as Array).size(),
			"The card's numbers must come from the candidate itself"
		)

	# ONE colour per route, from the shared palette: the panel draws the route's name on its card in
	# exactly the hue the map draws its ribbon and label in, so "Route B" is the pink road everywhere
	# and needs no legend to explain it.
	var routes: int = pgen.fork_candidates.size()
	var seen: Array[Color] = []
	for c_idx in range(routes):
		var hue: Color = VisualThemeData.fork_route_color(c_idx)
		assert(
			not seen.has(hue),
			"Every route must have its own colour (route %d repeats one)" % c_idx
		)
		seen.append(hue)
		assert(
			panel._route_color(c_idx) == hue,
			"The panel must draw route %d in the shared palette's hue for it" % c_idx
		)
		# The card's own tag wears it...
		var card: Control = panel._routes_box.get_child(c_idx) as Control
		var tag: Label = card.get_child(0) as Label
		assert(
			tag.get_theme_color("font_color") == hue,
			"Route %d's card must be drawn in its colour" % c_idx
		)
		# Only the route the drop currently holds carries a state tag; the rest are just named, in
		# their own colours.
		var marked: bool = tag.text.contains("HELD") or tag.text.contains("CURRENT")
		assert(
			marked == (c_idx == pgen.selected_fork_candidate_index),
			"Only the route the drop holds may carry a state tag (got '%s')" % tag.text
		)

	# ...and so does the world: the map's label for a route is the full hue, its ribbon the same hue
	# dimmed when it is not the one the drop holds. Both read the same palette the panel does, which is
	# the whole point.
	var overlay: OverlayView = setup["overlay"] as OverlayView
	for c_idx in range(routes):
		var lbl: Label3D = overlay._fork_candidate_labels[c_idx]
		assert(
			lbl.modulate == VisualThemeData.fork_route_color(c_idx),
			"The map label for route %d must be drawn in that route's colour" % c_idx
		)
		assert(
			lbl.text.contains(panel._route_label(pgen, c_idx).to_upper()),
			"The map label must NAME the route (got '%s')" % lbl.text
		)
	assert(
		VisualThemeData.fork_route_dim(VisualThemeData.fork_route_color(1), OverlayView.FORK_DIM_ALPHA) != VisualThemeData.fork_route_color(1),
		"A route not taken must be drawn dimmer than the one taken"
	)

	# The map's ribbons obey the same rule: the route the drop holds is drawn at full strength in its
	# hue, and a route not taken is that same hue dimmed -- not a different colour, and not one shared
	# grey, which is what made "Route A vs Route B" unreadable in the first place. (Instance colours
	# cannot be read back headlessly, so the rule is asserted through the shared function the drawing
	# code itself calls, and the ribbons are asserted to exist.)
	var held_idx: int = pgen.selected_fork_candidate_index
	assert(
		overlay.fork_ribbon_color(held_idx, held_idx) == VisualThemeData.fork_route_color(held_idx),
		"The held route's ribbon must be drawn at full strength in that route's colour"
	)
	assert(
		overlay.fork_ribbon_color(1, 0) == VisualThemeData.fork_route_dim(VisualThemeData.fork_route_color(1), OverlayView.FORK_DIM_ALPHA),
		"A route not taken must be its own hue, dimmed"
	)
	var ghost: MultiMesh = overlay._ghost_path_multimesh.multimesh
	assert(
		ghost != null and ghost.instance_count == (pgen.fork_candidates[held_idx].get("new_hexes", []) as Array).size(),
		"The held route must be drawn on the map, hex for hex"
	)
	if routes > 1:
		var unsel: MultiMesh = overlay._unselected_fork_multimesh.multimesh
		assert(
			unsel != null and unsel.instance_count > 0,
			"A route not taken must still be on the map while the question is open"
		)

	_close(setup)


## 6. The HOLD is the player's gesture only. Replays, the balance harnesses and the debug panel drive
## `start_wave()` directly: holding those on a decision a bot cannot answer silently stalled every
## headless run at the first fork (measured: the ablation presets all stopped at wave 18), so the
## player seam (`request_start_wave`) is what waits and the script seam is what runs.
func test_06_the_hold_is_the_player_gesture_only_replays_and_harnesses_still_run() -> void:
	var setup: Dictionary = await _open_a_fork_decision(112233)
	var gs: GameStateNode = setup["gs"] as GameStateNode

	assert(gs.is_fork_decision_pending(), "Setup: the decision must be open")
	assert(not gs.request_start_wave(), "Setup: the player's Start Wave must be held")
	assert(gs.start_wave(), "A script/replay wave start must not be held by the decision")
	assert(gs.current_state == _GameState.RunState.WAVE_ACTIVE, "Setup: the scripted wave must have started")

	_close(setup)


func _collect_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c: Node in node.get_children():
		if c is Button:
			out.append(c as Button)
		out.append_array(_collect_buttons(c))
	return out


## Asserts no single line of any button's text is wider than [param limit] px, so a button can never
## force a window wider than the frame it lives in (HUD rule R3).
func _assert_buttons_fit(buttons: Array, limit: float, what: String) -> void:
	for b: Button in buttons:
		if b == null:
			continue
		var font: Font = b.get_theme_font("font")
		var fs: int = b.get_theme_font_size("font_size")
		for line: String in b.text.split("\n"):
			var w: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			assert(w <= limit + 0.5, "%s button line '%s' (%.0f px) must fit %.0f px" % [what, line, w, limit])
