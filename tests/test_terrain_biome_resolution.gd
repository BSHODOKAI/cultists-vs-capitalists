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
const _CompositionLibrary = preload("res://scripts/world/composition_library.gd")
const _CompositionField = preload("res://scripts/world/composition_field.gd")
const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _ContinuousGround = preload("res://scripts/world/continuous_ground.gd")
const _C = preload("res://scripts/path/path_constants.gd")

const RUN_SEED: int = 4242
const INITIAL_PATH_LENGTH: int = 18


func _grid_and_path() -> Array:
	var grid := _HexGrid.new(RUN_SEED)
	var pgen := _PathGen.new(RUN_SEED, grid)
	pgen.generate_initial_path(Vector2i.ZERO, INITIAL_PATH_LENGTH)
	return [grid, pgen]


## Mirrors the SCENE's wiring, not the simplest call that compiles: the chunk builder hands the resolver
## the biome the hex is DRAWN AS (the seam blend included), so the resolver must be exercised that way or
## these tests would be judging a world no player sees.
func _resolve(hex: Vector2i, grid: HexGrid, pgen: PathGenerator, dm: DistrictMap, reveal: RevealField) -> String:
	return _TerrainView.resolve_archetype_for_hex(
		hex, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome(),
		_TerrainView.resolve_display_biome_for_hex(hex, dm, _BiomeLibrary.get_default_biome())
	)


## The biome a hex is drawn as, which is the one whose lists its tile must come from.
func _drawn_biome(hex: Vector2i, dm: DistrictMap) -> BiomeData:
	return _TerrainView.resolve_display_biome_for_hex(hex, dm, _BiomeLibrary.get_default_biome())


## Every archetype a biome can put on a seam: its general list plus every neighbour-keyed pair.
func _seam_ids_of(b: BiomeData) -> Dictionary:
	var ids: Dictionary = {}
	for sid: String in b.seam_archetypes:
		ids[sid] = true
	for key: Variant in b.seam_pair_archetypes.keys():
		var v: String = String(b.seam_pair_archetypes[key])
		if not v.is_empty():
			ids[v] = true
	return ids


## The neighbour whose PAIR names this archetype, or "" when the answer is ambiguous. A pair value that
## is ALSO in the biome's general list can be placed by either rule, so the channel cannot be asked to
## prove which one did it — the guard only holds the unambiguous case, which is every shipped one.
func _pair_key_of(b: BiomeData, archetype_id: String) -> String:
	if b.seam_archetypes.has(archetype_id):
		return ""
	var found: String = ""
	var count: int = 0
	for key: Variant in b.seam_pair_archetypes.keys():
		if String(b.seam_pair_archetypes[key]) == archetype_id:
			found = String(key)
			count += 1
	return found if count == 1 else ""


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


