## EnemyMoverView
##
## Pooled 3D visual node for an active [CombatUnit]:
##   • Interpolates smoothly in world X/Z between 30 Hz SimClock ticks along the hex path
##     and faces the direction of travel.
##   • Air units render at AIR_ALTITUDE above the ground with a ground shadow blob at Y = 0.03;
##     their gameplay position remains their path hex.
##   • Gives enemies an occlusion silhouette (a second material pass with depth test off and
##     low alpha) so tall objects never hide them.
##   • Shows faction color, level pips, HP bar, shield bar, status icons, and Boss mechanics
##     (Disruptor Network Effect stacks, Chairman Restructuring resistance plating, Holding Company faction logo).
class_name EnemyMoverView
extends Node3D

const _C = preload("res://scripts/path/path_constants.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _Theme = preload("res://scripts/core/visual_theme_data.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")

var unit: CombatUnit
var theme_data: VisualThemeData

# Generated from unit_rogue_entity_a.png via the creature-only model reference, then rigged
# (idle/walk/run) by Ziva's rigger. See graphics_generation/rogue_entity/README.md.
#
# Loaded lazily and existence-checked rather than preload()ed on purpose: in a shipped build a
# missing/un-imported asset turns a preload() into a *parse* error, which takes this script down
# with it -- and every script that types against EnemyMoverView after it. A bad asset must cost
# only the rogue model, never the whole enemy view stack.
const _ROGUE_MODEL_PATH := "res://assets/generated/models/rogue_entity_rigged.glb"
const _ROGUE_MATERIAL_PATH := "res://graphics_generation/rogue_entity/rogue_entity_material.tres"
const _SPIKE_IRON_BOARD_PATH := "res://graphics_generation/sanctum/assets/spike_iron_board.res"

static var _rogue_model_scene: PackedScene = null
static var _rogue_model_checked: bool = false
static var _rogue_material_res: Material = null
static var _rogue_material_checked: bool = false


## The shared rogue model, or null if it is absent from this build (never an error).
static func _get_rogue_model_scene() -> PackedScene:
	if not _rogue_model_checked:
		_rogue_model_checked = true
		if ResourceLoader.exists(_ROGUE_MODEL_PATH, "PackedScene"):
			_rogue_model_scene = load(_ROGUE_MODEL_PATH) as PackedScene
	return _rogue_model_scene


## The shared rogue material (albedo + derived normal + roughness), or null if it is absent.
static func _get_rogue_material() -> Material:
	if not _rogue_material_checked:
		_rogue_material_checked = true
		if ResourceLoader.exists(_ROGUE_MATERIAL_PATH, "Material"):
			_rogue_material_res = load(_ROGUE_MATERIAL_PATH) as Material
	return _rogue_material_res
## The generated front is +Z; EnemyMoverView's yaw expects a -Z front, so turn it around.
const _ROGUE_BASE_YAW: float = PI
## The only rig clip that keeps this creature's mesh intact: its limbs/tentacles are guessed
## by the rigger, so a strong limb-driven clip (a custom drag) tears the mesh apart. We keep
## the articulation and put the "haul" in the body transform instead (see _animate_rogue).
const _ROGUE_MOVE_CLIP: StringName = &"walk"
## Forward lean of the body, in radians: the creature drags itself ahead rather than striding.
const _ROGUE_LEAN: float = 0.20

var _rogue_model: Node3D
var _rogue_anim: AnimationPlayer
var _body_mesh: MeshInstance3D
var _body_mat: StandardMaterial3D
var _occlusion_mat: StandardMaterial3D
var _shadow_blob: MeshInstance3D
var _info_label: Label3D
var _status_label: Label3D

var _capsule_mesh: CapsuleMesh
var _boss_box_mesh: BoxMesh
var _last_info_text: String = ""
var _last_status_text: String = ""
var _last_cloaked_translucent: int = -1
var _last_resisted_tag: int = -999
var _last_hp_int: int = -1
var _last_max_hp_int: int = -1
var _last_shield_int: int = -1
var _last_spawn_lvl: int = -1
var _last_status_sig: int = -999999


func get_aim_world_position() -> Vector3:
	if _body_mesh != null and is_inside_tree():
		return _body_mesh.global_position + Vector3(0.0, 0.42, 0.0)
	var is_air_u: bool = (unit != null and unit.is_air())
	var alt: float = _HexMath.AIR_ALTITUDE if is_air_u else 0.0
	return global_position + Vector3(0.0, alt + 0.50, 0.0)


func _ready() -> void:
	_build_nodes()


func _build_nodes() -> void:
	if _body_mesh != null:
		return

	_capsule_mesh = CapsuleMesh.new()
	_capsule_mesh.radius = 0.24
	_capsule_mesh.height = 0.68

	_boss_box_mesh = BoxMesh.new()
	_boss_box_mesh.size = Vector3(0.76, 0.96, 0.76)

	_occlusion_mat = StandardMaterial3D.new()
	_occlusion_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_occlusion_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_occlusion_mat.no_depth_test = true
	_occlusion_mat.render_priority = 2
	_occlusion_mat.albedo_color = Color(1.0, 0.25, 0.65, 0.28)

	_body_mat = StandardMaterial3D.new()
	_body_mat.vertex_color_use_as_albedo = true
	_body_mat.roughness = 0.45
	_body_mat.next_pass = _occlusion_mat

	_body_mesh = MeshInstance3D.new()
	_body_mesh.name = "BodyMesh"
	_body_mesh.mesh = _capsule_mesh
	_body_mesh.material_override = _body_mat
	add_child(_body_mesh)

	_shadow_blob = MeshInstance3D.new()
	_shadow_blob.name = "GroundShadowBlob"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30
	cyl.bottom_radius = 0.30
	cyl.height = 0.02
	_shadow_blob.mesh = cyl
	var sh_mat := StandardMaterial3D.new()
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.48)
	_shadow_blob.material_override = sh_mat
	_shadow_blob.visible = false
	add_child(_shadow_blob)

	_info_label = Label3D.new()
	_info_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_info_label.font_size = 22
	_info_label.pixel_size = 0.0075
	_info_label.position = Vector3(0.0, 1.05, 0.0)
	add_child(_info_label)

	_status_label = Label3D.new()
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 20
	_status_label.pixel_size = 0.0070
	_status_label.position = Vector3(0.0, 1.28, 0.0)
	_status_label.visible = false
	add_child(_status_label)


