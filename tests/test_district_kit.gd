## District kit guard: the PROCEDURAL half of a district's ground.
##
## A district that has no authored art yet still has to stand on its own ground. Before this, it stood
## on the city's: `street_foundation` is a tint into the shared urban plaza paving, and the three street
## lots are urban props (crosswalk stripes, benches, a lamp post) — so a chalk lakebed was paved with a
## crosswalk and a forest clearing had a bus shelter on it. The district kit replaces both:
##
##   * `district_ground` — the ground a district draws buildable hexes and authored tiles with, in the
##     district's own palette, carrying its OWN build-zone cue.
##   * `pad_poured_concrete` / `pad_gravel` / `pad_packed_dirt` — the cleared ground under a tower a
##     district hosts, palette-driven, three of them so the variant-spread rule can forbid a run of three.
##
## What these tests are for: an id here is a STRING in a `.tres` list, and a string that resolves to no
## builder falls through to the commercial block — an urban tower planted on a lakebed. That failure is
## silent in a screenshot (it looks like another building) and silent in the console, which is exactly
## why it is asserted.
extends Node

const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _PathView = preload("res://scripts/world/path_view.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _TerrainView = preload("res://scripts/world/terrain_view.gd")

## Vertex colours are the albedo on an untextured tile, so two palettes must not produce the same mesh.
const PALETTE_EPSILON := 0.01


func _districts() -> Array[BiomeData]:
	var out: Array[BiomeData] = []
	var default_id: String = _BiomeLibrary.get_default_biome().id
	for b: BiomeData in _BiomeLibrary.load_biomes():
		if b != null and b.id != default_id:
			out.append(b)
	assert(not out.is_empty(), "the run needs at least one district beside the city")
	return out


## A district's pads are its own, and they are real: three of them, all resolving to a builder that
## produces geometry (not the commercial-block fallback).
func test_01_every_district_pads_its_own_cleared_ground() -> void:
	for b: BiomeData in _districts():
		assert(b.street_lot_variants.size() >= BiomeData.MIN_SPREAD_VARIANT_COUNT,
			"district '%s' lists %d pad(s); the spread rule needs %d"
				% [b.id, b.street_lot_variants.size(), BiomeData.MIN_SPREAD_VARIANT_COUNT])
		for pad_id: String in b.street_lot_variants:
			for in_zone in [false, true]:
				var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, pad_id, in_zone)
				assert(mesh != null and mesh.get_surface_count() > 0,
					"district '%s' pad '%s' (in_zone=%s) produced no mesh" % [b.id, pad_id, in_zone])
				var aabb: AABB = mesh.get_aabb()
				assert(aabb.size.x <= 1.80 and aabb.size.z <= 2.05,
					"pad '%s' is %.2f x %.2f; a hex is only 1.73 x 2.0" % [pad_id, aabb.size.x, aabb.size.z])
				assert(aabb.position.y + aabb.size.y <= 0.35,
					"pad '%s' rises to Y=%.2f; a pad sits under a tower and must stay flat"
						% [pad_id, aabb.position.y + aabb.size.y])
			assert(not (b.street_lot_variants as Array).has("street_lot_crosswalk"),
				"district '%s' still lists the city's crosswalk lot" % b.id)


## The pads carry the DISTRICT's palette, not the city's: the same archetype under two districts is two
## different meshes. This is the whole reason a district needs no pad ART — the colour is the district's.
func test_02_a_pad_takes_the_palette_of_the_ground_it_is_on() -> void:
	var city: BiomeData = _BiomeLibrary.get_default_biome()
	var districts: Array[BiomeData] = _districts()
	for pad_id: String in _BiomeTileModels.DISTRICT_PAD_ARCHETYPES:
		var city_mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(city, pad_id, false)
		for b: BiomeData in districts:
			var district_mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, pad_id, false)
			assert(district_mesh != null and district_mesh.get_surface_count() > 0,
				"pad '%s' produced no mesh in '%s'" % [pad_id, b.id])
			assert(not _same_vertex_colours(city_mesh, district_mesh),
				"pad '%s' is identical in '%s' and the city — it is not reading the palette" % [pad_id, b.id])


