## IntelPanel
##
## Displays the next wave's Intel payload (unit categories without exact counts,
## active faction logo, boss name and signature mechanic, Stars Are Right banner,
## next faction logo after a boss dies, and a "View" button that moves the camera
## to the path preview).
class_name IntelPanel
extends PanelContainer

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _PlaceholderIcons = preload("res://scripts/ui/placeholder_icons.gd")

var _faction_icon: TextureRect
var _header_label: Label
var _unit_icons_row: HBoxContainer
var _categories_label: Label
var _directives_label: Label
var _boss_label: Label
var _brink_label: Label
## THE GRID's own line: the Scrap path's collector. A content row (so a minimised panel hides it --
## the TopBar chip still carries the sealed OVERDRAWN state), shown only when the feed is actually
## in trouble, with the one fix.
var _grid_line_label: Label
var _stars_banner: Label
var _next_faction_banner: Label
var _bounty_label: Label
var _fork_choice_box: VBoxContainer
var _fork_choice_header: Label
var _fork_decide_button: Button
var _view_preview_button: Button
var _collapse_button: Button
var _root_box: VBoxContainer
## Player-toggled: late-game the panel can eat a third of the left rail, so the content rows can
## be folded away on demand. Session state, not per-wave -- the point is that it STAYS folded.
var _collapsed: bool = false


func _ready() -> void:
	_build_ui()
	_connect_signals()
	refresh()


