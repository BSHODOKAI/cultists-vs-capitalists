## District affinity guard (A/B) — the director's faction rolls lean toward the ground they fight over.
##
## Phase 5 of the multi-biome groundwork. The claim is a PREFERENCE, and this file is what keeps it one:
## every eligible faction must stay reachable, the no-consecutive-repeats guarantee must survive, mixed
## intervals must stay mixed, and turning the affinity off must reproduce the schedule this game shipped
## before districts existed, byte for byte.
##
## The rolls are driven through the real `WaveDirector` (`get_faction_for_interval` /
## `get_fork_faction_for_wave`), never through a re-implementation, so a passing test says something
## about the game rather than about the test.
extends Node

const _WaveDirector = preload("res://scripts/director/wave_director.gd")
const _UnitData = preload("res://scripts/units/unit_data.gd")

const SEEDS: Array[int] = [1337, 4242, 7, 48, 117, 12345]
## Intervals to schedule per run: 24 intervals = 120 waves, well past the Coalition interval at 5.
const INTERVALS: int = 24
## Intervals sampled when measuring a SHARE (the fork A/B). Long enough that a few points of noise cannot
## flip the comparison: at 24 samples one unlucky lane-1 pick moved the share 8 points.
const INTERVALS_FOR_SHARES: int = 120

const OPERATOR: String = _UnitData.FACTION_SKYLINE_LOGISTICS
const SECONDARY: String = _UnitData.FACTION_IRON_BOARD


func _director(seed_val: int, operator: String, secondary: String, enabled: bool = true) -> WaveDirector:
	var d: WaveDirector = _WaveDirector.new(seed_val)
	d.district_affinity_enabled = enabled
	if not operator.is_empty():
		d.set_lane_district_claims({0: {"operator": operator, "secondary": secondary}})
	return d


func _schedule(d: WaveDirector) -> Array[String]:
	var out: Array[String] = []
	for i in range(1, INTERVALS + 1):
		out.append(d.get_faction_for_interval(i))
	return out


## The job: the operator's faction shows up on its own ground far more often than a uniform roll would
## give it — while every other faction still appears.
func test_01_the_operator_leads_on_its_own_ground_without_owning_it() -> void:
	var op_count: int = 0
	var total_regular: int = 0
	var seen: Dictionary = {}
	for seed_val: int in SEEDS:
		var sched: Array[String] = _schedule(_director(seed_val, OPERATOR, SECONDARY))
		for fac: String in sched:
			if fac == _UnitData.FACTION_COALITION:
				continue
			total_regular += 1
			seen[fac] = true
			if fac == OPERATOR:
				op_count += 1
	# A uniform roll over 4 regular factions would expect 25% of them to be the operator; the weights
	# are 3/2/1/1, i.e. 3/7 = 43%.
	var share: float = float(op_count) / float(maxi(1, total_regular))
	assert(share > 0.33,
		"the operator's share of its own ground must clearly beat a uniform roll (got %.1f%% of %d intervals)"
			% [share * 100.0, total_regular])
	assert(share < 0.75,
		"the operator must not OWN the ground: it is a preference, not a lock (got %.1f%%)" % (share * 100.0))
	for fac: String in _UnitData.VALID_REGULAR_FACTIONS:
		assert(seen.has(fac),
			"every regular faction must still be reachable on claimed ground — '%s' never appeared" % fac)


## The guarantee the schedule already made must survive weighting: no consecutive repeats, and mixed
## intervals stay Coalition.
func test_02_weighting_changes_the_odds_not_the_rules() -> void:
	for seed_val: int in SEEDS:
		var d: WaveDirector = _director(seed_val, OPERATOR, SECONDARY)
		var sched: Array[String] = _schedule(d)
		var last_regular: String = ""
		for i in range(sched.size()):
			var fac: String = sched[i]
			var interval_idx: int = i + 1
			if d.is_mixed_interval(interval_idx):
				assert(fac == _UnitData.FACTION_COALITION,
					"seed %d: interval %d is a MIXED interval and must be Coalition (got '%s')"
						% [seed_val, interval_idx, fac])
				continue
			assert(fac != _UnitData.FACTION_COALITION,
				"seed %d: regular interval %d must not be Coalition" % [seed_val, interval_idx])
			assert(fac != last_regular,
				"seed %d: interval %d repeats '%s' — no consecutive repeats may ever occur"
					% [seed_val, interval_idx, fac])
			last_regular = fac


