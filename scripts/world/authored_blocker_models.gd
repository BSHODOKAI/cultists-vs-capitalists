## AuthoredBlockerModels
##
## Authored (image-to-3D) models for The Congregation's summoned BLOCKERS -- the mobs that stand on
## the path hex and body-block the lane -- one model per tower BRANCH, plus the spectral GHOST a
## fallen blocker becomes under `martyrs_chorus` (which had NO visual at all before this).
##
## A blocker is a UNIT, not a hex occupant: it is normalized by HEIGHT alone and grounded at Y = 0,
## never fitted to the hex apothem, because several stand shoulder to shoulder on one path hex. That
## still goes through [code]AuthoredTileModels.fit_into_hex[/code] with `fit_radius = 0.0` (the width
## term disabled), so "grounded, centred, one uniform scale" keeps exactly ONE definition in this
## project rather than a second one here.
##
## The procedural [PlaceholderModels] blocker is ALWAYS the fallback: a missing or broken GLB logs an
## error and the caller keeps drawing the procedural token, so a bad asset degrades instead of
## vanishing.
class_name AuthoredBlockerModels
extends RefCounted

const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")

## World height of a summoned blocker. Matches the procedural token it replaces (~0.55), which is the
## unit budget `create-3d-asset` §2 states: "keep small (~0.5-0.6) so 60 units on one path still read".
const BLOCKER_HEIGHT := 0.55

## The martyr wraith: the REVEALED silhouette made translucent, unshaded and self-lit, so a ghost
## GLOWS rather than reading as another lit solid. `TowerView` duplicates this material per token
## because the alpha is animated per ghost.
const GHOST_COLOR := Color(0.64, 0.46, 0.98)
const GHOST_ALPHA := 0.50
const GHOST_EMISSION := 0.9

## branch -> { glb, albedo, normal, orm }.
##
## Keys are [code]UpgradeNode.Branch[/code] values: 0 SHARED, 1 REVEALED, 2 RIGGED, 3 RITE. Every
## branch the game can reach is authored -- including RITE, which had no look of its own in the
## procedural set (branch 3 fell through to the base colours).
##
## NO `yaw` key: a blocker is a STATIONARY display token, not an enemy that turns to face its travel,
## so it is built to be READ by the fixed game camera. The generator's Blender -Y front lands on Godot
## +Z, which is the camera side, so yaw 0.0 already presents every blocker's front to the player.
const BRANCHES: Dictionary = {
	0: {
		"glb": "res://assets/generated/models/blocker_congregation_shared.glb",
		"albedo": "res://assets/generated/models/blocker_congregation_shared_texture_20250901.png",
		"normal": "res://assets/generated/models/blocker_congregation_shared_normal.png",
		"orm": "res://assets/generated/models/blocker_congregation_shared_orm.png",
	},
	1: {
		"glb": "res://assets/generated/models/blocker_congregation_revealed.glb",
		"albedo": "res://assets/generated/models/blocker_congregation_revealed_texture_20250901.png",
		"normal": "res://assets/generated/models/blocker_congregation_revealed_normal.png",
		"orm": "res://assets/generated/models/blocker_congregation_revealed_orm.png",
	},
	2: {
		"glb": "res://assets/generated/models/blocker_congregation_rigged.glb",
		"albedo": "res://assets/generated/models/blocker_congregation_rigged_texture_20250901.png",
		"normal": "res://assets/generated/models/blocker_congregation_rigged_normal.png",
		"orm": "res://assets/generated/models/blocker_congregation_rigged_orm.png",
	},
	3: {
		"glb": "res://assets/generated/models/blocker_congregation_rite.glb",
		"albedo": "res://assets/generated/models/blocker_congregation_rite_texture_20250901.png",
		"normal": "res://assets/generated/models/blocker_congregation_rite_normal.png",
		"orm": "res://assets/generated/models/blocker_congregation_rite_orm.png",
	},
}

## branch -> { mesh, material, height }. Filled lazily; `clear_cache()` empties it.
static var _cache: Dictionary = {}
static var _ghost_cache: Dictionary = {}
static var _ghost_built: bool = false


static func clear_cache() -> void:
	_cache.clear()
	_ghost_cache.clear()
	_ghost_built = false


static func has_branch(branch: int) -> bool:
	return BRANCHES.has(branch)


static func branch_ids() -> Array:
	return BRANCHES.keys()


## The authored blocker for a branch, or {} when there is none (the caller then keeps the procedural
## token). Returns { mesh: ArrayMesh, material: Material, height: float }.
static func get_blocker(branch: int) -> Dictionary:
	if not BRANCHES.has(branch):
		return {}
	if not _cache.has(branch):
		_cache[branch] = _build(int(branch))
	return _cache[branch] as Dictionary


## The martyr wraith token: { mesh, material, height }. The material is a TEMPLATE -- duplicate it per
## token before animating the alpha, or every ghost on the board fades together. {} when the Revealed
## blocker is not authored.
static func get_ghost() -> Dictionary:
	if not _ghost_built:
		_ghost_built = true
		_ghost_cache = _build_ghost()
	return _ghost_cache


