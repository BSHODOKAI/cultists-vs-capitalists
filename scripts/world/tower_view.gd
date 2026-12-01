## TowerView
##
## 3D visual representation of a placed [TowerInstance].
## Built from stacked primitive meshes strictly under TOWER_MAX_HEIGHT = 1.5 hex units,
## with a Label3D icon letter, tier pips, branch emissive tint (Revealed purple,
## Rigged orange), and status indicators (Jammed, Misfired, Disabled, Converted,
## Channel countdown ring, and Congregation blockers).
class_name TowerView
extends Node3D

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")
const _Theme = preload("res://scripts/core/visual_theme_data.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")
const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")

const TOWER_LETTERS: Dictionary = {
	"hexed_nail_gun": "N",
	"chanting_choir": "C",
	"gutter_ritual_circle": "G",
	"tentacle_storm_drain": "T",
	"watcher_in_the_billboard": "W",
	"rust_censer": "R",
	"fever_shrine": "F",
	"the_congregation": "M",
	"tithe_box": "$",
	"substation_effigy": "E",
	"dead_air_altar": "D",
}

var tower_instance: TowerInstance
var theme_data: VisualThemeData

var _base_mesh: MeshInstance3D
var _top_mesh: MeshInstance3D
var _base_mat: StandardMaterial3D
var _top_mat: StandardMaterial3D
var _icon_label: Label3D
var _status_label: Label3D
var _channel_ring: MeshInstance3D
var _channel_ring_mat: StandardMaterial3D
var _blocker_container: Node3D
var _last_status_text: String = ""

## Authored (image-to-3D) tower visuals, when the tower has a registered base GLB. The base is one
## fitted mesh; each owned upgrade node adds a mounted module under [_module_container]. Only ever
## ONE of the authored stack and the procedural stack is visible, so a tower is never a mixture.
var _authored_base: MeshInstance3D
var _module_container: Node3D
var _module_nodes: Dictionary = {}      # upgrade node id -> MeshInstance3D
## Branch legibility, authored path: a small emissive ring at the tower's foot tinted with the
## branch colour. The procedural path says "branch" by tinting its whole accent mesh, which cannot be
## done here -- the authored material is SHARED by every instance of the type, so tinting it would
## bleed across the board. A per-instance ring keeps the colour language without that.
var _branch_ring: MeshInstance3D
var _branch_ring_mat: StandardMaterial3D

## Everything that makes up the tower's BODY, under one node so the emplacement can train onto its
## target. Labels, status rings and blockers stay OUT of it: they must not spin with the model.
##
## The whole emplacement rotates, not just the mount, because the authored base is ONE baked mesh. That
## is safe by construction -- every state's bounding circle is inside the hex apothem (guarded by
## `tests/test_authored_tower_models.gd`), so it cannot swing into a neighbouring hex at any heading.
var _model_root: Node3D
## The muzzle bearing in the model's local space, radians (see `AuthoredTowerModels.get_aim_forward_deg`).
var _aim_forward_rad: float = 0.0
## False for a tower with no front to point; `set_aim_world_position` is then a no-op.
var _aim_enabled: bool = false
var _target_yaw: float = 0.0

## Degrees per second the emplacement traverses. Heavy and deliberate, not a turret snap.
const AIM_TURN_RATE_DEG: float = 220.0


func setup(inst: TowerInstance, theme: VisualThemeData = null) -> void:
	tower_instance = inst
	theme_data = theme if theme != null else (load("res://data/visual_theme.tres") as VisualThemeData)
	if theme_data == null:
		theme_data = _Theme.new()

	global_position = _HexMath.hex_to_world(inst.hex, 0.0)
	_build_visuals()
	refresh_from_instance()


