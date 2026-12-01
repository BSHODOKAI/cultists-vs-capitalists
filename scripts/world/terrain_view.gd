## TerrainView
##
## Lazily renders hex terrain chunks around the camera using the active [BiomeData]
## (defaulting to the "urban_center" biome):
##   • Unbuildable (BLOCKED) tiles -> Skyscrapers (4 high-rise architectural variants)
##   • Buildable tiles -> Urban Districts (Commercial, Industrial, Residential, Plaza)
##   • Tower-occupied tiles -> Cleared Street Lots (buildings removed, leaving street,
##     curb, crosswalk, manhole, and perimeter street furniture beneath the tower)
##   • Path tiles -> Recessed urban avenue roadway
class_name TerrainView
extends Node3D

const _C = preload("res://scripts/path/path_constants.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _Theme = preload("res://scripts/core/visual_theme_data.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")

## Seamless paving texture for the authored tiles' constructed plaza base.
const FOUNDATION_PAVING_TEX := "res://assets/generated/uc_plaza_paving.png"

@export var theme_data: VisualThemeData
@export var biome_data: BiomeData

## Maps chunk_coord (Vector2i) -> Node3D container holding MultiMeshInstance3D layers
var _chunk_nodes: Dictionary = {}
var _chunk_material: StandardMaterial3D
var _road_material: StandardMaterial3D
var _foundation_material: StandardMaterial3D
var _last_center_chunk: Vector2i = Vector2i(999999, 999999)
var is_build_mode_dimmed: bool = false
const BUILD_MODE_TILESET_ALPHA: float = 0.45


func _ready() -> void:
	if theme_data == null:
		theme_data = load("res://data/visual_theme.tres") as VisualThemeData
	if theme_data == null:
		theme_data = _Theme.new()
	if biome_data == null:
		biome_data = _BiomeLibrary.get_default_biome()

	_chunk_material = StandardMaterial3D.new()
	_chunk_material.vertex_color_use_as_albedo = true
	_chunk_material.roughness = 0.72

	_road_material = StandardMaterial3D.new()
	_road_material.vertex_color_use_as_albedo = true
	_road_material.roughness = 0.88
	# load() rather than preload(): a missing/un-imported texture must degrade to an untextured
	# road, not turn into a parse error that takes the entire terrain view out of the scene.
	_road_material.albedo_texture = load("res://assets/generated/urban_repaired_asphalt.png") as Texture2D
	_road_material.uv1_triplanar = true
	_road_material.uv1_world_triplanar = true
	_road_material.uv1_scale = Vector3.ONE * 0.8

	# The authored tiles' plaza base: same triplanar trick as the road (these meshes carry no UVs),
	# and the same degrade-don't-crash load rule.
	_foundation_material = StandardMaterial3D.new()
	_foundation_material.vertex_color_use_as_albedo = true
	_foundation_material.roughness = 0.86
	_foundation_material.albedo_texture = load(FOUNDATION_PAVING_TEX) as Texture2D
	_foundation_material.uv1_triplanar = true
	_foundation_material.uv1_world_triplanar = true
	_foundation_material.uv1_scale = Vector3.ONE * 1.15
	# The paving is a mid-dark texture; lifted a little so the plaza sits at its neighbours' value
	# instead of reading as a dark patch among them.
	_foundation_material.albedo_color = Color(1.35, 1.34, 1.32)


## Lowers the opacity of urban buildings/skyscrapers while in tower-placement build mode
## so the construction ghost and hex grid are effortless to see.
func set_build_mode_active(active: bool) -> void:
	is_build_mode_dimmed = active
	if _chunk_material != null:
		if active:
			_chunk_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_chunk_material.albedo_color = Color(0.75, 0.80, 0.88, BUILD_MODE_TILESET_ALPHA)
		else:
			_chunk_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_chunk_material.albedo_color = Color.WHITE
	_apply_build_dim_to_authored()


## Authored tiles carry their own material, so they cannot ride _chunk_material's transparency.
## GeometryInstance3D.transparency fades the whole instance instead, keeping them consistent with
## the dimmed procedural tiles while a tower is being placed.
##
## The live chunk children are walked rather than a cached list: a rebuilt chunk queue_frees its
## tiles immediately, so a retained reference would be a freed instance by the next toggle (and
## assigning one to a typed loop variable is a runtime error, not just a stale read).
func _apply_build_dim_to_authored() -> void:
	var t: float = (1.0 - BUILD_MODE_TILESET_ALPHA) if is_build_mode_dimmed else 0.0
	for key: Vector2i in _chunk_nodes.keys():
		var chunk: Variant = _chunk_nodes[key]
		if not is_instance_valid(chunk):
			continue
		for child: Node in (chunk as Node).get_children():
			if child is MultiMeshInstance3D and child.has_meta("authored_tile"):
				(child as MultiMeshInstance3D).transparency = t


## Rebuilds only the chunk containing [param hex] (used when a single tower is placed or sold).
func refresh_hex(hex: Vector2i) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or gs.get("hex_grid") == null or gs.get("path_generator") == null:
		return
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	if _chunk_nodes.is_empty():
		refresh_around_hex(hex, 1, true)
		return
	var cc: Vector2i = grid.hex_to_chunk(hex)
	grid.ensure_chunk(cc)
	_build_or_update_chunk(cc, grid, pgen)


func clear_all_chunks() -> void:
	for chunk_node: Node in _chunk_nodes.values():
		if is_instance_valid(chunk_node):
			chunk_node.queue_free()
	_chunk_nodes.clear()
	_last_center_chunk = Vector2i(999999, 999999)


## Returns the active BiomeData (from GameState if available, else local biome_data).
func get_active_biome() -> BiomeData:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.get("active_biome") != null:
		return gs.get("active_biome") as BiomeData
	if biome_data == null:
		biome_data = _BiomeLibrary.get_default_biome()
	return biome_data


## Resolves the exact tile archetype ID for [param hex] given current grid/path/tower state:
##   • Path hex -> "road_tile"
##   • Blocked (unbuildable) hex -> skyscraper variant ("skyscraper_*")
##   • Tower-occupied hex -> cleared street lot ("street_lot_*", buildings removed)
##   • Open buildable/urban hex -> urban district ("*_district")
func get_hex_tile_archetype(hex: Vector2i, grid: HexGrid, _pgen: PathGenerator = null) -> String:
	var b: BiomeData = get_active_biome()
	# The Sanctum's footprint draws NO ground tile at all, and this check comes BEFORE the path check:
	# the path runs into the base hexes, and its road tile must not be drawn across the compound's
	# platform. The platform covers all seven base hexes exactly (radius 1.005 hexes against a hex of
	# 1.0), so omitting the tile is invisible from every angle -- except through the stairwell, where a
	# ground tile would floor the pit at sea level and hide the descent. The platform IS the ground
	# here, and the pit may go below z=0 because the height cap only counts what is above it.
	if grid.is_base_hex(hex):
		# The compound's platform covers all seven base hexes exactly, so omitting the ground tile is
		# invisible from every angle -- except through the stairwell, where a lot would floor the pit at
		# sea level and hide the descent. That is only true while the model is actually importable,
		# though: with the GLB missing, omitting the tile leaves a HOLE IN THE WORLD. So the base falls
		# back to its street lot instead. Checked directly rather than through a flag set by PathView,
		# so there is no ordering dependency on which of the two loads first.
		# Type-hint-free on purpose: `exists(path, "PackedScene")` can be false for an imported .glb
		# in an exported build even when the scene is present, which would draw a ground tile the
		# model is meant to replace.
		if ResourceLoader.exists(PathView.SANCTUM_GLB_PATH):
			return ""
		return b.pick_street_lot_variant(grid.run_seed, hex)
	if grid.is_path_hex(hex):
		return "road_tile"
	if grid.is_blocked(hex):
		return b.pick_unbuildable_variant(grid.run_seed, hex)
	if grid.is_tower_occupied(hex):
		return b.pick_street_lot_variant(grid.run_seed, hex)
	return b.pick_district_type(grid.run_seed, hex)


## Ensures chunks around [param focus_hex] are generated in HexGrid and rendered,
## and refreshes all visible chunks when path/towers change.
func refresh_around_hex(focus_hex: Vector2i, view_radius_chunks: int = 1, force_rebuild: bool = false) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or gs.get("hex_grid") == null or gs.get("path_generator") == null:
		return
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator

	var center_chunk: Vector2i = grid.hex_to_chunk(focus_hex)
	if not force_rebuild and center_chunk == _last_center_chunk and not _chunk_nodes.is_empty():
		return
	_last_center_chunk = center_chunk

	var active_chunks: Dictionary = {}
	for dq in range(-view_radius_chunks, view_radius_chunks + 1):
		for dr in range(-view_radius_chunks, view_radius_chunks + 1):
			var cc := Vector2i(center_chunk.x + dq, center_chunk.y + dr)
			grid.ensure_chunk(cc)
			active_chunks[cc] = true

	# Also include any chunk containing path or ghost path hexes so the whole path is always visible
	for ph: Vector2i in pgen.get_all_path_hexes():
		var pcc: Vector2i = grid.hex_to_chunk(ph)
		grid.ensure_chunk(pcc)
		active_chunks[pcc] = true
	for gh: Vector2i in pgen.ghost_path_hexes:
		var gcc: Vector2i = grid.hex_to_chunk(gh)
		grid.ensure_chunk(gcc)
		active_chunks[gcc] = true
	for fc: Dictionary in pgen.fork_candidates:
		for fch: Vector2i in (fc.get("new_hexes", []) as Array):
			var fcc: Vector2i = grid.hex_to_chunk(fch)
			grid.ensure_chunk(fcc)
			active_chunks[fcc] = true

	# Unload distant unpinned chunks from view and HexGrid
	var to_remove: Array[Vector2i] = []
	for existing_cc: Vector2i in _chunk_nodes.keys():
		if not active_chunks.has(existing_cc):
			to_remove.append(existing_cc)
	for rem_cc: Vector2i in to_remove:
		var node: Node = _chunk_nodes[rem_cc] as Node
		if is_instance_valid(node):
			node.queue_free()
		_chunk_nodes.erase(rem_cc)
		grid.unload_chunk(rem_cc)

	# Build or rebuild active chunks
	for cc: Vector2i in active_chunks.keys():
		if force_rebuild or not _chunk_nodes.has(cc):
			_build_or_update_chunk(cc, grid, pgen)


func _build_or_update_chunk(chunk_coord: Vector2i, grid: HexGrid, pgen: PathGenerator) -> void:
	var hexes: Array[Vector2i] = grid.get_chunk_hexes(chunk_coord)
	var b: BiomeData = get_active_biome()

	var chunk_root: Node3D
	if _chunk_nodes.has(chunk_coord) and is_instance_valid(_chunk_nodes[chunk_coord]):
		chunk_root = _chunk_nodes[chunk_coord] as Node3D
		for child: Node in chunk_root.get_children():
			chunk_root.remove_child(child)
			child.queue_free()
	else:
		chunk_root = Node3D.new()
		chunk_root.name = "Chunk_%d_%d" % [chunk_coord.x, chunk_coord.y]
		add_child(chunk_root)
		_chunk_nodes[chunk_coord] = chunk_root

	# Group hex instances by (archetype_id, in_zone) so each archetype in the chunk
	# renders in a single MultiMeshInstance3D draw call.
	var buckets: Dictionary = {}
	for h: Vector2i in hexes:
		var is_path: bool = grid.is_path_hex(h)
		var is_blk: bool = grid.is_blocked(h) and not is_path
		# Reserved base hexes are NOT build zones. Rendering them with the lightened build-zone
		# street lot put a pale halo under the Sanctum - the brightest thing on screen once the
		# compound went dark, and it read as a lit platform the model was standing on rather than
		# as ground. They are reserved, so the plain (dark) lot is also the honest tile.
		var in_zone: bool = pgen.is_in_build_zone(h) \
			and not is_path and not is_blk and not grid.is_base_hex(h)
		var archetype_id: String = get_hex_tile_archetype(h, grid, pgen)
		if archetype_id == "":
			continue   # no ground tile here (the Sanctum's footprint; its own platform covers it)

		var world_p: Vector3 = _HexMath.hex_to_world(h, 0.0)
		var rot_steps: int = 0 if is_path else b.pick_orientation_steps(grid.run_seed, h)
		var yaw_rad: float = float(rot_steps) * (PI / 3.0)
		var xform := Transform3D(Basis(Vector3.UP, yaw_rad), world_p)

		var inst_col: Color = Color.WHITE
		if is_blk:
			inst_col = Color(0.68, 0.70, 0.78, 1.0)
		elif not is_path and not in_zone:
			# Distinct dimming for outer urban blocks outside the 2-hex buildable band
			inst_col = Color(0.52, 0.56, 0.65, 1.0)

		# An authored tile draws its procedural FOUNDATION for ground and the authored model on top
		# in its own bucket (different mesh + material). A missing/broken GLB yields {} -> the
		# procedural tile is drawn instead, so a bad asset degrades rather than vanishing.
		var authored: Dictionary = _AuthoredTileModels.get_entry(archetype_id)
		if not authored.is_empty():
			var found_id: String = String(authored.get("foundation", ""))
			if not found_id.is_empty():
				# The base renders untinted: it is textured paving, and the BLOCKED grey tint would
				# just mud it. The authored building above it is untinted for the same reason.
				_append_bucket(buckets, found_id, in_zone, false, xform, Color.WHITE)
			_append_bucket(buckets, archetype_id, in_zone, true, xform, Color.WHITE)
			continue

		_append_bucket(buckets, archetype_id, in_zone, false, xform, inst_col)

	for bucket: Dictionary in buckets.values():
		var arch_id: String = String(bucket["archetype"])
		var in_z: bool = bool(bucket["in_zone"])
		var is_auth: bool = bool(bucket["authored"])
		var xforms: Array = bucket["transforms"]
		var cols: Array = bucket["colors"]

		var mesh: ArrayMesh = null
		var mat: Material = _chunk_material
		if is_auth:
			var entry: Dictionary = _AuthoredTileModels.get_entry(arch_id)
			mesh = entry.get("mesh") as ArrayMesh
			mat = entry.get("material") as Material
			if mesh == null:
				continue   # GLB vanished between bucketing and build; the foundation still stands
		else:
			mesh = _BiomeTileModels.get_tile_mesh(b, arch_id, in_z)
			if arch_id == "road_tile" or arch_id == "road_foundation":
				mat = _road_material
			elif (arch_id == "block_foundation" or arch_id == "street_foundation") \
					and _foundation_material != null:
				# Both authored ground bases are painted with the triplanar paving. Their vertex
				# colours are TINTS near white, never final albedos — see
				# BiomeTileModels._build_block_foundation for why that matters.
				# `street_foundation` carries the build-zone cue in those tints (a green kerb ring
				# inside the 2-hex band), so buildable ground still reads as buildable.
				mat = _foundation_material

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "authored_%s" % arch_id if is_auth else "%s_%s" % [arch_id, "zone" if in_z else "outer"]
		mmi.material_override = mat

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not is_auth
		mm.mesh = mesh
		mm.instance_count = xforms.size()

		for idx in range(xforms.size()):
			mm.set_instance_transform(idx, xforms[idx] as Transform3D)
			if not is_auth:
				mm.set_instance_color(idx, cols[idx] as Color)

		mmi.multimesh = mm
		if is_auth:
			mmi.set_meta("authored_tile", true)
			# A fresh chunk built while build mode is already active must dim immediately.
			mmi.transparency = (1.0 - BUILD_MODE_TILESET_ALPHA) if is_build_mode_dimmed else 0.0
		chunk_root.add_child(mmi)


## Adds one hex transform to the (archetype, in_zone, authored) bucket, creating it on demand.
func _append_bucket(
	buckets: Dictionary,
	archetype_id: String,
	in_zone: bool,
	authored: bool,
	xform: Transform3D,
	col: Color
) -> void:
	var key: String = "%s|%s|%s" % [archetype_id, "1" if in_zone else "0", "a" if authored else "p"]
	if not buckets.has(key):
		buckets[key] = {
			"archetype": archetype_id,
			"in_zone": in_zone,
			"authored": authored,
			"transforms": [],
			"colors": [],
		}
	var bucket: Dictionary = buckets[key]
	(bucket["transforms"] as Array).append(xform)
	(bucket["colors"] as Array).append(col)

