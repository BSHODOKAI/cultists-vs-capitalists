## DistrictMap
##
## Which district a hex belongs to, for the multi-biome groundwork. A district is a PLACE: it decides
## what the ground looks like and which corporate operator is likelier to arrive there — never a
## gameplay rule of its own (`ROADMAP.md` §16).
##
## **The map is a pure function of (hex, run_seed).** That is not a stylistic choice: terrain chunks are
## built lazily, in whatever order the camera wanders, so a hex whose district depended on already-
## assigned state would change depending on how the player reached it — and would diverge between live
## play and a replay. `BiomeData.pick_constrained_variant` records the same rule for the variant
## picker, where a "seeded hash, then repair the runs" scheme was built and measured dead for exactly
## this reason. Nothing here is stateful, so nothing here can get that wrong.
##
## Layout: an infinite jittered lattice of SITES, each wearing one biome from the catalogue, with the
## Sanctum's core pinned to one biome by a DISC (`MapBalanceData.core_radius`). Distances are hex
## distances — never world or pixel distances, as everywhere else in gameplay code.
##
## The sizing is measured, not chosen: see `tests/baselines/growth_footprint.md`. A run's territory is
## ~35 hexes across with each lane's spawn ~20 hexes from the Sanctum, so a lattice spacing of ~18 puts
## several districts inside one run's reach.
class_name DistrictMap
extends RefCounted

const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _MapBalanceData = preload("res://scripts/world/map_balance_data.gd")

## The six axial neighbours, matching `PathConstants.HEX_DIRECTIONS`. Repeated locally so this
## RefCounted carries no dependency on the path layer.
const _NBRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

## Salt offsets, kept distinct so the site-centre jitter, the site's biome and the tie-break cannot
## correlate with one another.
const _SALT_SITE_X: int = 811
const _SALT_SITE_Y: int = 877
const _SALT_SITE_BIOME: int = 404
const _SALT_SITE_ORDER: int = 991

var run_seed: int = 1
var balance: MapBalanceData
## Biome id -> BiomeData. A district is only ever an id from this catalogue.
var catalog: Dictionary = {}
## The ids a district may be, in a SORTED order so the layout cannot depend on catalogue insertion
## order (or on `BiomeLibrary.BIOME_PATHS` being reordered).
var pool: Array[String] = []
## The biome worn by everything inside [member MapBalanceData.core_radius].
var core_biome_id: String = "urban_center"
## Hexes the core district is pinned AROUND, on top of the core disc — normally the run's opening path.
##
## The disc alone cannot guarantee the opening is one district, and that was measured rather than
## assumed: a run's initial path ends anywhere from 2 to 17 hexes from the Sanctum (median 14, and
## 62 of 200 seeds at the 17-hex maximum), so a disc sized for the median leaves the tail of the
## opening route — and, worse, the spawn end the first growth extends FROM — out in another district.
## Seeds 1 and 12345 started in the Cooling Basin that way. Pinning the opening route makes "the
## Sanctum's opening is unambiguously the city" true for EVERY seed instead of most of them.
var core_anchors: Array[Vector2i] = []
## The core ANCHOR BAND precomputed as a hex set (each anchor's disk, at
## [member MapBalanceData.core_anchor_radius]). `is_core` is asked for every hex the terrain draws, and
## the anchor loop it replaces cost one `hex_distance` per anchor per hex — measured at 5,479 calls per
## frame while panning, the single hottest function in the profile.
var _core_cells: Dictionary = {}
## Read-through memo for [method district_id_at]. The terrain asks the same hex several times per build
## (its own tile, its neighbours' for the seam, the boundary test), and every answer costs a 9-cell
## nearest-site search. Set once per run; the answer is a pure function of (seed, anchors, hex).
var _id_cache: Dictionary = {}
## Ceiling on [member _id_cache]: an endless run asks about a lot of hexes. On overflow the memo is
## dropped wholesale rather than evicted piecemeal — it is only a cache, so refilling it is free.
const MAX_ID_CACHE_ENTRIES: int = 65536
var _anchor_radius: int = 0


func _init(
	p_run_seed: int = 1,
	p_catalog: Dictionary = {},
	p_balance: MapBalanceData = null,
	p_core_anchors: Array[Vector2i] = []
) -> void:
	run_seed = p_run_seed
	catalog = p_catalog
	balance = p_balance if p_balance != null else _MapBalanceData.load_default()
	core_biome_id = balance.core_biome_id
	pool.clear()
	for key: Variant in catalog.keys():
		if catalog[key] is BiomeData:
			pool.append(String(key))
	pool.sort()
	# A catalogue that forgot the core biome must not put an unresolvable id on the Sanctum's own
	# ground: fall back to whatever the pool does have.
	if not catalog.has(core_biome_id) and not pool.is_empty():
		core_biome_id = pool[0]
	set_core_anchors(p_core_anchors)


