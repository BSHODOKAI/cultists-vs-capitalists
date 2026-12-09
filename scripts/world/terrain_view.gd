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
const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _RevealField = preload("res://scripts/world/reveal_field.gd")

## Seamless paving texture for the authored tiles' constructed plaza base.
const FOUNDATION_PAVING_TEX := "res://assets/generated/uc_plaza_paving.png"

## The archetype drawn on ground the player has not mapped yet. One flat dark slab, no biome content
## (`BiomeTileModels._build_unmapped`) — the edge of it is the frontier the road's growth pushes out.
const UNMAPPED_ARCHETYPE: String = "unmapped"

@export var theme_data: VisualThemeData
@export var biome_data: BiomeData

## Maps chunk_coord (Vector2i) -> Node3D container holding MultiMeshInstance3D layers
var _chunk_nodes: Dictionary = {}
## Chunks waiting to be (re)built, and the chunk the camera currently sits in — the drain spends its
## per-frame budget nearest to the focus first. See [method _drain_pending_chunks] for why builds are
## queued at all.
var _pending_chunks: Dictionary = {}
var _focus_chunk: Vector2i = Vector2i.ZERO
## How many chunks one frame may (re)build, and how long it may spend doing it. A chunk is 289 hexes of
## per-hex tile resolution plus one MultiMeshInstance3D per archetype block inside it, and a camera
## crossing a chunk boundary asks for a whole 3x3 block at once: building all nine in one frame measured a
## 284 ms freeze (73 -> 12 FPS on the 1% low).
##
## The time budget is the real limit and the count is its floor: chunk cost varies with how many hexes in
## it are mapped and how many archetypes they resolve to, so a fixed count spends 2 ms on an empty chunk
## and 30 ms on a full one. At least one chunk is always built, so the ring cannot stall, and the ground
## the camera is looking at is built first — what a player sees is a distant edge arriving a beat late
## rather than the whole game stopping.
const MAX_CHUNK_BUILDS_PER_FRAME: int = 2
const CHUNK_BUILD_BUDGET_MSEC: float = 4.0
## A warm-up faster than this is not worth a line in the log; one slower is worth knowing about.
const PREWARM_LOG_MSEC: float = 50.0
## True once the tile-model cache has been warmed for the active biome (see [method _prewarm_tile_models]).
var _tile_models_prewarmed: bool = false
var _chunk_material: StandardMaterial3D
var _foundation_material: StandardMaterial3D
var _last_center_chunk: Vector2i = Vector2i(999999, 999999)
## [RevealField] revision this view has drawn. The mapped edge only ever grows, so a revision that
## does not match means the chunks the edge moved into need rebuilding — and no others.
var _reveal_revision_seen: int = -1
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


## Warms the tile-model cache once, at the moment the world is first drawn.
##
## Without this the authored tiles are built inside whichever chunk-build frame first needs them, and a
## single one costs 21-102 ms (measured cold, Urban Center) — a cost no per-frame chunk budget can bound,
## because the budget is spent between chunks and this is spent inside one. It is the same job either way;
## doing it during the load that is already happening is a slow frame, doing it during a pan is a stutter.
func _prewarm_tile_models() -> void:
	if _tile_models_prewarmed:
		return
	_tile_models_prewarmed = true
	var ms: float = _BiomeTileModels.prewarm_biome(get_active_biome())
	if ms >= PREWARM_LOG_MSEC:
		print("[TerrainView] tile models prewarmed in %.0f ms" % ms)


func clear_all_chunks() -> void:
	for chunk_node: Node in _chunk_nodes.values():
		if is_instance_valid(chunk_node):
			chunk_node.queue_free()
	_chunk_nodes.clear()
	_pending_chunks.clear()
	_last_center_chunk = Vector2i(999999, 999999)


## Returns the active BiomeData (from GameState if available, else local biome_data).
func get_active_biome() -> BiomeData:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.get("active_biome") != null:
		return gs.get("active_biome") as BiomeData
	if biome_data == null:
		biome_data = _BiomeLibrary.get_default_biome()
	return biome_data


## The [BiomeData] for [param hex]: the DISTRICT's own biome when this run has a district map, else
## the run-wide one (tests, tools and the capture harness run without a district map).
##
## Static and argument-explicit so the resolution can be tested without a scene tree; the instance
## methods below are thin reads of `GameState`.
static func resolve_biome_for_hex(hex: Vector2i, district_map: DistrictMap, fallback: BiomeData) -> BiomeData:
	if district_map != null:
		var district: BiomeData = district_map.biome_at(hex)
		if district != null:
			return district
	return fallback


