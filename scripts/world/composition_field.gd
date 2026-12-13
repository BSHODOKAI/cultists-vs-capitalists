## CompositionField
##
## Resolves a CROSSING (`CompositionData`) one hex at a time, as a pure function of
## `(run_seed, hex, district field)` — the same contract the district field itself keeps, and for the
## same reason: terrain chunks are built lazily, in whatever order the camera wanders, so a crossing
## that depended on which chunk was built first would change shape under a pan, and would differ between
## live play and a replay.
##
## The corridor is enumerated from ONE end — the pair's first district in sorted order — so the two
## sides of a boundary agree about where the crossing is without either of them looking at the other's
## chunk. The piece a hex wears is then always its OWN district's, which is the whole point: the city's
## drain stands on the city's last hex, its mouth turned across the boundary, and one hex later the
## basin's canal is running into the pan.
##
## Anchors are ranked rather than spaced on a stride: a boundary hex qualifies by hash, and of every
## qualifying hex close enough to fight over the same ground, only the top-ranked one wins. That keeps
## crossings from overlapping (two corridors half a hex apart read as a smear, not a crossing) while
## still producing a density the data can dial.
class_name CompositionField
extends RefCounted

const _HexGrid = preload("res://scripts/path/hex_grid.gd")

## Hash channel for "does this boundary hex want a crossing at all".
const ANCHOR_SALT: int = 6101
## Hash channel for the total order that settles candidates competing for the same ground.
const ANCHOR_RANK_SALT: int = 6102
## Returned by the slot search when the hex is not on a corridor.
const NO_SLOT: int = -9999


## The widest reach any composition in [param compositions] has. Used to size the candidate search and
## the band a hex must be inside to be allowed a corridor at all.
static func max_reach(compositions: Dictionary) -> int:
	var out: int = 0
	for key: Variant in compositions.keys():
		var c: CompositionData = compositions[key] as CompositionData
		if c != null:
			out = maxi(out, c.reach_hexes())
	return out


## The archetype a crossing puts on [param hex], or "" when no crossing runs through it.
##
## Called per hex while a chunk is built, so it is gated hard: no compositions, or ground too far from a
## boundary to hold one, costs a lookup or two and stops. `DistrictMap.composition_archetype_at` memoises
## the rest.
static func archetype_at(hex: Vector2i, dm: DistrictMap, grid: HexGrid = null) -> String:
	return String(_resolve(hex, dm, grid).get("archetype", ""))


## The axis of the corridor that owns [param hex], or [constant Vector2i.ZERO] when none does.
##
## One corridor, one axis, for every hex of it. A piece that took its bearing from its OWN nearest
## boundary edge could take a different one from the piece beside it, and then the canal and the gate it
## leads to face different ways — which is exactly what a crossing must not do.
static func axis_at(hex: Vector2i, dm: DistrictMap, grid: HexGrid = null) -> Vector2i:
	return _resolve(hex, dm, grid).get("axis", Vector2i.ZERO) as Vector2i


## The corridor that owns [param hex], as `{ "archetype": String, "axis": Vector2i }`, or `{}`.
##
## Called per hex while a chunk is built, so it is gated hard: no compositions, or ground too far from a
## boundary to hold one, costs a lookup or two and stops. `DistrictMap` memoises the rest.
static func _resolve(hex: Vector2i, dm: DistrictMap, grid: HexGrid = null) -> Dictionary:
	if dm == null or dm.compositions.is_empty() or dm.pool.is_empty():
		return {}
	var reach: int = max_reach(dm.compositions)
	if not dm.is_within_band(hex, dm.balance.seam_band_hexes + reach):
		return {}
	var best: String = ""
	var best_axis: Vector2i = Vector2i.ZERO
	var best_rank: int = 1 << 30
	for anchor: Vector2i in _HexGrid.hex_disk(hex, reach):
		var axis: Vector2i = dm.crossing_anchor_axis(anchor, grid)
		if axis == Vector2i.ZERO:
			continue
		var comp: CompositionData = _composition_for(anchor, axis, dm)
		if comp == null:
			continue
		var k: int = _slot_on(anchor, axis, hex, comp)
		if k == NO_SLOT:
			continue
		# Closest to the middle of a corridor wins. Two crossings cannot overlap after the rank test
		# below, but a hex can still be asked about by a corridor it merely NEARS.
		var rank: int = absi(k)
		if rank < best_rank:
			best_rank = rank
			if k == -1 and not comp.gate_archetype.is_empty():
				# The GATE stands one hex inside the run, never on the boundary hex: the hex meeting the
				# other district keeps the run piece, which is what makes the corridor reach across.
				# Without it a run of 2 lays one model twice in a row.
				best = comp.gate_archetype
			else:
				best = comp.second_archetype if k > 0 else comp.first_archetype
			best_axis = axis
	if best.is_empty():
		return {}
	return {"archetype": best, "axis": best_axis}


