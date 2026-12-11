## BiomeTileModels
##
## Procedural 3D tile mesh generator for map biomes (currently shipping with the
## "urban_center" biome). Builds and caches vertex-colored [ArrayMesh] assets for:
##   • Unbuildable tiles: 4 distinct Skyscraper variants (tall glass/concrete towers)
##   • Buildable tiles: 4 distinct Urban District archetypes (Commercial, Industrial,
##     Residential/Tenement, and Transit Plaza blocks)
##   • Tower-occupied tiles: 3 Cleared Street Lot variants (buildings removed, leaving
##     curbstones, crosswalks, manholes, and perimeter street furniture under the tower)
##   • Path tiles: Urban avenue / asphalt roadway with curbstones and lane markings
class_name BiomeTileModels
extends RefCounted

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")
const _BiomeData = preload("res://scripts/world/biome_data.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")

static var _tile_mesh_cache: Dictionary = {}


static func clear_caches() -> void:
	_tile_mesh_cache.clear()


## Appends a pointy-top hexagonal prism (or ring) to [param acc] centered at [param center].
static func _add_hex_prism(
	acc: _PlaceholderModels.MeshAccumulator,
	outer_radius: float,
	height: float,
	y_bottom: float,
	col: Color
) -> void:
	var prism: ArrayMesh = _HexMath.build_hex_prism_mesh(outer_radius, height)
	var xform := Transform3D(Basis.IDENTITY, Vector3(0.0, y_bottom + height * 0.5, 0.0))
	acc.append_primitive(prism, xform, col)


static func _add_hex_ring(
	acc: _PlaceholderModels.MeshAccumulator,
	outer_radius: float,
	inner_radius: float,
	y_pos: float,
	col: Color
) -> void:
	var ring: ArrayMesh = _HexMath.build_hex_ring_mesh(outer_radius, inner_radius)
	var xform := Transform3D(Basis.IDENTITY, Vector3(0.0, y_pos, 0.0))
	acc.append_primitive(ring, xform, col)


## Adds the common street-level hex foundation (Y = -0.16 .. 0.0) with asphalt,
## sidewalk curb ring, and subtle street corner markings.
static func _add_street_foundation(
	acc: _PlaceholderModels.MeshAccumulator,
	biome: BiomeData,
	is_build_zone: bool = false
) -> void:
	var asphalt: Color = biome.street_asphalt_color.lightened(0.06) if is_build_zone else biome.street_asphalt_color.darkened(0.12)
	var curb: Color = biome.build_zone_curb_color.lightened(0.14) if is_build_zone else biome.sidewalk_curb_color.darkened(0.15)

	# Main hex street slab (top surface at Y = 0.0)
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.96, 0.16, -0.16, asphalt)
	# Sidewalk/curb border ring slightly proud at Y = 0.008
	_add_hex_ring(acc, _HexMath.HEX_SIZE * 0.94, _HexMath.HEX_SIZE * 0.80, 0.008, curb)
	# Inner sidewalk paving pad
	var inner_pad_col: Color = asphalt.lightened(0.12) if is_build_zone else asphalt.lightened(0.03)
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.79, 0.012, -0.004, inner_pad_col)


## The unmapped tile: the ground the player has not reached.
##
## ONE flat slab in a dark slate, plus a barely-lifted inner hex so the unmapped area still reads as a
## GRID rather than as an empty plane the player could think is a rendering fault. No biome is
## consulted, so it is identical on every district's edge, and it is one bucket no matter how much of
## the board is unmapped.
##
## The values are LINEAR albedos, so they are much smaller numbers than they look: this mesh is
## THE FRONTIER IS GROUND, UNLIT — not a black tile.
##
## It used to be a near-black prism (0.019) with its own inner plate, one per unrevealed hex. A player
## reads that as a broken black hex: a hole in the world, one hexagon at a time, with a rim that draws
## the very grid the overhaul is trying to lose. So the mesh is FLAT and NEUTRAL, and the dim arrives as
## the instance colour, where the renderer can put the DISTRICT'S OWN ground surface on every district
## and let the value vary per hex.
##
## It still recedes — that was the point of the near-black — but now in VALUE rather than in shape: 0.10
## of the old untextured scheme was tried first and rendered as a light grey bigger and louder than the
## city it surrounds, which is why the recede is measured against the surface it stands beside.
static func _build_unmapped(acc: _PlaceholderModels.MeshAccumulator) -> void:
	# Tops at -0.02: the same GRADE_SINK the continuous ground uses, so the frontier meets the lit ground
	# FLUSH. A 0.16-tall prism's side face is a step you can see along the whole seam.
	#
	# 1.01 of the cell, not the 0.96 the other tiles use: a revealed tile's 4% margin is covered by the
	# continuous ground running under it, and the frontier has no such surface beneath — so its margin is
	# a trench 0.06 deep, and a trench per hex is a dark hex outline. The overlap is a hair, and the
	# ground is textured in WORLD space, so the doubled strip is the same texel either way.
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 1.01, 0.06, -0.08, Color.WHITE)


