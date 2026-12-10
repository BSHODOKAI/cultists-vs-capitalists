## Biome tile spread guard.
##
## The map used to read as a few huge blocks of one tile: districts were picked per 3x3 ZONE (up to
## NINE identical neighbours) and the other variant lists hashed each hex independently, so runs of
## three or more happened by chance. Rotating a tile does not break a run up, so the requirement is
## about the VARIANT: identical tiles may form a PAIR at most.
##
## A pair is DELIBERATE here, not merely tolerated. Three variants run a proper colouring (which no
## two neighbours ever share) and the fourth is reserved for pairs, so a pair is the only place two
## identical tiles can meet; test_04 guards that the pairs really appear, and that none ever grew.
##
## "No run of three" is exactly "no hex has two identical neighbours" (a chain a-b-c gives b two,
## and so does an L), so this measures the thing that matters directly: the largest connected group
## of identical tiles anywhere in a large region. It is measured on the real `BiomeData` pickers, not
## on a copy of their rule.
##
## EVERY REGISTERED BIOME is measured (2026-12). It used to measure `get_default_biome()` alone, so a
## newly registered district entered the game with no spread coverage at all — and the rule's floor is
## per-LIST length, which a new biome is exactly the thing likely to get wrong: a concept kit's
## two terrain variants and two landmark variants are below the length at which the rule holds.
##
## The region is generated with a MARGIN and only the interior is measured, so a tile at the edge of
## the sample cannot look isolated merely because its neighbours were never computed.
extends Node

const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")

const HALF := 16          ## Inner region is (2*HALF+1)^2 hexes.
const MARGIN := 2         ## Extra ring generated but not measured.
const SEEDS: Array[int] = [1, 7, 12345, 987654321]

## The rule: a pair is allowed, a run of three is not.
const MAX_CLUSTER := 2

## A four-variant list is the only one that can host a deliberate pair (the reserved variant).
const PAIRABLE_VARIANT_COUNT := 4


func _biomes() -> Array[BiomeData]:
	var out: Array[BiomeData] = _BiomeLibrary.load_biomes()
	assert(not out.is_empty(), "BiomeLibrary must register at least one biome")
	return out


## The three variant lists every biome must expose, as [kind, list] pairs. The list itself is read
## from the biome (never copied), so the measurement follows the resource the game reads.
func _lists(b: BiomeData) -> Array:
	return [
		["district", b.district_types],
		["unbuildable", b.unbuildable_variants],
		["street_lot", b.street_lot_variants],
	]


func _values(b: BiomeData, run_seed: int, kind: String) -> Dictionary:
	var out: Dictionary = {}
	for q: int in range(-HALF - MARGIN, HALF + MARGIN + 1):
		for r: int in range(-HALF - MARGIN, HALF + MARGIN + 1):
			var hex := Vector2i(q, r)
			var value: String
			match kind:
				"unbuildable":
					value = b.pick_unbuildable_variant(run_seed, hex)
				"street_lot":
					value = b.pick_street_lot_variant(run_seed, hex)
				_:
					value = b.pick_district_type(run_seed, hex)
			out[hex] = value
	return out


## Largest connected group of identical tiles in the interior, and the hex that anchors it.
func _largest_cluster(values: Dictionary) -> Array:
	var seen: Dictionary = {}
	var worst: int = 0
	var worst_hex := Vector2i.ZERO
	for q: int in range(-HALF, HALF + 1):
		for r: int in range(-HALF, HALF + 1):
			var start := Vector2i(q, r)
			if seen.has(start):
				continue
			var value: String = values[start]
			var stack: Array[Vector2i] = [start]
			seen[start] = true
			var size: int = 0
			while not stack.is_empty():
				var h: Vector2i = stack.pop_back()
				size += 1
				for n: Vector2i in BiomeData._NBRS:
					var nb: Vector2i = h + n
					if seen.has(nb) or not values.has(nb):
						continue
					if values[nb] != value:
						continue
					seen[nb] = true
					stack.append(nb)
			# Only groups fully inside the interior are meaningful; one touching the margin was
			# measured against a partial neighbourhood.
			if size > worst:
				worst = size
				worst_hex = start
	return [worst, worst_hex]