## The axis a crossing runs along when [param hex] is its anchor — the direction across the boundary,
## pointing into the second district — or [constant Vector2i.ZERO] when [param hex] anchors nothing.
##
## Public because `DistrictMap` memoises it (`crossing_anchor_axis`): the rank test below weighs every
## candidate near a hex, and every query weighs every anchor near itself, so the same hex is decided
## many times over.
static func compute_anchor_axis(hex: Vector2i, dm: DistrictMap, grid: HexGrid = null) -> Vector2i:
	var dir: Vector2i = compute_candidate_axis(hex, dm, grid)
	if dir == Vector2i.ZERO:
		return Vector2i.ZERO
	var comp: CompositionData = _composition_for(hex, dir, dm)
	if comp == null:
		return Vector2i.ZERO
	# One end enumerates: the pair's FIRST district. The other side is reached as a slot, never as an
	# anchor, so the corridor is the same line of hexes seen from either side.
	if dm.district_id_at(hex) != comp.first_id():
		return Vector2i.ZERO
	if not _outranks_neighbours(hex, dm, comp, grid):
		return Vector2i.ZERO
	if _near_junction(hex, dir, dm, comp):
		return Vector2i.ZERO
	return dir


## The composition declared for the pair of districts the edge at [param hex] separates, or null.
## The pair is read from the hex and the neighbour ACROSS the boundary, which is the direction both
## ends already had to agree on for the seam props to line up (`seam_installation_direction`).
static func _composition_for(hex: Vector2i, dir: Vector2i, dm: DistrictMap) -> CompositionData:
	var key: String = CompositionData.pair_key(dm.district_id_at(hex), dm.district_id_at(hex + dir))
	return dm.compositions.get(key) as CompositionData


## The compositional half of the anchor test: this hex wants a crossing, on its own account. Split out
## because the rank test below has to run it on candidates WITHOUT recursing into the rank test — and
## memoised by `DistrictMap.crossing_candidate_axis`, because the rank scan asks about 37 hexes for
## every candidate and the answer is the same every time.
static func compute_candidate_axis(hex: Vector2i, dm: DistrictMap, grid: HexGrid = null) -> Vector2i:
	var dir: Vector2i = dm.seam_installation_direction(hex)
	if dir == Vector2i.ZERO:
		return Vector2i.ZERO
	var comp: CompositionData = _composition_for(hex, dir, dm)
	if comp == null:
		return Vector2i.ZERO
	if BiomeData.hash_hex(dm.run_seed, hex, ANCHOR_SALT) % comp.spacing_hexes != 0:
		return Vector2i.ZERO
	if not _corridor_is_clear(hex, dir, dm, comp, grid):
		return Vector2i.ZERO
	return dir


