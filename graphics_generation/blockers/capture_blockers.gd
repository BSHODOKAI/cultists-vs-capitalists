extends Node3D
## Capture harness for The Congregation's authored BLOCKER mobs: the four branch models at true scale,
## and the mobs as the game actually draws them -- standing on their station hex BESIDE the tower that
## summons them, with a martyr wraith over the lane.
##
## Lighting is READ OUT OF `scenes/main.tscn`, never hand-tuned (a hand-tuned key once made a whole
## asset pass read amber), and the values are printed each run so a capture proves which light produced
## it. Each shot draws the hex outline and a 1.5-tall reference pole, so the unit budget is visible in
## the plate rather than asserted only in a test.
##
## The in-context shot builds a REAL [TowerView] on a real [TowerInstance] and stands the blockers on a
## real hex, so the plate shows the arrangement the game produces, not a mock-up.
##
## Bump BUILD_TAG on every rebuild: view_image caches by path, so a reused name shows the old shot.

const _AuthoredBlockerModels = preload("res://scripts/world/authored_blocker_models.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _TowerView = preload("res://scripts/world/tower_view.gd")
const _TowerInstance = preload("res://scripts/towers/tower_instance.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")

const BUILD_TAG := "blocker_v1"
## Draw +X (red), +Y (blue) and +Z (green) poles beside the first mob. A blocker is a STATIONARY token
## built to face the camera, so the axes are how that claim is read off a render rather than assumed.
const SHOW_AXES := true
const OUT_DIR := "res://graphics_generation/blockers/captures/"

## Camera offset along the game's fixed view axis (yaw 45 deg, pitch 35 deg).
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)
const HEIGHT_CAP := 1.5
## How far apart the branch mobs stand, along X. Two units clears the 0.65-wide widest mob.
const SPACING := 1.0
const BRANCH_LABELS: Array = ["SHARED", "REVEALED", "RIGGED", "RITE"]


func _ready() -> void:
	_apply_game_lighting()

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.02
	cam.far = 400.0
	cam.current = true
	add_child(cam)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# 1. The four branch mobs, side by side at true scale.
	for i: int in range(BRANCH_LABELS.size()):
		var at := Vector3(float(i) * SPACING, 0.0, 0.0)
		_add_blocker(i, at, "Blocker_%s" % String(BRANCH_LABELS[i]))
		_add_hex(at)
		if SHOW_AXES and i == 0:
			_add_axes(at)
		_print_token(String(BRANCH_LABELS[i]))
	await _shoot(cam, "blockers_branches", Vector3(float(BRANCH_LABELS.size() - 1) * SPACING * 0.5, 0.22, 0.0), 4.6, 10.0)
	await _shoot(cam, "blockers_closeup", Vector3(1.35, 0.20, 0.0), 1.5, 4.0)

	# 2. The mobs on their station hex, beside the towers that summon them, with a martyr wraith.
	var plain := Vector2i(2, 0)
	var picket := Vector2i(0, 2)
	_add_congregation_at(plain, _UpgradeNode.Branch.SHARED, [])
	_add_congregation_at(picket, _UpgradeNode.Branch.RIGGED, ["bigger_flock", "picket_line", "union_strike"])
	_add_station_ring(_HexMath.hex_to_world(plain + Vector2i(0, 1), 0.0))
	_add_station_ring(_HexMath.hex_to_world(picket + Vector2i(0, 1), 0.0))
	var mid := (_HexMath.hex_to_world(plain, 0.0) + _HexMath.hex_to_world(picket, 0.0)) * 0.5
	await _shoot(cam, "blockers_in_context", mid + Vector3(0.0, 0.22, 0.0), 7.4, 16.0)

	get_tree().quit()


## One mob token, mounted exactly as `TowerView` mounts it: the registry mesh + the shared branch
## material. `name` is what `_print_token` reads back, so the numbers come from the plate's own nodes.
func _add_blocker(branch: int, at: Vector3, node_name: String) -> void:
	var entry: Dictionary = _AuthoredBlockerModels.get_blocker(branch)
	if entry.is_empty():
		push_error("capture_blockers: no authored blocker for branch %d" % branch)
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = entry["mesh"] as ArrayMesh
	mi.material_override = entry.get("material") as Material
	mi.position = at
	add_child(mi)


