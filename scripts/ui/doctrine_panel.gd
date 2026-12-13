## DoctrinePanel
##
## THE DOCTRINE DRAFT — the one place a survived reckoning is paid forward.
##
## A reckoning is collected at the start of a wave; if the cult SURVIVES that wave, the intermission
## that follows offers a draft of three DOCTRINES (run-long policies: see [DoctrineSystem]). This
## window is that draft:
##   • ONE CARD PER OFFERED POLICY — its name, what it DOES for the rest of the run, and its BILL,
##     printed on the card in the condemned red. A policy whose price is not on its own card is the
##     kind of hidden bill this HUD does not do.
##   • THE DRAFT DOES NOT HOLD THE WAVE. A fork decision holds the wave because the route is cut
##     under the player's feet; a doctrine is a reward moment, so the cards wait until the player is
##     ready. The panel simply stays open until one is sworn.
##   • THE CARDS ARE THE DECK'S, ONCE. They never re-roll under the player's hand, and the pick is a
##     logged command (GameState.request_take_doctrine), so a replay swears the same policy from the
##     same deck.
##
## ---- HUD WINDOW CONSISTENCY RULES (see tower_panel.gd) ----------------------
## R1. The frame is set by constants and NEVER by content: it is fitted ONCE when a draft opens --
##     what the cards need (DRAFT_BASE + CARD x options), capped by what the left rail can spare --
##     and held for the life of the draft.
## R2. Variable content (the cards) scrolls VERTICALLY inside the fixed frame; horizontal scrolling
##     is DISABLED.
## R3. Text never sets width: variable text is a wrapping Label; the button carries a short,
##     pre-broken label ("Swear <NAME>").
## R4. Fixed section order: header -> intro -> scrollable cards -> pinned bill summary.
class_name DoctrinePanel
extends PanelContainer

const _Theme = preload("res://scripts/core/visual_theme_data.gd")
const _DoctrineLibrary = preload("res://scripts/doctrines/doctrine_library.gd")

const PANEL_MARGIN: float = 12.0
const PANEL_WIDTH: float = 320.0
## The panel docks into the LEFT rail, under the wave-intel panel, so the middle of the screen stays
## clear. It never rises into the top bar.
const PANEL_SAFE_TOP: float = 58.0
## Where the panel starts when there is no intel panel to sit under.
const PANEL_PREFERRED_TOP: float = 232.0
## Room kept at the bottom of the left rail for the wave controls, so the draft can never sit on
## top of Start Wave.
const RAIL_BOTTOM_RESERVE: float = 74.0
## What an expanded draft needs: the header/intro/bill chrome plus one card per option.
const DRAFT_BASE_HEIGHT: float = 96.0
const DRAFT_CARD_HEIGHT: float = 96.0
const MIN_EXPANDED_HEIGHT: float = 170.0
const MAX_EXPANDED_HEIGHT: float = 384.0

const COLOR_TEXT: Color = Color(0.95, 0.88, 1.0)

var _style: StyleBoxFlat
var _body: VBoxContainer
var _intro_label: Label
var _scroll: ScrollContainer
var _cards_box: VBoxContainer
var _status_label: Label
var _pulse_time: float = 0.0
## The height of the frame for THIS draft, fitted to the left rail when it opened and held for the
## draft's life so the window never moves or resizes while the player is reading the cards.
var _frame_height: float = MAX_EXPANDED_HEIGHT


func _ready() -> void:
	_build_ui()
	_connect_signals()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	refresh()


func _on_viewport_resized() -> void:
	_apply_panel_rect()


func _process(delta: float) -> void:
	# An OPEN draft breathes: the border alone pulses (never the content), so a player who panned
	# away from the HUD still sees that a policy is waiting to be sworn. Cosmetic and pause-proof --
	# it reports UI state, not simulation state.
	if not visible or _style == null:
		return
	_pulse_time += delta
	var t: float = (sin(_pulse_time * 4.2) + 1.0) * 0.5
	_style.border_color = Color(0.44, 0.40, 0.62, 0.85).lerp(_Theme.DOCTRINE_COLOR, t)


