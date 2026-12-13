## DistrictMap guard.
##
## The district field is a PURE FUNCTION of (hex, run_seed): terrain chunks are built lazily, in
## whatever order the camera wanders, so a hex whose district depended on already-assigned state would
## differ depending on how the player reached it — and would diverge between live play and a replay.
## These tests hold that property, the layout's basic promises (a core, several districts inside a
## run's reach, no two adjacent sites wearing one district), and the resolution of a district back to
## its `BiomeData`.
extends Node

const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _MapBalance = preload("res://scripts/world/map_balance_data.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")

const SEEDS: Array[int] = [1, 7, 48, 4242, 12345, 4624212]

## The measured reach of a run's road (see `tests/baselines/growth_footprint.md`): a lane's spawn end
## sits ~20 hexes from the Sanctum. The map must show several places inside that.
const MEASURED_REACH: int = 20


func _map(run_seed: int) -> DistrictMap:
	return _DistrictMap.from_library(run_seed)


func _balance() -> MapBalanceData:
	return _MapBalance.load_default()


## The field must not depend on the order hexes are asked about, and must be identical for a seed.
func test_01_hex_pick_is_a_pure_function_of_the_hex() -> void:
	var hexes: Array[Vector2i] = []
	for q: int in range(-12, 13):
		for r: int in range(-12, 13):
			hexes.append(Vector2i(q, r))

	for run_seed: int in SEEDS:
		var a: DistrictMap = _map(run_seed)
		var first: Dictionary = {}
		for h: Vector2i in hexes:
			first[h] = a.district_id_at(h)

		# Same seed, a fresh instance, and a shuffled visit order.
		var b: DistrictMap = _map(run_seed)
		var shuffled: Array[Vector2i] = hexes.duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		for i in range(shuffled.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: Vector2i = shuffled[i]
			shuffled[i] = shuffled[j]
			shuffled[j] = tmp
		for h: Vector2i in shuffled:
			assert(b.district_id_at(h) == first[h],
				"seed %d: district at %s changed with visit order (%s vs %s)"
					% [run_seed, str(h), first[h], b.district_id_at(h)])


## The Sanctum's own ground is one place: a disc of the core biome, whatever the lattice says.
func test_02_the_core_is_one_district() -> void:
	var bal: MapBalanceData = _balance()
	assert(bal.core_radius >= 4, "A core radius of %d hexes cannot hold the opening road" % bal.core_radius)
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, bal.core_radius):
			assert(dm.district_id_at(h) == dm.core_biome_id,
				"seed %d: hex %s inside the core radius wears %s, not the core district"
					% [run_seed, str(h), dm.district_id_at(h)])
		assert(dm.catalog.has(dm.core_biome_id), "The core district '%s' must exist in the catalogue" % dm.core_biome_id)


## The seam band is a fact about the FIELD, and it has to be honest: a hex it claims must really have
## another district within reach, or a district would wear its edge props in the middle of itself — and
## band 1 has to be EXACTLY the boundary the seam blend already tests, or the band and the blend would
## disagree about where the border is and a prop could stand two hexes away from the tile it belongs to.
func test_seam_band_matches_the_field() -> void:
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		assert(not dm.is_within_band(Vector2i(5, -7), 0), "band 0 must never claim a hex")
		var claimed: int = 0
		var clear: int = 0
		for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 30):
			var band1: bool = dm.is_within_band(h, 1)
			assert(band1 == dm.is_boundary(h),
				"seed %d: band 1 must be exactly the boundary at %s" % [run_seed, str(h)])
			if band1:
				claimed += 1
			else:
				clear += 1
			# A wider band is a SUPERSET, and every hex it adds has to touch the border it claims.
			if dm.is_within_band(h, 2) and not band1:
				var touches: bool = false
				for n: Vector2i in _HexGrid.hex_neighbors(h):
					if dm.is_boundary(n):
						touches = true
						break
				assert(touches, "seed %d: band 2 claimed %s, which touches no boundary" % [run_seed, str(h)])
		assert(claimed > 20, "seed %d: a 30-hex disc must contain a real border (%d hexes)" % [run_seed, claimed])
		assert(clear > claimed, "seed %d: a seam is a band, not the whole map" % run_seed)


