## The Sanctum's plan must be ONE hex -- and this is the test that keeps it there.
##
## WHY. The Sanctum used to be a 7-hex compound; it is now a tall single-hex landmark (the cult seized
## a corporate skyscraper and defaced it). The model is an AI image-to-3D asset, and that pipeline
## preserves neither a plan NOR a scale: it arrives in arbitrary units at whatever proportions the
## generator chose. `SanctumModel.normalize_footprint` fits it uniformly into one hex at load, so the
## footprint is correct BY CONSTRUCTION -- which is exactly the kind of fact that silently stops being
## true when someone edits the fit, swaps the model, or changes the hex size. Nothing else in the suite
## would notice: a Sanctum that overhangs its plot still renders, still takes towers beside it, and
## still passes the gate alignment test.
##
## It pins the numbers the fit is FOR: the tower must clear the conventional tower height (this is the
## centrepiece, so it is deliberately NOT bound by `TOWER_MAX_HEIGHT`), its base must stay INSIDE the
## hex (the base hex is where enemies arrive, and overhang means the Sanctum stands on a neighbour's
## ground), and the fit must be a UNIFORM scale -- a vertical stretch would turn the circular sigil
## sprayed on the glass into an ellipse.
extends Node

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _PathView = preload("res://scripts/world/path_view.gd")
const _SanctumModel = preload("res://scripts/world/sanctum_model.gd")

## The pointy-top hex of circumradius `HEX_SIZE`: |x| <= apothem, and 0.5|x| + apothem|z| <= apothem
## (the two flat half-planes. The diagonal-corner envelope version is conservative and wrongly rejects
## a rotated model whose AABB corner is empty space -- the lesson the tile test already learned).
const CONTAIN_TOLERANCE := 0.02
const HEIGHT_TOLERANCE := 0.03
const UNIFORM_TOLERANCE := 0.01

var _root: Node3D = null
var _holder: MeshInstance3D = null
var _raw_size := Vector3.ZERO


func _prepared() -> MeshInstance3D:
	if _holder != null and is_instance_valid(_holder):
		return _holder
	var scene: PackedScene = load(_PathView.SANCTUM_GLB_PATH) as PackedScene
	assert(scene != null, "the Sanctum GLB is missing: %s" % _PathView.SANCTUM_GLB_PATH)
	_root = scene.instantiate() as Node3D
	add_child(_root)
	_raw_size = _aabb(_root).size
	assert(_SanctumModel.normalize_footprint(_root),
		"SanctumModel.normalize_footprint refused %s" % _PathView.SANCTUM_GLB_PATH)
	_holder = _root.find_child("SanctumFootprint", true, false) as MeshInstance3D
	assert(_holder != null, "normalization left no SanctumFootprint mesh under the model root")
	return _holder


func _aabb(n: Node) -> AABB:
	var acc := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var w: AABB = _chain(mi) * mi.mesh.get_aabb()
			acc = w if first else acc.merge(w)
			first = false
		for c: Node in cur.get_children():
			stack.append(c)
	return acc


func _chain(n: Node3D) -> Transform3D:
	var t: Transform3D = n.transform
	var cur: Node = n.get_parent()
	while cur != null and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


## THE test. No vertex of the fitted model may sit outside its hex.
func test_01_the_base_stays_inside_one_hex() -> void:
	var mesh: Mesh = _prepared().mesh
	var apothem: float = _HexMath.HEX_SIZE * sqrt(3.0) / 2.0
	var worst_x := -1.0e9
	var worst_flat := -1.0e9
	var worst: Vector3 = Vector3.ZERO
	for si in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var x: float = absf(v.x)
			var flat: float = 0.5 * x + apothem * absf(v.z)
			if x > worst_x or flat > worst_flat:
				worst = v
			worst_x = maxf(worst_x, x)
			worst_flat = maxf(worst_flat, flat)
	assert(worst_x <= apothem + CONTAIN_TOLERANCE,
		"the Sanctum overhangs its hex in x: |x| = %.3f against the apothem %.3f (at %s)"
		% [worst_x, apothem, str(worst)])
	assert(worst_flat <= apothem + CONTAIN_TOLERANCE,
		"the Sanctum overhangs its hex across the flats: %.3f against %.3f (at %s)"
		% [worst_flat, apothem, str(worst)])


## Centred on the base hex's centre, grounded at Y = 0 -- the two things every caller assumes when it
## drops the model at hex_to_world() and stands towers on the hexes around it.
func test_02_it_is_centred_and_grounded() -> void:
	var box: AABB = _prepared().mesh.get_aabb()
	var centre := Vector2(box.get_center().x, box.get_center().z)
	assert(centre.length() <= 0.05,
		"the Sanctum's plan centre is %.3f u off the base hex centre" % centre.length())
	assert(box.position.y >= -0.001,
		"the Sanctum sinks %.3f u below the ground plane" % box.position.y)


## It is the centrepiece: tall on purpose, and TALLER than the conventional tower cap.
func test_03_it_stands_at_its_target_height_and_over_the_tower_cap() -> void:
	var box: AABB = _prepared().mesh.get_aabb()
	assert(absf(box.size.y - _SanctumModel.TARGET_HEIGHT) <= HEIGHT_TOLERANCE,
		"the Sanctum stands %.3f u tall but the fit targets %.2f"
		% [box.size.y, _SanctumModel.TARGET_HEIGHT])
	assert(box.size.y > _HexMath.TOWER_MAX_HEIGHT,
		"the Sanctum (%.2f u) is not taller than the %.2f u tower cap -- it is the landmark, not a tower"
		% [box.size.y, _HexMath.TOWER_MAX_HEIGHT])


## The fit must be UNIFORM. A vertical stretch (a tempting way to make a chunky model read tall) would
## turn the circular spray sigil on the glass into an ellipse -- the tower's whole signature.
func test_04_the_fit_is_a_uniform_scale() -> void:
	var normed: Vector3 = _prepared().mesh.get_aabb().size
	assert(_raw_size.length() > 0.0001, "no raw model size was measured")
	var rx: float = normed.x / _raw_size.x
	var ry: float = normed.y / _raw_size.y
	var rz: float = normed.z / _raw_size.z
	var spread: float = (maxf(rx, maxf(ry, rz)) / minf(rx, minf(ry, rz))) - 1.0
	assert(spread <= UNIFORM_TOLERANCE,
		"the fit is not uniform: x%.3f y%.3f z%.3f (spread %.1f%%) -- this would distort the sigil"
		% [rx, ry, rz, spread * 100.0])


## The raw model is NOT already at the target scale, so the fit above is doing real work rather than
## blessing a model that happened to arrive correctly sized.
func test_05_the_raw_model_is_not_already_the_target() -> void:
	assert(absf(_raw_size.y - _SanctumModel.TARGET_HEIGHT) > 0.05,
		"the raw model already stands %.3f u tall -- the estimator has changed and the fit may be a no-op"
		% _raw_size.y)
