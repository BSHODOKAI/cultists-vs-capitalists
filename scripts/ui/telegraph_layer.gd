## TelegraphLayer
##
## Displays screen banners (e.g. Stars Are Right, Boss Ability Telegraphs,
## Next Faction Announced) and off-screen edge arrows pointing toward world-space
## ability telegraphs outside the current camera viewport.
class_name TelegraphLayer
extends Control

const _HexMath = preload("res://scripts/core/hex_math.gd")

## Vertical placement and height of the banner bar, and of the larger, pulsing
## bar used for run Events so they read as a distinct, unmissable event.
const _BANNER_TOP: float = 92.0
const _BANNER_HEIGHT: float = 56.0
const _EVENT_BANNER_HEIGHT: float = 96.0

var _banner_root: Control
var _banner_panel: Panel
var _banner_style: StyleBoxFlat
var _banner_label: Label
var _banner_timer: float = 0.0
var _banner_tween: Tween
var _banner_pulse_tween: Tween
var _arrow_labels: Array[Label] = []
var _active_offscreen_events: Array[Dictionary] = []

## Full-screen radial vignette used for the RECKONING danger flash. Edges-only so a
## dire warning is felt even when the player is looking at the other end of the map,
## without washing out the play area the way a flat full-screen tint would.
var _flash_rect: TextureRect
var _flash_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_connect_signals()


func _build_ui() -> void:
	# Danger vignette FIRST, so every banner (added later) draws on top of it.
	_build_flash_vignette()

	# Full-width banner bar: a tinted panel with a bright accent border and a
	# bold, outlined, centred label so announcements are legible over any scene.
	_banner_root = Control.new()
	_banner_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner_root.offset_left = 0.0
	_banner_root.offset_right = 0.0
	_banner_root.offset_top = _BANNER_TOP
	_banner_root.offset_bottom = _BANNER_TOP + _BANNER_HEIGHT
	_banner_root.visible = false
	add_child(_banner_root)

	_banner_panel = Panel.new()
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_style = StyleBoxFlat.new()
	_banner_style.bg_color = Color(0.06, 0.05, 0.09, 0.9)
	_banner_style.border_color = Color(1.0, 0.85, 0.30)
	_banner_style.border_width_top = 3
	_banner_style.border_width_bottom = 3
	_banner_style.content_margin_left = 18.0
	_banner_style.content_margin_right = 18.0
	_banner_style.content_margin_top = 6.0
	_banner_style.content_margin_bottom = 6.0
	_banner_panel.add_theme_stylebox_override("panel", _banner_style)
	_banner_root.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_root.add_child(_banner_label)


## Builds the RECKONING danger vignette: a full-rect TextureRect whose radial gradient
## is transparent in the centre and hot at the edges. Hidden at zero alpha until fired.
func _build_flash_vignette() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.88, 0.10, 0.72, 0.0))
	grad.set_color(1, Color(0.88, 0.10, 0.72, 0.9))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256

	_flash_rect = TextureRect.new()
	_flash_rect.texture = tex
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_flash_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.modulate.a = 0.0
	add_child(_flash_rect)


