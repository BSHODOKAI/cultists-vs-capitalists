extends RefCounted

## Measures which way the Sanctum model's GATE faces, in Godot XZ degrees, and prints the profile it
## read it from. Run it with execute_script:
##
##     var m = load("res://graphics_generation/sanctum/sources/measure_gate.gd").new()
##     m.run()
##
## WHY THIS EXISTS. `PathView.SANCTUM_GATE_MODEL_DEG` is what lines the gate up with the road, and
## the alignment test reads that constant -- so the test cannot tell a correct measurement from a
## stale one. The Blender compound before this carried `GATE_ANG` in its build script and the test
## parsed it, which made a moved gate fail loudly. An image-to-3D model has no such declaration: the
## gate is wherever the generator put it. This tool is the replacement for that missing declaration --
## a measurement anyone can re-run, instead of an eyeball nobody can audit.
##
## HOW IT READS IT. A walled court is a ring, so in a band of heights that only the WALL occupies, the
## furthest vertex in each azimuth slice sits at roughly the same radius all the way round. An opening
## is a shear in that ring: the slices covering the gate have no wall to reach out with, so their
## furthest geometry is much closer in. The gate is the middle of the LONGEST run of shallow slices.
##
## Longest, not deepest, and that distinction is the trap. This model has a second gap where the ring
## is very nearly absent (radius ~0.05 against a median of 0.465) over a single 15-degree stretch --
## an internal void, a stairwell or a roof gap, not an entrance. Ranking by depth picks that. The
## ENTRANCE is the wide shallow run, which is what a generator told to put "one open gateway at the
## front" actually produces: a broad low rampart between two piers, with an apron of open platform in
## front of it, rather than a doorway-shaped hole. A deep narrow run is a void; a shallow wide one is
## a front.
##
## The band matters, and 0.30-0.50 of the model's height is the one that works here: it is above the
## paving and the courtyard's low props and below the lean-to roofs, which sit high enough to fill
## slices the wall would otherwise leave empty. A previous model that needs a different band is
## exactly what the printed profile is for -- read it, do not just take the number.

## The model to measure. Keep it the same path PathView ships, so the tool cannot measure a retired
## take and bless the wrong angle.
##
## NOTE (Rebuild 3): the Sanctum is now a single-hex TOWER, and this tool's "gap in the kerb" band
## does not suit it -- a tower's entrance is a lit lobby doorway, not a break in a low kerb. The
## bearing for the tower was read off the capture harness's ANGLE SWEEP instead (the sigil-and-doorway
## front is the face at `angle_090`, model azimuth 180). This tool is kept pointed at the shipped GLB
## for reference, but do not trust its "FRONT" on a tower.
const GLB_PATH := "res://assets/generated/models/sanctum_skyscraper_v2.glb"

## Slice width in degrees. 5 is fine enough to place a gate to within a couple of degrees on a six-hex
## model and coarse enough that one stray vertex cannot invent an opening.
const BUCKET_DEG := 5.0

## Height band as a fraction of the model's total height, and the depth under which a slice counts as
## "no wall here".
const BAND_LO := 0.30
const BAND_HI := 0.50
const SHALLOW_FRACTION := 0.80
const SHALLOW_STATE_HINT := "SHALLOW_FRACTION is against the MEDIAN slice radius: an opening has to be a clear shear, not a wobble."


