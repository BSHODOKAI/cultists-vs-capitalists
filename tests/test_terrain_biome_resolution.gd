## Terrain biome resolution guard.
##
## Phase 3 of the multi-biome groundwork: a hex's tile is chosen from ITS OWN district's biome, the
## authored Urban Center kit is not drawn on another district's ground, and ground the player has not
## mapped yet is the unmapped tile — except for the road and the build zone, which must never be
## hidden from the player.
##
## The resolution is tested through `TerrainView`'s STATIC resolvers, which take grid/path/district/
## reveal explicitly. That is deliberate: the instance methods around them are one-property reads of
## `GameState`, so the interesting logic is provable without a scene tree.
extends Node

const _TerrainView = preload("res://scripts/world/terrain_view.gd")
const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _MapBalance = preload("res://scripts/world/map_balance_data.gd")
const _RevealField = preload("res://scripts/world/reveal_field.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _PathGen = preload("res://scripts/path/path_generator.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _C = preload("res://scripts/path/path_constants.gd")

const RUN_SEED: int = 4242
const INITIAL_PATH_LENGTH: int = 18


func _grid_and_path() -> Array:
	var grid := _HexGrid.new(RUN_SEED)
	var pgen := _PathGen.new(RUN_SEED, grid)
	pgen.generate_initial_path(Vector2i.ZERO, INITIAL_PATH_LENGTH)
	return [grid, pgen]


func _resolve(hex: Vector2i, grid: HexGrid, pgen: PathGenerator, dm: DistrictMap, reveal: RevealField) -> String:
	return _TerrainView.resolve_archetype_for_hex(
		hex, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome()
	)


## Unmapped ground is the unmapped tile, and it becomes real ground the moment the road reaches there.
func test_01_unmapped_ground_is_drawn_until_the_road_reaches_it() -> void:
	var parts: Array = _grid_and_path()
	var grid: HexGrid = parts[0]
	var pgen: PathGenerator = parts[1]
	var bal: MapBalanceData = _MapBalance.load_default()
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, bal)
	var reveal: RevealField = _RevealField.new(bal)

	var away := Vector2i(26, -13)
	assert(_resolve(away, grid, pgen, dm, reveal) == _TerrainView.UNMAPPED_ARCHETYPE,
		"Ground the road has not reached must be drawn as unmapped")

	# Map the ground around that hex: it is now real ground of its own district.
	reveal.refresh([away])
	var resolved: String = _resolve(away, grid, pgen, dm, reveal)
	assert(resolved != _TerrainView.UNMAPPED_ARCHETYPE,
		"Once mapped, a hex must draw its district's ground (got '%s')" % resolved)


## The road and the build zone are never hidden: the player must always see where to build, and the
## reveal radius is what guarantees it (`MapBalanceData.reveal_radius` vs BUILD_ZONE_DISTANCE).
func test_02_the_road_and_the_build_zone_are_never_unmapped() -> void:
	var parts: Array = _grid_and_path()
	var grid: HexGrid = parts[0]
	var pgen: PathGenerator = parts[1]
	var bal: MapBalanceData = _MapBalance.load_default()
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, bal)
	var reveal: RevealField = _RevealField.new(bal)
	reveal.refresh(pgen.get_all_path_hexes(), pgen.ghost_path_hexes, grid.get_base_hexes())

	for ph: Vector2i in pgen.get_all_path_hexes():
		assert(_resolve(ph, grid, pgen, dm, reveal) == "road_tile",
			"Path hex %s must draw the road, not the unmapped tile" % str(ph))
		for off: Vector2i in _HexGrid.get_disk_2_offsets():
			var target: Vector2i = ph + off
			assert(_resolve(target, grid, pgen, dm, reveal) != _TerrainView.UNMAPPED_ARCHETYPE,
				"Build-zone hex %s (off path hex %s) must be mapped" % [str(target), str(ph)])