func bind_unit(p_unit: CombatUnit, p_theme: VisualThemeData) -> void:
	_build_nodes()
	unit = p_unit
	theme_data = p_theme if p_theme != null else (load("res://data/visual_theme.tres") as VisualThemeData)
	if theme_data == null:
		theme_data = _Theme.new()

	visible = true
	if unit == null:
		return

	var fac_col: Color = theme_data.get_faction_color(unit.faction)
	if unit.is_rogue_entity:
		fac_col = Color(0.75, 0.15, 0.95, 1.0)
	elif unit.is_bid_drone:
		fac_col = Color(1.0, 0.35, 0.65, 1.0)
	elif unit.is_supply_pod:
		fac_col = Color(0.35, 0.90, 1.0, 1.0)

	_body_mat.albedo_color = Color.WHITE
	_body_mat.roughness = 0.38 if unit.unit_type_id == "sponsor_mech" else 0.45
	_body_mat.metallic = 0.28 if unit.unit_type_id == "sponsor_mech" else 0.0
	_occlusion_mat.albedo_color = Color(fac_col.r, fac_col.g, fac_col.b, 0.07 if unit.is_rogue_entity else 0.26)
	var rogue_scene: PackedScene = _get_rogue_model_scene() if unit.is_rogue_entity else null
	if unit.is_rogue_entity and _rogue_model == null and rogue_scene != null:
		_rogue_model = rogue_scene.instantiate() as Node3D
		_rogue_model.name = "RogueEntityModel"
		# Rigged bounds: ~0.9 wide × 0.9 high, base at Y=0. The generated front is local +Z,
		# but EnemyMoverView drives a -Z-facing body, so spin it around.
		_rogue_model.scale = Vector3.ONE * 0.95
		_rogue_model.rotation.y = _ROGUE_BASE_YAW
		_body_mesh.add_child(_rogue_model)
		var anims: Array[Node] = _rogue_model.find_children("*", "AnimationPlayer", true, false)
		_rogue_anim = anims[0] as AnimationPlayer if not anims.is_empty() else null
		# The shared material carries the albedo plus its derived normal and roughness, and has
		# NO occlusion next_pass: on a full-size authored model the flat magenta silhouette pass
		# films over the whole creature and buries its texture. The placeholder capsule needs it;
		# this does not.
		var rogue_mat: Material = _get_rogue_material()
		if rogue_mat != null:
			for part: MeshInstance3D in _rogue_model.find_children("*", "MeshInstance3D"):
				for surface: int in range(part.mesh.get_surface_count()):
					part.set_surface_override_material(surface, rogue_mat)
	if _rogue_model != null:
		_rogue_model.visible = unit.is_rogue_entity
		if not unit.is_rogue_entity:
			_body_mesh.rotation.x = 0.0  # clear the drag lean when a pooled view is reused
		if _rogue_anim != null:
			if unit.is_rogue_entity:
				# Fresh spawn: restart the clip, slowed down so the haul reads as heavy.
				_rogue_anim.speed_scale = clampf(unit.speed * 0.6, 0.55, 1.0)
				_rogue_anim.play(_ROGUE_MOVE_CLIP)
				_rogue_anim.seek(0.0, true)
			else:
				_rogue_anim.stop()
	# Clear the placeholder mesh, not its visibility: it parents the authored model.
	_body_mesh.mesh = null if unit.is_rogue_entity else _PlaceholderModels.get_unit_mesh_for_combat_unit(unit, fac_col)
	if unit.unit_type_id == "sponsor_mech" and not _body_mesh.has_node("SponsorMark"):
		var mark: Sprite3D = Sprite3D.new()
		mark.name = "SponsorMark"
		if ResourceLoader.exists(_SPIKE_IRON_BOARD_PATH):
			mark.texture = load(_SPIKE_IRON_BOARD_PATH) as Texture2D
		mark.pixel_size = 0.00055
		mark.shaded = true
		mark.position = Vector3(0.0, 0.82, 0.092)
		_body_mesh.add_child(mark)
	var sponsor_mark: Sprite3D = _body_mesh.get_node_or_null("SponsorMark") as Sprite3D
	if sponsor_mark != null:
		sponsor_mark.visible = unit.unit_type_id == "sponsor_mech"
	_last_info_text = ""
	_last_status_text = ""
	_last_cloaked_translucent = -1
	_last_resisted_tag = -999
	_last_hp_int = -1
	_last_max_hp_int = -1
	_last_shield_int = -1
	_last_spawn_lvl = -1
	_last_status_sig = -999999

	if unit.is_boss():
		_info_label.position = Vector3(0.0, 1.35, 0.0)
		_status_label.position = Vector3(0.0, 1.62, 0.0)
	else:
		_info_label.position = Vector3(0.0, 0.98, 0.0)
		_status_label.position = Vector3(0.0, 1.20, 0.0)


