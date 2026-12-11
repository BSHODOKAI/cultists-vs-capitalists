## AuthoredTowerModels
##
## Registry + load-time fitting for AI-authored (image-to-3D) cult towers.
##
## A tower is TWO kinds of asset:
##   * ONE **base** GLB — the T1 emplacement, fitted into its hex exactly like a terrain tile or the
##     Sanctum (reusing [code]AuthoredTileModels.fit_into_hex[/code] / [code]bake_parts[/code], so
##     "fits in one hex" keeps exactly ONE definition in this project).
##   * a **module** GLB per upgrade node, mounted at an authored anchor. The tower is literally the
##     same emplacement with a thing bolted on, which is both what the design asks for (upgrades
##     BUILD ON the base model) and what the cult's vocabulary is (it ropes salvage onto what it
##     found). A module carries its own mounting bracket so it reads as clamped on, not floating.
##
## Visibility is driven by the instance's own [code]unlocked_upgrade_ids[/code] — the data — never by
## tier/branch arithmetic, so the model can never drift from what the tower actually owns.
##
## Anchors live in the tower's FITTED local space (grounded at Y = 0, centred on the hex, base height
## = [code]target_height[/code]), so a re-take of the raw GLB does not invalidate them by scale.
##
## Falls back LOUDLY and leaves the procedural [PlaceholderModels] tower in place when an asset is
## missing, so a broken asset degrades instead of vanishing.
class_name AuthoredTowerModels
extends RefCounted

const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")

