extends Node3D
## Capture harness for tower and mob IDLE ANIMATION.
##
## Idle motion is a handful of pixels at the game's default camera, so a single screenshot cannot show
## it -- what has to be judged is the RANGE of the pose. Every tower plate therefore puts FOUR copies of
## the tower in a row at four consecutive idle times: same phase, only the clock differs, so the strip
## compares silhouettes directly. Each is shot twice -- at the game's default orthographic size and close
## up -- because the honest question is "can you tell it is alive while managing a city", not "is it
## pretty when zoomed in".
##
## Lighting is READ OUT OF `scenes/main.tscn` (never hand-tuned: a hand-tuned key once made a whole asset
## pass read amber), and every plate prints the pose numbers that produced it, so the image is backed by
## values rather than by an impression.
##
## Bump BUILD_TAG on every rebuild: view_image caches by path, so a reused name shows the old shot.
##
## Two plate families are NOT built from a live [TowerView], because a view's blocker tokens are placed
## in WORLD space from their own hex, so several views cannot be posed side by side:
##   * `mobs_phases_*`   -- bare mob tokens posed through [code]TowerIdleAnimation.blocker_transform[/code],
##                          the same call the view makes, at four idle times.
##   * `mobs_branches_*` -- the same tokens, one per branch, all engaged.
## The RING and ENGAGED plates DO use a live view, which is where the real arrangement (including the
## per-index de-sync and the engaged lunge) can be seen.

const _TowerView = preload("res://scripts/world/tower_view.gd")
const _TowerInstance = preload("res://scripts/towers/tower_instance.gd")
const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")
const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")
const _AuthoredBlockerModels = preload("res://scripts/world/authored_blocker_models.gd")
const _TowerIdleAnimation = preload("res://scripts/world/tower_idle_animation.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")

const BUILD_TAG := "idle_v1"
const OUT_DIR := "res://graphics_generation/idle/captures/"
const MOB_TOWER := "the_congregation"

## The game camera's fixed view axis (yaw 45 deg, pitch 35 deg), its default size, and its MINIMUM --
## the closest a player can actually get (`CameraRig` is orthographic 7..48). A legibility plate must
## stay inside that range or it judges a view the game never has.
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)
const GAME_SIZE := 18.0
const GAME_CLOSE := 7.0
## Asset review only: this is NOT a zoom the game can reach, and no plate taken here may be used to
## argue that something is legible in play.
const INSPECT_SIZE := 1.4
## Two towers' footprints never overlap: the widest authored base is ~1.73 u across.
const STRIP_SPACING := 1.9
## Where the strip looks: the middle of the row.
const STRIP_Y := 0.45

## The ambient samples. ~0.9 s apart, so every period in the table (0.11 s .. 9 s) has moved a visible
## fraction of its cycle, and the whole window sits inside one sweep of the nail gun's 26 s scan.
##
## A strip samples a sine at four INSTANTS, so sample spacing and a part's period interact: four frames
## a quarter-period apart show the full swing, four frames 0.2 of a period apart show four nearly equal
## poses. The tower spacing below happens to be a quarter of the congregation's 3.6 s base sway, which is
## why that strip reads; a part whose period is far from the spacing can look static in a plate even
## though it is not, which is why every plate PRINTS the pose it drew.
const SAMPLE_TIMES: Array = [0.0, 0.9, 1.8, 2.7]
## The mobs' own samples: a quarter of the standing sway's 4.6 s period, so the strip spans a full
## swing rather than a quarter of one.
const MOB_TIMES: Array = [0.0, 1.15, 2.3, 3.45]
## The nail gun's sweep samples: chosen so the sweep is fully engaged (> 2.5 s delay) and sits at four
## distinctly different bearings across its 26 s cycle, including both extremes.
const SCAN_TIMES: Array = [0.0, 7.0, 15.0, 23.0]
const BRANCH_LABELS: Array = ["SHARED", "REVEALED", "RIGGED", "RITE"]
const BRANCHES: Array = [0, 1, 2, 3]