func _build_visuals() -> void:
	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)

	# Total height strictly under TOWER_MAX_HEIGHT = 1.5
	_base_mesh = MeshInstance3D.new()
	_base_mesh.position = Vector3.ZERO
	_base_mat = StandardMaterial3D.new()
	_base_mat.vertex_color_use_as_albedo = true
	_base_mat.roughness = 0.55
	_base_mesh.material_override = _base_mat
	_model_root.add_child(_base_mesh)

	_top_mesh = MeshInstance3D.new()
	_top_mesh.position = Vector3.ZERO
	_top_mat = StandardMaterial3D.new()
	_top_mat.vertex_color_use_as_albedo = true
	_top_mat.roughness = 0.35
	_top_mesh.material_override = _top_mat
	_model_root.add_child(_top_mesh)

	_icon_label = Label3D.new()
	_icon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon_label.font_size = 28
	_icon_label.pixel_size = 0.0080
	_icon_label.position = Vector3(0.0, 1.24, 0.0)
	add_child(_icon_label)

	_status_label = Label3D.new()
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 24
	_status_label.pixel_size = 0.0075
	_status_label.position = Vector3(0.0, 1.44, 0.0)
	_status_label.visible = false
	add_child(_status_label)

	_channel_ring = MeshInstance3D.new()
	_channel_ring.mesh = _HexMath.build_hex_ring_mesh(0.85, 0.68)
	_channel_ring.position = Vector3(0.0, 0.08, 0.0)
	_channel_ring_mat = StandardMaterial3D.new()
	_channel_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_channel_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_channel_ring_mat.albedo_color = Color(1.0, 0.2, 0.5, 0.85)
	_channel_ring.material_override = _channel_ring_mat
	_channel_ring.visible = false
	add_child(_channel_ring)

	_blocker_container = Node3D.new()
	_blocker_container.name = "Blockers"
	add_child(_blocker_container)

	_authored_base = MeshInstance3D.new()
	_authored_base.name = "AuthoredBase"
	_authored_base.visible = false
	_model_root.add_child(_authored_base)

	_module_container = Node3D.new()
	_module_container.name = "UpgradeModules"
	_model_root.add_child(_module_container)

	_branch_ring = MeshInstance3D.new()
	_branch_ring.name = "BranchRing"
	_branch_ring.mesh = _HexMath.build_hex_ring_mesh(0.60, 0.68)
	_branch_ring.position = Vector3(0.0, 0.015, 0.0)
	_branch_ring_mat = StandardMaterial3D.new()
	_branch_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_branch_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_branch_ring.material_override = _branch_ring_mat
	_branch_ring.visible = false
	add_child(_branch_ring)


