## District FABRIC guard (`PatchLayout`, `ROADMAP.md` §17).
##
## A composition is resolved one hex at a time, lazily, in whatever order the camera walks the map — so
## like the district field and the crossing field it has to be a pure function of `(run_seed, hex,
## district field, terrain)`. These tests hold that, and then hold the two things a viewer would notice
## even if the code were pure: a composition standing where the player was offered buildable ground, and
## a block overhanging ground that was never reserved for it.
##
## The load-bearing one is the LAST: the hexes that get RESERVED and the hexes that get SUPPRESSED are
## computed by different call paths, and if they ever disagree the rules and the picture describe
## different maps.
extends Node

const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _PatchLayout = preload("res://scripts/world/patch_layout.gd")
const _MapBalance = preload("res://scripts/world/map_balance_data.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _PathGen = preload("res://scripts/path/path_generator.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _PatchLibrary = preload("res://scripts/world/patch_library.gd")
const _RevealField = preload("res://scripts/world/reveal_field.gd")

const SEEDS: Array[int] = [4242, 7]
const WINDOW: int = 22
const INITIAL_PATH_LENGTH: int = 18


class Fixture:
	var seed_val: int = 0
	var grid: HexGrid = null
	var pgen: PathGenerator = null
	var dm: DistrictMap = null
	## Where the invariants are CHECKED.
	var hexes: Array[Vector2i] = []
	## Where anchors are ENUMERATED: the checked window grown by a full reach, so that every composition
	## standing over a checked hex is found.
	var scan: Array[Vector2i] = []


var _fixtures: Dictionary = {}


func _fixture(seed_val: int) -> Fixture:
	if _fixtures.has(seed_val):
		return _fixtures[seed_val] as Fixture
	var f := Fixture.new()
	f.seed_val = seed_val
	f.grid = _HexGrid.new(seed_val)
	f.pgen = _PathGen.new(seed_val, f.grid)
	f.pgen.generate_initial_path(Vector2i.ZERO, INITIAL_PATH_LENGTH)
	f.dm = _DistrictMap.from_library(seed_val, _MapBalance.load_default(), f.pgen.path_hexes)
	f.pgen.district_map = f.dm
	# TWO windows, and the difference is load-bearing. `hexes` is where the invariants are checked;
	# `scan` is where anchors are enumerated, a full reach further out. An anchor just outside the
	# checked window still stands a composition over hexes inside it — that is what a footprint straddling
	# a boundary means — so a scan that stopped at the checked edge would report those hexes as covered
	# but unreserved. That is a property of the window, not of the fabric: it is how this test failed the
	# day a second kit shipped, twice, one ring apart.
	var pad: int = f.dm.max_patch_reach()
	for q: int in range(-(WINDOW + pad), WINDOW + pad + 1):
		for r: int in range(-(WINDOW + pad), WINDOW + pad + 1):
			f.hexes.append(Vector2i(q, r))
	for q2: int in range(-(WINDOW + 2 * pad), WINDOW + 2 * pad + 1):
		for r2: int in range(-(WINDOW + 2 * pad), WINDOW + 2 * pad + 1):
			f.scan.append(Vector2i(q2, r2))
	_fixtures[seed_val] = f
	return f


## Every anchor whose composition can reach the checked window, as anchor hex -> kit.
func _anchors(f: Fixture) -> Dictionary:
	var out: Dictionary = {}
	for h: Vector2i in f.scan:
		var kit: PatchKitData = f.dm.patch_anchor_at(h, f.grid, f.pgen)
		if kit != null:
			out[h] = kit
	return out


# --- 01: the shipped kit itself ------------------------------------------------------------------

func test_01_shipped_kit_is_complete_and_stands_outside_the_build_band() -> void:
	var kits: Dictionary = f_load_kits()
	assert(kits.has("urban_center"), "the urban_center kit must ship")
	var list: Array = kits["urban_center"]
	assert(list.size() >= 1, "urban_center must have at least one kit")
	for kit: PatchKitData in list:
		assert(kit.is_valid(), "the shipped kit must be complete")
		assert(kit.block_count() >= 2,
			"a kit of one block is a tile with extra steps; a composition needs a group")
		# Every shipped kit's archetype must resolve in its own biome — a kit whose GLB is missing
		# composes nothing and its hexes would still be reserved for it.
		var entry: Dictionary = _AuthoredTileModels.get_entry(kit.block_archetype, kit.biome)
		assert(not entry.is_empty(),
			"kit archetype '%s' has no authored entry in '%s'" % [kit.block_archetype, kit.biome])
		assert(bool(entry.get("patch", false)),
			"archetype '%s' is registered as a hex tile, not a patch block" % kit.block_archetype)
	for seed_val: int in SEEDS:
		var f: Fixture = _fixture(seed_val)
		for kit2: PatchKitData in list:
			assert(kit2.min_path_distance > f.pgen.build_zone_distance,
				"%s: a kit that may stand inside the build band would take buildable ground from the player" \
					% str(seed_val))


func f_load_kits() -> Dictionary:
	return _PatchLibrary.load_kits()


# --- 02: purity -----------------------------------------------------------------------------------

func test_02_placement_is_pure_in_seed_hex_and_terrain() -> void:
	for seed_val: int in SEEDS:
		var a: Fixture = _fixture(seed_val)
		var b: Fixture = _fixture_permuted(seed_val)
		var anchors_a: Dictionary = _anchors(a)
		var anchors_b: Dictionary = _anchors(b)
		assert(anchors_a.size() == anchors_b.size(),
			"seed %d: %d anchors in order, %d when visited in a different order" % [
				seed_val, anchors_a.size(), anchors_b.size()])
		for h: Vector2i in anchors_a.keys():
			assert(anchors_b.has(h), "seed %d: anchor %s depends on visit order" % [seed_val, str(h)])
		# And the coverage answer too, not just the anchors: a hex that owns no composition must stay
		# consistent under the shuffle as well.
		for h2: Vector2i in a.hexes:
			var pa: Dictionary = _PatchLayout.placement_for(h2, a.dm, a.grid, a.pgen)
			var pb: Dictionary = _PatchLayout.placement_for(h2, b.dm, b.grid, b.pgen)
			assert(pa.is_empty() == pb.is_empty(),
				"seed %d: coverage of %s depends on visit order" % [seed_val, str(h2)])


## A fresh map over the same seed, visited in a different order first (the shuffle is the point: the
## memos must not leak an order-dependent answer).
func _fixture_permuted(seed_val: int) -> Fixture:
	var f := Fixture.new()
	f.seed_val = seed_val
	f.grid = _HexGrid.new(seed_val)
	f.pgen = _PathGen.new(seed_val, f.grid)
	f.pgen.generate_initial_path(Vector2i.ZERO, INITIAL_PATH_LENGTH)
	f.dm = _DistrictMap.from_library(seed_val, _MapBalance.load_default(), f.pgen.path_hexes)
	f.pgen.district_map = f.dm
	var pad: int = f.dm.max_patch_reach()
	var shuffled: Array[Vector2i] = []
	for r: int in range(WINDOW + pad, -(WINDOW + pad) - 1, -1):
		for q: int in range(WINDOW + pad, -(WINDOW + pad) - 1, -1):
			shuffled.append(Vector2i(q, r))
	f.hexes = shuffled
	var shuffled_scan: Array[Vector2i] = []
	for r2: int in range(WINDOW + 2 * pad, -(WINDOW + 2 * pad) - 1, -1):
		for q2: int in range(WINDOW + 2 * pad, -(WINDOW + 2 * pad) - 1, -1):
			shuffled_scan.append(Vector2i(q2, r2))
	f.scan = shuffled_scan
	return f


# --- 03: where a composition may stand -----------------------------------------------------------

func test_03_every_composition_stands_on_ground_the_rules_never_offered() -> void:
	var total: int = 0
	for seed_val: int in SEEDS:
		var f: Fixture = _fixture(seed_val)
		var anchors: Dictionary = _anchors(f)
		for anchor: Vector2i in anchors.keys():
			var kit: PatchKitData = anchors[anchor] as PatchKitData
			assert(f.dm.district_id_at(anchor) == kit.biome,
				"seed %d: anchor %s stands in '%s' but the kit composes '%s'" % [
					seed_val, str(anchor), f.dm.district_id_at(anchor), kit.biome])
			for h: Vector2i in _PatchLayout.footprint(anchor, kit):
				assert(not f.grid.is_blocked(h), "seed %d: composition hex %s is rubble" % [seed_val, str(h)])
				assert(not f.grid.is_path_hex(h), "seed %d: composition hex %s is road" % [seed_val, str(h)])
				assert(not f.grid.is_base_hex(h), "seed %d: composition hex %s is the Sanctum" % [seed_val, str(h)])
				assert(not f.pgen.is_in_build_zone(h),
					"seed %d: composition hex %s is inside the build band (dist <= %d)" % [
						seed_val, str(h), f.pgen.build_zone_distance])
		total += anchors.size()
	assert(total >= 8,
		"the fabric must actually compose somewhere: %d anchors over %d seeds in a %d-hex window" % [
			total, SEEDS.size(), WINDOW])


# --- 04: the composition is one piece, and it is not two ----------------------------------------

func test_04_footprints_are_whole_and_never_overlap() -> void:
	for seed_val: int in SEEDS:
		var f: Fixture = _fixture(seed_val)
		var anchors: Dictionary = _anchors(f)
		var claimed: Dictionary = {}
		for anchor: Vector2i in anchors.keys():
			var kit: PatchKitData = anchors[anchor] as PatchKitData
			var fp: Array[Vector2i] = _PatchLayout.footprint(anchor, kit)
			assert(fp.size() >= 2,
				"seed %d: composition at %s covers %d hex(es); it is not a composition" % [
					seed_val, str(anchor), fp.size()])
			assert(fp.has(anchor), "seed %d: a composition must own its own anchor hex" % seed_val)
			for h: Vector2i in fp:
				assert(not claimed.has(h), "seed %d: hex %s is claimed by %s and %s" % [
					seed_val, str(h), str(claimed.get(h)), str(anchor)])
				claimed[h] = anchor
		# Two anchors closer than a footprint could not both survive the rank scan.
		var keys: Array = anchors.keys()
		for i: int in range(keys.size()):
			for j: int in range(i + 1, keys.size()):
				var d: int = _HexGrid.hex_distance(keys[i] as Vector2i, keys[j] as Vector2i)
				var r: int = maxi((anchors[keys[i]] as PatchKitData).reach_hexes(),
					(anchors[keys[j]] as PatchKitData).reach_hexes())
				assert(d > r, "seed %d: anchors %s and %s are %d apart for a reach of %d" % [
					seed_val, str(keys[i]), str(keys[j]), d, r])


# --- 05: what is drawn is exactly what is reserved ------------------------------------------------

# --- 06: the fog --------------------------------------------------------------------------------

## A composition stands only on ground the player has MAPPED, and the rule is all-or-nothing on the
## footprint. Per-hex would let a group hang its blocks over the unmapped slab or pop in piecemeal, and
## — the reason this is a test and not a comment — the RESERVE is derived from the revealed area, so a
## group drawn one hex into the fog is a group the rules never reserved.
func test_06_a_composition_stands_only_on_mapped_ground() -> void:
	for seed_val: int in SEEDS:
		var f: Fixture = _fixture(seed_val)
		var reveal: RevealField = _RevealField.new(_MapBalance.load_default())
		reveal.refresh(f.pgen.path_hexes, [], f.pgen.path_hexes)
		var anchors: Dictionary = {}
		for h: Vector2i in f.hexes:
			var kit: PatchKitData = f.dm.patch_anchor_at(h, f.grid, f.pgen, reveal)
			if kit != null:
				anchors[h] = kit
		assert(not anchors.is_empty(),
			"seed %d: the opening reveal must still leave room for fabric somewhere in the window" % seed_val)
		for anchor: Vector2i in anchors.keys():
			var kit2: PatchKitData = anchors[anchor] as PatchKitData
			assert(reveal.is_revealed(anchor),
				"seed %d: anchor %s stands in the fog" % [seed_val, str(anchor)])
			for covered: Vector2i in _PatchLayout.footprint(anchor, kit2):
				assert(reveal.is_revealed(covered),
					"seed %d: the composition at %s covers %s, which is not mapped" % [
						seed_val, str(anchor), str(covered)])
		# With nothing mapped at all there is no fabric anywhere: the gate is the reveal, not a corner.
		var dark: RevealField = _RevealField.new(_MapBalance.load_default())
		for h2: Vector2i in f.hexes:
			assert(f.dm.patch_anchor_at(h2, f.grid, f.pgen, dark) == null,
				"seed %d: %s composed on ground nobody has mapped" % [seed_val, str(h2)])


func test_05_reserved_hexes_and_suppressed_hexes_are_the_same_set() -> void:
	for seed_val: int in SEEDS:
		var f: Fixture = _fixture(seed_val)
		var anchors: Dictionary = _anchors(f)
		# What `GameState._refresh_fabric_reserves()` would hand the grid.
		var reserved: Dictionary = {}
		for anchor: Vector2i in anchors.keys():
			for h: Vector2i in _PatchLayout.footprint(anchor, anchors[anchor] as PatchKitData):
				reserved[h] = anchor
		# What `TerrainView` would suppress, hex by hex, in the same window.
		for h2: Vector2i in f.hexes:
			var placed: Dictionary = _PatchLayout.placement_for(h2, f.dm, f.grid, f.pgen)
			var covered: bool = not placed.is_empty()
			assert(covered == reserved.has(h2),
				"seed %d: %s is %s but %s" % [seed_val, str(h2),
					"reserved" if reserved.has(h2) else "not reserved",
					"suppressed" if covered else "not suppressed"])
			if covered:
				assert((placed["anchor"] as Vector2i) == (reserved[h2] as Vector2i),
					"seed %d: %s is drawn by %s but reserved for %s" % [
						seed_val, str(h2), str(placed["anchor"]), str(reserved[h2])])