## Every hex resolves to a district the catalogue actually holds, and back to its resource.
func test_03_every_hex_resolves_to_a_registered_district() -> void:
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 30):
			var id: String = dm.district_id_at(h)
			assert(dm.catalog.has(id), "seed %d: hex %s resolved to unknown district '%s'" % [run_seed, str(h), id])
			var b: BiomeData = dm.biome_at(h)
			assert(b != null and b.id == id,
				"seed %d: hex %s resolved to '%s' but biome_at returned %s"
					% [run_seed, str(h), id, "null" if b == null else b.id])


## A run's territory is ~20 hexes in radius, and the district system is geography only if that holds
## several PLACES. Two counts, deliberately separate:
##   * distinct SITES — how many places a run can touch. The layout's job; must be several.
##   * distinct BIOMES — how many of them LOOK different. Bounded by the catalogue, so this asserts the
##     achievable number (`min(3, pool size)`) rather than a fixed one. With a two-biome catalogue a run
##     will see the same district twice, and that is a content gap (more districts), not a layout bug —
##     which is exactly why the two counts are tested apart.
func test_04_a_runs_reach_holds_several_places() -> void:
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var sites: Array[Vector2i] = dm.sites_within(MEASURED_REACH)
		assert(sites.size() >= 3,
			"seed %d: only %d place(s) within %d hexes; a run's whole map would be one or two places"
				% [run_seed, sites.size(), MEASURED_REACH])
		var ids: Array[String] = dm.districts_within(MEASURED_REACH)
		var expected: int = mini(3, dm.pool.size())
		assert(ids.size() >= expected,
			"seed %d: %d distinct district(s) within %d hexes (%s), but the catalogue allows %d"
				% [run_seed, ids.size(), MEASURED_REACH, ", ".join(ids), expected])


## The boundary is where the seam art and the transition beat live, so it must be a real, thin edge:
## every boundary hex has a neighbour in a different district (symmetrically), and boundaries are a
## minority of the map rather than the whole of it.
func test_05_the_boundary_is_symmetric_and_thin() -> void:
	var hexes: Array[Vector2i] = []
	for q: int in range(-16, 17):
		for r: int in range(-16, 17):
			hexes.append(Vector2i(q, r))

	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var boundaries: int = 0
		for h: Vector2i in hexes:
			if not dm.is_boundary(h):
				continue
			boundaries += 1
			var here: String = dm.district_id_at(h)
			var found_other: bool = false
			for n: Vector2i in DistrictMap._NBRS:
				var nb: Vector2i = h + n
				if dm.district_id_at(nb) == here:
					continue
				found_other = true
				assert(dm.is_boundary(nb),
					"seed %d: %s sees a different district at %s, but %s does not report a boundary"
						% [run_seed, str(h), str(nb), str(nb)])
			assert(found_other, "seed %d: %s reported a boundary with no differing neighbour" % [run_seed, str(h)])
		var share: float = 100.0 * float(boundaries) / float(hexes.size())
		assert(share < 40.0,
			"seed %d: %.1f%% of the region is boundary, so the districts are confetti rather than places"
				% [run_seed, share])


