## Authored blocker guard.
##
## The Congregation's summoned blockers ship as authored GLBs -- one per upgrade branch, plus a
## spectral wraith for the Revealed T4 -- and are drawn by `TowerView`. Things that can silently break
## them:
##   * a GLB failing to load, so the token quietly reverts to the procedural cultist and nothing says so,
##   * the height normalization leaving a token floating, sunk, or the size of a prop,
##   * the surface stack unwiring, so the mob renders flat,
##   * a BRANCH losing its model, so one branch's flock looks like another's,
##   * the wraith losing its transparency, so a risen martyr just looks like one more cultist.
##
## These read the real assets THROUGH the registry, so a newly authored branch is covered the moment
## it is registered and a retired model take cannot stay green.
extends Node

const _AuthoredBlockerModels = preload("res://scripts/world/authored_blocker_models.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")
const _TowerView = preload("res://scripts/world/tower_view.gd")
const _TowerInstance = preload("res://scripts/towers/tower_instance.gd")

## The unit budget: `create-3d-asset` §2 -- "small (~0.5-0.6) so 60 units on one path still read".
const MIN_HEIGHT := 0.35
const MAX_HEIGHT := 0.70
const MAX_TRIANGLES := 60000


## Every branch the game can reach must be authored. The exclusive T3 fork means a real tower is ever
## only ONE of these, so a branch with no model would show another branch's flock.
func test_01_every_branch_loads() -> void:
	var branches: Array = [
		_UpgradeNode.Branch.SHARED,
		_UpgradeNode.Branch.REVEALED,
		_UpgradeNode.Branch.RIGGED,
		_UpgradeNode.Branch.RITE,
	]
	for b: int in branches:
		assert(_AuthoredBlockerModels.has_branch(b), "branch %d has no authored blocker" % b)
		var entry: Dictionary = _AuthoredBlockerModels.get_blocker(b)
		assert(not entry.is_empty(),
			"branch %d did not load (it would silently revert to the procedural token)" % b)
		assert(entry.get("mesh") != null, "branch %d produced no mesh" % b)
		assert(entry.get("material") != null, "branch %d produced no material" % b)


## Grounded at Y = 0, roughly centred, and sized as a UNIT rather than a prop.
func test_02_grounded_and_unit_scaled() -> void:
	for b: int in _AuthoredBlockerModels.branch_ids():
		var mesh: ArrayMesh = _AuthoredBlockerModels.get_blocker(b).get("mesh") as ArrayMesh
		assert(mesh != null, "branch %d has no baked mesh" % b)
		var box: AABB = mesh.get_aabb()
		assert(absf(box.position.y) <= 0.03,
			"branch %d sits at Y = %.3f, expected ~0 (grounded)" % [b, box.position.y])
		assert(box.size.y >= MIN_HEIGHT and box.size.y <= MAX_HEIGHT,
			"branch %d is %.3f tall, outside the %.2f-%.2f unit budget"
				% [b, box.size.y, MIN_HEIGHT, MAX_HEIGHT])
		var cx: float = absf(box.position.x + box.size.x * 0.5)
		var cz: float = absf(box.position.z + box.size.z * 0.5)
		assert(cx <= 0.15 and cz <= 0.15,
			"branch %d is not centred on its own origin (offset %.3f, %.3f)" % [b, cx, cz])


func test_03_triangle_budget() -> void:
	for b: int in _AuthoredBlockerModels.branch_ids():
		var mesh: ArrayMesh = _AuthoredBlockerModels.get_blocker(b).get("mesh") as ArrayMesh
		var tris: int = 0
		for s: int in range(mesh.get_surface_count()):
			tris += int(mesh.surface_get_array_index_len(s) / 3)
		assert(tris < MAX_TRIANGLES,
			"branch %d has %d triangles, budget is < %d" % [b, tris, MAX_TRIANGLES])


