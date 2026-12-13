extends Node3D
## Capture harness for the authored biome tile KIT: renders every registered tile on its own
## procedural foundation, in a single hex block, from the fixed game camera angle under the GAME's
## real lighting — so value, material and how the tiles read AGAINST EACH OTHER can be judged from
## PIXELS rather than by eye.
##
## Lighting is READ OUT OF scenes/main.tscn, never hand-tuned — a hand-tuned key once made a whole
## asset pass read amber and pointed the work at the wrong fix. The values are printed each run so
## a capture proves which light produced it.
##
## The tile set comes from AuthoredTileModels.TILES, so a newly registered tile is captured without
## touching this file — and a retired model take cannot be captured again by accident.
##
## Bump BUILD_TAG on every rebuild: view_image caches by path, so a reused name shows the old shot.

const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")

const FOUNDATION_PAVING_TEX := "res://assets/generated/uc_plaza_paving.png"
## Diagnostic probes: render the ground tiles ALONE (no foundation) with their own material, plus a
## plain-material variant. This is how the inverted-up-normal bug in the flat image-to-3D ground
## models was found — a uniform bright material still rendered near-black on the pad while the
## benches shaded normally. Off by default; flip it on to re-check a suspicious tile.
const RUN_PROBES := false
const PROBE_IDS: Array = ["street_lot_crosswalk", "street_lot_plaza", "street_lot_utility"]

const BUILD_TAG := "kit_v27"
const OUT_DIR := "res://graphics_generation/biome_tiles/captures/"

## Which district's kit to shoot. EMPTY means "every archetype authored for the default (city) biome",
## which is how this harness has always worked. Set it to a district id (`"cooling_basin"`) to shoot that
## district's kit: its authored tiles, its own ground and pads, under the game's light — and, before its
## models exist, its PROCEDURAL kit, so the "before" state is a capture too rather than a memory.
const BIOME_ID: String = "cooling_basin"

## Camera offset along the game's fixed view axis (yaw 45 deg, pitch 35 deg).
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)

## Columns x rows the kit is laid out on. Urban Center has 12 archetypes = 4 x 3.
const COLS := 4

const OVERVIEW_SIZE := 9.0
const OVERVIEW_DIST := 26.0
## Per-tile close shot: wide enough to include the neighbours the tile actually abuts.
const TILE_SIZE := 3.2
const TILE_DIST := 9.0
## The zoom a player actually uses (`CameraRig`'s orthographic size at the default focus). A kit must
## read as the district HERE, not only in a close-up — the close shot is for material and joints.
const PLAY_ZOOM_SIZE := 18.0


