## Camera pan-bounds guard: the clamp follows the MAPPED GROUND, not just the path.
##
## The reveal layer draws a 6-hex radius around every committed lane hex, while the pan margin was 3
## hexes — so before this, the outer band the player had just mapped could not be scrolled to, and the
## clamp would stop the camera with mapped ground still off screen. `RevealField.bounds_with_slack()`
## is now unioned into the rect, and the reveal revision is part of the cache key (the mapped ground
## grows without the path changing shape, so a path-only signature would serve a stale rect).
extends Node

const _CameraRig = preload("res://scripts/world/camera_rig.gd")
const _GameState = preload("res://scripts/core/game_state.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")

const RUN_SEED: int = 4242
## Slack the reveal deliberately keeps beyond the mapped edge (`MapBalanceData.reveal_bound_slack`).
const EXPECTED_SLACK: int = 2


func _get_gs() -> Node:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


func _rig() -> Node3D:
	var rig: Node3D = _CameraRig.new()
	rig.name = "TestCameraRig"
	get_tree().root.add_child(rig)
	return rig


## The clamped rect must CONTAIN the world extent of the mapped ground: every mapped hex the reveal
## drew has to be reachable by panning.
func test_01_the_clamp_contains_all_the_mapped_ground() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	var rig: Node3D = _rig()
	var rect: Dictionary = rig.call("_compute_playable_rect")
	assert(not rect.is_empty(), "A started run must produce a pan rect")

	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var b: Dictionary = reveal.bounds()
	assert(not b.is_empty(), "The run must have mapped ground")
	var checked: int = 0
	for q: int in range(int(b["min_q"]), int(b["max_q"]) + 1):
		for r: int in range(int(b["min_r"]), int(b["max_r"]) + 1):
			if not reveal.is_revealed(Vector2i(q, r)):
				continue
			var w: Vector3 = _HexMath.hex_to_world(Vector2i(q, r), 0.0)
			assert(w.x >= float(rect["min_x"]) and w.x <= float(rect["max_x"]),
				"Mapped hex %s (world x=%.2f) is outside the pan rect x range [%.2f, %.2f]"
					% [str(Vector2i(q, r)), w.x, float(rect["min_x"]), float(rect["max_x"])])
			assert(w.z >= float(rect["min_z"]) and w.z <= float(rect["max_z"]),
				"Mapped hex %s (world z=%.2f) is outside the pan rect z range [%.2f, %.2f]"
					% [str(Vector2i(q, r)), w.z, float(rect["min_z"]), float(rect["max_z"])])
			checked += 1
	assert(checked > 50, "The guard must actually walk a mapped area (checked %d hexes)" % checked)
	rig.queue_free()


## The reach of the fog is wider than the path: the clamp must be wider than a path-only rect, which
## is the regression this guards (the camera used to stop 3 hexes from the road while the map drew 6).
func test_02_the_clamp_reaches_past_the_mapped_edge_into_the_fog() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	var rig: Node3D = _rig()
	var rect: Dictionary = rig.call("_compute_playable_rect")
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var bal: MapBalanceData = reveal.balance

	# The rect must extend BEYOND the mapped bounds by the reveal slack, so there is always unmapped
	# ground in reach — the fog is a soft edge, not a wall the camera stops against.
	var slack_world: float = float(EXPECTED_SLACK) * sqrt(3.0) * _HexMath.HEX_SIZE
	var b: Dictionary = reveal.bounds()
	var leftmost: float = INF
	var rightmost: float = -INF
	var near_z: float = INF
	var far_z: float = -INF
	for q: int in range(int(b["min_q"]), int(b["max_q"]) + 1):
		for r: int in range(int(b["min_r"]), int(b["max_r"]) + 1):
			if not reveal.is_revealed(Vector2i(q, r)):
				continue
			var w: Vector3 = _HexMath.hex_to_world(Vector2i(q, r), 0.0)
			leftmost = minf(leftmost, w.x)
			rightmost = maxf(rightmost, w.x)
			near_z = minf(near_z, w.z)
			far_z = maxf(far_z, w.z)
	assert(float(rect["min_x"]) <= leftmost - slack_world + 0.5,
		"The pan rect must reach %d hexes past the mapped edge (rect min_x %.2f vs mapped %.2f)"
			% [EXPECTED_SLACK, float(rect["min_x"]), leftmost])
	assert(float(rect["max_x"]) >= rightmost + slack_world - 0.5,
		"The pan rect must reach %d hexes past the mapped edge (rect max_x %.2f vs mapped %.2f)"
			% [EXPECTED_SLACK, float(rect["max_x"]), rightmost])
	assert(float(rect["min_z"]) <= near_z - slack_world + 0.5,
		"The pan rect must reach %d hexes past the mapped edge (rect min_z %.2f vs mapped %.2f)"
			% [EXPECTED_SLACK, float(rect["min_z"]), near_z])
	assert(float(rect["max_z"]) >= far_z + slack_world - 0.5,
		"The pan rect must reach %d hexes past the mapped edge (rect max_z %.2f vs mapped %.2f)"
			% [EXPECTED_SLACK, float(rect["max_z"]), far_z])
	# Sanity: the reveal's own slack setting is what the assertion above assumes.
	assert(bal.reveal_bound_slack == EXPECTED_SLACK,
		"the reveal slack the test assumes has changed (now %d)" % bal.reveal_bound_slack)
	rig.queue_free()


## Growing the road maps new ground, and the rect must follow it: a cached rect keyed on the path alone
## would keep the camera out of the new district the run just opened.
func test_03_the_rect_follows_growth_into_a_new_district() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	var rig: Node3D = _rig()
	var before: Dictionary = (rig.call("_compute_playable_rect") as Dictionary).duplicate()
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var rev_before: int = reveal.revision()

	gs.call("debug_force_growth")
	gs.call("debug_force_growth")
	assert(reveal.revision() > rev_before,
		"growth must map new ground (revision %d did not move)" % rev_before)

	var after: Dictionary = rig.call("_compute_playable_rect")
	assert(before != after,
		"the pan rect must follow the growth, not serve the cached path-only rect")
	assert(
		float(after["min_x"]) <= float(before["min_x"])
			or float(after["max_x"]) >= float(before["max_x"])
			or float(after["min_z"]) <= float(before["min_z"])
			or float(after["max_z"]) >= float(before["max_z"]),
		"the rect must have GROWN to hold the newly mapped ground")

	# And it still contains everything mapped after the growth.
	var b: Dictionary = reveal.bounds()
	for q: int in range(int(b["min_q"]), int(b["max_q"]) + 1):
		for r: int in range(int(b["min_r"]), int(b["max_r"]) + 1):
			if not reveal.is_revealed(Vector2i(q, r)):
				continue
			var w: Vector3 = _HexMath.hex_to_world(Vector2i(q, r), 0.0)
			assert(w.x >= float(after["min_x"]) and w.x <= float(after["max_x"]),
				"After growth, mapped hex %s is outside the pan rect" % str(Vector2i(q, r)))
	rig.queue_free()