## Pins the core district around [param hexes] (see [member core_anchors]). Called once at run
## creation, with the run's own opening path — which is itself a pure function of the seed, so a
## replay pins the identical set.
func set_core_anchors(hexes: Array[Vector2i]) -> void:
	core_anchors = hexes.duplicate()
	_anchor_radius = maxi(0, balance.core_anchor_radius)
	_core_cells.clear()
	_id_cache.clear()
	for a: Vector2i in core_anchors:
		for h: Vector2i in _HexGrid.hex_disk(a, _anchor_radius):
			_core_cells[h] = true


## Builds a map from the registered biome catalogue.
static func from_library(
	p_run_seed: int,
	p_balance: MapBalanceData = null,
	p_core_anchors: Array[Vector2i] = []
) -> DistrictMap:
	var cat: Dictionary = {}
	for b: BiomeData in _BiomeLibrary.load_biomes():
		if b != null and not b.id.is_empty():
			cat[b.id] = b
	return DistrictMap.new(p_run_seed, cat, p_balance, p_core_anchors)


# --- Placement queries --------------------------------------------------------

## The district id at [param hex]: the core biome inside the core region, else the nearest site's.
##
## Memoised (see [member _id_cache]). The memo cannot change an answer — this is a pure function of the
## seed, the anchors and the hex — it only stops the terrain paying for the same 9-cell site search
## several times per hex per rebuild.
func district_id_at(hex: Vector2i) -> String:
	if pool.is_empty():
		return core_biome_id
	var cached: Variant = _id_cache.get(hex)
	if cached != null:
		return String(cached)
	var id: String = core_biome_id if is_core(hex) else district_id_for_site(nearest_site(hex))
	if _id_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_id_cache.clear()
	_id_cache[hex] = id
	return id


## The [BiomeData] at [param hex], or null when the catalogue has no such district (a run built
## against a data set that dropped a district must degrade, not crash).
func biome_at(hex: Vector2i) -> BiomeData:
	return catalog.get(district_id_at(hex)) as BiomeData


## True when [param hex] is on the mapped edge: it, or any neighbour, wears a different district.
## Computed locally (a neighbour's district is a pure function too), so a seam is cheap to test while
## a chunk is being built.
func is_boundary(hex: Vector2i) -> bool:
	var here: String = district_id_at(hex)
	for n: Vector2i in _NBRS:
		if district_id_at(hex + n) != here:
			return true
	return false


## True when [param hex] lies inside the Sanctum's core district: the core disc, or the anchor band
## precomputed from the run's opening path (see [member _core_cells]).
func is_core(hex: Vector2i) -> bool:
	if _core_cells.has(hex):
		return true
	return _HexGrid.hex_distance(hex, Vector2i.ZERO) <= maxi(0, balance.core_radius)


## The direction from [param hex] to the first neighbour that wears a DIFFERENT district, or
## [constant Vector2i.ZERO] when the hex is not on a boundary (or the only "different" neighbour is the
## zero-offset itself, which is why the core disc is checked first).
##
## One call answers what the seam blend needs — "is this a seam, and which way is across it" — in seven
## cached lookups, where asking [method is_boundary] and then scanning the directions again cost fourteen.
## [param start_index] rotates the scan so a caller that wants variety per hex (the seam blend, which
## passes a hash) does not always lean toward the same side of the boundary.
func seam_direction(hex: Vector2i, start_index: int = 0) -> Vector2i:
	var here: String = district_id_at(hex)
	var count: int = _NBRS.size()
	var start: int = posmod(start_index, count)
	for k: int in range(count):
		var n: Vector2i = _NBRS[(start + k) % count]
		if district_id_at(hex + n) != here:
			return n
	return Vector2i.ZERO


# --- Sites --------------------------------------------------------------------

## The lattice cell [param hex] falls in.
func site_of(hex: Vector2i) -> Vector2i:
	var s: int = maxi(1, balance.lattice_spacing)
	return Vector2i(
		floori((float(hex.x) + float(s) * 0.5) / float(s)),
		floori((float(hex.y) + float(s) * 0.5) / float(s)),
	)