func unbind_unit() -> void:
	if _rogue_anim != null:
		_rogue_anim.stop()
	unit = null
	_last_info_text = ""
	_last_status_text = ""
	_last_cloaked_translucent = -1
	_last_resisted_tag = -999
	_last_hp_int = -1
	_last_max_hp_int = -1
	_last_shield_int = -1
	_last_spawn_lvl = -1
	_last_status_sig = -999999
	visible = false


## Thread-safe pure computation of interpolated transform, rotation, and label strings for [param u].
static func compute_visual_packet(
	u: CombatUnit,
	path_hexes: Array[Vector2i],
	prev_path_pos: float,
	alpha: float,
	ticks_msec: int
) -> Dictionary:
	var interp_pos: float = lerpf(prev_path_pos, u.path_position, alpha)
	var is_air: bool = u.is_air()
	var altitude: float = _HexMath.AIR_ALTITUDE if is_air else 0.0
	var ground_world: Vector3 = _HexMath.path_position_to_world(path_hexes, interp_pos, 0.0)

	var look_pos: float = clampf(interp_pos - 0.25, 0.0, float(path_hexes.size() - 1))
	var target_world: Vector3 = _HexMath.path_position_to_world(path_hexes, look_pos, 0.0)
	var dir: Vector3 = target_world - ground_world
	dir.y = 0.0
	var has_yaw: bool = dir.length_squared() > 0.0001
	var yaw: float = atan2(-dir.x, -dir.z) if has_yaw else 0.0

	var body_pos := Vector3(0.0, altitude, 0.0)
	if u.engaged_blocker_id >= 0 and not u.has_breakthrough:
		var lunge: float = sin(float(ticks_msec) * 0.016 + float(u.unit_id)) * 0.11
		var lunge_dir: Vector3 = dir.normalized() if has_yaw else Vector3(0.0, 0.0, -1.0)
		body_pos = Vector3(lunge_dir.x * lunge, altitude + absf(lunge) * 0.25, lunge_dir.z * lunge)

	var lvl_pips: String = (" L%d" % u.spawn_level) if u.spawn_level > 0 else ""
	var hp_str: String = "%d/%d" % [ceili(u.hp), ceili(u.max_hp)]
	if u.shield_hp > 0.0:
		hp_str += " [S:%d]" % ceili(u.shield_hp)
	var next_info: String = "%s%s\n%s" % [u.unit_name, lvl_pips, hp_str]

	var badges: Array[String] = []
	if u.network_effect_stacks > 0:
		badges.append("NETx%d (-%d%%)" % [u.network_effect_stacks, roundi(u.network_damage_reduction * 100.0)])
	if u.active_resisted_damage_tag >= 0:
		badges.append("RES:%d" % u.active_resisted_damage_tag)
	if not u.active_holding_mechanic.is_empty():
		badges.append("MECH:%s" % u.active_holding_mechanic.to_upper())
	if u.armor_shred_stacks > 0:
		badges.append("SHREDx%d" % u.armor_shred_stacks)
	if u.fear_stacks > 0:
		badges.append("FEARx%d" % u.fear_stacks)
	if u.root_timer > 0.0:
		badges.append("ROOT")
	if u.stun_timer > 0.0:
		badges.append("STUN")
	if u.engaged_blocker_id >= 0 and not u.has_breakthrough:
		badges.append("BLOCKED")
	if u.flee_timer > 0.0 or u.confuse_timer > 0.0:
		badges.append("FLEE")
	if u.drain_slow_strength > 0.0 or u.flood_slow_strength > 0.0 or u.timed_slow_timer > 0.0:
		badges.append("SLOW")
	if u.entangled_by_drain:
		badges.append("ENTANGLED")
	if u.conduct_electric_wet:
		badges.append("WET")
	if u.mark_timer > 0.0:
		badges.append("MARK")
	if not u.dot_stacks.is_empty():
		badges.append("DOTx%d" % u.dot_stacks.size())

	var next_status: String = " ".join(badges) if not badges.is_empty() else ""
	return {
		"ground_world": ground_world,
		"body_pos": body_pos,
		"is_air": is_air,
		"altitude": altitude,
		"has_yaw": has_yaw,
		"yaw": yaw,
		"info_text": next_info,
		"status_text": next_status,
	}


