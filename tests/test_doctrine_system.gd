## Headless test suite for DOCTRINES: the run-long policies drafted after surviving a reckoning
## (see [DoctrineData] / [DoctrineLibrary] / [DoctrineSystem]).
##
## Covers:
##   1. The catalog: twelve doctrines, unique ids, every card named and explained, every bill
##      rendered as text (a bill that cannot be printed would violate "never hide the bill").
##   2. Vocabulary discipline: every effect/bill key a doctrine carries is a declared key.
##   3. Deck determinism: one run seed -> one deck; shuffles cover the whole catalog exactly once.
##   4. Drafting: three cards face up, no repeats across drafts, owned ids never re-offered, the
##      take is index-driven and validated, and a fully-read book stops drafting.
##   5. Aggregation: additive keys sum, multiplier keys multiply, booleans OR, and the bill
##      summary renders the numbers the HUD will show.
##   6. Reset: a new run re-reads the same deck and forgets the old book.
extends Node

const _DoctrineLibrary = preload("res://scripts/doctrines/doctrine_library.gd")
const _DoctrineSystem = preload("res://scripts/doctrines/doctrine_system.gd")
const _C = preload("res://scripts/path/path_constants.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")
const _TopBar = preload("res://scripts/ui/top_bar.gd")
const _IntelPanel = preload("res://scripts/ui/intel_panel.gd")
const _DoctrinePanel = preload("res://scripts/ui/doctrine_panel.gd")
const _Telegraph = preload("res://scripts/ui/telegraph_layer.gd")


func _get_game_state() -> GameStateNode:
	var gs: GameStateNode = get_node_or_null("/root/GameState") as GameStateNode
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


func _get_sim_clock() -> SimClockNode:
	var clock: SimClockNode = get_node_or_null("/root/SimClock") as SimClockNode
	if clock == null:
		clock = _SimClock.new()
		clock.name = "SimClock"
		get_tree().root.add_child(clock)
	return clock


static func _make_test_system() -> TowerSystem:
	var grid := _HexGrid.new(42, _C.CHUNK_RADIUS, 0.0)
	var path: Array[Vector2i] = []
	for i in range(12):
		path.append(Vector2i(i, 0))
	var sys := _TowerSystem.new(grid, path)
	sys.offerings = 5000
	sys.scrap = 5000
	return sys


static func _rig_a_nail_gun(sys: TowerSystem, hex: Vector2i) -> TowerInstance:
	var rig: TowerInstance = sys.place_tower(hex, "hexed_nail_gun")
	sys.upgrade_tower(rig, "rapid_cycling")
	sys.upgrade_tower(rig, "drone_feeder")
	return rig


func _event_logged(gs: GameStateNode, kind: String) -> bool:
	for e_var: Variant in gs.event_log:
		var e: Dictionary = e_var as Dictionary
		if String(e.get("event", "")) == kind:
			return true
	return false


## Starts a run and parks it in the intermission that opens a doctrine draft (a reckoning was
## collected on the wave that just ended). Mirrors the GameState integration test's mechanism.
func _park_with_draft(gs: GameStateNode, seed_val: int) -> void:
	gs.start_new_run(seed_val)
	gs.set("_reckoning_collected_this_wave", true)
	gs.set("current_wave", 3)
	gs.call("_enter_intermission")
	assert(gs.doctrine_system.pending, "Setup must leave a draft open")


func _count_events(gs: GameStateNode, kind: String) -> int:
	var n: int = 0
	for e_var: Variant in gs.event_log:
		var e: Dictionary = e_var as Dictionary
		if String(e.get("event", "")) == kind:
			n += 1
	return n