## Resolves the exact tile archetype ID for [param hex] given current grid/path/state:
##   • Sanctum footprint hex -> its district's cleared street lot
##   • Path hex -> "road_tile" (the pavement the carriageway is cut into; PathView lays the road)
##   • Unmapped ground -> "unmapped" (the ground the road has not reached yet)
##   • Blocked (unbuildable) hex -> the district's landmark variant
##   • Tower-occupied hex -> the district's cleared street lot
##   • Open buildable hex -> the district's own district type
##
## Static and argument-explicit for the same reason as [method resolve_biome_for_hex].
static func resolve_archetype_for_hex(
	hex: Vector2i,
	grid: HexGrid,
	_pgen: PathGenerator,
	district_map: DistrictMap,
	reveal: RevealField,
	fallback_biome: BiomeData,
	known_biome: BiomeData = null
) -> String:
	# `known_biome` is the caller's already-resolved DISPLAY biome. The chunk builder needs that value for
	# the bucket key and the palette anyway, so passing it in halves the district resolution per hex —
	# which is what made panning stutter (see `DistrictMap.MAX_ID_CACHE_ENTRIES` and the seam helpers).
	var b: BiomeData = known_biome if known_biome != null \
		else resolve_display_biome_for_hex(hex, district_map, fallback_biome)
	# The Sanctum's footprint draws its own GROUND, and this check comes BEFORE the path check: the
	# path runs into the base hexes, and its road tile must not be drawn across the compound.
	#
	# These hexes used to draw NOTHING, because the Blender compound's platform was the exact 7-hex
	# outline (radius 1.005 hexes against a hex of 1.0) and stood in for the ground itself. That made
	# every model swap a potential HOLE IN THE WORLD -- and the generated Sanctum that replaced it has
	# an irregular outline, its narrowest radial reach a third of its widest, so it cannot stand in for
	# anything. The base hexes now always draw a street lot: they are reserved, so the buildings have
	# been cleared off them, which is exactly what a street lot is, and wherever the model does cover
	# the ground the tile beneath it is simply not visible.
	if grid.is_base_hex(hex):
		return b.pick_street_lot_variant(grid.run_seed, hex)
	if grid.is_path_hex(hex):
		return "road_tile"
	# Unmapped ground is drawn as the unmapped tile. AFTER the path check, because the road is never
	# hidden (the reveal always covers the path), and BEFORE the BLOCKED check, because a landmark the
	# player has not reached must not be standing in plain sight.
	if reveal != null and not reveal.is_revealed(hex):
		return UNMAPPED_ARCHETYPE
	if grid.is_blocked(hex):
		return b.pick_unbuildable_variant(grid.run_seed, hex)
	if grid.is_tower_occupied(hex):
		return b.pick_street_lot_variant(grid.run_seed, hex)
	return b.pick_district_type(grid.run_seed, hex)


## The run's district field, or null when there is none (headless tools, the capture harness).
##
## A seam hex wears the neighbour's ground only where the field can say what the neighbour IS: without a
## district map there is no seam to blend and the ground stays purely procedural.
func get_district_map() -> DistrictMap:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return null
	return gs.get("district_map") as DistrictMap


## The run's mapped ground, or null when there is none.
func get_reveal_field() -> RevealField:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return null
	return gs.get("reveal_field") as RevealField


## The [BiomeData] this hex's ground belongs to.
func get_hex_biome(hex: Vector2i) -> BiomeData:
	return resolve_biome_for_hex(hex, get_district_map(), get_active_biome())


## The biome this hex is DRAWN as: the district's, or a neighbouring district's where the seam blend
## borrows one (see [method _seam_biome]).
##
## Rendering only. IDENTITY questions — which district is this, whose operator runs it, what the HUD
## calls the place — must stay on [method resolve_biome_for_hex], because a hex that wears the
## neighbour's ground for looks is still IN its own district. Keeping the two apart is what lets the
## seam be ragged without the district field itself becoming blurry.
static func resolve_display_biome_for_hex(
	hex: Vector2i, district_map: DistrictMap, fallback_biome: BiomeData
) -> BiomeData:
	return _seam_biome(hex, district_map, resolve_biome_for_hex(hex, district_map, fallback_biome))


