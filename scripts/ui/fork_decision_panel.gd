## ForkDecisionPanel
##
## THE COMPANY DROP ROUTE DECISION — the one moment a run's ground changes shape.
##
## The survey used to be a row of bare "Route A / Route B" buttons in the intel panel plus ribbons on
## the map with no key, so nothing said which route was which, and the wave started with whatever the
## generator had previewed. The decision is now its own small window:
##   • ONE DISTINCT COLOUR PER ROUTE (VisualThemeData.fork_route_color), used by the map ribbon, the
##     map label, the card, the Hold button and the banner that announces it. "Route B" is the pink
##     one everywhere it appears.
##   • TWO LINES PER ROUTE — what it is (new lane / which lane, how many hexes) and what it costs
##     (towers crushed + bounty). The crossroads detail lives in the tooltip; the map shows the rest.
##   • The wave is HELD until a route is held (see GameState.is_fork_decision_pending), and the
##     Start Wave button says so.
##   • It MINIMIZES to one bar the moment a route is held, so the survey stops covering the ground the
##     player is building on. "Change" brings it back and holds the wave again.
##
## ---- HUD WINDOW CONSISTENCY RULES (see tower_panel.gd) ----------------------
## R1. The frame is set by constants and NEVER by content. This window has TWO user-toggled frames --
##     the expanded decision and the BAR_HEIGHT bar -- plus one decision frame chosen when the decision
##     OPENS: the smaller of "what the routes need" (DECISION_BASE + CARD x routes) and "what the left
##     rail can give it" (compute_expanded_height). Nothing the player does to the cards can resize it.
## R2. Variable content (the route cards) scrolls VERTICALLY inside the fixed frame; horizontal
##     scrolling is DISABLED.
## R3. Text never sets width: variable text is a wrapping Label (expanded) or a clipping, ellipsized
##     Label (the one-line bar). Buttons carry only short, pre-broken labels.
## R4. Fixed section order: header -> scrollable route cards -> pinned status.
class_name ForkDecisionPanel
extends PanelContainer

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _Theme = preload("res://scripts/core/visual_theme_data.gd")

const PANEL_MARGIN: float = 12.0
const PANEL_WIDTH: float = 320.0
## The panel docks into the LEFT rail, under the wave-intel panel, so the middle of the screen -- where
## the routes and the road are -- stays clear. It never rises into the top bar.
const PANEL_SAFE_TOP: float = 58.0
## Where the panel starts when there is no intel panel to sit under.
const PANEL_PREFERRED_TOP: float = 232.0
## Room kept at the bottom of the left rail for the wave controls (their row is 50 px, plus the panel
## margin and a gap), so the decision can never sit on top of Start Wave.
const RAIL_BOTTOM_RESERVE: float = 74.0
## What an expanded decision needs: the header/intro/status chrome, plus one card per route. The frame
## is the smaller of this and what the rail can spare, so a two-route decision is a small window and a
## three-route one is taller -- but never taller than the rail, and never as tall as it was when every
## card carried a paragraph.
const DECISION_BASE_HEIGHT: float = 104.0
const DECISION_CARD_HEIGHT: float = 82.0
const MIN_EXPANDED_HEIGHT: float = 170.0
const EXPANDED_HEIGHT: float = 336.0
const BAR_HEIGHT: float = 46.0
const EXPANDED_SIZE: Vector2 = Vector2(PANEL_WIDTH, EXPANDED_HEIGHT)
const BAR_SIZE: Vector2 = Vector2(PANEL_WIDTH, BAR_HEIGHT)

const COLOR_TEXT: Color = Color(0.95, 0.88, 1.0)
const COLOR_WARN: Color = Color(1.0, 0.45, 0.36)

var _style: StyleBoxFlat
var _body: VBoxContainer
var _header_title: Label
var _minimize_button: Button
var _intro_label: Label
var _scroll: ScrollContainer
var _routes_box: VBoxContainer
var _status_label: Label
var _change_button: Button
var _bar: HBoxContainer
var _bar_label: Label
var _bar_button: Button
var _route_buttons: Dictionary = {}

var _expanded: bool = true
var _last_pending: bool = false
var _pulse_time: float = 0.0
## The height of the expanded frame for THIS decision, fitted to the left rail when it opened. Held
## for the life of the decision so the window never moves or resizes while the player reads it.
var _frame_height: float = EXPANDED_HEIGHT


