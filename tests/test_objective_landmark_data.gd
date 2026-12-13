## Objective landmark naming guard: a site is a PLACE, not a mechanic.
##
## The district field gave a site hex a location; the landmark layer gave it a model. This suite holds
## the third leg -- the site's NAME -- and the two rules that make the name worth having:
##
##   * The name comes from the SITE HEX's own district, so the Cooling Basin's reservoir is the Spent
##     Coolant Well and the same mechanic in the city stays the Corruption Reservoir. One mechanic, five
##     places; the player learns the mechanic once and the place every time.
##   * A district with no record authored is NOT an error and NOT a nameless site: the instance keeps the
##     generic kind name. The pair-coverage test is what makes a missing record visible, by demanding one
##     for every (kind, district) pair the run can actually settle -- so shipping a new district fails
##     here until its three places are written, instead of shipping anonymous ground.
##
## Stamping happens at PLACEMENT and is stored on the instance, so a later data edit cannot retroactively
## rename a place the player has already been told about.
extends Node

const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _C = preload("res://scripts/path/path_constants.gd")
const _ObjectiveData = preload("res://scripts/objectives/objective_data.gd")
const _ObjectiveInstance = preload("res://scripts/objectives/objective_instance.gd")
const _ObjectiveLibrary = preload("res://scripts/objectives/objective_library.gd")
const _ObjectiveSystem = preload("res://scripts/objectives/objective_system.gd")
const _ObjectiveLandmarkLibrary = preload("res://scripts/objectives/objective_landmark_library.gd")
const _TowerSystem = preload("res://scripts/towers/tower_system.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _TelegraphLayer = preload("res://scripts/ui/telegraph_layer.gd")


## The banner layer reads /root/GameState and needs it to exist before _ready.
func _get_game_state() -> Node:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/core/game_state.gd")
		gs = gs_script.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


# --- Helpers -----------------------------------------------------------------

## A committed stretch with a clean buildable neighbourhood, as GameState has by the time
## objectives settle (mirrors test_objectives.gd).
func _make_world(seed_val: int = 4242) -> Dictionary:
	var grid := _HexGrid.new(seed_val)
	var path: Array[Vector2i] = []
	for i in range(15):
		path.append(Vector2i(i, 0))
	grid.set_path_hexes(path)
	for i in range(9, 16):
		for off: Vector2i in _HexGrid.get_disk_2_offsets():
			grid.set_terrain_override(Vector2i(i, 0) + off, _C.Terrain.BUILDABLE)
	var ts := _TowerSystem.new(grid, path)
	var new_hexes: Array[Vector2i] = []
	for i in range(10, 15):
		new_hexes.append(Vector2i(i, 0))
	return {"grid": grid, "tower_system": ts, "new_hexes": new_hexes, "path": path}


func _make_objective_system(seed_val: int = 777) -> ObjectiveSystem:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	return _ObjectiveSystem.new(_ObjectiveLibrary.load_balance(), rng)


## Places one site through the real placement path with a fixed district, and returns it.
func _place_in_district(biome_id: String, seed_val: int = 777) -> ObjectiveInstance:
	var world: Dictionary = _make_world()
	var sys := _make_objective_system(seed_val)
	sys.set_biome_resolver(func(_hex: Vector2i) -> String: return biome_id)
	var catalog: Array[ObjectiveData] = _ObjectiveLibrary.load_all()
	sys.place_for_growth(world["new_hexes"], world["grid"], world["tower_system"], 10, catalog)
	assert(not sys.objectives.is_empty(), "the fixture must settle at least one site")
	return sys.objectives[0]


# --- Test 1: every (kind, district) pair the run can settle has exactly one record ---

func test_01_pair_coverage_is_exact() -> void:
	var kinds: Array[ObjectiveData] = _ObjectiveLibrary.load_all()
	var biomes: Array[BiomeData] = _BiomeLibrary.load_biomes()
	assert(not kinds.is_empty() and not biomes.is_empty(), "the catalog and the biome list must both load")

	var records: Array[ObjectiveLandmarkData] = _ObjectiveLandmarkLibrary.get_records()
	assert(
		records.size() == kinds.size() * biomes.size(),
		"expected exactly one landmark record per (kind, district) pair: %d kinds x %d districts = %d, found %d"
			% [kinds.size(), biomes.size(), kinds.size() * biomes.size(), records.size()]
	)

	for d: ObjectiveData in kinds:
		for b: BiomeData in biomes:
			var rec: ObjectiveLandmarkData = _ObjectiveLandmarkLibrary.find(d.id, b.id)
			assert(
				rec != null,
				"district '%s' has no landmark record for kind '%s' -- author data/objective_landmarks/%s__%s.tres"
					% [b.id, d.id, d.id, b.id]
			)
			assert(not rec.display_name.is_empty(), "%s@%s has no display_name" % [d.id, b.id])
			assert(not rec.description.is_empty(), "%s@%s has no description" % [d.id, b.id])
			assert(not rec.seizure_message.is_empty(), "%s@%s has no seizure_message" % [d.id, b.id])
			assert(not rec.landmark_id.is_empty(), "%s@%s has no landmark_id" % [d.id, b.id])


# --- Test 2: landmark ids name one art family each ---------------------------

func test_02_landmark_ids_are_unique_and_match_their_record() -> void:
	var seen: Dictionary = {}
	for rec: ObjectiveLandmarkData in _ObjectiveLandmarkLibrary.get_records():
		var id: String = rec.landmark_id
		assert(not seen.has(id), "landmark_id '%s' is used by two records; it names one art family" % id)
		seen[id] = true
		var key: String = ObjectiveLandmarkData.make_key(rec.kind_id, rec.biome_id)
		assert(
			_ObjectiveLandmarkLibrary.find(rec.kind_id, rec.biome_id) == rec,
			"record %s must be filed under its own (kind, district) key" % id
		)
		assert(not key.is_empty(), "record %s must resolve through make_key" % id)


# --- Test 3: placement stamps the site's own district name -------------------

func test_03_placement_stamps_the_district_name() -> void:
	var site: ObjectiveInstance = _place_in_district("cooling_basin")
	assert(
		site.get_display_name() != site.data.display_name,
		"a site in a district with a record must take that district's name, not the mechanic's"
	)
	assert(not site.landmark_id.is_empty(), "a stamped site must carry its art family id")
	assert(
		site.get_seizure_message() != site.data.capture_banner_text,
		"a stamped site must speak its district's seizure line"
	)
	# The name is the district's, chosen for THIS kind -- so it must match the record exactly.
	var rec: ObjectiveLandmarkData = _ObjectiveLandmarkLibrary.find(site.get_id(), "cooling_basin")
	assert(rec != null, "the fixture's district must have a record for the placed kind")
	assert(site.get_display_name() == rec.display_name, "the stamped name must be the record's name")
	assert(site.get_description() == rec.description, "the stamped place-line must be the record's")


# --- Test 4: one mechanic, different names per district -----------------------

func test_04_same_kind_reads_differently_per_district() -> void:
	var by_district: Dictionary = {}
	for biome_id: String in ["cooling_basin", "urban_center", "write_off_belt", "greenbelt"]:
		# Same catalog, same rng seed: the KIND is fixed by the seed, only the district differs.
		var site: ObjectiveInstance = _place_in_district(biome_id, 4242)
		by_district[biome_id] = site.get_display_name()
	var names: Dictionary = {}
	for biome_id: String in by_district.keys():
		var n: String = by_district[biome_id]
		assert(not names.has(n), "districts must not share a place name ('%s' twice)" % n)
		names[n] = true
	assert(names.size() == 4, "all four shipped districts must name the same mechanic differently")


# --- Test 5: an unauthored district degrades to the generic name, never to nothing ---

func test_05_missing_record_falls_back_to_the_generic_name() -> void:
	# A district the library knows nothing about -- what a future biome looks like before its records
	# are written (and what a headless fixture with no resolver looks like).
	var unknown: ObjectiveInstance = _place_in_district("deep_silt_delta")
	assert(unknown.landmark_id.is_empty(), "an unauthored district must not stamp an art family")
	assert(
		unknown.get_display_name() == unknown.data.display_name,
		"an unauthored district must keep the mechanic's own name"
	)
	assert(
		unknown.get_seizure_message() == unknown.data.capture_banner_text,
		"an unauthored district must keep the mechanic's own seizure line"
	)

	# No resolver at all: the same fallback, so tests and headless tooling need no district map.
	var world: Dictionary = _make_world()
	var sys := _make_objective_system(31337)
	var catalog: Array[ObjectiveData] = _ObjectiveLibrary.load_all()
	sys.place_for_growth(world["new_hexes"], world["grid"], world["tower_system"], 10, catalog)
	assert(not sys.objectives.is_empty(), "the fixture must settle at least one site")
	var bare: ObjectiveInstance = sys.objectives[0]
	assert(bare.landmark_id.is_empty(), "no resolver must mean no stamp")
	assert(not bare.get_display_name().is_empty(), "an unstamped site still has a name (the mechanic's)")
	assert(not bare.get_seizure_message().is_empty(), "an unstamped site still has a seizure line")


# --- Test 6: the debug/force path stamps too, and telemetry carries the name ---

func test_06_forced_sites_are_named_and_telemetry_carries_it() -> void:
	var world: Dictionary = _make_world()
	var sys := _make_objective_system(909)
	sys.set_biome_resolver(func(_hex: Vector2i) -> String: return "cooling_basin")
	var catalog: Array[ObjectiveData] = _ObjectiveLibrary.load_all()
	var forced: ObjectiveInstance = sys.debug_force_site(
		catalog[0], Vector2i(12, 0), world["grid"], world["tower_system"], 10
	)
	assert(forced != null, "the force path must place a site in this fixture")
	assert(
		not forced.landmark_id.is_empty(),
		"an F3-seeded site must be named like a real one, or a harness captures an unnamed place"
	)
	var d: Dictionary = forced.to_dict()
	assert(d.has("landmark_id") and d.has("display_name"), "to_dict must carry the landmark identity")
	assert(
		String(d["landmark_id"]) == forced.landmark_id and String(d["display_name"]) == forced.get_display_name(),
		"the telemetry fields must match the instance"
	)


# --- Test 7: the seizure banner says the place's name, and claiming stays quiet ---

func test_07_seizure_banner_names_the_place_and_claiming_is_quiet() -> void:
	_get_game_state()
	var tl: Node = _TelegraphLayer.new()
	add_child(tl)
	await get_tree().process_frame

	var site: ObjectiveInstance = _place_in_district("cooling_basin")
	assert(not site.landmark_id.is_empty(), "the fixture site must be stamped to test the banner")

	# A site flipping to CAPTURED is the one objective event that has to be noticed.
	tl.call("_on_objective_state_changed", site, _ObjectiveInstance.State.UNCLAIMED, _ObjectiveInstance.State.CAPTURED)
	var banner: String = String(tl.get("_banner_label").text)
	assert(bool(tl.get("_banner_root").visible), "a seizure must show a banner")
	assert(banner.begins_with("!! SITE SEIZED:"), "a seizure must be announced as a seizure, got: %s" % banner)
	assert(
		banner.findn(site.get_display_name().to_upper()) != -1,
		"the seizure banner must name the PLACE (its district's name), got: %s" % banner
	)
	assert(
		banner.findn(site.get_seizure_message()) != -1,
		"the seizure banner must speak the district's seizure line, got: %s" % banner
	)

	# Reclaiming is the counterplay's payoff: announced, but never as an alarm.
	tl.call("_on_objective_state_changed", site, _ObjectiveInstance.State.CAPTURED, _ObjectiveInstance.State.CLAIMED)
	var reclaimed: String = String(tl.get("_banner_label").text)
	assert(
		reclaimed.begins_with("SITE RECLAIMED:"),
		"reclaiming must be stated plainly, got: %s" % reclaimed
	)
	assert(reclaimed.findn(site.get_display_name().to_upper()) != -1, "reclaiming must name the place too")

	# And the player's OWN build claiming a site is silent: the ring changes colour, the panel
	# names the place, and no banner competes with the wave they are about to start.
	var before: String = reclaimed
	tl.call("_on_objective_state_changed", site, _ObjectiveInstance.State.UNCLAIMED, _ObjectiveInstance.State.CLAIMED)
	assert(
		String(tl.get("_banner_label").text) == before,
		"claiming a site by building must not raise a banner (the build already said it)"
	)
	tl.queue_free()