func test_01_catalog_is_complete_and_legible() -> void:
	var doctrines: Array[DoctrineData] = _DoctrineLibrary.load_doctrines()
	assert(doctrines.size() == 12, "Expected 12 doctrines, found %d" % doctrines.size())
	var ids: Dictionary = {}
	for d: DoctrineData in doctrines:
		assert(not ids.has(d.id), "Duplicate doctrine id %s" % d.id)
		ids[d.id] = true
		assert(d.display_name.length() > 0, "A doctrine must be named (%s)" % d.id)
		assert(d.description.length() > 0, "A doctrine must say what it does (%s)" % d.id)
		assert(
			d.get_bill_line().length() > 0,
			"Doctrine %s carries a bill that renders as nothing" % d.id
		)
	# The three approved anchor doctrines exist with their recorded effects.
	var heavy: DoctrineData = _DoctrineLibrary.get_doctrine("heavy_feed")
	assert(heavy != null and heavy.grid_capacity_add == 40, "Heavy Feed must add +40 grid capacity")
	var night: DoctrineData = _DoctrineLibrary.get_doctrine("night_shift")
	assert(night != null and night.keep_cost_mult == 0.75, "Night Shift must cut KEEP cost to 75%")
	var fused: DoctrineData = _DoctrineLibrary.get_doctrine("fused_out")
	assert(fused != null and fused.shed_jank_to_zero, "Fused Out must settle rigs at 0 Jank")


func test_02_every_key_is_declared_vocabulary() -> void:
	for d: DoctrineData in _DoctrineLibrary.load_doctrines():
		for key: String in d.get_effects().keys():
			assert(
				_DoctrineLibrary.EFFECT_KEYS.has(key),
				"Doctrine %s carries undeclared effect key %s" % [d.id, key]
			)
		for key: String in d.get_bill().keys():
			assert(
				_DoctrineLibrary.BILL_KEYS.has(key),
				"Doctrine %s carries undeclared bill key %s" % [d.id, key]
			)
		assert(
			d.bill_settlement_debt_add > 0,
			"Doctrine %s has no settlement debt -- every doctrine must carry the uniform bill" % d.id
		)


func test_03_deck_is_deterministic_and_covers_the_catalog() -> void:
	var a := _DoctrineSystem.new()
	a.reset(4242)
	var b := _DoctrineSystem.new()
	b.reset(4242)
	# Cards legitimately re-appear on later drafts until they are TAKEN (the deck head only moves
	# when a card leaves it), so the invariant is: no draft holds the same card twice, and the
	# taken sequence walks the whole catalog without a single repeat.
	var taken_ids: Dictionary = {}
	for i: int in range(12):
		var opened_a: bool = a.open_draft()
		var opened_b: bool = b.open_draft()
		assert(opened_a == opened_b, "Two identical seeds disagreed about the %d-th draft" % i)
		assert(a.current_draft == b.current_draft, "Two identical seeds drew different cards")
		var in_draft: Dictionary = {}
		for id: String in a.current_draft:
			assert(not in_draft.has(id), "One draft offered %s twice" % id)
			in_draft[id] = true
		var taken: String = a.take(0)
		assert(taken == b.take(0), "Two identical seeds took different cards")
		assert(not taken_ids.has(taken), "The deck paid out %s twice" % taken)
		taken_ids[taken] = true
	assert(taken_ids.size() == 12, "A full pass must pay out every doctrine exactly once")


func test_04_drafting_never_repeats_and_never_holds_a_wave() -> void:
	var sys := _DoctrineSystem.new()
	sys.reset(777)
	assert(not sys.pending, "A fresh book has no draft open")
	assert(sys.take(0) == "", "Taking with no draft open must be a no-op")
	var drafts: int = 0
	while sys.open_draft():
		drafts += 1
		assert(sys.pending, "An open draft must report pending")
		var options: Array[DoctrineData] = sys.get_draft_data()
		assert(options.size() == mini(_DoctrineSystem.DRAFT_SIZE, 12 - sys.owned.size()))
		for d: DoctrineData in options:
			assert(not sys.owned.has(d.id), "An owned doctrine was offered again: %s" % d.id)
		assert(sys.take(-1) == "", "A negative index must be rejected")
		assert(sys.take(99) == "", "An out-of-range index must be rejected")
		var taken: String = sys.take(0)
		assert(taken != "", "Taking the first card must succeed")
		assert(sys.has(taken), "A taken doctrine must join the book")
		assert(not sys.pending, "The draft closes once a card is taken")
	assert(sys.owned.size() == 12, "Twelve drafts must exhaust the book")
	assert(drafts == 12, "Expected 12 drafts across the full deck, saw %d" % drafts)
	assert(sys.drafts_opened == 12, "drafts_opened must count every opened draft")