func _ready() -> void:
	_apply_game_lighting()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.02
	cam.far = 400.0
	cam.current = true
	add_child(cam)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	for tower_id: String in _TowerIdleAnimation.animated_ids():
		await _tower_strip(cam, tower_id)

	await _scan_strip(cam)
	await _mob_plates(cam)

	get_tree().quit()


## Four copies of one tower at four idle times: the pose range in ONE plate.
func _tower_strip(cam: Camera3D, tower_id: String) -> void:
	_clear_actors()
	var middle: Vector3 = _strip_centre(SAMPLE_TIMES.size())
	for i: int in range(SAMPLE_TIMES.size()):
		var t: float = float(SAMPLE_TIMES[i])
		var view: TowerView = _add_tower(tower_id, Vector3(float(i) * STRIP_SPACING, 0.0, 0.0))
		# THE STRIP ISOLATES TIME, so every copy is pinned to the same phase: with the per-hex phases
		# left in, two copies would differ for two reasons at once and the plate would prove nothing.
		view._idle_phase = 0.0
		view.update_combat_status(0.0, t)
		_add_label(Vector3(float(i) * STRIP_SPACING, 1.55, 0.0), "t=%.1fs" % t)
		_print_pose("%s t=%.1f" % [tower_id, t], view)
	await _shoot(cam, "%s_strip_default" % tower_id, middle, GAME_SIZE, 20.0, true)
	await _shoot(cam, "%s_strip_close" % tower_id, middle, GAME_CLOSE, 20.0, true)


## The nail gun's idle sweep, at bearings across one 26 s cycle. The tower has no target in this harness,
## which is exactly the state that arms the sweep in the game.
func _scan_strip(cam: Camera3D) -> void:
	_clear_actors()
	var tower_id := "hexed_nail_gun"
	var middle: Vector3 = _strip_centre(SCAN_TIMES.size())
	for i: int in range(SCAN_TIMES.size()):
		var t: float = float(SCAN_TIMES[i])
		var view: TowerView = _add_tower(tower_id, Vector3(float(i) * STRIP_SPACING, 0.0, 0.0))
		view._idle_phase = 0.0
		view.update_combat_status(0.0, t)
		_add_label(Vector3(float(i) * STRIP_SPACING, 1.55, 0.0), "t=%.0fs  yaw=%.0f deg"
			% [t, rad_to_deg(view._scan_yaw)])
		print("[%s] sweep %s t=%.1f: env=%.2f yaw=%.1f deg" % [
			BUILD_TAG, tower_id, t, view._scan_env, rad_to_deg(view._scan_yaw)])
	await _shoot(cam, "nail_gun_sweep", middle, GAME_CLOSE, 20.0, true)


## Mob plates: the pose range at four times, the branch weighting with all four engaged, and two plates
## of the REAL arrangement (a live view's ring, and a live view with every blocker engaged).
func _mob_plates(cam: Camera3D) -> void:
	_clear_actors()
	var specs: Dictionary = _TowerIdleAnimation.blocker_specs(MOB_TOWER)
	if specs.is_empty():
		push_error("capture_idle: '%s' has no blocker idle entry" % MOB_TOWER)
		return

	# 1. The pose range: at the closest zoom the player can reach, at the game's default, and at an
	# inspection zoom for the asset itself. MOB_TIMES, not SAMPLE_TIMES: the strip must span the mobs'
	# own period or all four frames land on the same phase and the plate proves nothing.
	var centre := Vector3(float(MOB_TIMES.size() - 1) * 0.45 * 0.5, 0.25, 0.0)
	for i: int in range(MOB_TIMES.size()):
		var t: float = float(MOB_TIMES[i])
		_add_mob_token(0, Vector3(float(i) * 0.45, 0.0, 0.0), t, false, 0.0, "t=%.2fs" % t)
	await _shoot(cam, "mobs_phases_close", centre, GAME_CLOSE, 12.0, true)
	await _shoot(cam, "mobs_phases_default", centre, GAME_SIZE, 12.0, true)
	await _shoot(cam, "mobs_phases_inspect", centre, INSPECT_SIZE, 12.0, true)

	# 2. One mob per BRANCH, all engaged. INSPECTION zoom, deliberately: the branch weighting is a
	# fraction of a degree on a 0.55 u figure, so at any zoom the game has these four are the same
	# picture. This plate is evidence that the weighting exists, NOT that it reads in play.
	_clear_actors()
	for i: int in range(BRANCHES.size()):
		_add_mob_token(int(BRANCHES[i]), Vector3(float(i) * 0.45, 0.0, 0.0), 2.2, true, 0.0,
			"w=%.2f" % _TowerIdleAnimation.blocker_weight(int(BRANCHES[i])))
	await _shoot(cam, "mobs_branches_engaged", centre, INSPECT_SIZE, 12.0, true)

	# 3. The real arrangement: a live view's own ring (per-index de-sync) and every blocker engaged.
	await _live_mob_view(cam, false, GAME_CLOSE, "mobs_ring_live")
	await _live_mob_view(cam, false, INSPECT_SIZE, "mobs_ring_inspect")
	await _live_mob_view(cam, true, GAME_CLOSE, "mobs_engaged_live")