## Per-tower entry. `target_height` is the T1 base height; `fit_radius` caps the model's XZ bounding
## circle against the hex inradius (0.866, pulled in a hair). A module's `height` is its desired world
## height — its own scale is DERIVED from that, so a re-taken module GLB cannot arrive at the wrong
## size. `at` / `yaw` place it; the module's own base-centre is what lands on `at`.
const TOWERS: Dictionary = {
	"hexed_nail_gun": {
		"glb": "res://assets/generated/models/tower_hexed_nail_gun.glb",
		"albedo": "res://assets/generated/models/tower_hexed_nail_gun_texture_20250901.png",
		"normal": "res://assets/generated/models/tower_hexed_nail_gun_normal.png",
		"orm": "res://assets/generated/models/tower_hexed_nail_gun_orm.png",
		"target_height": 1.00,
		"fit_radius": 0.83,
		"yaw": 0.7853981634,
		## The MUZZLE bearing in the tower's FITTED local space, degrees, in the atan2(z, x) convention.
		## MEASURED off the fitted mesh (the mean XZ direction of its topmost vertices), never guessed
		## -- see the create-tower-asset skill's height-band profile. Omit the key entirely for a tower
		## with no front to point (a tithe box, a ritual circle): it then never rotates.
		"aim_forward_deg": 141.8,
		"modules": {
			"rapid_cycling": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_rapid_cycling.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_rapid_cycling_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_rapid_cycling_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_rapid_cycling_orm.png",
				"height": 0.34, "at": Vector3(0.0, 0.58, 0.24), "yaw": 0.0,
			},
			"whispering_nails": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_whispering_nails.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_whispering_nails_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_whispering_nails_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_whispering_nails_orm.png",
				"height": 0.38, "at": Vector3(-0.32, 0.68, 0.06), "yaw": 0.7853981634,
			},
			"nails_that_remember": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_nails_that_remember.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_nails_that_remember_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_nails_that_remember_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_nails_that_remember_orm.png",
				"height": 0.46, "at": Vector3(-0.34, 0.74, -0.12), "yaw": 0.7853981634,
			},
			"drone_feeder": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_drone_feeder.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_drone_feeder_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_drone_feeder_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_drone_feeder_orm.png",
				"height": 0.38, "at": Vector3(0.10, 0.72, -0.04), "yaw": 0.7853981634,
			},
			"pneumatic_belt_rig": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_pneumatic_belt_rig.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_pneumatic_belt_rig_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_pneumatic_belt_rig_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_pneumatic_belt_rig_orm.png",
				"height": 0.50, "at": Vector3(0.30, 0.58, 0.22), "yaw": 0.7853981634,
			},
			"nail_of_accounting": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_nail_of_accounting.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_nail_of_accounting_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_nail_of_accounting_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_nail_of_accounting_orm.png",
				"height": 0.40, "at": Vector3(0.16, 0.40, 0.34), "yaw": 0.7853981634,
			},
			"the_audit_comes_due": {
				"glb": "res://assets/generated/models/tower_hexed_nail_gun_the_audit_comes_due.glb",
				"albedo": "res://assets/generated/models/tower_hexed_nail_gun_the_audit_comes_due_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_hexed_nail_gun_the_audit_comes_due_normal.png",
				"orm": "res://assets/generated/models/tower_hexed_nail_gun_the_audit_comes_due_orm.png",
				"height": 0.48, "at": Vector3(-0.30, 0.66, 0.20), "yaw": 0.7853981634,
			},
		},
	},
	"chanting_choir": {
		"glb": "res://assets/generated/models/tower_chanting_choir.glb",
		"albedo": "res://assets/generated/models/tower_chanting_choir_texture_20250901.png",
		"normal": "res://assets/generated/models/tower_chanting_choir_normal.png",
		"orm": "res://assets/generated/models/tower_chanting_choir_orm.png",
		"target_height": 1.00,
		"fit_radius": 0.83,
		"yaw": 0.7853981634,
		## NO `aim_forward_deg`: the choir never rotates. Its emitter is a CLUSTER of horns aimed at
		## several bearings at once and the base is a RING of choristers, so there is no single muzzle to
		## train onto a target -- and turning a ring of figures would read as the crowd sliding around
		## the hex. Same reason the tithe box and the ritual circle have none.
		##
		## The member figures are the model's own readout of the tower's data: the base ships THREE
		## choristers (`chanting_choir.tres` `starting_members = 3`) and the nodes that add members ship
		## their own, so the choir a player can count is the choir the damage is computed from
		## (3 -> 5 on `deeper_harmony`, 6 -> 7 across the Rite branch).
		##
		## Four of these module takes are the `*_2` retakes (the first takes were wrong: cream robes on
		## the two extra choristers, a bell baked lying on its side, and two Rite modules that shipped
		## the ledger alone with no chorister). The unsuffixed originals were superseded and REMOVED --
		## see `graphics_generation/towers/README.md`.
		"modules": {
			"deeper_harmony": {
				"glb": "res://assets/generated/models/tower_chanting_choir_deeper_harmony_2.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_deeper_harmony_2_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_deeper_harmony_2_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_deeper_harmony_2_orm.png",
				"height": 0.58, "at": Vector3(0.30, 0.0, 0.30), "yaw": 0.7853981634,
			},
			"dissonant_hymn": {
				"glb": "res://assets/generated/models/tower_chanting_choir_dissonant_hymn_2.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_dissonant_hymn_2_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_dissonant_hymn_2_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_dissonant_hymn_2_orm.png",
				"height": 0.38, "at": Vector3(0.23, 0.40, -0.08), "yaw": 1.6455896931,
			},
			"the_unspoken_verse": {
				"glb": "res://assets/generated/models/tower_chanting_choir_the_unspoken_verse.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_the_unspoken_verse_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_the_unspoken_verse_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_the_unspoken_verse_orm.png",
				"height": 0.46, "at": Vector3(-0.28, 0.54, 0.06), "yaw": 4.7298422729,
			},
			"bullhorn_array": {
				"glb": "res://assets/generated/models/tower_chanting_choir_bullhorn_array.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_bullhorn_array_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_bullhorn_array_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_bullhorn_array_orm.png",
				"height": 0.40, "at": Vector3(-0.26, 0.50, -0.22), "yaw": 3.0543261909,
			},
			"jammer_choir": {
				"glb": "res://assets/generated/models/tower_chanting_choir_jammer_choir.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_jammer_choir_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_jammer_choir_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_jammer_choir_orm.png",
				"height": 0.52, "at": Vector3(0.26, 0.72, -0.16), "yaw": 1.3788101091,
			},
			"the_song_is_billed": {
				"glb": "res://assets/generated/models/tower_chanting_choir_the_song_is_billed_2.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_the_song_is_billed_2_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_the_song_is_billed_2_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_the_song_is_billed_2_orm.png",
				"height": 0.55, "at": Vector3(-0.32, 0.0, 0.26), "yaw": 3.9793506945,
			},
			"unspoken_receipts": {
				"glb": "res://assets/generated/models/tower_chanting_choir_unspoken_receipts_2.glb",
				"albedo": "res://assets/generated/models/tower_chanting_choir_unspoken_receipts_2_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_chanting_choir_unspoken_receipts_2_normal.png",
				"orm": "res://assets/generated/models/tower_chanting_choir_unspoken_receipts_2_orm.png",
				"height": 0.55, "at": Vector3(0.34, 0.0, 0.24), "yaw": 5.7168147086,
			},
		},
	},
	"the_congregation": {
		"glb": "res://assets/generated/models/tower_the_congregation.glb",
		"albedo": "res://assets/generated/models/tower_the_congregation_texture_20250901.png",
		"normal": "res://assets/generated/models/tower_the_congregation_normal.png",
		"orm": "res://assets/generated/models/tower_the_congregation_orm.png",
		"target_height": 1.00,
		"fit_radius": 0.83,
		"yaw": 0.7853981634,
		## NO `aim_forward_deg`: there is no muzzle. The tower has no weapon -- the preacher's raised
		## arms are not a barrel, and rotating a ring of kneeling figures would read as the crowd sliding
		## around the hex.
		##
		## The flock's POSTURE is the branch's readout: the RIGGED branch's module adds four cultists
		## STANDING (a picket line is people on their feet), while Revealed and Rite keep the kneeling
		## ring. See `graphics_generation/concepts/towers/the_congregation/README.md`.
		"modules": {
			"bigger_flock": {
				"glb": "res://assets/generated/models/tower_the_congregation_bigger_flock.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_bigger_flock_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_bigger_flock_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_bigger_flock_orm.png",
				"height": 0.50, "at": Vector3(0.50, 0.0, -0.03), "yaw": 1.5708,
			},
			"devoted": {
				"glb": "res://assets/generated/models/tower_the_congregation_devoted.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_devoted_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_devoted_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_devoted_orm.png",
				"height": 0.30, "at": Vector3(0.02, 0.40, -0.52), "yaw": 3.1416,
			},
			"martyrs_chorus": {
				"glb": "res://assets/generated/models/tower_the_congregation_martyrs_chorus.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_martyrs_chorus_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_martyrs_chorus_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_martyrs_chorus_orm.png",
				"height": 0.90, "at": Vector3(-0.43, 0.0, 0.25), "yaw": 5.0,
			},
			"picket_line": {
				"glb": "res://assets/generated/models/tower_the_congregation_picket_line.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_picket_line_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_picket_line_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_picket_line_orm.png",
				"height": 0.60, "at": Vector3(0.40, 0.0, 0.40), "yaw": 0.7854,
			},
			"union_strike": {
				"glb": "res://assets/generated/models/tower_the_congregation_union_strike.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_union_strike_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_union_strike_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_union_strike_orm.png",
				"height": 1.00, "at": Vector3(-0.08, 0.0, 0.47), "yaw": 0.0,
			},
			"paid_in_flesh": {
				"glb": "res://assets/generated/models/tower_the_congregation_paid_in_flesh.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_paid_in_flesh_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_paid_in_flesh_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_paid_in_flesh_orm.png",
				"height": 0.48, "at": Vector3(-0.26, 0.0, 0.45), "yaw": 0.7854,
			},
			"audit_of_the_flock": {
				"glb": "res://assets/generated/models/tower_the_congregation_audit_of_the_flock.glb",
				"albedo": "res://assets/generated/models/tower_the_congregation_audit_of_the_flock_texture_20250901.png",
				"normal": "res://assets/generated/models/tower_the_congregation_audit_of_the_flock_normal.png",
				"orm": "res://assets/generated/models/tower_the_congregation_audit_of_the_flock_orm.png",
				"height": 0.52, "at": Vector3(0.36, 0.0, 0.27), "yaw": 0.7854,
			},
		},
	},
}

