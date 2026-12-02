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
const _AuthoredBlockerModels = preload("res://scripts/world/authored_blocker_models.gd")
const _TowerIdleAnimation = preload("res://scripts/world/tower_idle_animation.gd")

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
## Blocker HP text, deliberately OUTSIDE the tokens it labels: a token is scaled by its idle breath,
## and a Label3D that inherited that scale would pulse in size every few seconds.
var _blocker_label_container: Node3D
## The Martyr's Chorus wraiths: one token per active ghost, so a branch effect that used to be
## simulation-only (and therefore invisible) is legible on the board.
var _ghost_container: Node3D
var _last_status_text: String = ""

## Authored (image-to-3D) tower visuals, when the tower has a registered base GLB. The base is one
## fitted mesh; each owned upgrade node adds a mounted module under [_module_container]. Only ever
## ONE of the authored stack and the procedural stack is visible, so a tower is never a mixture.
var _authored_base: MeshInstance3D
var _module_container: Node3D
var _module_nodes: Dictionary = {}      # upgrade node id -> MeshInstance3D
## upgrade node id -> { pivot: Node3D, at: Vector3 }. A module's mesh is baked in the TOWER's local
## space, so it needs a pivot at its own anchor to swing about its bracket rather than the hex centre.
var _module_motion: Dictionary = {}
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
## The servo's own heading, radians; [_scan_yaw] rides on top of it. Kept separate from
## [_model_root]'s rotation so the idle sweep can never be mistaken for -- or fight -- the aim.
var _aim_yaw: float = 0.0

## Degrees per second the emplacement traverses. Heavy and deliberate, not a turret snap.
const AIM_TURN_RATE_DEG: float = 220.0

# --- Idle motion (see [TowerIdleAnimation]) ----------------------------------
## Accumulated wall clock for the idle loops.
var _idle_t: float = 0.0
## Per-tower phase, from the hex, so no two towers on the board breathe in unison.
var _idle_phase: float = 0.0
## Wall clock since the tower last aimed at something: the sweep waits out this long before engaging,
## so a tower that is actually shooting is never also scanning.
var _since_aim: float = 0.0
var _scan_phase: float = 0.0
## 0..1 envelope that ramps the sweep in when the gun goes idle and out when it takes a target, so the
## sweep never snaps on or off mid-swing.
var _scan_env: float = 0.0
var _scan_yaw: float = 0.0


func setup(inst: TowerInstance, theme: VisualThemeData = null) -> void:
	tower_instance = inst
	theme_data = theme if theme != null else (load("res://data/visual_theme.tres") as VisualThemeData)
	if theme_data == null:
		theme_data = _Theme.new()

	global_position = _HexMath.hex_to_world(inst.hex, 0.0)
	_idle_phase = _TowerIdleAnimation.phase_for_hex(inst.hex)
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

	_ghost_container = Node3D.new()
	_ghost_container.name = "Ghosts"
	add_child(_ghost_container)

	_blocker_label_container = Node3D.new()
	_blocker_label_container.name = "BlockerLabels"
	add_child(_blocker_label_container)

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
		_aim_yaw = 0.0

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
			var record: Dictionary = _module_motion.get(node_id, {}) as Dictionary
			_module_nodes.erase(node_id)
			_module_motion.erase(node_id)
			# The pivot owns the mesh, so freeing it frees the mesh with it.
			var pivot: Node3D = record.get("pivot") as Node3D
			if is_instance_valid(pivot):
				pivot.queue_free()
			elif is_instance_valid(stale):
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
			var at: Vector3 = mod.get("at", Vector3.ZERO) as Vector3
			# The mesh is baked at its anchor IN THE TOWER'S SPACE, so the module node itself sits at
			# the origin and cannot be rotated about its own bracket. A pivot at `at` puts the hinge
			# where the bracket is, and the mesh hangs off it at -at. Without this, rocking the choir's
			# bell would swing the whole module around the middle of the hex.
			var pivot := Node3D.new()
			pivot.name = "pivot_%s" % node_id
			pivot.position = at
			_module_container.add_child(pivot)
			mi = MeshInstance3D.new()
			mi.name = "mod_%s" % node_id
			mi.position = -at
			mi.mesh = mod.get("mesh") as ArrayMesh
			if mod.get("material") != null:
				mi.material_override = mod.get("material") as Material
			pivot.add_child(mi)
			_module_nodes[node_id] = mi
			_module_motion[node_id] = {"pivot": pivot, "at": at}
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
	# A real target resets the idle clock, so the sweep only ever runs on a tower that is not shooting.
	_since_aim = 0.0
	# Rotating the model root by `yaw` carries its muzzle bearing `a` to `a - yaw`, so training on a
	# target bearing `t` needs yaw = a - t.
	_target_yaw = _aim_forward_rad - atan2(dz, dx)


