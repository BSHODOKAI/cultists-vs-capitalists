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
const _ContinuousGround = preload("res://scripts/world/continuous_ground.gd")
const _PatchLayout = preload("res://scripts/world/patch_layout.gd")
const _GROUND_SHADER = preload("res://shaders/ground_blend.gdshader")

## Seamless paving texture for the authored tiles' constructed plaza base.
const FOUNDATION_PAVING_TEX := "res://assets/generated/uc_plaza_paving.png"

## A district's GROUND SURFACE — the material its own ground and pads are painted with, keyed by the id
## a [BiomeData] names in `ground_surface`.
##
## Why this exists: a district's ground used to be drawn with the CHUNK material, which carries no
## texture at all (its vertex colour IS the albedo). Every district therefore read as flat off-white
## hexes with props standing on them -- the props were authored, the ground under them was not, and at
## play zoom it was the GROUND the eye spent most of its time on. The city never had this problem
## because its ground is authored paving (`FOUNDATION_PAVING_TEX`).
##
## A district that names no surface keeps the flat colour path, so this is additive: nothing changed
## until a surface was authored. `value` is the same lever the paving's lift uses — the paving is
## mid-dark and needs 1.35 to sit at its neighbours' value; the Basin's pan is already bright.
const GROUND_SURFACES: Dictionary = {
	# The city's OWN ground. It has been authored paving since long before districts existed — the
	# per-hex ground tiles and the tower foundations are both painted with it — but it was never
	# declared as a `ground_surface`, so the continuous renderer fell back to `FOUNDATION_PAVING_TEX`
	# with a guessed lift and the city came out pale beige where the rest of the game draws it grey.
	# Declaring it costs nothing and makes the two renderers agree by construction: same texture, same
	# world scale, same lift as the paving the tiles already use. No derived normal exists for it, so
	# it takes the flat one — which is exactly the case that flat-normal path was written for.
	"city_paving": {
		"albedo": FOUNDATION_PAVING_TEX,
		"uv_scale": 1.15,
		"value": 1.35,
	},
	"basin_salt_pan": {
		"albedo": "res://assets/generated/surface_basin_salt_pan.png",
		"normal": "res://assets/generated/surface_basin_salt_pan_normal.png",
		"orm": "res://assets/generated/surface_basin_salt_pan_orm.png",
		# World units per texture tile. Matched to the paving's 1.15 so a district's grain reads at the
		# same size on screen as the city's, and small next to a hex (1.73 across) so the repeat has
		# somewhere to hide.
		"uv_scale": 1.15,
		"value": 0.98,
	},
	# The same pan, drawn CHALK-WHITE: the district is described as a "chalk-white cracked lakebed", and
	# this take holds that description literally. Measured against the take above: mean luminance 0.815
	# vs 0.736, warmth (R-B) +0.008 vs +0.054, i.e. brighter and neutral where the other one is warm.
	"basin_salt_pan_chalk": {
		"albedo": "res://assets/generated/surface_basin_salt_pan_chalk.png",
		# This take's OWN derived maps. They were the one thing this workstream could not land: a
		# freshly derived PNG needs an editor import pass, and `ResourceLoader.exists` silently gates a
		# missing map into "albedo only", so for a while these two keys pointed at the take above as a
		# documented interim. They import now, so the chalk pan finally renders with its own relief.
		"normal": "res://assets/generated/surface_basin_salt_pan_chalk_normal.png",
		"orm": "res://assets/generated/surface_basin_salt_pan_chalk_orm.png",
		# 0.33 world units per repeat — a repeat every ~3 HEXES, not every hex. At 1.15 the fine-grain
		# speckle the first take shipped repeated once per hex and read in game as a soft grey nothing:
		# every tile looked empty and every feature looked like a flat plate sitting on it. The crack
		# network is the district's ground, so it has to be big enough to READ, and because the surface
		# is sampled triplanar in world space its cracks run straight across hex boundaries — which is
		# what makes a board of hexes read as one lakebed instead of a patchwork.
		"uv_scale": 0.33,
		"value": 0.98,
	},
	# A district with NO surface is drawn as a vertex-coloured slab — flat, featureless, and in game it
	# reads as an unfinished tile rather than as ground (the city never showed it because its hexes are
	# authored paving; the other two districts did, as plain grey hexes beside the Basin's cracked pan).
	# Both are staged the same way as the Basin: a seamless top-down ground tile at 1024, its own derived
	# maps at 1024, and a repeat every ~2 hexes so the feature reads at play zoom.
	"belt_packed_yard": {
		"albedo": "res://assets/generated/surface_belt_packed_yard.png",
		"normal": "res://assets/generated/surface_belt_packed_yard_normal.png",
		"orm": "res://assets/generated/surface_belt_packed_yard_orm.png",
		"uv_scale": 0.5,
		"value": 1.0,
	},
	"greenbelt_worn_meadow": {
		"albedo": "res://assets/generated/surface_greenbelt_worn_meadow.png",
		"normal": "res://assets/generated/surface_greenbelt_worn_meadow_normal.png",
		"orm": "res://assets/generated/surface_greenbelt_worn_meadow_orm.png",
		"uv_scale": 0.5,
		"value": 1.0,
	},
}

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
## One, not two. A full chunk costs ~20-30 ms warm, so two in a frame is a ~50 ms hitch — and that is
## exactly the stutter the pan and the end-of-run zoom-out measured. The ring fills a frame later per
## chunk, which is invisible at the screen edge; a freeze is not.
const MAX_CHUNK_BUILDS_PER_FRAME: int = 1
const CHUNK_BUILD_BUDGET_MSEC: float = 4.0
## A warm-up faster than this is not worth a line in the log; one slower is worth knowing about.
const PREWARM_LOG_MSEC: float = 50.0
## True once the tile-model cache has been warmed for the active biome (see [method _prewarm_tile_models]).
var _tile_models_prewarmed: bool = false
var _chunk_material: StandardMaterial3D
var _foundation_material: StandardMaterial3D
## biome id -> its ground-surface material, or null for "this district has none". Built once per biome
## (see [member GROUND_SURFACES]); cached because a chunk build asks per bucket, several times a frame.
var _ground_surface_materials: Dictionary = {}
var _last_center_chunk: Vector2i = Vector2i(999999, 999999)
## [RevealField] revision this view has drawn. The mapped edge only ever grows, so a revision that
## does not match means the chunks the edge moved into need rebuilding — and no others.
var _reveal_revision_seen: int = -1
var is_build_mode_dimmed: bool = false
const BUILD_MODE_TILESET_ALPHA: float = 0.45