func _build_ui() -> void:
	custom_minimum_size = Vector2(280.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.13, 0.92)
	style.border_color = Color(0.30, 0.45, 0.58, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_root_box = vbox
	add_child(vbox)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(header_hbox)

	_faction_icon = TextureRect.new()
	_faction_icon.custom_minimum_size = Vector2(28.0, 28.0)
	_faction_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_hbox.add_child(_faction_icon)

	_header_label = Label.new()
	_header_label.text = "WAVE INTEL"
	_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header_label.add_theme_font_size_override("font_size", 15)
	_header_label.add_theme_color_override("font_color", Color(0.65, 0.90, 1.0))
	header_hbox.add_child(_header_label)

	# Collapse toggle. Late-game this panel stacks notices, boss notes and site lines on top of the
	# rail; the player asked for a way to fold it away. The header and the Reckoning/Ledger warning
	# stay visible when collapsed (see _apply_collapse) -- a minimised panel must never hide
	# "THE DEBT IS CALLED".
	_collapse_button = Button.new()
	_collapse_button.text = "HIDE"
	_collapse_button.focus_mode = Control.FOCUS_NONE
	_collapse_button.tooltip_text = "Fold the wave intel away (the warnings and header stay)."
	_collapse_button.pressed.connect(_toggle_collapsed)
	header_hbox.add_child(_collapse_button)

	_unit_icons_row = HBoxContainer.new()
	_unit_icons_row.add_theme_constant_override("separation", 4)
	vbox.add_child(_unit_icons_row)

	_categories_label = Label.new()
	_categories_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_categories_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_categories_label)

	# Corporate Directive notices are FILED IN ADVANCE AND ADVERTISED -- the deliberate opposite
	# of the Run-Event deck: the corporation serves notice, the universe does not. Each line
	# carries its own answer ([member DirectiveData.counter_text]) so the notice period is real
	# counterplay rather than a gotcha the player reads after the leak.
	_directives_label = Label.new()
	_directives_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_directives_label.add_theme_font_size_override("font_size", 12)
	_directives_label.add_theme_color_override("font_color", VisualThemeData.DIRECTIVE_NOTICE_COLOR)
	_directives_label.visible = false
	vbox.add_child(_directives_label)

	_boss_label = Label.new()
	_boss_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boss_label.add_theme_font_size_override("font_size", 13)
	_boss_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55))
	_boss_label.visible = false
	vbox.add_child(_boss_label)

	# The Reckoning PRE-warning, parked in the panel the player reads while deciding the wave.
	# Persistent (not a fleeting banner) so "starting this wave wakes the Rogues" is on screen
	# for the whole build phase, next to the cost of the two ways out.
	_brink_label = Label.new()
	_brink_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brink_label.add_theme_font_size_override("font_size", 13)
	_brink_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.34))
	_brink_label.visible = false
	vbox.add_child(_brink_label)

	_grid_line_label = Label.new()
	_grid_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grid_line_label.add_theme_font_size_override("font_size", 12)
	_grid_line_label.add_theme_color_override("font_color", VisualThemeData.GRID_NEAR_COLOR)
	_grid_line_label.visible = false
	vbox.add_child(_grid_line_label)

	_stars_banner = Label.new()
	_stars_banner.text = "* THE STARS ARE RIGHT (+20% Revealed Tower Damage) *"
	_stars_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stars_banner.add_theme_font_size_override("font_size", 13)
	_stars_banner.add_theme_color_override("font_color", Color(0.85, 0.50, 1.0))
	_stars_banner.visible = false
	vbox.add_child(_stars_banner)

	_next_faction_banner = Label.new()
	_next_faction_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_faction_banner.add_theme_font_size_override("font_size", 13)
	_next_faction_banner.add_theme_color_override("font_color", Color(0.98, 0.85, 0.30))
	_next_faction_banner.visible = false
	vbox.add_child(_next_faction_banner)

	_bounty_label = Label.new()
	_bounty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bounty_label.add_theme_font_size_override("font_size", 12)
	_bounty_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	_bounty_label.visible = false
	vbox.add_child(_bounty_label)

	# The drop-route decision belongs to the ForkDecisionPanel, which puts it in plain words and holds
	# the wave until it is answered. What the intel panel keeps is the LINE and the WAY IN: whether a
	# route is held, and a button that opens the decision (or re-opens it to change the pick). The row
	# of bare "Route A / Route B" buttons that used to live here duplicated the decision in a place the
	# player reads for something else, and made the choice look like a menu option rather than a turn.
	_fork_choice_box = VBoxContainer.new()
	_fork_choice_box.add_theme_constant_override("separation", 4)
	_fork_choice_box.visible = false
	vbox.add_child(_fork_choice_box)

	_fork_choice_header = Label.new()
	_fork_choice_header.text = "COMPANY DROP"
	_fork_choice_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fork_choice_header.add_theme_font_size_override("font_size", 12)
	_fork_choice_header.add_theme_color_override("font_color", Color(1.0, 0.55, 0.22))
	_fork_choice_box.add_child(_fork_choice_header)

	_fork_decide_button = Button.new()
	_fork_decide_button.focus_mode = Control.FOCUS_NONE
	_fork_decide_button.pressed.connect(_on_fork_decide_pressed)
	_fork_choice_box.add_child(_fork_decide_button)

	_view_preview_button = Button.new()
	_view_preview_button.text = "View Path Preview"
	_view_preview_button.focus_mode = Control.FOCUS_NONE
	_view_preview_button.visible = false
	_view_preview_button.pressed.connect(_on_view_preview_pressed)
	vbox.add_child(_view_preview_button)