static func _build(branch: int) -> Dictionary:
	var cfg: Dictionary = BRANCHES[branch] as Dictionary
	var loaded: Dictionary = _load_parts(String(cfg.get("glb", "")))
	var parts: Array = loaded.get("parts", []) as Array
	if parts.is_empty():
		_free_parts(loaded)
		push_error("AuthoredBlockerModels: branch %d has no mesh instances -- keeping the procedural blocker." % branch)
		return {}
	var bounds: AABB = _bounds_of(parts)
	if bounds.size.y <= 0.0001:
		_free_parts(loaded)
		push_error("AuthoredBlockerModels: branch %d has no height -- keeping the procedural blocker." % branch)
		return {}
	# fit_radius 0.0 disables the width term: a blocker is sized by height alone.
	var fit: Dictionary = _AuthoredTileModels.fit_into_hex(parts, BLOCKER_HEIGHT, 0.0, 0.0)
	var mat: Material = _build_material(cfg, "branch %d" % branch)
	var mesh: ArrayMesh = _AuthoredTileModels.bake_parts(parts, fit["xform"] as Transform3D, mat)
	_free_parts(loaded)
	if mesh.get_surface_count() == 0:
		push_error("AuthoredBlockerModels: branch %d produced no surfaces -- keeping the procedural blocker." % branch)
		return {}
	print("[AuthoredBlockerModels] branch %d: %d tris, source size %s -> scaled x%.3f to h=%.3f" % [
		branch, _tri_count(mesh), str(bounds.size), float(fit["scale"]), mesh.get_aabb().size.y])
	return {"mesh": mesh, "material": mat, "height": mesh.get_aabb().size.y}


static func _build_ghost() -> Dictionary:
	var wraith: Dictionary = get_blocker(1)
	if wraith.is_empty():
		push_warning("AuthoredBlockerModels: no Revealed blocker authored, so no martyr ghost token.")
		return {}
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(GHOST_COLOR.r, GHOST_COLOR.g, GHOST_COLOR.b, GHOST_ALPHA)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Unshaded + emissive: a wraith should read as a glow, not as a figure standing in the key light.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = GHOST_COLOR
	mat.emission_energy_multiplier = GHOST_EMISSION
	return {"mesh": wraith["mesh"], "material": mat, "height": float(wraith.get("height", BLOCKER_HEIGHT))}


# --- helpers (the same contract as AuthoredTowerModels) ------------------------------------

## Instantiates the GLB and collects every mesh instance with its transform chain composed by hand (a
## node NOT in the tree reports an identity global_transform). The caller MUST call [_free_parts] once
## baking is done -- a [Node] is not reference-counted, so an instantiated scene that is never freed
## leaks its whole tree.
static func _load_parts(glb_path: String) -> Dictionary:
	if glb_path.is_empty() or not ResourceLoader.exists(glb_path):
		if not glb_path.is_empty():
			push_error("AuthoredBlockerModels: missing GLB '%s'." % glb_path)
		return {"root": null, "parts": []}
	var packed: PackedScene = load(glb_path) as PackedScene
	if packed == null:
		push_error("AuthoredBlockerModels: '%s' is not a PackedScene." % glb_path)
		return {"root": null, "parts": []}
	var root: Node = packed.instantiate()
	var out: Array = []
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0]
		var xf: Transform3D = entry[1] as Transform3D
		if n is Node3D:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			out.append({"node": n, "xform": xf})
		for c: Node in n.get_children():
			stack.append([c, xf])
	return {"root": root, "parts": out}


static func _free_parts(loaded: Dictionary) -> void:
	var root: Node = loaded.get("root") as Node
	if is_instance_valid(root):
		root.free()


static func _bounds_of(parts: Array) -> AABB:
	var box := AABB()
	var first := true
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var sub: AABB = (e["xform"] as Transform3D) * mi.mesh.get_aabb()
		box = sub if first else box.merge(sub)
		first = false
	return box


## The same material contract as [AuthoredTowerModels._build_material]: albedo + derived normal + ORM,
## and metallic 0 because `main.tscn` has no reflection source (a metallic surface renders black).
static func _build_material(cfg: Dictionary, tag: String) -> Material:
	var albedo_path: String = String(cfg.get("albedo", ""))
	if albedo_path.is_empty() or not ResourceLoader.exists(albedo_path):
		push_warning("AuthoredBlockerModels: '%s' has no albedo; using the model's own materials." % tag)
		return null
	var mat := StandardMaterial3D.new()
	# See AuthoredTileModels._build_material: anisotropy is opt-in per material in Godot 4, and the
	# project-level level alone would leave every blocker's texture soft at this camera pitch.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = load(albedo_path) as Texture2D
	mat.albedo_color = Color.WHITE
	var normal_path: String = String(cfg.get("normal", ""))
	if not normal_path.is_empty() and ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = 1.0
	var orm_path: String = String(cfg.get("orm", ""))
	if not orm_path.is_empty() and ResourceLoader.exists(orm_path):
		mat.roughness_texture = load(orm_path) as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.metallic = 0.0
	mat.roughness = 1.0
	return mat


static func _tri_count(mesh: Mesh) -> int:
	var tris: int = 0
	for si: int in range(mesh.get_surface_count()):
		tris += int(mesh.surface_get_array_index_len(si) / 3)
	return tris
