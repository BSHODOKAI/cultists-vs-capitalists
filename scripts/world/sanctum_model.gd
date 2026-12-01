## SanctumModel
##
## Fits the AI-authored (image-to-3D) Cult Sanctum into the ONE hex it stands on, at load time.
##
## WHY ONE HEX. The Sanctum is the landmark the player defends, not a buildable tower, so it is not
## bound by [code]HexMath.TOWER_MAX_HEIGHT[/code] -- it stands as tall as it needs to and covers most
## of its hex. What it must NOT do is spill onto a neighbour, and the OLD 7-hex compound was the thing
## that made every 1-hex tower and tile beside it read undersized. One hex, tall, removes both.
##
## WHY THE FIT IS IMPOSED, NOT MEASURED. The image-to-3D estimator rebuilds an organic silhouette from
## a single painting and preserves neither a plan NOR a scale: the raw model arrives in arbitrary
## units (measured ~1.15 tall for the shipped take). So the model is normalized with the SAME rule
## [AuthoredTileModels] applies to every terrain tile -- a uniform scale to a target height, capped by
## the model's XZ bounding circle against the hex inradius -- then recentred on the base hex and
## grounded at Y = 0. Reusing the tile fit rather than a second hand-written one is deliberate: "fits
## in one hex" should have exactly ONE definition in this project.
##
## UNIFORM, never stretched. The tower's signature is a circular spray sigil on its glass, and any
## vertical stretch turns that sigil into an ellipse. The height comes from a tall target, not from
## squashing the plan, so the width cap is what keeps a tall model honest -- if the target would push
## it past the hex, the cap binds and the tower grows a little shorter instead of wider.
##
## The fit is baked into the vertices and hung under the model root as a single [MeshInstance3D] named
## [code]SanctumFootprint[/code], so the mount's rotation on the root stays a plain transform.
class_name SanctumModel
extends RefCounted

const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")

## How tall the Sanctum stands, in world units. Deliberately well over [code]HexMath.TOWER_MAX_HEIGHT
## [/code] (1.5) and over the tallest terrain landmark (2.35): this is the centrepiece, and the player
## should find it from anywhere on the board. The width cap below still guarantees it stays in its hex.
const TARGET_HEIGHT := 4.0

## The radius of the model's XZ bounding circle that fits inside the hex. The hex inradius (apothem)
## is [code]HexMath.HEX_SIZE * sqrt(3) / 2 = 0.866[/code]; this pulls in a hair so the base sits
## clearly INSIDE its hex rather than straddling the seam with a neighbour.
const FIT_RADIUS := 0.82


## Rebuilds [param model]'s geometry so it fits one hex, grounded at Y = 0 and centred on the base
## hex's centre. Returns false -- leaving the model untouched -- when there is nothing to normalize,
## so a broken asset degrades visibly rather than vanishing.
static func normalize_footprint(model: Node3D) -> bool:
	var parts: Array = []
	_walk(model, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		push_error("SanctumModel: the Sanctum model has no mesh instances to normalize.")
		return false

	var fit: Dictionary = _AuthoredTileModels.fit_into_hex(parts, TARGET_HEIGHT, FIT_RADIUS, 0.0)
	# A NEW mesh, never an edit in place: a GLB's meshes are shared by everything that imports it, so
	# writing through them would warp the next capture, and the next run, too.
	var mesh: ArrayMesh = _AuthoredTileModels.bake_parts(parts, fit["xform"], null)
	if mesh.get_surface_count() == 0:
		push_error("SanctumModel: the Sanctum model produced no surfaces.")
		return false

	# The GLB's own node tree is HIDDEN, not freed. Freeing it once its arrays and material had been
	# re-baked into the holder left the headless test runner unable to EXIT -- the work finished, then
	# the process hung on teardown.
	for child: Node in model.get_children():
		if child is Node3D:
			(child as Node3D).visible = false
	var holder := MeshInstance3D.new()
	holder.name = "SanctumFootprint"
	holder.mesh = mesh
	model.add_child(holder)

	var box: AABB = mesh.get_aabb()
	print("[SanctumModel] fitted into one hex: %d surface(s), scale %.3f, height %.3f, half-diag %.3f%s" % [
		mesh.get_surface_count(), float(fit["scale"]), box.size.y,
		0.5 * sqrt(box.size.x * box.size.x + box.size.z * box.size.z),
		" (WIDTH-CAPPED)" if bool(fit["capped"]) else ""])
	return true


## Collects every mesh instance under [param n] with its transform chain, composed by hand (a node
## that is not in the tree reports an identity global_transform).
static func _walk(n: Node, xform: Transform3D, out: Array) -> void:
	var t: Transform3D = xform
	if n is Node3D:
		t = xform * (n as Node3D).transform
	if n is MeshInstance3D:
		out.append({"node": n, "xform": t})
	for c: Node in n.get_children():
		_walk(c, t, out)