## Visual-only smoothing: consumes wall-clock time, never a simulation tick, and turns the SHORT way
## round. The simulation never reads this, so determinism and replays are untouched.
##
## Writes [_aim_yaw] rather than the node, and the node is then given [_aim_yaw] + [_scan_yaw]: the idle
## sweep rides ON TOP of the trained heading, so it can never take the gun off a target.
func _step_aim(delta: float) -> void:
	if not _aim_enabled or _model_root == null:
		return
	if delta > 0.0:
		var diff: float = wrapf(_target_yaw - _aim_yaw, -PI, PI)
		var step: float = deg_to_rad(AIM_TURN_RATE_DEG) * delta
		if absf(diff) <= step:
			_aim_yaw = _target_yaw
		else:
			_aim_yaw += signf(diff) * step
	_model_root.rotation.y = _aim_yaw + _scan_yaw


## Current heading of the emplacement AS TRAINED, radians. 0 = as placed. The idle sweep is not
## included: this answers "where is it aiming", which is what the caller asked.
func get_aim_yaw() -> float:
	return _aim_yaw


## Idle motion: the base emplacement, every mounted module and (for The Congregation) the summoned
## mobs, each on its own period and every one of them offset by this tower's hex phase. Driven by wall
## clock exactly like the aim is, so it freezes with the game and never touches the simulation.
func _step_idle(delta: float) -> void:
	if tower_instance == null:
		return
	var tid: String = tower_instance.get_type_id()
	var animated: bool = _TowerIdleAnimation.is_animated(tid)
	if not animated and not _TowerIdleAnimation.has_scan(tid):
		return
	if delta > 0.0:
		_idle_t += delta
		_since_aim += delta
		_apply_pose(_authored_base, Vector3.ZERO, _TowerIdleAnimation.base_transform(tid, _idle_t, _idle_phase))
		for node_id: String in _module_motion.keys():
			var record: Dictionary = _module_motion[node_id] as Dictionary
			_apply_pose(
				record.get("pivot") as Node3D,
				record.get("at", Vector3.ZERO) as Vector3,
				_TowerIdleAnimation.module_transform(tid, node_id, _idle_t, _idle_phase))
	_step_scan(tid, delta)


## Sets one part's pose. [param at] is the part's rest position: the pose's offset is applied ON TOP of
## it, so a part with no motion is left exactly where it was authored.
func _apply_pose(node: Node3D, at: Vector3, pose: Dictionary) -> void:
	if not is_instance_valid(node):
		return
	node.rotation = pose["rotation"] as Vector3
	node.position = at + (pose["offset"] as Vector3)
	node.scale = pose["scale"] as Vector3