## Affinity OFF must reproduce the pre-district schedule exactly, so a replay recorded before districts
## existed, and every baseline taken with it, still reproduces.
func test_03_without_a_claim_the_schedule_is_the_shipped_one() -> void:
	for seed_val: int in SEEDS:
		var bare: Array[String] = _schedule(_director(seed_val, "", ""))
		var off: Array[String] = _schedule(_director(seed_val, OPERATOR, SECONDARY, false))
		assert(bare == off,
			"seed %d: a run with no claim must schedule exactly as a run with the affinity switched off" % seed_val)
	# And a claim that names no fieldable faction must be ignored, not obeyed.
	var bogus: Array[String] = _schedule(_director(SEEDS[0], "not_a_faction", ""))
	var plain: Array[String] = _schedule(_director(SEEDS[0], "", ""))
	assert(bogus == plain, "a claim naming an unknown faction must be ignored")


## A fork lane carries its OWN claim: a fork through the Belt must lean Belt even while the main lane is
## in the Basin, and a fork must never take the main lane's faction.
##
## Asserted as an A/B share over many intervals, not as one pick and not against a number worked out on
## paper. A fork's faction is one deterministic draw per (interval, lane), so any single interval may
## legitimately go elsewhere — that is what makes it a preference. And the share cannot be predicted
## analytically either: lane 2 excludes whatever lane 1 rolled, so which factions are even ELIGIBLE
## varies interval to interval. Comparing the same seeds with the affinity on and off measures the
## effect the change actually has, confounders included.
func test_04_fork_lanes_keep_their_own_claim() -> void:
	var on: Dictionary = _fork_shares(true)
	var off: Dictionary = _fork_shares(false)
	assert(int(on["lane1_op"]) > int(on["lane1_uniform"]),
		"the Belt fork must take Iron Board more often than an even draw would give it (got %d, even draw %.1f, over %d intervals)"
			% [int(on["lane1_op"]), float(on["lane1_uniform"]), int(on["samples"])])
	assert(int(on["lane2_op"]) > int(on["lane2_uniform"]),
		"the Syndicate fork must take the Syndicate more often than an even draw would give it (got %d, even draw %.1f, over %d intervals)"
			% [int(on["lane2_op"]), float(on["lane2_uniform"]), int(on["samples"])])
	assert(float(on["lane1_op"]) > float(off["lane1_op"]),
		"the Belt fork must take Iron Board MORE often with the claim than without (%d vs %d)"
			% [int(on["lane1_op"]), int(off["lane1_op"])])
	assert(float(on["lane2_op"]) > float(off["lane2_op"]),
		"the Syndicate fork must take the Syndicate MORE often with the claim than without (%d vs %d)"
			% [int(on["lane2_op"]), int(off["lane2_op"])])
	assert(on["took_main"] == 0,
		"a fork lane must never take the main lane's faction (%d did)" % int(on["took_main"]))
	assert(on["same_pair"] == 0,
		"the two fork lanes must never field the same faction (%d did)" % int(on["same_pair"]))

	# Determinism: the same (interval, lane) asked twice is the same answer.
	var d: WaveDirector = _claim_director(true)
	var main_one: String = d.get_faction_for_wave(60)
	assert(d.get_fork_faction_for_wave(60, 1, main_one) == d.get_fork_faction_for_wave(60, 1, main_one),
		"a fork's faction must be deterministic for a given interval and lane")
	assert(d.get_fork_faction_for_wave(60, 0, main_one) == main_one,
		"lane 0 must always be the main faction")