func refresh_from_instance() -> void:
	if tower_instance == null or tower_instance.def == null:
		return

	var tid: String = tower_instance.get_type_id()
	var clamped_tier: int = clampi(tower_instance.tier, 1, 4)
	var letter: String = String(TOWER_LETTERS.get(tid, "?"))
	var pips: String = "*".repeat(clamped_tier)
	_icon_label.text = "%s [%s]" % [letter, pips]

	# Authored tower (image-to-3D): ONE fitted base GLB plus a mounted module per OWNED upgrade node.
	# The procedural stack is hidden outright rather than blended, so a tower is either the authored
	# asset or the placeholder -- never a mixture of the two.
	var authored: Dictionary = _AuthoredTowerModels.get_base(tid)
	var use_authored: bool = not authored.is_empty()
	_base_mesh.visible = not use_authored
	_top_mesh.visible = not use_authored
	_authored_base.visible = use_authored
	if use_authored:
		_authored_base.mesh = authored.get("mesh") as ArrayMesh
		if authored.get("material") != null:
			_authored_base.material_override = authored.get("material") as Material
	else:
		_base_mesh.mesh = _PlaceholderModels.get_tower_base_mesh(tid, clamped_tier)
		_top_mesh.mesh = _PlaceholderModels.get_tower_accent_mesh(tid, clamped_tier)
		_base_mat.albedo_color = Color.WHITE
		if tid == "hexed_nail_gun":
			_base_mat.roughness = 0.83
			_base_mat.metallic = 0.18
		if tid == "hexed_nail_gun" and not _base_mesh.has_node("CultSeal"):
			var seal: Sprite3D = Sprite3D.new()
			seal.name = "CultSeal"
			var seal_tex_path := "res://graphics_generation/sanctum/assets/spike_cult_seal.res"
			if ResourceLoader.exists(seal_tex_path):
				seal.texture = load(seal_tex_path) as Texture2D
			seal.axis = Vector3.AXIS_Y
			# The hopper covers the housing center; put the seal on the exposed rear deck.
			seal.pixel_size = 0.00105
			seal.position = Vector3(0.0, 0.721, 0.214)
			seal.scale.z = 0.46
			_base_mesh.add_child(seal)
		var cult_seal: Sprite3D = _base_mesh.get_node_or_null("CultSeal") as Sprite3D
		if cult_seal != null:
			cult_seal.visible = tid == "hexed_nail_gun" and clamped_tier == 1

	_sync_modules(tid)
	_update_branch_marker()

	# Aim: only a tower with a registered muzzle bearing rotates; everything else stays as placed.
	_aim_enabled = _AuthoredTowerModels.has_aim(tid)
	_aim_forward_rad = deg_to_rad(_AuthoredTowerModels.get_aim_forward_deg(tid)) if _aim_enabled else 0.0
	if not _aim_enabled:
		_model_root.rotation.y = 0.0
		_target_yaw = 0.0

	if tower_instance.branch == _UpgradeNode.Branch.REVEALED:
		_top_mat.albedo_color = theme_data.branch_revealed_color
		_top_mat.emission_enabled = true
		_top_mat.emission = theme_data.branch_revealed_color * 0.65
		_icon_label.modulate = Color(0.90, 0.65, 1.0, 1.0)
	elif tower_instance.branch == _UpgradeNode.Branch.RIGGED:
		_top_mat.albedo_color = theme_data.branch_rigged_color
		_top_mat.emission_enabled = true
		_top_mat.emission = theme_data.branch_rigged_color * 0.65
		_icon_label.modulate = Color(1.0, 0.78, 0.45, 1.0)
	elif tower_instance.branch == _UpgradeNode.Branch.RITE:
		_top_mat.albedo_color = theme_data.branch_rite_color
		_top_mat.emission_enabled = true
		_top_mat.emission = theme_data.branch_rite_color * 0.65
		_icon_label.modulate = Color(1.0, 0.62, 0.68, 1.0)
	else:
		var sig_col: Color = _PlaceholderModels.get_tower_signature_color(tid)
		_top_mat.albedo_color = sig_col
		_top_mat.emission_enabled = true
		_top_mat.emission = sig_col * 0.32
		_icon_label.modulate = Color.WHITE


## Shows exactly the modules the tower actually OWNS. Visibility is read off
## [member TowerInstance.unlocked_upgrade_ids] -- the data -- rather than derived from tier/branch, so
## the model cannot drift from what the player bought (e.g. a Rite tower never shows a Rigged module).
func _sync_modules(tower_id: String) -> void:
	var ids: Array = _AuthoredTowerModels.get_module_ids(tower_id)
	var registered: Dictionary = {}
	for node_id: String in ids:
		registered[node_id] = true
	for node_id: String in _module_nodes.keys():
		if not registered.has(node_id):
			var stale: MeshInstance3D = _module_nodes[node_id] as MeshInstance3D
			_module_nodes.erase(node_id)
			if is_instance_valid(stale):
				stale.queue_free()
	for node_id: String in ids:
		var owned: bool = tower_instance.unlocked_upgrade_ids.has(node_id)
		var mi: MeshInstance3D = _module_nodes.get(node_id) as MeshInstance3D
		if not owned:
			if is_instance_valid(mi):
				mi.visible = false
			continue
		if not is_instance_valid(mi):
			var mod: Dictionary = _AuthoredTowerModels.get_module(tower_id, node_id)
			if mod.is_empty():
				continue
			mi = MeshInstance3D.new()
			mi.name = "mod_%s" % node_id
			mi.mesh = mod.get("mesh") as ArrayMesh
			if mod.get("material") != null:
				mi.material_override = mod.get("material") as Material
			_module_container.add_child(mi)
			_module_nodes[node_id] = mi
		mi.visible = true