## A site's centre: its lattice position pushed around by a deterministic jitter, so district
## boundaries are organic rather than a lattice of straight rays. Integer arithmetic throughout — a
## float round-trip here is a determinism hole waiting for a different platform.
func site_center(site: Vector2i) -> Vector2i:
	var s: int = maxi(1, balance.lattice_spacing)
	var j: int = int(roundf(clampf(balance.site_jitter, 0.0, 0.45) * float(s)))
	var span: int = 2 * j + 1
	var dx: int = int(BiomeData.hash_hex(run_seed, site, _SALT_SITE_X) % span) - j
	var dy: int = int(BiomeData.hash_hex(run_seed, site, _SALT_SITE_Y) % span) - j
	return Vector2i(site.x * s + dx, site.y * s + dy)


## The site whose centre is nearest to [param hex]. The 3x3 cell neighbourhood is sufficient (and
## exact) while the jitter stays below half the spacing, which
## `MapBalanceData.site_jitter` is clamped well inside.
func nearest_site(hex: Vector2i) -> Vector2i:
	var base: Vector2i = site_of(hex)
	var best: Vector2i = base
	var best_d: int = 1 << 30
	var best_order: int = 1 << 30
	for dq: int in range(-1, 2):
		for dr: int in range(-1, 2):
			var cell := Vector2i(base.x + dq, base.y + dr)
			var d: int = _HexGrid.hex_distance(hex, site_center(cell))
			var order: int = BiomeData.hash_hex(run_seed, cell, _SALT_SITE_ORDER)
			# A total order over sites settles an exact tie the same way from either side of it.
			if d < best_d or (d == best_d and order < best_order):
				best_d = d
				best_order = order
				best = cell
	return best


## The district a site wears. Two ADJACENT sites wear different districts wherever the pool allows it:
## two neighbouring cells of one district merge into one blob, and a map of a few huge blobs has no
## geography in it at all.
##
## The repair is LOCAL and CANONICAL (it reads only other sites' RAW picks, which are pure functions of
## the site), so the answer never depends on which site is asked about first — a stateful "assign as
## you go" scheme would diverge between live play and a replay. It searches the WHOLE pool before
## giving up: the single-shift version this replaced was correct only for a two-district catalogue and
## silently left adjacent pairs sharing a district once a third and fourth district existed
## (`tests/test_district_map.gd::test_06` caught exactly that).
func district_id_for_site(site: Vector2i) -> String:
	if pool.is_empty():
		return core_biome_id
	var idx: int = _raw_site_index(site)
	if pool.size() >= 3:
		var nbr_raw: Array[int] = []
		for n: Vector2i in _NBRS:
			nbr_raw.append(_raw_site_index(site + n))
		for shift: int in range(pool.size()):
			var candidate: int = (idx + shift) % pool.size()
			if not nbr_raw.has(candidate):
				return pool[candidate]
	return pool[idx]


func _raw_site_index(site: Vector2i) -> int:
	return int(BiomeData.hash_hex(run_seed, site, _SALT_SITE_BIOME) % pool.size())


# --- Operator / presentation --------------------------------------------------

## The corporate operator whose land [param district_id] is, "" when unknown. A PREFERENCE for the
## director's roll, never a lock (`ROADMAP.md` §16).
func operator_for(district_id: String) -> String:
	var b: BiomeData = catalog.get(district_id) as BiomeData
	return b.operator_faction if b != null else ""


## The weaker second claim on [param district_id], "" when there is none.
func secondary_operator_for(district_id: String) -> String:
	var b: BiomeData = catalog.get(district_id) as BiomeData
	return b.secondary_operator_faction if b != null else ""


## The name to show a player for [param district_id] (short form when the biome defines one).
func place_name_for(district_id: String) -> String:
	var b: BiomeData = catalog.get(district_id) as BiomeData
	return b.place_name() if b != null else district_id


## Every district id present within [param radius] hexes of the origin, for UI and tests.
func districts_within(radius: int) -> Array[String]:
	var seen: Dictionary = {}
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, maxi(0, radius)):
		seen[district_id_at(h)] = true
	var out: Array[String] = []
	for k: Variant in seen.keys():
		out.append(String(k))
	out.sort()
	return out


## Every lattice SITE whose ground reaches within [param radius] hexes of the origin — i.e. how many
## distinct PLACES a run can touch. Distinct from [method districts_within], which counts distinct
## BIOMES: with a small catalogue two cells can wear the same biome, so a run can visit several places
## and still see repeats. That is a content gap, not a layout one, and keeping the two counts separate
## is what makes it visible.
func sites_within(radius: int) -> Array[Vector2i]:
	var seen: Dictionary = {}
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, maxi(0, radius)):
		seen[nearest_site(h)] = true
	var out: Array[Vector2i] = []
	for k: Variant in seen.keys():
		out.append(k as Vector2i)
	out.sort()
	return out
