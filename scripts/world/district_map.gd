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
const _CompositionLibrary = preload("res://scripts/world/composition_library.gd")
const _CompositionField = preload("res://scripts/world/composition_field.gd")
const _PatchLibrary = preload("res://scripts/world/patch_library.gd")
const _PatchLayout = preload("res://scripts/world/patch_layout.gd")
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

## The smallest share of a boundary's ground a district may hold and still be NAMED by
## [method ground_blend_at]. A ground material needs a texture per named district, so a district present
## at a share of 1e-9 would cost a sampler and draw nothing: below this it is dropped and the rest
## renormalised. The step this introduces is bounded by the constant itself.
const MIN_SHARE: float = 0.0001

## The distance, in units of the softmin temperature `s`, past which the second-nearest district's share
## MUST fall below [constant MIN_SHARE] — `ln(1 / MIN_SHARE)` is 9.21, kept here with a hair of margin —
## so a point deeper than this into its district is answered with that district alone. That answer is
## bit-for-bit the one the full fold would produce, because the fold drops the rival share anyway; see
## the fast-path note on [method ground_blend_at].
const _PURE_DISTANCE_FACTOR: float = 9.6

var run_seed: int = 1
var balance: MapBalanceData
## Biome id -> BiomeData. A district is only ever an id from this catalogue.
var catalog: Dictionary = {}
## Pair key -> [CompositionData]: the CROSSINGS that organise a boundary into a place rather than a
## border (`CompositionField`). Empty when no composition data ships, in which case
## [method composition_archetype_at] costs one lookup and returns "".
var compositions: Dictionary = {}
## Biome id -> Array[PatchKitData]: the kits that compose a district's FABRIC (`PatchLayout`). Empty
## when no kit ships, in which case every patch query is one dictionary test and stops.
var patches: Dictionary = {}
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
## Site-level memos, beside the hex-level ones. Both are PURE functions of the seed, the balance and the
## pool — and a ground vertex asks about NINE sites per call (see [method ground_blend_at]), so a single
## chunk of the surface recomputed tens of thousands of hashes to arrive at answers that cannot change.
var _site_center_cache: Dictionary = {}
var _site_id_cache: Dictionary = {}
## Lattice cell -> the blend scan's candidate table ([method _blend_table]): the nine sites around that
## cell, their district ids and the slots those ids take. Beside the site memos because it is the same
## kind of answer — a pure function of the seed, the pool and the balance — at the granularity a vertex
## scan actually repeats it: every vertex of the cell would otherwise rebuild it from nine lookups.
var _blend_table_cache: Dictionary = {}
## Hex -> the archetype a crossing puts there ("", memoised, so the empty answer is cached too). A
## chunk build asks about the same hex several times; the crossing's answer is a pure function of the
## seed and the district field, so it can be memoised exactly like the id itself.
var _composition_cache: Dictionary = {}
## The corridor's axis per hex, memoised beside the archetype: the bearing every piece of one crossing
## shares, asked once per instance while a chunk is built.
var _composition_axis_cache: Dictionary = {}
## Hex -> whether it wants to anchor a crossing, and hex -> the axis it actually anchors. Both are pure
## functions of the seed, the field and the terrain, and both are asked MANY times: a crossing query
## weighs every anchor candidate near a hex, and every candidate weighs every candidate near ITSELF to
## settle who wins. Measured before these memos: 11,774 `hash_hex` calls in a frame while panning, and
## the 1% low fell from 88 to 50 FPS. With them, the whole scan is dictionary hits after the first ask.
var _candidate_cache: Dictionary = {}
var _anchor_cache: Dictionary = {}
## Hex -> the kit it anchors (`false` for "not an anchor", so the answer can be cached at all), and
## hex -> whether it wants one. Memoised for the same reason as the crossing pair: a coverage query
## weighs every anchor near a hex, and every anchor weighs every candidate near itself. Unlike the
## crossing memos these are ALSO invalid when the path moves — "clear of the build band" is one of the
## tests — so `clear_patch_cache()` is called whenever the path or the reveal changes.
var _patch_anchor_cache: Dictionary = {}
var _patch_candidate_cache: Dictionary = {}
var _patch_reach: int = -1
## WHICH reveal the patch memos were filled against: the field's instance and its revision. The answer
## depends on how much of the map the player has explored, so a memo that outlived a reveal change — or
## that was filled for a DIFFERENT field, as a test or a second view will do — would compose fabric in
## the fog. Cheaper to compare two ints than to trust every caller to call `clear_patch_cache()`.
var _patch_cache_reveal_id: int = 0
var _patch_cache_reveal_revision: int = -1
## Hex -> the mutually-agreed crossing edge ([method seam_installation_direction]). Each answer costs two
## six-neighbour scans plus their biome lookups, and the seam channel, the palette and every crossing
## candidate all ask about the same hexes.
var _installation_cache: Dictionary = {}
## Ceiling on [member _id_cache]: an endless run asks about a lot of hexes. On overflow the memo is
## dropped wholesale rather than evicted piecemeal — it is only a cache, so refilling it is free.
const MAX_ID_CACHE_ENTRIES: int = 65536
var _anchor_radius: int = 0
## True when ANY district in this catalogue declares seam props (`BiomeData.seam_archetypes`). Computed
## once, at construction: the terrain's per-hex archetype resolution asks whether a seam is even a thing
## this run has, and answering it from the field is one boolean instead of a biome lookup on the function
## the panning profile is built around. False means the whole seam channel costs that one boolean.
var has_seam_props: bool = false