## Returns a cached [ArrayMesh] for the given [param biome], [param archetype_id],
## and [param is_build_zone] state.
# ==============================================================================
# DISTRICT KIT: GROUND AND PADS (procedural, palette-driven)
# ==============================================================================

## The archetype a DISTRICT draws its buildable ground with, and the one an authored district tile
## names as its `"foundation"`.
##
## It exists because `street_foundation` is not a neutral ground: it is a *tint* into the shared urban
## plaza paving, so a district using it stands on city pavement. A district's ground is the district's
## (chalk lakebed, packed dirt, buckled asphalt), so this builder reads the palette and is drawn
## UNTEXTURED (the chunk material) — here the vertex colour IS the albedo, not a tint.
const DISTRICT_GROUND_ARCHETYPE: String = "district_ground"

## The cleared pad a district draws under a tower it hosts (its `street_lot_variants`).
##
## Three, because the variant-spread rule (`BiomeData.MIN_SPREAD_VARIANT_COUNT`) needs three to forbid
## an identical run of three; palette-driven, because the pad is only ever seen under the player's own
## tower and does not deserve an authored kit of its own. `block_foundation`'s four rim planters and the
## street lot's crosswalk stripes are URBAN props — a district wants the *kind* of clearance it would
## actually make: a poured pad, a gravel working, or scraped earth.
const DISTRICT_PAD_ARCHETYPES: Array[String] = [
	"pad_poured_concrete",
	"pad_gravel",
	"pad_packed_dirt",
]


## The ground of a district hex: paving in the district's own palette, with its own build-zone cue.
##
## The build cue is the load-bearing part — it is how "you may build here" reads on ground that is not
## the city's — so it comes from `build_zone_curb_color` rather than from the urban green the shared
## street foundation hardcodes.
static func _build_district_ground(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	var ground: Color = b.street_asphalt_color.lightened(0.10) if in_zone else b.street_asphalt_color.darkened(0.06)
	var rim: Color = b.build_zone_curb_color.lightened(0.10) if in_zone else b.sidewalk_curb_color.darkened(0.18)
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.96, 0.16, -0.16, ground)
	_add_hex_ring(acc, _HexMath.HEX_SIZE * 0.94, _HexMath.HEX_SIZE * 0.80, 0.008, rim)
	# A faintly darker inner plate, so a row of ground hexes does not read as one flat sheet.
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.79, 0.008, -0.002, ground.darkened(0.06))


## The cleared-ground cue every district pad carries: a hazard ring under the tower, in the district's
## own marking colour. Kept at the urban lot's radius so a tower's footprint covers the same ground in
## every district.
static func _add_pad_ring(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData) -> void:
	_add_hex_ring(acc, 0.66, 0.54, 0.014, b.road_marking_color.darkened(0.15))