func _ready() -> void:
	_apply_game_lighting()

	var b: BiomeData = _BiomeLibrary.get_biome(BIOME_ID) if not BIOME_ID.is_empty() \
		else _BiomeLibrary.get_default_biome()
	if b == null:
		push_error("capture_tile: no biome '%s' in the library." % BIOME_ID)
		get_tree().quit()
		return
	var chunk_mat := _chunk_material()
	var found_mat := _foundation_material()

	# A kit is the archetypes authored FOR this biome. When a district has no authored tiles yet, this
	# falls back to its own procedural kit (ground + pads from its variant lists), so the harness always
	# shows the district as the game currently draws it.
	var ids: Array = []
	for id: String in _AuthoredTileModels.TILES.keys():
		if _AuthoredTileModels.is_authored_for_biome(id, b.id):
			ids.append(id)
	if ids.is_empty():
		ids.append_array(b.district_types)
		ids.append_array(b.unbuildable_variants)
		ids.append_array(b.street_lot_variants)
		ids.append(_BiomeTileModels.DISTRICT_GROUND_ARCHETYPE)
	ids.sort()
	print("[%s] biome '%s': %d archetype(s)" % [BUILD_TAG, b.id, ids.size()])

	var placements: Dictionary = {}   # archetype_id -> Vector3 world position
	for i: int in range(ids.size()):
		var id: String = ids[i]
		var row: int = int(floor(float(i) / float(COLS)))
		var hex := Vector2i(i % COLS, row)
		var at: Vector3 = _HexMath.hex_to_world(hex, 0.0)
		placements[id] = at

		var entry: Dictionary = _AuthoredTileModels.get_entry(id, b.id)
		if entry.is_empty() and _AuthoredTileModels.is_authored_for_biome(id, b.id):
			push_error("capture_tile: '%s' failed to load -- rerun (the first run after an import)." % id)
			continue

		# Ground: the tile's OWN declared foundation, so a foundation that is missing or wrong shows
		# up here rather than silently leaving a hole under the model. An unauthored (procedural) tile
		# draws its whole self through the chunk material below, so it needs no base.
		var found_id: String = String(entry.get("foundation", ""))
		if not found_id.is_empty():
			var base := MeshInstance3D.new()
			base.name = "base_%s" % id
			base.mesh = _BiomeTileModels.get_tile_mesh(b, found_id, false)
			base.material_override = _material_for(found_id, chunk_mat, found_mat)
			base.position = at
			add_child(base)

		var bld := MeshInstance3D.new()
		bld.name = "tile_%s" % id
		if entry.is_empty():
			bld.mesh = _BiomeTileModels.get_tile_mesh(b, id, false)
			bld.material_override = _material_for(id, chunk_mat, found_mat)
		else:
			bld.mesh = entry.get("mesh") as ArrayMesh
			var m: Material = entry.get("material") as Material
			if m != null:
				bld.material_override = m
		bld.position = at
		add_child(bld)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 400.0
	cam.current = true
	add_child(cam)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# Whole-kit view: the one shot that answers "does this read as a city".
	var rows: int = int(ceil(float(ids.size()) / float(COLS)))
	var centre := Vector3(float(COLS - 1) * 0.87 * 0.5, 0.3, float(rows - 1) * 0.75)
	await _shoot(cam, "overview", centre, OVERVIEW_SIZE, OVERVIEW_DIST)

	# The PLAY-ZOOM shot: the default orthographic size a player runs the game at. A kit that only reads
	# in a close-up has not read. Distance is scaled with the size so the kit fills the same portion of
	# the frame; the camera angle never changes.
	await _shoot(cam, "playzoom", centre,
		PLAY_ZOOM_SIZE, OVERVIEW_DIST * (PLAY_ZOOM_SIZE / OVERVIEW_SIZE))

	# One close shot per tile, centred on it, neighbours in frame.
	for id: String in placements.keys():
		var at: Vector3 = placements[id]
		await _shoot(cam, id, at + Vector3(0.0, 0.35, 0.0), TILE_SIZE, TILE_DIST)

	# PROBE (diagnostic): the ground tiles ALONE, no foundation under them. Separates "this model is
	# dark" from "this model reads dark against its neighbours", and the plain-material variant
	# separates the mesh from its material.
	var probes: Array = PROBE_IDS if RUN_PROBES else []
	for i: int in range(probes.size()):
		var id: String = probes[i]
		var pe: Dictionary = _AuthoredTileModels.get_entry(id)
		if pe.is_empty():
			continue
		var at := Vector3(6.0, 0.0, 10.0 + float(i) * 3.0)
		var pair: Array = ["own"]
		for variant: String in pair:
			var mi := MeshInstance3D.new()
			mi.mesh = pe.get("mesh") as ArrayMesh
			if variant == "own":
				mi.material_override = pe.get("material") as Material
			else:
				var pm := StandardMaterial3D.new()
				pm.albedo_color = Color(0.8, 0.8, 0.8)
				pm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.material_override = pm
			mi.position = at
			add_child(mi)
			await _shoot(cam, "probe_%s_%s" % [id, variant],
				at + Vector3(0.0, 0.1, 0.0), 2.0, 6.0)

	get_tree().quit()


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


## Mirrors TerrainView's routing exactly, so a capture shows what the game draws: the authored ground
## bases are painted with the triplanar paving, and anything else falls back to the untextured chunk
## material.
func _material_for(found_id: String, chunk_mat: StandardMaterial3D, found_mat: StandardMaterial3D) -> StandardMaterial3D:
	if found_id == "block_foundation" or found_id == "street_foundation":
		return found_mat
	return chunk_mat


func _foundation_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.86
	m.albedo_texture = load(FOUNDATION_PAVING_TEX) as Texture2D
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.15
	m.albedo_color = Color(1.35, 1.34, 1.32)   # must mirror TerrainView._foundation_material
	return m


## The procedural tiles' material (vertex colours as albedo), untinted, matching TerrainView.
func _chunk_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.72
	return m


func _apply_game_lighting() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	# Instantiated but NEVER added to the tree, so no gameplay _ready fires.
	var probe: Node = packed.instantiate()
	var we := probe.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dl := probe.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if we != null and we.environment != null:
		var env: Environment = (we.environment as Environment).duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK   # so the stats measure model pixels only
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
	return "model_px=%d mean RGB=(%.3f,%.3f,%.3f) R/B=%.2f" % [
		n, mean.x, mean.y, mean.z, mean.x / maxf(mean.z, 0.001)]