## The idle muzzle sweep: a slow drift across the gun's own front while it has nothing to shoot at,
## ramped in and out so it never snaps. It writes ONLY [_scan_yaw], which the aim adds to its heading --
## so a tower that takes a target simply stops scanning and keeps aiming.
func _step_scan(tid: String, delta: float) -> void:
	var spec: Dictionary = _TowerIdleAnimation.scan_spec(tid)
	if spec.is_empty() or not _aim_enabled:
		_scan_env = 0.0
		_scan_yaw = 0.0
		return
	if delta > 0.0:
		# Wrapped at the sweep's own period: identical motion, but the phase cannot grow without bound
		# over a long run.
		_scan_phase = fposmod(_scan_phase + delta, maxf(0.5, float(spec.get("period", 26.0))))
		var want: float = 1.0 if _since_aim >= float(spec.get("delay", 2.5)) else 0.0
		var ramp: float = float(spec.get("ramp_in", 2.5)) if want > _scan_env else float(spec.get("ramp_out", 1.2))
		_scan_env = move_toward(_scan_env, want, delta / maxf(0.05, ramp))
	_scan_yaw = _TowerIdleAnimation.scan_yaw(tid, _scan_phase, _scan_env)


## [param delta] is the aim's clock (scaled by the game speed, so a tower at 3x trains 3x faster);
## [param idle_delta] is the ambient clock, which is deliberately NOT speed-scaled -- a sway is
## wallpaper, not gameplay, and a tower that fidgets three times as fast at 3x reads as a fault. Both
## are zero while the game is paused. Omit [param idle_delta] and the aim's clock is used.
func update_combat_status(delta: float = 0.0, idle_delta: float = -1.0) -> void:
	_step_idle(idle_delta if idle_delta >= 0.0 else delta)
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
		_sync_ghost_meshes()


func _sync_blocker_meshes() -> void:
	var count: int = tower_instance.active_blockers.size()
	# Authored mobs first, one model per BRANCH; the procedural cultist token is the fallback the
	# registry falls back to loudly, so a missing GLB degrades instead of vanishing.
	var authored: Dictionary = _AuthoredBlockerModels.get_blocker(tower_instance.branch)
	var blocker_mesh: ArrayMesh
	var blocker_mat: Material = null
	if not authored.is_empty():
		blocker_mesh = authored["mesh"] as ArrayMesh
		blocker_mat = authored.get("material") as Material
	else:
		blocker_mesh = _PlaceholderModels.get_blocker_mesh(tower_instance.branch)
	while _blocker_container.get_child_count() < count or _blocker_label_container.get_child_count() < count:
		var bm := MeshInstance3D.new()
		bm.mesh = blocker_mesh
		if blocker_mat != null:
			# One material shared by every blocker of this branch: it is never tinted per instance.
			bm.material_override = blocker_mat
		else:
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.5
			mat.albedo_color = Color.WHITE
			bm.material_override = mat
		_blocker_container.add_child(bm)
		# The HP text is a SIBLING of the token, not its child: the token is scaled by its idle breath,
		# and a label that inherited that scale would visibly pulse in size every few seconds.
		var hp_lbl := Label3D.new()
		hp_lbl.name = "BlockerHpLabel"
		hp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hp_lbl.font_size = 18
		hp_lbl.pixel_size = 0.0065
		_blocker_label_container.add_child(hp_lbl)
	while _blocker_container.get_child_count() > count:
		var last_c: Node = _blocker_container.get_child(_blocker_container.get_child_count() - 1)
		_blocker_container.remove_child(last_c)
		last_c.queue_free()
	while _blocker_label_container.get_child_count() > count:
		var last_l: Node = _blocker_label_container.get_child(_blocker_label_container.get_child_count() - 1)
		_blocker_label_container.remove_child(last_l)
		last_l.queue_free()

	var tid: String = tower_instance.get_type_id()
	var branch: int = tower_instance.branch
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
		if blocker_mat != null:
			node.material_override = blocker_mat
		# Idle: a mob breathes and sways, weighted by its branch, and lurches while it is actually
		# body-checking something. The per-index phase offsets it from the rest of the ring -- a rank of
		# mobs swaying in unison looks like one object, not like several cultists.
		var mob_pose: Dictionary = _TowerIdleAnimation.blocker_transform(
			tid, branch, is_engaged, _idle_t, _idle_phase + float(i) * 1.7)
		node.global_position = b_world + offset + (mob_pose["offset"] as Vector3)
		node.rotation = mob_pose["rotation"] as Vector3
		node.scale = mob_pose["scale"] as Vector3

		var cur_hp: float = float(b_info.get("hp", 60.0))
		var max_hp: float = maxf(1.0, float(b_info.get("max_hp", 60.0)))
		var hp_ratio: float = clampf(cur_hp / max_hp, 0.0, 1.0)
		var lbl: Label3D = _blocker_label_container.get_child(i) as Label3D
		if lbl != null:
			lbl.global_position = b_world + offset + Vector3(0.0, 0.58, 0.0)
			var next_hp_txt: String = "%d/%d" % [ceili(cur_hp), ceili(max_hp)]
			if lbl.text != next_hp_txt:
				lbl.text = next_hp_txt
			if is_engaged or hp_ratio < 0.99:
				lbl.modulate = Color(1.0, 0.35, 0.35, 1.0).lerp(Color(0.45, 1.0, 0.55, 1.0), hp_ratio)
			else:
				lbl.modulate = Color(0.85, 0.95, 0.88, 0.85)