func _connect_signals() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.connect("intel_updated", func(_i: Dictionary, _r: Variant) -> void: refresh())
	gs.connect("path_preview_ready", func(_p: Dictionary) -> void: refresh())
	gs.connect("path_extended", func(_r: Dictionary) -> void: refresh())
	if gs.has_signal("fork_preview_ready"):
		gs.connect("fork_preview_ready", func(_c: Array, _idx: int) -> void: refresh())
	if gs.has_signal("fork_candidate_selected"):
		gs.connect("fork_candidate_selected", func(_idx: int, _cand: Dictionary) -> void: refresh())
	if gs.has_signal("fork_decision_changed"):
		gs.connect("fork_decision_changed", func(_pending: bool, _idx: int) -> void: refresh())
	if gs.has_signal("towers_crushed_by_fork"):
		gs.connect("towers_crushed_by_fork", func(_lid: int, _c: Array, _bo: int, _bs: int) -> void: _refresh_bounty_only())
	if gs.has_signal("lane_bounty_claimed"):
		gs.connect("lane_bounty_claimed", func(_lid: int, _uid: int, _po: int, _ps: int) -> void: _refresh_bounty_only())
	gs.connect("next_faction_announced", func(fac: String, logo: String) -> void:
		_next_faction_banner.visible = true
		_next_faction_banner.text = "BOSS SLAIN! Next Faction: %s (%s)" % [fac.replace("_", " ").to_upper(), logo]
		_apply_collapse()
	)
	gs.connect("wave_started", _on_wave_started)
	gs.connect("state_changed", _on_state_changed)
	if gs.has_signal("corruption_changed"):
		gs.connect("corruption_changed", func(_c: int) -> void: _refresh_brink_only())
	if gs.has_signal("rites_changed"):
		gs.connect("rites_changed", func(_r: int, _a: int) -> void: _refresh_brink_only())
	if gs.has_signal("penance_performed"):
		gs.connect("penance_performed", func(_c: int) -> void: _refresh_brink_only())
	if gs.has_signal("settlement_called"):
		gs.connect("settlement_called", func(_c: int, _s: int, _l: int) -> void: _refresh_brink_only())
	if gs.has_signal("load_shedding_called"):
		gs.connect("load_shedding_called", func(_o: int, _w: int) -> void: _refresh_brink_only())
		gs.connect("load_shedding_started", func(_w: int) -> void: _refresh_brink_only())
		gs.connect("load_shedding_settled", func(_w: int) -> void: _refresh_brink_only())


func _on_wave_started(_wave_num: int) -> void:
	clear_boss_and_next_faction_banner()


func _on_state_changed(_old_state: int, new_state: int) -> void:
	if new_state == 0:
		clear_boss_and_next_faction_banner()
	_refresh_brink_only()


## Updates ONLY the Reckoning brink warning. Called on every Corruption/Rite change (which fire
## constantly mid-wave), so it must not rebuild the unit-icon row the way refresh() does.
## Deliberately compact: this is the one detailed channel (a docked panel, not a screen banner),
## so it stays terse rather than shouting.
## Doctrine debt is debt the cult CHOSE, so the settlement pre-warning itemizes it instead of
## folding it into the total: "+N from doctrines". Empty when nothing is sworn (or the tower system
## is absent), so the standard lines read exactly as they did before doctrines existed.
func _doctrine_debt_suffix(tsys: TowerSystem) -> String:
	if tsys == null:
		return ""
	var debt: int = tsys.get_doctrine_debt()
	if debt <= 0:
		return ""
	return "\nDoctrines add +%d settlement debt." % debt


func _refresh_brink_only() -> void:
	if _brink_label == null:
		return
	var gs: Node = get_node_or_null("/root/GameState")
	var tsys: TowerSystem = gs.get("tower_system") as TowerSystem if gs != null else null
	if tsys == null:
		_brink_label.visible = false
		return
	var penance: int = tsys.balance.penance_offerings_cost if tsys.balance != null else 40
	if tsys.is_settlement_called():
		# The CALL is sealed: the pack is fixed, so the panel states it as a fact rather than advice.
		var c_count: int = tsys.get_pending_settlement_count()
		var c_leak: int = tsys.get_pending_settlement_leak_cost()
		var c_noun: String = "Rogue" if c_count == 1 else "Rogues"
		_brink_label.text = (
			"THE DEBT IS CALLED: %d %s collected when the next wave starts - %d lives a breach.\n"
			% [c_count, c_noun, c_leak]
			+ "The pack is sealed; no spend can un-call it now."
			+ _doctrine_debt_suffix(tsys)
		)
		_brink_label.visible = true
	elif tsys.is_at_reckoning_brink():
		var count: int = tsys.get_next_reckoning_rogue_count()
		var leak: int = tsys.get_next_reckoning_leak_cost()
		var noun: String = "Rogue" if count == 1 else "Rogues"
		_brink_label.text = (
			"At the ceiling: starting this wave collects %d %s - %d lives a breach.\n"
			% [count, noun, leak]
			+ "Push the call later: Penance (%d Off) -- spending Rites does not." % penance
			+ _doctrine_debt_suffix(tsys)
		)
		_brink_label.visible = true
	elif tsys.is_late_reckoning_wave(int(gs.call("get_upcoming_wave_number"))):
		# THE LEDGER is CERTAIN, so it outranks the merely-advisory "near the line" note below:
		# the player is being told what WILL happen, not what might. It also needs the one line
		# that separates it from the meter's settlement -- Penance does not cancel it.
		var l_count: int = tsys.get_next_ledger_rogue_count()
		var l_leak: int = tsys.get_next_ledger_leak_cost()
		var l_noun: String = "Rogue" if l_count == 1 else "Rogues"
		_brink_label.text = (
			"THE LEDGER comes due this wave: %d %s - %d lives a breach.\n"
			% [l_count, l_noun, l_leak]
			+ "A standing debt for the bargains taken. Penance lowers the meter, not the Ledger."
		)
		_brink_label.visible = true
	elif tsys.is_near_reckoning_brink():
		_brink_label.text = "The settlement clock is nearly full (%d accrued to go)." % tsys.get_corruption_to_reckoning()
		_brink_label.visible = true
	else:
		_brink_label.visible = false
	_refresh_grid_line(gs, tsys)