func _init(
	p_run_seed: int = 1,
	p_catalog: Dictionary = {},
	p_balance: MapBalanceData = null,
	p_core_anchors: Array[Vector2i] = [],
	p_compositions: Dictionary = {},
	p_patches: Dictionary = {}
) -> void:
	run_seed = p_run_seed
	catalog = p_catalog
	compositions = p_compositions
	patches = p_patches
	balance = p_balance if p_balance != null else _MapBalanceData.load_default()
	core_biome_id = balance.core_biome_id
	pool.clear()
	for key: Variant in catalog.keys():
		if catalog[key] is BiomeData:
			pool.append(String(key))
	pool.sort()
	has_seam_props = false
	for key: Variant in catalog.keys():
		var b: BiomeData = catalog[key] as BiomeData
		if b != null and b.has_seam_props():
			has_seam_props = true
			break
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
	_site_center_cache.clear()
	_site_id_cache.clear()
	# Pure in the seed, the pool and the balance rather than the anchors, but cleared with the rest so
	# no derivation of the field can outlive a move of it.
	_blend_table_cache.clear()
	_composition_cache.clear()   # crossings are placed relative to the districts, which just moved
	_composition_axis_cache.clear()
	_candidate_cache.clear()
	_anchor_cache.clear()
	_installation_cache.clear()
	clear_patch_cache()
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
	return DistrictMap.new(
		p_run_seed, cat, p_balance, p_core_anchors, _CompositionLibrary.load_compositions(),
		_PatchLibrary.load_kits()
	)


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


## The kit [param hex] anchors a composition for, or null when it anchors none.
func patch_anchor_at(
	hex: Vector2i, grid: HexGrid = null, pgen: PathGenerator = null, reveal: RevealField = null
) -> PatchKitData:
	if patches.is_empty():
		return null
	# Cached only when the TERRAIN, the PATH and the REVEAL were all consulted. The answer depends on
	# what stands on the ground, on how near the road runs, and on how much of it the player has mapped —
	# and a caller missing any of the three would store an answer the drawing path would then trust,
	# which is how a block ends up standing in the fog or across a road.
	if grid == null or pgen == null or reveal == null:
		return _PatchLayout.compute_anchor_kit(hex, self, grid, pgen, reveal)
	_sync_patch_cache(reveal)
	var cached: Variant = _patch_anchor_cache.get(hex)
	if cached != null:
		# `false` means "asked, and it anchors nothing" — the sentinel that lets a negative answer be
		# cached at all. Narrowed with `is` rather than `as`: `false as PatchKitData` is an error, and
		# the negative answer is the common case, not the exception.
		if cached is PatchKitData:
			return cached
		return null
	var kit: PatchKitData = _PatchLayout.compute_anchor_kit(hex, self, grid, pgen, reveal)
	if _patch_anchor_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_patch_anchor_cache.clear()
	# `false` is the "asked, and it anchors nothing" sentinel: a null would be indistinguishable from a
	# hex nobody has asked about yet, so the negative answer could never be cached.
	if kit != null:
		_patch_anchor_cache[hex] = kit
	else:
		_patch_anchor_cache[hex] = false
	return kit


