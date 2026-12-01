extends Node3D
## Capture harness for authored cult TOWERS: renders the base emplacement and every upgrade state from
## the fixed game camera under the GAME's real lighting, so the ladder ("the same tower with a thing
## bolted on") can be judged from PIXELS rather than by eye.
##
## Lighting is READ OUT OF scenes/main.tscn, never hand-tuned — a hand-tuned key once made a whole
## asset pass read amber. The values are printed each run so a capture proves which light produced it.
##
## Each shot draws the hex outline and a 1.5-tall reference pole, so the HEIGHT BUDGET is visible in
## the plate rather than asserted only in a test.
##
## Bump BUILD_TAG on every rebuild: view_image caches by path, so a reused name shows the old shot.

const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _TowerView = preload("res://scripts/world/tower_view.gd")
const _TowerInstance = preload("res://scripts/towers/tower_instance.gd")

const BUILD_TAG := "tower_v5"
## Draw +X (red), +Y (blue) and +Z (green) poles on the first tower, so an anchor can be read off the
## render instead of guessed — the tower's local axes are not obvious from the GLB's numbers.
const SHOW_AXES := false
const OUT_DIR := "res://graphics_generation/towers/captures/"
const TOWER_ID := "hexed_nail_gun"

## Camera offset along the game's fixed view axis (yaw 45 deg, pitch 35 deg).
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)
## The height cap the base + every module state must stay under.
const HEIGHT_CAP := 1.5
const SPACING := 2.2
## World bearings (degrees) the aim sweep trains the tower onto: +X, +Z, -X, -Z.
const AIM_BEARINGS_DEG: Array = [0.0, 90.0, 180.0, 270.0]


func _ready() -> void:
	_apply_game_lighting()

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 400.0
	cam.current = true
	add_child(cam)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# T1, then each branch taken all the way to T4. The exclusive fork means a real tower is ever only
	# ONE of the three columns.
	var states: Array = [
		["t1", []],
		["t2", ["rapid_cycling"]],
		["revT4", ["rapid_cycling", "whispering_nails", "nails_that_remember"]],
		["rigT4", ["rapid_cycling", "drone_feeder", "pneumatic_belt_rig"]],
		["riteT4", ["rapid_cycling", "nail_of_accounting", "the_audit_comes_due"]],
	]

	for i: int in range(states.size()):
		var st: Array = states[i]
		var at := Vector3(float(i) * SPACING, 0.0, 0.0)
		var tower: Node3D = _make_tower(st[1] as Array)
		if tower == null:
			push_error("capture_tower: no authored tower for '%s' -- rerun (first run after import)." % TOWER_ID)
			get_tree().quit()
			return
		tower.position = at
		add_child(tower)
		_add_hex(at)
		if SHOW_AXES and i == 0:
			_add_axes(at)
		_print_state(String(st[0]), tower)

	var row_centre := Vector3(float(states.size() - 1) * SPACING * 0.5, 0.45, 0.0)
	await _shoot(cam, "ladder", row_centre, 13.0, 30.0)
	for i: int in range(states.size()):
		await _shoot(cam, String(states[i][0]), Vector3(float(i) * SPACING, 0.5, 0.0), 2.3, 7.5)

	# Aim sweep: the SAME T1 tower commanded onto four bearings, driven through the real TowerView aim
	# path (not by rotating the node), so the plate proves the training, not just a transform.
	_add_aim_sweep()
	var aim_centre := Vector3(float(AIM_BEARINGS_DEG.size() - 1) * SPACING * 0.5, 0.45, 6.0)
	await _shoot(cam, "aim_sweep", aim_centre, 11.0, 26.0)

	get_tree().quit()