## How much a district's ground value may vary from hex to hex, and the salt that seeds it. A tiled
## surface repeats (one tile spans ~0.87 world units at the shipped uv_scale, so it repeats ~2x inside a
## single hex) and without this every hex of a district stamps the identical pattern. Seeded from the
## run seed, never a global rand, so a replay draws the same board; small enough that the build-zone cue
## carried in the same vertex colours still reads.
const GROUND_JITTER: float = 0.06
const GROUND_JITTER_SALT: int = 7717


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
	# See AuthoredTileModels._build_material: the engine's anisotropic level is inert unless the material
	# asks for an anisotropic filter, and this is the paving the whole city stands on.
	_foundation_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
## Asked once per hex when a chunk is built: true means "something else owns this hex's floor", and the
## hex draws no ground at all. A landmark whose geometry spans its own hex asks for it — the ley-line
## rift is a plate of crust with a real fissure descending below grade, and the district's ground tile
## would hide the plate while that hex's foundation slab (its top face sits at Y = 0) would cap the rift.
##
## Empty by default, so every board that ships without such a landmark is byte-identical to before.
var _ground_suppressor: Callable = Callable()

## CONTINUOUS GROUND (`ROADMAP.md` §17): draw the chunk's ground as ONE surface instead of a tile per
## hex. Off by default — the per-hex renderer is the shipped look until the prototype has been compared
## against it on a real crossing — and overridable at runtime by [method set_continuous_ground], which is
## how a capture harness shoots the same seed both ways.
var _continuous_ground: bool = false
## True once something has answered explicitly. An explicit answer beats
## [member MapBalanceData.continuous_ground] for the rest of the run, so a harness's choice cannot be
## overridden by the data on the next chunk.
var _continuous_ground_set: bool = false
## district triple -> material, built once per combination the run actually draws.
var _continuous_ground_materials: Dictionary = {}
## The shared 1x1 flat normal map (see [method _flat_normal]).
static var _flat_normal_texture: Texture2D = null


## Installs the per-hex floor predicate. The caller refreshes the affected hexes itself
## (`refresh_hex`), which is what makes a site placed mid-run light up its own ground correctly.
func set_ground_suppressor(predicate: Callable) -> void:
	_ground_suppressor = predicate


## Turns the continuous ground on or off for this view and re-queues what is already drawn.
##
## The chunks are re-QUEUED rather than rebuilt here: this can be called at any moment (a harness, a
## settings toggle) and the queue is the path that already knows how to spend a frame's budget on a
## rebuild instead of freezing.
func set_continuous_ground(enabled: bool) -> void:
	_continuous_ground_set = true
	if _continuous_ground == enabled:
		return
	_continuous_ground = enabled
	for cc: Vector2i in _chunk_nodes.keys():
		_pending_chunks[cc] = true


## Whether this view draws the continuous ground, resolving the balance default the first time it is
## asked (the district map may not exist yet when the view is ready).
func uses_continuous_ground() -> bool:
	if not _continuous_ground_set:
		var dm: DistrictMap = get_district_map()
		if dm != null and dm.balance != null and dm.balance.continuous_ground:
			_continuous_ground = true
			_continuous_ground_set = true
	return _continuous_ground


