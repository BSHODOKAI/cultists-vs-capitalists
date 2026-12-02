## Idle-animation guard.
##
## The authored towers and their summoned mobs breathe from `TowerIdleAnimation` and `TowerView` applies
## it. The failures this suite exists to catch, none of which one screenshot would reveal:
##   * an authored tower shipping with NO idle entry, so the newest art is the only still thing on the
##     board (and nobody notices, because "still" is what every other tower used to be),
##   * an entry naming a module the tower does not ship — dead config that silently never moves,
##   * an amplitude drifting past the cap into a tower that visibly shakes,
##   * a term with a constant offset (a cosine, or a phase shift) that leaves the tower not quite where
##     it was placed, for the whole run,
##   * the coffee-into-the-keyboard one: the mob's HP label inheriting the token's idle SCALE, so every
##     blocker's health text pulses in size as it breathes,
##   * the idle muzzle sweep REPLACING the aim instead of riding on top of it.
##
## It reads the real registry and drives the real view, so a newly authored tower is covered the moment
## it is registered.
extends Node

const _TowerIdleAnimation = preload("res://scripts/world/tower_idle_animation.gd")
const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")
const _TowerView = preload("res://scripts/world/tower_view.gd")
const _TowerInstance = preload("res://scripts/towers/tower_instance.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")

const TILT_AXES: Array = ["pitch", "yaw", "roll"]
## The tower with a muzzle to sweep.
const AIMED_TOWER := "hexed_nail_gun"
## The tower with summoned mobs.
const MOB_TOWER := "the_congregation"


# --- the table ---------------------------------------------------------------

func test_01_every_authored_tower_is_animated() -> void:
	for id: String in _AuthoredTowerModels.TOWERS.keys():
		assert(_TowerIdleAnimation.is_animated(id),
			"'%s' ships authored art but has no idle entry: it would be the only still tower on the board" % id)
	for id: String in _TowerIdleAnimation.animated_ids():
		assert(_AuthoredTowerModels.has_tower(id),
			"'%s' has an idle entry but no authored tower, so the entry can never be seen" % id)


func test_02_animated_modules_are_real_module_nodes() -> void:
	for id: String in _TowerIdleAnimation.animated_ids():
		var shipped: Array = _AuthoredTowerModels.get_module_ids(id)
		var named: Array = _TowerIdleAnimation.animated_module_ids(id)
		assert(not named.is_empty(), "'%s' animates no modules at all" % id)
		for node_id: String in named:
			assert(shipped.has(node_id),
				"'%s' animates '%s', which this tower does not ship (dead config)" % [id, node_id])


func test_03_amplitudes_stay_inside_the_caps() -> void:
	for id: String in _TowerIdleAnimation.animated_ids():
		_check_caps("%s base" % id, _TowerIdleAnimation.base_spec(id), _TowerIdleAnimation.MAX_BASE_TILT_DEG)
		var mods: Dictionary = _TowerIdleAnimation.module_specs(id)
		for node_id: String in mods.keys():
			_check_caps("%s/%s" % [id, node_id], mods[node_id] as Dictionary,
				_TowerIdleAnimation.MAX_MODULE_TILT_DEG)
		var blockers: Dictionary = _TowerIdleAnimation.blocker_specs(id)
		for key: String in blockers.keys():
			_check_caps("%s blockers/%s" % [id, key], blockers[key] as Dictionary,
				_TowerIdleAnimation.MAX_BLOCKER_TILT_DEG)


## Every term is a SINE, so the rest pose at t = 0 (with no tower phase) is the identity: nothing in
## the table can carry a constant offset into where a tower stands. The per-tower hex phase below is
## the deliberate exception, and it is a phase, not an offset.
func test_04_every_spec_starts_at_the_rest_pose() -> void:
	for entry: Dictionary in _all_specs():
		var tag: String = entry["tag"]
		var pose: Dictionary = _TowerIdleAnimation.eval(entry["spec"] as Dictionary, 0.0, 0.0)
		assert((pose["rotation"] as Vector3).length() < 0.000001, "%s is already rotated at t = 0" % tag)
		assert(is_zero_approx((pose["offset"] as Vector3).y), "%s is already displaced at t = 0" % tag)
		assert(is_equal_approx((pose["scale"] as Vector3).x, 1.0), "%s is already scaled at t = 0" % tag)


