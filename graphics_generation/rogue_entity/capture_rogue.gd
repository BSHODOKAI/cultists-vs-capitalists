extends Node3D
## Capture harness for the generated Rogue Entity: renders it from the fixed game camera
## angle under the game's real lighting, at several yaws, using the SAME material stack
## EnemyMoverView applies (surface override + magenta occlusion next_pass) so the purple
## sheen and the facing can both be judged from pixels.

const GLB := "res://assets/generated/models/rogue_entity.glb"
const BUILD_TAG := "rogue_v4"
const OUT_DIR := "res://graphics_generation/rogue_entity/captures/"

## Camera sides in WORLD space. The model is placed at _ROGUE_BASE_YAW so its front must
## face -Z: the "minus_z" view (camera on the -Z side, looking back) must show the FACE.
const VIEWS := {
	"minus_z": Vector3(0.0, 1.6, -5.0),   # in front of a -Z-facing creature -> face
	"plus_z": Vector3(0.0, 1.6, 5.0),     # behind it -> back
}


func _ready() -> void:
	var packed: PackedScene = load(GLB) as PackedScene
	if packed == null:
		push_error("capture: failed to load %s -- rerun if first run after reimport." % GLB)
		return

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.near = 0.1
	cam.far = 100.0
	cam.current = true
	add_child(cam)
	var light := DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.95, 0.86)
	light.light_energy = 1.2
	light.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	add_child(light)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.06, 0.05, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.57, 0.5)
	e.ambient_light_energy = 0.62
	e.ssao_enabled = true
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var model: Node3D = packed.instantiate() as Node3D
	model.rotation.y = PI  # _ROGUE_BASE_YAW: front must face -Z
	model.scale = Vector3.ONE * 0.95
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		for surface: int in range(part.mesh.get_surface_count()):
			var original: BaseMaterial3D = part.get_active_material(surface) as BaseMaterial3D
			if original != null:
				part.set_surface_override_material(surface, original.duplicate() as BaseMaterial3D)

	for view_name: String in VIEWS:
		cam.position = VIEWS[view_name]
		cam.look_at(Vector3(0.0, 0.4, 0.0), Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = ProjectSettings.globalize_path(OUT_DIR + "%s_%s.png" % [BUILD_TAG, view_name])
		img.save_png(path)
		print("[%s] wrote %s  modelpx %s" % [BUILD_TAG, path, _model_stats(img)])

	get_tree().quit()


func _model_stats(img: Image) -> String:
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
		return "none"
	var mean: Vector3 = sum / float(n)
	return "%.4f mean(%.3f,%.3f,%.3f)" % [float(n) / float(img.get_width() * img.get_height()), mean.x, mean.y, mean.z]