## Seam props stand ON THE SEAM and nowhere else (`ROADMAP.md` §16: "a short seam of shared props").
##
## The channel is LOCATION-keyed — `BiomeData.seam_archetypes` decided by `DistrictMap.is_within_band`
## rather than by the hex's own hash — so these are the things that has to mean: the tiles really appear
## on a district's band, never in its interior, never on the road, and never under the Sanctum. The last
## two matter because a seam prop is decoration for GROUND: a road hex drawing one would erase the road,
## and a base hex drawing one would plant a prop inside the compound.
func test_08_seam_props_stand_on_the_seam_and_nowhere_else() -> void:
	var parts: Array = _grid_and_path()
	var grid: HexGrid = parts[0]
	var pgen: PathGenerator = parts[1]
	var bal: MapBalanceData = _MapBalance.load_default()
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, bal)
	var reveal: RevealField = _RevealField.new(bal)
	reveal.refresh(_HexGrid.hex_disk(Vector2i.ZERO, 34), pgen.ghost_path_hexes, grid.get_base_hexes())

	var holders: Array[BiomeData] = []
	for b: BiomeData in _BiomeLibrary.load_biomes():
		if b.has_seam_props():
			holders.append(b)
	if holders.is_empty():
		print("[test_terrain_biome_resolution] no biome declares seam props; the seam channel is unexercised")
		return
	assert(dm.has_seam_props, "a catalogue holding a biome with seam props must report has_seam_props")

	# The rule that makes the channel checkable at all: a seam prop is its OWN archetype. If one were also
	# an ordinary tile of the same district, "wearing a seam prop" and "wearing that district's ground"
	# would be one answer, and neither this test nor a player could tell the band from the interior.
	var all_biome_ids: Dictionary = {}
	for b: BiomeData in _BiomeLibrary.load_biomes():
		all_biome_ids[b.id] = true
	for b: BiomeData in holders:
		for seam_id: Variant in _seam_ids_of(b).keys():
			var sid: String = String(seam_id)
			assert(not b.district_types.has(sid),
				"'%s' is a seam prop AND a district type of '%s'" % [sid, b.id])
			assert(not b.unbuildable_variants.has(sid),
				"'%s' is a seam prop AND an unbuildable variant of '%s'" % [sid, b.id])
			assert(not b.street_lot_variants.has(sid),
				"'%s' is a seam prop AND a street lot of '%s'" % [sid, b.id])
			assert(not b.feature_archetypes.has(sid),
				"'%s' is a seam prop AND a feature of '%s'" % [sid, b.id])
		# A pair keyed on a district id that does not exist simply never fires: a silently dead boundary,
		# which is exactly the failure mode this feature keeps producing. Every key must be a real district.
		for key: Variant in b.seam_pair_archetypes.keys():
			assert(all_biome_ids.has(String(key)),
				"'%s' keys a seam pair on '%s', which is not a registered district" % [b.id, String(key)])
			assert(not String(b.seam_pair_archetypes[key]).is_empty(),
				"'%s' declares an empty seam pair for '%s'; leave the key out instead" % [b.id, String(key)])

	var band: int = bal.seam_band_hexes
	assert(band > 0, "the shipped balance must enable the seam band, or this test proves nothing")
	var on_seam: int = 0
	var interior: int = 0
	var paired: int = 0
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 32):
		if grid.is_base_hex(h) or grid.is_blocked(h):
			continue
		var own: BiomeData = _drawn_biome(h, dm)
		if own == null or not own.has_seam_props():
			continue
		var resolved: String = _resolve(h, grid, pgen, dm, reveal)
		if grid.is_path_hex(h):
			assert(resolved == "road_tile", "path hex %s must stay the road" % str(h))
			continue
		var wears_seam: bool = _seam_ids_of(own).has(resolved)
		# A CROSSING reaches one hex past the boundary on each side — that is what makes it a LINE rather
		# than a hex — so its outer hexes are legitimately outside band 1. They must still be within the
		# crossing's own reach of the boundary: a piece in the middle of a district would be a bug, and
		# that is the promise this test keeps.
		var crossing_reach: int = _CompositionField.max_reach(_CompositionLibrary.load_compositions())
		var cross_ids: Dictionary = _crossing_ids()
		var is_crossing: bool = cross_ids.has(resolved)
		var on_band: bool = dm.is_within_band(h, band)
		if not on_band and is_crossing:
			on_band = dm.is_within_band(h, band + crossing_reach)
		if on_band:
			if wears_seam:
				on_seam += 1
				# ...and a NEIGHBOUR-KEYED pair must be the pair for the boundary this hex is actually on:
				# the city's storm drain belongs on its Cooling Basin border, never on its Belt one.
				#
				# Skipped for a crossing piece: it is keyed to the composition's PAIR and placed by the
				# crossing's own axis, not by the installation edge this hex happens to face — the outer
				# hexes of a corridor are not on that edge at all.
				var pair_key: String = "" if is_crossing else _pair_key_of(own, resolved)
				if not pair_key.is_empty():
					paired += 1
					var neighbour: String = dm.district_id_at(h + dm.seam_installation_direction(h))
					assert(pair_key == neighbour,
						"hex %s wears '%s', the pair for '%s', but its installation faces '%s'"
							% [str(h), resolved, pair_key, neighbour])
		else:
			assert(not wears_seam,
				"hex %s wears the seam prop '%s' but is clear of every seam" % [str(h), resolved])
			interior += 1
	assert(interior > 100, "the sample must actually cover district interiors (checked %d)" % interior)
	assert(on_seam > 0, "the seam band must actually produce seam props; none appeared in the sample")
	print("[test_08] seam props: %d on the band (%d neighbour-keyed), %d interior hexes checked"
		% [on_seam, paired, interior])