## THE GRID's compact line: quiet while the feed fits, specific the moment it does not. It reads
## the same state the outage is collected from, so the numbers cannot drift from what happens.
func _refresh_grid_line(gs: Node, tsys: TowerSystem) -> void:
	if _grid_line_label == null:
		return
	var state: Dictionary = tsys.get_grid_state() if tsys != null else {}
	var any_rigs: bool = (
		tsys != null and tsys.power_grid != null and tsys.power_grid.has_any_rigs(tsys.towers)
	)
	if not any_rigs:
		_grid_line_label.visible = false
		return
	var draw_now: int = int(state.get("draw", 0))
	var capacity: int = int(state.get("capacity", 0))
	if bool(state.get("shedding", false)):
		_grid_line_label.text = (
			"LOAD SHEDDING this wave: every rig is unreliable. The account settles when the wave ends."
		)
		_grid_line_label.add_theme_color_override("font_color", VisualThemeData.GRID_OVER_COLOR)
		_grid_line_label.visible = true
	elif bool(state.get("called", false)):
		var queued: bool = not bool(gs.call("will_grid_shed_next_wave"))
		var defer_note: String = (
			" Deferred behind this wave's danger beat; it collects on the next clean wave."
			if queued else ""
		)
		_grid_line_label.text = (
			"THE GRID IS OVERDRAWN (%d over the line): LOAD SHEDDING hits the next eligible wave, "
			% int(state.get("overage", 0))
			+ "then every rig settles back to its built-in Jank."
			+ defer_note
		)
		_grid_line_label.add_theme_color_override("font_color", VisualThemeData.GRID_OVER_COLOR)
		_grid_line_label.visible = true
	elif draw_now > capacity:
		_grid_line_label.text = (
			"The grid is running hot: %d drawn against %d capacity -- overdraw builds while over. "
			% [draw_now, capacity]
			+ "Add capacity (Substation Effigies), cool the rigs (KEEP), or sell one: back under "
			+ "the line, the clock comes down on its own."
		)
		_grid_line_label.add_theme_color_override("font_color", VisualThemeData.GRID_NEAR_COLOR)
		_grid_line_label.visible = true
	else:
		_grid_line_label.visible = false


func clear_boss_and_next_faction_banner() -> void:
	if _next_faction_banner != null:
		_next_faction_banner.visible = false
		_next_faction_banner.text = ""
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		var dir: WaveDirector = gs.get("director") as WaveDirector
		if dir != null:
			dir.revealed_next_faction_id = ""
			dir.revealed_next_faction_logo = ""


func _refresh_bounty_only() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or _bounty_label == null:
		return
	var tsys: TowerSystem = gs.get("tower_system") as TowerSystem
	if tsys == null:
		_bounty_label.visible = false
		return
	var tot_b: Dictionary = tsys.get_total_bounty_pool()
	var b_off: int = int(tot_b.get("offerings", 0))
	var b_scr: int = int(tot_b.get("scrap", 0))
	if b_off > 0 or b_scr > 0:
		_bounty_label.visible = true
		_bounty_label.text = "Salvage Bounty Pool: +%d Off / +%d Scrap remaining" % [b_off, b_scr]
	else:
		_bounty_label.visible = false
	_apply_collapse()