func _connect_signals() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	# A DOCTRINE DRAFT opens in the left rail the intermission after a SURVIVED reckoning: the
	# banner names the moment once, in the bone-white of the cult's own vows (never an enemy hue).
	if gs.has_signal("doctrine_draft_opened"):
		gs.connect("doctrine_draft_opened", func(_options: Array) -> void:
			show_banner(
				"A DOCTRINE IS OFFERED\nSwear one policy in the left rail — each card carries its bill.",
				4.5,
				VisualThemeData.DOCTRINE_COLOR,
				true
			)
		)
	# The draft does not hold the wave, so a busy intermission can swallow the one announcement.
	# While it waits it speaks up once per intermission -- quieter than the offer, impossible to
	# miss forever (the first Phase C run left a draft face-up for 22 waves).
	if gs.has_signal("doctrine_draft_reminder"):
		gs.connect("doctrine_draft_reminder", func(_wave: int) -> void:
			show_banner(
				"A DOCTRINE STILL WAITS\nSwear one card in the left rail. The bill stands until you do.",
				3.5,
				VisualThemeData.DOCTRINE_COLOR
			)
		)
	gs.connect("event_triggered", func(_event_id: String, _display_name: String, category: int, banner_text: String, banner_color: Color) -> void:
		var tag: String = "BUFF" if category == 0 else "DEBUFF"
		show_banner("WAVE %d EVENT  [ %s ]\n%s" % [int(gs.get("current_wave")), tag, banner_text], 5.5, banner_color, true)
	)
	# Corporate Directives are the ONE warning served in advance (the Intel panel carries the
	# whole notice through the build phase) -- this banner restates it at wave start so the
	# rules of the night are said out loud, in the enemy's register rather than the dark's.
	if gs.has_signal("wave_directives_served"):
		gs.connect("wave_directives_served", func(entries: Array) -> void:
			if entries.is_empty():
				return
			var names: PackedStringArray = []
			for d_var: Variant in entries:
				names.append(String((d_var as Dictionary).get("display_name", "DIRECTIVE")))
			show_banner(
				"NOTICE SERVED — %d CORPORATE DIRECTIVE%s IN FORCE\n%s" % [
					entries.size(),
					"" if entries.size() == 1 else "S",
					", ".join(names)
				],
				5.0,
				VisualThemeData.DIRECTIVE_NOTICE_COLOR
			)
		)
	gs.connect("next_faction_announced", func(fac: String, _logo: String) -> void:
		var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
		var lanes_cnt: int = pgen.get_lane_count() if pgen != null else 1
		if lanes_cnt > 1:
			show_banner("COMPANY DROP LANDED (%d LANES ACTIVE)! Next Corporate Faction: %s" % [lanes_cnt, fac.replace("_", " ").to_upper()], 4.8, Color(1.0, 0.62, 0.22))
		else:
			show_banner("PATH EXTENDED! Next Corporate Faction: %s" % fac.replace("_", " ").to_upper(), 4.5, Color(0.45, 0.95, 1.0))
	)
	if gs.has_signal("fork_preview_ready"):
		gs.connect("fork_preview_ready", func(cands: Array, _sel_idx: int) -> void:
			show_banner(
				"COMPANY DROP — PICK A ROUTE [R]. %d on the map; the wave waits." % cands.size(),
				4.5,
				Color(1.0, 0.48, 0.18),
				true
			)
		)
	if gs.has_signal("fork_decision_attention_requested"):
		gs.connect("fork_decision_attention_requested", func(_reason: String) -> void:
			var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
			if pgen == null or not pgen.preview_is_fork:
				return
			show_banner("PICK A ROUTE [R] — the wave is held.", 3.0, Color(1.0, 0.58, 0.22))
		)
	if gs.has_signal("fork_candidate_selected"):
		gs.connect("fork_candidate_selected", func(_sel_idx: int, cand: Dictionary) -> void:
			# The banner names the route AND wears its colour -- the same hue as its ribbon on the map
			# and its card in the decision panel -- so "ROUTE B HELD" points at a road the player can
			# find without hunting for a legend.
			var r_lbl: String = String(cand.get("label", "Route")).to_upper()
			var c_hexes: int = (cand.get("new_hexes", []) as Array).size()
			var c_crushed: int = (cand.get("condemned_hexes", []) as Array).size()
			var crushed_str: String = ", %d crushed" % c_crushed if c_crushed > 0 else ", nothing crushed"
			var route_idx: int = int(cand.get("candidate_index", _sel_idx))
			show_banner(
				"%s HELD — %d hexes%s. Drop lands after the boss; wave ready." % [r_lbl, c_hexes, crushed_str],
				4.0,
				VisualThemeData.fork_route_color(route_idx)
			)
		)
	if gs.has_signal("towers_crushed_by_fork"):
		gs.connect("towers_crushed_by_fork", func(lane_id: int, crushed: Array, b_off: int, b_scr: int) -> void:
			show_banner(
				"%d TOWER(S) CRUSHED BY COMPANY DROP! +%d Off / +%d Scrap Kill Bounty on Lane #%d!" % [
					crushed.size(), b_off, b_scr, lane_id + 1
				],
				5.2,
				Color(1.0, 0.35, 0.35)
			)
		)
	gs.connect("wave_started", func(_w: int) -> void:
		if _banner_root != null and _banner_root.visible and (
			_banner_label.text.begins_with("PATH EXTENDED!")
			or _banner_label.text.begins_with("COMPANY DROP LANDED")
		):
			_banner_root.visible = false
			_banner_timer = 0.0
	)
	gs.connect("ability_telegraphed", _on_ability_telegraphed)
	gs.connect("reckoning_started", _on_reckoning_started)
	if gs.has_signal("settlement_called"):
		gs.connect("settlement_called", _on_settlement_called)
	# THE GRID's two loud beats: the moment the block trips (OVERDRAWN -- sealed, announced at wave
	# end so the whole build phase can answer it) and the wave where the rigs actually go dark.
	if gs.has_signal("load_shedding_called"):
		gs.connect("load_shedding_called", _on_grid_overdrawn_called)
		gs.connect("load_shedding_started", _on_load_shedding_started)
		gs.connect("load_shedding_settled", _on_load_shedding_settled)
	if gs.has_signal("corruption_stage_changed"):
		gs.connect("corruption_stage_changed", _on_corruption_stage_changed)
	gs.connect("objective_state_changed", _on_objective_state_changed)