## Whether [param hex] wants to anchor a composition on its own account — the cheap half of the test,
## which the rank scan runs on candidates.
func patch_candidate_at(
	hex: Vector2i, grid: HexGrid = null, pgen: PathGenerator = null, reveal: RevealField = null
) -> bool:
	if patches.is_empty():
		return false
	if grid == null or pgen == null or reveal == null:
		return _PatchLayout.compute_candidate(hex, self, grid, pgen, reveal)
	_sync_patch_cache(reveal)
	var cached: Variant = _patch_candidate_cache.get(hex)
	if cached != null:
		return bool(cached)
	var wants: bool = _PatchLayout.compute_candidate(hex, self, grid, pgen, reveal)
	if _patch_candidate_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_patch_candidate_cache.clear()
	_patch_candidate_cache[hex] = wants
	return wants


## The widest reach any shipped kit has — the disk a coverage query has to scan.
func max_patch_reach() -> int:
	if _patch_reach < 0:
		_patch_reach = 0
		for biome: Variant in patches.keys():
			for kit: PatchKitData in (patches[biome] as Array):
				_patch_reach = maxi(_patch_reach, kit.reach_hexes())
	return _patch_reach


## Drops the patch memos. Called when the PATH or the REVEAL moves — both are part of the anchor test
## ("clear of the build band", "mapped"), so a grown lane can dissolve a composition and newly revealed
## ground can compose one, and a memo that outlived either would keep drawing the wrong fabric.
func clear_patch_cache() -> void:
	_patch_anchor_cache.clear()
	_patch_candidate_cache.clear()
	_patch_cache_reveal_id = 0
	_patch_cache_reveal_revision = -1


## Drops the patch memos when the caller's reveal is not the one they were filled against. The same
## dependency `clear_patch_cache()` exists for, enforced here so it cannot be forgotten: a caller that
## holds a *different* `RevealField` — a second view, a test, a replay — gets its own answers.
func _sync_patch_cache(reveal: RevealField) -> void:
	var id: int = reveal.get_instance_id()
	if id == _patch_cache_reveal_id and reveal.revision() == _patch_cache_reveal_revision:
		return
	_patch_anchor_cache.clear()
	_patch_candidate_cache.clear()
	_patch_cache_reveal_id = id
	_patch_cache_reveal_revision = reveal.revision()


## The archetype a CROSSING puts on [param hex] (`CompositionField`), or "" when no crossing runs
## through it.
##
## Memoised like [method district_id_at], and for the same reason: a chunk build resolves the same hex
## more than once. The gate order matters here — most pairs ship no composition at all, so the common
## case has to cost one dictionary test and stop, never a band walk. [param grid] is the terrain the
## The axis of the crossing that owns [param hex] — the bearing all of its pieces are turned to — or
## [constant Vector2i.ZERO]. Memoised on the same terms as the archetype below, and for the same reason:
## it is asked once per drawn instance, and a corridor that cannot agree on its own axis draws its canal
## and its gate facing different ways.
func composition_axis_at(hex: Vector2i, grid: HexGrid = null) -> Vector2i:
	if compositions.is_empty():
		return Vector2i.ZERO
	if grid == null:
		return _CompositionField.axis_at(hex, self, null)
	var cached: Variant = _composition_axis_cache.get(hex)
	if cached != null:
		return cached as Vector2i
	var axis: Vector2i = _CompositionField.axis_at(hex, self, grid)
	if _composition_axis_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_composition_axis_cache.clear()
	_composition_axis_cache[hex] = axis
	return axis