func apply_visual_packet(pkt: Dictionary) -> void:
	if unit == null or not unit.is_alive():
		visible = false
		return

	var is_air: bool = bool(pkt["is_air"])
	var altitude: float = float(pkt["altitude"])
	global_position = pkt["ground_world"] as Vector3
	_body_mesh.position = pkt["body_pos"] as Vector3
	_shadow_blob.visible = is_air
	if is_air:
		_shadow_blob.position = Vector3(0.0, 0.02, 0.0)
	if bool(pkt["has_yaw"]):
		_body_mesh.rotation.y = float(pkt["yaw"])
	_animate_rogue(Time.get_ticks_msec())

	var cloaked_trans: int = 1 if (unit.is_cloaked() and not unit.is_cloak_revealed()) else 0
	if cloaked_trans != _last_cloaked_translucent:
		_last_cloaked_translucent = cloaked_trans
		if cloaked_trans == 1:
			_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_body_mat.albedo_color.a = 0.35
		else:
			_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_body_mat.albedo_color.a = 1.0

	var res_tag: int = unit.active_resisted_damage_tag
	if res_tag != _last_resisted_tag:
		_last_resisted_tag = res_tag
		if res_tag >= 0 and theme_data != null:
			var plate_col: Color = theme_data.get_damage_tag_color(res_tag)
			_body_mat.emission_enabled = true
			_body_mat.emission = plate_col * 0.45
		else:
			_body_mat.emission_enabled = false

	var next_info: String = String(pkt["info_text"])
	if next_info != _last_info_text:
		_last_info_text = next_info
		_info_label.text = next_info
	_info_label.position.y = altitude + (1.30 if unit.is_boss() else 0.95)

	var next_status: String = String(pkt["status_text"])
	if next_status.is_empty():
		_status_label.visible = false
	else:
		_status_label.visible = true
		if next_status != _last_status_text:
			_last_status_text = next_status
			_status_label.text = next_status
		_status_label.position.y = _info_label.position.y + 0.25
		_status_label.modulate = Color(1.0, 0.85, 0.35, 1.0)