## A real TowerView on a real TowerInstance, with its blockers stood on the next hex along -- the way
## the sim arranges them -- plus one martyr wraith drifting over the lane.
func _add_congregation_at(hex: Vector2i, branch: int, upgrade_ids: Array) -> void:
	var td: TowerData = load("res://data/towers/the_congregation.tres") as TowerData
	if td == null:
		push_error("capture_blockers: could not load the_congregation TowerData")
		return
	var inst := _TowerInstance.new(1, td, hex) as TowerInstance
	var node_ids: Array[String] = []
	for id: String in upgrade_ids:
		node_ids.append(id)
	inst.unlocked_upgrade_ids = node_ids
	inst.branch = branch
	if branch != _UpgradeNode.Branch.SHARED:
		inst.tier = 3
	var station: Vector2i = hex + Vector2i(0, 1)
	for i: int in range(3):
		inst.active_blockers.append({
			"id": i + 1, "hp": 60.0, "max_hp": 60.0, "hex": station, "engaged_unit_id": -1,
		})
	inst.active_ghosts.append({"remaining": 6.0, "dps": 10.0, "hex": station})

	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(inst, null)
	view.position = _HexMath.hex_to_world(hex, 0.0)
	view.update_combat_status(0.0)


func _add_station_ring(at: Vector3) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _HexMath.build_hex_ring_mesh(0.866, 0.83)
	ring.position = at + Vector3(0.0, 0.008, 0.0)
	ring.material_override = _unshaded(Color(0.35, 0.75, 1.0, 0.55))
	add_child(ring)


func _print_token(label: String) -> void:
	var mi: MeshInstance3D = null
	for c: Node in get_children():
		if c is MeshInstance3D and String(c.name) == "Blocker_%s" % label:
			mi = c as MeshInstance3D
	if mi == null or mi.mesh == null:
		push_error("capture_blockers: token '%s' is not in the scene" % label)
		return
	var box: AABB = mi.mesh.get_aabb()
	print("[%s] %s: height=%.3f (budget 0.35-0.70, hex cap %.2f) half-diag=%.3f" % [
		BUILD_TAG, label, box.size.y, HEIGHT_CAP,
		0.5 * sqrt(box.size.x * box.size.x + box.size.z * box.size.z)])


## Hex outline (the unit's footprint) + a 1.5-tall pole (the height cap).
func _add_hex(at: Vector3) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _HexMath.build_hex_ring_mesh(0.866, 0.83)
	ring.position = at + Vector3(0.0, 0.008, 0.0)
	ring.material_override = _unshaded(Color(0.35, 0.75, 1.0, 0.55))
	add_child(ring)

	var pole := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.02, HEIGHT_CAP, 0.02)
	pole.mesh = pm
	pole.position = at + Vector3(0.42, HEIGHT_CAP * 0.5, 0.0)
	pole.material_override = _unshaded(Color(1.0, 0.35, 0.35, 0.7))
	add_child(pole)


## +X red, +Y blue, +Z green -- kept short, because a blocker is a fifth of a tower's height.
func _add_axes(at: Vector3) -> void:
	_axis_pole(at, Vector3(0.30, 0.0, 0.0), Vector3(0.30, 0.012, 0.012), Color(1.0, 0.15, 0.15))
	_axis_pole(at, Vector3(0.0, 0.30, 0.0), Vector3(0.012, 0.30, 0.012), Color(0.25, 0.4, 1.0))
	_axis_pole(at, Vector3(0.0, 0.0, 0.30), Vector3(0.012, 0.012, 0.30), Color(0.2, 1.0, 0.25))


func _axis_pole(at: Vector3, offset: Vector3, size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at + offset
	mi.material_override = _unshaded(col)
	add_child(mi)


func _unshaded(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _shoot(cam: Camera3D, tag: String, look: Vector3, size: float, dist: float) -> void:
	cam.size = size
	cam.position = look + VIEW_DIR * dist
	cam.look_at(look, Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "%s_%s.png" % [BUILD_TAG, tag]))
	print("[%s] %s -> %s" % [BUILD_TAG, tag, _stats(img)])


func _apply_game_lighting() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var probe: Node = packed.instantiate()
	var we := probe.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dl := probe.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if we != null and we.environment != null:
		var env: Environment = (we.environment as Environment).duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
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


func _stats(img: Image) -> String:
	var sum := Vector3.ZERO
	var n := 0
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.r + c.g + c.b <= 0.05:
				continue
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return "no model pixels"
	var mean: Vector3 = sum / float(n)
	return "model_px=%d mean RGB=(%.3f,%.3f,%.3f) R/B=%.2f" % [
		n, mean.x, mean.y, mean.z, mean.x / maxf(mean.z, 0.001)]
