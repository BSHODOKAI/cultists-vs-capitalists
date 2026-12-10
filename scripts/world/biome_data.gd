## BiomeData
##
## Data-driven Resource defining a map biome's palette, unbuildable obstacle
## variants (e.g. skyscrapers in Urban Center), buildable district variants
## (e.g. commercial, industrial, residential, and transit/plaza districts),
## and cleared street-lot underlays shown when a tower is placed on a tile.
class_name BiomeData
extends Resource

@export var id: String = "urban_center"
@export var display_name: String = "Urban Center"
@export_multiline var description: String = "Dense corporate metropolis of glass skyscrapers, neon-lit commercial avenues, industrial warehouses, tenement blocks, and paved street intersections."

@export_group("District identity")
## Short name for places where the display name is too long for the space — the Intel line that names
## where a previewed road leads (`COOLING BASIN - SKYLINE FREIGHT CORRIDOR`). Falls back to the
## display name when empty.
@export var short_name: String = ""
## The corporate operator whose land this is: the faction a run is likelier to meet on this ground
## (a PREFERENCE in the director's roll, never a lock — `ROADMAP.md` §16).
@export var operator_faction: String = ""
## A second contractor with a weaker claim, used as the middle weight in the same roll.
@export var secondary_operator_faction: String = ""

@export_group("Palette")
@export var street_asphalt_color: Color = Color(0.15, 0.16, 0.20, 1.0)
@export var sidewalk_curb_color: Color = Color(0.30, 0.33, 0.38, 1.0)
@export var build_zone_curb_color: Color = Color(0.32, 0.44, 0.38, 1.0)
@export var road_surface_color: Color = Color(0.11, 0.12, 0.16, 1.0)
@export var road_marking_color: Color = Color(0.92, 0.76, 0.22, 1.0)
@export var skyscraper_glass_color: Color = Color(0.16, 0.22, 0.30, 1.0)
@export var skyscraper_frame_color: Color = Color(0.28, 0.32, 0.38, 1.0)
@export var window_glow_primary: Color = Color(0.35, 0.88, 1.0, 1.0)
@export var window_glow_secondary: Color = Color(0.98, 0.78, 0.30, 1.0)
@export var window_glow_accent: Color = Color(0.95, 0.32, 0.68, 1.0)

@export_group("Tile Archetypes")
## Variants used on unbuildable (BLOCKED) hexes.
@export var unbuildable_variants: PackedStringArray = PackedStringArray([
	"skyscraper_monolith",
	"skyscraper_stepped",
	"skyscraper_twin_spire",
	"skyscraper_helipad",
])

## District archetypes used on buildable hexes before a tower is placed.
@export var district_types: PackedStringArray = PackedStringArray([
	"commercial_district",
	"industrial_district",
	"residential_district",
	"plaza_district",
])

## Cleared street-level tile variants used underneath placed towers (buildings removed).
@export var street_lot_variants: PackedStringArray = PackedStringArray([
	"street_lot_crosswalk",
	"street_lot_plaza",
	"street_lot_utility",
])

## The id of this district's GROUND SURFACE — the textured material its own ground and its pads are
## painted with (see `TerrainView.GROUND_SURFACES`). Empty (the default) keeps the flat vertex-colour
## ground, which is what the city and every un-authored district use.
##
## This is the answer to "the items are authored but the ground under them is not": a district's kit
## supplies the OBJECTS on its hexes, and this supplies the SURFACE they stand on, so a district reads
## as a place at every zoom instead of as off-white hexes with props on them.
@export var ground_surface: String = ""


## The name to show where the display name does not fit (see [member short_name]).
func place_name() -> String:
	return short_name if not short_name.is_empty() else display_name


## Deterministic 32-bit positive hash for a hex coordinate + salt.
static func hash_hex(run_seed: int, hex: Vector2i, salt: int = 0) -> int:
	var h: int = (run_seed ^ (salt * 1664525)) * 1103515245 + 12345
	h = (h ^ (hex.x * 374761393)) * 668265263
	h = (h ^ (hex.y * 2147483647)) * 1274126177
	h = h ^ (h >> 15)
	return absi(h)


## Axial neighbour offsets, matching `PathConstants.HEX_DIRECTIONS`. Repeated locally so this
## Resource carries no dependency on the path layer. `tests/test_biome_tile_spread.gd` walks the
## grid with these, so the guard measures the same adjacency the picker is built around.
const _NBRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]


## Picks a deterministic unbuildable (skyscraper) variant for [param hex].
func pick_unbuildable_variant(run_seed: int, hex: Vector2i) -> String:
	if unbuildable_variants.is_empty():
		return "skyscraper_monolith"
	var idx: int = pick_constrained_variant(run_seed, hex, unbuildable_variants.size(), 101)
	return unbuildable_variants[idx]