## Census of the interior: how many hexes sit beside EXACTLY one identical tile (a pair member), and
## how many sit beside two or more (a run of three, i.e. illegal).
func _pair_census(values: Dictionary) -> Array:
	var paired: int = 0
	var illegal: int = 0
	for q: int in range(-HALF, HALF + 1):
		for r: int in range(-HALF, HALF + 1):
			var h := Vector2i(q, r)
			var value: String = values[h]
			var same: int = 0
			for n: Vector2i in BiomeData._NBRS:
				var nb: Vector2i = h + n
				if values.has(nb) and values[nb] == value:
					same += 1
			if same > 1:
				illegal += 1
			elif same == 1:
				paired += 1
	return [paired, illegal]


func test_01_no_identical_run_of_three_of_any_variant_list() -> void:
	for b: BiomeData in _biomes():
		for kind: String in ["unbuildable", "district", "street_lot"]:
			for run_seed: int in SEEDS:
				var values: Dictionary = _values(b, run_seed, kind)
				var result: Array = _largest_cluster(values)
				var size: int = int(result[0])
				var at: Vector2i = result[1]
				assert(size <= MAX_CLUSTER,
					"%s / %s / seed %d: %d identical tiles in one connected group at %s (a pair is the limit; rotate the map to see it)"
						% [b.id, kind, run_seed, size, str(at)])


## The rule's floor is a LIST LENGTH, so the length is guarded directly: below three variants the
## picker cannot promise anything (a hex grid has triangles, so it has no 2-colouring), and the only
## symptom would be a map of one tile stamped over and over.
func test_02_every_variant_list_is_long_enough_for_the_spread_rule() -> void:
	for b: BiomeData in _biomes():
		for entry: Array in _lists(b):
			var kind: String = String(entry[0])
			var list: PackedStringArray = entry[1]
			assert(BiomeData.variant_list_is_spreadable(list),
				"%s / %s: %d variants (%s); the spread rule needs at least %d — see BiomeData.MIN_SPREAD_VARIANT_COUNT"
					% [b.id, kind, list.size(), ", ".join(list), BiomeData.MIN_SPREAD_VARIANT_COUNT])


## A rule that suppressed a variant would be a silent content loss: every declared variant must still
## appear across a normal region.
func test_03_every_variant_still_appears() -> void:
	for b: BiomeData in _biomes():
		for entry: Array in _lists(b):
			var kind: String = String(entry[0])
			var list: PackedStringArray = entry[1]
			var counts: Dictionary = {}
			var values: Dictionary = _values(b, 12345, kind)
			for h: Vector2i in values.keys():
				var v: String = values[h]
				counts[v] = int(counts.get(v, 0)) + 1
			for variant: String in list:
				assert(counts.has(variant),
					"%s / %s variant '%s' never appeared in a %dx%d region; the spread rule must not starve a type"
						% [b.id, kind, variant, 2 * HALF + 1, 2 * HALF + 1])


