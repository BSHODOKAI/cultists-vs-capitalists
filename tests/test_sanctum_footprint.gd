## The Sanctum's plan must be the 7-hex union, and this is the test that keeps it there.
##
## WHY. The compound is an AI image-to-3D asset, and that pipeline does not preserve a plan: measured
## on two takes, the generated outline swung 1.91x and 1.96x between its shortest and longest radial
## reach, against the union's 1.14x. `SanctumModel.normalize_footprint` warps it onto the union at
## load, so the footprint is now correct BY CONSTRUCTION -- which is exactly the kind of fact that
## silently stops being true when someone edits the warp, swaps the model, or changes the hex size.
## Nothing else in the suite would notice: a compound that overhangs its plot still renders, still
## takes towers beside it, and still passes the gate alignment test.
##
## It also pins the two numbers the warp is FOR: the compound must not reach past the union onto the
## neighbouring hexes (the base hexes are where enemies arrive), and it must clear the height budget,
## which binds because a tall landmark would hide the ground behind it.
extends Node

const _C = preload("res://scripts/path/path_constants.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _PathView = preload("res://scripts/world/path_view.gd")
const _SanctumModel = preload("res://scripts/world/sanctum_model.gd")

## How far the normalized outline may sit from the union's own profile, per azimuth.
const OUTLINE_TOLERANCE := 0.05

## How much of the compound may poke past the union's own edge. The warp is exact, so this covers
## floating-point and the 1-degree bucket boundary only -- it is an overhang guard, not slack.
const OVERHANG_TOLERANCE := 0.02

var _root: Node3D = null
var _holder: MeshInstance3D = null


## Loads and normalizes the model ONCE: both the GLB (20 MB) and the warp over ~120k vertices are
## worth paying for a single time.
func _normalized() -> MeshInstance3D:
	if _holder != null and is_instance_valid(_holder):
		return _holder
	var scene: PackedScene = load(_PathView.SANCTUM_GLB_PATH) as PackedScene
	assert(scene != null, "the Sanctum GLB is missing: %s" % _PathView.SANCTUM_GLB_PATH)
	_root = scene.instantiate() as Node3D
	add_child(_root)
	assert(_SanctumModel.normalize_footprint(_root),
		"SanctumModel.normalize_footprint refused %s" % _PathView.SANCTUM_GLB_PATH)
	_holder = _root.find_child("SanctumFootprint", true, false) as MeshInstance3D
	assert(_holder != null, "normalization left no SanctumFootprint mesh under the model root")
	return _holder


## The compound's radial reach per azimuth, read off the NORMALIZED mesh. The holder carries no
## transform, so its baked vertices are already in the model's world units.
func _outline() -> PackedFloat32Array:
	var mesh: Mesh = _normalized().mesh
	var buckets: int = _SanctumModel.PROFILE_BUCKETS
	var prof := PackedFloat32Array()
	prof.resize(buckets)
	for si in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for i in range(verts.size()):
			var p := Vector2(verts[i].x, verts[i].z)
			if p.length_squared() < 1.0e-8:
				continue
			var b: int = mini(int(fposmod(rad_to_deg(atan2(p.y, p.x)), 360.0)
				* float(buckets) / 360.0), buckets - 1)
			prof[b] = maxf(prof[b], p.length())
	return prof


func _bucket(angle_rad: float) -> int:
	return mini(int(fposmod(rad_to_deg(angle_rad), 360.0)
		* float(_SanctumModel.PROFILE_BUCKETS) / 360.0), _SanctumModel.PROFILE_BUCKETS - 1)


## THE test. The outline must be the union's own profile: same shape, same reach, every azimuth.
func test_01_the_outline_is_the_hex_union() -> void:
	var got: PackedFloat32Array = _outline()
	var want: PackedFloat32Array = _SanctumModel.union_profile()
	var populated := 0
	var worst := 0.0
	var worst_deg := 0.0
	for b in want.size():
		if got[b] <= 1.0e-5:
			continue
		populated += 1
		var dev: float = absf(got[b] / want[b] - 1.0)
		if dev > worst:
			worst = dev
			worst_deg = float(b) * 360.0 / float(want.size())
	var coverage: float = float(populated) / float(want.size())
	assert(coverage >= 0.95,
		"the compound's outline covers only %.0f%% of the azimuths; the warp cannot hold a plan the model does not have" % (coverage * 100.0))
	assert(worst <= OUTLINE_TOLERANCE,
		"the outline is %.1f%% off the 7-hex union at %.0f deg (tolerance %.0f%%)" % [worst * 100.0, worst_deg, OUTLINE_TOLERANCE * 100.0])


## A raw, un-normalized model fails the same check by a mile -- which is what makes the one above
## worth having rather than a tautology.
func test_02_the_raw_model_does_not_have_this_outline() -> void:
	var scene: PackedScene = load(_PathView.SANCTUM_GLB_PATH) as PackedScene
	var raw: Node3D = scene.instantiate() as Node3D
	add_child(raw)
	var min_r := 1.0e9
	var max_r := 0.0
	var stack: Array = [raw]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			for si in range(mi.mesh.get_surface_count()):
				var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				for i in range(verts.size()):
					var p := Vector2(verts[i].x, verts[i].z)
					if p.length_squared() < 1.0e-8:
						continue
					var r: float = p.length()
					min_r = minf(min_r, r)
					max_r = maxf(max_r, r)
		for c: Node in n.get_children():
			stack.append(c)
	raw.queue_free()
	var variation: float = max_r / maxf(min_r, 1.0e-6)
	assert(variation > 1.5,
		"the raw model now has a %.2fx radial variation, near the union's 1.14x -- the estimator has changed and the warp may no longer be needed" % variation)


## Nothing may reach past the union: the base hexes are where enemies arrive, and overhang means the
## compound is standing on its neighbours' ground.
func test_03_nothing_overhangs_the_footprint() -> void:
	var got: PackedFloat32Array = _outline()
	var want: PackedFloat32Array = _SanctumModel.union_profile()
	var worst := 0.0
	var worst_deg := 0.0
	for b in got.size():
		var over: float = got[b] - want[b]
		if over > worst:
			worst = over
			worst_deg = float(b) * 360.0 / float(got.size())
	assert(worst <= OVERHANG_TOLERANCE,
		"the compound overhangs the 7-hex union by %.3f u at %.0f deg" % [worst, worst_deg])


## The height budget. `HexMath.TOWER_MAX_HEIGHT` is 1.5 and the base sits on the hex enemies walk
## into, so a landmark that hides the ground behind it costs the player reads, not just looks.
func test_04_it_clears_the_height_budget() -> void:
	var mesh: Mesh = _normalized().mesh
	var box: AABB = mesh.get_aabb()
	assert(box.position.y >= -0.001,
		"the compound sinks %.3f u below the ground plane" % box.position.y)
	assert(box.end.y <= _HexMath.TOWER_MAX_HEIGHT,
		"the compound stands %.3f u tall against the %.2f u cap"
		% [box.end.y, _HexMath.TOWER_MAX_HEIGHT])
	assert(absf(box.end.y - _SanctumModel.TARGET_HEIGHT) <= 0.02,
		"the compound is %.3f u tall but the warp targets %.2f"
		% [box.end.y, _SanctumModel.TARGET_HEIGHT])


## Centred on the base hex's centre, grounded at Y = 0 -- the two things every caller assumes when it
## drops the model at hex_to_world() and stands towers on the hexes around it.
func test_05_it_is_centred_and_grounded() -> void:
	var box: AABB = _normalized().mesh.get_aabb()
	var centre := Vector2(box.get_center().x, box.get_center().z)
	assert(centre.length() <= 0.08,
		"the compound's plan centre is %.3f u off the base hex centre" % centre.length())


## The union profile must have the union's own MEASURED reach, not merely the right size.
##
## This is the regression the whole file exists for. The profile is built from the hex geometry, and
## its first version -- a hand-written ray/polygon clip -- returned ZERO for every azimuth. Nothing
## failed loudly: the profile still had 360 entries, so every size check passed, and the damage only
## surfaced as `k = 0` in the bake, where it turned every normal into a NaN and made
## `add_surface_from_arrays` never return. The visible symptom was a headless test that hung instead
## of failing, which cost more time to find than any wrong number would have.
func test_06_the_union_profile_has_the_unions_own_reach() -> void:
	var u: PackedFloat32Array = _SanctumModel.union_profile()
	assert(u.size() == _SanctumModel.PROFILE_BUCKETS,
		"the union profile has %d entries, expected %d" % [u.size(), _SanctumModel.PROFILE_BUCKETS])
	var mn := 1.0e9
	var mx := 0.0
	for v in u:
		assert(v > 0.5, "the union profile has a zero/absurd entry (%.3f): the warp would divide by it" % v)
		mn = minf(mn, v)
		mx = maxf(mx, v)
	# The union's furthest point is an outer hex's corner, 2.646 u from the base hex centre; its
	# nearest is the notch where two outer hexes meet, ~1.96 u. Both are scaled by FOOTPRINT_FILL.
	assert(absf(mx - 2.646 * _SanctumModel.FOOTPRINT_FILL) <= 0.06,
		"the union profile peaks at %.3f; the outer corners are at 2.646 u (x%.2f fill)"
		% [mx, _SanctumModel.FOOTPRINT_FILL])
	assert(mn >= 1.80 and mn <= 2.10,
		"the union profile's nearest point is %.3f; the outer-hex notches are at ~1.96 u (x%.2f fill)"
		% [mn, _SanctumModel.FOOTPRINT_FILL])
