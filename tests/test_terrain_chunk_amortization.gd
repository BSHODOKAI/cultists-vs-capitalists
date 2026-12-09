## Terrain chunk-build amortization guard.
##
## A camera crossing a chunk boundary asks the terrain view for a whole 3x3 block at once, and a growth
## asks it to redraw every drawn chunk its new ground appeared in. Building either one inside a single
## frame is a measured freeze: on a plain camera pan the worst frame was **284.7 ms** with the 1% low at
## **12 FPS**, every spike landing on a pan. So the view QUEUES the work and spends a small per-frame
## budget on it, nearest to the camera first — what a player sees is a distant edge arriving a beat late
## instead of the game stopping.
##
## These are the properties that keep that true. They are easy to undo by "simplifying" the queue back
## into a loop over the active chunks, which is exactly why they are asserted rather than commented.
extends Node

const _TerrainView = preload("res://scripts/world/terrain_view.gd")
const _GameState = preload("res://scripts/core/game_state.gd")

const RUN_SEED: int = 4242


func _get_gs() -> Node:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


## A started run with a terrain view attached and nothing drawn.
func _begin() -> Array:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	var terrain := _TerrainView.new()
	add_child(terrain)
	terrain.call("clear_all_chunks")
	return [gs, terrain]


func _drawn(terrain: Node) -> Dictionary:
	return terrain.get("_chunk_nodes") as Dictionary


func _pending(terrain: Node) -> Dictionary:
	return terrain.get("_pending_chunks") as Dictionary


## The block is queued, not drawn — and the ground under the camera is what gets drawn first.
func test_01_a_chunk_block_is_drawn_over_frames_and_from_the_camera_outward() -> void:
	var parts: Array = _begin()
	var gs: Node = parts[0]
	var terrain: Node = parts[1]
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	var focus: Vector2i = pgen.path_hexes[pgen.path_hexes.size() / 2]

	terrain.call("refresh_around_hex", focus, 1, true)
	var drawn: Dictionary = _drawn(terrain)
	var pending: Dictionary = _pending(terrain)
	assert(drawn.size() >= 1, "the frame that is asked for a block must draw the camera's own chunk")
	assert(drawn.has(grid.hex_to_chunk(focus)),
		"the chunk under the camera must be drawn on the spot, not queued behind its neighbours")
	assert(drawn.size() <= _TerrainView.MAX_CHUNK_BUILDS_PER_FRAME,
		"one frame may draw at most %d chunks, drew %d"
			% [_TerrainView.MAX_CHUNK_BUILDS_PER_FRAME, drawn.size()])
	assert(not pending.is_empty(),
		"a radius-1 refresh covers 9 chunks: the rest must be QUEUED, not dropped and not drawn at once")
	terrain.queue_free()


## Draining finishes the block, so the queue is a delay and never a leak.
func test_02_draining_finishes_the_block() -> void:
	var parts: Array = _begin()
	var gs: Node = parts[0]
	var terrain: Node = parts[1]
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	var focus: Vector2i = pgen.path_hexes[pgen.path_hexes.size() / 2]

	terrain.call("refresh_around_hex", focus, 1, true)
	terrain.call("build_all_pending_chunks")
	assert(_pending(terrain).is_empty(), "draining must leave nothing queued")
	assert(_drawn(terrain).size() >= 9,
		"a drained radius-1 refresh must hold all 9 chunks (drew %d)" % _drawn(terrain).size())
	# Every drawn chunk must actually carry the node it claims.
	for cc: Vector2i in _drawn(terrain).keys():
		var node: Node = _drawn(terrain)[cc] as Node
		assert(node != null and node.get_child_count() > 0,
			"chunk %s must hold its MultiMesh layers" % str(cc))
	terrain.queue_free()


## A harness — a capture, a benchmark — must still be able to ask for a complete world in one call.
func test_03_a_harness_can_drain_the_whole_queue_at_once() -> void:
	var parts: Array = _begin()
	var gs: Node = parts[0]
	var terrain: Node = parts[1]
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	var focus: Vector2i = pgen.path_hexes[pgen.path_hexes.size() / 2]

	terrain.call("refresh_around_hex", focus, 2, true)
	assert(not _pending(terrain).is_empty(), "a radius-2 refresh is 25 chunks — far past one frame's budget")
	terrain.call("build_all_pending_chunks")
	assert(_pending(terrain).is_empty(), "build_all_pending_chunks must empty the queue in one call")
	assert(_drawn(terrain).size() >= 25,
		"a drained radius-2 refresh must hold all 25 chunks (drew %d)" % _drawn(terrain).size())
	terrain.queue_free()


## The other half of the report: a growth moves the mapped edge, and the redraw it triggers must queue
## exactly the drawn chunks the new ground landed in — that is the end-of-wave hitch.
func test_04_a_growth_queues_the_chunks_its_new_ground_lands_in() -> void:
	var parts: Array = _begin()
	var gs: Node = parts[0]
	var terrain: Node = parts[1]
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	var reveal: RevealField = gs.get("reveal_field") as RevealField

	# Draw the frontier (the spawn end is where an extension starts from), then grow.
	var frontier: Vector2i = pgen.path_hexes[pgen.path_hexes.size() - 1]
	terrain.call("refresh_around_hex", frontier, 1, true)
	terrain.call("build_all_pending_chunks")
	var drawn_chunks: Dictionary = _drawn(terrain).duplicate()

	var mapped_before: Dictionary = {}
	for h: Vector2i in reveal.revealed_hexes():
		mapped_before[h] = true

	gs.set("current_wave", 10)
	gs.call("debug_force_growth")

	var added_in_drawn: bool = false
	for h: Vector2i in reveal.revealed_hexes():
		if mapped_before.has(h):
			continue
		if drawn_chunks.has(grid.hex_to_chunk(h)):
			added_in_drawn = true
			break
	assert(added_in_drawn,
		"the fixture must actually move the edge inside the drawn block, or this test proves nothing")

	terrain.call("_refresh_reveal_chunks")
	assert(_pending(terrain).is_empty() == false,
		"new ground inside a drawn chunk must be QUEUED for redraw, never rebuilt inside this call")
	assert(_drawn(terrain).size() == drawn_chunks.size(),
		"the reveal refresh must not draw chunks itself (drew %d, was %d)"
			% [_drawn(terrain).size(), drawn_chunks.size()])
	terrain.queue_free()
