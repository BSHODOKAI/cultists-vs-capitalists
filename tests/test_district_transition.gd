## District TRANSITION guard: the pieces hold together on a REAL run.
##
## The per-system guards prove each half (the field is sized right, the bias crosses sooner, the director
## leans the right way, every district has its own score). This one drives an actual `GameState` run — the
## same growth path POST_BOSS uses — and checks the transition END TO END: the run crosses, the front
## moves, the signal fires, the director's claim follows the new ground, the composition reports two
## places, and the district that was entered has its own ambience to hand to `SoundManager`.
extends Node

const _GameState = preload("res://scripts/core/game_state.gd")
const _MapBalance = preload("res://scripts/world/map_balance_data.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _AudioBalance = preload("res://scripts/audio/audio_balance_data.gd")

const RUN_SEED: int = 4242
const GROWTHS: int = 3


func _get_gs() -> Node:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


## A fresh run opens INSIDE the core district, and growth moves it into another place.
##
## Note what is asserted: that the run CROSSES (the sequence of announced districts leaves the core), not
## that the FINAL front is outside it. Measured on this seed the road grows out into the Cooling Basin and
## then curls back into the city — the core is a fat region (the opening path plus a 2-hex margin), so a
## later extension can legitimately re-enter it. The mix follows the ground, wherever it goes, and the
## transition that matters is the one the player watches happen.
func test_01_a_run_crosses_and_the_front_reports_where_it_went() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	var dm: DistrictMap = gs.get("district_map") as DistrictMap
	assert(dm != null, "a started run must build a district field")

	var start_district: String = String(gs.call("get_front_district_id"))
	assert(start_district == dm.core_biome_id,
		"a run must OPEN in the core district (got '%s')" % start_district)

	var seen: Array[String] = []
	gs.connect("front_district_changed", func(district_id: String, _biome: BiomeData) -> void:
		seen.append(district_id))

	# The wave matters: growth happens at POST_BOSS (waves 10, 15, 20...) and the extension search is
	# scaled by `current_wave`, so forcing a growth at wave 0 would test a route the game never takes.
	for i in range(GROWTHS):
		gs.set("current_wave", 10 + i * 5)
		gs.call("debug_force_growth")

	var left_core: bool = false
	for id: String in seen:
		if id != start_district:
			left_core = true
		assert(dm.catalog.has(id),
			"an announced district must exist in the run's own catalogue (got '%s')" % id)
	assert(left_core,
		"%d growths at the real POST_BOSS cadence must take the run out of its opening district (announced: %s)"
			% [GROWTHS, str(seen)])
	assert(seen[seen.size() - 1] == String(gs.call("get_front_district_id")),
		"the LAST announced district must be the one the run is actually in ('%s' vs '%s')"
			% [seen[seen.size() - 1], String(gs.call("get_front_district_id"))])


## The sound and the ground must agree: every district the run entered has an ambience playlist of its
## own, so `SoundManager` has something to crossfade TO rather than falling back to the city's bed.
func test_02_every_district_the_run_entered_has_a_score_to_crossfade_to() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	var entered: Array[String] = []
	gs.connect("front_district_changed", func(district_id: String, _biome: BiomeData) -> void:
		if not entered.has(district_id):
			entered.append(district_id))
	for i in range(GROWTHS):
		gs.set("current_wave", 10 + i * 5)
		gs.call("debug_force_growth")

	var bal: AudioBalanceData = load(_AudioBalance.DEFAULT_RESOURCE_PATH) as AudioBalanceData
	assert(bal != null, "the shipped audio balance must load")
	var city: Array = bal.get_environment_playlist_for_biome(_BiomeLibrary.DEFAULT_BIOME_ID)
	var scored_elsewhere: int = 0
	for district_id: String in entered:
		var playlist: Array = bal.get_environment_playlist_for_biome(district_id)
		assert(playlist.size() >= 3,
			"the district the run entered ('%s') must have its own movement set (got %d)" % [district_id, playlist.size()])
		if district_id != _BiomeLibrary.DEFAULT_BIOME_ID:
			scored_elsewhere += 1
			for entry: Variant in playlist:
				assert(not city.has(entry),
					"district '%s' shares the movement '%s' with the city — the seam would be silent"
						% [district_id, String(entry)])
	assert(scored_elsewhere >= 1,
		"the sampled run must have entered a district other than the city, or there is no transition to score (entered: %s)"
			% str(entered))


## The district claim the director rolls under must follow the ground the run actually took, and be
## reported by the composition.
func test_03_the_ground_the_run_took_is_what_the_director_and_the_report_name() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", RUN_SEED)
	for i in range(GROWTHS):
		gs.set("current_wave", 10 + i * 5)
		gs.call("debug_force_growth")
	var dm: DistrictMap = gs.get("district_map") as DistrictMap
	var dir: WaveDirector = gs.get("director") as WaveDirector
	assert(dir != null, "the run must have a director")
	var front: String = String(gs.call("get_front_district_id"))
	assert(dir.lane_operator(0) == dm.operator_for(front),
		"the director must weight its roll by the OPERATOR of the ground the run is standing on ('%s' vs '%s')"
			% [dir.lane_operator(0), dm.operator_for(front)])

	var composition: Dictionary = gs.call("get_district_composition") as Dictionary
	assert(composition.size() >= 2,
		"a grown run's mapped ground must hold more than one district (%s)" % str(composition))
	assert(composition.has(front),
		"the district the front stands in must appear in the run's own composition report (%s)" % str(composition))
	var total: int = 0
	for id: String in composition.keys():
		total += int(composition[id])
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	assert(total == reveal.revealed_count(),
		"the composition must account for every mapped hex (%d counted vs %d mapped)"
			% [total, reveal.revealed_count()])


## A replay must land in the same place: the district field, the front and the composition are all pure
## functions of the seed and the committed road — including the OSCILLATION, which is part of the route.
func test_04_two_runs_of_the_same_seed_cross_into_the_same_districts() -> void:
	var a: Dictionary = _run_profile(_get_gs())
	var b: Dictionary = _run_profile(_get_gs())
	assert(a["sequence"] == b["sequence"],
		"identical seeds must announce the same district sequence (%s vs %s)"
			% [str(a["sequence"]), str(b["sequence"])])
	assert(String(a["front"]) == String(b["front"]),
		"identical seeds must END the same growths in the same district ('%s' vs '%s')"
			% [String(a["front"]), String(b["front"])])
	assert(a["composition"] == b["composition"],
		"identical seeds must map the same ground (%s vs %s)" % [str(a["composition"]), str(b["composition"])])
	var left_core: bool = false
	for id: String in (a["sequence"] as Array):
		if id != String(a["start"]):
			left_core = true
	assert(left_core, "the sampled run must actually cross a seam, or this test proves nothing")


func _run_profile(gs: Node) -> Dictionary:
	gs.call("start_new_run", RUN_SEED)
	var start: String = String(gs.call("get_front_district_id"))
	var sequence: Array[String] = []
	# Connected AFTER the run starts, so the sequence holds the GROWTH-driven changes only (the opening
	# announcement is part of run setup), and DISCONNECTED before returning: a lambda left connected would
	# keep appending to this run's array while the next one runs, which is how a determinism guard turns
	# into a liar.
	var handler: Callable = func(district_id: String, _biome: BiomeData) -> void:
		sequence.append(district_id)
	gs.connect("front_district_changed", handler)
	for i in range(GROWTHS):
		gs.set("current_wave", 10 + i * 5)
		gs.call("debug_force_growth")
	gs.disconnect("front_district_changed", handler)
	return {
		"start": start,
		"sequence": sequence,
		"front": String(gs.call("get_front_district_id")),
		"composition": gs.call("get_district_composition"),
	}