## crossing has to fit around (it will not run through rubble, a road or the base), and is a pure
## function of the seed, so the memo cannot hold an answer the field would not give again.
func composition_archetype_at(hex: Vector2i, grid: HexGrid = null) -> String:
	if compositions.is_empty():
		return ""
	# Cached only when the terrain was consulted: the answer depends on what is standing on the corridor
	# (rubble, road, the base), and a caller with no grid would otherwise store a permissive answer that
	# the drawing path would then trust — which is exactly how a crossing ends up drawn across rubble.
	if grid == null:
		return _CompositionField.archetype_at(hex, self, null)
	var cached: Variant = _composition_cache.get(hex)
	if cached != null:
		return String(cached)
	var archetype: String = _CompositionField.archetype_at(hex, self, grid)
	if _composition_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_composition_cache.clear()
	_composition_cache[hex] = archetype
	return archetype


## The axis [param hex] would run a crossing along if it anchors one, or [constant Vector2i.ZERO].
## Memoised: the rank test that decides it weighs every candidate near a hex.
func crossing_anchor_axis(hex: Vector2i, grid: HexGrid = null) -> Vector2i:
	if compositions.is_empty():
		return Vector2i.ZERO
	if grid == null:
		return _CompositionField.compute_anchor_axis(hex, self, null)
	var cached: Variant = _anchor_cache.get(hex)
	if cached != null:
		return cached as Vector2i
	var dir: Vector2i = _CompositionField.compute_anchor_axis(hex, self, grid)
	if _anchor_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_anchor_cache.clear()
	_anchor_cache[hex] = dir
	return dir


## Whether [param hex] wants to anchor a crossing on its own account — the cheap half of the test, split
## out because the rank test has to run it on candidates without recursing into the rank test. Memoised
## for the same reason as [method crossing_anchor_axis]: the scan asks about 37 hexes per candidate.
func crossing_candidate_axis(hex: Vector2i, grid: HexGrid = null) -> Vector2i:
	if compositions.is_empty():
		return Vector2i.ZERO
	if grid == null:
		return _CompositionField.compute_candidate_axis(hex, self, null)
	var cached: Variant = _candidate_cache.get(hex)
	if cached != null:
		return cached as Vector2i
	var dir: Vector2i = _CompositionField.compute_candidate_axis(hex, self, grid)
	if _candidate_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_candidate_cache.clear()
	_candidate_cache[hex] = dir
	return dir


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


## True when [param hex] lies within [param band] hexes of ground that wears a DIFFERENT district — the
## band a seam prop may stand on (`BiomeData.seam_archetypes`, `MapBalanceData.seam_band_hexes`).
##
## Band 1 is the boundary hexes themselves (a neighbour wearing something else), and each wider band adds
## one ring, found by growing a frontier outward until it meets a differnt district. Every lookup goes
## through the memoised [method district_id_at], so a band of 1 or 2 is a handful of dictionary hits, and
## the walk stops at the first different district it finds rather than scanning a disc.
##
## Note it asks about the hex's OWN district at the centre — that is the point of the channel: A's edge
## props stand on A's side of the border and B's on B's, which is what makes the border legible.
func is_within_band(hex: Vector2i, band: int) -> bool:
	if band <= 0 or pool.is_empty():
		return false
	var here: String = district_id_at(hex)
	var seen: Dictionary = {hex: true}
	var frontier: Array[Vector2i] = [hex]
	for _depth: int in range(band):
		var next: Array[Vector2i] = []
		for c: Vector2i in frontier:
			for n: Vector2i in _NBRS:
				var nb: Vector2i = c + n
				if seen.has(nb):
					continue
				seen[nb] = true
				if district_id_at(nb) != here:
					return true
				next.append(nb)
		frontier = next
	return false