## The albedo + derived normal + ORM, read THROUGH the registry so a hardcoded path cannot stay green
## against a retired model take.
func test_04_surface_stack_is_wired() -> void:
	for b: int in _AuthoredBlockerModels.branch_ids():
		var mat: StandardMaterial3D = _AuthoredBlockerModels.get_blocker(b).get("material") as StandardMaterial3D
		assert(mat != null, "branch %d has no material" % b)
		assert(mat.albedo_texture != null, "branch %d has no albedo texture" % b)
		assert(mat.normal_enabled and mat.normal_texture != null,
			"branch %d has no derived normal map -- the mob renders flat" % b)
		assert(mat.roughness_texture != null, "branch %d has no derived ORM map" % b)
		assert(mat.metallic <= 0.10,
			"branch %d is metallic %.2f; main.tscn has no reflection source, so metal renders black"
				% [b, mat.metallic])


## The wraith must be TRANSLUCENT and UNSHADED. A ghost that renders as a lit solid is just one more
## cultist standing in the key light, which is the effect the token exists to avoid.
func test_05_ghost_token_is_spectral() -> void:
	var ghost: Dictionary = _AuthoredBlockerModels.get_ghost()
	assert(not ghost.is_empty(), "no martyr ghost token")
	var mat: StandardMaterial3D = ghost.get("material") as StandardMaterial3D
	assert(mat != null, "the ghost has no material")
	assert(mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "the ghost must be translucent")
	assert(mat.albedo_color.a < 0.9,
		"the ghost is %.2f opaque; it must read as spectral" % mat.albedo_color.a)
	assert(mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "the ghost must be unshaded")
	assert(mat.emission_enabled, "the ghost must be self-lit")
	var wraith: ArrayMesh = ghost.get("mesh") as ArrayMesh
	assert(wraith != null, "the ghost has no mesh")
	assert(wraith == _AuthoredBlockerModels.get_blocker(_UpgradeNode.Branch.REVEALED).get("mesh"),
		"the ghost must reuse the Revealed blocker's silhouette")


## The procedural token stays available for every branch: that fallback is what makes a broken asset a
## degradation rather than a disappearance.
func test_06_the_procedural_fallback_still_exists() -> void:
	for b: int in [0, 1, 2, 3]:
		var m: ArrayMesh = _PlaceholderModels.get_blocker_mesh(b)
		assert(m != null and m.get_surface_count() > 0, "no procedural blocker for branch %d" % b)


## End to end through the view: the authored mob is what gets drawn, and a live ghost gets a wraith
## token with its OWN material (a shared one would fade every ghost together).
func test_07_the_view_draws_the_authored_mobs() -> void:
	var td: TowerData = load("res://data/towers/the_congregation.tres") as TowerData
	assert(td != null, "could not load the_congregation TowerData")
	var inst := _TowerInstance.new(1, td, Vector2i.ZERO) as TowerInstance
	inst.branch = _UpgradeNode.Branch.RIGGED
	inst.tier = 4
	inst.active_blockers.append({
		"id": 1, "hp": 60.0, "max_hp": 60.0, "hex": Vector2i(1, 0), "engaged_unit_id": -1,
	})

	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(inst, null)
	view.update_combat_status(0.0)
	assert(view._blocker_container.get_child_count() == 1,
		"the view must draw one token per active blocker, got %d"
			% view._blocker_container.get_child_count())
	var token: MeshInstance3D = view._blocker_container.get_child(0) as MeshInstance3D
	assert(token != null and token.mesh != null, "the blocker token has no mesh")
	assert(token.mesh == _AuthoredBlockerModels.get_blocker(_UpgradeNode.Branch.RIGGED).get("mesh"),
		"the blocker must use the authored Rigged mob, not the procedural token")

	inst.active_ghosts.append({"remaining": 5.0, "dps": 10.0, "hex": Vector2i(1, 0)})
	view.update_combat_status(0.0)
	assert(view._ghost_container.get_child_count() == 1, "a live ghost must get a wraith token")
	var wraith: MeshInstance3D = view._ghost_container.get_child(0) as MeshInstance3D
	var wmat: StandardMaterial3D = wraith.material_override as StandardMaterial3D
	assert(wmat != null and wmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA,
		"the wraith token must be translucent")
	assert(wmat != (_AuthoredBlockerModels.get_ghost().get("material") as Material),
		"each wraith needs its OWN material, or one fade fades them all")

	inst.active_ghosts.clear()
	view.update_combat_status(0.0)
	assert(view._ghost_container.get_child_count() == 0, "an expired ghost must remove its token")
	remove_child(view)
	view.free()