func show_banner(text: String, duration: float = 3.0, col: Color = Color(1.0, 0.85, 0.30), emphasis: bool = false) -> void:
	if _banner_root == null:
		return
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", col)
	_banner_label.add_theme_font_size_override("font_size", 30 if emphasis else 22)
	_banner_style.border_color = col
	_banner_style.border_width_top = 5 if emphasis else 3
	_banner_style.border_width_bottom = 5 if emphasis else 3
	_banner_style.bg_color = Color(col.r * 0.16, col.g * 0.16, col.b * 0.16, 0.9)
	_banner_root.offset_top = _BANNER_TOP
	_banner_root.offset_bottom = _BANNER_TOP + _measure_banner_height(emphasis)
	_banner_root.visible = true
	_banner_timer = duration
	_animate_banner_in(emphasis)


## Returns the bar height needed to fit the current (possibly multi-line) banner
## text, so long event descriptions never spill past the bordered bar.
func _measure_banner_height(emphasis: bool) -> float:
	var min_h: float = _EVENT_BANNER_HEIGHT if emphasis else _BANNER_HEIGHT
	if _banner_label == null or _banner_label.text.is_empty():
		return min_h
	var avail_w: float = (size.x if size.x > 0.0 else get_viewport_rect().size.x) - 48.0
	var font: Font = _banner_label.get_theme_font("font")
	if font == null:
		return min_h
	var fs: int = _banner_label.get_theme_font_size("font_size")
	var text_size: Vector2 = font.get_multiline_string_size(
		_banner_label.text, HORIZONTAL_ALIGNMENT_CENTER, maxf(240.0, avail_w), fs
	)
	return maxf(min_h, text_size.y + 22.0)


## Fades the banner in and, for emphasised (event) banners, pulses the background
## so it flashes against the action rather than blending into it.
func _animate_banner_in(emphasis: bool) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _banner_pulse_tween != null and _banner_pulse_tween.is_valid():
		_banner_pulse_tween.kill()
	_banner_root.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_root, "modulate:a", 1.0, 0.16)
	if emphasis:
		_banner_pulse_tween = create_tween().set_loops(3)
		_banner_pulse_tween.tween_property(_banner_style, "bg_color:a", 0.5, 0.22)
		_banner_pulse_tween.tween_property(_banner_style, "bg_color:a", 0.9, 0.22)


