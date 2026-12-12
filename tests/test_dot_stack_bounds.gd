## Guard suite for the BOUND on plague_incense's death-spread (rust_censer's REVEALED T4 ... T3).
##
## Why this exists: the spread used to duplicate EVERY plague stack from a corpse onto EVERY ground
## neighbour within 1 hex. Each copied stack carried its full remaining duration, so a dense scrum
## multiplied stacks exponentially -- every death seeded its neighbours, they died in turn, and the
## population of stack Dictionaries could reach millions. A live run paid for it at wave 54: one
## 22 s simulation tick and ~2 GB of static memory (run_diagnostics.log), reproduced headless from
## the recorded command log (ROADMAP §14). The rules now match the direct application path: ONE
## stack per distinct source tower spreads, and a neighbour never exceeds the source's own
## per-target cap -- at the cap the shortest-remaining stack is refreshed instead.
##
## Covers:
##   1. A corpse's stacks spread as ONE per source tower, not one per stack.
##   2. Chained deaths in a cluster stay bounded (no per-unit stack growth past the cap).
##   3. The plague still SPREADS and still TICKS damage -- the bound must not neuter it.
##   4. At the cap, a spread refreshes the shortest-remaining stack rather than growing the list.
##   5. Stacks from distinct sources each spread at most once (multi-censer corpses).
extends Node

const _C = preload("res://scripts/path/path_constants.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")


static func _make_test_system() -> TowerSystem:
	var grid := _HexGrid.new(42, _C.CHUNK_RADIUS, 0.0) # 0% blocked terrain for clean test layouts
	var path: Array[Vector2i] = []
	for i in range(12):
		path.append(Vector2i(i, 0))
	var sys := _TowerSystem.new(grid, path)
	sys.offerings = 5000
	sys.scrap = 5000
	return sys


## A plague-spread DoT stack exactly as _step_rust_censer_tower builds one (with the carry of
## max_stacks the spread honours).
static func _plague_stack(tower_id: int, remaining: float = 4.0, dps: float = 6.0) -> Dictionary:
	return {
		"dps": dps,
		"remaining": remaining,
		"tower_id": tower_id,
		"tower_type": "rust_censer",
		"damage_tag": _C.DamageTag.CORROSIVE,
		"plague_spread": true,
		"max_stacks": 3,
	}


## Spawns a cluster of ground units standing shoulder to shoulder on ONE path hex (hex distance 1
## from the death hex at path_position 0.5), the dense-scrum geometry the spread runs in.
static func _spawn_cluster(sys: TowerSystem, count: int, stacks_per_unit: int, source_id: int) -> Array[CombatUnit]:
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var out: Array[CombatUnit] = []
	for i in range(count):
		var u: CombatUnit = sys.spawn_unit(100000.0, tags, 1.0, 1.5)
		for s in range(stacks_per_unit):
			u.dot_stacks.append(_plague_stack(source_id, 4.0 - 0.25 * float(s)))
		out.append(u)
	return out


# --- Test 1: a corpse spreads ONE stack per source, not one per stack --------------------------

func test_01_spread_is_one_stack_per_source() -> void:
	var sys := _make_test_system()
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var victim: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 0.5)
	for s in range(3):
		victim.dot_stacks.append(_plague_stack(7, 4.0 - 0.5 * float(s)))
	var neighbours: Array[CombatUnit] = _spawn_cluster(sys, 5, 0, 7)

	victim.hp = 0.0
	sys.call("_handle_unit_death", victim, null, false)

	for nb: CombatUnit in neighbours:
		assert(
			nb.dot_stacks.size() == 1,
			"A neighbour must catch ONE stack per source (got %d), not a copy per corpse stack" % nb.dot_stacks.size()
		)


# --- Test 2: chained deaths in a scrum stay bounded -------------------------------------------

func test_02_chained_deaths_stay_bounded() -> void:
	var sys := _make_test_system()
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var start_ms: int = Time.get_ticks_msec()

	# 40 generations of deaths in one tight cluster: each fresh casualty arrives carrying the
	# plague stacks it "caught", dies, and spreads again -- the runaway loop, now bounded.
	for gen in range(40):
		var victim: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 0.5)
		for s in range(3):
			victim.dot_stacks.append(_plague_stack(7, 4.0 - 0.25 * float(s)))
		if gen > 0:
			var donor: CombatUnit = sys.units[gen - 1] as CombatUnit
			for d: Dictionary in donor.dot_stacks:
				victim.dot_stacks.append(d.duplicate())
		victim.hp = 0.0
		sys.call("_handle_unit_death", victim, null, false)

	var max_stacks: int = 0
	for u: CombatUnit in sys.units:
		if u.is_alive():
			max_stacks = maxi(max_stacks, u.dot_stacks.size())
	assert(max_stacks <= 3, "No unit may carry more than the source cap (3) -- got %d" % max_stacks)
	var elapsed: int = Time.get_ticks_msec() - start_ms
	assert(elapsed < 4000, "40 clustered deaths must stay cheap (took %d ms)" % elapsed)