## Picks a deterministic urban district type for [param hex].
##
## This used to hash a coarse 3x3 ZONE, so up to nine identical districts sat next to each other and
## the map read as a handful of huge blocks. Districts are now picked per hex under the same
## no-run-of-three rule as every other variant list.
## FEATURES: rare ground variants, chosen by their OWN roll rather than by the 3-colouring that spreads
## `district_types`. The colouring is a proper colouring — no two neighbours ever wear the same variant —
## which is exactly why every entry in that list is as common as every other one, so a distinct FEATURE
## (an open intake shaft in a lakebed) cannot live there without becoming a third of the whole district.
## Rarity needs its own channel, and this is it: still a pure function of the hex, so a chunk built
## later, or in a different order, resolves it identically.
@export var feature_archetypes: PackedStringArray = PackedStringArray()
## Chance in a thousand that a buildable hex wears a feature at all.
@export_range(0, 1000) var feature_chance_per_mille: int = 0
## Relative weights among `feature_archetypes`. Empty means equal.
@export var feature_weights: PackedFloat32Array = PackedFloat32Array()


func has_features() -> bool:
	return not feature_archetypes.is_empty() and feature_chance_per_mille > 0


## The feature this hex wears, or "" for none. One hash decides WHETHER, another decides WHICH, so the
## two questions cannot correlate.
func pick_feature(run_seed: int, hex: Vector2i) -> String:
	if not has_features():
		return ""
	if hash_hex(run_seed, hex, FEATURE_SALT) % 1000 >= feature_chance_per_mille:
		return ""
	var n: int = feature_archetypes.size()
	if n == 1:
		return feature_archetypes[0]
	var total: float = 0.0
	for i: int in range(n):
		total += feature_weight(i)
	if total <= 0.0:
		return feature_archetypes[hash_hex(run_seed, hex, FEATURE_PICK_SALT) % n]
	var roll: float = float(hash_hex(run_seed, hex, FEATURE_PICK_SALT) % 10000) / 10000.0 * total
	var acc: float = 0.0
	for i: int in range(n):
		acc += feature_weight(i)
		if roll < acc:
			return feature_archetypes[i]
	return feature_archetypes[n - 1]


func feature_weight(i: int) -> float:
	if i < feature_weights.size():
		return maxf(feature_weights[i], 0.0)
	return 1.0


## SEAM PROPS: the tiles this district puts along its BOUNDARY with another district — the "short seam of
## shared props" of `ROADMAP.md` §16 (loading yards into salvage, street edges into firebreaks, storm
## drains into intake canals), so the ground says the place changed instead of cutting straight from one
## palette into another.
##
## A THIRD channel, and it had to be one. `district_types` is a proper 3-colouring, so every entry there
## is exactly as common as every other and nothing in it can be rare; `feature_archetypes` is spread by
## the hex's own hash, so nothing in it can be LOCAL. A seam prop is defined by WHERE the hex is, and
## only the district field can answer that — which is why [method pick_seam] takes the answer as an
## argument rather than deriving it from the coordinate.
@export var seam_archetypes: PackedStringArray = PackedStringArray()
## The seam prop this district puts on a boundary with a SPECIFIC neighbour: neighbour district id ->
## archetype id (or an empty string for "this district puts nothing on that particular border").
##
## This is what makes a seam a PAIR rather than a scatter of edge dressing. Every district has several
## neighbours and each boundary is its own transition — the city's border with the Cooling Basin is not
## its border with the Write-Off Belt — and a single list could only answer "some city edge object",
## which would put a salvage-yard loading bay on a cooling-basin border. A neighbour not named here
## falls back to [member seam_archetypes].
@export var seam_pair_archetypes: Dictionary = {}
## Chance in a thousand that a hex ON THE SEAM BAND wears a seam prop instead of its own district type.
## Deliberately below 1000: a band of identical props strung along a whole boundary reads as a fence,
## and a seam is meant to be a broken line of shared things, not a wall between the districts.
@export_range(0, 1000) var seam_chance_per_mille: int = 0
## Relative weights among `seam_archetypes`. Empty means equal.
@export var seam_weights: PackedFloat32Array = PackedFloat32Array()


func has_seam_props() -> bool:
	if seam_chance_per_mille <= 0:
		return false
	return not seam_archetypes.is_empty() or not seam_pair_archetypes.is_empty()