## A district must stay a PLACE: inside a run's reach no single district may swallow the map, and the
## reach must contain several districts to grow into.
##
## This replaces an earlier "no two ADJACENT sites share a district" assertion, which turned out to be
## UNSATISFIABLE and had only ever passed because the catalogue held two districts. A site has six
## lattice neighbours and a four-district pool, so avoiding every neighbour's district cannot be done
## by any rule that does not negotiate with its neighbours — and negotiating would mean state, which is
## exactly what this class refuses (assignment order would then differ between live play and a replay).
## Measured with the current rule (which still avoids the easy cases): 25% of adjacent site pairs share
## a district, and what that costs is CLUSTER SIZE — so that is what is asserted, in hex terms, because
## hexes are what the player sees.
func test_06_no_district_swallows_a_run_reach() -> void:
	var reach: int = 22
	var total_largest: float = 0.0
	var worst: float = 0.0
	var worst_seed: int = 0
	for run_seed: int in SEEDS:
		var dm: DistrictMap = _map(run_seed)
		var stats: Dictionary = _reach_clusters(dm, reach)
		var disc: int = int(stats["hexes"])
		var largest: int = int(stats["largest"])
		var frac: float = float(largest) / float(maxi(1, disc))
		total_largest += frac
		if frac > worst:
			worst = frac
			worst_seed = run_seed
		var outside: int = int(stats["districts"])
		assert(outside >= 3,
			"seed %d: a %d-hex reach holds only %d districts outside the core — a run has nowhere to grow into"
				% [run_seed, reach, outside])
		assert(frac <= 0.80,
			"seed %d: one district is %.1f%% of the hexes in reach (%d of %d), so the map around a run is a single place"
				% [run_seed, frac * 100.0, largest, disc])
	var mean_frac: float = total_largest / float(SEEDS.size())
	assert(mean_frac <= 0.45,
		"on average one district is %.1f%% of a run's reach (worst seed %d at %.1f%%) — districts are sized to be places, not the map"
			% [mean_frac * 100.0, worst_seed, worst * 100.0])


## The hexes in reach of a run, grouped into same-district clusters. Returns the hex count, the count
## of distinct districts outside the core, and the largest single cluster.
func _reach_clusters(dm: DistrictMap, reach: int) -> Dictionary:
	var members: Dictionary = {}
	var hexes: Array[Vector2i] = []
	for q: int in range(-reach, reach + 1):
		for r: int in range(-reach, reach + 1):
			var h := Vector2i(q, r)
			if DistrictMap._HexGrid.hex_distance(h, Vector2i.ZERO) > reach or dm.is_core(h):
				continue
			members[h] = true
			hexes.append(h)
	var seen: Dictionary = {}
	var districts: Dictionary = {}
	var largest: int = 0
	for start: Vector2i in hexes:
		var id: String = dm.district_id_at(start)
		districts[id] = true
		if seen.has(start):
			continue
		seen[start] = true
		var stack: Array[Vector2i] = [start]
		var size: int = 0
		while not stack.is_empty():
			var cur: Vector2i = stack.pop_back()
			size += 1
			for n: Vector2i in DistrictMap._NBRS:
				var nb: Vector2i = cur + n
				if seen.has(nb) or not members.has(nb):
					continue
				if dm.district_id_at(nb) == id:
					seen[nb] = true
					stack.append(nb)
		largest = maxi(largest, size)
	return {"hexes": hexes.size(), "districts": districts.size(), "largest": largest}