func _live_mob_view(cam: Camera3D, engaged: bool, size: float, tag: String) -> void:
	_clear_actors()
	var hex := Vector2i(2, 0)
	var station: Vector2i = hex + Vector2i(0, 1)
	var inst: TowerInstance = _instance(MOB_TOWER, [], _UpgradeNode.Branch.RIGGED, hex)
	for i: int in range(4):
		inst.active_blockers.append({
			"id": i + 1, "hp": 60.0, "max_hp": 60.0, "hex": station,
			"engaged_unit_id": 7 if engaged else -1,
		})
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(inst, null)
	view.update_combat_status(0.0, 1.4)
	var mob_centre: Vector3 = _HexMath.hex_to_world(station, 0.3)
	await _shoot(cam, tag, mob_centre, size, 12.0, true)
	print("[%s] %s: %d blockers, engaged=%s, size=%.1f" % [
		BUILD_TAG, tag, inst.active_blockers.size(), engaged, size])


# --- scene building ----------------------------------------------------------

## A live [TowerView] owning EVERY module of its type, so one plate shows the whole idle vocabulary.
func _add_tower(tower_id: String, at: Vector3) -> TowerView:
	var owned: Array = _AuthoredTowerModels.get_module_ids(tower_id)
	var inst: TowerInstance = _instance(tower_id, owned, _UpgradeNode.Branch.SHARED, Vector2i.ZERO)
	var view: TowerView = _TowerView.new()
	add_child(view)
	view.setup(inst, null)
	view.position = at
	view.update_combat_status(0.0, 0.0)
	return view


## A bare mob token in the pose [TowerView] would give it, at [param t] seconds of idle.
func _add_mob_token(branch: int, at: Vector3, t: float, engaged: bool, phase: float, label: String) -> MeshInstance3D:
	var entry: Dictionary = _AuthoredBlockerModels.get_blocker(branch)
	if entry.is_empty():
		push_error("capture_idle: no authored blocker for branch %d" % branch)
		return null
	var pose: Dictionary = _TowerIdleAnimation.blocker_transform(MOB_TOWER, branch, engaged, t, phase)
	var mi := MeshInstance3D.new()
	mi.name = "Mob_%s_%s" % [BRANCH_LABELS[branch], label]
	mi.mesh = entry["mesh"] as ArrayMesh
	mi.material_override = entry.get("material") as Material
	mi.position = at + (pose["offset"] as Vector3)
	mi.rotation = pose["rotation"] as Vector3
	mi.scale = pose["scale"] as Vector3
	add_child(mi)
	_add_label(at + Vector3(0.0, 0.95, 0.0), "%s %s" % [BRANCH_LABELS[branch], label])
	print("[%s] mob %s %s: pitch=%.2f roll=%.2f bob=%.3f scale=%.3f" % [
		BUILD_TAG, BRANCH_LABELS[branch], label,
		rad_to_deg((pose["rotation"] as Vector3).x), rad_to_deg((pose["rotation"] as Vector3).z),
		(pose["offset"] as Vector3).y, (pose["scale"] as Vector3).x])
	return mi