func refresh() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or _header_label == null:
		return
	_refresh_brink_only()
	var roster: WaveRoster = gs.get("locked_roster") as WaveRoster
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator

	if roster == null:
		_header_label.text = "WAVE INTEL"
		_categories_label.text = "Awaiting director lock..."
		_categories_label.visible = true
		_boss_label.visible = false
		_stars_banner.visible = false
		_apply_collapse()
		return

	var intel: Dictionary = roster.intel
	var raw_fac: String = String(intel.get("active_faction", roster.active_faction))
	var fac_str: String = raw_fac.replace("_", " ").to_upper()
	var logo_str: String = String(intel.get("active_faction_logo", ""))
	if _faction_icon != null:
		_faction_icon.texture = _PlaceholderIcons.get_faction_icon(raw_fac, 28)
	_header_label.text = "INTEL: WAVE %d — %s (%s)" % [roster.wave_number, fac_str, logo_str]

	if _unit_icons_row != null:
		for c: Node in _unit_icons_row.get_children():
			_unit_icons_row.remove_child(c)
			c.queue_free()
		for entry: Dictionary in roster.entries:
			var uid: String = String(entry.get("unit_id", ""))
			if not uid.is_empty():
				var u_icon := TextureRect.new()
				u_icon.custom_minimum_size = Vector2(28.0, 28.0)
				u_icon.texture = _PlaceholderIcons.get_unit_icon(uid, raw_fac, 28)
				u_icon.tooltip_text = uid.replace("_", " ").capitalize()
				_unit_icons_row.add_child(u_icon)
		if roster.is_boss_wave and not roster.boss_id.is_empty():
			var b_icon := TextureRect.new()
			b_icon.custom_minimum_size = Vector2(32.0, 32.0)
			b_icon.texture = _PlaceholderIcons.get_unit_icon(roster.boss_id, raw_fac, 32)
			b_icon.tooltip_text = roster.boss_display_name
			_unit_icons_row.add_child(b_icon)
		# Re-assert: only the collapse toggle ever hides these rows, so a refresh (and with it an
		# expand) must put them back; a collapsed panel re-hides them again at the end of refresh().
		_unit_icons_row.visible = true

	var cat_text: String = String(intel.get("unit_categories_text", ""))
	if cat_text.is_empty():
		cat_text = "Standard corporate forces"
	var lane_text: String = ""
	if roster.lane_count > 1:
		var fork_fac_parts: PackedStringArray = []
		for lid_var: Variant in roster.fork_factions.keys():
			var lid: int = int(lid_var)
			var f_fac: String = String(roster.fork_factions[lid_var])
			if not f_fac.is_empty() and f_fac != raw_fac:
				fork_fac_parts.append("Lane %d: %s" % [lid + 1, f_fac.replace("_", " ").to_upper()])
		if not fork_fac_parts.is_empty():
			lane_text = "\nActive Lanes: %d (%s)" % [roster.lane_count, ", ".join(fork_fac_parts)]
		else:
			lane_text = "\nActive Lanes: %d" % roster.lane_count
	_categories_label.text = "Detected Signatures: %s%s" % [cat_text, lane_text]
	_categories_label.visible = true

	if _directives_label != null:
		var dir_entries: Array = roster.directive_entries
		if dir_entries.is_empty():
			_directives_label.visible = false
		else:
			var dir_parts: PackedStringArray = []
			for d_var: Variant in dir_entries:
				var d: Dictionary = d_var as Dictionary
				dir_parts.append("• %s — %s\n   %s" % [
					String(d.get("display_name", "DIRECTIVE")),
					String(d.get("description", "")),
					String(d.get("counter_text", "")),
				])
			_directives_label.text = "CORPORATE NOTICES SERVED (%d)\n%s" % [
				dir_entries.size(), "\n".join(dir_parts)
			]
			_directives_label.visible = true

	var tsys: TowerSystem = gs.get("tower_system") as TowerSystem
	if _bounty_label != null and tsys != null:
		var tot_b: Dictionary = tsys.get_total_bounty_pool()
		var b_off: int = int(tot_b.get("offerings", 0))
		var b_scr: int = int(tot_b.get("scrap", 0))
		if b_off > 0 or b_scr > 0:
			_bounty_label.visible = true
			_bounty_label.text = "Salvage Bounty Pool: +%d Off / +%d Scrap remaining" % [b_off, b_scr]
		else:
			_bounty_label.visible = false

	if roster.is_boss_wave:
		_boss_label.visible = true
		_boss_label.text = "BOSS ALERT: %s\nMechanic: %s" % [
			roster.boss_display_name,
			roster.boss_signature_mechanic
		]
	else:
		_boss_label.visible = false

	# Events are never advertised before they happen: the Stars/event banner stays hidden.
	if _stars_banner != null:
		_stars_banner.visible = false

	if _fork_choice_box != null:
		if pgen != null and pgen.preview_is_fork and not pgen.fork_candidates.is_empty():
			_fork_choice_box.visible = true
			var held: bool = bool(gs.call("is_fork_route_confirmed"))
			var chosen: int = clampi(pgen.selected_fork_candidate_index, 0, pgen.fork_candidates.size() - 1)
			var sel_lbl: String = String(pgen.fork_candidates[chosen].get("label", "Route A"))
			if held:
				# The held route's own colour, the same one its ribbon wears on the map.
				_fork_choice_header.text = "COMPANY DROP — %s held" % sel_lbl
				_fork_choice_header.add_theme_color_override("font_color", VisualThemeData.fork_route_color(chosen))
				_fork_decide_button.text = "Change [R]"
			else:
				_fork_choice_header.text = "COMPANY DROP — pick a route (wave held)"
				_fork_choice_header.add_theme_color_override("font_color", Color(1.0, 0.42, 0.30))
				_fork_decide_button.text = "Choose Route [R]"
		else:
			_fork_choice_box.visible = false

	if pgen != null and not pgen.ghost_path_hexes.is_empty() and not pgen.preview_is_fork:
		_view_preview_button.visible = true
		_view_preview_button.text = "View Path Preview (%d Ghost Hexes)" % pgen.ghost_path_hexes.size()
	else:
		# A fork preview is viewed route by route (each card in the decision panel has its own
		# "Show on Map"), so there is no single "the preview" to jump to here.
		_view_preview_button.visible = false

	_apply_collapse()


