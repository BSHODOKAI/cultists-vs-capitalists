## SanctumModel
##
## Normalizes the AI-authored (image-to-3D) Cult Sanctum onto the **exact 7-hex footprint** it has to
## cover, and squashes it into the base's height budget.
##
## WHY THIS EXISTS. The image-to-3D estimator rebuilds an organic silhouette from a single 3/4
## painting: it does **not** preserve a plan. Measured on two takes (2026), the generated compound's
## outline swings **1.91x** and **1.96x** between its shortest and longest radial reach, against
## **1.14x** for the 7-hex union it must fill. No single scale reconciles the two: matched at the
## union's longest reach the compound leaves a ~1 world-unit crescent of its own plot bare, and filled
## to its shortest reach it overhangs a full unit onto the neighbouring hexes — and the base hexes are
## where enemies arrive, so overhang is not cosmetic.
##
## So the plan is **imposed, not measured**: every vertex moves radially until the outline IS the
## union's own profile,
##
##     r' = r * union_r(theta) / model_r(theta)
##
## Azimuths are preserved, and that is the point — the gate stays where the generator put it, so
## `PathView.SANCTUM_GATE_MODEL_DEG` and the mount derived from it still align the road. The interior
## stretches by at most about +-30% (measured warp factor 3.93..7.45 about a mean of 5.56); on a
## tarpaulin-and-scaffold compound that reads as hand-built shelter, not as a warped model.
##
## This is [AuthoredTileModels]' "normalized into the hex budget at load time" taken one step
## further: not merely scaled to fit, but **re-proportioned onto the footprint it has to cover**.
##
## The normalization is baked into the vertices and the result hung under the model root as a single
## [MeshInstance3D] named [code]SanctumFootprint[/code], so the mount's rotation on the root stays a
## plain transform and nothing else has to know the geometry moved.
class_name SanctumModel
extends RefCounted

const _HexMath = preload("res://scripts/core/hex_math.gd")

## The footprint is the union of the base hex and its SIX neighbours — a disk of this radius in axial
## steps. Read from [HexMath], never re-derived: the base is 7 hexes because [code]PathGenerator[/code]
## commits 7 hexes, and a second opinion here is exactly how a base ends up one hex short of its plot.
const FOOTPRINT_RADIUS := 1

## The compound is pulled in a hair from the union's own outline so it clearly stands INSIDE its plot
## rather than straddling the seam with a neighbour.
const FOOTPRINT_FILL := 0.97

## World height the compound is squashed to. `HexMath.TOWER_MAX_HEIGHT` is 1.5 and binds here because
## the model's own canopy is proportionally ~1.5x taller than the concept's; at the footprint's true
## scale it lands at 2.13 without this. A tarpaulin flattens gracefully, a HUD does not.
const TARGET_HEIGHT := 1.45

## Radial resolution of both profiles. 1 degree is far finer than the warp needs and cheap enough that
## the whole pass over ~120k vertices stays well under a frame.
const PROFILE_BUCKETS := 360

## The bottom slice of the model, by height, whose XZ bounds are taken as the plan's centre. The
## platform's skirt is down there; nothing else is, so it cannot be dragged off-centre by a canopy.
const GROUND_BAND := 0.12

static var _union_profile: PackedFloat32Array = PackedFloat32Array()


## The distance from the base hex's CENTRE to the 7-hex union's outline at each azimuth, in world
## units, as a [constant PROFILE_BUCKETS]-entry table. Computed from [HexMath]'s own corners, so it
## changes the day the hex size does.
##
## Built by SAMPLING every edge of all seven hexes rather than clipping rays against them. The union
## is star-shaped about the base hex's centre, so its furthest point in any direction lies on one of
## those 42 edges; 7 x 6 x 25 samples is cheap and, unlike a hand-written ray/polygon clip, is
## impossible to get subtly wrong. It was got wrong: the first version of this function clipped rays
## and returned ZERO for every azimuth, which collapsed the warp's scale to 0, turned every normal
## into a NaN, and made `add_surface_from_arrays` never return on the resulting geometry. A profile
## that is merely the wrong SHAPE would have been visible; an all-zero profile was not, because
## nothing read its values until the bake divided by them.
static func union_profile() -> PackedFloat32Array:
	if _union_profile.size() == PROFILE_BUCKETS:
		return _union_profile
	var corners: Array[Vector2] = []
	for i in range(6):
		# The project's hexes are pointy-top: corners at 30, 90, ... 330 deg (see
		# HexMath.build_hex_prism_mesh, which uses 60*i - 30).
		var a: float = deg_to_rad(60.0 * float(i) - 30.0)
		corners.append(Vector2(cos(a), sin(a)) * _HexMath.HEX_SIZE)
	const EDGE_SAMPLES := 25
	var centres: Array[Vector2] = []
	for h: Vector2i in _HexMath.disk(Vector2i.ZERO, FOOTPRINT_RADIUS):
		var c3: Vector3 = _HexMath.hex_to_world(h, 0.0)
		centres.append(Vector2(c3.x, c3.z))
	var out := PackedFloat32Array()
	out.resize(PROFILE_BUCKETS)
	for c: Vector2 in centres:
		for i in range(6):
			var a0: Vector2 = corners[i] + c
			var a1: Vector2 = corners[(i + 1) % 6] + c
			for s in range(EDGE_SAMPLES):
				var pt: Vector2 = a0.lerp(a1, float(s) / float(EDGE_SAMPLES - 1))
				var b: int = int(fposmod(rad_to_deg(atan2(pt.y, pt.x)), 360.0))
				if b >= PROFILE_BUCKETS:
					b = PROFILE_BUCKETS - 1
				out[b] = maxf(out[b], pt.length())
	for b in PROFILE_BUCKETS:
		if out[b] <= 1.0e-5:
			out[b] = _nearest_filled(out, b, 0.0)
		out[b] *= FOOTPRINT_FILL
	_union_profile = out
	return out