func _build_ui() -> void:
	custom_minimum_size = Vector2(PANEL_WIDTH, MAX_EXPANDED_HEIGHT)
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.09, 0.08, 0.12, 0.95)
	_style.border_color = Color(0.44, 0.40, 0.62, 0.85)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(6)
	_style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", _style)

	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", 3)
	add_child(_body)

	var header_title := Label.new()
	header_title.name = "HeaderTitle"
	header_title.text = "DOCTRINE"
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.clip_text = true
	header_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_title.add_theme_font_size_override("font_size", 14)
	header_title.add_theme_color_override("font_color", _Theme.DOCTRINE_COLOR)
	_body.add_child(header_title)

	_intro_label = Label.new()
	_intro_label.name = "Intro"
	_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_label.add_theme_font_size_override("font_size", 11)
	_intro_label.add_theme_color_override("font_color", COLOR_TEXT)
	_body.add_child(_intro_label)

	# R2/R4: the cards scroll (vertically only); header and the pinned bill line stay put.
	_scroll = ScrollContainer.new()
	_scroll.name = "CardScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.name = "Cards"
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_cards_box)

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 10)
	_body.add_child(_status_label)


func _connect_signals() -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	gs.connect("doctrine_draft_opened", func(_options: Array) -> void: refresh())
	gs.connect("doctrine_draft_reminder", func(_wave: int) -> void: refresh())
	gs.connect("doctrine_taken", func(_id: String, _count: int) -> void: refresh())
	# A new run clears the book; the panel must fall away with it.
	gs.connect("state_changed", func(_old: int, _new: int) -> void: refresh())


# --- Refresh ------------------------------------------------------------------

func refresh() -> void:
	var gs: Node = _gs()
	if gs == null or _intro_label == null:
		return
	var book: DoctrineSystem = gs.get("doctrine_system") as DoctrineSystem
	if book == null or not book.pending:
		# No draft open: the panel goes away entirely (what the cult carries lives on the TopBar
		# chip and in the settlement pre-warning, so nothing is lost by hiding).
		visible = false
		_clear_cards()
		return
	visible = true
	_frame_height = compute_expanded_height(
		get_viewport_rect().size, _rail_top(), book.current_draft.size()
	)
	_intro_label.text = (
		"The reckoning was survived. Swear one policy — its bill stands for the rest of the run."
	)
	_rebuild_cards(book)
	# get_bill_summary() already ends in a period when it has a sentence ("No doctrines sworn."),
	# so the status line adds its own only when one is missing.
	var summary: String = book.get_bill_summary()
	_status_label.text = summary if summary.ends_with(".") else summary + "."
	_status_label.add_theme_color_override(
		"font_color",
		_Theme.DOCTRINE_BILL_COLOR if not book.owned.is_empty() else COLOR_TEXT
	)
	_sync_frame()


## One card per offered policy. Everything on a card is derived from the doctrine's own data
## (description, bill), so a card can never advertise something the take does not apply.
func _rebuild_cards(book: DoctrineSystem) -> void:
	_clear_cards()
	for idx: int in range(book.current_draft.size()):
		var d: DoctrineData = _DoctrineLibrary.get_doctrine(book.current_draft[idx])
		if d == null:
			continue
		_cards_box.add_child(_build_card(d, idx))


func _build_card(d: DoctrineData, idx: int) -> Control:
	var card := VBoxContainer.new()
	card.name = "DoctrineCard%d" % idx
	card.add_theme_constant_override("separation", 1)

	var title := Label.new()
	title.text = d.display_name
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", _Theme.DOCTRINE_COLOR)
	card.add_child(title)

	var effect := Label.new()
	effect.text = d.description
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_font_size_override("font_size", 11)
	effect.add_theme_color_override("font_color", COLOR_TEXT)
	card.add_child(effect)

	# The bill is ON the card, in the red reserved for what gets crushed -- it is the cost of the
	# policy for the rest of the run, and it must be legible BEFORE the player swears it.
	var bill := Label.new()
	bill.text = "Bill — " + d.get_bill_line()
	bill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bill.add_theme_font_size_override("font_size", 11)
	bill.add_theme_color_override("font_color", _Theme.DOCTRINE_BILL_COLOR)
	card.add_child(bill)

	var swear := Button.new()
	swear.focus_mode = Control.FOCUS_NONE
	swear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swear.custom_minimum_size = Vector2(0.0, 28.0)
	swear.add_theme_font_size_override("font_size", 11)
	# The button NAMES the policy, so the press says what it swears (the fork cards' rule).
	swear.text = "Swear %s" % d.display_name
	swear.tooltip_text = d.description
	swear.pressed.connect(_on_swear_pressed.bind(idx), CONNECT_DEFERRED)
	card.add_child(swear)
	return card


