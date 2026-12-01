## Authored tower guard.
##
## The cult towers ship as authored GLBs (Ziva's image-to-3D tool): ONE fitted base per tower, plus a
## mounted module per upgrade node. Things that can silently break them:
##   * a GLB failing to load — the tower falls back to the procedural placeholder and nothing says so,
##   * the fit over- or under-scaling the base — a tower overflowing its hex, or sunk into the ground,
##   * a module anchor drifting the module out of the hex or over the height cap,
##   * the surface stack unwiring — the tower renders flat,
##   * the module VISIBILITY drifting from the data — a tower showing a module it does not own.
##
## These iterate AuthoredTowerModels.TOWERS and read the real assets THROUGH it, so a newly registered
## tower is covered the moment it is registered and a retired model take cannot stay green.
extends Node

const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")
const _TowerView = preload("res://scripts/world/tower_view.gd")
const _TowerInstance = preload("res://scripts/towers/tower_instance.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")

## Hex inradius: geometry past this is inside a neighbouring hex.
const APOTHEM := 0.866
## HexMath.TOWER_MAX_HEIGHT (1.5) minus the headroom the placeholder towers keep.
const MAX_HEIGHT := 1.45
## A 40k-triangle tower is acceptable (the terrain tiles and the Rogue Entity ship the same); a
## runaway export is not.
const MAX_TRIANGLES := 60000
## The tower used for the instance-driven visibility check. Must be registered.
const REF_TOWER := "hexed_nail_gun"


func _tower_ids() -> Array:
	return _AuthoredTowerModels.TOWERS.keys()


## A base that fails to load degrades to the procedural tower with only a push_error in a log nobody
## reads, so this is the test that must fail loudly instead.
func test_01_every_registered_tower_loads() -> void:
	var ids: Array = _tower_ids()
	assert(not ids.is_empty(), "No authored towers are registered")
	for id: String in ids:
		var entry: Dictionary = _AuthoredTowerModels.get_base(id)
		assert(not entry.is_empty(),
			"'%s' has no authored base: its GLB did not load (the tower would silently fall back)" % id)
		assert(entry.get("mesh") != null, "'%s' produced no base mesh" % id)
		assert(entry.get("material") != null, "'%s' produced no material" % id)


## The base fit contract: seated on the ground and inside its hex, measured on the ACTUAL VERTICES
## (an AABB corner is usually empty space and rejects a model that fits).
func test_02_base_is_grounded_and_inside_one_hex() -> void:
	for id: String in _tower_ids():
		var mesh: ArrayMesh = _AuthoredTowerModels.get_base(id).get("mesh") as ArrayMesh
		assert(mesh != null, "'%s' has no baked base mesh to measure" % id)
		var aabb: AABB = mesh.get_aabb()
		assert(absf(aabb.position.y) <= 0.03,
			"'%s' base is at Y = %.3f, expected ~0 (grounded)" % [id, aabb.position.y])
		var worst: Dictionary = _worst_edge(mesh)
		assert(float(worst["x"]) <= APOTHEM,
			"'%s' base reaches x = %.3f, past the hex flat at %.3f" % [id, float(worst["x"]), APOTHEM])
		assert(float(worst["flat"]) <= APOTHEM,
			"'%s' base crosses a 60-degree hex flat (0.5|x| + 0.866|z| = %.3f > %.3f)"
				% [id, float(worst["flat"]), APOTHEM])


func test_03_base_height_and_triangle_budget() -> void:
	for id: String in _tower_ids():
		var mesh: ArrayMesh = _AuthoredTowerModels.get_base(id).get("mesh") as ArrayMesh
		assert(mesh != null, "'%s' has no baked base mesh" % id)
		assert(mesh.get_aabb().size.y <= MAX_HEIGHT,
			"'%s' base is %.2f tall, over the %.2f tower ceiling"
				% [id, mesh.get_aabb().size.y, MAX_HEIGHT])
		var tris: int = 0
		for s: int in range(mesh.get_surface_count()):
			tris += int(mesh.surface_get_array_index_len(s) / 3)
		assert(tris < MAX_TRIANGLES,
			"'%s' base has %d triangles, budget is < %d" % [id, tris, MAX_TRIANGLES])