## The two forks' operator counts, next to the count an EVEN draw over the same candidate pools would
## have produced. The comparison is per interval, against that interval's own pool size, because the
## pools vary: lane 1 rolls over the three factions the main lane is not, and lane 2 over whatever is
## left after lane 1's pick. A single flat threshold cannot express that — the earlier version of this
## test used one and failed on a share that was in fact well above even odds.
func _fork_shares(affinity_on: bool) -> Dictionary:
	var d: WaveDirector = _claim_director(affinity_on)
	var samples: int = 0
	var lane1_op: int = 0
	var lane2_op: int = 0
	var lane1_uniform: float = 0.0
	var lane2_uniform: float = 0.0
	var took_main: int = 0
	var same_pair: int = 0
	for interval_idx in range(1, INTERVALS_FOR_SHARES + 1):
		var wave: int = (interval_idx - 1) * 5 + 60
		var main_fac: String = d.get_faction_for_wave(wave)
		var lane1: String = d.get_fork_faction_for_wave(wave, 1, main_fac)
		var lane2: String = d.get_fork_faction_for_wave(wave, 2, main_fac)
		samples += 1
		if lane1 == main_fac or lane2 == main_fac:
			took_main += 1
		if lane1 == lane2:
			same_pair += 1
		if lane1 == _UnitData.FACTION_IRON_BOARD:
			lane1_op += 1
		if lane2 == _UnitData.FACTION_SWARM_SYNDICATE:
			lane2_op += 1
		# The even-draw expectation for this interval, over the same pools the director rolls on.
		var lane1_pool: Array[String] = _fork_pool(main_fac, "")
		if lane1_pool.has(_UnitData.FACTION_IRON_BOARD):
			lane1_uniform += 1.0 / float(lane1_pool.size())
		var lane2_pool: Array[String] = _fork_pool(main_fac, lane1)
		if lane2_pool.has(_UnitData.FACTION_SWARM_SYNDICATE):
			lane2_uniform += 1.0 / float(lane2_pool.size())
	return {
		"samples": samples,
		"lane1_op": lane1_op,
		"lane2_op": lane2_op,
		"lane1_uniform": lane1_uniform,
		"lane2_uniform": lane2_uniform,
		"took_main": took_main,
		"same_pair": same_pair,
	}


## The factions a fork lane may field, mirroring the director's exclusions: never the main lane's
## faction, and lane 2 never lane 1's either.
func _fork_pool(main_fac: String, lane_1_fac: String) -> Array[String]:
	var out: Array[String] = []
	for fac: String in _UnitData.VALID_REGULAR_FACTIONS:
		if fac == main_fac:
			continue
		if not lane_1_fac.is_empty() and fac == lane_1_fac:
			continue
		out.append(fac)
	return out


## A director whose three lanes each claim their own ground: Basin / Belt / Syndicate ground.
func _claim_director(affinity_on: bool) -> WaveDirector:
	var d: WaveDirector = _WaveDirector.new(4242)
	d.district_affinity_enabled = affinity_on
	d.set_lane_district_claims({
		0: {"operator": _UnitData.FACTION_SKYLINE_LOGISTICS, "secondary": ""},
		1: {"operator": _UnitData.FACTION_IRON_BOARD, "secondary": ""},
		2: {"operator": _UnitData.FACTION_SWARM_SYNDICATE, "secondary": ""},
	})
	return d