## The seam blender: the neighbouring district's biome for a share of boundary hexes, else
## [param own]. Returns [param own] whenever there is nothing to blend.
##
## Deterministic per hex (two salts of the same run seed, so the roll and the direction cannot
## correlate), and canonical — it reads the field, never a "this hex was already mixed" flag — so a
## replay draws the same ragged seam. The chosen neighbour must actually be ACROSS the seam (a boundary
## hex can sit at a three-way corner where the hashed direction points at its own district); when it is
## not, the hex keeps its own ground, which is exactly the tile it would have drawn before.
static func _seam_biome(hex: Vector2i, district_map: DistrictMap, own: BiomeData) -> BiomeData:
	if district_map == null or district_map.is_core(hex):
		return own
	var pct: int = clampi(district_map.balance.seam_mix_percent, 0, 100)
	if pct <= 0:
		return own
	if int(BiomeData.hash_hex(district_map.run_seed, hex, SEAM_SALT_ROLL) % 100) >= pct:
		return own
	# One call answers both "is this a seam" and "which way is across it": asking `is_boundary` and then
	# scanning directions again doubled this path's lookups, on a function that runs for every hex the
	# terrain draws. The scan still STARTS at a hashed offset, so a seam keeps leaning both ways.
	var start: int = int(BiomeData.hash_hex(district_map.run_seed, hex, SEAM_SALT_DIR))
	var dir: Vector2i = district_map.seam_direction(hex, start)
	if dir == Vector2i.ZERO:
		return own
	var b: BiomeData = district_map.biome_at(hex + dir)
	return b if b != null else own


## Salt for the "does this seam hex wear the neighbour's ground" roll.
const SEAM_SALT_ROLL: int = 5171
## Salt for WHICH neighbour it borrows from, kept distinct from the roll above so the two cannot
## correlate (a hex would otherwise always borrow from the same direction it rolled to mix).
const SEAM_SALT_DIR: int = 5233


func get_hex_tile_archetype(hex: Vector2i, grid: HexGrid, pgen: PathGenerator = null) -> String:
	return resolve_archetype_for_hex(
		hex, grid, pgen, get_district_map(), get_reveal_field(), get_active_biome()
	)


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
	_prewarm_tile_models()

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
		_pending_chunks.erase(rem_cc)
		grid.unload_chunk(rem_cc)

	# Build or rebuild active chunks -- QUEUED, not built here. A camera moved across a chunk boundary
	# asks for a whole 3x3 block, and building all nine in this one frame is what the measured 284 ms
	# pan stutter was. The drain below starts on the most important ones immediately; the rest follow
	# over the next frames, where a partially drawn ring at the screen edge is invisible and a freeze
	# is not.
	_focus_chunk = center_chunk
	for cc: Vector2i in active_chunks.keys():
		if force_rebuild or not _chunk_nodes.has(cc):
			_pending_chunks[cc] = true
	_drain_pending_chunks()


## Builds every queued chunk now, ignoring the per-frame budget (count and clock alike). For harnesses and
## headless tools that have to see a fully drawn world before they measure or shoot it — the game itself
## never needs this, because a frame of latency on a distant chunk is not a cost.
func build_all_pending_chunks() -> void:
	_drain_pending_chunks(1 << 30, 0.0)


## Builds at most [constant MAX_CHUNK_BUILDS_PER_FRAME] of the chunks waiting to be drawn, inside
## [constant CHUNK_BUILD_BUDGET_MSEC] of wall-clock time, nearest to the camera's focus chunk first — the
## ground under the camera is the ground that must not be a hole. [param time_budget_msec] of `0.0`
## removes the clock limit (used only by [method build_all_pending_chunks]).
func _drain_pending_chunks(max_builds: int = -1, time_budget_msec: float = -1.0) -> void:
	var budget: int = MAX_CHUNK_BUILDS_PER_FRAME if max_builds < 0 else max_builds
	var deadline_usec: int = 0
	if time_budget_msec < 0.0:
		deadline_usec = Time.get_ticks_usec() + int(CHUNK_BUILD_BUDGET_MSEC * 1000.0)
	if budget <= 0 or _pending_chunks.is_empty():
		return
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	if grid == null or pgen == null:
		return
	var built: int = 0
	while built < budget and not _pending_chunks.is_empty():
		_build_or_update_chunk(_take_nearest_pending_chunk(), grid, pgen)
		built += 1
		# The floor above always buys one chunk; past that the clock decides, so a frame that is already
		# expensive stops queuing work onto itself.
		if built < budget and deadline_usec != 0 and Time.get_ticks_usec() >= deadline_usec:
			break