func _same_vertex_colours(a: ArrayMesh, b: ArrayMesh) -> bool:
	var ca: PackedColorArray = a.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var cb: PackedColorArray = b.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	if ca.size() != cb.size():
		return false
	for i: int in range(ca.size()):
		var da: Color = ca[i]
		var db: Color = cb[i]
		if absf(da.r - db.r) > PALETTE_EPSILON or absf(da.g - db.g) > PALETTE_EPSILON \
				or absf(da.b - db.b) > PALETTE_EPSILON:
			return false
	return true


## District ground is a real one-hex tile, and it SELLS THE BUILD ZONE: the in-zone variant differs from
## the outer one, because the city's green cue is not a district's cue.
func test_03_district_ground_carries_the_districts_own_build_cue() -> void:
	for b: BiomeData in _districts():
		for in_zone in [false, true]:
			var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(
				b, _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE, in_zone)
			assert(mesh != null and mesh.get_surface_count() > 0,
				"district_ground produced no mesh for '%s' (in_zone=%s)" % [b.id, in_zone])
			var aabb: AABB = mesh.get_aabb()
			assert(aabb.size.x <= 1.80 and aabb.size.z <= 2.05,
				"district_ground is %.2f x %.2f in '%s'; a hex is only 1.73 x 2.0"
					% [aabb.size.x, aabb.size.z, b.id])
			# Ground only: the hex floor is at Y=0 and nothing here may rise into the lane.
			assert(aabb.position.y + aabb.size.y <= 0.05,
				"district_ground rises to Y=%.2f in '%s'" % [aabb.position.y + aabb.size.y, b.id])
		var outer: ArrayMesh = _BiomeTileModels.get_tile_mesh(
			b, _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE, false)
		var zone: ArrayMesh = _BiomeTileModels.get_tile_mesh(
			b, _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE, true)
		assert(not _same_vertex_colours(outer, zone),
			"'%s' draws the same ground in and out of the build zone — the cue is lost" % b.id)


## An id with no builder in a DISTRICT degrades to the district's own ground. The fallback used to be
## the commercial block, so a missing GLB or a typo in a variant list planted an urban building on a
## lakebed — the exact artifact the district kits exist to remove.
func test_04_an_unknown_id_degrades_to_district_ground_not_to_a_city_block() -> void:
	var city: BiomeData = _BiomeLibrary.get_default_biome()
	var ghost_id := "no_such_tile_anywhere"
	for b: BiomeData in _districts():
		var fallback: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, ghost_id, false)
		var ground: ArrayMesh = _BiomeTileModels.get_tile_mesh(
			b, _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE, false)
		# Geometry, not identity: the cache keys the two ids separately, so the instances differ even
		# when the same builder produced them.
		assert(_same_geometry(fallback, ground),
			"'%s' did not degrade to its own ground for an unknown id" % b.id)
		var commercial: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, "commercial_district", false)
		assert(not _same_geometry(fallback, commercial),
			"'%s' degraded an unknown id to a CITY BLOCK" % b.id)
	var city_fallback: ArrayMesh = _BiomeTileModels.get_tile_mesh(city, ghost_id, false)
	var city_commercial: ArrayMesh = _BiomeTileModels.get_tile_mesh(city, "commercial_district", false)
	assert(_same_geometry(city_fallback, city_commercial),
		"the CITY must keep its commercial-block default for an unknown id")


## True when two meshes carry the same vertices in the same order — what "the same builder ran" means.
func _same_geometry(a: ArrayMesh, b: ArrayMesh) -> bool:
	if a == null or b == null or a.get_surface_count() == 0 or b.get_surface_count() == 0:
		return false
	var va: PackedVector3Array = a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var vb: PackedVector3Array = b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if va.size() != vb.size():
		return false
	for i: int in range(va.size()):
		if not va[i].is_equal_approx(vb[i]):
			return false
	return true