## Poured concrete pad: the works' own clearance. A swept slab, a kerb block and a cable coil — the
## vocabulary of a site that was poured and then left, which is what the Cooling Basin does everywhere.
static func _build_pad_poured_concrete(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_build_district_ground(acc, b, in_zone)
	_add_pad_ring(acc, b)
	var slab: Color = b.sidewalk_curb_color.lightened(0.16)
	_add_hex_prism(acc, 0.52, 0.02, -0.002, slab)
	# Kerb block and a coiled cable at the rim (outside the 0.54 tower radius, so both stay visible
	# with a tower standing here).
	acc.add_box(Vector3(0.16, 0.10, 0.10), Vector3(0.70, 0.05, 0.30), slab.darkened(0.18))
	for coil_i in range(3):
		acc.add_cyl(0.10, 0.11, 0.02, Vector3(-0.70, 0.01 + float(coil_i) * 0.02, -0.28), b.skyscraper_frame_color, Vector3.ZERO, 8)


## Gravel working: a spread pad with ruts, pallets and drums. The Write-Off Belt's clearance — the ground
## was worked, not built on.
static func _build_pad_gravel(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_build_district_ground(acc, b, in_zone)
	_add_pad_ring(acc, b)
	var spread: Color = b.sidewalk_curb_color.lightened(0.05)
	_add_hex_prism(acc, 0.52, 0.02, -0.002, spread)
	# Two tyre ruts across the pad (a spread pad is driven over, and the wear is what says so).
	for rut in [-0.14, 0.14]:
		acc.add_box(Vector3(0.74, 0.006, 0.06), Vector3(0.0, 0.022, rut), spread.darkened(0.30))
	# Pallet stack and two drums at the rim.
	acc.add_box(Vector3(0.22, 0.05, 0.16), Vector3(-0.70, 0.03, 0.28), Color(0.34, 0.26, 0.17))
	acc.add_box(Vector3(0.20, 0.04, 0.14), Vector3(-0.70, 0.07, 0.28), Color(0.30, 0.23, 0.16))
	acc.add_cyl(0.07, 0.07, 0.19, Vector3(0.71, 0.095, -0.26), Color(0.42, 0.33, 0.24), Vector3.ZERO, 8)
	acc.add_cyl(0.07, 0.07, 0.19, Vector3(0.62, 0.095, -0.36), Color(0.36, 0.29, 0.22), Vector3.ZERO, 8)


## Packed earth: scraped ground, cut stumps and a log stack. The Unceded Greenbelt's clearance — the
## cult does not pave, it cuts.
static func _build_pad_packed_dirt(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_build_district_ground(acc, b, in_zone)
	_add_pad_ring(acc, b)
	var earth: Color = b.street_asphalt_color.lightened(0.04)
	_add_hex_prism(acc, 0.52, 0.02, -0.002, earth)
	# Cut stumps on a low ring, and a stack of felled logs at one edge.
	for stump_i in range(4):
		var ang: float = TAU * float(stump_i) / 4.0
		acc.add_cyl(0.055, 0.065, 0.10,
			Vector3(cos(ang) * 0.68, 0.05, sin(ang) * 0.68), Color(0.26, 0.19, 0.13), Vector3.ZERO, 7)
	acc.add_cyl(0.05, 0.05, 0.42, Vector3(0.62, 0.05, 0.0), Color(0.22, 0.16, 0.11),
		Vector3(0.0, 0.0, PI * 0.5), 7)


static func get_tile_mesh(biome: BiomeData, archetype_id: String, is_build_zone: bool = false) -> ArrayMesh:
	var b: BiomeData = biome if biome != null else _BiomeLibrary.get_default_biome()
	var key: String = "%s:%s:%s" % [b.id, archetype_id, "zone" if is_build_zone else "outer"]
	if _tile_mesh_cache.has(key):
		return _tile_mesh_cache[key] as ArrayMesh
	var acc := _PlaceholderModels.MeshAccumulator.new()
	match archetype_id:
		"skyscraper_monolith":
			_build_skyscraper_monolith(acc, b, is_build_zone)
		"skyscraper_stepped":
			_build_skyscraper_stepped(acc, b, is_build_zone)
		"skyscraper_twin_spire":
			_build_skyscraper_twin_spire(acc, b, is_build_zone)
		"skyscraper_helipad":
			_build_skyscraper_helipad(acc, b, is_build_zone)
		"commercial_district":
			_build_commercial_district(acc, b, is_build_zone)
		"industrial_district":
			_build_industrial_district(acc, b, is_build_zone)
		"residential_district":
			_build_residential_district(acc, b, is_build_zone)
		"plaza_district":
			_build_plaza_district(acc, b, is_build_zone)
		"street_lot_crosswalk":
			_build_street_lot_crosswalk(acc, b, is_build_zone)
		"street_lot_plaza":
			_build_street_lot_plaza(acc, b, is_build_zone)
		"street_lot_utility":
			_build_street_lot_utility(acc, b, is_build_zone)
		"road_tile":
			_build_road_tile(acc, b)
		"block_foundation":
			# Ground-only tile for an unbuildable hex whose BUILDING is an authored GLB
			# (see AuthoredTileModels): the model is mounted on top of this plaza base.
			_build_block_foundation(acc, b, is_build_zone)
		"street_foundation":
			# Ground-only street tile for a BUILDABLE hex (district) or a tower-occupied one
			# (street lot) whose buildings/furniture are an authored GLB.
			_build_street_foundation(acc, b, is_build_zone)
		"unmapped":
			# The ground the player has not reached yet. Deliberately ONE flat slab with no kerb, no
			# markings and no biome content: unmapped ground must read as "nothing here yet", not as a
			# darker neighbourhood, and it must cost one draw call for however much of the board it
			# covers. `RevealField` is what turns these into real tiles as the road grows.
			_build_unmapped(acc)
		DISTRICT_GROUND_ARCHETYPE:
			# The ground a district's authored tile stands on, and the district's own buildable ground.
			_build_district_ground(acc, b, is_build_zone)
		"pad_poured_concrete":
			_build_pad_poured_concrete(acc, b, is_build_zone)
		"pad_gravel":
			_build_pad_gravel(acc, b, is_build_zone)
		"pad_packed_dirt":
			_build_pad_packed_dirt(acc, b, is_build_zone)
		_:
			# An id with no builder. In the CITY that is the commercial block — the urban kit's default
			# look, and the behaviour every existing caller relies on. In a DISTRICT it is bare district
			# ground, deliberately: planting an urban block on a salt flat is exactly the artifact the
			# district kits exist to remove, so a district whose id is missing (or whose GLB failed)
			# degrades to its own ground rather than to a skyscraper. `AuthoredTileModels` push_errors on a
			# missing GLB; this covers the id.
			if b.id == _BiomeLibrary.get_default_biome().id:
				_build_commercial_district(acc, b, is_build_zone)
			else:
				_build_district_ground(acc, b, is_build_zone)

	var built: ArrayMesh = acc.build()
	_tile_mesh_cache[key] = built
	return built


## Builds and caches every tile [param biome] can draw, and returns how long it took in milliseconds.
##
## This exists because the authored tiles are built LAZILY: the first chunk that needs one pays for
## loading its GLB, walking it, fitting it to the hex and baking an ArrayMesh, and that bill lands inside
## the frame drawing the chunk. Measured cold on the Urban Center's eleven archetypes: **366 ms total,
## 21-102 ms each** — a chunk that first touches three or four of them is a single multi-hundred-millisecond
## frame no per-frame budget can prevent, because the budget is spent BETWEEN chunks, not inside one.
##
## Warming is therefore done once, at the moment the world is first drawn, where a slow frame is a load
## rather than a stutter. Both zone flags are warmed: an archetype's authored entry is shared, but its
## street foundation differs between the build-zone and outer variants.
static func prewarm_biome(biome: BiomeData) -> float:
	var b: BiomeData = biome if biome != null else _BiomeLibrary.get_default_biome()
	var arches: Array[String] = []
	arches.append_array(b.unbuildable_variants)
	arches.append_array(b.district_types)
	arches.append_array(b.street_lot_variants)
	arches.append("street_foundation")
	arches.append("unmapped")
	var started: int = Time.get_ticks_usec()
	for archetype_id: String in arches:
		get_tile_mesh(b, archetype_id, false)
		get_tile_mesh(b, archetype_id, true)
	return (Time.get_ticks_usec() - started) / 1000.0


# ==============================================================================
# UNBUILDABLE TILES: SKYSCRAPERS
# ==============================================================================

static func _build_skyscraper_monolith(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var glass: Color = b.skyscraper_glass_color
	var frame: Color = b.skyscraper_frame_color
	var win_c: Color = b.window_glow_primary
	var win_g: Color = b.window_glow_secondary

	# Podium lobby
	acc.add_box(Vector3(0.92, 0.24, 0.92), Vector3(0.0, 0.12, 0.0), frame)
	# Main glass monolith shaft (height 1.75)
	acc.add_box(Vector3(0.72, 1.50, 0.72), Vector3(0.0, 0.99, 0.0), glass)
	# Corner steel mullions
	for sx in [-0.36, 0.36]:
		for sz in [-0.36, 0.36]:
			acc.add_box(Vector3(0.07, 1.54, 0.07), Vector3(sx, 0.99, sz), frame.darkened(0.15))
	# Horizontal lit window bands
	for band_i in range(5):
		var wy: float = 0.42 + float(band_i) * 0.27
		var wcol: Color = win_c if (band_i % 2 == 0) else win_g
		acc.add_box(Vector3(0.75, 0.05, 0.64), Vector3(0.0, wy, 0.0), wcol)
		acc.add_box(Vector3(0.64, 0.05, 0.75), Vector3(0.0, wy, 0.0), wcol)
	# Penthouse + antenna spire
	acc.add_box(Vector3(0.46, 0.20, 0.46), Vector3(0.0, 1.84, 0.0), frame)
	acc.add_cyl(0.02, 0.035, 0.32, Vector3(0.10, 2.08, 0.0), frame.lightened(0.2), Vector3.ZERO, 6)
	acc.add_sphere(0.045, 0.09, Vector3(0.10, 2.25, 0.0), b.window_glow_accent, Vector3.ZERO, 6, 4)


static func _build_skyscraper_stepped(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var glass: Color = b.skyscraper_glass_color.lightened(0.05)
	var frame: Color = b.skyscraper_frame_color
	var win_gold: Color = b.window_glow_secondary

	# Tier 1 base block
	acc.add_box(Vector3(0.94, 0.62, 0.94), Vector3(0.0, 0.31, 0.0), frame)
	acc.add_box(Vector3(0.97, 0.06, 0.80), Vector3(0.0, 0.45, 0.0), win_gold)
	acc.add_box(Vector3(0.80, 0.06, 0.97), Vector3(0.0, 0.45, 0.0), win_gold)
	# Tier 2 setback block
	acc.add_box(Vector3(0.68, 0.58, 0.68), Vector3(0.0, 0.91, 0.0), glass)
	acc.add_box(Vector3(0.71, 0.06, 0.56), Vector3(0.0, 0.92, 0.0), b.window_glow_primary)
	acc.add_box(Vector3(0.56, 0.06, 0.71), Vector3(0.0, 1.08, 0.0), win_gold)
	# Tier 3 upper tower + illuminated art-deco pyramid crown
	acc.add_box(Vector3(0.44, 0.48, 0.44), Vector3(0.0, 1.44, 0.0), frame.lightened(0.08))
	acc.add_box(Vector3(0.47, 0.06, 0.34), Vector3(0.0, 1.50, 0.0), b.window_glow_primary)
	acc.add_cone(0.30, 0.34, Vector3(0.0, 1.85, 0.0), win_gold, Vector3.ZERO, 4)


static func _build_skyscraper_twin_spire(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var glass: Color = b.skyscraper_glass_color
	var frame: Color = b.skyscraper_frame_color

	# Shared podium
	acc.add_box(Vector3(0.96, 0.20, 0.86), Vector3(0.0, 0.10, 0.0), frame)
	# North-West Tower (Taller)
	acc.add_box(Vector3(0.38, 1.56, 0.46), Vector3(-0.24, 0.98, -0.06), glass)
	for wy in [0.46, 0.78, 1.10, 1.42]:
		acc.add_box(Vector3(0.41, 0.05, 0.38), Vector3(-0.24, wy, -0.06), b.window_glow_primary)
	# South-East Tower (Slightly shorter, neon accent)
	acc.add_box(Vector3(0.38, 1.28, 0.46), Vector3(0.24, 0.84, 0.06), glass.darkened(0.1))
	for wy in [0.42, 0.74, 1.06]:
		acc.add_box(Vector3(0.41, 0.05, 0.38), Vector3(0.24, wy, 0.06), b.window_glow_accent)
	# Elevated skybridge connecting the two towers
	acc.add_box(Vector3(0.36, 0.14, 0.22), Vector3(0.0, 0.92, 0.0), b.window_glow_primary)
	# Twin spires
	acc.add_cyl(0.02, 0.03, 0.28, Vector3(-0.24, 1.90, -0.06), frame.lightened(0.2), Vector3.ZERO, 6)
	acc.add_cyl(0.02, 0.03, 0.24, Vector3(0.24, 1.60, 0.06), frame.lightened(0.2), Vector3.ZERO, 6)


static func _build_skyscraper_helipad(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var glass: Color = b.skyscraper_glass_color
	var frame: Color = b.skyscraper_frame_color

	# Octagonal / hex-cut heavy corporate high-rise
	acc.add_cyl(0.54, 0.58, 1.42, Vector3(0.0, 0.71, 0.0), glass, Vector3.ZERO, 8)
	acc.add_box(Vector3(0.84, 1.36, 0.44), Vector3(0.0, 0.68, 0.0), frame)
	for wy in [0.34, 0.64, 0.94, 1.24]:
		acc.add_cyl(0.56, 0.56, 0.05, Vector3(0.0, wy, 0.0), b.window_glow_primary, Vector3.ZERO, 8)
	# Rooftop helipad deck + yellow 'H' marking
	acc.add_cyl(0.46, 0.48, 0.06, Vector3(0.0, 1.45, 0.0), frame.darkened(0.25), Vector3.ZERO, 10)
	acc.add_torus(0.34, 0.38, Vector3(0.0, 1.48, 0.0), b.window_glow_secondary, Vector3.ZERO, 10, 6)
	acc.add_box(Vector3(0.05, 0.02, 0.26), Vector3(-0.09, 1.49, 0.0), b.window_glow_secondary)
	acc.add_box(Vector3(0.05, 0.02, 0.26), Vector3(0.09, 1.49, 0.0), b.window_glow_secondary)
	acc.add_box(Vector3(0.18, 0.02, 0.05), Vector3(0.0, 1.49, 0.0), b.window_glow_secondary)


# ==============================================================================
# BUILDABLE TILES: URBAN DISTRICTS (Removed when a tower is placed on the tile)
# ==============================================================================

static func _build_commercial_district(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var shop_a := Color(0.26, 0.28, 0.36)
	var shop_b := Color(0.32, 0.24, 0.34)
	# Corner storefront building + neon sign + awning
	acc.add_box(Vector3(0.46, 0.34, 0.36), Vector3(-0.18, 0.17, -0.16), shop_a)
	acc.add_box(Vector3(0.48, 0.05, 0.14), Vector3(-0.18, 0.16, 0.06), b.window_glow_accent, Vector3(18.0, 0.0, 0.0))
	acc.add_box(Vector3(0.36, 0.12, 0.04), Vector3(-0.18, 0.40, -0.02), b.window_glow_primary)
	# Second low-rise arcade/diner across the alley
	acc.add_box(Vector3(0.36, 0.24, 0.42), Vector3(0.24, 0.12, 0.12), shop_b)
	acc.add_box(Vector3(0.04, 0.10, 0.32), Vector3(0.05, 0.28, 0.12), b.window_glow_secondary)
	# Streetlight at corner
	acc.add_cyl(0.02, 0.025, 0.28, Vector3(0.28, 0.14, -0.28), Color(0.45, 0.48, 0.52), Vector3.ZERO, 6)
	acc.add_sphere(0.04, 0.08, Vector3(0.28, 0.29, -0.28), b.window_glow_secondary, Vector3.ZERO, 6, 4)


static func _build_industrial_district(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var warehouse_col := Color(0.34, 0.32, 0.30)
	var rust_roof := Color(0.46, 0.30, 0.22)
	# Corrugated warehouse shed
	acc.add_box(Vector3(0.52, 0.26, 0.38), Vector3(-0.14, 0.13, 0.10), warehouse_col)
	acc.add_prism(Vector3(0.54, 0.10, 0.40), Vector3(-0.14, 0.31, 0.10), rust_roof)
	# Twin cylindrical storage tanks + smokestack
	acc.add_cyl(0.12, 0.12, 0.24, Vector3(0.24, 0.12, -0.18), Color(0.48, 0.52, 0.56), Vector3.ZERO, 8)
	acc.add_cyl(0.10, 0.10, 0.20, Vector3(0.02, 0.10, -0.26), Color(0.48, 0.52, 0.56), Vector3.ZERO, 8)
	acc.add_cyl(0.045, 0.065, 0.48, Vector3(-0.30, 0.24, -0.18), Color(0.38, 0.26, 0.22), Vector3.ZERO, 8)
	# Shipping containers
	acc.add_box(Vector3(0.16, 0.12, 0.30), Vector3(0.26, 0.06, 0.18), b.window_glow_secondary.darkened(0.15))
	acc.add_box(Vector3(0.16, 0.12, 0.26), Vector3(0.26, 0.18, 0.16), b.window_glow_primary.darkened(0.25))


static func _build_residential_district(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var brick_a := Color(0.42, 0.26, 0.24)
	var brick_b := Color(0.36, 0.30, 0.28)
	# L-shaped mid-rise tenement apartment block
	acc.add_box(Vector3(0.50, 0.42, 0.26), Vector3(-0.10, 0.21, -0.20), brick_a)
	acc.add_box(Vector3(0.26, 0.36, 0.46), Vector3(-0.22, 0.18, 0.08), brick_b)
	# Warm apartment window strips
	acc.add_box(Vector3(0.44, 0.04, 0.28), Vector3(-0.10, 0.28, -0.20), b.window_glow_secondary)
	acc.add_box(Vector3(0.28, 0.04, 0.38), Vector3(-0.22, 0.24, 0.08), b.window_glow_secondary)
	# Rooftop water tank
	acc.add_cyl(0.07, 0.07, 0.12, Vector3(-0.18, 0.48, -0.20), Color(0.40, 0.28, 0.18), Vector3.ZERO, 8)
	# Courtyard tree / park planter on the open side
	acc.add_box(Vector3(0.24, 0.06, 0.24), Vector3(0.20, 0.03, 0.14), b.sidewalk_curb_color)
	acc.add_cyl(0.03, 0.04, 0.14, Vector3(0.20, 0.10, 0.14), Color(0.36, 0.24, 0.16), Vector3.ZERO, 6)
	acc.add_sphere(0.13, 0.22, Vector3(0.20, 0.22, 0.14), Color(0.22, 0.48, 0.30), Vector3.ZERO, 8, 5)


static func _build_plaza_district(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	# Paved central plaza octagon
	acc.add_cyl(0.56, 0.58, 0.02, Vector3(0.0, 0.015, 0.0), b.sidewalk_curb_color.lightened(0.08), Vector3.ZERO, 8)
	# Subway entrance canopy hood
	acc.add_box(Vector3(0.36, 0.20, 0.24), Vector3(-0.18, 0.10, -0.14), b.skyscraper_glass_color)
	acc.add_box(Vector3(0.40, 0.04, 0.28), Vector3(-0.18, 0.21, -0.14), b.window_glow_primary)
	# Cylindrical neon ad kiosk + benches
	acc.add_cyl(0.10, 0.10, 0.28, Vector3(0.22, 0.14, 0.14), b.skyscraper_frame_color, Vector3.ZERO, 8)
	acc.add_cyl(0.105, 0.105, 0.14, Vector3(0.22, 0.15, 0.14), b.window_glow_accent, Vector3.ZERO, 8)
	acc.add_box(Vector3(0.24, 0.06, 0.08), Vector3(-0.10, 0.04, 0.26), b.skyscraper_frame_color)


# ==============================================================================
# TOWER-OCCUPIED TILES: CLEARED STREET LOTS (Buildings removed under towers!)
# ==============================================================================

static func _build_street_lot_crosswalk(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	var stripe_col := Color(0.78, 0.80, 0.84)
	# Zebra crosswalk stripes along two opposite hex edges (outside the central tower footprint)
	for s_idx in range(-2, 3):
		var sx: float = float(s_idx) * 0.12
		acc.add_box(Vector3(0.06, 0.012, 0.16), Vector3(sx, 0.01, -0.62), stripe_col)
		acc.add_box(Vector3(0.06, 0.012, 0.16), Vector3(sx, 0.01, 0.62), stripe_col)
	# Central iron manhole / utility pad under the tower
	acc.add_cyl(0.56, 0.58, 0.014, Vector3(0.0, 0.01, 0.0), b.sidewalk_curb_color.darkened(0.08), Vector3.ZERO, 6)
	# Low perimeter bollards at the outer corners
	for c_i in range(6):
		var ang: float = float(c_i) * TAU / 6.0 + PI / 6.0
		var bx: float = cos(ang) * 0.74
		var bz: float = sin(ang) * 0.74
		acc.add_cyl(0.03, 0.035, 0.10, Vector3(bx, 0.05, bz), b.skyscraper_frame_color, Vector3.ZERO, 6)


static func _build_street_lot_plaza(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	# Cleared stone plaza foundation ring + storm grates on the street margin
	_add_hex_ring(acc, 0.72, 0.56, 0.014, b.sidewalk_curb_color.lightened(0.10))
	for side in [-1.0, 1.0]:
		acc.add_box(Vector3(0.18, 0.015, 0.10), Vector3(side * 0.64, 0.01, 0.0), Color(0.22, 0.24, 0.28))
		acc.add_box(Vector3(0.10, 0.10, 0.14), Vector3(0.0, 0.05, side * 0.70), b.skyscraper_frame_color)


static func _build_street_lot_utility(acc: _PlaceholderModels.MeshAccumulator, b: BiomeData, in_zone: bool) -> void:
	_add_street_foundation(acc, b, in_zone)
	# Yellow industrial hazard pad ring under the tower + outer fire hydrant & curb lamp
	_add_hex_ring(acc, 0.66, 0.54, 0.014, b.road_marking_color.darkened(0.15))
	# Tiny fire hydrant at outer edge (radius 0.74, well outside tower radius 0.54)
	acc.add_cyl(0.035, 0.04, 0.12, Vector3(0.68, 0.06, 0.24), Color(0.85, 0.22, 0.20), Vector3.ZERO, 6)
	acc.add_cyl(0.02, 0.025, 0.24, Vector3(-0.68, 0.12, -0.24), b.skyscraper_frame_color, Vector3.ZERO, 6)
	acc.add_sphere(0.035, 0.07, Vector3(-0.68, 0.25, -0.24), b.window_glow_primary, Vector3.ZERO, 6, 4)


# ==============================================================================
# AUTHORED-TILE GROUND: CONSTRUCTED PLAZA BASE
# ==============================================================================

## Ground-only tile under an authored (GLB) building, styled as a *constructed base*: a plinth
## footing the hex stands on, a paved plaza surface, a kerb band around the rim, and rim planters,
## so the tile does not read as a flat grey plate with a tower dropped on it.
##
## IMPORTANT — these vertex colours are TINTS MULTIPLIED INTO the triplanar paving texture
## (TerrainView._foundation_material), so they must sit near WHITE where the paving should read at
## full strength. Reusing the procedural street palette here is a trap: its ~0.13 linear asphalt
## times a ~0.10 linear paving texture multiplies to near-BLACK — the very "flat grey plate" this
## base replaced. The road tile's LIGHT tints over its own texture are the pattern to copy.
##
## Geometry stays inside r = 0.99 (the hex is 1.0 to the corner) so neighbouring tiles still abut
## with no gap, and nothing rises above Y = 0.20.
static func _build_block_foundation(acc: _PlaceholderModels.MeshAccumulator, _b: BiomeData, _in_zone: bool) -> void:
	# WARNING — VALUE: these tints MULTIPLY the shared plaza paving texture, and they used to sit near
	# WHITE so the paving read "at its own value". That made every BLOCKED (skyscraper) hex roughly
	# TWICE as bright as a street hex, so the board read as though the light were confined to the
	# skyscraper tiles. The lighting must be uniform across the ground, so these tints now sit at the
	# street foundation's value (see _build_street_foundation); the plaza's kerb band and rim planters
	# are what make it read as a plaza, not brightness.
	var paving := Color(0.53, 0.54, 0.58)
	var kerb_band := Color(0.58, 0.59, 0.62)
	var plaza_band := Color(0.47, 0.48, 0.52)
	var plinth := Color(0.44, 0.45, 0.50)
	var soil := Color(0.42, 0.34, 0.28)
	var leaf := Color(0.30, 0.52, 0.33)

	# Plinth footing: protrudes past the paved slab so the hex reads as a base, not a cut-off plate.
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.99, 0.10, -0.26, plinth)
	# Paved plaza surface (top at Y = 0).
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.96, 0.16, -0.16, paving)
	# A decorative paving band, then the raised kerb band at the very rim.
	_add_hex_ring(acc, _HexMath.HEX_SIZE * 0.88, _HexMath.HEX_SIZE * 0.82, 0.006, plaza_band)
	_add_hex_ring(acc, _HexMath.HEX_SIZE * 0.94, _HexMath.HEX_SIZE * 0.88, 0.014, kerb_band)
	# Rim planters at the hex corners (well outside the building footprint), each a concrete box,
	# a dark soil bed and a low shrub.
	for c_i in range(3):
		var ang: float = PI / 6.0 + float(c_i) * TAU / 3.0
		var px: float = cos(ang) * 0.70
		var pz: float = sin(ang) * 0.70
		acc.add_box(Vector3(0.20, 0.11, 0.20), Vector3(px, 0.055, pz), Color(0.95, 0.95, 0.98))
		acc.add_box(Vector3(0.16, 0.04, 0.16), Vector3(px, 0.12, pz), soil)
		acc.add_sphere(0.10, 0.16, Vector3(px, 0.18, pz), leaf, Vector3.ZERO, 8, 5)


# ==============================================================================
# AUTHORED-TILE GROUND: STREET / DISTRICT PAVING
# ==============================================================================

## Ground-only street tile under a BUILDABLE (district) or tower-occupied (street lot) hex whose
## buildings or furniture are an authored GLB.
##
## Same footprint as `_add_street_foundation`, so neighbours abut exactly — but the vertex colours
## are TINTS MULTIPLIED INTO the triplanar paving texture (`TerrainView._foundation_material`), not
## final albedos. Reusing the procedural street palette here is the trap `_build_block_foundation`
## documents: its ~0.13 linear asphalt times a ~0.10 linear paving texture multiplies down to
## near-BLACK. These tints sit near white so the paving reads at its own value.
##
## The build-zone cue is kept, and it is what tells the player which ground can take a tower: the
## whole hex is very slightly green inside the 2-hex build band and very slightly cool outside it,
## and the raised kerb ring at the rim is clearly green inside the band.
static func _build_street_foundation(
	acc: _PlaceholderModels.MeshAccumulator, _b: BiomeData, in_zone: bool
) -> void:
	# Kept well below the block foundation's near-white plaza tints: a district hex is STREET, and
	# the first pass came out so pale that the whole map read as one washed-out paved sheet. The
	# buildable cue is a slightly green tone rather than a bright one, so it marks the ground without
	# turning it into a lit green honeycomb.
	var paving := Color(0.52, 0.60, 0.55) if in_zone else Color(0.50, 0.53, 0.60)
	var kerb := Color(0.44, 0.74, 0.50) if in_zone else Color(0.56, 0.60, 0.68)
	var pad := Color(0.44, 0.52, 0.47) if in_zone else Color(0.42, 0.45, 0.52)

	# Street slab, top surface at Y = 0, matching _add_street_foundation's footprint.
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.96, 0.16, -0.16, paving)
	# Raised kerb ring at the rim — the buildable-ground signal.
	_add_hex_ring(acc, _HexMath.HEX_SIZE * 0.94, _HexMath.HEX_SIZE * 0.80, 0.008, kerb)
	# Inner paving pad, a shade darker so the tile is not one flat colour.
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.79, 0.012, -0.004, pad)


# ==============================================================================
# ROAD / PATH TILE: THE GROUND THE CARRIAGEWAY IS CUT INTO
# ==============================================================================

static func _build_road_tile(acc: _PlaceholderModels.MeshAccumulator, _b: BiomeData) -> void:
	# The GROUND of a path hex: the PAVEMENT the carriageway is cut into -- NOT the carriageway. The
	# carriageway is laid per hex by PathView/RoadTileModels, because its shape depends on which EDGES
	# the road runs through that hex, and a fixed tile cannot know that. What shows here is the
	# sidewalk either side of the tarmac (so the tarmac has a gutter instead of floating in asphalt)
	# and the paved corner of the hex.
	#
	# VALUE: the tint sits at the district foundations' value (see _build_street_foundation), so a road
	# hex is not a bright plate on the ground -- the carriageway's own darker asphalt is what reads as
	# the road, exactly as it does on a real street. The old tile was asphalt over the WHOLE hex and
	# had to be, because nothing else drew the carriageway.
	_add_hex_prism(acc, _HexMath.HEX_SIZE * 0.96, 0.16, -0.16, Color(0.50, 0.51, 0.55))
	# A paving band inside the hex -- NOT a rim ring. A ring at the rim would reach past the hex's
	# apothem (0.866) towards its corners and so poke into the neighbouring hex, drawing a pale seam
	# across the carriageway at every hex boundary, because the road band stops just past the edge.
	# Kept inside the apothem it is instead a band the carriageway simply covers where it crosses.
	_add_hex_ring(acc, _HexMath.HEX_SIZE * 0.82, _HexMath.HEX_SIZE * 0.74, 0.006, Color(0.63, 0.64, 0.67))