static func _bucket(angle_rad: float) -> int:
	var deg: float = fposmod(rad_to_deg(angle_rad), 360.0)
	return mini(int(deg * float(PROFILE_BUCKETS) / 360.0), PROFILE_BUCKETS - 1)


## The compound's radial reach at each azimuth, in the model's own units, about [param centre].
## RAW maxima at 1-degree resolution, deliberately unsmoothed: this profile is the denominator of the
## warp, so smoothing it up would push the widest spikes straight back out past the union's edge.
static func model_profile(parts: Array, centre: Vector2) -> PackedFloat32Array:
	var prof := PackedFloat32Array()
	prof.resize(PROFILE_BUCKETS)
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var xf: Transform3D = e["xform"]
		for si in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in range(verts.size()):
				var w: Vector3 = xf * verts[i]
				var p := Vector2(w.x, w.z) - centre
				if p.length_squared() < 1.0e-8:
					continue
				var b: int = _bucket(atan2(p.y, p.x))
				prof[b] = maxf(prof[b], p.length())
	# Fill azimuths that carry no geometry at all from their nearest populated neighbour, so the warp
	# factor stays finite and the table stays continuous.
	var fallback := 0.0
	for b in PROFILE_BUCKETS:
		fallback = maxf(fallback, prof[b])
	for b in PROFILE_BUCKETS:
		if prof[b] <= 1.0e-5:
			prof[b] = _nearest_filled(prof, b, fallback)
	return prof


static func _nearest_filled(prof: PackedFloat32Array, b: int, fallback: float) -> float:
	for step in range(1, PROFILE_BUCKETS >> 1):
		var lo: float = prof[(b - step + PROFILE_BUCKETS) % PROFILE_BUCKETS]
		if lo > 1.0e-5:
			return lo
		var hi: float = prof[(b + step) % PROFILE_BUCKETS]
		if hi > 1.0e-5:
			return hi
	return fallback