## True when a crossing could actually STAND on every hex of this corridor.
##
## Measured, not assumed: on the harness's seed all three hexes of the first crossing were BLOCKED
## ground, so the whole crossing existed in the field and drew nothing — a transition invisible behind
## rubble. A crossing is infrastructure, and infrastructure routes around what is already there, so the
## anchor test now requires the whole line to be clear: no rubble, no road, no base, and no hex of a
## third district (which also means a piece can never stand on ground its own district does not own).
##
## Terrain is a pure function of the seed (`HexGrid.terrain_is_blocked`), so consulting it keeps this
## field's contract — pure in `(run_seed, hex)` — intact. The ONE thing that can change a blocked hex
## is CONDEMNATION, which clears rubble on a hex the path is about to run through: that hex becomes a
## PATH hex, which this test excludes too, so a stale answer can never place a piece the rules refuse.
static func _corridor_is_clear(
	anchor: Vector2i, dir: Vector2i, dm: DistrictMap, comp: CompositionData, grid: HexGrid
) -> bool:
	for k: int in range(-(comp.first_hexes - 1), comp.second_hexes + 1):
		var h: Vector2i = anchor + dir * k
		if dm.district_id_at(h) != (comp.second_id() if k > 0 else comp.first_id()):
			return false
		if grid == null:
			continue
		if grid.is_blocked(h) or grid.is_path_hex(h) or grid.is_base_hex(h):
			return false
	return true


## True when no other wanting hex within conflict range outranks [param hex]. Both members of a
## contested stretch of boundary compute this identically — the scan is a function of the
## neighbourhood, not of who is asking, and the order is total — so exactly one anchor survives and no
## chunk order can change which.
##
## The range is TWO corridors plus a gap, not one corridor: two anchors `reach + 1` apart have corridors
## that MEET (measured: anchors at (17,1) and (17,3) on seed 1, whose corridors shared a hex), and
## anchors a gap apart still read as one long feature rather than two places. Scanning only the
## immediate neighbourhood let both survive.
static func _outranks_neighbours(
	hex: Vector2i, dm: DistrictMap, comp: CompositionData, grid: HexGrid = null
) -> bool:
	var conflict: int = maxi(2 * comp.reach_hexes() + 1, 1)
	for c: Vector2i in _HexGrid.hex_disk(hex, conflict):
		if c == hex:
			continue
		if dm.crossing_candidate_axis(c, grid) == Vector2i.ZERO:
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


## True when the corridor at [param hex] runs close enough to a place where three districts meet that
## the third district would be visible beside it. A two-district crossing there would read as a
## transition that ignores its neighbour. (A triple point wants its own composition: one that resolves
## all three districts' pieces against the same junction. Not built yet — this is where it will go.)
static func _near_junction(hex: Vector2i, dir: Vector2i, dm: DistrictMap, comp: CompositionData) -> bool:
	var margin: int = comp.junction_margin_hexes
	if margin <= 0:
		return false
	for k: int in range(-(comp.first_hexes - 1), comp.second_hexes + 1):
		var c: Vector2i = hex + dir * k
		if _distinct_districts_within(c, dm, margin) >= 3:
			return true
	return false


## How many different districts are visible around [param hex], itself included, out to
## [param margin] hexes.
static func _distinct_districts_within(hex: Vector2i, dm: DistrictMap, margin: int) -> int:
	var seen: Dictionary = {}
	for c: Vector2i in _HexGrid.hex_disk(hex, maxi(0, margin)):
		seen[dm.district_id_at(c)] = true
	return seen.size()


## Where [param hex] sits on the corridor anchored at [param anchor], or [constant NO_SLOT].
##
## Signed: 0 is the anchor (the boundary hex, always a first-district hex), negative is further into the
## first district, positive crosses into the second. Off-axis hexes are not on the corridor at all —
## the crossing is a line, not a disc.
static func _slot_on(anchor: Vector2i, axis: Vector2i, hex: Vector2i, comp: CompositionData) -> int:
	if hex == anchor:
		return 0
	for j: int in range(1, comp.second_hexes + 1):
		if anchor + axis * j == hex:
			return j
	for j: int in range(1, comp.first_hexes):
		if anchor - axis * j == hex:
			return -j
	return NO_SLOT