## The city's own kit is untouched: it still paves with its authored lots, and its road tint is exactly
## white — the shipped city must not be relit for a neighbouring district's benefit.
func test_05_the_city_road_is_unchanged_and_a_district_road_is_not() -> void:
	var view := _PathView.new()
	var city: BiomeData = _BiomeLibrary.get_default_biome()
	var city_tint: Color = view.call("_district_road_tint", city, city.road_surface_color)
	assert(city_tint.is_equal_approx(Color.WHITE),
		"the city's road tint must be exactly white, got %s" % str(city_tint))
	for b: BiomeData in _districts():
		var tint: Color = view.call("_district_road_tint", b, b.road_surface_color)
		assert(not tint.is_equal_approx(Color.WHITE),
			"district '%s' road tint is white — the road would stay the city's asphalt" % b.id)
		# Bounded: a tint can lighten or darken the shared material but never past white, and never so
		# far that a road becomes a black band.
		for c: float in [tint.r, tint.g, tint.b]:
			assert(c <= 1.0 and c >= 0.35,
				"district '%s' road tint %s is out of the bounded band (0.35..1.0)" % [b.id, str(tint)])
		# And it is the DISTRICT's colour doing it, not a fixed offset: two districts differ.
	var basin: BiomeData = _BiomeLibrary.get_biome("cooling_basin")
	if basin != null:
		var b_tint: Color = view.call("_district_road_tint", basin, basin.road_surface_color)
		for b: BiomeData in _districts():
			if b.id == basin.id:
				continue
			var other: Color = view.call("_district_road_tint", b, b.road_surface_color)
			assert(not other.is_equal_approx(b_tint),
				"'%s' and the Basin got the same road tint" % b.id)
	view.free()


## A district's authored ground names `district_ground` as its foundation, and that id must be a REAL
## archetype (see `test_biome_authored_tiles.gd::test_06`), not a string that quietly falls through.
func test_06_district_ground_is_a_distinct_archetype_inside_one_hex() -> void:
	var city: BiomeData = _BiomeLibrary.get_default_biome()
	assert(_BiomeTileModels.DISTRICT_GROUND_ARCHETYPE != "street_foundation",
		"a district's ground must not be the city's street foundation")
	var city_ground: ArrayMesh = _BiomeTileModels.get_tile_mesh(
		city, _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE, false)
	var city_street: ArrayMesh = _BiomeTileModels.get_tile_mesh(city, "street_foundation", false)
	assert(city_ground != city_street,
		"district_ground and street_foundation resolved to the same mesh")
	for b: BiomeData in _districts():
		var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(
			b, _BiomeTileModels.DISTRICT_GROUND_ARCHETYPE, false)
		assert(mesh != null and mesh.get_surface_count() > 0,
			"district_ground produced no mesh for '%s'" % b.id)
		# Grounded: the slab's top is the hex floor, and depth below it is free.
		var aabb: AABB = mesh.get_aabb()
		assert(absf(aabb.position.y + aabb.size.y) <= 0.05,
			"district_ground's top sits at Y=%.2f in '%s', not on the hex floor"
				% [aabb.position.y + aabb.size.y, b.id])