func _ready() -> void:
	_build_ui()
	_connect_signals()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	refresh()


func _on_viewport_resized() -> void:
	_recompute_frame_height()
	_apply_panel_rect()


func _process(delta: float) -> void:
	# An OPEN decision breathes: the border alone pulses (never the content), so a player who has
	# panned away from the HUD still sees that something is waiting on them. Cosmetic and pause-proof
	# by design -- it reports UI state, not simulation state.
	if not visible or _style == null:
		return
	if not _is_pending():
		_style.border_color = Color(0.42, 0.32, 0.58, 0.85)
		return
	_pulse_time += delta
	var t: float = (sin(_pulse_time * 4.2) + 1.0) * 0.5
	_style.border_color = Color(0.62, 0.34, 0.14, 0.85).lerp(Color(1.0, 0.66, 0.24, 0.98), t)


func _build_ui() -> void:
	custom_minimum_size = EXPANDED_SIZE
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.10, 0.08, 0.07, 0.95)
	_style.border_color = Color(0.42, 0.32, 0.58, 0.85)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(6)
	_style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", _style)

	# --- the expanded decision frame ---
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", 3)
	add_child(_body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	_body.add_child(header)

	_header_title = Label.new()
	_header_title.name = "HeaderTitle"
	_header_title.text = "COMPANY DROP"
	_header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title.clip_text = true
	_header_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_title.add_theme_font_size_override("font_size", 14)
	_header_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.32))
	header.add_child(_header_title)

	# Minimize: the survey reaches across the map, so getting it out of the way has to cost one press.
	_minimize_button = Button.new()
	_minimize_button.name = "MinimizeButton"
	_minimize_button.text = "-"
	_minimize_button.focus_mode = Control.FOCUS_NONE
	_minimize_button.custom_minimum_size = Vector2(30.0, 26.0)
	_minimize_button.tooltip_text = "Minimize — keep building on the surveyed ground"
	_minimize_button.pressed.connect(_on_minimize_pressed)
	header.add_child(_minimize_button)

	_intro_label = Label.new()
	_intro_label.name = "Intro"
	_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_label.add_theme_font_size_override("font_size", 11)
	_intro_label.add_theme_color_override("font_color", COLOR_TEXT)
	_body.add_child(_intro_label)

	# R2/R4: the cards scroll (vertically only); header, status and actions stay put.
	_scroll = ScrollContainer.new()
	_scroll.name = "RouteScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_scroll)

	_routes_box = VBoxContainer.new()
	_routes_box.name = "Routes"
	_routes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_routes_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_routes_box)

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 10)
	_body.add_child(_status_label)

	_change_button = Button.new()
	_change_button.name = "ChangeButton"
	_change_button.text = "Change Route"
	_change_button.focus_mode = Control.FOCUS_NONE
	_change_button.custom_minimum_size = Vector2(0.0, 28.0)
	_change_button.pressed.connect(_on_change_pressed)
	_body.add_child(_change_button)

	# --- the minimized bar frame ---
	_bar = HBoxContainer.new()
	_bar.name = "Bar"
	_bar.visible = false
	_bar.add_theme_constant_override("separation", 6)
	add_child(_bar)

	_bar_label = Label.new()
	_bar_label.name = "BarLabel"
	_bar_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Variable text must never set the width of a fixed frame (R3): clip and ellipsize instead.
	_bar_label.clip_text = true
	_bar_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bar_label.add_theme_font_size_override("font_size", 12)
	_bar.add_child(_bar_label)

	_bar_button = Button.new()
	_bar_button.name = "BarButton"
	_bar_button.text = "Open"
	_bar_button.focus_mode = Control.FOCUS_NONE
	_bar_button.custom_minimum_size = Vector2(70.0, 30.0)
	_bar_button.pressed.connect(_on_bar_button_pressed)
	_bar.add_child(_bar_button)


