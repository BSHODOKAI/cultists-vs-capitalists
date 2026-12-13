## PatchLayout
##
## Resolves a district's FABRIC one hex at a time — which patch block, if any, stands over this ground.
##
## Pure in `(run_seed, hex, district field, terrain)`, the same contract the district field and the
## crossing field keep, and for the same reason: terrain chunks are built lazily in whatever order the
## camera wanders, so a composition whose placement depended on already-built state would move under a
## pan and differ between live play and a replay.
##
## Two rules carry the whole design:
##
## 1. **An anchor owns its footprint.** A composition is enumerated from ONE hex, so exactly one chunk
##    ever draws it; every other hex it covers resolves to "owned by that anchor" and draws no tile of
##    its own. Nothing is drawn twice and nothing is split across a chunk boundary.
## 2. **A composition stands only where the rules never needed the ground, and only where the player has
##    mapped it.** Off the road, off the base, off rubble, clear of the build band — and every hex of it
##    revealed. That is what makes reserving its hexes free rather than a tax on the player: the ground it
##    takes was never offered. A later growth that brings a lane within the band DISSOLVES the composition
##    — its hexes go back to tiles and its reservation is released — which is the honest reading of a road
##    being driven through an old block.
##
##    The reveal rule is all-or-nothing on the FOOTPRINT, not per hex. A group is one object: drawn from
##    one anchor, so a group half in the fog would either hang its blocks over the unmapped slab or pop in
##    piecemeal. Requiring the whole footprint means the fog replaces the last slab hex with the finished
##    block, exactly as it replaces a slab with a tile — and it keeps the one invariant that matters:
##    every hex that is SUPPRESSED for a composition is also a hex that is RESERVED for it, because both
##    sides ask this same question.
class_name PatchLayout
extends RefCounted

const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")

## Hash channel for "does this hex want to anchor a composition at all".
const ANCHOR_SALT: int = 7101
## Hash channel for the total order that settles candidates competing for the same ground.
const ANCHOR_RANK_SALT: int = 7102


## The composition that owns [param hex], as `{ "anchor": Vector2i, "kit": PatchKitData }`, or `{}` when
## no composition covers it. A caller that gets an anchor back draws the whole composition; a caller
## that gets `{}` draws the hex normally.
static func placement_for(
	hex: Vector2i, dm: DistrictMap, grid: HexGrid = null, pgen: PathGenerator = null,
	reveal: RevealField = null
) -> Dictionary:
	if dm == null or dm.patches.is_empty():
		return {}
	var reach: int = dm.max_patch_reach()
	if reach <= 0:
		return {}
	var best_rank: int = 1 << 30
	var best: Dictionary = {}
	for anchor: Vector2i in _HexGrid.hex_disk(hex, reach):
		var kit: PatchKitData = dm.patch_anchor_at(anchor, grid, pgen, reveal)
		if kit == null or not _covers(anchor, kit, hex):
			continue
		# Nearest anchor wins, and the rank test keeps two of them from ever being this close; the
		# fallback exists so a hex can never be claimed twice even if data drifts.
		var rank: int = _HexGrid.hex_distance(anchor, hex)
		if rank < best_rank:
			best_rank = rank
			best = {"anchor": anchor, "kit": kit}
	return best


## Every hex a composition at [param anchor] stands over, sorted. This is exactly what gets reserved:
## the ground the block occupies is the ground the rules stop offering.
static func footprint(anchor: Vector2i, kit: PatchKitData) -> Array[Vector2i]:
	var seen: Dictionary = {anchor: true}
	for h: Vector2i in _HexGrid.hex_disk(anchor, kit.reach_hexes()):
		if _covers(anchor, kit, h):
			seen[h] = true
	var keys: Array = seen.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	var out: Array[Vector2i] = []
	for k: Variant in keys:
		out.append(k as Vector2i)
	return out


## True when [param hex] lies under one of the composition's blocks. A hex is covered when its centre
## is within half a block plus a hex step of any block's centre — a distance test in world units, so a
## silhouette that crosses hex edges is covered on every hex it actually touches.
static func _covers(anchor: Vector2i, kit: PatchKitData, hex: Vector2i) -> bool:
	if hex == anchor:
		return true
	var anchor_w: Vector3 = _HexMath.hex_to_world(anchor, 0.0)
	var hex_w: Vector3 = _HexMath.hex_to_world(hex, 0.0)
	var cover: float = kit.block_width * 0.5 + PatchKitData.HEX_STEP
	for offset: Vector3 in kit.block_offsets:
		var c: Vector3 = anchor_w + offset
		if Vector2(hex_w.x - c.x, hex_w.z - c.z).length() <= cover:
			return true
	return false