## The albedo + derived normal + ORM, read THROUGH the registry so a hardcoded path cannot stay green
## against a retired model take.
func test_04_surface_stack_is_wired() -> void:
	for id: String in _tower_ids():
		var mat: StandardMaterial3D = _AuthoredTowerModels.get_base(id).get("material") as StandardMaterial3D
		assert(mat != null, "'%s' has no material" % id)
		assert(mat.albedo_texture != null, "'%s' has no albedo texture" % id)
		assert(mat.normal_enabled and mat.normal_texture != null,
			"'%s' has no derived normal map -- the tower renders flat" % id)
		assert(mat.roughness_texture != null, "'%s' has no derived ORM map" % id)
		assert(mat.metallic <= 0.10,
			"'%s' is metallic %.2f; main.tscn has no reflection source, so metal renders black"
				% [id, mat.metallic])


## Every module must load, and the state it produces (base + module) must still fit: inside the hex
## and under the cap. A module is added to the emplacement, never a replacement for it.
func test_05_every_module_loads_and_the_state_still_fits() -> void:
	for id: String in _tower_ids():
		var base: Dictionary = _AuthoredTowerModels.get_base(id)
		var mod_ids: Array = _AuthoredTowerModels.get_module_ids(id)
		assert(not mod_ids.is_empty(), "'%s' registers no upgrade modules" % id)
		for node_id: String in mod_ids:
			var mod: Dictionary = _AuthoredTowerModels.get_module(id, node_id)
			assert(not mod.is_empty(), "'%s/%s' module did not load" % [id, node_id])
			var mm: ArrayMesh = mod.get("mesh") as ArrayMesh
			assert(mm != null, "'%s/%s' has no baked mesh" % [id, node_id])
			var box: AABB = (base.get("mesh") as ArrayMesh).get_aabb().merge(mm.get_aabb())
			assert(box.position.y + box.size.y <= MAX_HEIGHT,
				"'%s/%s' state stands %.2f tall, over the %.2f ceiling"
					% [id, node_id, box.position.y + box.size.y, MAX_HEIGHT])
			var worst: Dictionary = _worst_edge(mm)
			assert(float(worst["x"]) <= APOTHEM,
				"'%s/%s' reaches x = %.3f, past the hex flat at %.3f"
					% [id, node_id, float(worst["x"]), APOTHEM])
			assert(float(worst["flat"]) <= APOTHEM,
				"'%s/%s' crosses a 60-degree hex flat (%.3f > %.3f)"
					% [id, node_id, float(worst["flat"]), APOTHEM])


## The authored stack and the procedural stack are exclusive: when a tower has an authored base the
## placeholder meshes must be hidden, not blended underneath it.
func test_06_authored_and_procedural_stacks_are_exclusive() -> void:
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(_instance(REF_TOWER, [], _UpgradeNode.Branch.SHARED), null)
	assert(view._authored_base.visible, "The authored base must be visible for '%s'" % REF_TOWER)
	assert(not view._base_mesh.visible and not view._top_mesh.visible,
		"The procedural base/accent must be HIDDEN when the authored base is in use")
	remove_child(view)
	view.free()


## Visibility is read off the instance's OWNED upgrade node ids, so a tower can never show a module it
## has not bought — the case the exclusive T3 fork makes load-bearing.
func test_07_only_owned_modules_are_visible() -> void:
	var view: TowerView = _TowerView.new()
	add_child(view)
	var cases: Array = [
		[[], _UpgradeNode.Branch.SHARED],
		[["rapid_cycling"], _UpgradeNode.Branch.SHARED],
		[["rapid_cycling", "whispering_nails"], _UpgradeNode.Branch.REVEALED],
		[["rapid_cycling", "nails_that_remember"], _UpgradeNode.Branch.REVEALED],
		[["rapid_cycling", "drone_feeder", "pneumatic_belt_rig"], _UpgradeNode.Branch.RIGGED],
		[["rapid_cycling", "nail_of_accounting", "the_audit_comes_due"], _UpgradeNode.Branch.RITE],
	]
	for c: Array in cases:
		var owned: Array = c[0] as Array
		view.setup(_instance(REF_TOWER, owned, int(c[1])), null)
		for node_id: String in _AuthoredTowerModels.get_module_ids(REF_TOWER):
			var mi: MeshInstance3D = view._module_nodes.get(node_id) as MeshInstance3D
			if owned.has(node_id):
				assert(mi != null, "'%s' is owned but was never mounted" % node_id)
				assert(mi.visible, "'%s' is owned but is not visible" % node_id)
			else:
				assert(mi == null or not mi.visible,
					"'%s' is NOT owned but is visible" % node_id)
	remove_child(view)
	view.free()