func _connect_signals() -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	gs.connect("fork_decision_changed", func(pending: bool, _idx: int) -> void: _on_decision_changed(pending))
	gs.connect("fork_decision_attention_requested", func(_reason: String) -> void: _on_attention_requested())
	if gs.has_signal("fork_preview_ready"):
		gs.connect("fork_preview_ready", func(_c: Array, _i: int) -> void: refresh())
	if gs.has_signal("fork_candidate_selected"):
		gs.connect("fork_candidate_selected", func(_i: int, _c: Dictionary) -> void: refresh())
	if gs.has_signal("path_extended"):
		gs.connect("path_extended", func(_r: Dictionary) -> void: refresh())
	# The tower list under each route changes as the player builds and sells during the preview window
	# (a route "crushes 2 towers" right up until one of them is sold), so the cards follow the field.
	gs.connect("tower_placed_on_hex", func(_t: Variant) -> void: refresh())
	gs.connect("tower_sold_from_hex", func(_id: int, _h: Vector2i, _r: Dictionary) -> void: refresh())
	if gs.has_signal("towers_crushed_by_fork"):
		gs.connect("towers_crushed_by_fork", func(_l: int, _c: Array, _bo: int, _bs: int) -> void: refresh())


func _on_decision_changed(_pending: bool) -> void:
	# The open/collapse transition itself is applied by refresh() (which is the single place that can
	# see the whole state), so this only has to run it.
	refresh()


func _on_attention_requested() -> void:
	_expanded = true
	_pulse_time = 0.0
	refresh()


func _on_minimize_pressed() -> void:
	_expanded = false
	refresh()


func _on_bar_button_pressed() -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	if bool(gs.call("is_fork_route_confirmed")):
		# "Change": re-open the question. The wave is held again until a route is re-picked -- the map
		# still carries the old pick, so an abandoned decision cannot be mistaken for a settled one.
		gs.call("request_reopen_fork_decision")
	_expanded = true
	refresh()


func _on_change_pressed() -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	gs.call("request_reopen_fork_decision")
	_expanded = true
	refresh()


func _on_hold_route_pressed(candidate_index: int) -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	gs.call("request_confirm_fork_route", candidate_index)


## Centres the camera on one route's own stretch — the deliberate alternative to the old behaviour,
## where selecting a route teleported the camera without being asked.
func _on_show_on_map_pressed(candidate_index: int) -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	if pgen == null or candidate_index < 0 or candidate_index >= pgen.fork_candidates.size():
		return
	var cand: Dictionary = pgen.fork_candidates[candidate_index]
	var nh: Array[Vector2i] = cand.get("new_hexes", []) as Array[Vector2i]
	if nh.is_empty():
		return
	var mid: Vector2i = nh[floori(float(nh.size()) * 0.5)]
	gs.emit_signal("camera_focus_requested", _HexMath.hex_to_world(mid), "Drop Route")


# --- Refresh ------------------------------------------------------------------

func refresh() -> void:
	var gs: Node = _gs()
	if gs == null or _header_title == null:
		return
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	var tsys: TowerSystem = gs.get("tower_system") as TowerSystem
	var active: bool = (
		pgen != null
		and pgen.preview_is_fork
		and not pgen.fork_candidates.is_empty()
	)
	if not active:
		# No survey open: the panel goes away entirely, and the next decision must arrive EXPANDED
		# (the survey is the loud moment). Leaving `_last_pending` set here would make the next fork
		# look like "still open" and skip that.
		visible = false
		_last_pending = false
		_expanded = true
		_clear_routes()
		return

	visible = true
	var confirmed: bool = bool(gs.call("is_fork_route_confirmed"))
	var pending: bool = not confirmed
	# A newly opened question TAKES the screen (it is the loud moment, and the wave is held on it);
	# answering it gives the screen back, because the survey has done its job and the field is what
	# matters once the cult is building on the ground it just mapped. Applied here, on the transition,
	# so any refresh path (a pick, a re-open, a rebuild) applies it exactly once.
	if pending != _last_pending:
		_expanded = pending
		if pending:
			_pulse_time = 0.0
			_open_decision_frame()
	_last_pending = pending
	var chosen: int = int(gs.call("get_chosen_fork_route_index"))
	var chosen_label: String = _route_label(pgen, chosen)

	_intro_label.text = "Pick a route — the wave waits."

	_rebuild_route_cards(pgen, tsys, chosen, confirmed)

	if confirmed:
		_status_label.text = "%s held — lands after the boss." % chosen_label
		_status_label.add_theme_color_override("font_color", _route_color(chosen))
		_change_button.visible = true
		_bar_label.text = "DROP ROUTE — %s held" % chosen_label
		_bar_label.add_theme_color_override("font_color", _route_color(chosen))
	else:
		_status_label.text = "No route held — the wave waits."
		_status_label.add_theme_color_override("font_color", COLOR_WARN)
		_change_button.visible = false
		_bar_label.text = "DROP ROUTE — pick one (wave held)"
		_bar_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.32))

	_body.visible = _expanded
	_bar.visible = not _expanded
	_sync_frame()