## The anchor test: the kit this hex anchors, or null. Public because `DistrictMap.patch_anchor_at`
## memoises it — every coverage query weighs every anchor near a hex, and every anchor weighs every
## candidate near itself.
static func compute_anchor_kit(
	hex: Vector2i, dm: DistrictMap, grid: HexGrid = null, pgen: PathGenerator = null,
	reveal: RevealField = null
) -> PatchKitData:
	var kits: Array = dm.patches.get(dm.district_id_at(hex), [])
	for kit: PatchKitData in kits:
		if BiomeData.hash_hex(dm.run_seed, hex, ANCHOR_SALT) % kit.spacing_hexes != 0:
			continue
		if not _footprint_is_clear(hex, kit, grid, pgen, reveal):
			continue
		if _outranks_neighbours(hex, kit, dm, grid, pgen, reveal):
			return kit
	return null


## Whether this hex WANTS a composition on its own account — the cheap half, split out so the rank test
## can run it on candidates without recursing, and memoised by the district map for the same reason.
static func compute_candidate(
	hex: Vector2i, dm: DistrictMap, grid: HexGrid = null, pgen: PathGenerator = null,
	reveal: RevealField = null
) -> bool:
	var kits: Array = dm.patches.get(dm.district_id_at(hex), [])
	for kit: PatchKitData in kits:
		if BiomeData.hash_hex(dm.run_seed, hex, ANCHOR_SALT) % kit.spacing_hexes != 0:
			continue
		if _footprint_is_clear(hex, kit, grid, pgen, reveal):
			return true
	return false


## Every hex of the composition must be ground the rules never offered: not rubble, not the road, not
## the base, and outside the build band. `is_in_build_zone` is distance <= the generator's own
## `build_zone_distance`, so "outside the zone" and `min_path_distance` agree exactly while the kit's
## margin is one past that distance — checked in `test_patch_layout`, so the two cannot drift silently.
static func _footprint_is_clear(
	anchor: Vector2i, kit: PatchKitData, grid: HexGrid, pgen: PathGenerator, reveal: RevealField
) -> bool:
	for h: Vector2i in footprint(anchor, kit):
		# UNMAPPED GROUND IS NOT GROUND YET. A composition is enumerated hex by hex as chunks build, so
		# without this a block stands in the fog with no slab under it — and the reserve, which is
		# derived from the REVEALED area, would not know it was there. See the class comment.
		if reveal != null and not reveal.is_revealed(h):
			return false
		if grid != null:
			if grid.is_blocked(h) or grid.is_path_hex(h) or grid.is_base_hex(h):
				return false
		if pgen != null and pgen.is_in_build_zone(h):
			return false
	return true


## True when no other wanting hex within conflict range outranks this one.
##
## The range has to be SYMMETRIC, and it has to be the sum of two reaches: two footprints are disjoint
## only when their anchors are further apart than the reaches add up to. Testing each candidate against
## its own kit's reach instead let a small kit sit inside a big kit's footprint with neither of them
## seeing the other — both won, and a hex drawn by one was reserved for the other (found by test_05 the
## day a second kit shipped). The other side's reach is taken as the widest shipped, which makes the sum
## a bound rather than an estimate: it can only ever make the field sparser, never overlapping.
static func _outranks_neighbours(
	hex: Vector2i, kit: PatchKitData, dm: DistrictMap, grid: HexGrid, pgen: PathGenerator,
	reveal: RevealField
) -> bool:
	var conflict: int = kit.reach_hexes() + maxi(dm.max_patch_reach(), kit.reach_hexes())
	for c: Vector2i in _HexGrid.hex_disk(hex, maxi(conflict, 1)):
		if c == hex:
			continue
		if not dm.patch_candidate_at(c, grid, pgen, reveal):
			continue
		if _outranks(dm.run_seed, c, hex):
			return false
	return true


## Total order over anchor candidates. Hashed rather than positional: ranking by coordinate turns
## "outranks" into a half-plane test and only the north-west corner of the map ever wins.
static func _outranks(run_seed: int, a: Vector2i, b: Vector2i) -> bool:
	var ra: int = BiomeData.hash_hex(run_seed, a, ANCHOR_RANK_SALT)
	var rb: int = BiomeData.hash_hex(run_seed, b, ANCHOR_RANK_SALT)
	if ra != rb:
		return ra < rb
	return a.y < b.y or (a.y == b.y and a.x < b.x)