## Branch colour at the tower's foot. The procedural path tints its whole accent mesh; the authored
## material is SHARED across instances, so tinting it would bleed across the board -- a per-instance
## ring carries the same colour language safely.
func _update_branch_marker() -> void:
	var col: Color
	match tower_instance.branch:
		_UpgradeNode.Branch.REVEALED:
			col = theme_data.branch_revealed_color
		_UpgradeNode.Branch.RIGGED:
			col = theme_data.branch_rigged_color
		_UpgradeNode.Branch.RITE:
			col = theme_data.branch_rite_color
		_:
			_branch_ring.visible = false
			return
	_branch_ring.visible = true
	_branch_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	_branch_ring_mat.emission_enabled = true
	_branch_ring_mat.emission = col * 0.6


## Records the world position the tower is shooting at; the emplacement then TRAINS onto that bearing
## over the following frames. Safe to call every shot: it only sets the goal, never the pose, so a
## target swap swings the gun across instead of snapping it. Ignored by a tower with no front.
func set_aim_world_position(world_pos: Vector3) -> void:
	if not _aim_enabled:
		return
	var dz: float = world_pos.z - global_position.z
	var dx: float = world_pos.x - global_position.x
	if absf(dx) < 0.0001 and absf(dz) < 0.0001:
		return
	# Rotating the model root by `yaw` carries its muzzle bearing `a` to `a - yaw`, so training on a
	# target bearing `t` needs yaw = a - t.
	_target_yaw = _aim_forward_rad - atan2(dz, dx)


## Visual-only smoothing: consumes wall-clock time, never a simulation tick, and turns the SHORT way
## round. The simulation never reads this, so determinism and replays are untouched.
func _step_aim(delta: float) -> void:
	if not _aim_enabled or _model_root == null or delta <= 0.0:
		return
	var diff: float = wrapf(_target_yaw - _model_root.rotation.y, -PI, PI)
	var step: float = deg_to_rad(AIM_TURN_RATE_DEG) * delta
	if absf(diff) <= step:
		_model_root.rotation.y = _target_yaw
	else:
		_model_root.rotation.y += signf(diff) * step


## Current heading of the emplacement, radians. 0 = as placed.
func get_aim_yaw() -> float:
	return _model_root.rotation.y if _model_root != null else 0.0