## One card per surveyed route. Everything on a card is derived from the candidate's own data (hexes,
## condemned towers, bounty, crossroads) and the tower system's real bounty maths, so a card can never
## advertise something the commit does not do.
func _rebuild_route_cards(
	pgen: PathGenerator,
	tsys: TowerSystem,
	chosen: int,
	confirmed: bool
) -> void:
	_clear_routes()
	for idx in range(pgen.fork_candidates.size()):
		var cand: Dictionary = pgen.fork_candidates[idx]
		_routes_box.add_child(_build_route_card(cand, idx, chosen, confirmed, tsys))


## One route: its NAME in its OWN COLOUR (the same hue its ribbon and label carry on the map), two
## short lines -- what it is, what it costs -- and the two things the player can do with it.
func _build_route_card(
	cand: Dictionary,
	idx: int,
	chosen: int,
	confirmed: bool,
	tsys: TowerSystem
) -> Control:
	var held: bool = (idx == chosen)
	var color: Color = _route_color(idx)
	var card := VBoxContainer.new()
	card.name = "Route%d" % idx
	card.add_theme_constant_override("separation", 1)

	var nh: Array[Vector2i] = cand.get("new_hexes", []) as Array[Vector2i]
	var tag := Label.new()
	tag.text = "%s%s" % [
		_route_label_by_index(cand, idx).to_upper(),
		("  ·  HELD" if confirmed else "  ·  CURRENT") if held else ""
	]
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", color)
	card.add_child(tag)

	var shape := Label.new()
	shape.text = _route_shape_line(cand, nh)
	shape.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shape.add_theme_font_size_override("font_size", 11)
	shape.add_theme_color_override("font_color", COLOR_TEXT)
	card.add_child(shape)

	# What it costs, in the route's own colour (identity, not alarm): the wording already says whether
	# anything of the cult's is in the way, and the map rings every tower it would crush in red.
	var cost := Label.new()
	cost.text = _route_cost_line(nh, tsys)
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cost.add_theme_font_size_override("font_size", 11)
	cost.add_theme_color_override("font_color", color)
	card.add_child(cost)

	var detail: String = _route_road_line(cand)
	if not detail.is_empty():
		card.tooltip_text = detail

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var label_str: String = _route_label_by_index(cand, idx)
	var hold_btn := Button.new()
	hold_btn.focus_mode = Control.FOCUS_NONE
	hold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hold_btn.custom_minimum_size = Vector2(0.0, 28.0)
	hold_btn.add_theme_font_size_override("font_size", 11)
	if held and confirmed:
		hold_btn.text = "HELD"
		hold_btn.disabled = true
	else:
		# The button NAMES the route, so the press says which road it takes -- and it is drawn in that
		# route's colour, the same one on the map.
		hold_btn.text = "Hold %s" % label_str
		hold_btn.add_theme_color_override("font_color", color)
		hold_btn.pressed.connect(_on_hold_route_pressed.bind(idx), CONNECT_DEFERRED)
		_route_buttons[idx] = hold_btn
	row.add_child(hold_btn)

	var show_btn := Button.new()
	show_btn.focus_mode = Control.FOCUS_NONE
	show_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_btn.custom_minimum_size = Vector2(0.0, 28.0)
	show_btn.add_theme_font_size_override("font_size", 11)
	show_btn.text = "Show"
	show_btn.tooltip_text = "Centre the camera on %s" % label_str
	show_btn.pressed.connect(_on_show_on_map_pressed.bind(idx), CONNECT_DEFERRED)
	row.add_child(show_btn)
	return card