## The district id of the FIRST neighbour wearing a different district, or "" when every neighbour wears
## this one. The seam channel needs it because a boundary is specific: the pair a district puts on its
## border with one neighbour is not the pair it puts on the border with another
## (`BiomeData.seam_pair_archetypes`).
##
## "First" is a fixed order over the six edge directions, so the answer is stable for a hex — a boundary
## hex where two neighbours differ resolves to the same one every visit, which is what keeps the terrain
## deterministic under lazy chunk building.
func neighbour_district_id(hex: Vector2i) -> String:
	var here: String = district_id_at(hex)
	for n: Vector2i in _NBRS:
		var other: String = district_id_at(hex + n)
		if other != here:
			return other
	return ""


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


## Both ends must choose the same physical edge. This prevents forks and gives
## every installation one axis, independent of chunk order or reveal state.
func seam_installation_direction(hex: Vector2i) -> Vector2i:
	var cached: Variant = _installation_cache.get(hex)
	if cached != null:
		return cached as Vector2i
	var dir: Vector2i = _compute_installation_direction(hex)
	if _installation_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_installation_cache.clear()
	_installation_cache[hex] = dir
	return dir


func _compute_installation_direction(hex: Vector2i) -> Vector2i:
	var dir: Vector2i = _preferred_installation_edge(hex)
	if dir != Vector2i.ZERO and _preferred_installation_edge(hex + dir) == -dir:
		return dir
	return Vector2i.ZERO


func _preferred_installation_edge(hex: Vector2i) -> Vector2i:
	var own: BiomeData = biome_at(hex)
	if own == null or not own.has_seam_props():
		return Vector2i.ZERO
	var best: Vector2i = Vector2i.ZERO
	var best_rank: int = 1 << 32
	for dir: Vector2i in _NBRS:
		var other: BiomeData = biome_at(hex + dir)
		if other == null or other.id == own.id or not other.has_seam_props():
			continue
		if String(own.seam_pair_archetypes.get(other.id, "")).is_empty() \
				and (own.seam_pair_archetypes.has(other.id) or own.seam_archetypes.is_empty()):
			continue
		if String(other.seam_pair_archetypes.get(own.id, "" )).is_empty() \
				and (other.seam_pair_archetypes.has(own.id) or other.seam_archetypes.is_empty()):
			continue
		var rank: int = hash(hex * 2 + dir)
		if rank < best_rank:
			best_rank = rank
			best = dir
	return best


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
	# Memoised: two hashes is cheap ONCE, and a blend query asks about nine sites (see the class note on
	# `_site_center_cache`). Vector2i(0, 0) is a legitimate answer here, which is why the miss test is
	# `null` and not a falsy check.
	var cached: Variant = _site_center_cache.get(site)
	if cached != null:
		return cached as Vector2i
	var s: int = maxi(1, balance.lattice_spacing)
	var j: int = int(roundf(clampf(balance.site_jitter, 0.0, 0.45) * float(s)))
	var span: int = 2 * j + 1
	var dx: int = int(BiomeData.hash_hex(run_seed, site, _SALT_SITE_X) % span) - j
	var dy: int = int(BiomeData.hash_hex(run_seed, site, _SALT_SITE_Y) % span) - j
	var out: Vector2i = Vector2i(site.x * s + dx, site.y * s + dy)
	if _site_center_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_site_center_cache.clear()
	_site_center_cache[site] = out
	return out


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


## Continuous hex-space distance from a fractional point to a site centre: the same metric
## [method _HexGrid.hex_distance] uses, extended to fractional coordinates so a ground VERTEX — which
## sits between hexes — has a distance too. This is what makes the blend field below continuous while
## staying in the gameplay metric rather than in world units.
static func _frac_hex_distance(a: Vector2, b: Vector2) -> float:
	var dq: float = a.x - b.x
	var dr: float = a.y - b.y
	return (absf(dq) + absf(dr) + absf(dq + dr)) * 0.5