static var _base_cache: Dictionary = {}
static var _module_cache: Dictionary = {}


## True when this tower has an authored base registered (and worth trying to load).
static func has_tower(tower_id: String) -> bool:
	return TOWERS.has(tower_id)


## Builds every registered tower's base and module entries ONCE, at load.
##
## Same rule the terrain tiles follow (AuthoredTileModels.prewarm): a GLB is loaded, measured, baked
## into an ArrayMesh and materialised on FIRST USE -- and for a tower that first use is the frame the
## player ARMS the build ghost, because PlaceholderModels.get_tower_ghost_mesh() previews an authored
## tower as its real T1 base. Measured: the select frame cost ~59 ms before the bake and its texture
## uploads even started. Warming here puts the same work in the load, where a slow frame is a load.
##
## Deterministic order: sorted tower ids, base before its modules -- the same sequence every run.
static func prewarm() -> int:
	var keys: Array = TOWERS.keys()
	keys.sort()
	var built: int = 0
	for k: Variant in keys:
		var tower_id: String = String(k)
		if not (get_base(tower_id) as Dictionary).is_empty():
			built += 1
		var cfg: Dictionary = TOWERS[k] as Dictionary
		var mods: Dictionary = cfg.get("modules", {}) as Dictionary
		var mod_ids: Array = mods.keys()
		mod_ids.sort()
		for m: Variant in mod_ids:
			if not (get_module(tower_id, String(m)) as Dictionary).is_empty():
				built += 1
	return built


