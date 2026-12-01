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
## The region is generated with a MARGIN and only the interior is measured, so a tile at the edge of
## the sample cannot look isolated merely because its neighbours were never computed.
extends Node

const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")

const HALF := 16          ## Inner region is (2*HALF+1)^2 hexes.
const MARGIN := 2         ## Extra ring generated but not measured.
const SEEDS: Array[int] = [1, 7, 12345, 987654321]

## The rule: a pair is allowed, a run of three is not.
const MAX_CLUSTER := 2


func _biome() -> BiomeData:
	var b: BiomeData = _BiomeLibrary.get_default_biome()
	return b


## Maps a variant string back to its index in the list it came from, so the measurement can compare
## values whatever list they belong to.
func _index_of(list: PackedStringArray, value: String) -> int:
	for i: int in range(list.size()):
		if list[i] == value:
			return i
	return -1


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
	var b: BiomeData = _biome()
	for kind: String in ["unbuildable", "district", "street_lot"]:
		for run_seed: int in SEEDS:
			var values: Dictionary = _values(b, run_seed, kind)
			var result: Array = _largest_cluster(values)
			var size: int = int(result[0])
			var at: Vector2i = result[1]
			assert(size <= MAX_CLUSTER,
				"%s / seed %d: %d identical tiles in one connected group at %s (a pair is the limit; rotate the map to see it)"
					% [kind, run_seed, size, str(at)])


## A rule that suppressed a variant would be a silent content loss: all four districts and all four
## skyscrapers must still appear across a normal region.
func test_02_every_variant_still_appears() -> void:
	var b: BiomeData = _biome()
	var lists: Array = [
		["district", b.district_types],
		["unbuildable", b.unbuildable_variants],
		["street_lot", b.street_lot_variants],
	]
	for entry: Array in lists:
		var kind: String = String(entry[0])
		var list: PackedStringArray = entry[1]
		var counts: Dictionary = {}
		var values: Dictionary = _values(b, 12345, kind)
		for h: Vector2i in values.keys():
			var v: String = values[h]
			counts[v] = int(counts.get(v, 0)) + 1
		for variant: String in list:
			assert(counts.has(variant),
				"%s variant '%s' never appeared in a %dx%d region; the spread rule must not starve a type"
					% [kind, variant, 2 * HALF + 1, 2 * HALF + 1])


## The pickers must be a pure function of the hex: terrain chunks are built lazily and in whatever
## order the camera wanders, so a hex that changed tile by being reached a different way would be a
## visible, unrepeatable bug. Recomputing in a shuffled order must give identical results.
func test_03_pick_is_order_independent() -> void:
	var b: BiomeData = _biome()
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

	var first: Dictionary = {}
	for h: Vector2i in hexes:
		first[h] = b.pick_district_type(31, h)
	var second: Dictionary = {}
	for h: Vector2i in shuffled:
		second[h] = b.pick_district_type(31, h)
	for h: Vector2i in hexes:
		assert(first[h] == second[h],
			"district pick for %s differed by visit order: %s vs %s"
				% [str(h), first[h], second[h]])


## Pairs are a FEATURE here, not an accident, and the rule that produces them can fail quietly:
## widen the clash range by one hex and it stops rejecting a few pairs and starts rejecting every one
## of them, so the map silently reverts to the strict no-touch colouring and nothing else notices.
## Assert both halves — the pairs are really there, at a share worth having, and none of them grew.
func test_04_deliberate_pairs_are_realised_and_never_grow() -> void:
	var b: BiomeData = _biome()
	var interior: int = (2 * HALF + 1) * (2 * HALF + 1)
	# The two four-variant lists can host a pair: three variants run the colouring and the fourth is
	# reserved, so it is worn only where two identical tiles meet.
	for kind: String in ["unbuildable", "district"]:
		for run_seed: int in SEEDS:
			var census: Array = _pair_census(_values(b, run_seed, kind))
			var paired: int = int(census[0])
			var illegal: int = int(census[1])
			var share: float = 100.0 * float(paired) / float(interior)
			assert(illegal == 0,
				"%s / seed %d: %d hexes have two or more identical neighbours — the deliberate pair grew into a run"
					% [kind, run_seed, illegal])
			assert(share >= 5.0,
				"%s / seed %d: only %.1f%% of the map wears a deliberate pair, so the pair rule is over-rejecting (the geometry allows roughly 15%%)"
					% [kind, run_seed, share])
			assert(share <= 40.0,
				"%s / seed %d: %.1f%% of the map wears a deliberate pair, so the reserved variant is no longer special"
					% [kind, run_seed, share])
	# The street-lot list has only three variants, and a proper 3-colouring spends all three, so there
	# is no variant left to reserve for a pair. That is why it is deliberately the one strict list: if
	# a fourth street lot is ever authored, this is the assertion that says pairs can be switched on.
	for run_seed: int in SEEDS:
		var census: Array = _pair_census(_values(b, run_seed, "street_lot"))
		assert(int(census[0]) == 0 and int(census[1]) == 0,
			"street_lot / seed %d: %d pair members and %d illegal hexes, but a 3-variant list cannot host a pair (no variant to reserve)"
				% [run_seed, int(census[0]), int(census[1])])
