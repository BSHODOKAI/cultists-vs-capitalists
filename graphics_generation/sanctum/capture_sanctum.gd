class_name SpikeSanctumCapture
extends Node3D

## Renders the shipped Cult Sanctum -- the single-hex, tall, occupied skyscraper -- in isolation, lit
## the way the game lights it, so a capture shows the asset's real form AND facing.
##
## Bump BUILD_TAG on every rebuild: `view_image` caches by path, so a reused name shows the previous
## picture.
##
## Lighting is READ out of `main.tscn` rather than hardcoded. An earlier revision used a warm amber key
## at 1.7 with ACES, which made every capture read amber and nearly sent a whole asset pass off
## repainting textures to fix a bug that existed only in the harness. Judge the asset under the light
## the game uses.
##
## The ANGLE SWEEP is the measurement. The camera sits level at the model's mid-height looking at it,
## so the face pointing at world +Z is the one it sees; a shot at `angle_XXX` rotates the model by XXX
## degrees, and the entrance faces the camera when `entrance_azimuth - angle == 90`. Read the entrance
## off that sweep, set `PathView.SANCTUM_GATE_MODEL_DEG` to it, then confirm on the `ingame` shot.
const BUILD_TAG := "v66"

const MODEL_PATH := PathView.SANCTUM_GLB_PATH


func _ready() -> void:
	# Pull the real Environment and DirectionalLight3D out of main.tscn. Instantiating WITHOUT adding
	# to the tree means no gameplay _ready fires.
	var game_root: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var ref_env: Environment = (game_root.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	var ref_light: DirectionalLight3D = game_root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D

	var env: Environment = ref_env.duplicate() as Environment
	env.background_color = Color(0.07, 0.06, 0.10)
	env.ambient_light_energy = ref_env.ambient_light_energy
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var key: DirectionalLight3D = DirectionalLight3D.new()
	add_child(key)
	key.transform = ref_light.transform
	key.light_color = ref_light.light_color
	key.light_energy = ref_light.light_energy
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 40.0
	print("key light: color=%s energy=%.2f | ambient=%s energy=%.2f | tonemap=%d" % [
		ref_light.light_color, ref_light.light_energy,
		env.ambient_light_color, env.ambient_light_energy, env.tonemap_mode])
	game_root.free()

	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	var dir: String = ProjectSettings.globalize_path("res://graphics_generation/sanctum/captures")
	DirAccess.make_dir_recursive_absolute(dir)

	var packed: PackedScene = load(MODEL_PATH) as PackedScene
	assert(packed != null, "capture: could not load %s" % MODEL_PATH)
	var model: Node3D = packed.instantiate() as Node3D
	add_child(model)

	# Judge what the game DRAWS: normalized into one hex, with the shipped tint + normal/ORM.
	if not SanctumModel.normalize_footprint(model):
		push_error("capture: normalize_footprint refused %s" % MODEL_PATH)
	print("  applied the shipped surface to %d material(s)" % PathView.apply_sanctum_surface(model))

	var box: AABB = _world_aabb(model)
	var cy: float = box.get_center().y
	var w: float = maxf(box.size.x, box.size.z)
	var h: float = box.size.y
	print("  model AABB size=%s  height=%.2f  width=%.2f" % [str(box.size), h, w])

	# 1) Gameplay distance / close, from the game's own fixed camera: yaw 45, pitch 35.
	var dist: float = 10.0
	camera.rotation_degrees = Vector3(-35.0, 45.0, 0.0)
	camera.position = Vector3(dist * cos(deg_to_rad(35.0)) * sin(deg_to_rad(45.0)),
		cy + dist * sin(deg_to_rad(35.0)), dist * cos(deg_to_rad(35.0)) * cos(deg_to_rad(45.0)))
	camera.look_at(Vector3(0.0, cy, 0.0))
	for zi: int in 2:
		camera.size = [h * 1.6, h * 3.4][zi]
		await _shoot(dir, "%s_ingame_%s" % [BUILD_TAG, "close" if zi == 0 else "mid"])

	# 2) Straight down: the plan, and whether the base stays inside its hex.
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	camera.position = Vector3(0.0, h * 2.0, 0.001)
	camera.look_at(Vector3.ZERO)
	camera.size = w * 1.7
	await _shoot(dir, "%s_top_down" % BUILD_TAG)

	# 3) The ANGLE SWEEP: level camera at mid-height, model rotated in 45-degree steps.
	camera.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	camera.position = Vector3(0.0, cy, w * 2.2)
	camera.look_at(Vector3(0.0, cy, 0.0))
	camera.size = maxf(h, w) * 1.35
	for angle: int in range(0, 360, 45):
		model.rotation_degrees.y = angle
		await _shoot(dir, "%s_angle_%03d" % [BUILD_TAG, angle])

	# 4) The view the player actually gets: the mount the game applies (read from PathView, so this
	# and the game cannot disagree about which way the entrance ends up facing).
	model.rotation.y = PathView.get_sanctum_mount_rotation()
	camera.rotation_degrees = Vector3(-35.0, 45.0, 0.0)
	camera.position = Vector3(
		dist * cos(deg_to_rad(35.0)) * sin(deg_to_rad(45.0)),
		cy + dist * sin(deg_to_rad(35.0)),
		dist * cos(deg_to_rad(35.0)) * cos(deg_to_rad(45.0)))
	camera.look_at(Vector3(0.0, cy, 0.0))
	camera.size = h * 1.6
	await _shoot(dir, "%s_mounted_ingame" % BUILD_TAG)
	print("  GATE_MODEL_DEG=%.1f  mount=%.1f deg" % [
		PathView.SANCTUM_GATE_MODEL_DEG, rad_to_deg(PathView.get_sanctum_mount_rotation())])


func _world_aabb(root: Node) -> AABB:
	var aabb := AABB()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as Node3D).visible:
			var mi := n as MeshInstance3D
			var w: AABB = _chain(mi) * mi.mesh.get_aabb()
			aabb = w if first else aabb.merge(w)
			first = false
		for c: Node in n.get_children():
			stack.append(c)
	return aabb


func _chain(n: Node3D) -> Transform3D:
	var t: Transform3D = n.transform
	var cur: Node = n.get_parent()
	while cur != null and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _shoot(dir: String, filename: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print(filename, ".png: ", get_viewport().get_texture().get_image().save_png(dir.path_join(filename + ".png")))
