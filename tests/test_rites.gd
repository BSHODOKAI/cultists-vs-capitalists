## Tests for the Rites + Corporate Attention model.
##
## Rites are Corruption spent as a resource. Drawing them lowers the Corruption
## meter but adds permanent Corporate Attention, and Rogue Entities trigger off
## ATTENTION (corruption + debt) rather than Corruption alone. The point of the
## design is that spending Corruption can never be used to dodge the Rogue spawn.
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
		"Attention must equal current Corruption plus cumulative Rite debt"
	)


func test_02_cannot_draw_below_cost() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(ts.get_rite_cost() - 1)
	assert(not ts.can_draw_rites(1), "Below the Rite cost the cult cannot draw")
	assert(not ts.draw_rites(1), "Drawing below cost must fail")
	assert(ts.rites == 0, "A failed draw must not bank a Rite")


# --- Test 3: Corruption is the gate, so spending it backs you off the brink ----

func test_03_draining_corruption_into_rites_backs_you_off_the_brink() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(ts.get_rogue_entity_threshold())
	assert(
		ts.corruption >= ts.get_rogue_entity_threshold(),
		"Setup: the cult must be sitting ON the Rogue threshold"
	)

	# Draw Rites until Corruption is back under the line.
	var draws: int = 0
	while ts.corruption >= ts.get_rogue_entity_threshold() and ts.can_draw_rites(1) and draws < 50:
		ts.draw_rites(1)
		draws += 1
	assert(draws > 0, "Drawing must be possible at the threshold")
	assert(
		ts.corruption < ts.get_rogue_entity_threshold(),
		"Drawing Rites must pull Corruption back under the Rogue line"
	)

	# Even with Rite debt outstanding, no Rogues: the gate is the Corruption you
	# are holding NOW. This is the whole point of the redesign -- spending has to be
	# a real way to back off the brink, or the branch reads as a trap.
	assert(ts.rite_debt > 0, "Setup: drawing must have accrued Rite debt")
	var info: Dictionary = ts.start_wave(20, RandomNumberGenerator.new())
	var rogues: Array = info.get("rogue_entities", [])
	assert(
		rogues.is_empty(),
		"Rites drawn to pull Corruption under the line must prevent the reckoning (debt %d, corruption %d, threshold %d)"
			% [ts.rite_debt, ts.corruption, ts.get_rogue_entity_threshold()]
	)


# --- Test 4: the reckoning's FIRST contact is a warning shot, then it scales with debt
# --- and RESETS (no snowball) ----------------------------------------------------

func test_04_reckoning_scales_with_debt_then_resets_so_it_cannot_snowball() -> void:
	var ts: TowerSystem = _make_system()

	# Accrue a pile of debt, then climb back over the threshold.
	ts.set_corruption(ts.balance.corruption_max)
	while ts.can_draw_rites(1):
		ts.draw_rites(1)
	var severity: int = ts.get_rite_debt_severity()
	assert(severity > 0, "Drawing Rites must build Rite-debt severity, got %d" % severity)

	# The FIRST reckoning is a WARNING SHOT: the pack and its severity are capped, so a run's
	# first brush with Rogues teaches rather than kills.
	assert(ts.is_first_reckoning(), "A fresh run has not faced a reckoning yet")
	assert(
		ts.get_effective_reckoning_severity() <= ts.balance.first_reckoning_max_severity,
		"The first reckoning must clamp severity to the grace cap"
	)
	ts.set_corruption(ts.get_rogue_entity_threshold())
	var info: Dictionary = ts.start_wave(20, RandomNumberGenerator.new())
	var rogues: Array = info.get("rogue_entities", [])
	assert(not rogues.is_empty(), "At the threshold the Rogues must wake")
	var first: CombatUnit = rogues[0] as CombatUnit
	assert(
		rogues.size() <= ts.balance.first_reckoning_max_rogues,
		"The FIRST reckoning must be capped to a warning shot (%d <= %d)"
			% [rogues.size(), ts.balance.first_reckoning_max_rogues]
	)
	assert(
		first.spawn_level <= ts.balance.first_reckoning_max_severity,
		"The FIRST reckoning must not carry the full banked severity (%d <= %d)"
			% [first.spawn_level, ts.balance.first_reckoning_max_severity]
	)

	# THE RESET: the reckoning consumes the debt, so it cannot compound.
	assert(ts.rite_debt == 0, "The reckoning must reset Rite debt, got %d" % ts.rite_debt)
	assert(ts.get_rite_debt_severity() == 0, "Severity must be 0 after the reckoning")
	assert(ts.rogue_reckonings == 1, "The reckoning must be counted")
	assert(not ts.is_first_reckoning(), "After one reckoning the grace no longer applies")

	# The SECOND reckoning is FULL STRENGTH: rebuild debt and climb the line again.
	ts.set_corruption(ts.balance.corruption_max)
	while ts.can_draw_rites(1):
		ts.draw_rites(1)
	var severity2: int = ts.get_rite_debt_severity()
	assert(severity2 > 0, "Rites drawn after the first reckoning must build severity again")
	ts.set_corruption(ts.get_rogue_entity_threshold())
	var info2: Dictionary = ts.start_wave(21, RandomNumberGenerator.new())
	var rogues2: Array = info2.get("rogue_entities", [])
	assert(not rogues2.is_empty(), "Staying at the threshold means Rogues keep coming")
	var second: CombatUnit = rogues2[0] as CombatUnit
	assert(
		second.spawn_level >= severity2,
		"From the SECOND reckoning on, the full banked debt severity applies (%d >= %d)"
			% [second.spawn_level, severity2]
	)
	assert(
		second.spawn_level > first.spawn_level,
		"A later reckoning must be able to be harder than the warning shot (%d > %d)"
			% [second.spawn_level, first.spawn_level]
	)
	assert(ts.rite_debt == 0, "A reckoning must reset Rite debt")

	# No new debt => the next one is milder: the reset is what stops a snowball.
	ts.set_corruption(ts.get_rogue_entity_threshold())
	var info3: Dictionary = ts.start_wave(22, RandomNumberGenerator.new())
	var rogues3: Array = info3.get("rogue_entities", [])
	var third: CombatUnit = rogues3[0] as CombatUnit
	assert(
		third.spawn_level < second.spawn_level,
		"With no new debt the reckoning must be milder -- no snowball (%d < %d)"
			% [third.spawn_level, second.spawn_level]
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