func _take_nearest_pending_chunk() -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var best_distance: int = 1 << 30
	var have_one: bool = false
	for cc: Vector2i in _pending_chunks.keys():
		var d: int = absi(cc.x - _focus_chunk.x) + absi(cc.y - _focus_chunk.y)
		if not have_one or d < best_distance:
			have_one = true
			best = cc
			best_distance = d
	_pending_chunks.erase(best)
	return best


func _build_or_update_chunk(chunk_coord: Vector2i, grid: HexGrid, pgen: PathGenerator) -> void:
	var hexes: Array[Vector2i] = grid.get_chunk_hexes(chunk_coord)
	# Districts make the biome a PER-HEX property: one chunk can straddle a seam and hold two
	# districts' tiles, which is why every bucket below carries its biome id and why the single
	# run-wide `b` this function used to read is now a per-hex lookup.
	var district_map: DistrictMap = get_district_map()
	var reveal: RevealField = get_reveal_field()
	var fallback_biome: BiomeData = get_active_biome()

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
		# Resolved ONCE and shared: the archetype pick, the palette lookup and the authored-tile scope all
		# need the same display biome, and resolving it per use was the expensive part of a pan.
		var hex_biome: BiomeData = resolve_display_biome_for_hex(h, district_map, fallback_biome)
		var archetype_id: String = resolve_archetype_for_hex(
			h, grid, pgen, district_map, reveal, fallback_biome, hex_biome
		)
		if archetype_id == "":
			continue   # no ground tile for this hex at all
		var is_unmapped: bool = archetype_id == UNMAPPED_ARCHETYPE

		var world_p: Vector3 = _HexMath.hex_to_world(h, 0.0)
		var rot_steps: int = 0 if is_path else hex_biome.pick_orientation_steps(grid.run_seed, h)
		var yaw_rad: float = float(rot_steps) * (PI / 3.0)
		var xform := Transform3D(Basis(Vector3.UP, yaw_rad), world_p)

		var inst_col: Color = Color.WHITE
		if is_unmapped:
			# The unmapped slab carries its own value: the BLOCKED/outer dimming below would lift it
			# into looking like a dim district, which is exactly the read it must not have.
			inst_col = Color.WHITE
		elif is_blk:
			inst_col = Color(0.68, 0.70, 0.78, 1.0)
		elif not is_path and not in_zone:
			# Distinct dimming for outer urban blocks outside the 2-hex buildable band
			inst_col = Color(0.52, 0.56, 0.65, 1.0)

		# An authored tile draws its procedural FOUNDATION for ground and the authored model on top
		# in its own bucket (different mesh + material). A missing/broken GLB yields {} -> the
		# procedural tile is drawn instead, so a bad asset degrades rather than vanishing.
		#
		# The lookup is BIOME-SCOPED: the Urban Center's authored kit must not be drawn on another
		# district's ground, even when that district reuses an urban archetype id.
		var authored: Dictionary = _AuthoredTileModels.get_entry(archetype_id, hex_biome.id)
		if not authored.is_empty():
			var found_id: String = String(authored.get("foundation", ""))
			if not found_id.is_empty():
				# The base renders untinted: it is textured paving, and the BLOCKED grey tint would
				# just mud it. The authored building above it is untinted for the same reason.
				_append_bucket(buckets, hex_biome.id, found_id, in_zone, false, xform, Color.WHITE)
			_append_bucket(buckets, hex_biome.id, archetype_id, in_zone, true, xform, Color.WHITE)
			continue

		_append_bucket(buckets, hex_biome.id, archetype_id, in_zone, false, xform, inst_col)

	for bucket: Dictionary in buckets.values():
		var arch_id: String = String(bucket["archetype"])
		var biome_id: String = String(bucket["biome"])
		var in_z: bool = bool(bucket["in_zone"])
		var is_auth: bool = bool(bucket["authored"])
		var xforms: Array = bucket["transforms"]
		var cols: Array = bucket["colors"]
		var bucket_biome: BiomeData = _biome_by_id(biome_id)

		var mesh: ArrayMesh = null
		var mat: Material = _chunk_material
		if is_auth:
			var entry: Dictionary = _AuthoredTileModels.get_entry(arch_id, biome_id)
			mesh = entry.get("mesh") as ArrayMesh
			mat = entry.get("material") as Material
			if mesh == null:
				continue   # GLB vanished between bucketing and build; the foundation still stands
		else:
			mesh = _BiomeTileModels.get_tile_mesh(bucket_biome, arch_id, in_z)
			if (arch_id == "road_tile" or arch_id == "block_foundation" \
					or arch_id == "street_foundation") and _foundation_material != null:
				# Paved ground: the authored tiles' plaza base, and the path hex's pavement (the
				# sidewalk the carriageway is cut into -- PathView lays the tarmac on top). Both are
				# painted with the triplanar paving. Their vertex colours are TINTS near white, never
				# final albedos — see BiomeTileModels._build_block_foundation for why that matters.
				# `street_foundation` carries the build-zone cue in those tints, so buildable ground
				# still reads as buildable. NOTE: those tints are the URBAN palette's — see the
				# per-biome build cue in MapBalanceData's roadmap note.
				mat = _foundation_material

		var mmi := MultiMeshInstance3D.new()
		# The biome is in the node name too: two districts in one chunk can produce the same
		# archetype+zone name, and Godot would silently rename one of them.
		mmi.name = "%s_%s" % [biome_id, "authored_%s" % arch_id if is_auth else "%s_%s" % [arch_id, "zone" if in_z else "outer"]]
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


