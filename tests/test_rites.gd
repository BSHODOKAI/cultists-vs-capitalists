## Tests for the Rites + Settlement-cycle model.
##
## Rites are Corruption spent as a resource. Drawing them lowers the Corruption meter and adds
## settlement debt equal to the Corruption PAID, so every draw makes the next settlement heavier --
## but it cannot DEFER it: what calls the settlement is Corruption ACCRUED since the last one, and a
## draw never takes an accrued point back. Reaching the line CALLS the settlement and seals it; the
## pack is collected at the next wave start, and then the account SETTLES -- Corruption, the accrued
## clock and the debt all reset to 0. These tests pin that bargain: spending buys no time (only
## Penance does), and a sealed call cannot be undone.
extends Node

const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _GameState = preload("res://scripts/core/game_state.gd")
const _SimClock = preload("res://scripts/core/sim_clock.gd")


func _make_system() -> TowerSystem:
	var grid: HexGrid = _HexGrid.new(11)
	var path: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	grid.set_path_hexes(path)
	var ts: TowerSystem = _TowerSystem.new(grid, path)
	return ts


# --- Test 1: drawing spends Corruption and accrues Attention ------------------

func test_01_drawing_rites_spends_corruption_and_accrues_attention() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(40)
	var debt_before: int = ts.rite_debt
	var corruption_before: int = ts.corruption

	assert(ts.can_draw_rites(1), "40 Corruption must be enough to draw a Rite")
	assert(ts.draw_rites(1), "Drawing a Rite must succeed")

	assert(ts.rites == 1, "Drawing must bank 1 Rite")
	assert(
		ts.corruption == corruption_before - ts.get_rite_cost(),
		"Drawing must pay the Rite's Corruption cost"
	)
	assert(ts.rite_debt > debt_before, "Drawing must accrue Corporate Attention")
	assert(
		ts.get_rogue_attention() == ts.corruption + ts.rite_debt,
		"Attention (reporting only) must equal current Corruption plus outstanding settlement debt"
	)


func test_02_cannot_draw_below_cost() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(ts.get_rite_cost() - 1)
	assert(not ts.can_draw_rites(1), "Below the Rite cost the cult cannot draw")
	assert(not ts.draw_rites(1), "Drawing below cost must fail")
	assert(ts.rites == 0, "A failed draw must not bank a Rite")


# --- Test 3: spending cannot DEFER the call; a sealed call cannot be undone ------------------

func test_03_spending_cannot_defer_the_call() -> void:
	var ts: TowerSystem = _make_system()

	# The dodge this test exists to prevent: sit just under the line, spend the standing meter
	# down, then feed it again. While the call read the STANDING meter, the draw bought the wave
	# for free and a player who kept spending never faced the Rogues. The clock keeps every point
	# that ever landed.
	ts.set_corruption(ts.get_rogue_entity_threshold() - ts.get_rite_cost())
	assert(not ts.is_settlement_called(), "Setup: the clock sits below the line")
	assert(ts.draw_rites(1), "Spending just under the line must succeed")
	assert(
		ts.corruption < ts.get_rogue_entity_threshold() - ts.get_rite_cost(),
		"Setup: the draw must lower the standing meter"
	)
	assert(
		ts.get_settlement_accrued() >= ts.get_rogue_entity_threshold() - ts.get_rite_cost(),
		"The clock must NOT go backwards when Corruption is spent"
	)

	ts.add_corruption(ts.get_rite_cost())
	assert(
		ts.is_settlement_called(),
		"The call must fire on ACCRUED Corruption (standing %d, threshold %d)"
			% [ts.corruption, ts.get_rogue_entity_threshold()]
	)
	assert(
		ts.corruption < ts.get_rogue_entity_threshold(),
		"Setup: the call must have been issued while the STANDING meter was under the line"
	)
	var requested: int = ts.get_pending_settlement_count()
	while ts.can_draw_rites(1):
		ts.draw_rites(1)
	assert(ts.is_settlement_called(), "A sealed call must survive any amount of spending")
	var info: Dictionary = ts.start_wave(21, RandomNumberGenerator.new())
	assert(
		(info.get("rogue_entities", []) as Array).size() == requested,
		"The sealed pack (%d) must be exactly what the next wave collects" % requested
	)


# --- Test 3b: PENANCE is the lever that buys time --------------------------------------------

func test_03b_penance_pays_the_clock_down() -> void:
	var ts: TowerSystem = _make_system()
	var line: int = ts.get_rogue_entity_threshold()
	ts.add_corruption(line - ts.balance.penance_corruption_reduction)
	assert(ts.get_settlement_accrued() == line - ts.balance.penance_corruption_reduction, "Setup: the clock is short of the line")
	assert(not ts.is_settlement_called(), "Setup: not yet called")

	ts.offerings = ts.balance.penance_offerings_cost
	assert(ts.perform_penance(), "Penance must be payable while the clock runs")
	assert(
		ts.get_settlement_accrued() == line - 2 * ts.balance.penance_corruption_reduction,
		"Penance must pay the ACCRUED clock down, got %d" % ts.get_settlement_accrued()
	)
	assert(not ts.is_settlement_called(), "A clock paid below the line must not call")