## The pickers must be a pure function of the hex: terrain chunks are built lazily and in whatever
## order the camera wanders, so a hex that changed tile by being reached a different way would be a
## visible, unrepeatable bug. Recomputing in a shuffled order must give identical results.
func test_04_pick_is_order_independent() -> void:
	var hexes: Array[Vector2i] = []
	for q: int in range(-6, 7):
		for r: int in range(-6, 7):
			hexes.append(Vector2i(q, r))

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var shuffled: Array[Vector2i] = hexes.duplicate()
	for i: int in range(shuffled.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2i = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp

	for b: BiomeData in _biomes():
		var first: Dictionary = {}
		for h: Vector2i in hexes:
			first[h] = b.pick_district_type(31, h)
		var second: Dictionary = {}
		for h: Vector2i in shuffled:
			second[h] = b.pick_district_type(31, h)
		for h: Vector2i in hexes:
			assert(first[h] == second[h],
				"%s: district pick for %s differed by visit order: %s vs %s"
					% [b.id, str(h), first[h], second[h]])


## Pairs are a FEATURE here, not an accident, and the rule that produces them can fail quietly:
## widen the clash range by one hex and it stops rejecting a few pairs and starts rejecting every one
## of them, so the map silently reverts to the strict no-touch colouring and nothing else notices.
## Assert both halves — the pairs are really there, at a share worth having, and none of them grew.
##
## Which half applies is decided by the LIST LENGTH, not by the kind: a four-variant list can host a
## pair, a three-variant list spends all three classes on the colouring and cannot. That is why the
## street-lot list is deliberately the strict one, and why this asserts zero pairs for it: if a
## fourth street lot is ever authored, this is the assertion that says pairs can be switched on.
func test_05_deliberate_pairs_are_realised_and_never_grow() -> void:
	var interior: int = (2 * HALF + 1) * (2 * HALF + 1)
	for b: BiomeData in _biomes():
		for entry: Array in _lists(b):
			var kind: String = String(entry[0])
			var list: PackedStringArray = entry[1]
			for run_seed: int in SEEDS:
				var census: Array = _pair_census(_values(b, run_seed, kind))
				var paired: int = int(census[0])
				var illegal: int = int(census[1])
				assert(illegal == 0,
					"%s / %s / seed %d: %d hexes have two or more identical neighbours — a run of three"
						% [b.id, kind, run_seed, illegal])
				if list.size() >= PAIRABLE_VARIANT_COUNT:
					var share: float = 100.0 * float(paired) / float(interior)
					assert(share >= 5.0,
						"%s / %s / seed %d: only %.1f%% of the map wears a deliberate pair, so the pair rule is over-rejecting (the geometry allows roughly 15%%)"
							% [b.id, kind, run_seed, share])
					assert(share <= 40.0,
						"%s / %s / seed %d: %.1f%% of the map wears a deliberate pair, so the reserved variant is no longer special"
							% [b.id, kind, run_seed, share])
				else:
					assert(paired == 0,
						"%s / %s / seed %d: %d pair members, but a %d-variant list spends every variant on the colouring (none left to reserve)"
							% [b.id, kind, run_seed, paired, list.size()])


## The picker's index must ALWAYS be usable against a list of the length it was told about. This is
## the regression for the fold at count == 2: the 3-class colouring used to return index 2 for a
## two-entry list, which is out of range, so a biome with a two-variant list would error on every
## hex rather than merely read as repetitive.
func test_06_pick_index_always_addresses_the_list_it_was_given() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	for count: int in range(0, 9):
		for sample: int in range(400):
			var hex := Vector2i(rng.randi_range(-40, 40), rng.randi_range(-40, 40))
			var idx: int = BiomeData.pick_constrained_variant(77, hex, count, 500 + count)
			if count <= 0:
				assert(idx == 0, "count %d must fold to 0, got %d" % [count, idx])
			else:
				assert(idx >= 0 and idx < count,
					"count %d / hex %s: index %d is outside the list" % [count, str(hex), idx])


## FEATURES are the rare channel, and the 3-colouring's evenness is exactly why they need one: every
## entry in `district_types` is as common as every other by construction, so anything that has to be
## occasional has to be rolled separately. Guarded here on the district that uses it — the Basin's open
## intake shafts — for the three properties that matter: a feature is RARER than a colouring variant, it
## is a pure function of the hex (a chunk rebuilt in a different order resolves it identically), and the
## archetype it names is really registered.
func test_07_features_are_rare_pure_and_registered() -> void:
	var atm: GDScript = load("res://scripts/world/authored_tile_models.gd")
	var b: BiomeData = load("res://data/biomes/cooling_basin.tres") as BiomeData
	assert(b != null, "the Basin biome must load")
	assert(b.has_features(), "the Basin puts its open intake shafts in the feature channel")

	var total: int = 0
	var features: int = 0
	var counts: Dictionary = {}
	for q: int in range(-30, 31):
		for r: int in range(-30, 31):
			var h := Vector2i(q, r)
			total += 1
			var f: String = b.pick_feature(4242, h)
			assert(b.pick_feature(4242, h) == f,
				"pick_feature must be a pure function of the hex, not of the order it is asked in")
			if f.is_empty():
				continue
			features += 1
			counts[f] = int(counts.get(f, 0)) + 1
	var share: float = float(features) / float(total)
	var expected: float = float(b.feature_chance_per_mille) / 1000.0
	assert(absf(share - expected) <= expected * 0.4 + 0.01,
		"features landed on %.1f%% of hexes against a %.1f%% roll"
			% [share * 100.0, expected * 100.0])
	assert(share < 0.25,
		"a feature must be RARER than an even colouring variant (33%%); got %.1f%% — it belongs in district_types instead"
			% (share * 100.0))
	assert(features > 0, "the feature roll never fired over 3721 hexes; the salts or the odds are wrong")
	for arch: String in counts:
		assert(atm.call("is_authored_for_biome", arch, b.id),
			"feature archetype '%s' is not registered for %s" % [arch, b.id])

	# A district with no feature list answers "" — the channel is opt-in, never a fallback.
	var city: BiomeData = load("res://data/biomes/urban_center.tres") as BiomeData
	assert(city != null, "the city biome must load")
	assert(not city.has_features(), "the city must not carry the Basin's features")
	assert(city.pick_feature(4242, Vector2i(3, -2)).is_empty(),
		"a biome with no features must roll none")