func test_05_motion_repeats_and_actually_moves() -> void:
	for entry: Dictionary in _all_specs():
		var tag: String = entry["tag"]
		var spec: Dictionary = entry["spec"] as Dictionary
		var moved: bool = false
		for axis: String in _TowerIdleAnimation.axes():
			if _TowerIdleAnimation.peak(spec, axis) > 0.0:
				moved = true
		assert(moved, "%s declares no motion at all (dead config)" % tag)

		if not _TowerIdleAnimation.is_single_period(spec):
			continue
		# One rate for every axis: the whole pose must repeat exactly, or the loop drifts.
		var period: float = float(spec.get("period", _TowerIdleAnimation.DEFAULT_PERIOD))
		var a: Dictionary = _TowerIdleAnimation.eval(spec, 2.5, 0.0)
		var b: Dictionary = _TowerIdleAnimation.eval(spec, 2.5 + period, 0.0)
		assert((a["rotation"] as Vector3).distance_to(b["rotation"] as Vector3) < 0.000001,
			"%s does not repeat after one period of %.2fs" % [tag, period])


func test_06_the_sweep_is_bounded_and_only_a_gun_gets_one() -> void:
	var spec: Dictionary = _TowerIdleAnimation.scan_spec(AIMED_TOWER)
	assert(not spec.is_empty(), "'%s' should have an idle sweep" % AIMED_TOWER)
	for id: String in _TowerIdleAnimation.animated_ids():
		var s: Dictionary = _TowerIdleAnimation.scan_spec(id)
		if s.is_empty():
			continue
		assert(_AuthoredTowerModels.has_aim(id),
			"'%s' has an idle sweep but no muzzle bearing: there is nothing to sweep" % id)
		var span: float = float(s.get("span_deg", 0.0))
		assert(span > 0.0 and span <= _TowerIdleAnimation.MAX_SCAN_DEG,
			"'%s' sweeps %.1f deg, outside 0..%.1f" % [id, span, _TowerIdleAnimation.MAX_SCAN_DEG])
		assert(float(s.get("delay", 0.0)) > 0.0,
			"'%s' sweeps with no delay: it would fight the aim the instant it went quiet" % id)
		assert(float(s.get("ramp_in", 0.0)) > 0.0 and float(s.get("ramp_out", 0.0)) > 0.0,
			"'%s' sweeps with no ramp: it would snap on and off mid-swing" % id)
		assert(float(s.get("period", 0.0)) > 0.0, "'%s' sweeps with no period" % id)

	assert(is_zero_approx(_TowerIdleAnimation.scan_yaw(AIMED_TOWER, 3.0, 0.0)),
		"a fully suppressed sweep must be exactly zero")
	var span: float = float(spec.get("span_deg", 0.0))
	var period: float = float(spec.get("period", 26.0))
	var lo: float = INF
	var hi: float = -INF
	for i: int in range(128):
		var deg: float = rad_to_deg(_TowerIdleAnimation.scan_yaw(AIMED_TOWER, float(i) / 128.0 * period, 1.0))
		lo = minf(lo, deg)
		hi = maxf(hi, deg)
	assert(absf(hi - span) < 0.001 and absf(lo + span) < 0.001,
		"the sweep should reach +/-%.1f deg, got %.1f/%.1f" % [span, lo, hi])