## The branch colour must still be readable on an authored tower (the procedural path tints its whole
## accent mesh, which an authored tower cannot do without bleeding the shared material).
func test_08_branch_marker_follows_the_branch() -> void:
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(_instance(REF_TOWER, [], _UpgradeNode.Branch.SHARED), null)
	assert(not view._branch_ring.visible, "An unbranched tower must show no branch ring")
	view.setup(_instance(REF_TOWER, ["rapid_cycling", "whispering_nails"], _UpgradeNode.Branch.REVEALED), null)
	assert(view._branch_ring.visible, "A branched tower must show its branch ring")
	remove_child(view)
	view.free()


## The build ghost previews the thing that actually gets built.
func test_09_ghost_mesh_uses_the_authored_base() -> void:
	for id: String in _tower_ids():
		var ghost: ArrayMesh = _PlaceholderModels.get_tower_ghost_mesh(id)
		var authored: ArrayMesh = _AuthoredTowerModels.get_base(id).get("mesh") as ArrayMesh
		assert(ghost != null and ghost.get_surface_count() > 0, "'%s' has no ghost mesh" % id)
		assert(ghost == authored, "'%s' ghost is not the authored base" % id)


## Aiming rotates the WHOLE emplacement (the authored base is one baked mesh), so every state must fit
## inside its hex at ANY heading. Base + all modules is a superset of every reachable state, so it is
## the bound, and it is measured on the real vertices rather than the AABB envelope.
func test_10_every_state_stays_in_one_hex_at_any_heading() -> void:
	for id: String in _tower_ids():
		var meshes: Array = [_AuthoredTowerModels.get_base(id).get("mesh")]
		for node_id: String in _AuthoredTowerModels.get_module_ids(id):
			var mod: Dictionary = _AuthoredTowerModels.get_module(id, node_id)
			assert(not mod.is_empty(), "'%s/%s' module did not load" % [id, node_id])
			meshes.append(mod.get("mesh"))
		var r: float = _max_radius(meshes)
		assert(r <= APOTHEM,
			"'%s' reaches %.3f from its centre, so aiming could swing it into a neighbouring hex (%.3f)"
				% [id, r, APOTHEM])


## Aiming, end to end: the registry's MEASURED muzzle bearing -> TowerView's yaw -> the ENGINE's own
## rotation of the model's real muzzle vector. It does not restate the formula, so a sign error in it
## cannot pass.
func test_11_aim_trains_the_muzzle_onto_the_target() -> void:
	assert(_AuthoredTowerModels.has_aim(REF_TOWER), "'%s' must register an aim bearing" % REF_TOWER)
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(_instance(REF_TOWER, [], _UpgradeNode.Branch.SHARED), null)
	assert(view._aim_enabled, "'%s' has a bearing, so its view must have aim enabled" % REF_TOWER)

	var a: float = _measured_muzzle_rad(REF_TOWER)
	var registered: float = deg_to_rad(_AuthoredTowerModels.get_aim_forward_deg(REF_TOWER))
	assert(absf(wrapf(a - registered, -PI, PI)) < 0.35,
		"'%s' muzzle measures %.1f deg but the registry says %.1f -- re-measure aim_forward_deg"
			% [REF_TOWER, rad_to_deg(a), rad_to_deg(registered)])

	for t: Vector2 in [Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.6, -0.8)]:
		view.set_aim_world_position(view.global_position + Vector3(t.x, 0.0, t.y) * 4.0)
		view.update_combat_status(10.0)   # long enough to snap, whatever the turn rate is
		var muzzle: Vector3 = Basis(Vector3.UP, view.get_aim_yaw()) * Vector3(cos(a), 0.0, sin(a))
		var got: float = atan2(muzzle.z, muzzle.x)
		var want: float = atan2(t.y, t.x)
		assert(absf(wrapf(got - want, -PI, PI)) < 0.02,
			"aiming at %.0f deg left the muzzle at %.0f deg" % [rad_to_deg(want), rad_to_deg(got)])
	remove_child(view)
	view.free()