func _on_fork_decide_pressed() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.call("request_fork_decision_attention", "button")


# --- Collapse (player-toggled) --------------------------------------------------

func _toggle_collapsed() -> void:
	_collapsed = not _collapsed
	if _collapse_button != null:
		_collapse_button.text = "SHOW" if _collapsed else "HIDE"
	if _collapsed:
		_apply_collapse()
	else:
		# Re-expanding rebuilds every row from live state, so nothing stale is ever un-folded.
		refresh()


## Hides every content row of the panel, deliberately EXCEPT the two things a collapsed player
## still needs: the header (which wave and faction) and the Reckoning/Ledger warning line. Called
## after anything that can turn a row back on, so a collapsed panel cannot leak a row open again.
func _apply_collapse() -> void:
	if not _collapsed or _root_box == null:
		return
	var rows: Array[Node] = _root_box.get_children()
	for i in range(1, rows.size()):
		var c: Control = rows[i] as Control
		if c != null and c != _brink_label:
			c.visible = false


func _on_view_preview_pressed() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or gs.get("path_generator") == null:
		return
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	if not pgen.ghost_path_hexes.is_empty():
		var mid_idx: int = floori(float(pgen.ghost_path_hexes.size()) * 0.5)
		var mid: Vector2i = pgen.ghost_path_hexes[mid_idx]
		gs.emit_signal("camera_focus_requested", _HexMath.hex_to_world(mid), "Path Preview")
	elif not pgen.path_hexes.is_empty():
		var tail: Vector2i = pgen.path_hexes[pgen.path_hexes.size() - 1]
		gs.emit_signal("camera_focus_requested", _HexMath.hex_to_world(tail), "Spawn End")
