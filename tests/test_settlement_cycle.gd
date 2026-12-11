## Tests for THE SETTLEMENT CYCLE -- the Corruption meter as a cycle rather than a parked threshold.
##
## The meter FILLS, is CALLED when the Corruption it has ACCRUED since the last settlement reaches
## its ceiling (sealed: the pack is frozen and announced), is COLLECTED at the next wave start, and
## then the account SETTLES -- Corruption, the accrued clock, Rite debt AND the Rogues' kill level
## all reset. Spending Corruption DEEPENS the next call but can no longer defer it (the exploit the
## clock exists to close, see test_10); spending after the call cannot undo it. These tests pin the
## pieces the HUD's promise and the player's decisions rest on.
extends Node

const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _TowerBalanceData = preload("res://scripts/towers/tower_balance_data.gd")


func _make_system() -> TowerSystem:
	var grid: HexGrid = _HexGrid.new(11)
	var path: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	grid.set_path_hexes(path)
	return _TowerSystem.new(grid, path)


func _rng(seed_val: int = 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	return r


# --- Test 1: the call is sealed, and the pack is FROZEN at the call ------------------------

func test_01_call_is_sealed_and_the_pack_is_frozen() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(ts.get_rogue_entity_threshold() - 1)
	assert(not ts.is_settlement_called(), "Setup: one point under the ceiling is not yet a call")

	ts.add_corruption(1)
	assert(ts.is_settlement_called(), "Reaching the ceiling must CALL the settlement")
	var frozen_count: int = ts.get_pending_settlement_count()
	var frozen_leak: int = ts.get_pending_settlement_leak_cost()
	assert(frozen_count >= 1, "A call must freeze a real pack")
	assert(
		ts.get_next_reckoning_rogue_count() == frozen_count,
		"The pre-warning must read the FROZEN pack once the call is sealed"
	)

	# Debt signed AFTER the call cannot change what is already sealed: it lands on the NEXT cycle.
	ts.rite_debt = 500
	assert(
		ts.get_pending_settlement_count() == frozen_count,
		"The frozen pack must not grow when debt is signed after the call"
	)
	assert(
		ts.get_effective_reckoning_severity() <= ts.balance.first_reckoning_max_severity,
		"The first settlement stays softened even with runaway debt signed after the call"
	)

	var info: Dictionary = ts.start_wave(12, _rng(1), 30.0, {})
	var rogues: Array = info["rogue_entities"] as Array
	assert(rogues.size() == frozen_count, "The collection must spawn exactly the frozen pack")
	for r_var: Variant in rogues:
		var rogue: CombatUnit = r_var as CombatUnit
		assert(rogue.leak_cost == frozen_leak, "The frozen per-leak cost must be the one that spawns")
	assert(
		String(info["reckoning_kind"]) == "corruption",
		"The meter's pack must report as kind 'corruption'"
	)


# --- Test 2: the collection SETTLES the account (the ebb) ----------------------------------

func test_02_collection_settles_the_account() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(ts.balance.corruption_max)
	assert(ts.is_settlement_called(), "Setup: the ceiling calls the settlement")

	ts.start_wave(12, _rng(2), 30.0, {})
	assert(ts.corruption == 0, "The collection must reset Corruption to 0")
	assert(ts.rite_debt == 0, "The collection must reset Rite debt to 0")
	assert(not ts.is_settlement_called(), "The call must clear once it is collected")
	assert(ts.meter_settlements() == 1, "The collection must be counted as a meter settlement")

	# Clean meter, next wave: nothing is collected -- the breathing room the cycle exists to give.
	var info: Dictionary = ts.start_wave(13, _rng(3), 30.0, {})
	assert(
		(info["rogue_entities"] as Array).is_empty(),
		"A settled, clean meter must collect nothing on the next wave"
	)


# --- Test 3: the first-contact grace is PER CHANNEL ----------------------------------------

func test_03_the_warning_shot_grace_is_per_channel() -> void:
	# A Ledger firing first must not harden the meter's first settlement.
	var ts: TowerSystem = _make_system()
	ts.set_corruption(0)
	var ledger_info: Dictionary = ts.start_wave(ts.balance.late_reckoning_start_wave, _rng(4), 30.0, {})
	assert(String(ledger_info["reckoning_kind"]) == "ledger", "Setup: the Ledger must have fired")
	assert(not ts.is_first_ledger(), "The Ledger's OWN grace is spent by that contact")
	assert(ts.is_first_settlement(), "The meter has still never settled")
	ts.rite_debt = 500
	assert(
		ts.get_effective_reckoning_severity() <= ts.balance.first_reckoning_max_severity,
		"The meter's first settlement must STILL be a warning shot after a Ledger fired first"
	)

	# ...and a meter settlement first must not spend the Ledger's own grace.
	var ts2: TowerSystem = _make_system()
	ts2.set_corruption(ts2.balance.corruption_max)
	ts2.start_wave(12, _rng(5), 30.0, {})
	assert(ts2.meter_settlements() == 1, "Setup: the meter settled first")
	assert(ts2.is_first_ledger(), "The Ledger's grace must survive the meter settling first")


# --- Test 4: kill-fed Corruption is capped per wave ---------------------------------------

func test_04_kill_feed_is_capped_per_wave() -> void:
	var ts: TowerSystem = _make_system()
	var cap: int = ts.balance.settlement_feed_per_wave_cap
	assert(cap > 0, "Setup: the per-wave kill-feed cap must be enabled by default")

	# The ledger only accepts so much per night: the budget absorbs the feed, then refuses the rest.
	assert(ts._apply_kill_feed_cap(cap) == cap, "The wave's whole feed budget must be spendable")
	assert(ts._apply_kill_feed_cap(9) == 0, "Once the budget is spent, further kills feed nothing")

	# A new wave refills the budget.
	ts.start_wave(12, _rng(6), 30.0, {})
	assert(ts._apply_kill_feed_cap(3) == 3, "A new wave must restore the feed budget")


# --- Test 5: the debt law charges by VALUE drawn, not by signature count -------------------

func test_05_debt_follows_corruption_paid_not_signature_count() -> void:
	var ts: TowerSystem = _make_system()
	ts.set_corruption(60)
	ts.objective_rite_cost_discount = 6
	var cost: int = ts.get_rite_cost()
	assert(
		cost == maxi(1, ts.balance.rite_corruption_cost - 6),
		"Setup: the Reservoir must have discounted the draw"
	)
	var debt_before: int = ts.rite_debt
	var corruption_before: int = ts.corruption
	assert(ts.draw_rites(1), "Setup: the draw must succeed")
	assert(ts.corruption == corruption_before - cost, "A draw must pay its (discounted) Corruption cost")
	assert(
		ts.rite_debt - debt_before == cost,
		"Settlement debt must equal the Corruption PAID (%d), not a flat per-signature price" % cost
	)
	# The Ledger still prices every SIGNATURE, discount or not: it remembers bargains, not value.
	assert(
		ts.get_bargain_attention() == ts.rites_drawn_total * ts.balance.rite_debt_per_rite + ts.corruption,
		"Bargain Attention must keep pricing Rites per signature"
	)


# --- Test 6: the reset switch keeps the legacy meter when turned off ------------------------
func test_06_with_resets_disabled_the_meter_stays_where_it_is() -> void:
	var ts: TowerSystem = _make_system()
	var bal: TowerBalanceData = (ts.balance as TowerBalanceData).duplicate(true)
	bal.settlement_resets_corruption = false
	ts.balance = bal

	ts.set_corruption(ts.get_rogue_entity_threshold())
	assert(ts.is_settlement_called(), "Setup: the ceiling calls the settlement")
	ts.start_wave(12, _rng(7), 30.0, {})
	assert(
		ts.corruption == ts.get_rogue_entity_threshold(),
		"With the reset switch OFF the meter must stay where it is (legacy behavior)"
	)
	assert(not ts.is_settlement_called(), "The call must still clear when it is collected")


# --- Test 7: the stage omen is FIRST CONTACT only, so a later cycle does not re-teach it ----

func test_07_a_later_cycle_does_not_re_announce_a_known_rung() -> void:
	var ts: TowerSystem = _make_system()
	var seen: Array[int] = []
	ts.corruption_stage_changed.connect(
		func(idx: int, _name: String, _omen: bool) -> void: seen.append(idx)
	)

	# The first climb reaches Withering -- a rung this run has never announced.
	ts.set_corruption(75)
	ts.start_wave(6, _rng(8), 30.0, {})
	assert(seen.size() == 1, "The first climb must announce the new rung once, got %s" % [seen])

	# The settlement resets the meter; the next climb back through the SAME rungs stays quiet --
	# the player learned them, and a cycle re-teaching them every few waves is nagging.
	ts.set_corruption(ts.get_rogue_entity_threshold())
	ts.start_wave(7, _rng(9), 30.0, {})
	assert(ts.corruption == 0, "Setup: the account must have settled")
	ts.set_corruption(75)
	ts.start_wave(8, _rng(10), 30.0, {})
	assert(
		seen.size() == 1,
		"A later cycle re-entering a rung the run already announced must stay quiet, got %s" % [seen]
	)


# --- Test 8: the settlement writes the ROGUES' level down (the ratchet belongs to the cycle) ---

func test_08_a_settlement_writes_the_rogue_level_down() -> void:
	var ts: TowerSystem = _make_system()
	assert(
		is_zero_approx(ts.balance.rogue_entity_level_settle_kept_ratio),
		"Default must be a full write-off: the settlement owns the Rogues' compounding"
	)

	# A long cycle that has cleared several packs banks a punishing level.
	ts.leveling.record_rogue_entity_kill(12)
	assert(ts.leveling.get_rogue_entity_level() == 12, "Setup: the cycle's level must be banked")

	# The pack that cycle EARNED must still spawn at the full banked level: a settlement can never
	# shrink the reckoning the player is already facing.
	ts.set_corruption(ts.get_rogue_entity_threshold())
	var info: Dictionary = ts.start_wave(20, _rng(11), 30.0, {})
	var rogues: Array = info.get("rogue_entities", []) as Array
	assert(not rogues.is_empty(), "Setup: the ceiling must have called a pack")
	for r_var: Variant in rogues:
		var rogue: CombatUnit = r_var as CombatUnit
		assert(
			rogue.spawn_level == 12,
			"The collected pack must spawn at the banked level, got %d" % rogue.spawn_level
		)

	# ...and THEN the account settles, so surviving a pack is not what arms the next one.
	assert(
		ts.leveling.get_rogue_entity_level() == 0,
		"The meter settlement must write the Rogue level down, got %d"
		% ts.leveling.get_rogue_entity_level()
	)
	assert(
		ts.leveling.rogue_entity_kills_total == 12,
		"The run TOTAL must survive the write-off (telemetry reads it), got %d"
		% ts.leveling.rogue_entity_kills_total
	)
	assert(
		ts.get_next_reckoning_rogue_count() == ts.compute_rogue_entity_spawn_count(0),
		"The next pack must be sized from the settled level, not the kills already banked"
	)

	# The old un-resettable ratchet is one value away, so the change is revertible without code.
	var bal: TowerBalanceData = (ts.balance as TowerBalanceData).duplicate(true)
	bal.rogue_entity_level_settle_kept_ratio = 1.0
	ts.balance = bal
	ts.leveling.record_rogue_entity_kill(3)
	ts.set_corruption(ts.get_rogue_entity_threshold())
	ts.start_wave(21, _rng(12), 30.0, {})
	assert(
		ts.leveling.get_rogue_entity_level() == 3,
		"Kept ratio 1.0 must preserve the legacy never-written-off level, got %d"
		% ts.leveling.get_rogue_entity_level()
	)


# --- Test 9: THE LEDGER writes nothing down (it settles nothing at all) ------------------------

func test_09_the_ledger_does_not_write_the_rogue_level_down() -> void:
	var ts: TowerSystem = _make_system()
	ts.leveling.record_rogue_entity_kill(5)

	ts.set_corruption(0)
	var info: Dictionary = ts.start_wave(ts.balance.late_reckoning_start_wave, _rng(13), 30.0, {})
	assert(String(info["reckoning_kind"]) == "ledger", "Setup: the Ledger must have fired")
	assert(
		ts.leveling.get_rogue_entity_level() == 5,
		"The Ledger settles nothing -- it must NOT write the Rogue level down, got %d"
		% ts.leveling.get_rogue_entity_level()
	)


# --- Test 10: the ACCRUED clock is the call -- spending cannot dodge it, only Penance pays it ---

func test_10_the_accrued_clock_is_the_call() -> void:
	var ts: TowerSystem = _make_system()
	var line: int = ts.get_rogue_entity_threshold()

	ts.set_corruption(0)
	ts.add_corruption(line - 5)
	assert(ts.get_settlement_accrued() == line - 5, "Feeding must accrue exactly what LANDED")
	assert(not ts.is_settlement_called(), "Setup: the clock is five short of the line")

	# The dodge: spend the standing meter down. The clock does not move -- that is the whole point.
	var meter_before: int = ts.corruption
	assert(ts.draw_rites(1), "Setup: the draw must succeed")
	assert(ts.corruption < meter_before, "The draw must lower the standing meter")
	assert(ts.get_settlement_accrued() == line - 5, "The clock must be unchanged by spending")

	# Feeding the line from here CALLS on the accrual, even though the standing meter is short.
	ts.add_corruption(5)
	assert(
		ts.is_settlement_called(),
		"The call must follow the accrued clock (standing %d, threshold %d)"
			% [ts.corruption, line]
	)

	# The collection resets the clock WITH the meter: the next cycle starts from zero.
	ts.start_wave(12, _rng(15), 30.0, {})
	assert(ts.get_settlement_accrued() == 0, "The settlement must reset the accrued clock")
	assert(not ts.is_settlement_called(), "The call must clear once collected")
	assert(ts.corruption == 0, "The settlement must still reset the standing meter")