func _apply_build_dim_to_authored() -> void:
	var t: float = (1.0 - BUILD_MODE_TILESET_ALPHA) if is_build_mode_dimmed else 0.0
	for key: Vector2i in _chunk_nodes.keys():
		var chunk: Variant = _chunk_nodes[key]
		if not is_instance_valid(chunk):
			continue
		for child: Node in (chunk as Node).get_children():
			if child is MultiMeshInstance3D \
					and (child.has_meta("authored_tile") or child.has_meta("patch_fabric")):
				(child as MultiMeshInstance3D).transparency = t
			elif child is MeshInstance3D and child.has_meta("continuous_ground"):
				(child as MeshInstance3D).transparency = t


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
##
## EVERY registered biome is warmed, not just the one the run opens in. A district's kit first appears
## when the road grows into it — mid-play, at the far end of the run, on the very frame a chunk is being
## rebuilt — which is the worst possible moment to pay for a cold GLB. Warming only the active biome was
## correct while the districts were purely procedural; it stopped being correct the moment they got kits.
## A biome with no authored entries costs almost nothing here (its tiles are procedural and cheap).
func _prewarm_tile_models() -> void:
	if _tile_models_prewarmed:
		return
	_tile_models_prewarmed = true
	var started: int = Time.get_ticks_usec()
	for biome: BiomeData in _BiomeLibrary.load_biomes():
		if biome == null:
			continue
		var ms: float = _BiomeTileModels.prewarm_biome(biome)
		if ms >= PREWARM_LOG_MSEC:
			print("[TerrainView] '%s' tile models prewarmed in %.0f ms" % [biome.id, ms])
	var total_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	if total_ms >= PREWARM_LOG_MSEC:
		print("[TerrainView] all tile models prewarmed in %.0f ms" % total_ms)
	# Ground surfaces load their textures NOW rather than on the frame a district's first chunk is
	# built -- the same rule the tile models follow, and for the same reason: the first chunk to reach
	# a district arrives mid-pan, which is exactly where a texture load shows up as a hitch.
	var surf_started: int = Time.get_ticks_usec()
	for biome: BiomeData in _BiomeLibrary.load_biomes():
		if biome != null and not biome.ground_surface.is_empty():
			_ground_surface_material(biome)
	var surf_ms: float = float(Time.get_ticks_usec() - surf_started) / 1000.0
	if surf_ms >= PREWARM_LOG_MSEC:
		print("[TerrainView] ground surfaces prewarmed in %.0f ms" % surf_ms)
	# And the AUTHORED tiles, which were the last cold path left: a GLB is measured, fitted, baked and
	# materialised on first use, and first use is the frame the camera first reaches that district.
	var auth_started: int = Time.get_ticks_usec()
	var auth_built: int = _AuthoredTileModels.prewarm()
	var auth_ms: float = float(Time.get_ticks_usec() - auth_started) / 1000.0
	if auth_ms >= PREWARM_LOG_MSEC:
		print("[TerrainView] %d authored tiles prewarmed in %.0f ms" % [auth_built, auth_ms])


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
		else resolve_display_biome_for_hex(hex, district_map, fallback_biome, grid)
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
	# A hex the rules have given to a TOWER, or to a district FABRIC composition (`PatchLayout`), draws
	# CLEARED GROUND: the building is gone and the ground it stood on is the district's own paving. For a
	# composition this is the entire floor its blocks stand on, so it has to be the same object every
	# other cleared hex draws — the first pass suppressed the ground with the building and left the group
	# as the only bare continuous surface in the city, which read as a darker hole in the middle of it
	# (user report: "the ground under the new hi-rise sections is black compared to the surrounding
	# lighting"; the ground probe put it at 0.31 of the neighbouring ground).
	if grid.is_tower_occupied(hex) or grid.is_composition_hex(hex):
		return b.pick_street_lot_variant(grid.run_seed, hex)
	# A CROSSING (CompositionField) is the organised version of the boundary, and it comes first: where
	# a composition runs, it owns its stretch of the seam and the scattered seam props stand aside. The
	# archetype it returns is prefixed `seam_`, so the yaw rule below already turns each piece along the
	# crossing's axis — which is the whole read: the city's drain and the basin's canal facing each
	# other across one edge, on one line.
	if district_map != null:
		var crossing: String = district_map.composition_archetype_at(hex, grid)
		if not crossing.is_empty():
			return crossing
	# Installations use a shared physical edge, never the palette blend's random neighbour.
	if district_map != null and district_map.has_seam_props \
			and district_map.balance.seam_band_hexes > 0 and b.has_seam_props():
		var dir: Vector2i = district_map.seam_installation_direction(hex)
		if dir != Vector2i.ZERO:
			var partner: Vector2i = hex + dir
			if not grid.is_base_hex(partner) and not grid.is_path_hex(partner) \
					and not grid.is_blocked(partner) and (reveal == null or reveal.is_revealed(partner)):
				var other: String = district_map.district_id_at(partner)
				var seam: String = b.pick_seam(grid.run_seed, hex * 2 + dir, true, other)
				if not seam.is_empty():
					return seam
			# No installation across a road, rubble or unmapped ground.
			# Fall through to ordinary ground dressing.
	# A FEATURE (a rare ground variant — the Cooling Basin's open intake shafts) is rolled before the
	# colouring: the 3-colouring spreads district_types evenly by construction, so anything that has to
	# be RARE has to come from its own channel (BiomeData.pick_feature).
	var feature: String = b.pick_feature(grid.run_seed, hex)
	if not feature.is_empty():
		return feature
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
	hex: Vector2i, district_map: DistrictMap, fallback_biome: BiomeData, grid: HexGrid = null
) -> BiomeData:
	var own: BiomeData = resolve_biome_for_hex(hex, district_map, fallback_biome)
	if district_map != null and own.has_seam_props() and district_map.balance.seam_band_hexes > 0:
		# An installation keeps its OWN district's kit: the two ends of a boundary already agree on one
		# physical edge, so the palette must not blend under the thing standing on that edge.
		if district_map.seam_installation_direction(hex) != Vector2i.ZERO:
			return own
		# A CROSSING hex does too, and for a stronger reason: its piece is authored for ONE district
		# (`seam_city_storm_drain` is the city's, `seam_basin_intake_canal` the basin's), so a display
		# biome blended to the neighbour would resolve the authored model out of existence and leave a
		# procedural stand-in behind — a silent downgrade with no error and no visual cue. The inner hexes
		# of a corridor are the ones at risk: they are not themselves on the installation edge.
		if not district_map.composition_archetype_at(hex, grid).is_empty():
			return own
	return _seam_biome(hex, district_map, own)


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

	# CONTINUOUS GROUND (`ROADMAP.md` §17): when this is on, the hexes below do not each draw their own
	# ground — they contribute their blend to ONE surface this chunk builds afterwards. Objects are
	# unaffected: they stand ON the ground either way, which is the split the overhaul is built around.
	var continuous: bool = uses_continuous_ground()
	var ground_entries: Array = []
	# Anchor hex -> kit, for the compositions THIS chunk owns. Filled by the hex loop below, which is
	# the only place a hex is resolved; a chunk draws a composition exactly when it holds its anchor, so
	# nothing is drawn twice and nothing is split across a boundary.
	var fabric_patches: Dictionary = {}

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
		if _ground_suppressor.is_valid() and bool(_ground_suppressor.call(h)):
			continue   # a landmark standing on this hex owns its floor; the landmark draws it
		# Reserved base hexes are NOT build zones. Rendering them with the lightened build-zone
		# street lot put a pale halo under the Sanctum - the brightest thing on screen once the
		# compound went dark, and it read as a lit platform the model was standing on rather than
		# as ground. They are reserved, so the plain (dark) lot is also the honest tile.
		var in_zone: bool = pgen.is_in_build_zone(h) \
			and not is_path and not is_blk and not grid.is_base_hex(h)
		# Resolved ONCE and shared: the archetype pick, the palette lookup and the authored-tile scope all
		# need the same display biome, and resolving it per use was the expensive part of a pan.
		var hex_biome: BiomeData = resolve_display_biome_for_hex(h, district_map, fallback_biome, grid)
		var archetype_id: String = resolve_archetype_for_hex(
			h, grid, pgen, district_map, reveal, fallback_biome, hex_biome
		)
		# A seam hex may borrow a NEIGHBOUR's look, but it must not borrow a floor it does not have.
		# When the borrowed biome names no ground surface while this hex's own district does, the seam
		# band drew the city's bare vertex-coloured slab — a flat grey hex, the one tile on the board
		# that reads as MISSING rather than as ground (measured in `districts_v21`, where the band sits
		# against the Cooling Basin's cracked pan). The GROUND follows the IDENTITY biome, which is the
		# rule the objective sites already follow: a thing standing on a boundary looks like the ground
		# it stands on. The buildings around it still blend, so the seam stays ragged.
		if _is_district_ground_archetype(archetype_id) and hex_biome != null \
				and hex_biome.ground_surface.is_empty():
			var identity_biome: BiomeData = resolve_biome_for_hex(h, district_map, fallback_biome)
			if identity_biome != null and identity_biome != hex_biome \
					and not identity_biome.ground_surface.is_empty():
				hex_biome = identity_biome
				archetype_id = resolve_archetype_for_hex(
					h, grid, pgen, district_map, reveal, fallback_biome, hex_biome
				)
		if archetype_id == "":
			continue   # no ground tile for this hex at all
		var is_unmapped: bool = archetype_id == UNMAPPED_ARCHETYPE

		var world_p: Vector3 = _HexMath.hex_to_world(h, 0.0)
		var rot_steps: int = 0 if is_path else hex_biome.pick_orientation_steps(grid.run_seed, h)
		var yaw_rad: float = float(rot_steps) * (PI / 3.0)
		if archetype_id.begins_with("seam_") and district_map != null:
			# The CORRIDOR's axis, not this hex's own nearest boundary edge: one crossing, one bearing,
			# so a run of pieces faces along the line they are laid out on and the canal lines up with
			# the gate it leads to. A hex that no corridor owns falls back to its own boundary edge.
			var dir: Vector2i = district_map.composition_axis_at(h, grid)
			if dir == Vector2i.ZERO:
				dir = district_map.seam_installation_direction(h)
			if dir != Vector2i.ZERO:
				var across: Vector3 = _HexMath.hex_to_world(dir, 0.0)
				yaw_rad = atan2(across.x, across.z)
		var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad), world_p)

		# Every MAPPED hex contributes ground, including the ones whose own tile is an authored building:
		# the surface runs UNDER the objects, so it must not stop at their door. Unmapped ground is left
		# out on purpose — the frontier slab is meant to read as ground the road has not reached.
		if continuous and not is_unmapped:
			ground_entries.append({"hex": h, "cue": 1.0 if in_zone else 0.0})

		# DISTRICT FABRIC (`PatchLayout`, `ROADMAP.md` §17): the chunk that owns a group's anchor draws
		# its blocks; every hex the group stands on keeps its own GROUND. What that ground IS comes from
		# `resolve_archetype_for_hex`, which answers "cleared ground" for a composition hex exactly as it
		# does for a tower's hex — the renderer does not second-guess it here, and the first pass that did
		# (suppressing the tile and the foundation together) is the hole the probe measured.
		if continuous and district_map != null and not district_map.patches.is_empty():
			# `patch_anchor_at` IS this question — "is this hex an anchor, and for which kit" — and it is
			# already memoised. The loop used to ask `placement_for`, which scans every anchor within
			# reach and then throws the answer away unless the anchor turned out to be the hex itself:
			# nineteen memo lookups per hex, per build, to answer what one lookup answers. Measured while
			# panning it was the second-largest script cost in a frame (2,109 `patch_anchor_at` calls),
			# all of it from this one line.
			var kit: PatchKitData = district_map.patch_anchor_at(h, grid, pgen, reveal)
			if kit != null:
				fabric_patches[h] = kit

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

		# A district's ground SURFACE gets a deterministic per-hex value variation. The material is a
		# repeating tile (~0.87 world units per repeat at the shipped uv_scale, so it repeats twice
		# inside one hex), and without this every hex of a district stamps the identical pattern. Seeded
		# from the run seed -- never a global rand -- so a replay draws the same board, and small enough
		# that the build-zone cue living in those same vertex colours still reads.
		#
		# Scoped to the surface itself: the bare ground and the pads, plus the foundation a district's
		# authored items stand on. The city's paving does not repeat per hex and is left exactly as it was.
		var ground_jitter: Color = Color.WHITE
		if not hex_biome.ground_surface.is_empty():
			var jitter_t: float = float(BiomeData.hash_hex(grid.run_seed, h, GROUND_JITTER_SALT) % 1000) / 1000.0
			var jitter_v: float = 1.0 + (jitter_t * 2.0 - 1.0) * GROUND_JITTER
			ground_jitter = Color(jitter_v, jitter_v, jitter_v, 1.0)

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
				# just mud it. The authored building above it is untinted for the same reason. A
				# district's own ground foundation is the exception: it takes the per-hex surface
				# jitter, because that IS the surface.
				var base_col: Color = Color.WHITE
				if found_id == _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE:
					base_col = ground_jitter
				# NOT dimmed with the hex's outer/blocked tint. In continuous mode the pad stands on ONE
				# surface at one value (see `ground_blend.gdshader`), and a pad that dimmed while that
				# surface did not — the first pass dimmed the pad and left the surface bright, which is
				# the same mismatch from the other side — makes the one place the surface is actually
				# visible, a composition's own floor, read as a patch of dirt.
				_append_bucket(buckets, hex_biome.id, found_id, in_zone, false, xform, base_col)
			_append_bucket(buckets, hex_biome.id, archetype_id, in_zone, true, xform, Color.WHITE)
			continue

		# In continuous mode a hex that would have drawn a GROUND tile of its own does not: that ground is
		# part of the chunk's single surface instead. The OBJECT branches above are untouched.
		if continuous and _is_district_ground_archetype(archetype_id):
			continue
		var ground_col: Color = inst_col
		if archetype_id == UNMAPPED_ARCHETYPE:
			# The frontier's dim is a VALUE, never a shape. It takes neither the build-zone cue nor the
			# outer-block dim: both describe a rule, and the map has not offered any rule here yet.
			ground_col = FRONTIER_GROUND_TINT
		elif _is_district_ground_archetype(archetype_id):
			ground_col = inst_col * ground_jitter
		_append_bucket(buckets, hex_biome.id, archetype_id, in_zone, false, xform, ground_col)

	if continuous and not ground_entries.is_empty():
		_add_continuous_ground(chunk_root, ground_entries, district_map, _cue_path_near(pgen, ground_entries))

	if not fabric_patches.is_empty():
		_add_patch_fabric(chunk_root, fabric_patches)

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
				# ... but the paving itself is the DISTRICT'S surface wherever it names one. A single
				# material built from the city's paving laid a grey pad under every basin tile, and on
				# white chalk that pad reads as a dark hexagon of grid: the tile's own footprint, drawn.
				# A district with no surface of its own IS the city, which is why the fallback is this
				# material and not a third one.
				# Paved ground: the authored tiles' plaza base, and the path hex's pavement (the
				# sidewalk the carriageway is cut into -- PathView lays the tarmac on top). Both are
				# painted with the triplanar paving. Their vertex colours are TINTS near white, never
				# final albedos — see BiomeTileModels._build_block_foundation for why that matters.
				# `street_foundation` carries the build-zone cue in those tints, so buildable ground
				# still reads as buildable. NOTE: those tints are the URBAN palette's — see the
				# per-biome build cue in MapBalanceData's roadmap note.
				var district_ground: StandardMaterial3D = _ground_surface_material(bucket_biome)
				mat = district_ground if district_ground != null else _foundation_material
			elif arch_id == UNMAPPED_ARCHETYPE:
				# The frontier takes the district's own ground surface, exactly as that district's tiles
				# do — it is the same ground, unlit (see `FRONTIER_GROUND_TINT` and `_build_unmapped`).
				# Its dim is the instance colour, so what recedes is the VALUE; the shape stays the
				# world's, and the frontier stops being a field of black hexagons.
				var frontier_ground: StandardMaterial3D = _ground_surface_material(bucket_biome)
				if frontier_ground != null:
					mat = frontier_ground
				elif _foundation_material != null:
					mat = _foundation_material
			elif _is_district_ground_archetype(arch_id):
				# A DISTRICT's own ground: its surface texture in place of the city's paving (or of a
				# bare vertex colour), with the district palette still arriving as the vertex tint.
				var surface: StandardMaterial3D = _ground_surface_material(bucket_biome)
				if surface != null:
					mat = surface

		var mmi := MultiMeshInstance3D.new()
		# The biome is in the node name too: two districts in one chunk can produce the same
		# archetype+zone name, and Godot would silently rename one of them.
		mmi.name = "%s_%s" % [biome_id, "authored_%s" % arch_id if is_auth else "%s_%s" % [arch_id, "zone" if in_z else "outer"]]
		mmi.material_override = mat
		# FLAT GROUND DOES NOT CAST (see GROUND_DRESSING_MAX_HEIGHT): the authored tiles are measured,
		# because their mesh is already fitted to final size; the procedural ones are judged by name,
		# because a procedural prism's bounds include the depth it is sunk by.
		var casts_shadow: bool = (mesh.get_aabb()).size.y > GROUND_DRESSING_MAX_HEIGHT
		if not is_auth:
			casts_shadow = not _is_ground_dressing(arch_id)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