func run() -> void:
	var packed: PackedScene = load(GLB_PATH) as PackedScene
	assert(packed != null, "cannot load %s -- is it imported?" % GLB_PATH)
	var root: Node3D = packed.instantiate() as Node3D
	var meshes: Array[MeshInstance3D] = []
	_collect(root, meshes)

	var verts: Array[Vector3] = []
	var top := 0.0
	for m: MeshInstance3D in meshes:
		var xf: Transform3D = _chain(m)
		for v: Vector3 in m.mesh.get_faces():
			var g: Vector3 = xf * v
			verts.append(g)
			top = maxf(top, g.y)
	assert(verts.size() > 0, "no vertices read from %s" % GLB_PATH)

	var lo: float = BAND_LO * top
	var hi: float = BAND_HI * top
	var n: int = int(360.0 / BUCKET_DEG)
	var radius: Array[float] = []
	radius.resize(n)
	radius.fill(0.0)
	for g: Vector3 in verts:
		if g.y < lo or g.y > hi:
			continue
		var slice: int = mini(int(fposmod(rad_to_deg(atan2(g.z, g.x)) + 180.0, 360.0) / BUCKET_DEG), n - 1)
		radius[slice] = maxf(radius[slice], sqrt(g.x * g.x + g.z * g.z))

	var sorted: Array[float] = radius.duplicate()
	sorted.sort()
	var median: float = sorted[n / 2]
	var shallow: Array[bool] = []
	shallow.resize(n)
	for i in range(n):
		shallow[i] = radius[i] < median * SHALLOW_FRACTION

	print("model: %s" % GLB_PATH)
	print("  %d vertices, height %.4f, band %.3f..%.3f, median slice radius %.3f"
		% [verts.size(), top, lo, hi, median])
	print("  profile (weakest slice first):")
	var order: Array[int] = []
	order.resize(n)
	for i in range(n):
		order[i] = i
	order.sort_custom(func(a: int, b: int) -> bool: return radius[a] < radius[b])
	for k in range(8):
		print("    %5.0f deg  r=%.3f%s" % [order[k] * BUCKET_DEG, radius[order[k]],
			"   <- no wall" if shallow[order[k]] else ""])

	var best_start: int = -1
	var best_len: int = 0
	var run_start: int = -1
	var run_len: int = 0
	for i in range(2 * n):
		if shallow[i % n]:
			if run_len == 0:
				run_start = i
			run_len += 1
			if run_len > best_len and run_len <= n:
				best_len = run_len
				best_start = run_start
		else:
			run_len = 0
	if best_start < 0:
		print("  NO opening found: no run of shallow slices. The band is probably wrong for this model")
		print("  -- check the profile above rather than trusting this result. %s" % SHALLOW_STATE_HINT)
		return
	var centre: float = fposmod((float(best_start) + float(best_len) / 2.0 - 0.5) * BUCKET_DEG, 360.0)
	print("  FRONT: %d shallow slices running %.0f..%.0f deg, centre %.1f deg, width %.0f deg"
		% [best_len, fposmod(float(best_start) * BUCKET_DEG, 360.0),
			fposmod(float(best_start + best_len - 1) * BUCKET_DEG, 360.0), centre,
			float(best_len) * BUCKET_DEG])
	print("  ...and this tool CANNOT say where the DOORWAY inside that front is. It locates the front,")
	print("  which is a broad low rampart with an apron in front of it -- not the gate.")
	print("  On this asset the doorway sits at the front's TRAILING edge, at 120 deg. Setting")
	print("  SANCTUM_GATE_MODEL_DEG to the arc's centre (%.0f) aims the road at the rampart BESIDE the" % centre)
	print("  arch, which the player reported as: \"ensure the gate lines up with the opening of the")
	print("  road, otherwise it looks off\". The doorway is not separable by radius: within this front")
	print("  the whole wall is recessed, and the arch's own geometry is inside that recess, so every")
	print("  band looks the same across the arc.")
	print("  So: run this for the FRONT, then confirm the doorway from the harness's `*_ingame_*`")
	print("  capture at the CURRENT mount and the road's own azimuth. They should read as meeting.")
	print("  That visual check is the measurement; this profile is the context around it.")


func _chain(n: Node3D) -> Transform3D:
	# Walked by hand rather than with global_transform: the model is instantiated and never added to
	# the tree, so a global transform would silently come back as the identity.
	var t: Transform3D = n.transform
	var cur: Node = n.get_parent()
	while cur != null and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect(c, out)
