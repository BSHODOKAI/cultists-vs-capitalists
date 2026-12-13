## PathView
##
## Renders the committed enemy path as a ROADWAY: one shaped carriageway piece per path hex, laid by
## RoadTileModels from that hex's connections, plus the player's Sanctum landmark at path index 0 and
## the corporate spawn portals at the last index of every lane.
##
## There is deliberately NO direction chevron and NO separate connector ribbon any more. Both existed
## because the road used to be a hex-wide slab of asphalt with a painted arrow on it: a slab carries
## no direction, so the direction had to be drawn, and the slab was per-hex, so the joins between
## hexes had to be bridged by hand. A carriageway built from the hex's EDGES runs continuously
## through the shared edge by construction and bends where the road bends, so it says which way the
## road goes without any marker at all.
class_name PathView
extends Node3D

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _Theme = preload("res://scripts/core/visual_theme_data.gd")
const _PathConstants = preload("res://scripts/path/path_constants.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
## The Sanctum model -- the AI-authored (image-to-3D) rebuild, out of the same pipeline the terrain
## tiles ship from. Prompts, measurements and the traps: `graphics_generation/sanctum/AI_REBUILD.md`
## and `graphics_generation/concepts/sanctum_occupations/README.md`.
##
## Shared with TerrainView, which must know whether it is importable before deciding the base hex's
## ground tile. The Sanctum is ONE hex now -- the cult has seized and defaced a corporate skyscraper,
## so it is a tall single-hex landmark rather than the wide, low, 7-hex compound it replaced.
## `SanctumModel.normalize_footprint` fits it into that one hex at load. The base hex still draws its
## own street-lot tile; see TerrainView.get_hex_tile_archetype.
const SANCTUM_GLB_PATH = "res://assets/generated/models/sanctum_skyscraper_v2.glb"

## The model is normalized into WORLD units at load -- fitted into ONE hex, grounded at Y = 0 and
## centred on the base hex -- so the mount scale is 1. This constant survives as a taste knob and
## because the capture harness reads it; it is no longer a measurement.
const SANCTUM_MODEL_SCALE := 1.00

## Which way the model's ENTRANCE faces, in Godot XZ degrees, BEFORE the mount rotation below.
##
## MEASURED off the asset, and re-measured for EVERY rebuild: a regenerated model puts its entrance
## wherever the generator felt like it, and nothing in the test suite can catch a stale value here.
## tests/test_base_gate_alignment.gd reads this constant and checks it against the road, so it proves
## the SET agrees, never that the number is right. Re-run
## `graphics_generation/sanctum/sources/measure_gate.gd` (repointed at the shipped GLB) and then look
## at the harness's `*_ingame_*` capture, which is the measurement that counts.
##
## The one-hex fit does NOT move it: `SanctumModel` scales UNIFORMLY and the root rotates about Y only,
## so every azimuth is preserved and a bearing read off the raw model still holds after the fit.
const SANCTUM_GATE_MODEL_DEG := 180.0

## Surface maps for the model, derived from its own albedo with the TILE pipeline's tool
## (`graphics_generation/biome_tiles/sources/derive_tile_maps.gd`, same NORMAL_STRENGTH and roughness
## band). The generator bakes one soft albedo and NO surface maps, and a missing normal is the whole of
## the "the walls are very plain, there's no depth to the texture" report: with no normal map a wall is
## a flat slab. It is also half of why the compound read bright -- a surface with no relief takes the
## key light uniformly.
const SANCTUM_NORMAL_MAP := "res://assets/generated/models/sanctum_skyscraper_v2_normal.png"
const SANCTUM_ORM_MAP := "res://assets/generated/models/sanctum_skyscraper_v2_orm.png"

## Pushed above the tiles' 1.0 (they set `normal_scale = 1.0`): this model's walls carry far less
## painted detail for the Sobel to bite on than a district tile does, so the derived relief needs the
## extra gain to read at all.
const SANCTUM_NORMAL_SCALE := 1.6

## The tower's albedo is already cool (dark blue-grey glass against the warm city), so the old
## compound's cooling tint is gone; this only trims the value a hair so the glass does not out-shine
## the city under the key light. The Sanctum earns its prominence from LIGHT and height now -- see the
## lamp rig below -- rather than from being pale.
const SANCTUM_ALBEDO_TINT := Color(0.94, 0.95, 0.99)

## The road surface texture, shared with TerrainView's roadway. The route is drawn as plain asphalt
## that reads under the scene light; it used to run through an unshaded neon shader.
const ASPHALT_TEX := "res://assets/generated/urban_repaired_asphalt.png"

@export var theme_data: VisualThemeData

## One pooled MultiMeshInstance3D per distinct road piece (connection set + variant), for the tarmac
## and for the kerbs/markings. A MultiMesh draws exactly ONE mesh, so unlike the old single-tile
## renderer these buckets cannot share one node with different meshes in them.
var _road_surface_nodes: Dictionary = {}
var _road_detail_nodes: Dictionary = {}
var _surface_material: StandardMaterial3D
var _detail_material: StandardMaterial3D
## Per-district carriageway materials, keyed by biome id (see [method _road_material]). A lane that
## crosses a seam carries both, because the bucket key includes the biome.
var _surface_materials: Dictionary = {}
var _detail_materials: Dictionary = {}
var _base_marker: Node3D
var _spawn_marker: Node3D
var _extra_spawn_markers: Array[Node3D] = []


func _ready() -> void:
	if theme_data == null:
		theme_data = load("res://data/visual_theme.tres") as VisualThemeData
	if theme_data == null:
		theme_data = _Theme.new()

	_surface_material = _make_asphalt_material()
	_detail_material = _make_marking_material()

	_build_markers()


## How far a DISTRICT's road palette pulls the shared carriageway materials away from the city's own
## value, and why it is a pull rather than a setting.
##
## The city is EXACTLY unchanged — strength 0 for the default biome — because the shipped look must not
## be relit for a neighbouring district's benefit (`create-3d-asset` §8: concepts are matched, not
## re-graded). A district gets half the way to its own `road_surface_color`, which is bounded: a chalk
## lakebed's road lightens, a rust belt's darkens, and neither becomes a bright plate or a black band.
##
## The carriageway GEOMETRY stays shared on purpose (straight / bend / terminus / junction, shaped from
## each hex's road edges). Per-district road *shapes* — a canal roadbed, a dirt track with ruts — are the
## deferred follow-up; what a district needs to read at play zoom is its own surface value, and that is
## what a material tint buys.
const DISTRICT_ROAD_TINT_STRENGTH: float = 0.5


## The carriageway material for [param biome_id]: the shared city material when the hex has no district
## (or belongs to the city), else a cached per-district variant of it.
func _road_material(biome_id: String, is_detail: bool) -> StandardMaterial3D:
	if biome_id.is_empty():
		return _detail_material if is_detail else _surface_material
	var cache: Dictionary = _detail_materials if is_detail else _surface_materials
	var cached: Variant = cache.get(biome_id)
	if cached != null:
		return cached as StandardMaterial3D
	var biome: BiomeData = _BiomeLibrary.get_biome(biome_id)
	var mat: StandardMaterial3D = _make_marking_material(biome) if is_detail else _make_asphalt_material(biome)
	cache[biome_id] = mat
	return mat


## The tint a district's palette contributes, as a multiplier on a material whose albedo is otherwise
## white. The default biome gets exactly white, so its road is bit-for-bit the road that shipped.
func _district_road_tint(biome: BiomeData, colour: Color) -> Color:
	if biome == null or biome.id == _BiomeLibrary.get_default_biome().id:
		return Color.WHITE
	return Color.WHITE.lerp(colour, DISTRICT_ROAD_TINT_STRENGTH)


## The kerbs, painted lines and surface wear piece. Flat and UNTEXTURED: on this mesh a vertex colour
## IS the albedo, so the pale kerb and the line paint come out at their true values instead of being
## multiplied down by the dark asphalt texture (mean luminance ~0.29) that the SURFACE piece wears.
## Culling is off because this mesh's kerbs are hand-built triangle strips, and a flipped winding
## must punch a hole in a kerb rather than be culled away as an invisible face.
func _make_marking_material(biome: BiomeData = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.82
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if biome != null:
		# Kerbs and paint share this mesh and differ only by vertex colour, so a district's marking
		# colour tints both — the line takes the hue and the kerb warms with it. One material cannot give
		# a district-coloured line over untouched kerbs; per-district road geometry is the follow-up.
		m.albedo_color = _district_road_tint(biome, biome.road_marking_color)
	return m


## The road SURFACE material: plain asphalt, fully SHADED, so the route reads from its own darker
## asphalt value under the scene light rather than from unshaded colour. An earlier version mixed
## bright vertex colours for guardrails, kerbs and centre dashes through an unshaded shader, which
## made the road the loudest, most neon thing on the board.
func _make_asphalt_material(biome: BiomeData = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.94
	if biome != null:
		m.albedo_color = _district_road_tint(biome, biome.road_surface_color)
	# load() rather than preload(): a missing texture must degrade to an untextured road, not a crash.
	var tex: Texture2D = load(ASPHALT_TEX) as Texture2D
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.9
	return m


func _build_markers() -> void:
	# Player Base Marker (index 0): Lovecraftian obelisk + glowing purple ring
	_base_marker = Node3D.new()
	_base_marker.name = "BaseMarker"
	add_child(_base_marker)

	var base_pedestal := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.72
	cyl.height = 0.35
	base_pedestal.mesh = cyl
	base_pedestal.position = Vector3(0.0, 0.175, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = theme_data.base_marker_color
	ped_mat.emission_enabled = true
	ped_mat.emission = theme_data.base_marker_color * 0.5
	base_pedestal.material_override = ped_mat
	_base_marker.add_child(base_pedestal)

	var sanctum_path: String = SANCTUM_GLB_PATH
	# The Sanctum model is the base's landmark. It is no longer what keeps the base hexes off the
	# floor -- they draw their own ground tiles now -- but a missing import still means the player's
	# own base is missing, and a missing import is not a runtime condition (the GLB ships with the
	# project), so it has to be loud, not silent. Existence is checked WITHOUT a type hint,
	# deliberately: `ResourceLoader.exists(path, "PackedScene")` resolves the type through the
	# editor-only *.import sidecar and can return FALSE for an imported .glb in an exported build,
	# which silently skipped this model.
	if ResourceLoader.exists(sanctum_path):
		var sanctum_scene: PackedScene = load(sanctum_path) as PackedScene
		if sanctum_scene == null:
			push_error("Sanctum model is missing or failed to load: %s. Re-import the GLB."
				% sanctum_path)
		if sanctum_scene != null:
			var sanctum: Node3D = sanctum_scene.instantiate() as Node3D
			# The name is load-bearing: tests/test_base_gate_alignment.gd finds the mounted model by
			# it to read the rotation that actually ships.
			sanctum.name = "Cult Sanctum Compound"
			_base_marker.add_child(sanctum)
			# CameraRig is fixed at yaw 45 / pitch 35 and rotation is disabled, so the camera never
			# orbits: the face at world (+X, +Z) is the only face a player ever sees.
			#
			# The mount is DERIVED, not typed in. The model's gate is rotated onto the direction the
			# committed road leaves the base through (`PathConstants.BASE_EXIT_DIR`, +60 deg) so the
			# road runs IN through the gate rather than out of a wall. That is also the fixed camera's
			# best angle -- 15 deg off its 45 deg axis, against 30 deg for a mount ignoring the path --
			# so aligning with the path costs the read nothing. `SANCTUM_GATE_MODEL_DEG` above holds
			# the half that comes from the asset; tests/test_base_gate_alignment.gd asserts the set.
			# The fit is IMPOSED before anything reads the model. The image-to-3D estimator preserves
			# neither a plan nor a scale -- it rebuilds an organic silhouette from one painting and
			# arrives in arbitrary units -- so the model is fitted uniformly into one hex and grounded
			# here. Azimuths survive that fit, which is what keeps the mount below meaningful: it still
			# aims the entrance the generator cut at the direction the road leaves through.
			if not SanctumModel.normalize_footprint(sanctum):
				push_error("Sanctum footprint normalization failed for %s." % sanctum_path)
			sanctum.scale = Vector3.ONE * SANCTUM_MODEL_SCALE
			sanctum.rotation.y = get_sanctum_mount_rotation()
			apply_sanctum_surface(sanctum)
			# The model's lanterns are painted warm, not lit -- an albedo is not a light source -- so
			# these are what actually sell them. They sit at the lanterns the ASSET has, read off its
			# top-down capture, rather than where the old model's lanterns were: three lights placed
			# for the previous layout ended up in the middle of the court and blew it out orange.
			# They are parented to the MODEL so they inherit its rotation -- an earlier version hung
			# them off the base marker and hand-applied the mount rotation to every position, which
			# meant a light silently detached from its lantern the moment the mount changed. The
			# positions are WORLD offsets divided by the model's scale, because a child's position is
			# expressed in its parent's scaled space and the model node carries that scale.
			# Energies were raised with the tint: the albedo now sits ON the city's value, so the warm
			# pools are what make the player's base findable, which is the job the pale stone used to
			# do badly. They stay tight and warm -- a lantern reading as a pool of light on the stone,
			# not a wash over the compound. Shadows stay off: three shadow-casting omnis cost far more
			# than they earn here.
			var inv_scale: float = 1.0 / SANCTUM_MODEL_SCALE
			# Positioned in POLAR coordinates off the plan centre, relative to the entrance bearing, so
			# a re-measured entrance drags its lamp with it instead of leaving it in the middle of the
			# base -- which is exactly what hand-typed offsets did once already.
			var gate_rad: float = deg_to_rad(SANCTUM_GATE_MODEL_DEG)
			var gate_dir := Vector3(cos(gate_rad), 0.0, sin(gate_rad))
			# The entrance: a warm sodium pool at the lit doorway the road runs in through.
			_add_sanctum_light(sanctum, "SanctumEntranceLight",
				(gate_dir * 0.70 + Vector3(0.0, 0.45, 0.0)) * inv_scale, 2.2, 2.6, 1.7)
			# Mid-height on the facade: the cult's lamps and candlelight washing the defaced glass.
			_add_sanctum_light(sanctum, "SanctumFacadeLight",
				(gate_dir * 0.30 + Vector3(0.0, 1.75, 0.0)) * inv_scale, 1.6, 3.4, 1.4)
			# The one light in the game that is NOT warm: the eldritch violet (DESIGN_BIBLE §6 --
			# Revealed purple, Void violet) burning in the tower's crown, which is what makes the
			# Sanctum legible as the player's from the far end of the board.
			_add_sanctum_light(sanctum, "SanctumCrownLight",
				Vector3(0.0, 3.15, 0.0) * inv_scale, 1.8, 2.6, 1.4, Color(0.62, 0.38, 1.0))
			base_pedestal.hide()

	var base_lbl := Label3D.new()
	base_lbl.text = "CULT SANCTUM [BASE]"
	base_lbl.font_size = 28
	base_lbl.pixel_size = 0.008
	base_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	base_lbl.modulate = Color(0.88, 0.65, 1.0, 1.0)
	base_lbl.position = Vector3(0.0, SanctumModel.TARGET_HEIGHT + 0.6, 0.0)
	_base_marker.add_child(base_lbl)

	# Enemy Spawn Marker (last index): Corporate drop-gate beacon
	_spawn_marker = Node3D.new()
	_spawn_marker.name = "SpawnMarker"
	add_child(_spawn_marker)

	var spawn_gate := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.45
	torus.outer_radius = 0.68
	spawn_gate.mesh = torus
	spawn_gate.position = Vector3(0.0, 0.25, 0.0)
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_color = theme_data.spawn_marker_color
	gate_mat.emission_enabled = true
	gate_mat.emission = theme_data.spawn_marker_color * 0.7
	spawn_gate.material_override = gate_mat
	_spawn_marker.add_child(spawn_gate)

	var spawn_lbl := Label3D.new()
	spawn_lbl.text = "CORP DROP [SPAWN]"
	spawn_lbl.font_size = 28
	spawn_lbl.pixel_size = 0.008
	spawn_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spawn_lbl.modulate = Color(1.0, 0.55, 0.55, 1.0)
	spawn_lbl.position = Vector3(0.0, 1.15, 0.0)
	_spawn_marker.add_child(spawn_lbl)


## Adds one of the compound's lanterns. Warm by default -- the compound is lit by sodium lamps and
## votive candles -- and the only caller that passes another tint is the shaft's eldritch violet.
func _add_sanctum_light(parent: Node3D, light_name: String, pos: Vector3, energy: float,
		omni_range: float, attenuation: float, tint: Color = Color(1.0, 0.62, 0.28)) -> void:
	var light := OmniLight3D.new()
	light.name = light_name
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = omni_range
	light.omni_attenuation = attenuation
	light.shadow_enabled = false
	light.position = pos
	parent.add_child(light)


func _create_spawn_marker_node(marker_name: String, label_text: String, tint_col: Color) -> Node3D:
	var marker := Node3D.new()
	marker.name = marker_name
	add_child(marker)

	var spawn_gate := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.45
	torus.outer_radius = 0.68
	spawn_gate.mesh = torus
	spawn_gate.position = Vector3(0.0, 0.25, 0.0)
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_color = tint_col
	gate_mat.emission_enabled = true
	gate_mat.emission = tint_col * 0.7
	spawn_gate.material_override = gate_mat
	marker.add_child(spawn_gate)

	var spawn_lbl := Label3D.new()
	spawn_lbl.name = "SpawnLabel"
	spawn_lbl.text = label_text
	spawn_lbl.font_size = 28
	spawn_lbl.pixel_size = 0.008
	spawn_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spawn_lbl.modulate = Color(1.0, 0.55, 0.55, 1.0)
	spawn_lbl.position = Vector3(0.0, 1.15, 0.0)
	marker.add_child(spawn_lbl)
	return marker


func refresh_path(path_hexes: Array[Vector2i]) -> void:
	if path_hexes.is_empty():
		refresh_lanes([])
	else:
		refresh_lanes([path_hexes])


## The rotation the Sanctum model is mounted at, in radians about Y. Derived from
## `PathConstants.BASE_EXIT_DIR` rather than typed in, so the mount cannot become a second,
## silently-disagreeing answer to which way the road leaves the base.
##
## Static and public on purpose: the capture harness frames the asset the way the game does, and a
## harness that works out the facing itself is exactly how a capture once showed a facing the game
## never used (RESULTS.md, "Composition pass -- the model was showing the player its back").
static func get_sanctum_mount_rotation() -> float:
	var w: Vector3 = _HexMath.hex_to_world(_PathConstants.BASE_EXIT_DIR, 0.0)
	return deg_to_rad(SANCTUM_GATE_MODEL_DEG) - atan2(w.z, w.x)


## Applies the Sanctum's derived surface maps and its albedo tint to an instantiated model, in place,
## and returns how many distinct materials it rewrote.
##
## Static and public because the capture harness calls it too: a harness that judged the raw GLB would
## be judging a surface the game never draws, which is the mistake this project has already paid for
## twice. It is the same treatment AuthoredTileModels gives every terrain tile -- normal from the
## albedo, ORM for roughness, metallic pinned to 0 because `main.tscn` has no reflection source.
##
## Materials are DUPLICATED rather than edited in place: a GLB's materials are shared by everything
## that imports it, so editing them would tint the next capture, or the next run, too.
static func apply_sanctum_surface(model: Node3D) -> int:
	var normal_tex: Texture2D = load(SANCTUM_NORMAL_MAP) as Texture2D
	var orm_tex: Texture2D = load(SANCTUM_ORM_MAP) as Texture2D
	if normal_tex == null or orm_tex == null:
		push_error("Sanctum surface maps are missing (%s / %s), so the walls will read as flat slabs. "
			% [SANCTUM_NORMAL_MAP, SANCTUM_ORM_MAP]
			+ "Re-derive them from the albedo with "
			+ "graphics_generation/biome_tiles/sources/derive_tile_maps.gd.")
		return 0
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(model, meshes)
	var replacements: Dictionary = {}
	var applied: int = 0
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		for surface: int in range(mi.mesh.get_surface_count()):
			var base := mi.get_active_material(surface) as StandardMaterial3D
			if base == null:
				continue
			var key: int = base.get_instance_id()
			var replacement: StandardMaterial3D = replacements.get(key) as StandardMaterial3D
			if replacement == null:
				replacement = base.duplicate() as StandardMaterial3D
				replacement.albedo_color = base.albedo_color * SANCTUM_ALBEDO_TINT
				replacement.normal_enabled = true
				replacement.normal_texture = normal_tex
				replacement.normal_scale = SANCTUM_NORMAL_SCALE
				replacement.roughness_texture = orm_tex
				replacement.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				replacement.roughness = 1.0
				# No reflection source in main.tscn: a metallic surface renders black.
				replacement.metallic = 0.0
				replacements[key] = replacement
				applied += 1
			mi.set_surface_override_material(surface, replacement)
	return applied


static func _collect_mesh_instances(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_mesh_instances(child, out)


## True when [param h] belongs to the Sanctum's footprint. No road is laid across those hexes at all.
## This is a SEPARATE renderer from TerrainView's ground tiles, which is why fixing the terrain
## archetype alone left road drawing inside the base -- two things draw road here, and the ground tile
## was only one of them. Reads the grid off GameState rather than adding a constructor dependency, the
## same way TerrainView does.
func _is_base_hex(h: Vector2i) -> bool:
	# Only where the compound actually covers the hexes. TerrainView falls back to the base's street lot
	# when the GLB is not importable, and in that state the road has to be drawn over the base as normal
	# -- skipping it would leave the base looking like a gap in the road instead of like a failure.
	# Type-hint-free for the same reason as the model load in _build_markers: a hinted exists()
	# can be false for an imported .glb in an exported build even when the compound IS present,
	# which would lay tarmac straight across the Sanctum's own platform.
	if not ResourceLoader.exists(SANCTUM_GLB_PATH):
		return false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return false
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	if grid == null:
		return false
	return grid.is_base_hex(h)


func refresh_lanes(lanes: Array) -> void:
	for em: Node3D in _extra_spawn_markers:
		if is_instance_valid(em):
			em.visible = false

	var valid_lanes: Array[Array] = []
	for l_var: Variant in lanes:
		if l_var is Array and not (l_var as Array).is_empty():
			valid_lanes.append(l_var as Array)

	if valid_lanes.is_empty():
		_clear_road_buckets()
		_base_marker.visible = false
		_spawn_marker.visible = false
		return

	# --- Which hex EDGES each path hex's road runs through --------------------------------------
	# Read off the LANES, because a hex's road direction is a property of the lane through it, not of
	# the hex. Deduplicated by hex, so a fork's join hex -- where three road edges meet -- draws ONE
	# junction piece rather than one piece per lane passing through it. Recorded as WORLD azimuths
	# rather than direction indices: the grid is pointy-top and never rotates, so the azimuth is
	# exactly the local build angle RoadTileModels wants.
	var conns: Dictionary = {}
	for lane_var: Variant in valid_lanes:
		var lane: Array = lane_var as Array
		for i in range(lane.size()):
			var h: Vector2i = lane[i] as Vector2i
			if _is_base_hex(h):
				continue   # the road stops where the Sanctum's own hex begins
			var dirs: Array = conns.get(h, []) as Array
			var wp: Vector3 = _HexMath.hex_to_world(h, 0.0)
			for j: int in [i - 1, i + 1]:
				if j < 0 or j >= lane.size():
					continue
				var nb: Vector2i = lane[j] as Vector2i
				if nb == h:
					continue
				var step: Vector3 = _HexMath.hex_to_world(nb, 0.0) - wp
				if absf(step.x) < 0.0001 and absf(step.z) < 0.0001:
					continue
				dirs.append(posmod(roundi(rad_to_deg(atan2(step.z, step.x))), 360))
			conns[h] = dirs

	# Sorted, so the buckets -- and therefore the pooled node names -- do not reshuffle between two
	# refreshes of the same road.
	var road_hexes: Array[Vector2i] = []
	for h_var: Variant in conns.keys():
		road_hexes.append(h_var as Vector2i)
	road_hexes.sort()

	# --- One bucket per distinct road piece (connection set + surface variant + DISTRICT) ---------
	# The district is part of the key: a lane crosses seams, so one shape bucket can hold a city hex and
	# a Basin hex, and they must not share a material. The lookup is the hex's OWN district, not the
	# seam's borrowed display biome: the carriageway is one continuous object, and a road that changed
	# colour for a single blended hex would read as a fault rather than as a handover.
	var district_map: DistrictMap = null
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		district_map = gs.get("district_map") as DistrictMap
	var default_biome_id: String = _BiomeLibrary.get_default_biome().id
	var buckets: Dictionary = {}   # key -> Array[Transform3D]
	var pieces: Dictionary = {}    # key -> {surface, detail}
	var biome_of_bucket: Dictionary = {}   # key -> String
	for h: Vector2i in road_hexes:
		var dirs: Array[int] = RoadTileModels.normalize_dirs(conns[h] as Array)
		if dirs.is_empty():
			continue
		var variant: int = RoadTileModels.pick_variant(h)
		var hex_biome_id: String = ""
		if district_map != null:
			hex_biome_id = district_map.district_id_at(h)
		if hex_biome_id == default_biome_id:
			hex_biome_id = ""   # the city: the shipped material, not a tinted copy of it
		var key: String = "%s|%d|%s" % [RoadTileModels.describe_dirs(dirs), variant, hex_biome_id]
		if not pieces.has(key):
			pieces[key] = RoadTileModels.get_road_meshes(dirs, variant)
			buckets[key] = []
			biome_of_bucket[key] = hex_biome_id
		(buckets[key] as Array).append(
			Transform3D(Basis.IDENTITY, _HexMath.hex_to_world(h, 0.0))
		)

	_clear_road_buckets()
	for key: String in pieces.keys():
		var piece: Dictionary = pieces[key] as Dictionary
		var xforms: Array = buckets[key] as Array
		var bucket_biome: String = String(biome_of_bucket.get(key, ""))
		_push_road_bucket(_road_surface_nodes, "RoadSurface", key, _road_material(bucket_biome, false),
			piece["surface"] as ArrayMesh, xforms)
		_push_road_bucket(_road_detail_nodes, "RoadDetail", key, _road_material(bucket_biome, true),
			piece["detail"] as ArrayMesh, xforms)

	var primary_lane: Array = valid_lanes[0]
	_base_marker.visible = true
	_base_marker.global_position = _HexMath.hex_to_world(primary_lane[0] as Vector2i, 0.0)

	_spawn_marker.visible = true
	_spawn_marker.global_position = _HexMath.hex_to_world(primary_lane[primary_lane.size() - 1] as Vector2i, 0.0)

	# Render additional spawn markers for fork lanes (lane 1..N-1)
	for fork_idx in range(1, valid_lanes.size()):
		var fork_lane: Array = valid_lanes[fork_idx]
		var extra_idx: int = fork_idx - 1
		while _extra_spawn_markers.size() <= extra_idx:
			var n_idx: int = _extra_spawn_markers.size() + 2
			var col_m: Color = Color(1.0, 0.52, 0.18, 1.0) if (n_idx % 2 == 0) else Color(0.25, 0.90, 1.0, 1.0)
			var m_node: Node3D = _create_spawn_marker_node(
				"ForkSpawnMarker_%d" % n_idx,
				"CORP DROP #%d [SPAWN]" % n_idx,
				col_m
			)
			_extra_spawn_markers.append(m_node)
		var marker: Node3D = _extra_spawn_markers[extra_idx]
		marker.visible = true
		marker.global_position = _HexMath.hex_to_world(fork_lane[fork_lane.size() - 1] as Vector2i, 0.0)


## Drops every road piece without freeing its node. The nodes are POOLED: a refresh happens on every
## path change -- and a committed extension re-cuts dozens of hexes at once -- so freeing and
## re-creating a MultiMeshInstance3D per piece per refresh would churn the scene tree for meshes that
## are about to be filled again. A pooled node with a null MultiMesh simply draws nothing.
func _clear_road_buckets() -> void:
	for node_var: Variant in _road_surface_nodes.values():
		(node_var as MultiMeshInstance3D).multimesh = null
	for node_var: Variant in _road_detail_nodes.values():
		(node_var as MultiMeshInstance3D).multimesh = null


## Fills one bucket: the pooled MultiMeshInstance3D for [param key] (created on first use) gets a
## MultiMesh over [param mesh] with one instance per transform.
##
## No instance colours: a piece's colours are baked into its own vertices, and the VARIANT is a whole
## different mesh rather than a tint on a shared one, so there is nothing per-instance to set.
func _push_road_bucket(
	pool: Dictionary,
	node_prefix: String,
	key: String,
	mat: Material,
	mesh: ArrayMesh,
	xforms: Array
) -> void:
	var node: MultiMeshInstance3D = pool.get(key) as MultiMeshInstance3D
	if node == null:
		node = MultiMeshInstance3D.new()
		# Indexed rather than named after the key: a Godot node name cannot carry the key's
		# punctuation, and the pool index is stable for as long as the pool is not rebuilt.
		node.name = "%s_%d" % [node_prefix, pool.size()]
		node.material_override = mat
		add_child(node)
		pool[key] = node
	if mesh == null or mesh.get_surface_count() == 0 or xforms.is_empty():
		node.multimesh = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i] as Transform3D)
	node.multimesh = mm