func test_05_effects_aggregate_additively_and_multiplicatively() -> void:
	var sys := _DoctrineSystem.new()
	sys.reset(1)
	# Neutral before anything is sworn.
	var neutral: Dictionary = sys.get_effects()
	assert(float(neutral["tower_damage_mult"]) == 1.0, "A fresh run must be neutral")
	assert(int(neutral["grid_capacity_add"]) == 0, "A fresh run must have no extra capacity")
	sys.owned = ["standing_order", "bulk_rate", "fused_out", "cold_ledger"]
	var fx: Dictionary = sys.get_effects()
	assert(float(fx["tower_damage_mult"]) == 1.08, "Standing Order must give +8% damage")
	assert(float(fx["build_cost_mult"]) == 0.92, "Bulk Rate must give -8% build cost")
	assert(float(fx["corruption_accrual_mult"]) == 0.85, "Cold Ledger must slow the clock to 85%")
	assert(bool(fx["shed_jank_to_zero"]), "Fused Out must flip the settle target to 0")
	var bill: Dictionary = sys.get_bill()
	assert(int(bill["settlement_debt_add"]) == 8 + 7 + 3 + 4, "Bills must sum: got %d" % int(bill["settlement_debt_add"]))
	assert(int(bill["rite_cost_add"]) == 1, "Cold Ledger's Rite surcharge must land")
	assert(absf(float(bill["shed_jam_chance_add"]) - 0.1) < 0.0001, "Fused Out's shed surcharge must land")
	var summary: String = sys.get_bill_summary()
	assert(summary.contains("+22 settlement debt"), "The summary must itemize debt: %s" % summary)


func test_06_reset_rewinds_the_book_and_the_deck() -> void:
	var sys := _DoctrineSystem.new()
	sys.reset(31337)
	sys.open_draft()
	sys.take(0)
	assert(sys.owned.size() == 1, "Setup failed")
	sys.reset(31337)
	assert(sys.owned.is_empty(), "A new run must forget the old book")
	assert(not sys.pending, "A new run must close any open draft")
	assert(sys.get_bill_summary() == "No doctrines sworn.", "A fresh book must summarize as empty")
	var ref := _DoctrineSystem.new()
	ref.reset(31337)
	sys.open_draft()
	ref.open_draft()
	assert(sys.current_draft == ref.current_draft, "A re-read deck must draw the same cards")


# --- Test 7: GameState -- the draft opens after a SURVIVED reckoning, and only then -----------

func test_07_game_state_opens_the_draft_after_a_survived_reckoning() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777101)
	assert(gs.doctrine_system != null, "A run must own a doctrine book")
	assert(not gs.doctrine_system.pending, "A fresh run must not have a draft open")

	# An ordinary intermission (no reckoning collected) must NOT draft.
	gs.set("current_wave", 3)
	gs.call("_enter_intermission")
	assert(not gs.doctrine_system.pending, "An ordinary intermission must not open a draft")
	assert(not _event_logged(gs, "doctrine_draft_opened"), "No draft event without a reckoning")

	# The intermission after a collected reckoning DOES draft -- three cards, no wave hold.
	gs.set("_reckoning_collected_this_wave", true)
	var options_seen: Array = []
	gs.doctrine_draft_opened.connect(func(options: Array) -> void: options_seen.append(options))
	gs.call("_enter_intermission")
	assert(gs.doctrine_system.pending, "A survived reckoning must open a draft")
	assert(options_seen.size() == 1, "doctrine_draft_opened must fire exactly once")
	assert(gs.doctrine_system.current_draft.size() == 3, "The draft must offer three cards")
	assert(_event_logged(gs, "doctrine_draft_opened"), "The draft must be booked in the event log")
	assert(not gs.is_fork_decision_pending(), "A doctrine draft never holds the wave")

	# A second survived reckoning while the draft is still open must NOT re-roll the cards.
	var held: Array = gs.doctrine_system.current_draft.duplicate()
	gs.set("_reckoning_collected_this_wave", true)
	gs.call("_enter_intermission")
	assert(gs.doctrine_system.current_draft == held, "Cards must never re-roll under the hand")

	# Taking is a LOGGED command and pushes the book's aggregation into TowerSystem.
	var taken_id: String = gs.doctrine_system.current_draft[0]
	var taken_flags: Array = []
	gs.doctrine_taken.connect(func(_id: String, count: int) -> void: taken_flags.append(count))
	assert(gs.request_take_doctrine(0), "Taking the first card must succeed")
	assert(gs.doctrine_system.has(taken_id), "The card must join the book")
	assert(taken_flags == [1], "doctrine_taken must carry the owned count")
	assert(not gs.doctrine_system.pending, "The draft closes once taken")
	assert(_event_logged(gs, "doctrine_taken"), "The take must be booked in the event log")
	var found_cmd: bool = false
	for c_var: Variant in gs.command_log:
		var c: Dictionary = c_var as Dictionary
		if String(c.get("command", "")) == "take_doctrine":
			found_cmd = true
	assert(found_cmd, "take_doctrine must be recorded in the command log")
	# The effects loop is live: the book's bill is now standing debt on TowerSystem.
	assert(
		gs.tower_system.get_doctrine_debt() == gs.doctrine_system.get_bill()["settlement_debt_add"],
		"TowerSystem must carry the book's aggregated bill"
	)
	# Replay dispatch of the same command against a closed draft is a harmless no-op.
	gs.call("_execute_replayed_command", {"command": "take_doctrine", "payload": {"index": 0}})
	assert(gs.doctrine_system.owned.size() == 1, "A stale replayed take must not double-apply")