## The seam prop this hex wears, or "" for none. [param on_seam] and [param neighbour_id] are facts about
## the DISTRICT FIELD (`DistrictMap.is_within_band`, `DistrictMap.neighbour_district_id`), not about this
## hex: the picker stays pure — the same (seed, hex, field) always answers the same thing — while the
## rarity and the choice are its own two hashes, so neither can correlate with the other or with any
## other variant list.
##
## A neighbour named in [member seam_pair_archetypes] takes precedence over [member seam_archetypes]: the
## pair is the specific answer and the list is the general one.
func pick_seam(run_seed: int, hex: Vector2i, on_seam: bool, neighbour_id: String = "") -> String:
	if not on_seam or not has_seam_props():
		return ""
	var list: PackedStringArray = seam_archetypes
	if not neighbour_id.is_empty() and seam_pair_archetypes.has(neighbour_id):
		list = PackedStringArray([String(seam_pair_archetypes[neighbour_id])])
	if list.is_empty():
		return ""
	if hash_hex(run_seed, hex, SEAM_SALT) % 1000 >= seam_chance_per_mille:
		return ""
	var n: int = list.size()
	if n == 1:
		return list[0]
	var total: float = 0.0
	for i: int in range(n):
		total += seam_weight(i)
	if total <= 0.0:
		return list[hash_hex(run_seed, hex, SEAM_PICK_SALT) % n]
	var roll: float = float(hash_hex(run_seed, hex, SEAM_PICK_SALT) % 10000) / 10000.0 * total
	var acc: float = 0.0
	for i: int in range(n):
		acc += seam_weight(i)
		if roll < acc:
			return list[i]
	return list[n - 1]


func seam_weight(i: int) -> float:
	if i < seam_weights.size():
		return maxf(seam_weights[i], 0.0)
	return 1.0


func pick_district_type(run_seed: int, hex: Vector2i) -> String:
	if district_types.is_empty():
		return "commercial_district"
	var idx: int = pick_constrained_variant(run_seed, hex, district_types.size(), 202)
	return district_types[idx]


## Picks a deterministic cleared street-lot variant for a tower-occupied [param hex].
func pick_street_lot_variant(run_seed: int, hex: Vector2i) -> String:
	if street_lot_variants.is_empty():
		return "street_lot_crosswalk"
	var idx: int = pick_constrained_variant(run_seed, hex, street_lot_variants.size(), 303)
	return street_lot_variants[idx]


## Salt the pair rule hashes with, kept clear of the per-list variant salts.
const _PAIR_RANK_SALT := 7717
## Feature salts, kept beside the pair's: whether a hex wears a feature, and which one.
const FEATURE_SALT := 4242
const FEATURE_PICK_SALT := 4243
## Seam salts, kept clear of every other list's: whether a seam hex wears a prop at all, and which one.
const SEAM_SALT := 5151
const SEAM_PICK_SALT := 5152

## The shortest variant list the spread rule can guarantee "never a run of three" for: three
## variants run a proper colouring that no two neighbours share, and a FOURTH lets a deliberate
## pair exist (it is the reserved variant). Below three the guarantee is impossible — a hex grid
## contains triangles, so it has no 2-colouring at all — and a biome shipping such a list reads as
## one tile stamped over and over. `test_biome_tile_spread.gd` asserts every registered biome meets
## this, so a thin list is caught rather than tolerated.
const MIN_SPREAD_VARIANT_COUNT: int = 3


## True when [param list] is long enough for the spread rule to hold (see
## [constant MIN_SPREAD_VARIANT_COUNT]). Static and pure, so a test or a biome validator can call it
## without instantiating anything; the pickers themselves still work below this, they simply cannot
## promise the spacing.
static func variant_list_is_spreadable(list: PackedStringArray) -> bool:
	return list.size() >= MIN_SPREAD_VARIANT_COUNT