## Rebuilds [param model]'s geometry so its footprint is the 7-hex union and its height is
## [constant TARGET_HEIGHT], grounded at Y = 0 and centred on the base hex's centre. Returns false
## (leaving the model untouched) when there is nothing to normalize, so a broken asset degrades
## visibly rather than vanishing.
static func normalize_footprint(model: Node3D) -> bool:
	var parts: Array = []
	_walk(model, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		push_error("SanctumModel: the Sanctum model has no mesh instances to normalize.")
		return false

	# Pass 1 — the model's vertices in model space, and its vertical extent.
	var lo := 1.0e9
	var hi := -1.0e9
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var xf: Transform3D = e["xform"]
		for si in range(mi.mesh.get_surface_count()):
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for i in range(verts.size()):
				var y: float = (xf * verts[i]).y
				lo = minf(lo, y)
				hi = maxf(hi, y)
	var height: float = hi - lo
	if height <= 1.0e-5:
		push_error("SanctumModel: the Sanctum model has no height to normalize.")
		return false

	# Pass 2 — the plan centre, taken from the XZ mid-range of the model's GROUND band. A central
	# centroid would be dragged toward whichever side carries the most clutter; a bounding mid-range
	# cannot be, and the platform's skirt is the only geometry down here.
	var cut: float = lo + height * GROUND_BAND
	var min_xz := Vector2(1.0e9, 1.0e9)
	var max_xz := Vector2(-1.0e9, -1.0e9)
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var xf: Transform3D = e["xform"]
		for si in range(mi.mesh.get_surface_count()):
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for i in range(verts.size()):
				var w: Vector3 = xf * verts[i]
				if w.y <= cut:
					min_xz = Vector2(minf(min_xz.x, w.x), minf(min_xz.y, w.z))
					max_xz = Vector2(maxf(max_xz.x, w.x), maxf(max_xz.y, w.z))
	if min_xz.x > max_xz.x:
		min_xz = Vector2.ZERO
		max_xz = Vector2.ZERO
	var centre: Vector2 = (min_xz + max_xz) * 0.5

	var prof: PackedFloat32Array = model_profile(parts, centre)
	var union: PackedFloat32Array = union_profile()
	var y_scale: float = TARGET_HEIGHT / height

	# Pass 3 — bake the warp into fresh vertex data. A NEW mesh per source surface, never an edit in
	# place: a GLB's meshes are shared by everything that imports it, so writing through them would
	# warp the next capture, and the next run, too (the reason apply_sanctum_surface duplicates
	# materials).
	var baked := ArrayMesh.new()
	var tri_total := 0
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var xf: Transform3D = e["xform"]
		for si in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var tangents: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
			var has_normals: bool = normals.size() == verts.size()
			var has_tangents: bool = tangents.size() == verts.size() * 4
			# Write into FRESH arrays, never into the ones read out of the source. Those are
			# reference-counted and SHARED with the source mesh, and a write to a shared packed array
			# copies the entire array first. Thirty-four thousand vertices against a 550 KB tangent
			# array is tens of gigabytes of copying: the bake did not crash and did not loop, it
			# simply never finished, and the only symptom was a process that would not exit.
			var out_v := PackedVector3Array()
			out_v.resize(verts.size())
			var out_n := PackedVector3Array()
			if has_normals:
				out_n.resize(verts.size())
			var out_t := PackedFloat32Array()
			if has_tangents:
				out_t.resize(verts.size() * 4)
			for i in range(verts.size()):
				var w: Vector3 = xf * verts[i]
				var p := Vector2(w.x, w.z) - centre
				# The bucket index is inlined, and deliberately so: with PROFILE_BUCKETS == 360 the
				# bucket IS the azimuth in whole degrees, and this is the loop where a per-vertex call
				# cost the whole bake.
				var b: int = int(fposmod(rad_to_deg(atan2(p.y, p.x)), 360.0))
				if b >= PROFILE_BUCKETS:
					b = PROFILE_BUCKETS - 1
				var k: float = union[b] / maxf(prof[b], 1.0e-5)
				var p2: Vector2 = p * k
				out_v[i] = Vector3(p2.x, (w.y - lo) * y_scale, p2.y)
				if has_normals:
					# The warp is a per-azimuth radial scale, so the local Jacobian is the diagonal
					# (k, y_scale, k) and normals transform by its inverse — enough here because the
					# warp varies slowly (1-degree buckets).
					var wn: Vector3 = (xf.basis * normals[i]).normalized()
					out_n[i] = Vector3(wn.x / k, wn.y / y_scale, wn.z / k).normalized()
				if has_tangents:
					var vt := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
					vt = (xf.basis * vt).normalized()
					vt = Vector3(vt.x / k, vt.y / y_scale, vt.z / k).normalized()
					out_t[i * 4] = vt.x
					out_t[i * 4 + 1] = vt.y
					out_t[i * 4 + 2] = vt.z
					out_t[i * 4 + 3] = tangents[i * 4 + 3]
			arr[Mesh.ARRAY_VERTEX] = out_v
			if has_normals:
				arr[Mesh.ARRAY_NORMAL] = out_n
			if has_tangents:
				arr[Mesh.ARRAY_TANGENT] = out_t
			var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			tri_total += int(indices.size() / 3.0)
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat: Material = mi.mesh.surface_get_material(si)
			if mat != null:
				baked.surface_set_material(baked.get_surface_count() - 1, mat)

	# Swap in the baked mesh. The model ROOT keeps its name and identity -- the mount rotation is
	# applied to it, and tests/test_base_gate_alignment.gd finds it by name.
	#
	# The GLB's own node tree is HIDDEN, not freed. Freeing it once its arrays and material had been
	# re-baked into the holder left the headless test runner unable to EXIT -- the work finished in
	# 600 ms and the process then hung on teardown, which is also why the first versions of this file's
	# tests timed out with no output. Nothing is released by freeing it in any case: the holder's
	# surface carries the same material, and therefore the same 4K albedo, so the texture stays
	# resident either way and a hidden MeshInstance3D costs nothing at draw time.
	for child: Node in model.get_children():
		if child is Node3D:
			(child as Node3D).visible = false
	var holder := MeshInstance3D.new()
	holder.name = "SanctumFootprint"
	holder.mesh = baked
	model.add_child(holder)

	var reach := 0.0
	for b in PROFILE_BUCKETS:
		reach = maxf(reach, union[b])
	print("[SanctumModel] footprint normalized: %d tris, %d buckets, centre (%.3f, %.3f), "
		% [tri_total, PROFILE_BUCKETS, centre.x, centre.y]
		+ "height %.3f -> %.3f, union reach %.3f"
		% [height, TARGET_HEIGHT, reach])
	return true


## Collects every mesh instance under [param n] with the transform chain down to it, composed by hand
## (a node that is not in the tree reports an identity global_transform).
static func _walk(n: Node, xform: Transform3D, out: Array) -> void:
	var t: Transform3D = xform
	if n is Node3D:
		t = xform * (n as Node3D).transform
	if n is MeshInstance3D:
		out.append({"node": n, "xform": t})
	for c: Node in n.get_children():
		_walk(c, t, out)