# --- Test 8: TowerSystem / GridSystem read the doctrine effects and bills --------------------

func test_08_tower_system_reads_doctrine_effects_and_bills() -> void:
	var sys: TowerSystem = _make_test_system()
	var fx: Dictionary = {
		"grid_capacity_add": 40,
		"jam_duration_mult": 0.8,
		"kill_scrap_mult": 1.15,
		"kill_offering_mult": 1.0,
		"income_mult": 1.15,
		"build_cost_mult": 0.92,
		"sell_refund_add": 0.15,
		"tower_damage_mult": 1.08,
		"detection_range_add": 1.0,
		"corruption_accrual_mult": 0.85,
		"settlement_threshold_add": 15,
		"shed_jank_to_zero": true,
	}
	var bill: Dictionary = {
		"settlement_debt_add": 10,
		"rite_cost_add": 1,
		"shed_jam_chance_add": 0.1,
	}
	sys.apply_doctrine_state(fx, bill)
	assert(sys.get_doctrine_debt() == 10, "The bill must land on TowerSystem")

	# THRESHOLD: PATIENT DEBT moves the line itself.
	assert(
		sys.get_rogue_entity_threshold() == sys.balance.corruption_rogue_entity_threshold + 15,
		"PATIENT DEBT must raise the settlement line by 15"
	)
	# ACCRUAL: COLD LEDGER scales what lands into the clock (85% of 10 = 9), with a floor of 1.
	sys.add_corruption(10)
	assert(sys.get_settlement_accrued() == 9, "COLD LEDGER must slow the clock (got %d)" % sys.get_settlement_accrued())
	# SEVERITY: doctrine debt is PERMANENT and adds to the settlement's severity.
	sys.rite_debt = 20
	assert(sys.get_rite_debt_severity() == 1, "20 rite debt + 10 doctrine debt must floor to severity 1")
	# RITE COST: the bill surcharges every draw.
	assert(
		sys.get_rite_cost() == sys.balance.rite_corruption_cost + 1,
		"COLD LEDGER must surcharge Rites by 1 Corruption"
	)
	# BUILD COST and SELL REFUND: BULK RATE / WIDOW'S SHARE.
	var build_cost: int = sys.get_tower_build_cost("hexed_nail_gun")
	assert(
		build_cost == roundi(30.0 * 0.92),
		"BULK RATE must discount the build to %d (got %d)" % [roundi(30.0 * 0.92), build_cost]
	)
	var rig: TowerInstance = _rig_a_nail_gun(sys, Vector2i(3, 2))
	var sale: Dictionary = sys.sell_tower(rig)
	var spent_off: int = rig.total_offerings_spent
	assert(
		int(sale["offerings_refund"]) == roundi(float(spent_off) * 0.85),
		"WIDOW'S SHARE must refund 85%% (got %d of %d)" % [int(sale["offerings_refund"]), spent_off]
	)
	# GRID CAPACITY: HEAVY FEED raises the installed feed the chip reads.
	var grid_state: Dictionary = sys.get_grid_state()
	assert(
		int(grid_state["capacity"]) == sys.balance.grid_base_capacity + 40,
		"HEAVY FEED must add +40 capacity (got %d)" % int(grid_state["capacity"])
	)
	# JAM DURATION: LONG HOURS shortens the curve by 20%.
	var rig2: TowerInstance = _rig_a_nail_gun(sys, Vector2i(4, 2))
	assert(rig2 != null, "Second rig must place (within 2 hexes of the path)")
	sys.doctrine_jam_duration_mult = 1.0
	var base_duration: float = sys.get_effective_jam_duration(rig2)
	sys.doctrine_jam_duration_mult = 0.8
	var short_duration: float = sys.get_effective_jam_duration(rig2)
	assert(
		absf(short_duration - base_duration * 0.8) < 0.01,
		"LONG HOURS must shorten jams by 20%% (%.3f -> %.3f)" % [base_duration, short_duration]
	)
	# FUSED OUT: the outage lands every rig at 0 rather than its baseline.
	sys.power_grid.called = true
	sys.power_grid.begin_collection()
	rig2.jank = 40
	sys.power_grid.evaluate_wave_end(sys.towers, sys.balance, 9, 40, true)
	assert(rig2.jank == 0, "FUSED OUT must settle the thorough outage at 0 Jank (got %d)" % rig2.jank)
	# ...and the ordinary settle still lands at the built-in set value.
	sys.power_grid.called = true
	sys.power_grid.begin_collection()
	rig2.jank = 40
	sys.power_grid.evaluate_wave_end(sys.towers, sys.balance, 12, 40, false)
	assert(rig2.jank == rig2.jank_baseline, "Without FUSED OUT the settle must land at baseline")
	# Ablation: clearing the book restores every neutral.
	sys.clear_doctrine_state()
	assert(sys.get_doctrine_debt() == 0, "Clearing must drop the bill")
	assert(sys.get_rite_cost() == sys.balance.rite_corruption_cost, "Clearing must drop the surcharge")
	assert(
		sys.get_rogue_entity_threshold() == sys.balance.corruption_rogue_entity_threshold,
		"Clearing must restore the base line"
	)
	assert(int(sys.get_grid_state()["capacity"]) == sys.balance.grid_base_capacity, "Clearing must drop the feed")