## Plain-language account of the open draft, for tests and for anything that wants the cards in
## words without standing up a panel.
func get_card_summaries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gs: Node = _gs()
	var book: DoctrineSystem = gs.get("doctrine_system") as DoctrineSystem if gs != null else null
	if book == null:
		return out
	for d: DoctrineData in book.get_draft_data():
		out.append({
			"id": d.id,
			"name": d.display_name,
			"description": d.description,
			"bill": d.get_bill_line(),
		})
	return out


func _on_swear_pressed(option_index: int) -> void:
	var gs: Node = _gs()
	if gs == null:
		return
	gs.call("request_take_doctrine", option_index)


func _clear_cards() -> void:
	if _cards_box == null:
		return
	for child: Node in _cards_box.get_children():
		_cards_box.remove_child(child)
		child.queue_free()


# --- Frame --------------------------------------------------------------------

## The y the left rail is free from: just under the intel panel, and BELOW the fork decision when
## one is open at the same time (a reckoning can be survived on a preview wave's intermission, and
## the two left-rail windows must never sit on one another).
func _rail_top() -> float:
	var rail: float = PANEL_PREFERRED_TOP
	var parent: Node = get_parent()
	if parent == null:
		return PANEL_SAFE_TOP
	var intel: Control = parent.get_node_or_null("IntelPanel") as Control
	if intel != null and intel.is_visible_in_tree() and intel.size.y > 1.0:
		rail = intel.position.y + intel.size.y + 6.0
	var fork: Control = parent.get_node_or_null("ForkDecisionPanel") as Control
	if fork != null and fork.is_visible_in_tree():
		rail = maxf(rail, fork.position.y + fork.size.y + 6.0)
	return maxf(PANEL_SAFE_TOP, rail)


## The DRAFT frame height: what the cards need (DRAFT_BASE plus one card each, so a two-card draft
## is a smaller window than a three-card one), capped by what the left rail can spare between
## [param rail_top] and the wave controls, and floored so a squeezed rail still shows something.
## Clamped to MIN_EXPANDED_HEIGHT..MAX_EXPANDED_HEIGHT. Static so the rule is testable headlessly.
static func compute_expanded_height(
	view_size: Vector2,
	rail_top: float,
	option_count: int = 3
) -> float:
	var wanted: float = DRAFT_BASE_HEIGHT + DRAFT_CARD_HEIGHT * float(clampi(option_count, 1, 4))
	var available: float = view_size.y - PANEL_MARGIN - RAIL_BOTTOM_RESERVE - rail_top
	return clampf(minf(wanted, available), MIN_EXPANDED_HEIGHT, MAX_EXPANDED_HEIGHT)


## The panel's frame for a viewport of [param view_size]: left-justified in the left rail, exactly
## PANEL_WIDTH wide and the fitted draft height. It prefers [param preferred_top] and never rises
## into the top bar. Static so the rule is testable headlessly.
static func compute_panel_rect(view_size: Vector2, preferred_top: float, height: float) -> Rect2:
	var top: float = clampf(
		preferred_top,
		PANEL_SAFE_TOP,
		maxf(PANEL_SAFE_TOP, view_size.y - PANEL_MARGIN - height)
	)
	return Rect2(PANEL_MARGIN, top, PANEL_WIDTH, height)


func _sync_frame() -> void:
	var frame: Vector2 = Vector2(PANEL_WIDTH, _frame_height)
	if custom_minimum_size != frame:
		custom_minimum_size = frame
	_apply_panel_rect()


func _apply_panel_rect() -> void:
	var view: Vector2 = get_viewport_rect().size
	var rect: Rect2 = compute_panel_rect(view, _rail_top(), _frame_height)
	offset_left = rect.position.x
	offset_right = rect.position.x + rect.size.x
	offset_top = rect.position.y
	offset_bottom = rect.position.y + rect.size.y


func _gs() -> Node:
	return get_node_or_null("/root/GameState")