func update_combat_status(delta: float = 0.0) -> void:
	_step_aim(delta)
	if tower_instance == null:
		return

	var has_status: bool = (
		tower_instance.converted_by_enemy
		or tower_instance.being_channeled_by_unit_id >= 0
		or tower_instance.jam_timer > 0.0
		or tower_instance.misfired_this_wave
		or tower_instance.disabled_for_wave_no_scrap
		or tower_instance.enemy_disable_timer > 0.0
		or tower_instance.compliance_suppressed
	)
	if not has_status:
		if _status_label.visible:
			_status_label.visible = false
			_last_status_text = ""
		if _channel_ring.visible:
			_channel_ring.visible = false
	else:
		var status_parts: Array[String] = []
		if tower_instance.converted_by_enemy:
			status_parts.append("CONVERTED (%.1fs)" % tower_instance.conversion_timer)
		elif tower_instance.being_channeled_by_unit_id >= 0:
			status_parts.append("HACKING (%.1fs)" % tower_instance.channel_countdown_remaining)
		elif tower_instance.jam_timer > 0.0:
			status_parts.append("JAMMED (%.1fs)" % tower_instance.jam_timer)
		elif tower_instance.misfired_this_wave:
			status_parts.append("MISFIRED")
		elif tower_instance.disabled_for_wave_no_scrap:
			status_parts.append("NO SCRAP")
		elif tower_instance.enemy_disable_timer > 0.0:
			status_parts.append("DISABLED (%.1fs)" % tower_instance.enemy_disable_timer)
		elif tower_instance.compliance_suppressed:
			status_parts.append("SUPPRESSED")

		if status_parts.is_empty():
			_status_label.visible = false
			_last_status_text = ""
		else:
			_status_label.visible = true
			var next_txt: String = " | ".join(status_parts)
			if next_txt != _last_status_text:
				_last_status_text = next_txt
				_status_label.text = next_txt
			_status_label.modulate = Color(1.0, 0.35, 0.35, 1.0)

		_channel_ring.visible = (tower_instance.being_channeled_by_unit_id >= 0 or tower_instance.converted_by_enemy)

	# Sync Congregation blocker visual tokens
	if tower_instance.get_type_id() == "the_congregation":
		_sync_blocker_meshes()


func _sync_blocker_meshes() -> void:
	var count: int = tower_instance.active_blockers.size()
	var blocker_mesh: ArrayMesh = _PlaceholderModels.get_blocker_mesh(tower_instance.branch)
	while _blocker_container.get_child_count() < count:
		var bm := MeshInstance3D.new()
		bm.mesh = blocker_mesh
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.5
		mat.albedo_color = Color.WHITE
		bm.material_override = mat
		var hp_lbl := Label3D.new()
		hp_lbl.name = "BlockerHpLabel"
		hp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hp_lbl.font_size = 18
		hp_lbl.pixel_size = 0.0065
		hp_lbl.position = Vector3(0.0, 0.58, 0.0)
		bm.add_child(hp_lbl)
		_blocker_container.add_child(bm)
	while _blocker_container.get_child_count() > count:
		var last_c: Node = _blocker_container.get_child(_blocker_container.get_child_count() - 1)
		_blocker_container.remove_child(last_c)
		last_c.queue_free()

	var t_sec: float = float(Time.get_ticks_msec()) * 0.001
	for i in range(count):
		var b_info: Dictionary = tower_instance.active_blockers[i]
		var b_hex: Vector2i = b_info.get("hex", tower_instance.hex) as Vector2i
		var b_world: Vector3 = _HexMath.hex_to_world(b_hex, 0.08)
		var angle: float = float(i) * TAU / float(maxi(1, count))
		var is_engaged: bool = int(b_info.get("engaged_unit_id", -1)) >= 0
		var radius: float = 0.22 if is_engaged else 0.28
		if is_engaged:
			radius += sin(t_sec * 14.0 + float(i) * 1.7) * 0.06
		var offset := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var node: MeshInstance3D = _blocker_container.get_child(i) as MeshInstance3D
		node.mesh = blocker_mesh
		node.global_position = b_world + offset

		var cur_hp: float = float(b_info.get("hp", 60.0))
		var max_hp: float = maxf(1.0, float(b_info.get("max_hp", 60.0)))
		var hp_ratio: float = clampf(cur_hp / max_hp, 0.0, 1.0)
		var lbl: Label3D = node.get_node_or_null("BlockerHpLabel") as Label3D
		if lbl != null:
			var next_hp_txt: String = "%d/%d" % [ceili(cur_hp), ceili(max_hp)]
			if lbl.text != next_hp_txt:
				lbl.text = next_hp_txt
			if is_engaged or hp_ratio < 0.99:
				lbl.modulate = Color(1.0, 0.35, 0.35, 1.0).lerp(Color(0.45, 1.0, 0.55, 1.0), hp_ratio)
			else:
				lbl.modulate = Color(0.85, 0.95, 0.88, 0.85)