## Adds one hex transform to the (biome, archetype, in_zone, authored) bucket, creating it on demand.
##
## The BIOME is part of the key, not decoration: a chunk that straddles a district seam holds two
## districts' tiles, and the same archetype id in two districts is two different tiles (a different
## palette, and eventually a different authored kit).
func _append_bucket(
	buckets: Dictionary,
	biome_id: String,
	archetype_id: String,
	in_zone: bool,
	authored: bool,
	xform: Transform3D,
	col: Color
) -> void:
	var key: String = "%s|%s|%s|%s" % [biome_id, archetype_id, "1" if in_zone else "0", "a" if authored else "p"]
	if not buckets.has(key):
		buckets[key] = {
			"biome": biome_id,
			"archetype": archetype_id,
			"in_zone": in_zone,
			"authored": authored,
			"transforms": [],
			"colors": [],
		}
	var bucket: Dictionary = buckets[key]
	(bucket["transforms"] as Array).append(xform)
	(bucket["colors"] as Array).append(col)


## The [BiomeData] for a bucket's biome id: the district catalogue first, then the run-wide biome (a
## bucket can outlive a district map only in tests, and it must still draw something).
func _biome_by_id(biome_id: String) -> BiomeData:
	var dm: DistrictMap = get_district_map()
	if dm != null:
		var listed: BiomeData = dm.catalog.get(biome_id) as BiomeData
		if listed != null:
			return listed
	return get_active_biome()


## The mapped edge moves when the road grows or a preview is generated, and both of those happen
## INSIDE `PathGenerator` — whose signals fire before `GameState` has refreshed the reveal field. So
## this polls the field's revision (one integer compare per frame) rather than trying to order signals
## correctly: whenever the field moves, the view notices and rebuilds exactly the chunks the edge moved
## into, and no others.
func _process(_delta: float) -> void:
	_refresh_reveal_chunks()
	_drain_pending_chunks()


## Queues the drawn chunks that newly mapped ground appeared in. A chunk that is not drawn yet is skipped
## on purpose: it will be built correctly from scratch when the camera reaches it, and the unmapped hexes
## it would have shown are still in the field for whenever that happens. The rebuild itself is queued
## rather than done here — a growth can dirty several chunks at once, which is the end-of-wave hitch.
func _refresh_reveal_chunks() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	if reveal == null or reveal.revision() == _reveal_revision_seen:
		return
	_reveal_revision_seen = reveal.revision()
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	if grid == null:
		return
	for h: Vector2i in reveal.take_added():
		var cc: Vector2i = grid.hex_to_chunk(h)
		if _chunk_nodes.has(cc):
			_pending_chunks[cc] = true