# --- Test 3: the plague still spreads and still ticks ------------------------------------------

func test_03_plague_still_spreads_and_ticks() -> void:
	var sys := _make_test_system()
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var victim: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 0.5)
	victim.dot_stacks.append(_plague_stack(11, 4.0, 60.0))
	var neighbour: CombatUnit = sys.spawn_unit(100000.0, tags, 1.0, 1.5)

	victim.hp = 0.0
	sys.call("_handle_unit_death", victim, null, false)
	assert(neighbour.dot_stacks.size() == 1, "The plague must still spread to a neighbour")
	assert(
		float(neighbour.dot_stacks[0]["remaining"]) > 0.0,
		"A spread stack must carry its remaining duration"
	)

	var hp_before: float = neighbour.hp
	for i in range(30):
		sys.step(1.0 / 30.0, RandomNumberGenerator.new())
	assert(
		neighbour.hp < hp_before,
		"A spread plague stack must still deal damage over time (%f -> %f)" % [hp_before, neighbour.hp]
	)


# --- Test 4: at the cap, spread refreshes rather than grows ------------------------------------

func test_04_at_cap_spread_refreshes_shortest() -> void:
	var sys := _make_test_system()
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var victim: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 0.5)
	victim.dot_stacks.append(_plague_stack(3, 4.0, 10.0))
	var neighbour: CombatUnit = sys.spawn_unit(100000.0, tags, 1.0, 1.5)
	# Saturated at the cap, with one nearly-expired stack the spread should replace.
	neighbour.dot_stacks.append(_plague_stack(3, 0.05, 10.0))
	neighbour.dot_stacks.append(_plague_stack(3, 3.0, 10.0))
	neighbour.dot_stacks.append(_plague_stack(3, 3.0, 10.0))

	victim.hp = 0.0
	sys.call("_handle_unit_death", victim, null, false)
	assert(neighbour.dot_stacks.size() == 3, "A saturated neighbour must not grow past the cap")
	var min_remaining: float = 99.0
	for d: Dictionary in neighbour.dot_stacks:
		min_remaining = minf(min_remaining, float(d["remaining"]))
	assert(min_remaining > 0.5, "The spread must refresh the shortest-remaining stack (got %f)" % min_remaining)


# --- Test 5: distinct sources each spread at most once -----------------------------------------

func test_05_distinct_sources_dedupe_independently() -> void:
	var sys := _make_test_system()
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var victim: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 0.5)
	for s in range(3):
		victim.dot_stacks.append(_plague_stack(21, 4.0 - 0.5 * float(s)))
	for s in range(2):
		victim.dot_stacks.append(_plague_stack(22, 4.0 - 0.5 * float(s)))
	var neighbour: CombatUnit = sys.spawn_unit(100000.0, tags, 1.0, 1.5)

	victim.hp = 0.0
	sys.call("_handle_unit_death", victim, null, false)
	assert(
		neighbour.dot_stacks.size() == 2,
		"Two source towers must spread two stacks (got %d), one each -- not one per stack" % neighbour.dot_stacks.size()
	)


# --- Test 6: the tuning valve raises the bound on purpose --------------------------------------

func test_06_spread_cap_knob_raises_the_bound() -> void:
	var sys := _make_test_system()
	sys.balance.plague_spread_cap_per_unit = 6
	var tags: Array[int] = [_C.UnitTag.GROUND]
	var keeper: CombatUnit = sys.spawn_unit(1000000.0, tags, 1.0, 1.5)

	for gen in range(12):
		var victim: CombatUnit = sys.spawn_unit(100.0, tags, 1.0, 0.5)
		victim.dot_stacks.append(_plague_stack(31, 4.0))
		victim.hp = 0.0
		sys.call("_handle_unit_death", victim, null, false)
		var expected: int = mini(gen + 1, 6)
		assert(
			keeper.dot_stacks.size() == expected,
			"With the cap raised to 6, death %d must leave the keeper at %d stacks (got %d)" % [
				gen, expected, keeper.dot_stacks.size()
			]
		)
	assert(
		keeper.dot_stacks.size() == 6,
		"The raised cap must hold: the keeper saturates at 6, not more (got %d)" % keeper.dot_stacks.size()
	)
