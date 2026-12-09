extends Node3D
## Capture harness for DISTRICT TRANSITIONS: drives a REAL run (the `GameState` autoload, the real
## `TerrainView` and `PathView`) to several committed growths, then shoots the seam where one district
## meets the next — so "is the transition legible" is answered from pixels rather than from a palette
## diff between two `.tres` files.
##
## It runs the game's own code path on purpose: `GameState.start_new_run()` builds the district map
## (anchored to the run's opening path) and `debug_force_growth()` commits extensions exactly as
## POST_BOSS does, including the reveal refresh. Nothing here re-implements the layout, so a capture
## cannot agree with a design that the game does not actually play.
##
## Lighting is READ OUT OF scenes/main.tscn, never hand-tuned (see capture_tile.gd).
##
## Bump BUILD_TAG on every rebuild: view_image caches by path, so a reused name shows the old shot.

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _TerrainView = preload("res://scripts/world/terrain_view.gd")
const _PathView = preload("res://scripts/world/path_view.gd")

const BUILD_TAG := "districts_v3"
const OUT_DIR := "res://graphics_generation/districts/captures/"

## The run to reproduce. 4242 keeps the same map as the district tests, so a capture and a guard can be
## talking about the same layout.
const RUN_SEED := 4242
## Growths to commit before shooting. Two already puts the frontier beyond the core on most seeds
## (measured: the bias leaves the opening district at growth 0.9 on average); three gives the road a
## district to have moved INTO, and a seam with districts on both sides.
const GROWTHS := 3

## The game's fixed view axis (yaw 45 deg, pitch 35 deg).
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)

## A seam 12-20 hexes from the base needs a wide shot to hold both districts.
const OVERVIEW_SIZE := 36.0
const OVERVIEW_DIST := 50.0


func _ready() -> void:
	_apply_game_lighting()

	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		push_error("capture_districts: GameState autoload missing — is this scene run from the project?")
		get_tree().quit()
		return

	gs.call("start_new_run", RUN_SEED)
	for i in range(GROWTHS):
		gs.call("debug_force_growth")

	var dm: DistrictMap = gs.get("district_map") as DistrictMap
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	if dm == null or reveal == null or pgen == null:
		push_error("capture_districts: the run did not build a district field")
		get_tree().quit()
		return

	var seam: Vector2i = _nearest_seam(dm, reveal)
	var spawn_end: Vector2i = pgen.path_hexes[pgen.path_hexes.size() - 1]
	_report(dm, reveal, pgen, seam)

	var terrain := _TerrainView.new()
	terrain.name = "TerrainView"
	add_child(terrain)
	var path_view := _PathView.new()
	path_view.name = "PathView"
	add_child(path_view)
	# The whole drawn area: a radius wide enough that the camera never leaves built chunks. The view
	# amortizes chunk builds across frames, so a harness shooting a COMPLETE world empties the queue
	# rather than waiting for it.
	for focus: Vector2i in [seam, spawn_end, Vector2i.ZERO]:
		terrain.call("refresh_around_hex", focus, 3, true)
	terrain.call("build_all_pending_chunks")
	path_view.call("refresh_lanes", pgen.lanes)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 400.0
	cam.current = true
	add_child(cam)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# The seam at gameplay-adjacent sizes: this is the frame a player would actually see while pushing
	# a lane into the next district.
	await _shoot(cam, "seam_mid", _HexMath.hex_to_world(seam, 0.0), 20.0, 34.0)
	await _shoot(cam, "seam_close", _HexMath.hex_to_world(seam, 0.0), 11.0, 22.0)
	# The frontier: mapped ground, then the unmapped slab, with the road's end in frame.
	await _shoot(cam, "frontier", _HexMath.hex_to_world(spawn_end, 0.0), 24.0, 38.0)
	# The whole territory, so the place sizes can be judged against each other.
	await _shoot(cam, "territory", _HexMath.hex_to_world(seam, 0.0), OVERVIEW_SIZE, OVERVIEW_DIST)

	get_tree().quit()


## The seam closest to the Sanctum: the first district boundary a lane can reach, and therefore the
## transition the player meets first.
func _nearest_seam(dm: DistrictMap, reveal: RevealField) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d: int = 1 << 30
	var found: bool = false
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			var h := Vector2i(q, r)
			if not reveal.is_revealed(h) or not dm.is_boundary(h) or dm.is_core(h):
				continue
			var d: int = _HexMath.hex_distance(h, Vector2i.ZERO)
			if d < best_d:
				best_d = d
				best = h
				found = true
	return best if found else Vector2i(14, -6)


## The numbers behind the pixels: which districts the run has mapped, and how much of each. A capture
## of a map that is 99% one district argues nothing, and this is how a reader tells.
func _report(dm: DistrictMap, reveal: RevealField, pgen: PathGenerator, seam: Vector2i) -> void:
	var counts: Dictionary = {}
	var revealed: int = 0
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			var h := Vector2i(q, r)
			if not reveal.is_revealed(h):
				continue
			revealed += 1
			var id: String = dm.district_id_at(h)
			counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array[String] = []
	for id: String in counts.keys():
		parts.append("%s=%d" % [id, int(counts[id])])
	parts.sort()
	print("[%s] seed=%d growths=%d lanes=%d path_hexes=%d" % [
		BUILD_TAG, RUN_SEED, GROWTHS, pgen.lanes.size(), pgen.get_all_path_hexes().size()])
	print("[%s] mapped hexes=%d  %s" % [BUILD_TAG, revealed, ", ".join(parts)])
	print("[%s] nearest seam %s is %d hexes from the Sanctum" % [
		BUILD_TAG, str(seam), _HexMath.hex_distance(seam, Vector2i.ZERO)])


func _shoot(cam: Camera3D, tag: String, look: Vector3, size: float, dist: float) -> void:
	cam.size = size
	cam.position = look + VIEW_DIR * dist
	cam.look_at(look, Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(OUT_DIR + "%s_%s.png" % [BUILD_TAG, tag])
	img.save_png(path)
	print("[%s] %s -> %s" % [BUILD_TAG, tag, _stats(img)])


## Mean colour of the non-background pixels: enough to see at a glance that two shots are lit the same
## way and that a palette change actually moved the pixels.
func _stats(img: Image) -> String:
	var sum := Vector3.ZERO
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.r + c.g + c.b <= 0.05:
				continue
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return "no model pixels"
	var mean: Vector3 = sum / float(n)
	return "px=%d mean RGB=(%.3f,%.3f,%.3f)" % [n, mean.x, mean.y, mean.z]


func _apply_game_lighting() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	# Instantiated but NEVER added to the tree, so no gameplay _ready fires.
	var probe: Node = packed.instantiate()
	var we := probe.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dl := probe.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if we != null and we.environment != null:
		var env: Environment = (we.environment as Environment).duplicate() as Environment
		var holder := WorldEnvironment.new()
		holder.environment = env
		add_child(holder)
		print("[lighting] ambient=%s e=%.2f tonemap=%d" % [
			str(env.ambient_light_color), env.ambient_light_energy, env.tonemap_mode])
	if dl != null:
		var key := DirectionalLight3D.new()
		key.transform = dl.transform
		key.light_color = dl.light_color
		key.light_energy = dl.light_energy
		key.shadow_enabled = true
		add_child(key)
		print("[lighting] key=%s e=%.2f" % [str(dl.light_color), dl.light_energy])
	probe.free()