func _instance(tower_id: String, owned: Array, branch: int, hex: Vector2i) -> TowerInstance:
	var td: TowerData = load("res://data/towers/%s.tres" % tower_id) as TowerData
	if td == null:
		push_error("capture_idle: could not load TowerData for '%s'" % tower_id)
		return null
	var inst := _TowerInstance.new(1, td, hex) as TowerInstance
	for n: String in owned:
		inst.unlocked_upgrade_ids.append(n)
	inst.tier = 4 if not owned.is_empty() else 1
	inst.branch = branch
	return inst


## Clears every actor, keeping the rig: each plate family starts from an empty stage, or the previous
## strip would still be standing in the next one's frame.
func _clear_actors() -> void:
	for c: Node in get_children():
		if c is Camera3D or c is WorldEnvironment or c is DirectionalLight3D:
			continue
		remove_child(c)
		c.free()


## Billboarded caption, so a plate names its own phases without needing the README open.
func _add_label(at: Vector3, text: String) -> void:
	var lbl := Label3D.new()
	lbl.name = "Caption_%s" % text.replace(" ", "_")
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48
	lbl.pixel_size = 0.0035
	lbl.modulate = Color(1.0, 0.95, 0.7, 1.0)
	lbl.position = at
	add_child(lbl)


## The pose numbers behind a tower plate: the base emplacement and every mounted module, in degrees.
func _print_pose(tag: String, view: TowerView) -> void:
	var parts: Array[String] = []
	var base: Vector3 = view._authored_base.rotation
	parts.append("base(%.2f,%.2f,%.2f)" % [rad_to_deg(base.x), rad_to_deg(base.y), rad_to_deg(base.z)])
	for node_id: String in view._module_motion.keys():
		var pivot: Node3D = (view._module_motion[node_id] as Dictionary)["pivot"] as Node3D
		var deg: Vector3 = pivot.rotation
		parts.append("%s(%.2f,%.2f,%.2f)" % [node_id, rad_to_deg(deg.x), rad_to_deg(deg.y), rad_to_deg(deg.z)])
	print("[%s] pose %s: %s" % [BUILD_TAG, tag, ", ".join(parts)])


func _strip_centre(count: int) -> Vector3:
	return Vector3(float(count - 1) * STRIP_SPACING * 0.5, STRIP_Y, 0.0)


# --- plumbing ----------------------------------------------------------------

func _shoot(cam: Camera3D, tag: String, look: Vector3, size: float, dist: float, save: bool) -> void:
	cam.size = size
	cam.position = look + VIEW_DIR * dist
	cam.look_at(look, Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not save:
		return
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("%s%s_%s.png" % [OUT_DIR, BUILD_TAG, tag]))
	print("[%s] %s -> %s" % [BUILD_TAG, tag, _stats(img)])


func _apply_game_lighting() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var probe: Node = packed.instantiate()
	var we := probe.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dl := probe.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if we != null and we.environment != null:
		var env: Environment = (we.environment as Environment).duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		var holder := WorldEnvironment.new()
		holder.environment = env
		add_child(holder)
		print("[lighting] ambient=%s e=%.2f tonemap=%d" % [
			str(env.ambient_light_color), env.ambient_light_energy, env.tonemap_mode])
	if dl != null:
		var key := DirectionalLight3D.new()
		key.transform = dl.transform
		key.light_color = dl.light_color
		key.light_energy = dl.light_energy
		key.shadow_enabled = true
		add_child(key)
		print("[lighting] key=%s e=%.2f" % [str(dl.light_color), dl.light_energy])
	probe.free()


## Mean colour of the lit pixels, subsampled: it is a sanity check on the plate, not a measurement.
func _stats(img: Image) -> String:
	var sum := Vector3.ZERO
	var n := 0
	for y: int in range(0, img.get_height(), 2):
		for x: int in range(0, img.get_width(), 2):
			var c: Color = img.get_pixel(x, y)
			if c.r + c.g + c.b <= 0.05:
				continue
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return "no model pixels"
	var mean: Vector3 = sum / float(n)
	return "model_px=%d mean RGB=(%.3f,%.3f,%.3f) R/B=%.2f" % [
		n, mean.x, mean.y, mean.z, mean.x / maxf(mean.z, 0.001)]