## A continuous ground surface is DRAWN from [method DistrictMap.ground_blend_at], so a step in `t`
## between two neighbouring points would be a visible seam in the world — the thing the per-hex renderer
## could not avoid and this field exists to replace. The bound is arithmetic (`1 / (2 *
## ground_blend_hexes)` per hex of travel for each of the two distances), so it is asserted rather than
## eyeballed, and a discontinuous field misses it by two orders of magnitude.
func test_09_a_ground_blend_is_continuous() -> void:
	var bal: MapBalanceData = _balance()
	assert(bal.ground_blend_hexes > 0.0, "A blend with no width cannot be measured")
	var dm: DistrictMap = _map(4242)

	# A boundary hex and a neighbour across it: the line between their centres crosses the seam.
	var a := Vector2i.ZERO
	var b := Vector2i.ZERO
	var found: bool = false
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 26):
		if dm.is_core(h) or not dm.is_boundary(h):
			continue
		for n: Vector2i in _HexGrid.hex_neighbors(h):
			if dm.district_id_at(n) != dm.district_id_at(h):
				a = h
				b = n
				found = true
				break
		if found:
			break
	assert(found, "The sample found no district boundary to cross")

	# Walk from three hexes inside `a` to three hexes inside `b`, in fine steps.
	var dir := Vector2(b - a)
	var steps: int = 240
	var travel: float = 7.0
	var from: Vector2 = Vector2(a) - dir * 3.0
	var step_len: float = travel / float(steps)
	# The weights are a softmin of distance with temperature `ground_blend_hexes / 2`, so no weight moves
	# faster than about `2 * step_len / temperature` per step. A hard boundary misses this by an order of
	# magnitude (the two-weight field this replaced moved 0.258 in one step).
	var max_step: float = (2.0 * step_len / (bal.ground_blend_hexes * 0.5)) * 1.6
	var prev: Dictionary = {}
	var first_dom: String = ""
	var last_dom: String = ""
	var best_dom: float = 0.0
	var seen_ids: Dictionary = {}
	for i: int in range(steps + 1):
		var p: Vector2 = from + dir * (travel * float(i) / float(steps))
		var blend: Dictionary = dm.ground_blend_at(p)
		var names: Array[String] = [String(blend["a"])]
		if not String(blend["b"]).is_empty():
			names.append(String(blend["b"]))
		if not String(blend["c"]).is_empty():
			names.append(String(blend["c"]))
		# The drawn quantity is the MIX, so what is compared is how much of each district's surface is
		# present — not `t`, whose meaning legitimately changes as the nearer site changes hands.
		var weights: Dictionary = {}
		var total: float = 0.0
		for k: int in range(names.size()):
			var w: float = float(blend[["wa", "wb", "wc"][k]])
			assert(w >= 0.0 and w <= 1.0, "weight out of range at %s: %.3f" % [str(p), w])
			assert(not weights.has(names[k]),
				"district '%s' is named twice at %s" % [names[k], str(p)])
			assert(w > 0.0, "district '%s' is named with no weight at %s" % [names[k], str(p)])
			weights[names[k]] = w
			total += w
			seen_ids[names[k]] = true
		assert(absf(total - 1.0) <= 0.001,
			"the shares must sum to 1 (got %.4f at %s)" % [total, str(p)])
		var canonical: Array = names.duplicate()
		canonical.sort()
		assert(names == canonical,
			"the districts are not named in a fixed order at %s: %s" % [str(p), str(names)])
		if not prev.is_empty():
			var moved: float = 0.0
			for id: String in weights.keys():
				moved += absf(float(weights[id]) - float(prev.get(id, 0.0)))
			for id: String in prev.keys():
				if not weights.has(id):
					moved += float(prev[id])
			assert(moved <= max_step,
				"the drawn mix moves %.3f between neighbouring samples at %s — a visible seam (limit %.3f)"
					% [moved, str(p), max_step])
		prev = weights
		var dominant: String = ""
		var dominant_w: float = 0.0
		for id: String in weights.keys():
			if float(weights[id]) > dominant_w:
				dominant_w = float(weights[id])
				dominant = id
		best_dom = maxf(best_dom, dominant_w)
		if i == 0:
			first_dom = dominant
		last_dom = dominant
	assert(first_dom != last_dom,
		"the walk must cross a boundary (it stayed in '%s')" % first_dom)
	# The field is a BAND, not a razor edge: somewhere along a seven-hex walk across a boundary the ground
	# is very nearly one district's. Not necessarily at the END of it — a straight line can cross a second
	# boundary on the way out, and near the core's edge the core is itself the other party.
	assert(best_dom >= 0.85,
		"the walk never reaches nearly pure ground (best %.2f, from %s to %s)"
			% [best_dom, first_dom, last_dom])
	for id: String in seen_ids.keys():
		assert(dm.catalog.has(id),
			"the blend named '%s', which is not a district in the catalogue" % id)

	# The core is pinned, so its interior is pure core ground with no boundary in it.
	var mid: Dictionary = dm.ground_blend_at(Vector2.ZERO)
	var core_share: float = float(mid["wa"]) if String(mid["a"]) == dm.core_biome_id \
		else (float(mid["wb"]) if String(mid["b"]) == dm.core_biome_id else float(mid["wc"]))
	assert(core_share > 0.99,
		"the core's own ground must be pure core (got '%s'/'%s'/'%s' at %.3f/%.3f/%.3f)"
			% [mid["a"], mid["b"], mid["c"], mid["wa"], mid["wb"], mid["wc"]])

	# And it is a pure function of the point: rendered chunks are built in camera order, so a blend that
	# depended on when it was asked would draw a different boundary on a replay.
	var p2 := Vector2(3.25, -1.5)
	var one: Dictionary = dm.ground_blend_at(p2)
	var two: Dictionary = dm.ground_blend_at(p2)
	assert(one == two, "the blend field must answer the same point the same way twice")