## The claim reaches the ROSTERS the player actually fights, the hard constraints still hold, and the
## opening waves are untouched because the city claims nothing.
##
## That last part is structural rather than tuned: `urban_center` names no operator (see its `.tres`), so
## a run that has not left the city rolls its factions exactly as it always did, and the earliest a claim
## can bite is the first interval rolled after the first growth commit.
##
## Sampled over 400 waves (80 intervals, 64 of them regular) on purpose: over 40 waves there are only 7
## regular intervals, and both directors landed on 3 of them — a sample too small to tell a preference
## from a coincidence, which is exactly what the first version of this test ran into.
func test_06_the_claim_reaches_the_rosters_and_leaves_the_opening_alone() -> void:
	var claimed: WaveDirector = _director(4242, OPERATOR, SECONDARY)
	var plain: WaveDirector = _director(4242, "", "")
	var claimed_op_waves: int = 0
	var plain_op_waves: int = 0
	var boss_waves: int = 0
	var capped_waves: int = 0
	for w: int in range(1, 401):
		var r_claimed: WaveRoster = claimed.generate_wave(w)
		var r_plain: WaveRoster = plain.generate_wave(w)
		assert(r_claimed != null and r_plain != null, "wave %d must generate a roster" % w)
		if r_claimed.is_boss_wave:
			boss_waves += 1
		# Hard constraints, on a CLAIMED director: the affinity must not open a hole in the roster rules.
		assert(r_claimed.total_cost <= r_claimed.budget + 0.01,
			"wave %d: a claimed roster overspent its budget (%.2f of %.2f)"
				% [w, r_claimed.total_cost, r_claimed.budget])
		assert(r_claimed.get_total_regular_unit_count() > 0, "wave %d: a claimed roster must field units" % w)
		if r_claimed.get_total_regular_unit_count() >= claimed.balance.max_units_per_wave:
			capped_waves += 1
		var fac: String = r_claimed.active_faction
		assert(fac == _UnitData.FACTION_COALITION or _UnitData.VALID_REGULAR_FACTIONS.has(fac),
			"wave %d: a claimed roster must be fought by a real faction (got '%s')" % [w, fac])
		if fac == OPERATOR:
			claimed_op_waves += 1
		if r_plain.active_faction == OPERATOR:
			plain_op_waves += 1
	assert(claimed_op_waves > int(float(plain_op_waves) * 1.3),
		"the claim must clearly reach the ROSTER: the operator fought %d of 400 claimed waves vs %d unclaimed"
			% [claimed_op_waves, plain_op_waves])
	assert(boss_waves >= 70, "the sample must include boss waves (got %d)" % boss_waves)
	assert(capped_waves > 50, "the sample must reach the unit cap (got %d waves)" % capped_waves)

	# The opening waves are identical: no claim has been earned yet.
	var opening_claimed: WaveDirector = _director(4242, OPERATOR, SECONDARY)
	var opening_plain: WaveDirector = _director(4242, "", "")
	for w: int in range(1, 6):
		assert(opening_claimed.get_faction_for_wave(w) == opening_plain.get_faction_for_wave(w),
			"wave %d sits inside the opening interval, which the city claims are NOT allowed to change" % w)
	assert(plain_op_waves > 0, "sanity: the operator can still appear without a claim (%d waves)" % plain_op_waves)


## Same seed + same claims = same schedule, and the affinity log records what each interval was rolled
## under (the record telemetry reads).
func test_05_the_schedule_is_deterministic_and_recorded() -> void:
	var a: Array[String] = _schedule(_director(4242, OPERATOR, SECONDARY))
	var b: Array[String] = _schedule(_director(4242, OPERATOR, SECONDARY))
	assert(a == b, "identical seeds and claims must produce identical schedules")
	var d: WaveDirector = _director(4242, OPERATOR, SECONDARY)
	d.get_faction_for_interval(INTERVALS)
	assert(d.faction_affinity_log.size() >= INTERVALS - (INTERVALS / 5),
		"every regular interval must leave an affinity record (%d entries for %d intervals)"
			% [d.faction_affinity_log.size(), INTERVALS])
	var entry: Dictionary = d.faction_affinity_log[0]
	assert(String(entry["operator"]) == OPERATOR and String(entry["secondary"]) == SECONDARY,
		"the record must name the claim the interval was rolled under, got %s" % str(entry))
	assert((a as Array).has(String(entry["chosen"])),
		"the record's chosen faction must be the one actually scheduled")
