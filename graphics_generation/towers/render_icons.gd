extends Node3D
## Renders the authored T1 base of every registered tower to a PNG, so the build palette icon is a
## picture of the ACTUAL model instead of a hand-drawn approximation.
##
## Re-run this whenever a tower base is (re)taken: the icons are generated artifacts, and a stale icon
## against a new model is exactly the silent drift the asset pipeline warns about.
##
## Rendered on the badge's own dark ground (opaque, not transparent) so the icon needs no compositing,
## with the SAME key/ambient as scenes/main.tscn -- read from the scene, never hand-tuned.
## Output: res://assets/generated/icons/tower_<id>.png

const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")

const OUT_DIR := "res://assets/generated/icons/"
const ICON_PX := 256
## Badge background, matching the procedural icon badges in PlaceholderIcons.
const BG := Color(0.10, 0.09, 0.14, 1.0)
## Camera offset along the game's fixed view axis (yaw 45 deg, pitch 35 deg).
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)
const CAM_SIZE := 1.6
const CAM_LOOK := Vector3(0.0, 0.5, 0.0)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var vp := SubViewport.new()
	vp.size = Vector2i(ICON_PX, ICON_PX)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_apply_game_lighting(vp)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 60.0
	cam.size = CAM_SIZE
	vp.add_child(cam)
	cam.position = CAM_LOOK + VIEW_DIR * 8.0
	cam.look_at(CAM_LOOK, Vector3.UP)

	var ids: Array = _AuthoredTowerModels.TOWERS.keys()
	ids.sort()
	for id: String in ids:
		var base: Dictionary = _AuthoredTowerModels.get_base(id)
		if base.is_empty():
			push_error("render_icons: '%s' base did not load -- run again (first run after an import)." % id)
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = base.get("mesh") as ArrayMesh
		if base.get("material") != null:
			mi.material_override = base.get("material") as Material
		vp.add_child(mi)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + "tower_%s.png" % id))
		print("[render_icons] tower_%s.png  %dx%d" % [id, img.get_width(), img.get_height()])
		mi.queue_free()
		await get_tree().process_frame

	get_tree().quit()


func _apply_game_lighting(vp: SubViewport) -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var probe: Node = packed.instantiate()
	var we := probe.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dl := probe.find_child("DirectionalLight3D", true, false) as DirectionalLight3D

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if we != null and we.environment != null:
		var src_env: Environment = we.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = src_env.ambient_light_color
		env.ambient_light_energy = src_env.ambient_light_energy
		env.tonemap_mode = src_env.tonemap_mode
		print("[lighting] ambient=%s e=%.2f tonemap=%d" % [
			str(env.ambient_light_color), env.ambient_light_energy, env.tonemap_mode])
	var wh := WorldEnvironment.new()
	wh.environment = env
	vp.add_child(wh)

	if dl != null:
		var key := DirectionalLight3D.new()
		key.transform = dl.transform
		key.light_color = dl.light_color
		key.light_energy = dl.light_energy
		key.shadow_enabled = true
		vp.add_child(key)
		print("[lighting] key=%s e=%.2f" % [str(dl.light_color), dl.light_energy])
	probe.free()