## The CONTINUOUS district field at a fractional hex coordinate: the districts present there and how
## much of each, summing to 1. At most THREE are named — see the note on triple points below.
##
## [method district_id_at] answers one hex at a time, which is all a per-hex tile needs. A continuous
## ground surface asks about VERTICES — points BETWEEN hexes — so it needs a field that is defined there,
## and this is that field: the same jittered lattice, measured with the continuous form of the hex metric
## ([method _frac_hex_distance]) and weighted softly, so the boundary it draws runs along the same place
## the hexes change district.
##
## Returns `{"a", "b", "c", "wa", "wb", "wc"}`: ids sorted so the answer is named the same way round
## every time, with `w` their shares. `c` is empty and `wc` zero where only two districts meet.
##
## The weights are a softmin of distance — `exp(-d / s)` normalised, over each district's NEAREST
## ground — which is what makes this continuous, and continuity is the whole point: the caller draws a
## SURFACE from it, so a step in a weight would be a seam in the world.
##
## WHY THREE, and why not two: a two-way blend cannot be continuous at a point where three districts
## meet, because the pair being blended has to change there. Measured on the prototype's first attempt
## (seed 4242, a walk across the city/Basin boundary): the mix jumped 0.258 in a single sample step with
## two weights, and the same walk with three steps by less than 0.01. A FIFTH district at one point would
## reintroduce it, which is why the caller is expected to draw the two or three a chunk actually has.
##
## The core is a candidate like any other, carrying the signed distance to its own edge rather than to a
## site centre, so the disc's boundary cross-fades into whatever the lattice puts beside it and needs no
## special case at all. Its ANCHOR band ([member core_anchors]) is deliberately not part of the field:
## that is a small pin around the opening road, and following it here would put a wobbly outline in the
## middle of the city.
##
## THE FAST PATHS. The full field is a several-dictionary construction with two sorts, which measured
## at ~22 us per call and made a boundary-straddling chunk — ~1,500 vertices, seven per hex — the worst
## frame of a pan (~35 ms of a ~40 ms frame). Two of the answers never needed it, and each returns
## exactly what the fold below would have produced: a point a temperature inside the core's edge is the
## core alone (the lattice share is scaled by zero), and a point whose second-nearest district is
## farther than [constant _PURE_DISTANCE_FACTOR] temperatures is its nearest district alone (the rival
## share is below [constant MIN_SHARE], so the fold would drop it). What remains is the same fold,
## rebuilt to allocate no intermediate dictionaries or lists.
##
## Render-only: nothing in gameplay reads this, and the discrete answer stays [method district_id_at].
func ground_blend_at(hex_f: Vector2) -> Dictionary:
	if pool.is_empty():
		return _pure_field(core_biome_id)
	# Half the blend width: the band over which a district's share climbs from one half to nearly all of
	# it is about `2 * blend_hexes`, and it is set by this in the manner of a softmax temperature.
	var s: float = maxf(0.05, balance.ground_blend_hexes) * 0.5

	# THE CORE IS A REGION, NOT A SITE, and it has to be weighted as one.
	#
	# The discrete field's rule is "inside the disc the core, outside it the nearest site", with a hard
	# edge at the disc's radius. Modelling the core as one more candidate in the distance comparison does
	# NOT reproduce that: a region's distance to its own boundary is not comparable with a distance to a
	# POINT, so a point a hex outside the disc still measured "1 hex from the core" while its nearest site
	# centre was five away — and the city therefore won ground that the map had already handed to the
	# Basin. Measured: whole hexes of city paving, with a one-triangle seam, in the middle of the pan.
	#
	# So the core's share is a function of the signed distance to its OWN boundary, and the lattice is
	# weighted inside what is left. The transition is the `2 * s` either side of the disc's edge, which is
	# the same shape as every other boundary here — and, crucially, it is local to that edge.
	var d_core: float = _frac_hex_distance(hex_f, Vector2.ZERO) - float(balance.core_radius)
	var core_share: float = clampf(0.5 - d_core / (2.0 * s), 0.0, 1.0)
	# A point a full temperature inside the edge is the core and nothing else: the lattice's share is
	# scaled by `(1 - core_share)`, which is zero, so the fold could only name the core anyway.
	if core_share >= 1.0:
		return _pure_field(core_biome_id)

	# The nine candidate sites of the 3x3 lattice neighbourhood as one memoised table
	# ([member _blend_table_cache]), each cell carrying its district as an integer slot.
	var entry: Array = _blend_table(site_of(Vector2i(floori(hex_f.x), floori(hex_f.y))))
	var sites: PackedVector2Array = entry[0]
	var slots: PackedInt32Array = entry[1]
	var cell_ids: PackedStringArray = entry[2]

	# The nine distances, in the table's order. The hex metric of [method _frac_hex_distance] is inlined
	# here: this is the innermost arithmetic of the pan's hottest call, and the call itself measured at
	# 0.18 us against the loop it lives in.
	var dists := PackedFloat64Array()
	for i: int in range(sites.size()):
		var site: Vector2 = sites[i]
		var dq: float = hex_f.x - site.x
		var dr: float = hex_f.y - site.y
		dists.append((absf(dq) + absf(dr) + absf(dq + dr)) * 0.5)
	var best: int = 0
	for i: int in range(1, dists.size()):
		if dists[i] < dists[best]:
			best = i
	# The nearest site of ANY district and the nearest site of a DIFFERENT one. When the gap between
	# them exceeds what [constant MIN_SHARE] can survive, the fold below can only name the nearest alone
	# — answer that now and skip it. This is the shortcut most of a boundary chunk's vertices take:
	# they are the chunk's interior, paying a per-vertex fold to be told what one district's name
	# already implies.
	if core_share <= 0.0:
		var best_slot: int = slots[best]
		var rival: float = INF
		for i: int in range(dists.size()):
			if slots[i] != best_slot and dists[i] < rival:
				rival = dists[i]
		if rival > float(dists[best]) + _PURE_DISTANCE_FACTOR * s:
			return _pure_field(String(cell_ids[best_slot]))

	# Each district's NEAREST ground: a district is present once, however many of its sites are in range
	# (two sites of one district meeting at their own Voronoi edge is not a boundary at all).
	var n_slots := PackedInt32Array()
	var n_dist := PackedFloat64Array()
	for i: int in range(dists.size()):
		var slot: int = slots[i]
		var at: int = n_slots.find(slot)
		if at < 0:
			n_slots.append(slot)
			n_dist.append(dists[i])
		elif dists[i] < n_dist[at]:
			n_dist[at] = dists[i]
	var d_min: float = float(dists[best])
	# The lattice's softmin, over what the core has not already claimed. The nearest's weight is `exp(0)`
	# so `lattice_total` cannot be zero, and the normalisation below cannot divide by it or by a district
	# that is not there.
	var core_w: float = core_share
	var lattice_total: float = 0.0
	for i: int in range(n_slots.size()):
		lattice_total += exp(-(n_dist[i] - d_min) / s)
	var names := PackedStringArray()
	var shares := PackedFloat64Array()
	for i: int in range(n_slots.size()):
		var share: float = exp(-(n_dist[i] - d_min) / s) / lattice_total * (1.0 - core_share)
		# The core is a lattice district's id too (its id is in the pool), and a district is named once:
		# a lattice region wearing the core's own id adds to the core's share rather than opening a
		# second slot for the same name.
		if String(cell_ids[n_slots[i]]) == core_biome_id:
			core_w += share
		else:
			names.append(String(cell_ids[n_slots[i]]))
			shares.append(share)
	if core_w > 0.0:
		names.append(core_biome_id)
		shares.append(core_w)
	# The three largest shares, and the rest are too small to draw. A fourth district can only matter at
	# a point where four sites are equidistant, which is why three is the model's limit. Selected into
	# three ordered slots rather than sorted: the call allocates no intermediate list, and
	# [method _rank_before] is the one place that decides what "largest" means.
	var r_names := PackedStringArray()
	var r_shares := PackedFloat64Array()
	for i: int in range(names.size()):
		var at: int = r_names.size()
		while at > 0 and _rank_before(names[i], shares[i], r_names[at - 1], r_shares[at - 1]):
			at -= 1
		r_names.insert(at, names[i])
		r_shares.insert(at, shares[i])
	if r_names.size() > 3:
		r_names.resize(3)
		r_shares.resize(3)
	var total: float = 0.0
	for i: int in range(r_shares.size()):
		total += r_shares[i]
	if total <= 0.0:
		return _pure_field(core_biome_id)
	# A district that is present at a share too small to see is not named at all: a ground material needs
	# a texture per named district, so naming one at 1e-9 would cost a sampler for nothing.
	# Named in a fixed order — by ID ascending, so the slots read `a < b < c` and not first/second/third
	# by weight, which is what lets two ends of the same boundary agree about which is which.
	var a: String = ""
	var b: String = ""
	var c: String = ""
	var wa: float = 0.0
	var wb: float = 0.0
	var wc: float = 0.0
	var kept: float = 0.0
	for i: int in range(r_shares.size()):
		var share: float = r_shares[i] / total
		if share < MIN_SHARE:
			continue
		kept += share
		if a.is_empty() or r_names[i] < a:
			c = b
			wc = wb
			b = a
			wb = wa
			a = r_names[i]
			wa = share
		elif b.is_empty() or r_names[i] < b:
			c = b
			wc = wb
			b = r_names[i]
			wb = share
		elif c.is_empty() or r_names[i] < c:
			c = r_names[i]
			wc = share
	if a.is_empty():
		return _pure_field(core_biome_id)
	return {"a": a, "b": b, "c": c, "wa": wa / kept, "wb": wb / kept, "wc": wc / kept}