func update_visual(path_hexes: Array[Vector2i], prev_path_pos: float, alpha: float, ticks_msec: int = -1) -> void:
	if unit == null or not unit.is_alive() or path_hexes.is_empty():
		visible = false
		return
	var u: CombatUnit = unit
	var now_ms: int = ticks_msec if ticks_msec >= 0 else Time.get_ticks_msec()
	var interp_pos: float = lerpf(prev_path_pos, u.path_position, alpha)
	var is_air: bool = u.is_air()
	var altitude: float = _HexMath.AIR_ALTITUDE if is_air else 0.0
	var ground_world: Vector3 = _HexMath.path_position_to_world(path_hexes, interp_pos, 0.0)

	var look_pos: float = clampf(interp_pos - 0.25, 0.0, float(path_hexes.size() - 1))
	var target_world: Vector3 = _HexMath.path_position_to_world(path_hexes, look_pos, 0.0)
	var dir: Vector3 = target_world - ground_world
	dir.y = 0.0
	var has_yaw: bool = dir.length_squared() > 0.0001

	var body_pos := Vector3(0.0, altitude, 0.0)
	if u.engaged_blocker_id >= 0 and not u.has_breakthrough:
		var lunge: float = sin(float(now_ms) * 0.016 + float(u.unit_id)) * 0.11
		var lunge_dir: Vector3 = dir.normalized() if has_yaw else Vector3(0.0, 0.0, -1.0)
		body_pos = Vector3(lunge_dir.x * lunge, altitude + absf(lunge) * 0.25, lunge_dir.z * lunge)

	global_position = ground_world
	_body_mesh.position = body_pos
	_shadow_blob.visible = is_air
	if is_air:
		_shadow_blob.position = Vector3(0.0, 0.02, 0.0)
	if has_yaw:
		_body_mesh.rotation.y = atan2(-dir.x, -dir.z)
	_animate_rogue(now_ms)

	var cloaked_trans: int = 1 if (u.is_cloaked() and not u.is_cloak_revealed()) else 0
	if cloaked_trans != _last_cloaked_translucent:
		_last_cloaked_translucent = cloaked_trans
		if cloaked_trans == 1:
			_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_body_mat.albedo_color.a = 0.35
		else:
			_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_body_mat.albedo_color.a = 1.0

	var res_tag: int = u.active_resisted_damage_tag
	if res_tag != _last_resisted_tag:
		_last_resisted_tag = res_tag
		if res_tag >= 0 and theme_data != null:
			var plate_col: Color = theme_data.get_damage_tag_color(res_tag)
			_body_mat.emission_enabled = true
			_body_mat.emission = plate_col * 0.45
		else:
			_body_mat.emission_enabled = false

	var hp_i: int = ceili(u.hp)
	var max_hp_i: int = ceili(u.max_hp)
	var shield_i: int = ceili(u.shield_hp) if u.shield_hp > 0.0 else 0
	if (
		hp_i != _last_hp_int
		or max_hp_i != _last_max_hp_int
		or shield_i != _last_shield_int
		or u.spawn_level != _last_spawn_lvl
	):
		_last_hp_int = hp_i
		_last_max_hp_int = max_hp_i
		_last_shield_int = shield_i
		_last_spawn_lvl = u.spawn_level
		var lvl_pips: String = (" L%d" % u.spawn_level) if u.spawn_level > 0 else ""
		var hp_str: String = "%d/%d" % [hp_i, max_hp_i]
		if shield_i > 0:
			hp_str += " [S:%d]" % shield_i
		var next_info: String = "%s%s\n%s" % [u.unit_name, lvl_pips, hp_str]
		if next_info != _last_info_text:
			_last_info_text = next_info
			_info_label.text = next_info
		_info_label.position.y = altitude + (1.30 if u.is_boss() else 0.95)

	var status_bits: int = 0
	if u.root_timer > 0.0:
		status_bits |= 1
	if u.stun_timer > 0.0:
		status_bits |= 2
	if u.engaged_blocker_id >= 0 and not u.has_breakthrough:
		status_bits |= 4
	if u.flee_timer > 0.0 or u.confuse_timer > 0.0:
		status_bits |= 8
	if u.drain_slow_strength > 0.0 or u.flood_slow_strength > 0.0 or u.timed_slow_timer > 0.0:
		status_bits |= 16
	if u.entangled_by_drain:
		status_bits |= 32
	if u.conduct_electric_wet:
		status_bits |= 64
	if u.mark_timer > 0.0:
		status_bits |= 128
	var status_sig: int = (
		status_bits
		| (u.armor_shred_stacks << 8)
		| (u.fear_stacks << 12)
		| (u.dot_stacks.size() << 16)
		| (u.network_effect_stacks << 20)
		| ((u.active_resisted_damage_tag + 2) << 24)
	)
	if not u.active_holding_mechanic.is_empty():
		status_sig ^= u.active_holding_mechanic.hash()

	if status_sig != _last_status_sig:
		_last_status_sig = status_sig
		if status_sig == (0 | (( -1 + 2) << 24)) and u.active_holding_mechanic.is_empty():
			_status_label.visible = false
		else:
			var badges: Array[String] = []
			if u.network_effect_stacks > 0:
				badges.append("NETx%d (-%d%%)" % [u.network_effect_stacks, roundi(u.network_damage_reduction * 100.0)])
			if u.active_resisted_damage_tag >= 0:
				badges.append("RES:%d" % u.active_resisted_damage_tag)
			if not u.active_holding_mechanic.is_empty():
				badges.append("MECH:%s" % u.active_holding_mechanic.to_upper())
			if u.armor_shred_stacks > 0:
				badges.append("SHREDx%d" % u.armor_shred_stacks)
			if u.fear_stacks > 0:
				badges.append("FEARx%d" % u.fear_stacks)
			if (status_bits & 1) != 0:
				badges.append("ROOT")
			if (status_bits & 2) != 0:
				badges.append("STUN")
			if (status_bits & 4) != 0:
				badges.append("BLOCKED")
			if (status_bits & 8) != 0:
				badges.append("FLEE")
			if (status_bits & 16) != 0:
				badges.append("SLOW")
			if (status_bits & 32) != 0:
				badges.append("ENTANGLED")
			if (status_bits & 64) != 0:
				badges.append("WET")
			if (status_bits & 128) != 0:
				badges.append("MARK")
			if not u.dot_stacks.is_empty():
				badges.append("DOTx%d" % u.dot_stacks.size())
			if badges.is_empty():
				_status_label.visible = false
			else:
				_status_label.visible = true
				var next_status: String = " ".join(badges)
				if next_status != _last_status_text:
					_last_status_text = next_status
					_status_label.text = next_status
				_status_label.position.y = _info_label.position.y + 0.25
				_status_label.modulate = Color(1.0, 0.85, 0.35, 1.0)


## The Rogue hauls itself forward: the baked clip supplies the limb motion, and this layers a
## heavy forward lean with a slow heave and side-to-side roll on the body, so it reads as
## pulling its own weight rather than an upright stride. Pooled views can be reused, so it also
## re-arms the clip if it ever stops.
func _animate_rogue(now_ms: int) -> void:
	if _rogue_model == null or not _rogue_model.visible:
		return
	if _rogue_anim != null and not _rogue_anim.is_playing():
		_rogue_anim.play(_ROGUE_MOVE_CLIP)
	var t: float = float(now_ms) * 0.001
	# Lean happens on the body (which carries the travel yaw), so it stays forward-of-travel.
	_body_mesh.rotation.x = _ROGUE_LEAN + sin(t * 2.0) * 0.09
	_rogue_model.position.y = sin(t * 2.0 + PI * 0.5) * 0.035
	_rogue_model.rotation.z = sin(t * 1.0) * 0.05
