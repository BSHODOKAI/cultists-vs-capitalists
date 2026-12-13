## Composition guard.
##
## A crossing is resolved one hex at a time while chunks are built, so it has to be a pure function of
## `(run_seed, hex, district field)` — exactly like the district field it decorates. These tests hold
## that, the shape of a corridor (a complete line of hexes along the boundary's axis, each wearing the
## piece ITS OWN district declares), and the two failures that would make a crossing read as a bug: a
## piece standing on the wrong district's ground, and a two-district crossing placed beside a third
## district it knows nothing about.
extends Node

const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _CompositionData = preload("res://scripts/world/composition_data.gd")
const _CompositionLibrary = preload("res://scripts/world/composition_library.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _TerrainView = preload("res://scripts/world/terrain_view.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")

const SEEDS: Array[int] = [1, 7, 48, 4242, 12345]

## The hex radius examined: a run's road reaches ~20 hexes from the Sanctum (see
## `tests/baselines/growth_footprint.md`), and districts are tens of hexes across, so this window
## contains whole boundaries rather than a slice of one.
const WINDOW: int = 26

const CITY_BASIN_KEY: String = "cooling_basin|urban_center"


func _map(run_seed: int) -> DistrictMap:
	return _DistrictMap.from_library(run_seed)


func _window() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for q: int in range(-WINDOW, WINDOW + 1):
		for r: int in range(-WINDOW, WINDOW + 1):
			out.append(Vector2i(q, r))
	return out


## Every hex in the window that a crossing claims, as hex -> archetype.
func _crossings(dm: DistrictMap, grid: HexGrid) -> Dictionary:
	var out: Dictionary = {}
	for h: Vector2i in _window():
		var a: String = dm.composition_archetype_at(h, grid)
		if not a.is_empty():
			out[h] = a
	return out


## The composition that put [param worn] on a hex of district [param district_id], or null.
func _composition_wearing(comps: Dictionary, district_id: String, worn: String) -> CompositionData:
	for key: Variant in comps.keys():
		var c: CompositionData = comps[key] as CompositionData
		if c.archetype_for(district_id) == worn:
			return c
		# The GATE stands on a first-district hex too, one inside the run, so it is declared for that
		# district without being the piece that district wears everywhere.
		if district_id == c.first_id() and c.gate_archetype == worn:
			return c
	return null


## The anchors of every crossing in [param crossings]: a hex of the composition's FIRST district that
## wears the FIRST piece, with the SECOND piece across the boundary. Both ends of a corridor wear their
## own district's piece, so "a piece with the other piece across the boundary" is NOT the test — a city
## hex at the far end matches it too. The crossing is enumerated from one end only, and this is it.
func _anchors(dm: DistrictMap, comps: Dictionary, crossings: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for h: Vector2i in crossings.keys():
		var dir: Vector2i = dm.seam_installation_direction(h)
		if dir == Vector2i.ZERO or not crossings.has(h + dir):
			continue
		var key: String = _CompositionData.pair_key(dm.district_id_at(h), dm.district_id_at(h + dir))
		var comp: CompositionData = comps.get(key) as CompositionData
		if comp == null or dm.district_id_at(h) != comp.first_id():
			continue
		if String(crossings[h]) != comp.first_archetype:
			continue
		if String(crossings[h + dir]) != comp.second_archetype:
			continue
		out[h] = {"composition": comp, "axis": dir}
	return out


## The shipped crossing has to be complete AND point at pieces that exist, authored for the district
## they will stand on. A piece authored for the wrong biome falls back to a procedural tile at runtime,
## which is a silent downgrade — this is where it gets caught instead.
func test_01_the_shipped_catalogue_is_complete() -> void:
	var comps: Dictionary = _CompositionLibrary.load_compositions()
	assert(not comps.is_empty(), "no composition shipped at all")
	assert(comps.has(CITY_BASIN_KEY),
		"the City <-> Cooling Basin crossing is missing from the catalogue (%s)" % str(comps.keys()))
	for key: Variant in comps.keys():
		var c: CompositionData = comps[key] as CompositionData
		assert(c != null and c.is_valid(), "composition %s is incomplete" % String(key))
		assert(_AuthoredTileModels.has_authored(c.first_archetype),
			"composition %s names an unregistered piece: %s" % [String(key), c.first_archetype])
		assert(_AuthoredTileModels.has_authored(c.second_archetype),
			"composition %s names an unregistered piece: %s" % [String(key), c.second_archetype])
		assert(_AuthoredTileModels.is_authored_for_biome(c.first_archetype, c.first_id()),
			"%s is not authored for %s, its own district" % [c.first_archetype, c.first_id()])
		assert(_AuthoredTileModels.is_authored_for_biome(c.second_archetype, c.second_id()),
			"%s is not authored for %s, its own district" % [c.second_archetype, c.second_id()])
		assert(c.reach_hexes() >= 1, "a crossing that does not reach across the boundary is not one")
		if not c.gate_archetype.is_empty():
			assert(_AuthoredTileModels.has_authored(c.gate_archetype),
				"composition %s names an unregistered gate: %s" % [String(key), c.gate_archetype])
			assert(_AuthoredTileModels.is_authored_for_biome(c.gate_archetype, c.first_id()),
				"%s is not authored for %s, the district whose hex it stands on" % [c.gate_archetype, c.first_id()])
		# A run of one piece is a run of ONE piece. Two hexes of the same model laid end to end read as a
		# mistake — two spillway gates side by side — so a corridor longer than one hex must name a gate.
		assert(c.first_hexes <= 1 or not c.gate_archetype.is_empty(),
			"%s lays %d hexes of '%s' along its run with no gate_archetype: the two stand side by side"
				% [String(key), c.first_hexes, c.first_archetype])


## The same property the district field itself keeps: same seed, fresh instance, different visit order,
## identical crossings. Anything that depended on already-built chunks would fail here.
func test_02_a_crossing_is_a_pure_function_of_the_hex() -> void:
	var total: int = 0
	for run_seed: int in SEEDS:
		var first: Dictionary = _crossings(_map(run_seed), _HexGrid.new(run_seed))
		var reversed_hexes: Array[Vector2i] = _window()
		reversed_hexes.reverse()
		var second: DistrictMap = _map(run_seed)
		var second_grid: HexGrid = _HexGrid.new(run_seed)
		var second_map: Dictionary = {}
		for h: Vector2i in reversed_hexes:
			var a: String = second.composition_archetype_at(h, second_grid)
			if not a.is_empty():
				second_map[h] = a
		assert(first == second_map,
			"seed %d: crossings changed with visit order (%d vs %d hexes)"
				% [run_seed, first.size(), second_map.size()])
		total += first.size()
	assert(total > 0, "no crossing was placed on any seed in the window")


## The piece a hex wears belongs to the DISTRICT under it. This is the property whose failure reads as a
## bug in play: the city's drain standing on the pan, or the basin's canal in a city street.
func test_03_each_piece_stands_on_its_own_district() -> void:
	var comps: Dictionary = _CompositionLibrary.load_compositions()
	var seen: Dictionary = {}
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		for h: Vector2i in _crossings(dm, grid).keys():
			var worn: String = dm.composition_archetype_at(h, grid)
			var id: String = dm.district_id_at(h)
			var comp: CompositionData = _composition_wearing(comps, id, worn)
			assert(comp != null,
				"seed %d: %s hex %s wears %s, which its own district does not declare"
					% [run_seed, id, str(h), worn])
			seen[worn] = true
	for key: Variant in comps.keys():
		var c: CompositionData = comps[key] as CompositionData
		assert(seen.has(c.first_archetype),
			"%s never stood on %s in any seed" % [c.first_archetype, c.first_id()])
		assert(seen.has(c.second_archetype),
			"%s never stood on %s in any seed" % [c.second_archetype, c.second_id()])


## A corridor is a LINE, and it arrives whole: the resolver answers for every hex of an accepted
## anchor's line, and no two anchors fight over the same ground. Two crossings half a hex apart would
## read as a smear rather than as a place, and a corridor missing its middle hex would read as a bug.
func test_04_corridors_are_whole_lines() -> void:
	var comps: Dictionary = _CompositionLibrary.load_compositions()
	var total_anchors: int = 0
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		var crossings: Dictionary = _crossings(dm, grid)
		var anchors: Dictionary = _anchors(dm, comps, crossings)
		total_anchors += anchors.size()
		var claimed: Dictionary = {}
		for anchor: Vector2i in anchors.keys():
			var info: Dictionary = anchors[anchor]
			var comp: CompositionData = info["composition"] as CompositionData
			var axis: Vector2i = info["axis"] as Vector2i
			for k: int in range(-(comp.first_hexes - 1), comp.second_hexes + 1):
				var h: Vector2i = anchor + axis * k
				# Mirrors `CompositionField._resolve`, the GATE rule included: this test's whole point is
				# that the resolver's answer for a corridor is the one the data declares, hex by hex.
				var expected: String = comp.second_archetype if k > 0 else comp.first_archetype
				if k == -1 and not comp.gate_archetype.is_empty():
					expected = comp.gate_archetype
				assert(crossings.has(h),
					"seed %d: the corridor at %s is missing its hex %s (offset %d)"
						% [run_seed, str(anchor), str(h), k])
				assert(String(crossings.get(h, "")) == expected,
					"seed %d: %s wears %s where %s was expected (offset %d)"
						% [run_seed, str(h), String(crossings.get(h, "")), expected, k])
				assert(not claimed.has(h), "seed %d: %s is claimed by two crossings" % [run_seed, str(h)])
				claimed[h] = true
		# Nothing outside a corridor wears a crossing's piece.
		assert(claimed.size() >= crossings.size(),
			"seed %d: %d crossing hexes, but only %d belong to a corridor"
				% [run_seed, crossings.size(), claimed.size()])
		# Anchors keep their distance: overlapping corridors are what the rank test exists to prevent,
		# and its conflict range is two corridors plus a gap. The bound is taken across the whole
		# catalogue, so a composition with a longer reach tightens it for everyone.
		var conflict: int = 1
		for key: Variant in comps.keys():
			conflict = maxi(conflict, 2 * (comps[key] as CompositionData).reach_hexes() + 1)
		var anchor_list: Array[Vector2i] = []
		for a: Vector2i in anchors.keys():
			anchor_list.append(a)
		for i: int in range(anchor_list.size()):
			for j: int in range(i + 1, anchor_list.size()):
				assert(_HexGrid.hex_distance(anchor_list[i], anchor_list[j]) > conflict,
					"seed %d: crossings at %s and %s are on top of each other (%d apart, need > %d)"
						% [run_seed, str(anchor_list[i]), str(anchor_list[j]),
							_HexGrid.hex_distance(anchor_list[i], anchor_list[j]), conflict])
	assert(total_anchors > 0, "no crossing anchor was found on any seed in the window")


## A crossing is held back from a place where THREE districts meet: with no composition for a triple
## point yet, a two-district crossing there would read as a transition that ignores the district
## standing beside it. The margin is the composition's own, so this checks the shipped rule exactly.
func test_05_no_crossing_runs_past_a_three_district_corner() -> void:
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		var comps: Dictionary = _CompositionLibrary.load_compositions()
		for h: Vector2i in _crossings(dm, grid).keys():
			var comp: CompositionData = _composition_wearing(
				comps, dm.district_id_at(h), dm.composition_archetype_at(h, grid)
			)
			if comp == null or comp.junction_margin_hexes <= 0:
				continue
			var seen: Dictionary = {}
			for c: Vector2i in _HexGrid.hex_disk(h, comp.junction_margin_hexes):
				seen[dm.district_id_at(c)] = true
			assert(seen.size() < 3,
				"seed %d: a crossing hex %s stands within %d hexes of a three-district corner (%d districts)"
					% [run_seed, str(h), comp.junction_margin_hexes, seen.size()])


## A crossing is a PLACE, not a texture: it must appear, and it must stay rare enough that meeting one
## is an event. Density is `spacing_hexes` in the data; this holds the order of magnitude.
func test_06_crossings_appear_and_stay_rare() -> void:
	var examined: int = SEEDS.size() * _window().size()
	var crossing_hexes: int = 0
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		var crossings: Dictionary = _crossings(dm, grid)
		crossing_hexes += crossings.size()
		# A corridor's hexes are on the boundary or one step into a district, never deeper.
		for h: Vector2i in crossings.keys():
			assert(dm.is_within_band(h, 2),
				"seed %d: a crossing hex %s is not near a boundary at all" % [run_seed, str(h)])
	assert(crossing_hexes > 0, "no crossing hex was placed anywhere in the window")
	var share: float = float(crossing_hexes) / float(examined)
	assert(share < 0.02, "crossings cover %.2f%% of the window — they are no longer places" % (share * 100.0))


## A crossing is infrastructure, and infrastructure routes around what is already there. The measured
## failure this exists for: on the capture seed the first crossing's three hexes were ALL blocked
## ground, so the whole crossing existed in the field and drew nothing — a transition invisible behind
## rubble. A corridor must be entirely clear, or the anchor is passed over.
func test_07_corridors_route_around_rubble_and_roads() -> void:
	var comps: Dictionary = _CompositionLibrary.load_compositions()
	var checked: int = 0
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		var crossings: Dictionary = _crossings(dm, grid)
		for anchor: Vector2i in _anchors(dm, comps, crossings).keys():
			var info: Dictionary = _anchors(dm, comps, crossings)[anchor]
			var comp: CompositionData = info["composition"] as CompositionData
			var axis: Vector2i = info["axis"] as Vector2i
			for k: int in range(-(comp.first_hexes - 1), comp.second_hexes + 1):
				var h: Vector2i = anchor + axis * k
				checked += 1
				assert(not grid.is_blocked(h),
					"seed %d: the corridor at %s runs through blocked ground at %s"
						% [run_seed, str(anchor), str(h)])
				assert(not grid.is_path_hex(h) and not grid.is_base_hex(h),
					"seed %d: the corridor at %s runs over the road or the base at %s"
						% [run_seed, str(anchor), str(h)])
	assert(checked > 0, "no corridor hex was checked on any seed")


## A crossing hex draws its OWN district's palette, never a blend of the neighbour's.
##
## This is not a style choice. Each piece is authored for one district (`seam_city_storm_drain` is the
## city's, `seam_basin_intake_canal` the basin's), and the renderer resolves the authored model from the
## DISPLAY biome: blend the display under a crossing hex and the model resolves out of existence, leaving
## a procedural stand-in behind — a silent downgrade with no error, no warning and no visible cue. The
## hexes at risk are a corridor's INNER ones, which are not themselves on the installation edge, so the
## band's blending rules would otherwise reach them.
func test_09_a_crossing_hex_keeps_its_own_district_palette() -> void:
	var fallback: BiomeData = _BiomeLibrary.get_default_biome()
	var checked: int = 0
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		for h: Vector2i in _crossings(dm, grid).keys():
			var drawn: BiomeData = _TerrainView.resolve_display_biome_for_hex(h, dm, fallback)
			assert(drawn != null and drawn.id == dm.district_id_at(h),
				"seed %d: crossing hex %s is drawn as '%s' but stands on '%s', so its authored piece would fall back to a procedural stand-in"
					% [run_seed, str(h), drawn.id if drawn != null else "null", dm.district_id_at(h)])
			checked += 1
	assert(checked > 0, "no crossing hex was checked on any seed")


## Two identical pieces standing next to each other read as a mistake, not as a canal. The gate exists
## for this: it stands one hex inside the run, so a corridor reads gate -> canal mouth -> the other
## district's piece instead of the same model twice in a line.
##
## Checked on real placements across seeds, not on the data alone: the rule is about ADJACENT hexes, and
## only a walked corridor knows which hexes those are.
func test_10_no_two_neighbours_wear_the_same_piece() -> void:
	var comps: Dictionary = _CompositionLibrary.load_compositions()
	var checked: int = 0
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var grid: HexGrid = _HexGrid.new(run_seed)
		var crossings: Dictionary = _crossings(dm, grid)
		var anchors: Dictionary = _anchors(dm, comps, crossings)
		for anchor: Vector2i in anchors.keys():
			var info: Dictionary = anchors[anchor]
			var comp: CompositionData = info["composition"] as CompositionData
			var axis: Vector2i = info["axis"] as Vector2i
			var previous: String = ""
			for k: int in range(-(comp.first_hexes - 1), comp.second_hexes + 1):
				var worn: String = String(crossings.get(anchor + axis * k, ""))
				if not worn.is_empty():
					assert(worn != previous,
						"seed %d: the corridor at %s wears '%s' on two hexes in a row (offset %d)"
							% [run_seed, str(anchor), worn, k])
				previous = worn
				checked += 1
	assert(checked > 0, "no corridor hex was checked on any seed")