## The field's answer when one district holds the whole ground — the shape every early return of
## [method ground_blend_at] makes, kept in one place so those returns cannot drift apart.
func _pure_field(id: String) -> Dictionary:
	return {"a": id, "b": "", "c": "", "wa": 1.0, "wb": 0.0, "wc": 0.0}


## The 3x3 lattice neighbourhood of [param base] as one reusable table:
## `[PackedVector2Array sites, PackedInt32Array slots, PackedStringArray ids]` — the nine cells in the
## scan's own order, each carrying its district as a SLOT (an index into the entry's id list), so a
## vertex scan compares integers where it used to compare strings. Memoised
## ([member _blend_table_cache]): it is a pure function of the seed, the pool and the balance, and every
## vertex of the cell would otherwise rebuild it from nine site lookups and nine district resolutions.
func _blend_table(base: Vector2i) -> Array:
	var cached: Variant = _blend_table_cache.get(base)
	if cached != null:
		return cached as Array
	var sites := PackedVector2Array()
	var slots := PackedInt32Array()
	var ids := PackedStringArray()
	for dq: int in range(-1, 2):
		for dr: int in range(-1, 2):
			var cell := Vector2i(base.x + dq, base.y + dr)
			sites.append(Vector2(site_center(cell)))
			var id: String = district_id_for_site(cell)
			var slot: int = ids.find(id)
			if slot < 0:
				ids.append(id)
				slot = ids.size() - 1
			slots.append(slot)
	var entry: Array = [sites, slots, ids]
	if _blend_table_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_blend_table_cache.clear()
	_blend_table_cache[base] = entry
	return entry


## Whether [param id_a] at weight [param w_a] ranks before [param id_b] at [param w_b]: weight
## descending, and on an approximately equal pair the id ascending. Approximate because this is the
## tie test at a Voronoi vertex, where two districts' shares differ only in their last bits and an exact
## comparison would let the ranking — and so which name takes which slot — flip on a rounding error.
static func _rank_before(id_a: String, w_a: float, id_b: String, w_b: float) -> bool:
	if not is_equal_approx(w_a, w_b):
		return w_a > w_b
	return id_a < id_b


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
	# Memoised: the answer is a pure function of the site, the seed and the pool (the repair below reads
	# other sites' RAW picks, never their repaired ones), and it costs SEVEN hashes — itself plus the six
	# neighbours — which the ground asked for at every vertex of every boundary chunk.
	var cached: Variant = _site_id_cache.get(site)
	if cached != null:
		return String(cached)
	var out: String = _compute_district_id_for_site(site)
	if _site_id_cache.size() >= MAX_ID_CACHE_ENTRIES:
		_site_id_cache.clear()
	_site_id_cache[site] = out
	return out


func _compute_district_id_for_site(site: Vector2i) -> String:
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
