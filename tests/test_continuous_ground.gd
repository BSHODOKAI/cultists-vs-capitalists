## ContinuousGround guard (`ROADMAP.md` §17).
##
## The builder's one promise is that the surface is CONTINUOUS: two hexes sharing an edge must give the
## same blend at the positions they share, or the overhaul has only moved the seam from the geometry into
## the colour. That property is exact and cheap to assert — every vertex is sampled from one field — and
## the whole approach rests on it, so it is checked directly rather than judged from a capture.
extends Node

const _ContinuousGround = preload("res://scripts/world/continuous_ground.gd")
const _DistrictMap = preload("res://scripts/world/district_map.gd")
const _MapBalance = preload("res://scripts/world/map_balance_data.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _PathConstants = preload("res://scripts/path/path_constants.gd")

const RUN_SEED: int = 4242


func _map() -> DistrictMap:
	return _DistrictMap.from_library(RUN_SEED, _MapBalance.load_default())


## A boundary hex and a neighbour across it, taken from the real field rather than invented.
func _boundary_pair(dm: DistrictMap) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	for h: Vector2i in _HexGrid.hex_disk(Vector2i.ZERO, 26):
		if dm.is_core(h) or not dm.is_boundary(h):
			continue
		for n: Vector2i in _HexGrid.hex_neighbors(h):
			if dm.district_id_at(n) != dm.district_id_at(h):
				var pair: Array[Vector2i] = [h, n]
				return pair
	return none


## Two hexes across a real boundary agree EXACTLY at the two corners they share.
func test_01_the_surface_agrees_along_a_shared_edge() -> void:
	var dm: DistrictMap = _map()
	var pair: Array[Vector2i] = _boundary_pair(dm)
	assert(pair.size() == 2, "The sample found no district boundary to build across")
	var a: Vector2i = pair[0]
	var b: Vector2i = pair[1]
	var built: Dictionary = _ContinuousGround.build([
		{"hex": a, "cue": 1.0},
		{"hex": b, "cue": 1.0},
	], dm)
	var mesh: ArrayMesh = built["mesh"] as ArrayMesh
	assert(mesh != null, "The builder must produce a mesh for two hexes")
	assert(mesh.get_surface_count() == 1, "One surface, and so one material")
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	assert(verts.size() == 14, "seven vertices per hex (got %d)" % verts.size())
	assert(cols.size() == verts.size(), "every vertex carries a blend")
	for n: Vector3 in norms:
		# Not equality: an ArrayMesh stores normals packed, so UP comes back as UP within a byte rather
		# than to the last bit. What the surface needs is a normal that POINTS up, which is this.
		assert(n.dot(Vector3.UP) > 0.995, "the ground is flat: every normal points up (got %s)" % str(n))
	var shared: int = 0
	for i: int in range(1, 7):
		for j: int in range(8, 14):
			if verts[i].is_equal_approx(verts[j]):
				shared += 1
				assert(cols[i].is_equal_approx(cols[j]),
					"hexes %s and %s disagree at the corner they share: %s vs %s"
						% [str(a), str(b), str(cols[i]), str(cols[j])])
	assert(shared == 2, "Two adjacent hexes share exactly two corners (got %d)" % shared)


## Whatever mix a vertex carries, it is a partition of unity — the shares are a blend, not a brightness.
func test_02_every_vertex_is_a_partition_of_unity() -> void:
	var dm: DistrictMap = _map()
	var hexes: Array[Vector2i] = _HexGrid.hex_disk(Vector2i.ZERO, 4)
	var entries: Array = []
	for h: Vector2i in hexes:
		entries.append({"hex": h, "cue": 1.0})
	var built: Dictionary = _ContinuousGround.build(entries, dm)
	var mesh: ArrayMesh = built["mesh"] as ArrayMesh
	assert(mesh != null, "The builder must produce a mesh")
	var arrays: Array = mesh.surface_get_arrays(0)
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	assert(cols.size() == hexes.size() * 7, "seven vertices per hex")
	for c: Color in cols:
		var total: float = c.r + c.g + c.b
		assert(absf(total - 1.0) <= 0.01,
			"the weights must sum to 1 (got %.3f from %s)" % [total, str(c)])
		assert(c.a >= 0.0 and c.a <= 1.0, "the build cue is a 0..1 factor (got %.3f)" % c.a)
	assert((built["districts"] as Array).size() <= _ContinuousGround.MAX_DISTRICTS,
		"a chunk's ground names three districts at most")


## A district the chunk does NOT name is redistributed over the ones it does, in proportion — never
## handed to whichever share happens to be largest, which is a rule that flips on a rounding error at a
## Voronoi vertex (measured: a full swap of the shares at the corner two hexes share).
func test_03_a_foreign_district_is_redistributed_proportionally() -> void:
	var districts: Array[String] = ["cooling_basin", "urban_center"]
	var inside: Dictionary = {
		"a": "cooling_basin", "b": "urban_center", "c": "",
		"wa": 0.25, "wb": 0.75, "wc": 0.0,
	}
	var w: Vector3 = _ContinuousGround.fold_weights(inside, districts)
	assert(is_equal_approx(w.x, 0.25) and is_equal_approx(w.y, 0.75),
		"a reading the chunk can name outright is passed through (got %s)" % str(w))
	var mixed: Dictionary = {
		"a": "cooling_basin", "b": "greenbelt", "c": "urban_center",
		"wa": 0.3, "wb": 0.2, "wc": 0.5,
	}
	var f: Vector3 = _ContinuousGround.fold_weights(mixed, districts)
	assert(is_equal_approx(f.x + f.y + f.z, 1.0),
		"the redistributed shares must still sum to 1 (got %s)" % str(f))
	# 0.3 / (0.3 + 0.5) and 0.5 / (0.3 + 0.5): the greenbelt's fifth is shared out in proportion, so the
	# two districts keep their relationship to each other.
	assert(is_equal_approx(f.x, 0.375), "the first district keeps its share of the named total (got %s)" % str(f))
	assert(is_equal_approx(f.y, 0.625), "and so does the second")


## The chunk names the districts carrying the most of it, in an order that does not move with insertion.
func test_04_the_chunk_names_its_districts_in_a_stable_order() -> void:
	var dm: DistrictMap = _map()
	var hexes: Array[Vector2i] = []
	for h: Vector2i in _HexGrid.hex_disk(Vector2i(20, -8), 6):
		hexes.append(h)
	var first: Array[String] = _ContinuousGround.chunk_districts(hexes, dm)
	assert(first.size() >= 1 and first.size() <= _ContinuousGround.MAX_DISTRICTS,
		"a chunk names one to three districts (got %d)" % first.size())
	var sorted_copy: Array[String] = first.duplicate()
	sorted_copy.sort()
	assert(first == sorted_copy, "the order must be stable, not insertion order")
	var again: Array[String] = _ContinuousGround.chunk_districts(hexes, dm)
	assert(first == again, "the same hexes must name the same districts")


## The build cue is a RIBBON around the lane, not a per-hex flag: full over the build band, half on the
## line half a hex outside it, gone a hex beyond — and monotone between, which is what keeps the cue from
## redrawing the grid the surface removed. The band's end is the RULE's own distance, so the line and the
## build zone cannot drift apart.
func test_05_the_build_cue_is_a_ribbon_around_the_lane() -> void:
	var band: float = float(_PathConstants.BUILD_ZONE_DISTANCE)
	var outer: float = band + _ContinuousGround.CUE_OUTER_REACH
	var lane := PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(2, 0)])
	assert(is_equal_approx(_ContinuousGround.cue_at(Vector2.ZERO, lane), 1.0),
		"over the lane itself the cue is full")
	assert(is_equal_approx(_ContinuousGround.cue_at(Vector2(1.5, 1.5), lane), 1.0),
		"inside the band the cue is full (d is %.2f)" % [(absf(0.5) + absf(1.5) + absf(2.0)) * 0.5])
	var line: float = band + 0.5
	assert(is_equal_approx(_ContinuousGround.cue_at(Vector2(1.0, line), lane), 0.5),
		"half a hex past the band the cue is exactly 0.5 — the line the shader draws")
	assert(is_equal_approx(_ContinuousGround.cue_at(Vector2(1.0, outer), lane), 0.0),
		"a hex out from the band the ribbon ends")
	assert(_ContinuousGround.cue_at(Vector2(1.0, 12.0), lane) == 0.0, "far ground carries no cue")
	var last: float = 2.0
	for i: int in range(25):
		var d: float = band + float(i) * 0.05
		var c: float = _ContinuousGround.cue_at(Vector2(1.0, d), lane)
		assert(c <= last + 0.0001,
			"the fade must never brighten outward (d=%.2f: %.4f after %.4f)" % [d, c, last])
		last = c


