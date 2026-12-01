## The Sanctum's gate, the path's exit direction, and the mount rotation must agree.
##
## Three things have to line up for the committed road to leave the base through the one opening in
## the compound's wall, and NOTHING in the type system connects them:
##   * which way the model's gate faces (a constant on `PathView`, measured off the asset);
##   * the path's exit direction (an axial constant, `PathConstants.BASE_EXIT_DIR`);
##   * the rotation actually applied at runtime, which `PathView` DERIVES from those two.
## Each can be individually correct and the set can still be wrong. This asserts the set.
##
## It is not hypothetical. The compound shipped mounted at +45 degrees, which put the gate 15 degrees
## off the +X hex while the road left at +60: the road came out of a wall, and the compound read as a
## walled lump that the path did not connect to. Nothing caught it because no single file was wrong.
extends Node

const _C = preload("res://scripts/path/path_constants.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _PathView = preload("res://scripts/world/path_view.gd")

## The camera is fixed at yaw 45 and rotation is disabled, so it never orbits and the gate has to
## face roughly toward it. Generous, and still rules out a gate pointing at a wall behind the model.
const CAMERA_AZIMUTH_DEG := 45.0
const MAX_GATE_OFF_CAMERA_DEG := 25.0


## The gate's bearing on the MODEL, read out of `PathView` rather than duplicated here: the asset is
## generated now, so there is no build script to parse -- and one constant still beats a copy, because
## the mount is derived from it, so the two cannot quietly disagree.
##
## What it can no longer do is prove itself. The Blender compound carried `GATE_ANG` in its build
## script and this test parsed it, so moving the gate could not leave a stale assertion green. An
## image-to-3D model has no such declaration: the gate is wherever the generator put it. The
## replacement is a re-runnable measurement, `graphics_generation/sanctum/sources/measure_gate.gd`,
## which prints the wall profile it read the bearing from. Nothing HERE can catch a stale
## measurement -- if the model is ever regenerated, run that tool.
func _gate_model_angle_deg() -> float:
	var deg: float = _PathView.SANCTUM_GATE_MODEL_DEG
	assert(deg >= 0.0 and deg < 360.0,
		"PathView.SANCTUM_GATE_MODEL_DEG must be a bearing in 0..360, got %f" % deg)
	return fposmod(deg, 360.0)


func _exit_angle_deg() -> float:
	var w: Vector3 = _HexMath.hex_to_world(_C.BASE_EXIT_DIR, 0.0)
	return fposmod(rad_to_deg(atan2(w.z, w.x)), 360.0)


## Read from a real PathView rather than from the source, so the number tested is the one that ships.
func _mount_rotation_deg() -> float:
	var view: PathView = _PathView.new()
	add_child(view)
	var lith: Node3D = view.find_child("Cult Sanctum Compound", true, false) as Node3D
	assert(lith != null, "PathView did not mount the Sanctum compound")
	var rot: float = rad_to_deg(lith.rotation.y)
	view.queue_free()
	return rot


func _signed_gap_deg(a: float, b: float) -> float:
	return absf(fposmod(a - b + 180.0, 360.0) - 180.0)


## The whole point: the road must leave the base through the gate.
func test_01_the_road_leaves_through_the_gate() -> void:
	var gate_world: float = fposmod(_gate_model_angle_deg() - _mount_rotation_deg(), 360.0)
	var exit: float = _exit_angle_deg()
	var gap: float = _signed_gap_deg(gate_world, exit)
	assert(gap <= 1.0,
		"the gate faces %.1f deg but the path exits at %.1f deg (%.1f deg apart): the road leaves through a wall"
		% [gate_world, exit, gap])


## And it has to still be seen: aligning with the path must not have turned the gate away.
func test_02_the_gate_still_faces_the_camera() -> void:
	var gate_world: float = fposmod(_gate_model_angle_deg() - _mount_rotation_deg(), 360.0)
	var off: float = _signed_gap_deg(gate_world, CAMERA_AZIMUTH_DEG)
	assert(off <= MAX_GATE_OFF_CAMERA_DEG,
		"the gate faces %.1f deg, which is %.1f deg off the fixed camera at %.1f deg"
		% [gate_world, off, CAMERA_AZIMUTH_DEG])


## The exit hex is the base's neighbour. The Sanctum is a SINGLE hex now (a seized tower), so the base
## hex itself is the only reserved one and the path leaves by stepping to this neighbour. If these
## ever disagree the path cannot leave the base at all.
func test_03_the_exit_is_an_unreserved_neighbour_of_the_base() -> void:
	var exit_hex: Vector2i = _C.BASE_EXIT_DIR
	assert(_HexMath.distance(Vector2i.ZERO, exit_hex) == 1,
		"BASE_EXIT_DIR %s is not adjacent to the base" % str(exit_hex))
	assert(_C.HEX_DIRECTIONS.has(exit_hex),
		"BASE_EXIT_DIR %s is not one of the six hex directions" % str(exit_hex))