# --- Test 4: the FIRST settlement is a warning shot, and the collection SETTLES the account ----

func test_04_first_settlement_is_softened_then_the_account_settles() -> void:
	var ts: TowerSystem = _make_system()

	# Climb to the ceiling: this CALLS the settlement. (Debt signed while the call is sealed raises
	# the NEXT one, never this one -- that rule is pinned in test_settlement_cycle.gd.)
	ts.set_corruption(ts.balance.corruption_max)
	assert(ts.is_settlement_called(), "Reaching the ceiling must call the settlement")

	# The FIRST settlement is a WARNING SHOT: severity is clamped to the grace cap.
	assert(ts.is_first_settlement(), "A fresh run has not settled yet")
	assert(
		ts.get_effective_reckoning_severity() <= ts.balance.first_reckoning_max_severity,
		"The first settlement must clamp severity to the grace cap"
	)
	var info: Dictionary = ts.start_wave(20, RandomNumberGenerator.new())
	var rogues: Array = info.get("rogue_entities", [])
	assert(not rogues.is_empty(), "A called settlement must be collected")
	assert(
		rogues.size() <= ts.balance.first_reckoning_max_rogues,
		"The FIRST settlement must be a warning shot (%d <= %d)"
			% [rogues.size(), ts.balance.first_reckoning_max_rogues]
	)
	var first: CombatUnit = rogues[0] as CombatUnit
	assert(
		first.spawn_level <= ts.balance.first_reckoning_max_severity,
		"The FIRST settlement must not carry the full banked severity (%d <= %d)"
			% [first.spawn_level, ts.balance.first_reckoning_max_severity]
	)

	# THE SETTLE: the collection clears BOTH the meter and the debt -- the cycle's ebb.
	assert(ts.rite_debt == 0, "The settlement must reset Rite debt, got %d" % ts.rite_debt)
	assert(ts.corruption == 0, "The settlement must reset Corruption to 0, got %d" % ts.corruption)
	assert(ts.get_rite_debt_severity() == 0, "Severity must be 0 after the settlement")
	assert(ts.meter_settlements() == 1, "The settlement must be counted")
	assert(not ts.is_settlement_called(), "The call must be cleared once it is collected")

	# The EBB: a settled, clean meter collects nothing on the next wave.
	var info_clean: Dictionary = ts.start_wave(21, RandomNumberGenerator.new())
	assert(
		(info_clean.get("rogue_entities", []) as Array).is_empty(),
		"A settled, clean meter must collect nothing on the next wave"
	)

	# The SECOND settlement is FULL STRENGTH: whatever debt was signed BEFORE the call lands in it.
	ts.set_corruption(0)
	ts.rite_debt = 100
	var expected_sev: int = ts.get_rite_debt_severity()
	assert(expected_sev > 0, "Setup: the account carries real debt")
	ts.set_corruption(ts.get_rogue_entity_threshold())
	var info2: Dictionary = ts.start_wave(22, RandomNumberGenerator.new())
	var rogues2: Array = info2.get("rogue_entities", [])
	assert(not rogues2.is_empty(), "A second called settlement must be collected")
	var second: CombatUnit = rogues2[0] as CombatUnit
	assert(
		second.spawn_level == expected_sev,
		"From the SECOND settlement on the full banked severity applies (%d == %d)"
			% [second.spawn_level, expected_sev]
	)
	assert(
		second.spawn_level > first.spawn_level,
		"A later settlement must be harder than the warning shot (%d > %d)"
			% [second.spawn_level, first.spawn_level]
	)
	assert(
		ts.rite_debt == 0 and ts.corruption == 0,
		"Every settlement settles the account (debt %d, corruption %d)" % [ts.rite_debt, ts.corruption]
	)


func test_05_no_corruption_means_no_rogues() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(0)
	assert(ts.rite_debt == 0, "A fresh cult has no Rite debt")
	assert(ts.get_rite_debt_severity() == 0, "A fresh cult has no reckoning severity")
	var info: Dictionary = ts.start_wave(11, RandomNumberGenerator.new())
	var rogues: Array = info.get("rogue_entities", [])
	assert(rogues.is_empty(), "No Corruption means no Rogue Entities")


# --- Test 6: a Reservoir raises the Rogue threshold WITH the cap ----------------

func test_06_held_reservoir_raises_the_rogue_threshold_with_the_cap() -> void:
	var ts: TowerSystem = _make_system()
	var base_threshold: int = ts.get_rogue_entity_threshold()
	assert(
		base_threshold == ts.balance.corruption_rogue_entity_threshold,
		"With no Reservoir the threshold must be the base value"
	)

	# A held Reservoir grants +25 Corruption headroom. The threshold must move with
	# it, or the site would let the cult climb past its own danger line.
	ts.corruption_cap_bonus = 25
	assert(ts.get_corruption_cap() > ts.balance.corruption_max, "A Reservoir must raise the cap")
	assert(
		ts.get_rogue_entity_threshold() == base_threshold + 25,
		"A held Reservoir must raise the Rogue threshold alongside the cap (got %d, expected %d)"
			% [ts.get_rogue_entity_threshold(), base_threshold + 25]
	)