## True for the archetypes painted with a DISTRICT's own ground surface: its ground, and the pads it
## draws under the player's own towers. Both are the district's ground; the city's equivalents are
## authored (paving, lots) and take the paving material instead.
## Ground dressing this tall or shorter does not CAST a shadow. A plate a few centimetres thick still
## throws a full hexagon of shadow onto the ground beside it, and over the basin's chalk that shadow
## reads as a black hex that is not there — the "random darkened hexes" a player reports. It still
## RECEIVES shadows: the buildings standing on it must keep grounding it.
const GROUND_DRESSING_MAX_HEIGHT: float = 0.30


## The frontier's ground is the district's own SURFACE multiplied by this: the ground is there, it is
## simply not lit yet. Low enough that the road's arrival visibly lights it up, high enough that it is
## ground rather than a hole. A value is what makes the frontier recede now — never a shape.
const FRONTIER_GROUND_TINT: Color = Color(0.34, 0.35, 0.38)


## Whether a PROCEDURAL ground tile is dressing rather than a building, by name.
##
## Authored tiles are measured instead (their mesh is fitted to final size before it is handed over), so
## this covers only the procedural ones — whose prisms carry their sunk depth in the same bounds and
## would otherwise measure as thick.
static func _is_ground_dressing(archetype_id: String) -> bool:
	if archetype_id == UNMAPPED_ARCHETYPE or archetype_id == "road_tile" \
			or archetype_id == "block_foundation" or archetype_id == "street_foundation":
		return true
	if archetype_id.begins_with("pad_") or archetype_id.begins_with("street_lot"):
		return true
	return _is_district_ground_archetype(archetype_id)