## A district's ground SURFACE: the kit supplies the OBJECTS on a district's hexes, and this supplies
## the SURFACE they stand on. Before it, a district's ground was drawn with the chunk material, which
## carries no texture at all (its vertex colour IS the albedo), so every district read as flat off-white
## hexes with props standing on them — the props were authored, the ground under them was not.
##
## An unimported map degrades SILENTLY here (the material loads what exists and pushes an error), which
## is exactly the failure the tile kit already shipped once, so every field is asserted through the
## registry the game actually uses.
func test_07_a_districts_ground_surface_is_wired() -> void:
	var tv: Node = _TerrainView.new()
	var tv_script: GDScript = _TerrainView
	var surfaces: Dictionary = tv_script.get_script_constant_map().get("GROUND_SURFACES", {}) as Dictionary
	var checked: int = 0
	for b: BiomeData in _BiomeLibrary.load_biomes():
		if b == null or b.ground_surface.is_empty():
			continue
		checked += 1
		var mat: StandardMaterial3D = tv.call("_ground_surface_material", b) as StandardMaterial3D
		assert(mat != null,
			"'%s' names ground surface '%s' but no material was built" % [b.id, b.ground_surface])
		assert(mat.albedo_texture != null, "'%s' ground surface has no albedo texture" % b.id)
		assert(mat.uv1_triplanar and mat.uv1_world_triplanar,
			"'%s' ground surface must be triplanar: a chunk mesh carries no UVs" % b.id)
		assert(mat.vertex_color_use_as_albedo,
			"'%s' ground surface must keep the palette as a vertex TINT, or the build-zone cue dies" % b.id)
		var cfg: Dictionary = surfaces.get(b.ground_surface, {}) as Dictionary
		assert(not cfg.is_empty(),
			"'%s' names ground surface '%s', which is not in TerrainView.GROUND_SURFACES"
				% [b.id, b.ground_surface])
		# A surface MAY be FLAT — no derived normal and no ORM. The city's own paving is the case: it
		# has been authored that way since long before districts existed, and the flat-normal path in
		# `_make_ground_surface_material` exists for exactly it. What must never happen is a surface
		# that DECLARES a map which the material silently does not read (the re-derivation failure the
		# tile kit already shipped once), so each map is asserted only where it is declared.
		if not String(cfg.get("normal", "")).is_empty():
			assert(mat.normal_enabled and mat.normal_texture != null,
				"'%s' ground surface names a normal map but the material does not read it" % b.id)
		if not String(cfg.get("orm", "")).is_empty():
			assert(mat.roughness_texture != null,
				"'%s' ground surface names an ORM map but the material does not read it" % b.id)
		assert(mat.metallic <= 0.10, "'%s' ground surface metallic is %.2f, must be <= 0.10" % [b.id, mat.metallic])
	assert(checked >= 1, "at least one district must ship a ground surface, or this guard proves nothing")
	tv.free()


## A biome that names NO surface keeps the flat vertex-colour ground it had, so authoring one for a
## district cannot change any other district. Every shipped biome now names a surface (the city got
## `city_paving` in 2026-12), so the contract is proven with a synthetic fixture rather than by
## un-authoring a real district.
func test_08_a_district_without_a_surface_stays_flat() -> void:
	var tv: Node = _TerrainView.new()
	var bare := BiomeData.new()
	bare.id = "__no_ground_surface__"
	bare.ground_surface = ""
	assert(tv.call("_ground_surface_material", bare) == null,
		"a biome that names no surface must build no material")
	tv.free()


## The per-hex surface jitter: a district's ground material is a REPEATING tile (~0.87 world units per
## repeat, so it repeats twice inside one hex), and without a per-hex value variation every hex of a
## district stamps the identical pattern — which is what "the tiles read as plain hexes with stuff on
## them" looked like once the ground got a texture. Two things can go wrong and both are silent in a
## screenshot: the jitter can be zero (the repeat returns) or large enough to break the build-zone cue
## that lives in the same vertex colours. The hash's SPREAD is checked too, because a salt that folds
## every hex onto one value would look exactly like having no jitter at all.
func test_09_the_ground_jitter_varies_hex_to_hex_but_stays_small() -> void:
	assert(_TerrainView.GROUND_JITTER > 0.0, "a zero jitter means the district stamps one pattern per hex")
	assert(_TerrainView.GROUND_JITTER <= 0.10,
		"a jitter of %.2f is enough to break the build-zone cue it rides on" % _TerrainView.GROUND_JITTER)
	var seen: Dictionary = {}
	for q: int in range(-15, 15):
		for r: int in range(-15, 15):
			var t: float = float(BiomeData.hash_hex(4242, Vector2i(q, r), _TerrainView.GROUND_JITTER_SALT) % 1000) / 1000.0
			assert(t >= 0.0 and t < 1.0, "the jitter hash must land in [0,1), got %.3f" % t)
			seen[int(t * 100.0)] = true
	assert(seen.size() >= 50,
		"the jitter hash collapsed to %d distinct values over 900 hexes" % seen.size())