## The fitted T1 base: { mesh: ArrayMesh, material: Material, height: float, capped: bool }, or {}
## when unregistered or unreadable (the caller keeps the procedural tower and reports it).
static func get_base(tower_id: String) -> Dictionary:
	if _base_cache.has(tower_id):
		return _base_cache[tower_id] as Dictionary
	var cfg: Dictionary = TOWERS.get(tower_id, {}) as Dictionary
	var out: Dictionary = {}
	if not cfg.is_empty():
		out = _build_base(tower_id, cfg)
	_base_cache[tower_id] = out
	return out


## One mounted upgrade module: { mesh: ArrayMesh, material: Material, at: Vector3, yaw: float }, or {}.
static func get_module(tower_id: String, node_id: String) -> Dictionary:
	var key: String = "%s/%s" % [tower_id, node_id]
	if _module_cache.has(key):
		return _module_cache[key] as Dictionary
	var out: Dictionary = {}
	var cfg: Dictionary = TOWERS.get(tower_id, {}) as Dictionary
	var mods: Dictionary = cfg.get("modules", {}) as Dictionary
	if mods.has(node_id):
		out = _build_module(tower_id, node_id, mods[node_id] as Dictionary)
	_module_cache[key] = out
	return out


## Every upgrade node id this tower ships a module for.
static func get_module_ids(tower_id: String) -> Array:
	var cfg: Dictionary = TOWERS.get(tower_id, {}) as Dictionary
	var mods: Dictionary = cfg.get("modules", {}) as Dictionary
	return mods.keys()


## Path of the authored palette icon, or "" when none has been rendered yet.
static func get_icon_path(tower_id: String) -> String:
	var p: String = "res://assets/generated/icons/tower_%s.png" % tower_id
	return p if ResourceLoader.exists(p) else ""


## True when this tower has a front to train onto its target. A tower with no `aim_forward_deg` never
## rotates: most of the roster has no barrel (a tithe box, a ritual circle, an altar).
static func has_aim(tower_id: String) -> bool:
	return (TOWERS.get(tower_id, {}) as Dictionary).has("aim_forward_deg")


## The model's muzzle bearing in the tower's FITTED local space, in degrees (atan2(z, x)). Rotating the
## model root by `aim_forward_deg - target_bearing` points the muzzle at the target.
static func get_aim_forward_deg(tower_id: String) -> float:
	return float((TOWERS.get(tower_id, {}) as Dictionary).get("aim_forward_deg", 0.0))


# --- internals ---------------------------------------------------------------