## "New lane: 12 hexes, joining 1 hex from the Sanctum." / "Extends Lane 1 by 12 hexes."
## Pieces are built from the candidate's own fields; the lane id is reported 1-based, the way the
## intel panel names lanes.
func _route_shape_line(cand: Dictionary, nh: Array[Vector2i]) -> String:
	var join_index: int = int(cand.get("join_index", 0))
	if bool(cand.get("is_new_lane", false)):
		return "New lane · %d hexes, joins %d hex from base" % [nh.size(), join_index + 1]
	var lane_id: int = int(cand.get("target_lane_id", 0)) + 1
	return "Lane %d · +%d hexes past its end" % [lane_id, nh.size()]


## What the route costs the cult in towers, and what that pays back as kill bounty.
func _route_cost_line(nh: Array[Vector2i], tsys: TowerSystem) -> String:
	var bounty: Dictionary = {"tower_count": 0, "offerings": 0, "scrap": 0}
	if tsys != null:
		bounty = tsys.compute_condemned_bounty_for_hexes(nh)
	var count: int = int(bounty.get("tower_count", 0))
	if count <= 0:
		return "Crushes nothing"
	var off_b: int = int(bounty.get("offerings", 0))
	var scr_b: int = int(bounty.get("scrap", 0))
	var bounty_bits: PackedStringArray = []
	if off_b > 0:
		bounty_bits.append("+%d Off" % off_b)
	if scr_b > 0:
		bounty_bits.append("+%d Scrap" % scr_b)
	var bounty_str: String = " / ".join(bounty_bits) if not bounty_bits.is_empty() else "no bounty"
	return "Crushes %d → %s" % [count, bounty_str]


## The crossroads/rubble detail, which explains why a fork is worth taking at all. Deliberately a
## TOOLTIP: it matters when weighing two routes, and it is noise on every card, every survey.
func _route_road_line(cand: Dictionary) -> String:
	var bits: PackedStringArray = []
	var overlaps: Array = cand.get("overlap_hexes", []) as Array
	if not overlaps.is_empty():
		bits.append("%d crossroads hexes where one tower covers both roads" % overlaps.size())
	var blocked: Array = cand.get("cleared_blocked_hexes", []) as Array
	if not blocked.is_empty():
		bits.append("clears %d rubble hexes" % blocked.size())
	if bits.is_empty():
		return ""
	return "Adds " + " · ".join(bits) + "."


func _route_label(pgen: PathGenerator, idx: int) -> String:
	if pgen == null or idx < 0 or idx >= pgen.fork_candidates.size():
		return "A route"
	return _route_label_by_index(pgen.fork_candidates[idx] as Dictionary, idx)


## The colour a route is known by, everywhere it is named: the map ribbon and label, this card, its
## Hold button and the banner that announces it. Read from the shared theme palette so the HUD and the
## world can never disagree about which route is the pink one.
static func _route_color(route_index: int) -> Color:
	return _Theme.fork_route_color(route_index)


static func _route_label_by_index(cand: Dictionary, idx: int) -> String:
	return String(cand.get("label", "Route %d" % (idx + 1)))


func _clear_routes() -> void:
	_route_buttons.clear()
	if _routes_box == null:
		return
	for child: Node in _routes_box.get_children():
		_routes_box.remove_child(child)
		child.queue_free()


# --- Frame --------------------------------------------------------------------

## True while the decision itself is on screen, rather than the minimized bar.
func is_expanded() -> bool:
	return _expanded


## Lays out the expanded frame when a decision OPENS: the tallest frame the left rail can give it,
## measured twice, because the intel panel above re-lays itself out on the same signal (it carries the
## drop-route line) and the space it leaves is only real once that layout has landed. The frame is
## then HELD for the whole decision, so the window never moves or resizes while it is being read.
func _open_decision_frame() -> void:
	_recompute_frame_height()
	_sync_frame()
	await get_tree().process_frame
	if not _expanded or not visible:
		return
	_recompute_frame_height()
	_sync_frame()


## Fits the expanded frame to the left rail for the decision that is opening: it starts under the
## wave-intel panel (which grows and shrinks with the wave's warnings) and stops above the wave
## controls, so the two panels of the left rail never sit on top of one another and the decision never
## covers Start Wave. Called when a decision opens and on a viewport resize -- never per refresh, so
## the frame cannot move while the player is reading it.
func _recompute_frame_height() -> void:
	var view: Vector2 = get_viewport_rect().size
	var pgen: PathGenerator = null
	var gs: Node = _gs()
	if gs != null:
		pgen = gs.get("path_generator") as PathGenerator
	var route_count: int = pgen.fork_candidates.size() if pgen != null else 2
	_frame_height = compute_expanded_height(view, _rail_top(), route_count)