# --- Test 5: the Rite bank --------------------------------------------------

func test_07_spending_rites_decrements_the_bank() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(50)
	assert(ts.draw_rites(2), "Drawing 2 Rites must succeed with 50 Corruption")
	assert(ts.rites == 2, "Must bank 2 Rites")

	assert(ts.spend_rites(1), "Spending a banked Rite must succeed")
	assert(ts.rites == 1, "Spending must decrement the bank")
	assert(not ts.spend_rites(5), "Cannot overspend the Rite bank")
	assert(ts.rites == 1, "A failed spend must not change the bank")


# --- Test 8: a held Reservoir is a Rite DISCOUNT, not a gate -------------------

func test_08_reservoir_is_a_discount_on_the_rite_cost() -> void:
	var ts: TowerSystem = _make_system()
	var base_cost: int = ts.balance.rite_corruption_cost
	# With no Reservoir, the drawable cost is the base.
	assert(ts.get_rite_cost() == base_cost, "Without a Reservoir the Rite cost is the base value")

	# A held Reservoir cheapens the draw (pushed as the 4th objective aggregate).
	ts.apply_objective_effects(0.0, 25, 1.0, 4)
	assert(
		ts.get_rite_cost() == maxi(1, base_cost - 4),
		"A held Reservoir must DISCOUNT the Rite cost (got %d)" % ts.get_rite_cost()
	)


# --- Test 9: Rites are drawable from Corruption ALONE (no Reservoir required) ---

func test_09_rites_drawable_from_corruption_alone_through_game_state() -> void:
	var gs: GameStateNode = get_node_or_null("/root/GameState") as GameStateNode
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	var clock: SimClockNode = get_node_or_null("/root/SimClock") as SimClockNode
	if clock == null:
		clock = _SimClock.new()
		clock.name = "SimClock"
		get_tree().root.add_child(clock)
	clock.manual_mode = true

	gs.start_new_run(9001)
	# No Reservoir exists (fresh run, no growth committed), yet the cult can draw once it
	# has paid enough Corruption. This is the decoupling: the branch must not die to map RNG.
	gs.tower_system.set_corruption(gs.tower_system.get_rite_cost())
	assert(
		gs.can_draw_rites(1),
		"Rites must be drawable from Corruption alone, with no Reservoir held"
	)
	assert(gs.request_draw_rites(1), "Drawing a Rite without a Reservoir must succeed")
	assert(gs.tower_system.rites == 1, "Drawing must bank a Rite")


# --- Test 10: the brink readout tracks the Rogue line --------------------------

func test_10_brink_readout_tracks_the_rogue_line() -> void:
	var ts: TowerSystem = _make_system()
	var threshold: int = ts.get_rogue_entity_threshold()
	var margin: int = ts.get_reckoning_brink_margin()
	assert(margin >= 1, "The brink band must be at least one point wide")

	ts.set_corruption(0)
	assert(not ts.is_at_reckoning_brink(), "0 Corruption is not the brink")
	assert(not ts.is_near_reckoning_brink(), "0 Corruption is not near the brink")
	assert(
		ts.get_corruption_to_reckoning() == threshold,
		"At 0 the readout must report the full distance to the line"
	)

	# One point below the band: still quiet.
	ts.set_corruption(threshold - margin - 1)
	assert(not ts.is_near_reckoning_brink(), "A point below the band must not warn")
	assert(not ts.is_at_reckoning_brink(), "A point below the band is not the brink")

	# First point inside the band: warn, but not yet the brink.
	ts.set_corruption(threshold - margin)
	assert(ts.is_near_reckoning_brink(), "Entering the band must count as near the line")
	assert(not ts.is_at_reckoning_brink(), "The band is not the line itself")

	# On the line: the brink, not merely "near".
	ts.set_corruption(threshold)
	assert(ts.is_at_reckoning_brink(), "The threshold must read as the brink")
	assert(not ts.is_near_reckoning_brink(), "At the line it is the brink, not merely near")
	assert(ts.get_corruption_to_reckoning() == 0, "At the line nothing is left to climb")

	# The pre-warning must name the SAME consequence the reckoning would deliver.
	var count: int = ts.get_next_reckoning_rogue_count()
	var leak: int = ts.get_next_reckoning_leak_cost()
	assert(count >= 1, "The next reckoning must promise at least one Rogue, got %d" % count)
	assert(
		leak >= ts.balance.rogue_entity_leak_lives,
		"A Rogue leak is the danger: the readout must report >= base leak lives"
	)
	var info: Dictionary = ts.start_wave(12, RandomNumberGenerator.new())
	var rogues: Array = info.get("rogue_entities", [])
	assert(
		rogues.size() == count,
		"The promised Rogue count must match what actually spawns (%d vs %d)"
			% [count, rogues.size()]
	)
	var first: CombatUnit = rogues[0] as CombatUnit
	assert(
		first.leak_cost == leak,
		"The promised per-leak cost must match the spawned Rogues (%d vs %d)"
			% [leak, first.leak_cost]
	)