## The tile a hex draws comes from the biome that hex is DRAWN as, and that biome is its own district
## or an ADJACENT one — never a district across the map.
##
## Note what this can and cannot see: every district in the catalogue currently reuses the same
## archetype IDS, so the membership check below cannot tell one district's tile from another's — the
## difference between them is the PALETTE, which these lists do not carry. What it does guard is that
## the seam blend borrows only across a seam (a neighbour's ground), which is the property that would
## break if the blend ever reached further.
func test_03_tile_choice_follows_the_hex_own_district() -> void:
	var parts: Array = _grid_and_path()
	var grid: HexGrid = parts[0]
	var pgen: PathGenerator = parts[1]
	var bal: MapBalanceData = _MapBalance.load_default()
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, bal)
	var reveal: RevealField = _RevealField.new(bal)
	reveal.refresh(_HexGrid.hex_disk(Vector2i.ZERO, 40))

	var checked: int = 0
	var blended: int = 0
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 40):
		var resolved: String = _resolve(h, grid, pgen, dm, reveal)
		if resolved == _TerrainView.UNMAPPED_ARCHETYPE or resolved == "road_tile":
			continue
		var own: BiomeData = _TerrainView.resolve_biome_for_hex(h, dm, _BiomeLibrary.get_default_biome())
		var drawn_as: BiomeData = _TerrainView.resolve_display_biome_for_hex(
			h, dm, _BiomeLibrary.get_default_biome()
		)
		assert(own != null and drawn_as != null, "Hex %s has no biome" % str(h))
		if drawn_as.id != own.id:
			blended += 1
			# A blended hex must still be drawn with a NEIGHBOUR's ground, never a district elsewhere.
			var nbr_districts: Dictionary = {}
			for nbr: Vector2i in _HexGrid.hex_neighbors(h):
				nbr_districts[dm.district_id_at(nbr)] = true
			assert(nbr_districts.has(drawn_as.id),
				"Hex %s is drawn as '%s', which is not its own district ('%s') nor any neighbour's"
					% [str(h), drawn_as.id, own.id])
		var allowed: Array = []
		allowed.append_array(drawn_as.district_types)
		allowed.append_array(drawn_as.unbuildable_variants)
		allowed.append_array(drawn_as.street_lot_variants)
		assert(allowed.has(resolved),
			"Hex %s (drawn as '%s') drew '%s', which is not in that district's lists" % [str(h), drawn_as.id, resolved])
		checked += 1
	assert(checked > 100, "The sample must actually exercise the resolution (checked %d hexes)" % checked)
	assert(blended > 0, "the shipped seam setting must blend SOME of the sample, or nothing is exercised")


## Ground the player has not mapped must not reveal a district's landmarks either.
func test_04_unmapped_ground_hides_the_district_landmark() -> void:
	var parts: Array = _grid_and_path()
	var grid: HexGrid = parts[0]
	var pgen: PathGenerator = parts[1]
	var bal: MapBalanceData = _MapBalance.load_default()
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, bal)
	var reveal: RevealField = _RevealField.new(bal)

	# Find a BLOCKED hex out in unmapped ground and confirm it is drawn as unmapped, not as a landmark.
	var found: bool = false
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 40):
		if not grid.is_blocked(h) or grid.is_path_hex(h):
			continue
		if reveal.is_revealed(h):
			continue
		found = true
		assert(_resolve(h, grid, pgen, dm, reveal) == _TerrainView.UNMAPPED_ARCHETYPE,
			"Unmapped landmark hex %s must not be drawn yet" % str(h))
		reveal.refresh([h])
		var revealed_archetype: String = _resolve(h, grid, pgen, dm, reveal)
		var b: BiomeData = _TerrainView.resolve_biome_for_hex(h, dm, _BiomeLibrary.get_default_biome())
		assert((b.unbuildable_variants as Array).has(revealed_archetype),
			"Mapped landmark hex %s must draw its district's landmark (got '%s')" % [str(h), revealed_archetype])
		break
	assert(found, "The sample found no unmapped BLOCKED hex to test with")


## The authored kit is BIOME-SCOPED: the Urban Center's GLBs may not stand on another district's
## ground, or the Cooling Basin would grow skyscrapers the moment it reuses an urban archetype id.
func test_05_authored_tiles_are_scoped_to_their_own_biome() -> void:
	var sample: String = "skyscraper_monolith"
	assert(_AuthoredTileModels.has_authored(sample), "'%s' must be a registered authored tile" % sample)
	assert(_AuthoredTileModels.is_authored_for_biome(sample, _AuthoredTileModels.TILE_BIOME),
		"'%s' must be authored for its own biome" % sample)
	assert(not _AuthoredTileModels.is_authored_for_biome(sample, "cooling_basin"),
		"'%s' must NOT be authored for a different district" % sample)
	assert(_AuthoredTileModels.is_authored_for_biome(sample, ""),
		"An empty biome id means 'do not judge the biome' (icons, ghosts, capture harness)")

	var own: Dictionary = _AuthoredTileModels.get_entry(sample, _AuthoredTileModels.TILE_BIOME)
	assert(not own.is_empty(), "The authored entry must load for its own biome")
	var foreign: Dictionary = _AuthoredTileModels.get_entry(sample, "cooling_basin")
	assert(foreign.is_empty(),
		"A foreign biome must get {} so the procedural tile draws instead of the urban GLB")


