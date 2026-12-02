extends Node
## LIVE-PATH verification for idle animation.
##
## The guard tests drive a bare [TowerView] and the capture harness poses towers by hand. Neither proves
## the thing the game actually runs, which is:
##     MainSceneController._process -> TowerFactory.update_all_statuses(aim_delta, idle_delta)
##         -> TowerView.update_combat_status
## with the aim clock (speed-scaled) and the ambient clock (not speed-scaled) as two separate arguments.
##
## This rig instances the REAL `scenes/main.tscn`, builds towers through the REAL player commands
## (spend -> place -> `tower_placed_on_hex` -> `spawn_tower_view` -> upgrade), lets the simulation AND the
## view layer run for a few seconds, and then reports what the views did -- twice, 1.5 s apart, so the
## log shows the idle clock advancing and the pose changing rather than merely existing.
##
## Run it with the editor's play button (or `run_scene`) and read the log: it never quits, so the run ends
## on a screenshot of the towers standing in the live game. It is a VIEW-layer check, so it funds itself
## with `debug_start_*` (which marks the run debug-tainted) rather than pretending to have earned it.

const _TowerFactory = preload("res://scripts/world/tower_factory.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")

const TOWERS: Array = ["hexed_nail_gun", "chanting_choir", "the_congregation"]
## Unlocked per tower, in ladder order, so each view mounts a real upgrade state (T2 + an exclusive T3).
const UPGRADES: Dictionary = {
	"hexed_nail_gun": ["rapid_cycling", "drone_feeder"],
	"chanting_choir": ["deeper_harmony", "dissonant_hymn"],
	"the_congregation": ["bigger_flock", "picket_line"],
}
## Blocker mobs to stand on the lane beside the Congregation, so the mob idle path is exercised too.
const BLOCKER_COUNT := 4
const FUNDS := 6000
const SETTLE_SECONDS := 4.0
const SAMPLE_GAP := 1.5
const SCAN_RADIUS := 4


func _ready() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		push_error("verify_live: no GameState autoload")
		return
	gs.set("debug_start_offerings", FUNDS)
	gs.set("debug_start_scrap", FUNDS)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var tsys: TowerSystem = gs.get("tower_system") as TowerSystem
	var factory: TowerFactory = main.get("tower_factory") as TowerFactory
	if tsys == null or factory == null:
		push_error("verify_live: the run did not set up (tower_system=%s, factory=%s)" % [tsys, factory])
		return
	print("[verify_live] run up: state=%d wave=%d" % [gs.get("current_state"), gs.get("current_wave")])

	var placed: Array[Vector2i] = []
	for tower_id: String in TOWERS:
		var hex: Vector2i = _find_hex(tsys, tower_id)
		if hex.x == 0 and hex.y == 0:
			push_error("verify_live: no buildable hex found for '%s'" % tower_id)
			continue
		var inst: TowerInstance = gs.call("request_place_tower", hex, tower_id) as TowerInstance
		if inst == null:
			push_error("verify_live: could not place '%s' at %s" % [tower_id, str(hex)])
			continue
		placed.append(hex)
		print("[verify_live] placed '%s' at %s (tower_id %d, cost ok)" % [tower_id, str(hex), inst.tower_id])
		for node_id: String in UPGRADES.get(tower_id, []) as Array:
			var ok: bool = bool(gs.call("request_upgrade_tower", hex, node_id))
			print("[verify_live]   + upgrade '%s' -> %s" % [node_id, "ok" if ok else "REFUSED"])

	var cong: Vector2i = _hex_of(tsys, "the_congregation")
	if cong != Vector2i.ZERO:
		_stand_blockers(gs, tsys, cong)

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	var a: Dictionary = _snapshot(factory)
	print("[verify_live] --- sample 1 (after %.0fs of run) ---" % SETTLE_SECONDS)
	_dump(a)
	await get_tree().create_timer(SAMPLE_GAP).timeout
	var b: Dictionary = _snapshot(factory)
	print("[verify_live] --- sample 2 (%.1fs later) ---" % SAMPLE_GAP)
	_dump(b)
	_compare(a, b)


# --- world -------------------------------------------------------------------

## A hex this tower may legally stand on, scanning outward from the base.
func _find_hex(tsys: TowerSystem, tower_id: String) -> Vector2i:
	for q: int in range(-SCAN_RADIUS, SCAN_RADIUS + 1):
		for r: int in range(-SCAN_RADIUS, SCAN_RADIUS + 1):
			var hex := Vector2i(q, r)
			if tsys.can_place_tower(hex, tower_id):
				return hex
	return Vector2i.ZERO


func _hex_of(tsys: TowerSystem, tower_id: String) -> Vector2i:
	for t: TowerInstance in tsys.towers.values():
		if t.get_type_id() == tower_id:
			return t.hex
	return Vector2i.ZERO