## Martyr's Chorus (Revealed T4): every fallen blocker rises as a ghost for 8 s at the hex where it
## fell. The simulation has always tracked `active_ghosts`; this is the token that makes them visible,
## drifting, swelling and fading as the timer runs out.
func _sync_ghost_meshes() -> void:
	var ghosts: Array = tower_instance.active_ghosts
	var count: int = ghosts.size()
	var ghost: Dictionary = _AuthoredBlockerModels.get_ghost()
	if ghost.is_empty():
		count = 0
	while _ghost_container.get_child_count() < count:
		var gm := MeshInstance3D.new()
		gm.name = "Ghost"
		gm.mesh = ghost["mesh"] as ArrayMesh
		# A DUPLICATE of the template per token: the alpha is animated as it fades, and mutating the
		# shared material would fade every ghost on the board with it.
		var mat: StandardMaterial3D = (ghost["material"] as StandardMaterial3D).duplicate() as StandardMaterial3D
		gm.material_override = mat
		_ghost_container.add_child(gm)
	while _ghost_container.get_child_count() > count:
		var last_c: Node = _ghost_container.get_child(_ghost_container.get_child_count() - 1)
		_ghost_container.remove_child(last_c)
		last_c.queue_free()
	if count == 0:
		return

	var duration: float = maxf(0.1, tower_instance.get_behavior_param("martyrs_chorus", "ghost_duration", 8.0))
	var t_sec: float = float(Time.get_ticks_msec()) * 0.001
	for i in range(count):
		var g: Dictionary = ghosts[i]
		var node: MeshInstance3D = _ghost_container.get_child(i) as MeshInstance3D
		var hex: Vector2i = g.get("hex", tower_instance.hex) as Vector2i
		var remain: float = clampf(float(g.get("remaining", 0.0)), 0.0, duration)
		var frac: float = remain / duration
		# They rise, drift apart a little and swell as they go: a rising shape, not a static prop.
		var angle: float = float(i) * TAU / float(maxi(1, count))
		var drift := Vector3(cos(angle) * 0.10, 0.0, sin(angle) * 0.10)
		var bob: float = sin(t_sec * 2.2 + float(i) * 1.9) * 0.05
		var rise: float = 0.10 + 0.10 * (1.0 - frac)
		node.global_position = _HexMath.hex_to_world(hex, rise) + drift + Vector3(0.0, bob, 0.0)
		node.scale = Vector3.ONE * (0.92 + 0.18 * (1.0 - frac))
		var mat: StandardMaterial3D = node.material_override as StandardMaterial3D
		if mat != null:
			var col: Color = mat.albedo_color
			col.a = 0.16 + 0.42 * frac
			mat.albedo_color = col
			mat.emission_energy_multiplier = 0.30 + 0.90 * frac