## A seam is a BAND: at the shipped setting a share of boundary hexes wears the NEIGHBOURING district's
## ground, and the mix is deterministic (a replay must draw the same ragged edge).
func test_07_a_seam_is_a_band_not_a_line() -> void:
	var parts: Array = _grid_and_path()
	var grid: HexGrid = parts[0]
	var pgen: PathGenerator = parts[1]
	var bal: MapBalanceData = _MapBalance.load_default()
	bal = bal.duplicate() as MapBalanceData
	bal.seam_mix_percent = 100
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, bal)
	var reveal: RevealField = _RevealField.new(bal)
	reveal.refresh(_HexGrid.hex_disk(Vector2i.ZERO, 40))

	# With blending forced ON, a boundary hex draws from the neighbour's lists, not its own. Not EVERY
	# hex: at a three-way corner the hashed direction can point at the hex's own district, and the blend
	# deliberately keeps its own ground then — but most of the seam must move.
	var checked: int = 0
	var switched: int = 0
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 30):
		if dm.is_core(h) or not dm.is_boundary(h):
			continue
		var own: BiomeData = _TerrainView.resolve_biome_for_hex(h, dm, _BiomeLibrary.get_default_biome())
		var resolved: BiomeData = _TerrainView._seam_biome(h, dm, own)
		assert(resolved != null, "A seam hex must resolve to a biome")
		if resolved.id != own.id:
			switched += 1
		checked += 1
	assert(checked > 50, "The sample must walk a real seam (checked %d boundary hexes)" % checked)
	assert(float(switched) / float(checked) > 0.5,
		"forcing the blend on must move most of the seam (%d of %d hexes switched)" % [switched, checked])

	# The same hex must resolve identically twice: the blend is a pure function, not a per-frame roll.
	var sample := Vector2i(9, -5)
	var own_a: BiomeData = _TerrainView.resolve_biome_for_hex(sample, dm, _BiomeLibrary.get_default_biome())
	var a: BiomeData = _TerrainView._seam_biome(sample, dm, own_a)
	var b: BiomeData = _TerrainView._seam_biome(sample, dm, own_a)
	assert(a == b, "A seam hex must resolve the same way every time")

	# And it must never cross the seam to the CORE, so the city keeps its own ground inside itself.
	var core_id: String = bal.core_biome_id
	for h2: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 30):
		if not dm.is_core(h2):
			continue
		var own_c: BiomeData = _TerrainView.resolve_biome_for_hex(h2, dm, _BiomeLibrary.get_default_biome())
		var resolved_c: BiomeData = _TerrainView._seam_biome(h2, dm, own_c)
		assert(resolved_c.id == own_c.id,
			"Core hex %s must keep the core district's ground (got '%s')" % [str(h2), resolved_c.id])
	assert(core_id == "urban_center", "The core biome the test assumes has changed")

	# The shipped setting is a MIX: neither every boundary hex nor none of them.
	var shipped: MapBalanceData = _MapBalance.load_default()
	assert(shipped.seam_mix_percent > 0 and shipped.seam_mix_percent < 100,
		"the shipped seam must be a mix (now %d%%)" % shipped.seam_mix_percent)
	var mixed_on: int = 0
	var mixed_off: int = 0
	for h3: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 30):
		if dm.is_core(h3) or not dm.is_boundary(h3):
			continue
		var own_b: BiomeData = _TerrainView.resolve_biome_for_hex(h3, dm, _BiomeLibrary.get_default_biome())
		var forced: BiomeData = _TerrainView._seam_biome(h3, dm, own_b)
		if forced.id != own_b.id:
			mixed_on += 1
	var dm_plain: DistrictMap = _DistrictMap.from_library(RUN_SEED, shipped)
	for h4: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 30):
		if dm_plain.is_core(h4) or not dm_plain.is_boundary(h4):
			continue
		var own_p: BiomeData = _TerrainView.resolve_biome_for_hex(h4, dm_plain, _BiomeLibrary.get_default_biome())
		var mixed: BiomeData = _TerrainView._seam_biome(h4, dm_plain, own_p)
		if mixed.id != own_p.id:
			mixed_off += 1
	assert(mixed_on > mixed_off,
		"forcing the blend on must mix more boundary hexes than the shipped setting (%d vs %d)" % [mixed_on, mixed_off])
	assert(mixed_off > 0, "the shipped seam must actually blend something")


## The unmapped tile is GROUND: one flat slab at the hex footprint, topped at Y = 0, with no landmark.
func test_06_the_unmapped_tile_is_a_flat_ground_slab() -> void:
	var b: BiomeData = _BiomeLibrary.get_default_biome()
	var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, "unmapped", false)
	assert(mesh != null and mesh.get_surface_count() > 0, "The unmapped tile must build a mesh")
	var aabb: AABB = mesh.get_aabb()
	assert(aabb.position.y >= -0.20 and aabb.position.y <= -0.10,
		"The unmapped slab's base must sit just below the ground plane (got y=%.3f)" % aabb.position.y)
	assert(absf(aabb.position.y + aabb.size.y) <= 0.02,
		"The unmapped slab must not rise above the ground plane (top y=%.3f)" % (aabb.position.y + aabb.size.y))
	var flat: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, "unmapped", true)
	assert(flat.get_aabb().is_equal_approx(aabb),
		"The unmapped tile is not a build zone: it must be the same slab in and out of the zone")
	assert(_C.BUILD_ZONE_DISTANCE == 2, "The build zone distance the tests assume has changed")