func test_07_the_mobs_breathe_like_a_crowd_not_a_chorus_line() -> void:
	var specs: Dictionary = _TowerIdleAnimation.blocker_specs(MOB_TOWER)
	assert(not specs.is_empty(), "'%s' summons mobs but they have no idle entry" % MOB_TOWER)

	var branches: Array = [
		_UpgradeNode.Branch.SHARED, _UpgradeNode.Branch.REVEALED,
		_UpgradeNode.Branch.RIGGED, _UpgradeNode.Branch.RITE,
	]
	var lo: float = INF
	var hi: float = -INF
	for b: int in branches:
		var w: float = _TowerIdleAnimation.blocker_weight(b)
		assert(w > 0.0, "branch %d has no idle weight" % b)
		lo = minf(lo, w)
		hi = maxf(hi, w)
	assert(hi > lo, "every branch wears the same weight, so the branch reads nowhere")

	# The composed pose -- the heaviest branch, standing AND engaged -- stays inside the mob cap.
	var cap: float = _TowerIdleAnimation.MAX_BLOCKER_TILT_DEG
	for b: int in branches:
		for i: int in range(64):
			var t: float = float(i) / 64.0 * 12.0
			var pose: Dictionary = _TowerIdleAnimation.blocker_transform(MOB_TOWER, b, true, t, 0.7)
			var tilt: float = rad_to_deg((pose["rotation"] as Vector3).length())
			assert(tilt <= cap, "an engaged mob tilts %.1f deg, over the %.1f deg cap" % [tilt, cap])
			assert(absf((pose["offset"] as Vector3).y) <= _TowerIdleAnimation.MAX_OFFSET,
				"an engaged mob bobs %.3f, over the cap" % absf((pose["offset"] as Vector3).y))

	# Engaged must actually look engaged: the lurch has to add something.
	var extra: float = 0.0
	for i: int in range(64):
		var t: float = float(i) / 64.0 * 8.0
		var idle_x: float = (_TowerIdleAnimation.blocker_transform(MOB_TOWER, 0, false, t, 0.4)["rotation"] as Vector3).x
		var busy_x: float = (_TowerIdleAnimation.blocker_transform(MOB_TOWER, 0, true, t, 0.4)["rotation"] as Vector3).x
		extra = maxf(extra, absf(busy_x - idle_x))
	assert(rad_to_deg(extra) > 0.5, "an engaged mob moves no differently from an idle one")

	# A tower with no mobs needs no special case at the call site.
	var none: Dictionary = _TowerIdleAnimation.blocker_transform(AIMED_TOWER, 0, true, 3.0, 1.0)
	assert((none["rotation"] as Vector3) == Vector3.ZERO and (none["offset"] as Vector3) == Vector3.ZERO
			and is_equal_approx((none["scale"] as Vector3).x, 1.0),
		"a tower with no blockers must produce the identity pose")


func test_13_phase_offsets_de_synchronise_neighbours() -> void:
	var seen: Dictionary = {}
	for q: int in range(-6, 7):
		for r: int in range(-6, 7):
			var p: float = _TowerIdleAnimation.phase_for_hex(Vector2i(q, r))
			assert(p >= 0.0 and p < TAU, "hex (%d,%d) has phase %.3f, outside 0..TAU" % [q, r, p])
			seen[snappedf(p, 0.0001)] = true
	assert(seen.size() > 140, "169 hexes collapsed onto only %d phases" % seen.size())
	assert(is_equal_approx(_TowerIdleAnimation.phase_for_hex(Vector2i(3, -2)),
		_TowerIdleAnimation.phase_for_hex(Vector2i(3, -2))), "a hex must keep its phase for the whole run")
	assert(not is_equal_approx(_TowerIdleAnimation.phase_for_hex(Vector2i.ZERO),
		_TowerIdleAnimation.phase_for_hex(Vector2i(1, 0))), "adjacent hexes share a phase")


# --- the view ----------------------------------------------------------------

func test_08_the_view_animates_the_base_and_every_module() -> void:
	var owned: Array = _AuthoredTowerModels.get_module_ids(AIMED_TOWER)
	var view: TowerView = _make_view(AIMED_TOWER, owned, _UpgradeNode.Branch.SHARED)
	view.update_combat_status(0.0, 0.0)

	var base_before: Vector3 = view._authored_base.rotation
	assert(base_before.length() < 0.000001, "a freshly placed tower is already tilted")
	var pivots: Array = []
	for node_id: String in owned:
		var pivot: Node3D = (view._module_motion[node_id] as Dictionary).get("pivot") as Node3D
		assert(is_instance_valid(pivot), "'%s' owns '%s' but has no pivot to move it" % [AIMED_TOWER, node_id])
		pivots.append([node_id, pivot, pivot.rotation])

	view.update_combat_status(0.0, 1.7)
	assert(view._authored_base.rotation.distance_to(base_before) > 0.00001,
		"the base emplacement never moved")
	for entry: Array in pivots:
		var pivot: Node3D = entry[1] as Node3D
		assert(pivot.rotation.distance_to(entry[2] as Vector3) > 0.00001,
			"'%s' never moved" % entry[0])
	_drop(view)