## One T1 tower per bearing, aimed by the real [TowerView] API and snapped (a long step) so the plate
## shows the settled heading rather than a mid-turn frame.
func _add_aim_sweep() -> void:
	var td: TowerData = load("res://data/towers/%s.tres" % TOWER_ID) as TowerData
	if td == null:
		push_error("capture_tower: could not load TowerData for '%s'" % TOWER_ID)
		return
	for i: int in range(AIM_BEARINGS_DEG.size()):
		var inst: TowerInstance = _TowerInstance.new(i, td, Vector2i.ZERO) as TowerInstance
		var view: TowerView = _TowerView.new()
		add_child(view)
		view.setup(inst, null)
		var at := Vector3(float(i) * SPACING, 0.0, 6.0)
		view.position = at
		var deg: float = float(AIM_BEARINGS_DEG[i])
		var dir := Vector3(cos(deg_to_rad(deg)), 0.0, sin(deg_to_rad(deg)))
		view.set_aim_world_position(at + dir * 4.0)
		view.update_combat_status(10.0)
		_add_hex(at)
		print("[%s] aim %.0f deg -> yaw %.1f deg" % [BUILD_TAG, deg, rad_to_deg(view.get_aim_yaw())])


## base + the modules the given node ids imply, exactly as [TowerView] assembles them.
func _make_tower(module_ids: Array) -> Node3D:
	var base: Dictionary = _AuthoredTowerModels.get_base(TOWER_ID)
	if base.is_empty():
		return null
	var root := Node3D.new()
	root.name = "Tower_%s" % TOWER_ID
	var b := MeshInstance3D.new()
	b.name = "Base"
	b.mesh = base.get("mesh") as ArrayMesh
	if base.get("material") != null:
		b.material_override = base.get("material") as Material
	root.add_child(b)
	for node_id: String in module_ids:
		var mod: Dictionary = _AuthoredTowerModels.get_module(TOWER_ID, node_id)
		if mod.is_empty():
			push_error("capture_tower: module '%s' missing." % node_id)
			continue
		var m := MeshInstance3D.new()
		m.name = "mod_%s" % node_id
		m.mesh = mod.get("mesh") as ArrayMesh
		if mod.get("material") != null:
			m.material_override = mod.get("material") as Material
		root.add_child(m)
	return root


## Hex outline (so "does it stay in its hex" is visible) + a 1.5-tall pole (the height cap).
func _add_hex(at: Vector3) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _HexMath.build_hex_ring_mesh(0.866, 0.83)
	ring.position = at + Vector3(0.0, 0.008, 0.0)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.35, 0.75, 1.0, 0.55)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	add_child(ring)

	var pole := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.03, HEIGHT_CAP, 0.03)
	pole.mesh = pm
	pole.position = at + Vector3(0.88, HEIGHT_CAP * 0.5, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.35, 0.35, 0.7)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pole.material_override = pmat
	add_child(pole)


## +X red, +Y blue, +Z green, each a pole at 0.62 along its axis.
func _add_axes(at: Vector3) -> void:
	_axis_pole(at, Vector3(0.62, 0.0, 0.0), Vector3(0.62, 0.02, 0.02), Color(1.0, 0.15, 0.15))
	_axis_pole(at, Vector3(0.0, 0.62, 0.0), Vector3(0.02, 0.62, 0.02), Color(0.25, 0.4, 1.0))
	_axis_pole(at, Vector3(0.0, 0.0, 0.62), Vector3(0.02, 0.02, 0.62), Color(0.2, 1.0, 0.25))


func _axis_pole(at: Vector3, offset: Vector3, size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at + offset
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	mi.material_override = m
	add_child(mi)


func _print_state(tag: String, tower: Node3D) -> void:
	var top := 0.0
	var box := AABB()
	var first := true
	for c: Node in tower.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var a: AABB = mi.mesh.get_aabb()
		a.position += mi.position
		box = a if first else box.merge(a)
		first = false
		top = maxf(top, a.position.y + a.size.y)
	print("[%s] %s: top=%.3f (cap %.2f) half-diag=%.3f" % [
		BUILD_TAG, tag, top, HEIGHT_CAP,
		0.5 * sqrt(box.size.x * box.size.x + box.size.z * box.size.z)])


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