static func _is_district_ground_archetype(archetype_id: String) -> bool:
	if archetype_id == _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE:
		return true
	return _BiomeTileModels.DISTRICT_PAD_ARCHETYPES.has(archetype_id)


## Adds the chunk's continuous ground: one mesh and one material for every mapped hex in the chunk.
##
## The mesh is built from [param entries] (`{ "hex", "cue" }` each), the district field that answers the
## blend at every vertex position, and the lane hexes near this chunk ([param cue_path]) the build cue's
## ribbon is measured against — see [ContinuousGround] for why position-sampling is what makes the
## surface continuous rather than merely joined.
func _add_continuous_ground(
	chunk_root: Node3D, entries: Array, district_map: DistrictMap, cue_path: PackedVector2Array
) -> void:
	var built: Dictionary = _ContinuousGround.build(entries, district_map, cue_path)
	var mesh: ArrayMesh = built.get("mesh") as ArrayMesh
	if mesh == null:
		return
	var districts: Array[String] = []
	for id: Variant in (built.get("districts", []) as Array):
		districts.append(String(id))
	var mi := MeshInstance3D.new()
	mi.name = "continuous_ground"
	mi.mesh = mesh
	mi.material_override = _continuous_ground_material(districts)
	mi.set_meta("continuous_ground", true)
	# A chunk built while build mode is already active has to dim immediately, like the authored tiles.
	mi.transparency = (1.0 - BUILD_MODE_TILESET_ALPHA) if is_build_mode_dimmed else 0.0
	chunk_root.add_child(mi)