## THE RECKONING: Rogue Entities have woken. Nothing else in the game announces them
## (they carry no BOSS tag), so this is the player's one warning that a wall of tanky,
## tower-disabling, 3-lives-a-leak units just entered from the far spawn end. Banner
## states the number and the per-leak cost; the vignette makes it felt from anywhere;
## the edge arrow shows WHERE they came in (usually off-camera).
## The Corruption meter is a LADDER, and this is how the player feels it become one: crossing
## into a new stage announces itself once, at the wave it happens, naming the stage. Only stages
## flagged `omen` announce (the safe first stage stays quiet), so "Taint -> Omens" is the first
## time the danger is legible -- long before the meter can kill.
func _on_corruption_stage_changed(_stage_index: int, stage_name: String, omen: bool) -> void:
	if not omen:
		return
	show_banner(
		"CORRUPTION RISES  [ %s ]\nThe rot deepens: the cult's power grows -- and so does its hunger."
			% stage_name,
		4.5,
		Color(0.86, 0.30, 0.42)
	)


## A site flipping to CAPTURED is the one objective event the player has to notice: the ground under
## their own towers now works for the enemy, and until now only the ring's colour said so. The flip
## lands at wave END (ObjectiveSystem.end_wave), so it never competes with a wave-start alarm.
## Reclaiming is announced quietly -- it is the payoff of the counterplay, not an alarm.
func _on_objective_state_changed(instance: ObjectiveInstance, old_state: int, new_state: int) -> void:
	if instance == null:
		return
	if new_state == ObjectiveInstance.State.CAPTURED:
		show_banner(
			"!! SITE SEIZED: %s !!\n%s" % [
				instance.get_display_name().to_upper(),
				instance.get_seizure_message(),
			],
			5.0,
			Color(1.0, 0.42, 0.22)
		)
	elif old_state == ObjectiveInstance.State.CAPTURED and new_state == ObjectiveInstance.State.CLAIMED:
		show_banner(
			"SITE RECLAIMED: %s\nA cult tower stands on this ground again." % instance.get_display_name().to_upper(),
			3.5,
			Color(0.55, 0.95, 0.70)
		)


## THE DEBT IS CALLED: the meter reached its ceiling mid-wave and the pack is now SEALED -- it will
## be collected when the next wave starts. This is the moment the run's slow pressure becomes an
## announced fact, so the player gets a whole build phase to brace, spend, or accept it.
func _on_settlement_called(rogue_count: int, severity: int, leak_cost: int) -> void:
	var noun: String = "ENTITY" if rogue_count == 1 else "ENTITIES"
	var lines: Array[String] = [
		"!! THE DEBT IS CALLED !!",
		"%d ROGUE %s WILL BE COLLECTED WHEN THE NEXT WAVE STARTS - EACH LEAK COSTS %d LIVES!" % [
			rogue_count, noun, leak_cost
		],
		"The call is sealed: nothing lowers it now. Spend Corruption before it fills next time.",
	]
	if severity > 0:
		lines.append("The debt is +%d - these ones are stronger." % severity)
	show_banner("\n".join(lines), 6.5, Color(0.90, 0.16, 0.78), true)
	_flash_danger()


## OVERDRAWN: the Scrap path's block tripped. Nothing is dying yet -- what is coming is an OUTAGE,
## not a pack -- so the banner stays in the utility register (amber, no danger vignette) and names
## the one fix. It fires at wave end, giving the whole build phase to answer it.
func _on_grid_overdrawn_called(overage: int, _next_wave: int) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var queued: bool = gs != null and not bool(gs.call("will_grid_shed_next_wave"))
	var lines: Array[String] = [
		"!! THE GRID IS OVERDRAWN !!",
		"%d OVER FEED -- LOAD SHEDDING IS CALLED AND SEALED." % overage,
	]
	if queued:
		lines.append("It queues behind the next wave's danger beat, then hits the first clean wave.")
	else:
		lines.append("Every rig runs unreliable on the next wave, then settles back to its built-in Jank.")
	lines.append("The bill is paid in downtime, never in lives: add capacity or cool the rigs.")
	show_banner("\n".join(lines), 6.0, VisualThemeData.GRID_OVER_COLOR, true)


## LOAD SHEDDING: the outage itself. Stated at wave start, in one line -- the player has already
## read the warning in the build phase; this is the reckoning of it, not a fresh alarm.
func _on_load_shedding_started(_wave_number: int) -> void:
	show_banner(
		"LOAD SHEDDING\nEvery rig is unreliable tonight. The account settles when the wave ends.",
		4.5,
		VisualThemeData.GRID_OVER_COLOR
	)