## A tower with no idle entry is left EXACTLY as placed, and pays nothing for the feature.
func test_09_an_unregistered_tower_is_left_alone() -> void:
	var td: TowerData = load("res://data/towers/tithe_box.tres") as TowerData
	assert(td != null, "could not load the tithe_box TowerData")
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(_TowerInstance.new(1, td, Vector2i.ZERO) as TowerInstance, null)
	view.update_combat_status(0.0, 3.0)
	assert(is_zero_approx(view._idle_t), "an unregistered tower ran the idle clock anyway")
	assert(view._authored_base.rotation == Vector3.ZERO, "an unregistered tower was moved")
	_drop(view)


## The module mesh is baked in the TOWER's space, so the pivot is what makes a module swing about its
## own bracket instead of about the middle of the hex.
func test_10_module_pivots_sit_on_their_own_anchors() -> void:
	for id: String in _TowerIdleAnimation.animated_ids():
		var owned: Array = _AuthoredTowerModels.get_module_ids(id)
		var view: TowerView = _make_view(id, owned, _UpgradeNode.Branch.SHARED)
		view.update_combat_status(0.0, 0.0)
		for node_id: String in owned:
			var record: Dictionary = view._module_motion.get(node_id, {}) as Dictionary
			assert(not record.is_empty(), "'%s' owns '%s' but has no motion record" % [id, node_id])
			var at: Vector3 = _AuthoredTowerModels.get_module(id, node_id).get("at", Vector3.ZERO) as Vector3
			var pivot: Node3D = record["pivot"] as Node3D
			assert(pivot.position.is_equal_approx(at),
				"'%s/%s' hinges at %s, not at its anchor %s" % [id, node_id, pivot.position, at])
			var mesh: Node3D = pivot.get_child(0) as Node3D
			assert(mesh != null and mesh.position.is_equal_approx(-at),
				"'%s/%s' does not hang its mesh off the pivot, so the anchor would drift" % [id, node_id])
		_drop(view)


## The HP text hangs off its own container: a token is scaled by its idle breath, and a label parented
## to it would pulse in size with every breath.
func test_11_the_hp_label_never_inherits_the_mob_breath() -> void:
	var inst: TowerInstance = _instance(MOB_TOWER, [], _UpgradeNode.Branch.SHARED)
	inst.active_blockers.append({"hp": 45.0, "max_hp": 60.0, "hex": Vector2i(1, 0), "engaged_unit_id": -1})
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(inst, null)
	view.update_combat_status(0.0, 0.0)

	assert(view._blocker_container.get_child_count() == 1, "the view must draw one token per blocker")
	assert(view._blocker_label_container.get_child_count() == 1, "the view must draw one HP label per blocker")
	var token: MeshInstance3D = view._blocker_container.get_child(0) as MeshInstance3D
	var lbl: Label3D = view._blocker_label_container.get_child(0) as Label3D
	assert(not token.is_ancestor_of(lbl),
		"the HP label hangs off the animated token, so the mob's breath will pulse its size")

	var breathed: bool = false
	for i: int in range(64):
		view.update_combat_status(0.0, 0.05)
		if not token.scale.is_equal_approx(Vector3.ONE):
			breathed = true
		assert(lbl.scale.is_equal_approx(Vector3.ONE), "the HP label's scale followed the mob's breath")
		assert(is_equal_approx(lbl.pixel_size, 0.0065), "the HP label's pixel size was mutated in place")
	assert(breathed, "the blocker never breathed at all")
	_drop(view)