## The lane hex centres within reach of one chunk's ground, in fractional axial coordinates — the input
## the build cue's ribbon is measured against.
##
## Gathered from the CHUNK's side: the lanes are scanned once and filtered by the chunk's own bounding
## box, padded by six. The pad safes the filter because the hex metric between two hexes is at least
## their largest axis offset, so a lane hex the ground could reach (four and a half hexes at most) is
## inside a six-hex pad — and a lane hex outside it is one no vertex would have found anyway. A chunk
## with no lane within reach returns an empty list, and its ground draws no ribbon at all.
func _cue_path_near(pgen: PathGenerator, entries: Array) -> PackedVector2Array:
	const PAD: int = 6
	var min_q: int = 1 << 30
	var max_q: int = -(1 << 30)
	var min_r: int = 1 << 30
	var max_r: int = -(1 << 30)
	for entry: Dictionary in entries:
		var h: Vector2i = entry["hex"] as Vector2i
		min_q = mini(min_q, h.x)
		max_q = maxi(max_q, h.x)
		min_r = mini(min_r, h.y)
		max_r = maxi(max_r, h.y)
	var out := PackedVector2Array()
	for lane_i: int in range(pgen.get_lane_count()):
		for h: Vector2i in pgen.get_lane(lane_i):
			if h.x < min_q - PAD or h.x > max_q + PAD or h.y < min_r - PAD or h.y > max_r + PAD:
				continue
			out.append(Vector2(h))
	return out