## The EBB, made visible: the account cleared and every rig dropped back to its built-in Jank.
func _on_load_shedding_settled(_wave_number: int) -> void:
	show_banner(
		"GRID SETTLED\nRigs are back to their built-in Jank -- the account is clear.",
		3.5,
		VisualThemeData.GRID_COLOR
	)


func _on_reckoning_started(
	rogue_count: int, severity: int, leak_cost: int, spawn_world_pos: Vector3, kind: String = "corruption"
) -> void:
	# THE LEDGER and a Corruption reckoning are the same THREAT but not the same CAUSE, and the
	# player needs to tell them apart: one says "get under the line", the other says "you have been
	# at this a long time and the debt is due". Same three-channel alert, different words.
	var is_ledger: bool = kind == "ledger"
	var col := Color(0.72, 0.42, 0.10) if is_ledger else Color(0.90, 0.16, 0.78)
	var noun: String = "ENTITY HAS" if rogue_count == 1 else "ENTITIES HAVE"
	var lines: Array[String] = [
		"!! THE LEDGER COMES DUE !!" if is_ledger else "!! THE SETTLEMENT !!",
		"%d ROGUE %s WOKEN - EACH LEAK COSTS %d LIVES!" % [rogue_count, noun, leak_cost],
		"They disable your towers as they pass. Put them down.",
	]
	if severity > 0:
		lines.append(
			("The debt is +%d - these ones are stronger." % severity) if is_ledger
			else ("Settlement +%d - these ones are stronger." % severity)
		)
	# The FIRST reckoning is a softened warning shot (see TowerSystem.get_effective_reckoning_severity):
	# one short line, so the player reads the survivable pack as a lesson, not as luck.
	var tsys: TowerSystem = null
	var gs_node: Node = get_node_or_null("/root/GameState")
	if gs_node != null:
		tsys = gs_node.get("tower_system") as TowerSystem
	# The Ledger is a standing tax that does NOT go away by fixing the meter, so its one line says
	# so outright rather than repeating the corruption advice that would not help here.
	if is_ledger:
		lines.append("A standing debt, not the meter: Penance will not stop the next one.")
	else:
		# The cycle's EBB, stated at the only moment it is felt: the account is clear again -- the
		# meter, the debt, AND the Rogues' escalation (a pack that is survived does not arm an
		# unbeatable next one).
		lines.append("The account settles: Corruption, Rite debt and the Rogues' level reset to 0.")
		if tsys != null and tsys.meter_settlements() == 1:
			lines.append("First settlement - softened. Spend Corruption before the ceiling next time.")
	show_banner("\n".join(lines), 6.5, col, true)
	_flash_danger()

	# Directional marker toward the spawn. Dedup by label so a second Reckoning while
	# one marker is still alive refreshes it rather than stacking overlapping arrows.
	var marker_label: String = "LEDGER" if is_ledger else "ROGUES"
	var world_pos: Vector3 = spawn_world_pos
	if world_pos == Vector3.ZERO:
		world_pos = _HexMath.hex_to_world(Vector2i.ZERO, 0.6)
	for existing: Dictionary in _active_offscreen_events:
		if String(existing.get("label", "")) == marker_label:
			existing["world_pos"] = world_pos
			existing["remaining"] = maxf(float(existing.get("remaining", 0.0)), 6.5)
			return
	if _active_offscreen_events.size() < 6:
		_active_offscreen_events.append({
			"world_pos": world_pos,
			"label": marker_label,
			"remaining": 6.5,
		})


## Pulses the danger vignette three times, then fades it out. Kills any in-flight flash
## first so back-to-back Reckonings restart the pulse cleanly instead of fighting a tween.
func _flash_danger() -> void:
	if _flash_rect == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_rect.modulate.a = 0.0
	_flash_tween = create_tween()
	for i in range(3):
		_flash_tween.tween_property(_flash_rect, "modulate:a", 0.85, 0.16)
		_flash_tween.tween_property(_flash_rect, "modulate:a", 0.10, 0.22)
	_flash_tween.tween_property(_flash_rect, "modulate:a", 0.0, 0.5)