## The y the left rail is free from: just under the intel panel, but never into the top bar.
func _rail_top() -> float:
	var intel: Control = get_parent().get_node_or_null("IntelPanel") as Control
	var bottom: float = PANEL_PREFERRED_TOP
	# `is_visible_in_tree` (not `visible`): the panels only have a real size once the HUD has been laid
	# out, and an intel panel that is still zero-sized must not drag the decision up under the top bar.
	if intel != null and intel.is_visible_in_tree() and intel.size.y > 1.0:
		bottom = intel.position.y + intel.size.y + 6.0
	return maxf(PANEL_SAFE_TOP, bottom)


## The DECISION frame height: what the routes need (DECISION_BASE plus one card each), capped by what
## the left rail can spare between [param rail_top] and the wave controls, and floored so a squeezed
## rail still shows something. Clamped to MIN_EXPANDED_HEIGHT..EXPANDED_HEIGHT. Static so the rule is
## testable headlessly.
static func compute_expanded_height(
	view_size: Vector2,
	rail_top: float,
	route_count: int = 2
) -> float:
	var wanted: float = DECISION_BASE_HEIGHT + DECISION_CARD_HEIGHT * float(maxi(1, route_count))
	var available: float = view_size.y - PANEL_MARGIN - RAIL_BOTTOM_RESERVE - rail_top
	return clampf(minf(wanted, available), MIN_EXPANDED_HEIGHT, EXPANDED_HEIGHT)


## The panel's frame for a viewport of [param view_size]: left-justified in the left rail, exactly
## PANEL_WIDTH wide and one of the two frame heights (the fitted decision height, or BAR_HEIGHT). It
## prefers [param preferred_top] and never rises into the top bar.
static func compute_panel_rect(view_size: Vector2, preferred_top: float, height: float) -> Rect2:
	var top: float = clampf(
		preferred_top,
		PANEL_SAFE_TOP,
		maxf(PANEL_SAFE_TOP, view_size.y - PANEL_MARGIN - height)
	)
	return Rect2(PANEL_MARGIN, top, PANEL_WIDTH, height)


func _is_pending() -> bool:
	var gs: Node = _gs()
	if gs == null:
		return false
	return bool(gs.call("is_fork_decision_pending"))


func _sync_frame() -> void:
	var frame: Vector2 = (
		Vector2(PANEL_WIDTH, _frame_height) if _expanded else BAR_SIZE
	)
	if custom_minimum_size != frame:
		custom_minimum_size = frame
	_apply_panel_rect()


func _apply_panel_rect() -> void:
	var view: Vector2 = get_viewport_rect().size
	var height: float = _frame_height if _expanded else BAR_HEIGHT
	var rect: Rect2 = compute_panel_rect(view, _rail_top(), height)
	offset_left = rect.position.x
	offset_right = rect.position.x + rect.size.x
	offset_top = rect.position.y
	offset_bottom = rect.position.y + rect.size.y


## Plain-language account of one route, for tests and for anything that wants the decision in words
## without standing up a panel. Returns a substring-keyed summary of what the card states.
static func route_summary(cand: Dictionary, tsys: TowerSystem) -> Dictionary:
	if cand == null:
		return {}
	var nh: Array[Vector2i] = cand.get("new_hexes", []) as Array[Vector2i]
	var bounty: Dictionary = {"tower_count": 0, "offerings": 0, "scrap": 0}
	if tsys != null:
		bounty = tsys.compute_condemned_bounty_for_hexes(nh)
	return {
		"label": String(cand.get("label", "Route")),
		"is_new_lane": bool(cand.get("is_new_lane", false)),
		"hexes": nh.size(),
		"join_index": int(cand.get("join_index", 0)),
		"crushes": int(bounty.get("tower_count", 0)),
		"crossroads": (cand.get("overlap_hexes", []) as Array).size(),
	}


func _gs() -> Node:
	return get_node_or_null("/root/GameState")