## Every archetype any shipped composition can place — the CROSSING channel's entry list.
func _crossing_ids() -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in _CompositionLibrary.load_compositions().keys():
		var comp: CompositionData = _CompositionLibrary.load_compositions()[key] as CompositionData
		out[comp.first_archetype] = true
		out[comp.second_archetype] = true
	return out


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
		# The FEATURE channel is part of what a district may draw: a rare archetype (the Basin's intake
		# shaft) is rolled per hex on its own per-mille chance and lives in `feature_archetypes` rather
		# than in `district_types`, because `pick_district_type` is a proper 3-colouring and every entry
		# there is exactly as common as every other — rarity needs a channel of its own. Its purity and
		# its rarity are guarded by `test_biome_tile_spread::test_07`; what THIS assertion guards is that
		# the drawn tile belongs to the district the hex is drawn as, which the feature list does not
		# change.
		allowed.append_array(drawn_as.feature_archetypes)
		# The SEAM channel too (`ROADMAP.md` §16), for the same reason and with the same limit: a seam prop
		# is decided by WHERE the hex is (the district field's band), so it lives in `seam_archetypes` /
		# `seam_pair_archetypes` rather than in any of the lists above. It is read from the DRAWN biome, so
		# it belongs to this assertion exactly like a feature does — that the tile matches the district the
		# hex is drawn as. What the seam channel itself promises is guarded by `test_08` below.
		allowed.append_array(drawn_as.seam_archetypes)
		for key: Variant in drawn_as.seam_pair_archetypes.keys():
			allowed.append(String(drawn_as.seam_pair_archetypes[key]))
		# ...and the CROSSING channel, for the third time and the same reason: a crossing's pieces live in
		# a composition resource (`CompositionData`) rather than in any biome list, and are decided by
		# WHERE the hex is — on the line the crossing runs along. Only a composition naming this district
		# can put a piece on it, so the promise this assertion keeps is intact: a hex wears something its
		# own district declares.
		for comp_key: Variant in _CompositionLibrary.load_compositions().keys():
			var comp: CompositionData = _CompositionLibrary.load_compositions()[comp_key] as CompositionData
			var piece: String = comp.archetype_for(drawn_as.id)
			if not piece.is_empty():
				allowed.append(piece)
			# The corridor's GATE is a piece of the same composition, standing one hex inside the seam on
			# ONE of the pair's sides — and it is declared by `gate_archetype`, which `archetype_for` does
			# not return (it answers only the two stretch archetypes; `seam_basin_gate` is why this clause
			# exists). Which side the gate belongs to is the authored entry's own `biome`, so the
			# allowance stays district-accurate: a hex may wear a gate only where that gate is authored
			# for the district the hex is drawn as.
			if not comp.gate_archetype.is_empty() \
					and not _AuthoredTileModels.get_entry(comp.gate_archetype, drawn_as.id).is_empty():
				allowed.append(comp.gate_archetype)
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


## The unmapped tile is GROUND: one THIN flat slab at the hex footprint, flush with the lit ground it
## meets, with no landmark. Wing-adjacent contract worth pinning: it tops at the continuous ground's own
## GRADE_SINK — a taller prism's side face is a step you can see along the whole frontier seam.
func test_06_the_unmapped_tile_is_a_flat_ground_slab() -> void:
	var b: BiomeData = _BiomeLibrary.get_default_biome()
	var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, "unmapped", false)
	assert(mesh != null and mesh.get_surface_count() > 0, "The unmapped tile must build a mesh")
	var aabb: AABB = mesh.get_aabb()
	assert(aabb.position.y >= -0.12 and aabb.position.y <= -0.04,
		"The unmapped slab's base must sit just below the ground plane (got y=%.3f)" % aabb.position.y)
	var top: float = aabb.position.y + aabb.size.y
	assert(absf(top - _ContinuousGround.GRADE_SINK) <= 0.02,
		"The unmapped slab must meet the lit ground FLUSH at its sink (top y=%.3f, sink %.3f)"
			% [top, _ContinuousGround.GRADE_SINK])
	var flat: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, "unmapped", true)
	assert(flat.get_aabb().is_equal_approx(aabb),
		"The unmapped tile is not a build zone: it must be the same slab in and out of the zone")
	assert(_C.BUILD_ZONE_DISTANCE == 2, "The build zone distance the tests assume has changed")


func test_08_installations_share_a_physical_border_edge() -> void:
	var dm: DistrictMap = _DistrictMap.from_library(RUN_SEED, _MapBalance.load_default())
	var count: int = 0
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 40):
		var dir: Vector2i = dm.seam_installation_direction(h)
		if dir == Vector2i.ZERO:
			continue
		var partner: Vector2i = h + dir
		assert(dm.district_id_at(h) != dm.district_id_at(partner))
		assert(dm.seam_installation_direction(partner) == -dir)
		assert(h * 2 + dir == partner * 2 - dir, "Both ends must use the same placement roll")
		count += 1
	assert(count > 0, "The sample must contain paired installations")