## The sweep must never be able to take the gun off its target: it is an offset ON TOP of the trained
## heading, not a replacement for it.
func test_12_the_sweep_rides_on_top_of_the_aim() -> void:
	var view: TowerView = _make_view(AIMED_TOWER, [], _UpgradeNode.Branch.SHARED)
	assert(view._aim_enabled, "'%s' must have aim enabled" % AIMED_TOWER)
	view.set_aim_world_position(view.global_position + Vector3(-6.0, 0.0, -2.0))
	var want: float = view._target_yaw

	var swept: float = 0.0
	# Long enough to converge, then long enough for the sweep to engage fully AND keep swinging.
	for i: int in range(300):
		view.update_combat_status(0.1, 0.1)
		swept = maxf(swept, absf(view._scan_yaw))
	assert(is_equal_approx(view.get_aim_yaw(), want),
		"the emplacement never settled on its target bearing")
	for i: int in range(200):
		view.update_combat_status(0.1, 0.1)
		swept = maxf(swept, absf(view._scan_yaw))
		assert(is_equal_approx(view.get_aim_yaw(), want),
			"the idle sweep dragged the trained heading off its target")
	assert(swept > 0.001, "the sweep never engaged, so this test proved nothing")
	assert(absf(wrapf(view._model_root.rotation.y - (view.get_aim_yaw() + view._scan_yaw), -PI, PI)) < 0.000001,
		"the rendered heading must be the trained heading plus the sweep")
	_drop(view)


func test_14_a_paused_frame_leaves_the_pose_exactly_where_it_was() -> void:
	var view: TowerView = _make_view(AIMED_TOWER, [], _UpgradeNode.Branch.SHARED)
	view.update_combat_status(0.0, 1.3)
	var clock: float = view._idle_t
	var pose: Vector3 = view._authored_base.rotation
	assert(clock > 0.0 and pose.length() > 0.0, "the tower did not move on an unpaused frame")
	for i: int in range(10):
		view.update_combat_status(0.0, 0.0)
	assert(is_equal_approx(view._idle_t, clock), "a paused frame advanced the idle clock")
	assert(view._authored_base.rotation == pose, "a paused frame moved the tower")
	_drop(view)


# --- helpers -----------------------------------------------------------------

func _check_caps(tag: String, spec: Dictionary, max_tilt_deg: float) -> void:
	for axis: String in TILT_AXES:
		var deg: float = _TowerIdleAnimation.peak(spec, axis)
		assert(deg <= max_tilt_deg,
			"%s: %s swings %.1f deg, over the %.1f deg cap" % [tag, axis, deg, max_tilt_deg])
	var bob: float = _TowerIdleAnimation.peak(spec, "bob")
	assert(bob <= _TowerIdleAnimation.MAX_OFFSET,
		"%s: bob %.3f is over the %.3f cap" % [tag, bob, _TowerIdleAnimation.MAX_OFFSET])
	var breath: float = _TowerIdleAnimation.peak(spec, "breath")
	assert(breath <= _TowerIdleAnimation.MAX_BREATH,
		"%s: breath %.3f is over the %.3f cap" % [tag, breath, _TowerIdleAnimation.MAX_BREATH])
	for axis: String in _TowerIdleAnimation.axes():
		if not spec.has(axis):
			continue
		var declared: float = _declared(spec, axis)
		var got: float = _TowerIdleAnimation.peak(spec, axis)
		assert(absf(got - declared) <= 0.01 * maxf(declared, 1.0),
			"%s: %s evaluates to %.4f but declares %.4f (a mistyped key?)" % [tag, axis, got, declared])


func _declared(spec: Dictionary, axis: String) -> float:
	var v: Variant = spec.get(axis, 0.0)
	if v is Dictionary:
		return float((v as Dictionary).get("amp", 0.0))
	return float(v)


## Every spec in the table, tagged for a readable assertion message.
func _all_specs() -> Array:
	var out: Array = []
	for id: String in _TowerIdleAnimation.animated_ids():
		out.append({"tag": "%s base" % id, "spec": _TowerIdleAnimation.base_spec(id)})
		var mods: Dictionary = _TowerIdleAnimation.module_specs(id)
		for node_id: String in mods.keys():
			out.append({"tag": "%s/%s" % [id, node_id], "spec": mods[node_id]})
		var blockers: Dictionary = _TowerIdleAnimation.blocker_specs(id)
		for key: String in blockers.keys():
			out.append({"tag": "%s blockers/%s" % [id, key], "spec": blockers[key]})
	return out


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


func _make_view(tower_id: String, owned: Array, branch: int) -> TowerView:
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(_instance(tower_id, owned, branch), null)
	return view


func _drop(view: TowerView) -> void:
	remove_child(view)
	view.free()