# --- Test 9: the draft panel -- three cards, each with its bill, and the take path ------------

func test_09_doctrine_panel_offers_three_cards_with_their_bills() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	_park_with_draft(gs, 777201)
	var panel: DoctrinePanel = _DoctrinePanel.new()
	add_child(panel)
	assert(panel.visible, "An open draft must show the panel")
	var cards: Array[Dictionary] = panel.get_card_summaries()
	assert(cards.size() == 3, "Three cards must be offered, got %d" % cards.size())
	for c: Dictionary in cards:
		assert(String(c.get("name", "")).length() > 0, "Every card must be named")
		assert(String(c.get("description", "")).length() > 0, "Every card must say what it does")
		assert(
			String(c.get("bill", "")).length() > 0,
			"Every card must print its bill on its face: %s" % String(c.get("name", "?"))
		)
	# Each card carries exactly one Swear button, and it names the policy it swears.
	var swear_buttons: int = 0
	for n: Node in panel.find_children("*", "Button", true, false):
		if (n as Button).text.begins_with("Swear "):
			swear_buttons += 1
	assert(swear_buttons == 3, "The draft must offer three Swear buttons, got %d" % swear_buttons)
	# The panel's own handler takes through the shared, logged command and closes the draft.
	var expected_id: String = gs.doctrine_system.current_draft[1]
	panel.call("_on_swear_pressed", 1)
	assert(gs.doctrine_system.has(expected_id), "The sworn card must join the book")
	assert(not panel.visible, "The panel must fall away once the draft is closed")
	panel.queue_free()


# --- Test 10: the TopBar chip -- counts the book, names every policy and its bill -------------