## And the MESH carries it: a hex on the fade answers per vertex from the ribbon — the values vary across
## one hex's own fan — while a hex outside the ribbon is zero everywhere. That is exactly the property a
## per-hex flag cannot have, so it is the one worth guarding.
func test_06_the_mesh_carries_the_ribbon_per_vertex() -> void:
	var dm: DistrictMap = _map()
	var lane := PackedVector2Array([Vector2.ZERO])
	var entries: Array = [
		{"hex": Vector2i(0, 2), "cue": 0.0},
		{"hex": Vector2i(0, 3), "cue": 0.0},
	]
	var built: Dictionary = _ContinuousGround.build(entries, dm, lane)
	var mesh: ArrayMesh = built["mesh"] as ArrayMesh
	assert(mesh != null, "The builder must produce a mesh")
	var cols: PackedColorArray = (mesh.surface_get_arrays(0) as Array)[Mesh.ARRAY_COLOR]
	assert(cols.size() == 14, "seven vertices per hex")
	# Hex (0, 2)'s centre sits exactly on the band's edge — cue 1. Hex (0, 3)'s centre is a hex further
	# out — cue 0 — but its near corner is inside the fade, so its own fan carries a mid value.
	assert(is_equal_approx(cols[0].a, 1.0), "the band's edge hex is fully cued at its centre (got %.3f)" % cols[0].a)
	assert(is_equal_approx(cols[7].a, 0.0), "the hex past the ribbon is not cued at its centre (got %.3f)" % cols[7].a)
	var varied: bool = false
	var mid: bool = false
	for i: int in range(8, 14):
		if not is_equal_approx(cols[i].a, cols[7].a):
			varied = true
		if cols[i].a > 0.02 and cols[i].a < 0.98:
			mid = true
	assert(varied, "the ribbon varies ACROSS one hex's fan — the cue is not a per-hex flag")
	assert(mid, "the fade itself must be on the mesh (a vertex strictly between full and none)")
