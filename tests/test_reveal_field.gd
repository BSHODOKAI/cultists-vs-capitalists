## RevealField guard.
##
## Revealed ground is what stands between the player and a district changing "out of nowhere": the
## mapped edge moves with the road, so a transition has ground to happen on. Three properties carry
## that, and each is asserted here:
##
##   * **Monotone** — `refresh()` only ever ADDS. A reveal that could shrink would flicker as the
##     camera moved and as previews were re-selected, which is the failure it exists to prevent.
##   * **The build zone is always mapped** — the player must never be asked to build on ground that
##     does not exist yet. This is an invariant, not a preference, so it is checked directly against
##     `PathConstants.BUILD_ZONE_DISTANCE`.
##   * **Derived, not stored** — the same road always yields the same map, so a replay shows the same
##     ground and nothing here can drift from the path.
extends Node

const _RevealField = preload("res://scripts/world/reveal_field.gd")
const _MapBalance = preload("res://scripts/world/map_balance_data.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _C = preload("res://scripts/path/path_constants.gd")


func _field() -> RevealField:
	return _RevealField.new(_MapBalance.load_default())


## A short lane to reveal around, plus a rule-6 ghost route.
func _lane(len: int = 12) -> Array:
	var out: Array = []
	for i in range(len):
		out.append(Vector2i(i, 0))
	return out


func test_01_nothing_is_revealed_until_refreshed() -> void:
	var f: RevealField = _field()
	assert(f.revealed_count() == 0, "A fresh field must map nothing")
	assert(not f.is_revealed(Vector2i.ZERO), "A fresh field must not report ground as mapped")
	assert(f.bounds().is_empty(), "A fresh field has no bounds")
	assert(f.bounds_with_slack().is_empty(), "A fresh field has no bounds, with or without slack")


## The load-bearing property: growth can only add to the map.
func test_02_reveal_is_monotone() -> void:
	var f: RevealField = _field()
	var lane: Array = _lane()
	f.refresh(lane)
	var count_a: int = f.revealed_count()
	var snapshot: Array = []
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 16):
		if f.is_revealed(h):
			snapshot.append(h)
	assert(count_a > 0, "Revealing a 12-hex lane must map ground")

	# Extend the road, then re-refresh with a plain superset.
	var longer: Array = lane.duplicate()
	longer.append(Vector2i(12, 0))
	longer.append(Vector2i(13, 0))
	f.refresh(longer)
	assert(f.revealed_count() >= count_a,
		"Revealing more ground must never unmap any: %d -> %d" % [count_a, f.revealed_count()])
	for h: Vector2i in snapshot:
		assert(f.is_revealed(h), "Hex %s was mapped and then lost" % str(h))

	# A SHRINKING set (a preview abandoned for a fork) must not take ground away either.
	f.refresh(lane)
	assert(f.revealed_count() >= count_a + 1, "An abandoned preview must not unmap ground it had surveyed")


## The invariant that keeps building legal: everything within the build zone of the road is mapped.
func test_03_the_build_zone_is_always_mapped() -> void:
	var bal: MapBalanceData = _MapBalance.load_default()
	var zone: int = _C.BUILD_ZONE_DISTANCE
	assert(bal.reveal_radius >= zone,
		"reveal_radius %d is below the build zone (%d): the player could be asked to build on unmapped ground"
			% [bal.reveal_radius, zone])
	var f: RevealField = _field()
	var lane: Array = _lane()
	f.refresh(lane)
	for h: Vector2i in lane:
		for off: Vector2i in _HexGrid.get_disk_2_offsets():
			var target: Vector2i = h + off
			assert(f.is_revealed(target),
				"Hex %s is in the build zone of lane hex %s but is not mapped" % [str(target), str(h)])


## A preview maps LESS than committed ground: the survey is a look at the next stretch, not the whole
## district two waves early.
func test_04_a_preview_maps_a_smaller_patch_than_a_committed_lane() -> void:
	var bal: MapBalanceData = _MapBalance.load_default()
	var f: RevealField = _field()
	var ghost: Array = [Vector2i(40, 0)]
	f.refresh([], ghost)
	assert(f.is_revealed(Vector2i(40, 0)), "The previewed hex itself must be mapped")
	assert(f.is_revealed(Vector2i(40 + bal.preview_reveal_radius, 0)),
		"The preview's own radius must be mapped")
	assert(not f.is_revealed(Vector2i(40 + bal.preview_reveal_radius + 1, 0)),
		"Ground beyond the preview radius must stay unmapped")


## The revision counter is how a view decides to rebuild, so it must move exactly when membership grows.
func test_05_revision_moves_only_when_membership_grows() -> void:
	var f: RevealField = _field()
	var lane: Array = _lane()
	var added: int = f.refresh(lane)
	var rev: int = f.revision()
	assert(added > 0 and rev > 0, "The first refresh must add ground and bump the revision")
	assert(f.refresh(lane) == 0, "Re-refreshing the same road must add nothing")
	assert(f.revision() == rev, "Re-refreshing the same road must not bump the revision")
	var longer: Array = lane.duplicate()
	longer.append(Vector2i(12, 0))
	assert(f.refresh(longer) > 0, "Extending the road must add ground")
	assert(f.revision() == rev + 1, "Adding ground must bump the revision exactly once")


## Bounds cover exactly what is mapped, and the slack lets the camera look past the mapped edge.
func test_06_bounds_cover_the_mapped_ground_and_carry_slack() -> void:
	var bal: MapBalanceData = _MapBalance.load_default()
	var f: RevealField = _field()
	var lane: Array = _lane()
	f.refresh(lane)
	var b: Dictionary = f.bounds()
	assert(not b.is_empty(), "Bounds must exist once ground is mapped")
	# Every mapped hex lies inside the reported bounds.
	for q: int in range(-30, 31):
		for r: int in range(-30, 31):
			var h := Vector2i(q, r)
			if not f.is_revealed(h):
				continue
			assert(q >= int(b["min_q"]) and q <= int(b["max_q"]) and r >= int(b["min_r"]) and r <= int(b["max_r"]),
				"Mapped hex %s lies outside the reported bounds %s" % [str(h), str(b)])
	var s: Dictionary = f.bounds_with_slack()
	assert(int(s["min_q"]) == int(b["min_q"]) - bal.reveal_bound_slack,
		"Slack must expand the mapped bounds outward")
	assert(int(s["max_q"]) == int(b["max_q"]) + bal.reveal_bound_slack,
		"Slack must expand the mapped bounds outward")


## Derived, not stored: the same road yields the same map, every time.
func test_07_the_map_is_a_pure_function_of_the_road() -> void:
	var a: RevealField = _field()
	var b: RevealField = _field()
	var lane: Array = _lane()
	var ghost: Array = [Vector2i(20, 3), Vector2i(21, 3)]
	a.refresh(lane, ghost)
	b.refresh(lane, ghost)
	assert(a.revealed_count() == b.revealed_count(),
		"Same road, different mapped count: %d vs %d" % [a.revealed_count(), b.revealed_count()])
	assert(a.bounds() == b.bounds(), "Same road, different bounds: %s vs %s" % [str(a.bounds()), str(b.bounds())])
	for q: int in range(-8, 26):
		for r: int in range(-8, 9):
			var h := Vector2i(q, r)
			assert(a.is_revealed(h) == b.is_revealed(h),
				"Hex %s mapped differently between two identical fields" % str(h))