func test_10_top_bar_chip_counts_and_explains_the_doctrines() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	var tb: TopBar = _TopBar.new()
	add_child(tb)
	gs.start_new_run(777202)
	tb.call("refresh")
	var label: Label = tb.get("_doctrines_label") as Label
	assert(label != null, "The bar must own a doctrines chip")
	assert(not label.visible, "No chip while nothing is sworn")
	# A waiting draft shows the chip, marked, and its hover says the wave is not held.
	_park_with_draft(gs, 777202)
	tb.call("refresh")
	assert(label.visible, "A waiting draft must show the chip")
	assert(label.text.contains("DRAFT"), "The chip must mark the waiting draft: %s" % label.text)
	assert(
		label.tooltip_text.contains("It does not hold the wave"),
		"The hover must say the draft is not a wave hold"
	)
	# Take the first card: the chip counts it, and the hover names it with its bill.
	var taken_id: String = gs.doctrine_system.current_draft[0]
	assert(gs.request_take_doctrine(0), "Setup take must succeed")
	tb.call("refresh")
	assert(label.text == "DOCTRINES (1)", "The chip must count the book: %s" % label.text)
	var d: DoctrineData = _DoctrineLibrary.get_doctrine(taken_id)
	assert(label.tooltip_text.contains(d.display_name), "The hover must name the policy")
	assert(label.tooltip_text.contains(d.get_bill_line()), "The hover must state the bill it carries")
	assert(label.tooltip_text.contains("1 doctrine"), "The hover must summarize the carried bill")
	tb.queue_free()


# --- Test 11: the Intel panel itemizes doctrine debt in the settlement pre-warning -----------

func test_11_intel_itemizes_doctrine_debt_at_the_brink() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777203)
	var ts: TowerSystem = gs.tower_system
	var ip: IntelPanel = _IntelPanel.new()
	add_child(ip)
	var brink: Label = ip.get("_brink_label") as Label
	assert(brink != null, "The intel panel must own the brink line")
	# Nothing sworn, nothing at the line: the line stays quiet.
	assert(not brink.visible, "The pre-warning must be silent well under the line")
	# Swear a bill, then reach the line: the pre-warning itemizes the doctrine share.
	ts.apply_doctrine_state({}, {"settlement_debt_add": 12, "rite_cost_add": 0, "shed_jam_chance_add": 0.0})
	ts.add_corruption(ts.get_rogue_entity_threshold())
	ip.call("_refresh_brink_only")
	assert(brink.visible, "The pre-warning must show at the line")
	assert(
		brink.text.contains("Doctrines add +12 settlement debt."),
		"The debt must be itemized, not folded in: %s" % brink.text
	)
	# Clearing the book drops the sentence -- the standard lines read as they did before doctrines.
	ts.clear_doctrine_state()
	ip.call("_refresh_brink_only")
	assert(
		not brink.text.contains("Doctrines add"),
		"Without doctrines the line must read as before: %s" % brink.text
	)
	ip.queue_free()


# --- Test 12: the telegraph announces the draft ----------------------------------------------

func test_12_telegraph_announces_the_draft() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	gs.start_new_run(777204)
	var tg: TelegraphLayer = _Telegraph.new()
	add_child(tg)
	_park_with_draft(gs, 777204)
	var banner: Label = tg.get("_banner_label") as Label
	assert(banner != null, "The telegraph must own its banner label")
	assert(banner.text.contains("DOCTRINE"), "The draft must be announced on screen: %s" % banner.text)
	tg.queue_free()


# --- Test 13: a waiting draft re-announces itself every intermission -------------------------

func test_13_a_waiting_draft_re_announces_itself_every_intermission() -> void:
	_get_sim_clock()
	var gs: GameStateNode = _get_game_state()
	# A NEW draft does not remind on the intermission that opens it -- the offer IS the announcement.
	_park_with_draft(gs, 777205)
	assert(
		_count_events(gs, "doctrine_draft_reminder") == 0,
		"The opening intermission must not remind about itself"
	)
	var reminders: Array = []
	gs.doctrine_draft_reminder.connect(func(wave: int) -> void: reminders.append(wave))
	# A quiet intermission with the draft still face-up: it speaks up again.
	gs.set("current_wave", 4)
	gs.call("_enter_intermission")
	assert(
		_count_events(gs, "doctrine_draft_reminder") == 1,
		"A waiting draft must remind exactly once per intermission"
	)
	assert(reminders.size() == 1, "The reminder must reach the HUD (signal emitted)")
	assert(gs.doctrine_system.pending, "A reminder must never take the pick for the player")
	# Take it; the reminders stop.
	assert(gs.request_take_doctrine(0), "Taking the card must succeed")
	gs.set("current_wave", 5)
	gs.call("_enter_intermission")
	assert(
		_count_events(gs, "doctrine_draft_reminder") == 1,
		"A sworn book must stop reminding"
	)