static func _build_base(tower_id: String, cfg: Dictionary) -> Dictionary:
	var loaded: Dictionary = _load_parts(String(cfg.get("glb", "")))
	var parts: Array = loaded.get("parts", []) as Array
	if parts.is_empty():
		_free_parts(loaded)
		push_error("AuthoredTowerModels: '%s' base failed to load -- keeping the procedural tower." % tower_id)
		return {}
	var target_h: float = float(cfg.get("target_height", 1.0))
	var fit_r: float = float(cfg.get("fit_radius", 0.83))
	var fit: Dictionary = _AuthoredTileModels.fit_into_hex(parts, target_h, fit_r, float(cfg.get("yaw", 0.0)))
	var mat: Material = _build_material(cfg, tower_id)
	var mesh: ArrayMesh = _AuthoredTileModels.bake_parts(parts, fit["xform"] as Transform3D, mat)
	_free_parts(loaded)
	if mesh.get_surface_count() == 0:
		push_error("AuthoredTowerModels: '%s' base produced no surfaces." % tower_id)
		return {}
	var box: AABB = mesh.get_aabb()
	print("[AuthoredTowerModels] '%s' base: %.0f tris, height %.3f, half-diag %.3f, scale %.3f%s" % [
		tower_id, _tri_count(mesh), box.size.y,
		0.5 * sqrt(box.size.x * box.size.x + box.size.z * box.size.z),
		float(fit["scale"]), " (WIDTH-CAPPED)" if bool(fit["capped"]) else ""])
	return {"mesh": mesh, "material": mat, "height": box.size.y, "capped": bool(fit["capped"])}


static func _build_module(tower_id: String, node_id: String, cfg: Dictionary) -> Dictionary:
	var loaded: Dictionary = _load_parts(String(cfg.get("glb", "")))
	var parts: Array = loaded.get("parts", []) as Array
	if parts.is_empty():
		_free_parts(loaded)
		push_error("AuthoredTowerModels: '%s/%s' module failed to load." % [tower_id, node_id])
		return {}
	var bounds: AABB = _bounds_of(parts)
	if bounds.size.y <= 0.0001:
		_free_parts(loaded)
		push_error("AuthoredTowerModels: '%s/%s' module has no height." % [tower_id, node_id])
		return {}
	var s: float = float(cfg.get("height", 0.3)) / bounds.size.y
	# Land the module's own base-centre on the anchor: same recentre-and-ground rule as the base fit.
	var pivot := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var place: Transform3D = Transform3D(Basis(Vector3.UP, float(cfg.get("yaw", 0.0))).scaled(Vector3.ONE * s), Vector3.ZERO)
	place.origin = (cfg.get("at", Vector3.ZERO) as Vector3) - (place.basis * pivot)
	var mat: Material = _build_material(cfg, "%s/%s" % [tower_id, node_id])
	var mesh: ArrayMesh = _AuthoredTileModels.bake_parts(parts, place, mat)
	_free_parts(loaded)
	if mesh.get_surface_count() == 0:
		push_error("AuthoredTowerModels: '%s/%s' module produced no surfaces." % [tower_id, node_id])
		return {}
	return {"mesh": mesh, "material": mat, "at": cfg.get("at", Vector3.ZERO) as Vector3, "yaw": float(cfg.get("yaw", 0.0))}


## Instantiates the GLB and collects every mesh instance with its transform chain composed by hand (a
## node NOT in the tree reports an identity global_transform). Returns { root, parts }: the caller MUST
## call [_free_parts] once baking is done -- a [Node] is not reference-counted, so an instantiated
## scene that is never freed leaks its whole tree.
static func _load_parts(glb_path: String) -> Dictionary:
	if glb_path.is_empty() or not ResourceLoader.exists(glb_path):
		if not glb_path.is_empty():
			push_error("AuthoredTowerModels: missing GLB '%s'." % glb_path)
		return {"root": null, "parts": []}
	var packed: PackedScene = load(glb_path) as PackedScene
	if packed == null:
		push_error("AuthoredTowerModels: '%s' is not a PackedScene." % glb_path)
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


## Same material contract as [AuthoredTileModels._build_material]: albedo + derived normal + ORM, and
## metallic 0 because `main.tscn` has no reflection source (a metallic surface renders black).
static func _build_material(cfg: Dictionary, tag: String) -> Material:
	var albedo_path: String = String(cfg.get("albedo", ""))
	if albedo_path.is_empty() or not ResourceLoader.exists(albedo_path):
		push_warning("AuthoredTowerModels: '%s' has no albedo; using the model's own materials." % tag)
		return null
	var mat := StandardMaterial3D.new()
	# See AuthoredTileModels._build_material: the project-level anisotropic level is inert unless a
	# material asks for an anisotropic filter, and without it a tower's oblique faces blur.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = load(albedo_path) as Texture2D
	mat.albedo_color = cfg.get("albedo_tint", Color.WHITE) as Color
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