## Draws a chunk's DISTRICT FABRIC: one MultiMesh per kit archetype, holding every block the chunk's
## own anchors place.
##
## These are the first objects in the project drawn with no reference to a hex at all. The kit's offsets
## and rotations place them, their silhouettes cross hex edges, and they carry no pad: the ground runs
## under them exactly as it runs under a tile. The chunk that holds an anchor draws that anchor's whole
## composition, so a block overhanging into a neighbour chunk is still drawn once, by its owner.
func _add_patch_fabric(chunk_root: Node3D, patches: Dictionary) -> void:
	var by_key: Dictionary = {}
	var order: Array[String] = []
	for anchor: Vector2i in patches.keys():
		var kit: PatchKitData = patches[anchor] as PatchKitData
		if kit == null:
			continue
		var anchor_w: Vector3 = _HexMath.hex_to_world(anchor, 0.0)
		for i: int in range(kit.block_count()):
			# Bucketed per BLOCK, not per kit: one kit may mix models (a commercial slab beside a low
			# shed beside a tenement), and a bucket is one draw call per (archetype, biome) either way.
			var key: String = kit.archetype_at(i) + "|" + kit.biome
			if not by_key.has(key):
				by_key[key] = {"kit": kit, "archetype": kit.archetype_at(i), "xforms": []}
				order.append(key)
			(by_key[key]["xforms"] as Array).append(Transform3D(
				Basis(Vector3.UP, kit.yaw_at(i)), anchor_w + kit.block_offsets[i]))
	order.sort()   # buckets must not depend on dictionary iteration order
	for key2: String in order:
		var group: Dictionary = by_key[key2]
		var kit2: PatchKitData = group["kit"] as PatchKitData
		var arch: String = String(group["archetype"])
		var entry: Dictionary = _AuthoredTileModels.get_entry(arch, kit2.biome)
		var mesh: Mesh = entry.get("mesh") as Mesh
		var mat: Material = entry.get("material") as Material
		if mesh == null or mat == null:
			push_error("[TerrainView] district fabric '%s' has no authored entry; %d block(s) are not drawn." % [
				arch, (group["xforms"] as Array).size()])
			continue
		var xforms2: Array = group["xforms"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms2.size()
		for i: int in range(xforms2.size()):
			mm.set_instance_transform(i, xforms2[i] as Transform3D)
		var mi := MultiMeshInstance3D.new()
		mi.name = "patch_fabric_" + arch
		mi.multimesh = mm
		mi.material_override = mat
		mi.set_meta("patch_fabric", true)
		mi.transparency = (1.0 - BUILD_MODE_TILESET_ALPHA) if is_build_mode_dimmed else 0.0
		chunk_root.add_child(mi)


## The material one chunk's ground is drawn with: the blend shader, bound to the districts that chunk
## actually holds. Cached per district triple — a run has a handful of them, and each costs three loads.
func _continuous_ground_material(districts: Array[String]) -> ShaderMaterial:
	var key: String = "|".join(districts)
	var cached: Variant = _continuous_ground_materials.get(key)
	if cached != null:
		return cached as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = _GROUND_SHADER
	# Set EXPLICITLY from the theme, never left to the shader's own defaults: a value that lives only in
	# a shader's uniform is a value two places can disagree about — the ground once read black exactly
	# where it could be seen (a composition's floor) while this code believed it was lit like its
	# neighbours. The ambient cue's colours are theme data, and its GEOMETRY belongs to the rule itself
	# (`ContinuousGround`, which derives the ribbon from the build zone's own distance).
	mat.set_shader_parameter("cue_band_tint", theme_data.ambient_build_zone_color)
	mat.set_shader_parameter("cue_edge_tint", theme_data.ambient_build_zone_border_color)
	var slots: Array[String] = ["a", "b", "c"]
	for i: int in range(slots.size()):
		# A chunk naming fewer districts binds the first one again: its weight is zero, so it draws
		# nothing, but every sampler stays defined.
		var id: String = ""
		if i < districts.size():
			id = districts[i]
		elif not districts.is_empty():
			id = districts[0]
		var cfg: Dictionary = _ground_surface_config(_biome_by_id(id))
		var albedo: Texture2D = cfg.get("albedo") as Texture2D
		var normal_tex: Texture2D = cfg.get("normal") as Texture2D
		mat.set_shader_parameter("ground_%s" % slots[i], albedo)
		# A district with no derived normal map gets a FLAT one, never its own albedo: the shader blends
		# three normal maps unconditionally, so an albedo in that slot is not "no normal", it is a random
		# normal — which is how the city's ground shaded black under a mix of districts.
		mat.set_shader_parameter("normal_%s" % slots[i], normal_tex if normal_tex != null else _flat_normal())
		mat.set_shader_parameter("uv_scale_%s" % slots[i], float(cfg.get("uv_scale", 1.15)))
		mat.set_shader_parameter("value_%s" % slots[i], float(cfg.get("value", 1.0)))
	_continuous_ground_materials[key] = mat
	return mat


## A 1x1 flat normal map (0.5, 0.5, 1.0), shared by every material that needs one.
static func _flat_normal() -> Texture2D:
	if _flat_normal_texture == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGB8)
		img.set_pixel(0, 0, Color(0.5, 0.5, 1.0))
		_flat_normal_texture = ImageTexture.create_from_image(img)
	return _flat_normal_texture