func _on_ability_telegraphed(ev: Dictionary) -> void:
	var ab_id: String = String(ev.get("ability_id", ""))
	var hex: Vector2i = ev.get("hex", Vector2i.ZERO) as Vector2i
	var lead: float = maxf(1.8, float(ev.get("lead_time", 2.0)))

	match ab_id:
		"SurgePricing":
			show_banner("SIREN: Surge Pricing Incoming (+30% Syndicate Speed)!", lead, Color(1.0, 0.45, 0.25))
		"Restructuring":
			show_banner("CHAIRMAN RESTRUCTURING: Phase Shift & Escorts!", lead, Color(0.85, 0.85, 1.0))
		"LeveragedBuyout":
			show_banner("LEVERAGED BUYOUT: Destroy Bid Drone or Cleanse Tower!", lead, Color(1.0, 0.25, 0.65))
		"SameDayDelivery":
			show_banner("SAME-DAY DELIVERY: Supply Pods Dropping!", lead, Color(0.35, 0.90, 1.0))
		"HoldingCompany":
			var meta: Dictionary = ev.get("metadata", {}) as Dictionary
			show_banner("HOLDING COMPANY PROTOCOL: %s" % String(meta.get("active_mechanic", "")).to_upper(), 2.5, Color(1.0, 0.88, 0.35))

	# Deduplicate off-screen telegraph markers by ability_id so mass regular abilities don't stack overlapping labels
	for existing: Dictionary in _active_offscreen_events:
		if String(existing.get("label", "")) == ab_id:
			existing["world_pos"] = _HexMath.hex_to_world(hex, 0.5)
			existing["remaining"] = maxf(float(existing.get("remaining", 0.0)), lead)
			return

	if _active_offscreen_events.size() < 6:
		_active_offscreen_events.append({
			"world_pos": _HexMath.hex_to_world(hex, 0.5),
			"label": ab_id,
			"remaining": lead,
		})


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_root != null:
			_banner_root.visible = false

	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var vp_rect: Rect2 = get_viewport().get_visible_rect() if get_viewport() != null else Rect2(0, 0, 1152, 648)

	for i in range(_active_offscreen_events.size() - 1, -1, -1):
		_active_offscreen_events[i]["remaining"] = float(_active_offscreen_events[i]["remaining"]) - delta
		if float(_active_offscreen_events[i]["remaining"]) <= 0.0:
			_active_offscreen_events.remove_at(i)

	_update_edge_arrows(cam, vp_rect)


func _update_edge_arrows(cam: Camera3D, vp_rect: Rect2) -> void:
	for lbl: Label in _arrow_labels:
		lbl.visible = false
	if cam == null or _active_offscreen_events.is_empty():
		return

	var margin: float = 28.0
	var inner_rect := Rect2(margin, margin, vp_rect.size.x - margin * 2.0, vp_rect.size.y - margin * 2.0)

	var arrow_idx: int = 0
	for item: Dictionary in _active_offscreen_events:
		var wp: Vector3 = item["world_pos"] as Vector3
		var sp: Vector2 = cam.unproject_position(wp)
		if inner_rect.has_point(sp) and not cam.is_position_behind(wp):
			continue
		var clamped := Vector2(
			clampf(sp.x, inner_rect.position.x, inner_rect.end.x),
			clampf(sp.y, inner_rect.position.y, inner_rect.end.y)
		)
		while _arrow_labels.size() <= arrow_idx:
			var nl := Label.new()
			nl.add_theme_font_size_override("font_size", 14)
			nl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
			add_child(nl)
			_arrow_labels.append(nl)
		var arrow_lbl: Label = _arrow_labels[arrow_idx]
		arrow_lbl.text = "[! %s !]" % String(item["label"])
		arrow_lbl.position = clamped - Vector2(40.0, 10.0)
		arrow_lbl.visible = true
		arrow_idx += 1
