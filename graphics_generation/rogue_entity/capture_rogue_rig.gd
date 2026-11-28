extends Node3D
## Capture harness for the RIGGED Rogue Entity. Plays a clip and renders several frames at
## different times so the deformation can be judged, from the fixed game camera angle.
const GLB := "res://assets/generated/models/rogue_entity_rigged.glb"
const BUILD_TAG := "rig_v3"
const OUT_DIR := "res://graphics_generation/rogue_entity/captures/"
const CLIP := "lurch"
const TIMES := [0.0, 0.4, 0.8, 1.2]


func _ready() -> void:
	var packed: PackedScene = load(GLB) as PackedScene
	if packed == null:
		push_error("capture: failed to load %s -- rerun if first run after reimport." % GLB)
		return
	var model: Node3D = packed.instantiate() as Node3D
	model.rotation.y = PI
	model.scale = Vector3.ONE * 0.95
	add_child(model)

	var mat: StandardMaterial3D = load("res://graphics_generation/rogue_entity/rogue_entity_material.tres") as StandardMaterial3D
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in range(part.mesh.get_surface_count()):
			part.set_surface_override_material(surface, mat)

	var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	ap.play(CLIP)
	ap.pause()

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.near = 0.1
	cam.far = 100.0
	cam.current = true
	add_child(cam)
	var az: float = deg_to_rad(45.0)
	var el: float = deg_to_rad(35.0)
	cam.position = Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)) * 12.0
	cam.look_at(Vector3(0.0, 0.45, 0.0), Vector3.UP)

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

	for t: float in TIMES:
		ap.seek(t, true)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = ProjectSettings.globalize_path(OUT_DIR + "%s_%s_t%03d.png" % [BUILD_TAG, CLIP, int(t * 100.0)])
		img.save_png(path)
		print("[%s] wrote %s" % [BUILD_TAG, path])

	get_tree().quit()