## A district's ground surface in the form the blend shader wants it: its albedo and normal textures plus
## the two numbers the per-hex materials carry (world units per repeat, and the value lift).
##
## A district that names no surface of its own is the CITY: authored paving, which is what its hexes have
## always stood on — so the city keeps its own material rather than being special-cased out of the blend.
func _ground_surface_config(biome: BiomeData) -> Dictionary:
	var cfg: Dictionary = {}
	if biome != null and not biome.ground_surface.is_empty():
		cfg = GROUND_SURFACES.get(biome.ground_surface, {}) as Dictionary
	if cfg.is_empty():
		return {
			"albedo": load(FOUNDATION_PAVING_TEX) as Texture2D,
			"normal": null,
			"uv_scale": 1.15,
			"value": 1.35,
		}
	var albedo_path: String = String(cfg.get("albedo", ""))
	var normal_path: String = String(cfg.get("normal", ""))
	var albedo: Texture2D = null
	if not albedo_path.is_empty() and ResourceLoader.exists(albedo_path):
		albedo = load(albedo_path) as Texture2D
	var normal_tex: Texture2D = null
	if not normal_path.is_empty() and ResourceLoader.exists(normal_path):
		normal_tex = load(normal_path) as Texture2D
	return {
		"albedo": albedo,
		"normal": normal_tex,
		"uv_scale": float(cfg.get("uv_scale", 1.15)),
		"value": float(cfg.get("value", 1.0)),
	}


## The material [param biome]'s ground is painted with, or null when it names no surface (or its files
## are missing) — in which case the caller keeps the flat vertex-colour ground.
func _ground_surface_material(biome: BiomeData) -> StandardMaterial3D:
	if biome == null or biome.ground_surface.is_empty():
		return null
	if _ground_surface_materials.has(biome.id):
		return _ground_surface_materials[biome.id] as StandardMaterial3D
	var cfg: Dictionary = GROUND_SURFACES.get(biome.ground_surface, {}) as Dictionary
	var made: StandardMaterial3D = null
	if cfg.is_empty():
		push_error("TerrainView: biome '%s' names ground surface '%s', which is not in GROUND_SURFACES"
			% [biome.id, biome.ground_surface])
	else:
		made = _make_ground_surface_material(cfg, biome.ground_surface)
	_ground_surface_materials[biome.id] = made
	return made


## Builds one district ground-surface material. Vertex colour stays the TINT and the texture the
## material — the same division the paving uses, so the districts' build-zone cue tints (which live in
## the ground's vertex colours) still read through it.
func _make_ground_surface_material(cfg: Dictionary, surface_id: String) -> StandardMaterial3D:
	var albedo_path: String = String(cfg.get("albedo", ""))
	if albedo_path.is_empty() or not ResourceLoader.exists(albedo_path):
		push_error("TerrainView: ground surface '%s' has no albedo at '%s'" % [surface_id, albedo_path])
		return null
	var mat := StandardMaterial3D.new()
	# A GROUND surface is the most oblique thing in the game — a flat plane under a ~35-degree camera —
	# so it is the surface that loses the most to a non-anisotropic filter. See
	# AuthoredTileModels._build_material for why the project-level setting alone does nothing.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = load(albedo_path) as Texture2D
	var value: float = float(cfg.get("value", 1.0))
	mat.albedo_color = Color(value, value, value, 1.0)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * float(cfg.get("uv_scale", 1.15))
	mat.roughness = 0.88
	var normal_path: String = String(cfg.get("normal", ""))
	if not normal_path.is_empty():
		if ResourceLoader.exists(normal_path):
			mat.normal_enabled = true
			mat.normal_texture = load(normal_path) as Texture2D
			mat.normal_scale = 1.0
		else:
			# The surface still draws, but the guard in test_district_kit exists to make this loud.
			push_error("TerrainView: ground surface '%s' has no derived normal map at '%s'"
				% [surface_id, normal_path])
	var orm_path: String = String(cfg.get("orm", ""))
	if not orm_path.is_empty() and ResourceLoader.exists(orm_path):
		mat.roughness_texture = load(orm_path) as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return mat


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