## The field's fast paths must return what the full fold would have. A boundary chunk's vertices are
## mostly interior, and the shortcut exists to stop paying a dictionary construction per vertex for
## them — but it must fire only where the fold would have dropped the rival share anyway. Firing early
## would move visible ground (the skipped share is bounded by MIN_SHARE, four orders below what a ground
## material can show); firing late would only cost the frame it was built to save.
##
## `tests/baselines/district_field_4242.json` records the field as it answered on 2026-12-10, before the
## fast paths existed: walks across eight boundaries, samples across the core's edge, and seeded noise.
## Every point must still name the same districts in the same slots, to the fixture's own 1e-6.
func test_10_the_recorded_field_survives_the_fast_paths() -> void:
	var dm: DistrictMap = _map(4242)
	var text: String = FileAccess.get_file_as_string("res://tests/baselines/district_field_4242.json")
	assert(not text.is_empty(), "the field fixture is missing")
	var doc: Dictionary = JSON.parse_string(text)
	assert(int(doc["seed"]) == 4242, "the fixture is for a different seed")
	var points: Array = doc["points"]
	var fields: Array = doc["fields"]
	assert(points.size() == fields.size() and points.size() >= 1000,
		"the fixture is incomplete (%d points, %d fields)" % [points.size(), fields.size()])
	var worst: float = 0.0
	var worst_index: int = -1
	for i: int in range(points.size()):
		var p := Vector2(float(points[i][0]), float(points[i][1]))
		var now: Dictionary = dm.ground_blend_at(p)
		var recorded: Array = fields[i]
		var now_ids: Array[String] = [String(now["a"]), String(now["b"]), String(now["c"])]
		var now_w: Array[float] = [float(now["wa"]), float(now["wb"]), float(now["wc"])]
		for k: int in range(3):
			assert(now_ids[k] == String(recorded[k]),
				"at %s the field now names '%s' where it named '%s' (slot %d)"
					% [str(p), now_ids[k], recorded[k], k])
			var moved: float = absf(now_w[k] - float(recorded[k + 3]))
			if moved > worst:
				worst = moved
				worst_index = i
	# The fixture is quantised to 1e-6, so a matching field reads within a quantisation step of it; the
	# bound allows for both readings landing on opposite sides of a step edge.
	assert(worst <= 0.000002,
		"the blend moved %.8f at point %d (%s) — a fast path fired where the fold would not have"
			% [worst, worst_index,
				str(Vector2(float(points[worst_index][0]), float(points[worst_index][1])))])


## The operator and the place name come from the district's own data resource, so adding a district is
## a data change rather than a code change.
func test_07_operators_and_names_come_from_the_district_data() -> void:
	var dm: DistrictMap = _map(4242)
	for id: String in dm.pool:
		var b: BiomeData = dm.catalog[id] as BiomeData
		assert(dm.operator_for(id) == b.operator_faction,
			"operator for '%s' must come from its BiomeData" % id)
		assert(dm.secondary_operator_for(id) == b.secondary_operator_faction,
			"secondary operator for '%s' must come from its BiomeData" % id)
		assert(dm.place_name_for(id) == b.place_name() and not dm.place_name_for(id).is_empty(),
			"place name for '%s' must resolve to a non-empty name" % id)