## Stands mobs on the PATH hex beside the Congregation, which is where the sim puts them -- the view is
## the thing under test here, and it only draws blockers the instance says are alive.
func _stand_blockers(gs: Node, tsys: TowerSystem, cong: Vector2i) -> void:
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	if pgen == null:
		return
	var station: Vector2i = cong
	var found: bool = false
	for h: Vector2i in pgen.path_hexes:
		if _HexMath.distance(h, cong) == 1:
			station = h
			found = true
			break
	var inst: TowerInstance = tsys.towers_by_hex.get(cong) as TowerInstance
	if inst == null:
		return
	inst.active_blockers.clear()
	for i: int in range(BLOCKER_COUNT):
		inst.active_blockers.append({
			"id": i + 1, "hp": 60.0, "max_hp": 60.0, "hex": station,
			"engaged_unit_id": 7 if i == 0 else -1,
		})
	print("[verify_live] stood %d blockers on %s (a path hex beside the tower: %s)"
		% [BLOCKER_COUNT, str(station), found])


# --- reporting ---------------------------------------------------------------

## Everything the view layer is supposed to be driving, read back off the live nodes.
func _snapshot(factory: TowerFactory) -> Dictionary:
	var out: Dictionary = {}
	for tower_id: int in factory.views.keys():
		var view: TowerView = factory.views[tower_id] as TowerView
		if not is_instance_valid(view):
			continue
		var parts: Dictionary = {}
		for node_id: String in view._module_motion.keys():
			var pivot: Node3D = (view._module_motion[node_id] as Dictionary)["pivot"] as Node3D
			parts[node_id] = pivot.rotation
		out[view.tower_instance.get_type_id()] = {
			"view": view,
			"t": view._idle_t,
			"phase": view._idle_phase,
			"base": view._authored_base.rotation,
			"base_pos": view._authored_base.position,
			"modules": parts,
			"aim": view.get_aim_yaw(),
			"scan": view._scan_yaw,
			"mobs": view._blocker_container.get_child_count(),
		}
	return out


func _dump(sample: Dictionary) -> void:
	for type_id: String in sample.keys():
		var e: Dictionary = sample[type_id] as Dictionary
		var view: TowerView = e["view"] as TowerView
		var base: Vector3 = e["base"] as Vector3
		var pos: Vector3 = e["base_pos"] as Vector3
		var mods: Array[String] = []
		for node_id: String in (e["modules"] as Dictionary).keys():
			var d: Vector3 = (e["modules"] as Dictionary)[node_id] as Vector3
			mods.append("%s(%.2f,%.2f,%.2f)" % [node_id, rad_to_deg(d.x), rad_to_deg(d.y), rad_to_deg(d.z)])
		print("[verify_live] %s: idle_t=%.2f phase=%.2f aim=%.1f scan=%.1f mobs=%d base(%.2f,%.2f,%.2f) y=%.4f | %s"
			% [type_id, e["t"], e["phase"], rad_to_deg(e["aim"]), rad_to_deg(e["scan"]), e["mobs"],
				rad_to_deg(base.x), rad_to_deg(base.y), rad_to_deg(base.z), pos.y, ", ".join(mods)])
		if type_id == "the_congregation":
			var lbl_scale: Array[String] = []
			for i: int in range(view._blocker_label_container.get_child_count()):
				var lb: Label3D = view._blocker_label_container.get_child(i) as Label3D
				lbl_scale.append("%.3f" % lb.scale.x)
			print("[verify_live]   mob HP labels: %s (scale MUST stay 1.0)" % ", ".join(lbl_scale))


## The two samples must differ, and the clock must have moved by the gap: a live path that never fed the
## idle clock would otherwise pass every guard test and still show a motionless board.
func _compare(a: Dictionary, b: Dictionary) -> void:
	var moved: int = 0
	var still: Array[String] = []
	for type_id: String in a.keys():
		if not b.has(type_id):
			continue
		var ea: Dictionary = a[type_id] as Dictionary
		var eb: Dictionary = b[type_id] as Dictionary
		var dt: float = float(eb["t"]) - float(ea["t"])
		if dt < SAMPLE_GAP * 0.5:
			still.append("%s (idle clock advanced only %.2fs)" % [type_id, dt])
			continue
		var view: TowerView = eb["view"] as TowerView
		var parts_changed: bool = (view._authored_base.rotation as Vector3).distance_to(ea["base"] as Vector3) > 0.00001
		for node_id: String in (eb["modules"] as Dictionary).keys():
			var pa: Vector3 = (ea["modules"] as Dictionary)[node_id] as Vector3
			var pb: Vector3 = (eb["modules"] as Dictionary)[node_id] as Vector3
			if pa.distance_to(pb) > 0.00001:
				parts_changed = true
		if parts_changed:
			moved += 1
		else:
			still.append("%s (pose did not change)" % type_id)
	if still.is_empty():
		print("[verify_live] PASS: %d/%d towers advanced their idle clock AND changed pose" % [moved, moved])
	else:
		print("[verify_live] FAIL: %d moved, %s" % [moved, ", ".join(still)])