## The turn is ANIMATED and rate-limited, not a snap -- and it takes the short way round.
func test_12_aim_turns_progressively_and_by_the_short_way() -> void:
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(_instance(REF_TOWER, [], _UpgradeNode.Branch.SHARED), null)
	view.set_aim_world_position(view.global_position + Vector3(4.0, 0.0, 0.0))
	view.update_combat_status(10.0)
	var start: float = view.get_aim_yaw()

	view.set_aim_world_position(view.global_position + Vector3(-4.0, 0.0, 0.0))
	view.update_combat_status(0.1)
	var moved: float = absf(wrapf(view.get_aim_yaw() - start, -PI, PI))
	assert(moved > 0.05, "the emplacement must move when re-aimed at a different bearing")
	assert(moved < PI - 0.2,
		"a half-turn must not be instant: one 0.1 s step moved %.0f deg" % rad_to_deg(moved))
	assert(absf(moved - deg_to_rad(TowerView.AIM_TURN_RATE_DEG) * 0.1) < 0.05,
		"one 0.1 s step should be ~%.0f deg, got %.1f"
			% [TowerView.AIM_TURN_RATE_DEG * 0.1, rad_to_deg(moved)])

	view.update_combat_status(5.0)
	var a: float = _measured_muzzle_rad(REF_TOWER)
	var muzzle: Vector3 = Basis(Vector3.UP, view.get_aim_yaw()) * Vector3(cos(a), 0.0, sin(a))
	assert(absf(wrapf(atan2(muzzle.z, muzzle.x) - PI, -PI, PI)) < 0.02,
		"the turn must finish on the goal bearing")
	remove_child(view)
	view.free()


## A tower with no registered bearing never rotates: most of the roster has no barrel to point (a tithe
## box, a ritual circle), and the ten towers not yet authored still render procedurally.
func test_13_towers_without_a_bearing_never_rotate() -> void:
	assert(not _AuthoredTowerModels.has_aim("tithe_box"), "tithe_box must not be marked as aiming")
	var td: TowerData = load("res://data/towers/tithe_box.tres") as TowerData
	assert(td != null, "could not load the tithe_box TowerData")
	var inst := _TowerInstance.new(1, td, Vector2i.ZERO) as TowerInstance
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(inst, null)
	assert(not view._aim_enabled, "a tower with no bearing must not have aim enabled")
	view.set_aim_world_position(view.global_position + Vector3(5.0, 0.0, 0.0))
	view.update_combat_status(5.0)
	assert(is_equal_approx(view.get_aim_yaw(), 0.0), "an aimless tower must stay as placed")
	remove_child(view)
	view.free()


# --- helpers -----------------------------------------------------------------

func _instance(tower_id: String, owned: Array, branch: int) -> TowerInstance:
	var td: TowerData = load("res://data/towers/%s.tres" % tower_id) as TowerData
	assert(td != null, "could not load TowerData for '%s'" % tower_id)
	var inst := _TowerInstance.new(1, td, Vector2i.ZERO) as TowerInstance
	inst.unlocked_upgrade_ids = []
	for n: String in owned:
		inst.unlocked_upgrade_ids.append(n)
	inst.tier = 4 if not owned.is_empty() else 1
	inst.branch = branch
	return inst


## Worst edge reach of a baked mesh against a pointy-top hex centered on the origin (corners on +/-z
## at radius 1.0, flats facing +/-x at 0.866): |x| <= 0.866 and 0.5|x| + 0.866|z| <= 0.866.
func _worst_edge(mesh: Mesh) -> Dictionary:
	var worst_x: float = 0.0
	var worst_flat: float = 0.0
	for s: int in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			worst_x = maxf(worst_x, absf(v.x))
			worst_flat = maxf(worst_flat, 0.5 * absf(v.x) + 0.866 * absf(v.z))
	return {"x": worst_x, "flat": worst_flat}


## How far a set of baked meshes actually reaches from the tower's centre, over the REAL vertices.
func _max_radius(meshes: Array) -> float:
	var r: float = 0.0
	for m: Mesh in meshes:
		if m == null:
			continue
		for s: int in range(m.get_surface_count()):
			var verts: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				r = maxf(r, Vector2(v.x, v.z).length())
	return r


## The muzzle bearing MEASURED off the fitted mesh: the mean XZ direction of its topmost vertices.
## `aim_forward_deg` was derived this way, so re-measuring it here is what catches a re-taken model
## whose facing no longer matches the registered constant.
func _measured_muzzle_rad(tower_id: String) -> float:
	var mesh: ArrayMesh = _AuthoredTowerModels.get_base(tower_id).get("mesh") as ArrayMesh
	assert(mesh != null, "'%s' has no baked mesh to measure" % tower_id)
	var pts: Array = []
	for s: int in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			pts.append(v)
	pts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	var n: int = mini(400, pts.size())
	var sum := Vector2.ZERO
	for i: int in range(n):
		var v: Vector3 = pts[i]
		sum += Vector2(v.x, v.z)
	var mean: Vector2 = sum / float(n)
	return atan2(mean.y, mean.x)