## Deterministic variant index that allows identical tiles to touch, but only ever in PAIRS.
##
## What a clean map needs is "no run of three", which is exactly "no hex has two identical
## neighbours" — a chain a-b-c gives b two, and so does an L. That rule is what this enforces.
##
## Two halves, both closed form:
##   * Every other hex takes a proper 3-colouring, `(q - r) mod 3`, which no two neighbours ever
##     share. That alone already forbids runs — and it is what shipped first — but it is STRICTER
##     than the ask, and a map where nothing ever touches anything reads as a weave rather than a
##     city, so the second half exists.
##   * A hex that is one of a deliberate PAIR wears the reserved variant `count - 1` instead, so a
##     pair is the only place two identical tiles ever meet.
##
## A pair is kept only when no OTHER pair TOUCHES a hex it touches, because a paired hex already has
## its one counterpart: a second paired neighbour would give it two identical neighbours, which is a
## run of three. Two pairs a single hex apart do NOT clash — the hex between them keeps a colouring
## variant, so it is identical to neither — which is exactly why the clash range below is one hex and
## not two. Every hex belongs to exactly one candidate domino and both members reach the same verdict
## without needing anyone else's answer, so a rank tie-break is all it takes to settle a head-on
## clash.
##
## WHY NOT "seeded hash, then repair the runs" — built, measured, and it cannot work. A hex's variant
## MUST be a pure function of its own coordinate: terrain chunks are built lazily, in whatever order
## the camera wanders, so reading already-assigned state would give a hex a different tile depending
## on how the player got there. A pure LOCAL function cannot know its neighbours' final picks, and
## that is not a detail to engineer around — the hex asked about is the centre of its own window but
## an EDGE of every neighbour's, so it resolves against a configuration that never ships. Over a
## 33x33 sample the largest identical group measured 33, then 14, then 16 tiles across three
## versions, against a target of 2.
static func pick_constrained_variant(run_seed: int, hex: Vector2i, count: int, salt: int) -> int:
	if count <= 1:
		return 0
	if count > 4:
		# No list is this long, and the colouring has no spare variant to reserve for a pair.
		return hash_hex(run_seed, hex, salt) % count
	if count == 4 and _is_paired(run_seed, hex):
		return 3
	# A seeded relabelling only rotates which colouring class wears which variant, so it can never
	# make two neighbours collide.
	var cls: int = posmod(hex.x - hex.y, 3)
	var shift: int = hash_hex(run_seed, Vector2i.ZERO, salt) % 3
	if count == 2:
		# The colouring's class is 0..2 and a two-entry list has no index 2, so the fold has to
		# happen HERE. Two variants cannot avoid touching duplicates (a hex grid has triangles, so
		# it has no 2-colouring), but they can still be a legal index: folding keeps this in 0..1
		# instead of running off the end of the list. `MIN_SPREAD_VARIANT_COUNT` is the length at
		# which the rule actually holds, and the guard test asserts every biome meets it.
		return posmod(cls + shift, 2)
	return posmod(cls + shift, 3)


## The domino a hex belongs to. Rows are tiled (even q, odd q), so every hex has exactly one partner
## and the even-q member names the pair. Working through a matching is what makes the rule close: a
## pair's identity never depends on any other pair's fate.
static func _pair_key(hex: Vector2i) -> Vector2i:
	return Vector2i(hex.x - posmod(hex.x, 2), hex.y)


static func _pair_partner(hex: Vector2i) -> Vector2i:
	var key: Vector2i = _pair_key(hex)
	return Vector2i(key.x + 1, key.y) if key.x == hex.x else key


## Whether this hex's pair is kept. Both members compute this IDENTICALLY: the scan is the union of
## the two one-rings (a function of the pair, not of which member is asking), every candidate is
## judged from that candidate's own key alone, and the answer is a single boolean, so nothing depends
## on iteration order.
##
## A one-ring is the whole conflict range, and the width matters: radius 2 rejected almost every
## candidate (measured 1% of the map paired, against the ~15% the geometry allows), because it also
## excluded the pairs that merely sit NEAR this one without touching it.
static func _is_paired(run_seed: int, hex: Vector2i) -> bool:
	var key: Vector2i = _pair_key(hex)
	var seen: Dictionary = {}
	var scan: Array[Vector2i] = []
	for c: Vector2i in _disk(hex, 1):
		seen[c] = true
		scan.append(c)
	for c: Vector2i in _disk(_pair_partner(hex), 1):
		if not seen.has(c):
			scan.append(c)
	for c: Vector2i in scan:
		var other: Vector2i = _pair_key(c)
		if other == key:
			continue
		if _outranks(run_seed, other, key):
			return false
	return true


## Total order over pair keys, so of two pairs that touch, exactly one survives. Hashed rather than
## positional: ranking by coordinate turns "outranks" into a half-plane test, and only the pairs in
## the top-left corner of the map ever won it.
static func _outranks(run_seed: int, a: Vector2i, b: Vector2i) -> bool:
	var ra: int = hash_hex(run_seed, a, _PAIR_RANK_SALT)
	var rb: int = hash_hex(run_seed, b, _PAIR_RANK_SALT)
	if ra != rb:
		return ra < rb
	return a.y < b.y or (a.y == b.y and a.x < b.x)


## The hexes within [param radius] of [param center], in a fixed order. Axial hex distance is exactly
## `max(|dq|, |dr|, |dq + dr|)` — the usual `(|dq| + |dr| + |dq + dr|) / 2` is the same number, and
## this form says it without an integer division.
static func _disk(center: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dq: int in range(-radius, radius + 1):
		for dr: int in range(-radius, radius + 1):
			if maxi(absi(dq), maxi(absi(dr), absi(dq + dr))) <= radius:
				out.append(Vector2i(center.x + dq, center.y + dr))
	return out


## Returns a deterministic 60-degree rotation step (0..5) for [param hex].
func pick_orientation_steps(run_seed: int, hex: Vector2i) -> int:
	return hash_hex(run_seed, hex, 404) % 6
