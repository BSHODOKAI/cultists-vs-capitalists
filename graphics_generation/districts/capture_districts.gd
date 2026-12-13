extends Node3D
## Capture harness for DISTRICT TRANSITIONS: drives a REAL run (the `GameState` autoload, the real
## `TerrainView` and `PathView`) to several committed growths, then shoots the seam where one district
## meets the next — so "is the transition legible" is answered from pixels rather than from a palette
## diff between two `.tres` files.
##
## It runs the game's own code path on purpose: `GameState.start_new_run()` builds the district map
## (anchored to the run's opening path) and `debug_force_growth()` commits extensions exactly as
## POST_BOSS does, including the reveal refresh. Nothing here re-implements the layout, so a capture
## cannot agree with a design that the game does not actually play.
##
## Lighting is READ OUT OF scenes/main.tscn, never hand-tuned (see capture_tile.gd).
##
## Bump BUILD_TAG on every rebuild: view_image caches by path, so a reused name shows the old shot.

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _TerrainView = preload("res://scripts/world/terrain_view.gd")
const _PathView = preload("res://scripts/world/path_view.gd")
const _OverlayView = preload("res://scripts/world/overlay_view.gd")
const _AuthoredObjectiveModels = preload("res://scripts/world/authored_objective_models.gd")
const _CompositionData = preload("res://scripts/world/composition_data.gd")
const _CompositionLibrary = preload("res://scripts/world/composition_library.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _PatchLayout = preload("res://scripts/world/patch_layout.gd")
const _TelegraphLayer = preload("res://scripts/ui/telegraph_layer.gd")

const BUILD_TAG := "districts_v43"
const OUT_DIR := "res://graphics_generation/districts/captures/"

## The run to reproduce. 4242 keeps the same map as the district tests, so a capture and a guard can be
## talking about the same layout.
const RUN_SEED := 4242
## Growths to commit before shooting. Two already puts the frontier beyond the core on most seeds
## (measured: the bias leaves the opening district at growth 0.9 on average); three gives the road a
## district to have moved INTO, and a seam with districts on both sides.
const GROWTHS := 3

## The game's fixed view axis (yaw 45 deg, pitch 35 deg).
const VIEW_DIR := Vector3(0.5792, 0.5736, 0.5792)

## Hexes in the seam frame that wear a seam prop, filled by the census in `_ready`. A marker is a small
## thing at the size a seam is framed at, so the harness shoots them TIGHT as well: "is the channel
## firing" and "does what it puts down read" are two different questions, and only the second needs the
## pixels of one hex.
var _seam_prop_hexes: Array[Vector2i] = []
## The CROSSING this seed placed nearest the shot's seam, if any: the corridor's anchor, the axis across
## the boundary, and every hex of the corridor. A crossing composes the boundary rather than dressing
## it (`CompositionField`), so it needs its own frame — the seam shots are aimed at a boundary hex,
## which may be tens of hexes from the nearest crossing.
var _crossing_anchor: Vector2i = Vector2i.ZERO
var _crossing_axis: Vector2i = Vector2i.ZERO
var _crossing_hexes: Array[Vector2i] = []
## The patch-block demo: the block's registry id, the world position the camera should look at, and how
## many were placed. Zero means the shot is skipped rather than taken empty.
## How far off a hex centre the ground probes sample, toward the camera. Deliberately OUTSIDE the built
## tile models' own footprint (~0.7 of a hex radius) and inside the hex's apothem (0.866): at 0.62 the
## reference arm was sampling lit building FACADES and reporting them as "surrounding ground", which is
## how a matched pair of floors read as a 0.27 ratio.
const PROBE_OFFSET: float = 0.78

## Where the nearest composition the LAYOUT composed stands, and how many it found. Nothing here is
## hand-placed any more: the fabric shots frame what the real system composed, at the anchor it chose.
## The district whose fabric the shots frame when it has one. The basin is the newest kit and the district
## whose OWN tiles still fail the count-the-hexes test (`ROADMAP.md` §18), so its work is the one worth
## looking at; anything else falls back to the nearest composition of any district.
const PATCH_PREFERRED_DISTRICT: String = "cooling_basin"
var _patch_anchor_hex: Vector2i = Vector2i.ZERO
var _patch_kit: PatchKitData = null
var _patch_district: String = ""
var _patch_focus: Vector3 = Vector3.ZERO
var _patch_placed: int = 0

## Which seam prop's boundary to shoot: set it to an archetype id to capture THAT pair's transition, or
## leave it empty to take the nearest boundary that can wear props at all.
##
## The knob exists because a map has several transitions and the nearest one is only one of them: the city
## meets the Cooling Basin AND the Write-Off Belt, and shooting the nearest seam verifies the pair that
## happens to be closest to the Sanctum, not every pair the run declares. Set it, run, and set it back.
##
## Leave it empty. `districts_v29` was shot with it set to `seam_belt_salvage_stack`, which landed the
## camera on the map's THREE-WAY junction and so caught all four props in one frame.
const SEAM_WANT_ID := ""
const OVERVIEW_SIZE := 36.0
const OVERVIEW_DIST := 50.0


func _ready() -> void:
	_apply_game_lighting()

	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		push_error("capture_districts: GameState autoload missing — is this scene run from the project?")
		get_tree().quit()
		return

	gs.call("start_new_run", RUN_SEED)
	# Wave 10 before growing: growth is what settles objective SITES (`_settle_objectives_on_growth`),
	# and `first_objective_wave` is 10 — so at wave 0 the run would legitimately place none.
	gs.set("current_wave", 10)
	for i in range(GROWTHS):
		gs.call("debug_force_growth")

	# A district's LANDMARKS can only be shot where its sites actually settle, and this seed's three
	# sites all land in the city -- which has no authored landmarks. So seed one site of EACH kind in
	# the basin through the debug path (same rules, same stamping, same overlay), which is what makes
	# "the three Basin places, in the Basin" a thing the harness can show at all.
	_seed_district_sites(gs, "cooling_basin", 3)

	var dm: DistrictMap = gs.get("district_map") as DistrictMap
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	# Fetched here rather than in the census below, because CHOOSING the seam needs to resolve ground: the
	# per-hex archetype question is the only thing that tells a boundary wearing a prop from one that
	# wears none.
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	if dm == null or reveal == null or pgen == null or grid == null:
		push_error("capture_districts: the run did not build a district field")
		get_tree().quit()
		return

	var seam: Vector2i = _nearest_seam(dm, reveal, grid, pgen)
	var spawn_end: Vector2i = pgen.path_hexes[pgen.path_hexes.size() - 1]
	_report(dm, reveal, pgen, seam)

	# CENSUS of the seam channel: how many hexes in the shot wear a seam prop, and over how many band
	# hexes. A bland seam frame and a channel that never fired look identical in pixels — the resolution's
	# fallbacks are silent by design — so these numbers are what tells a reader which one they are seeing.
	if grid != null:
		var seam_ids: Dictionary = {}
		for b: BiomeData in _BiomeLibrary.load_biomes():
			for sid: String in b.seam_archetypes:
				seam_ids[sid] = true
			# Pairs count too, and they are the ones a city boundary actually wears: the city has no
			# general seam list at all, so a census that only read `seam_archetypes` would report a city
			# seam as a dead channel.
			for key: Variant in b.seam_pair_archetypes.keys():
				var pair_id: String = String(b.seam_pair_archetypes[key])
				if not pair_id.is_empty():
					seam_ids[pair_id] = true
		var band_hexes: int = 0
		var prop_hexes: int = 0
		var found: Dictionary = {}
		for h: Vector2i in _HexGrid.hex_disk(seam, 8):
			if not reveal.is_revealed(h):
				continue
			if dm.is_within_band(h, dm.balance.seam_band_hexes):
				band_hexes += 1
			var drawn: BiomeData = _TerrainView.resolve_display_biome_for_hex(
				h, dm, _BiomeLibrary.get_default_biome()
			)
			var rid: String = _TerrainView.resolve_archetype_for_hex(
				h, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome(), drawn
			)
			if seam_ids.has(rid):
				prop_hexes += 1
				_seam_prop_hexes.append(h)
				found[rid] = int(found.get(rid, 0)) + 1
		print("[%s] seam at %s: channel %s, %d band hexes in frame, %d wear a seam prop %s %s" % [
			BUILD_TAG, str(seam), "on" if dm.has_seam_props else "off", band_hexes, prop_hexes,
			str(_seam_prop_hexes), str(found)])

	# CROSSING: find one and name it. The corridor is three hexes on one axis — the boundary hex and one
	# either side for the shipped city/basin composition — so the report prints all of them with their
	# districts, which is what makes "the pieces are in the right places" checkable from the log alone,
	# independent of how the frame reads.
	_find_crossing(dm, reveal, grid, seam, 30)

	# CENSUS of the crossing's own neighbourhood, per hex and by ARCHETYPE. A dark hex in a frame has to
	# be attributable — unmapped slab, blocked rubble, an authored object, or ground the continuous
	# surface should have drawn — rather than guessed at from pixels. Rows are r (north at the top),
	# columns q; the anchor is the middle character.
	if not _crossing_hexes.is_empty():
		var legend: Dictionary = {}
		print("[%s] the crossing's neighbourhood, q %d..%d:" % [
			BUILD_TAG, _crossing_anchor.x - 4, _crossing_anchor.x + 4])
		for r: int in range(_crossing_anchor.y - 4, _crossing_anchor.y + 5):
			var row: String = ""
			for q: int in range(_crossing_anchor.x - 4, _crossing_anchor.x + 5):
				var h: Vector2i = Vector2i(q, r)
				var code: String = "?"
				var draw: BiomeData = _TerrainView.resolve_display_biome_for_hex(
					h, dm, _BiomeLibrary.get_default_biome())
				var aid: String = _TerrainView.resolve_archetype_for_hex(
					h, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome(), draw)
				if not reveal.is_revealed(h) or aid == _TerrainView.UNMAPPED_ARCHETYPE:
					code = "#"
					legend["#"] = "unmapped slab"
				elif grid.is_blocked(h):
					code = "B"
					legend["B"] = "blocked ground"
				elif aid.is_empty():
					code = "!"
					legend["!"] = "NO TILE AT ALL"
				elif _TerrainView._is_district_ground_archetype(aid):
					code = "g"
					legend["g"] = "district ground"
				elif aid.begins_with("seam_"):
					code = "c"
					legend["c"] = "crossing / seam prop"
				else:
					code = "o"
					legend["o"] = "authored object"
				row += code
			print("[%s]   %s" % [BUILD_TAG, row])
		print("[%s] legend: %s" % [BUILD_TAG, str(legend)])

	_report_fabric(gs, dm, grid, reveal, pgen, seam)

	var terrain := _TerrainView.new()
	terrain.name = "TerrainView"
	add_child(terrain)
	# The A/B needs its CONTROL arm stated, not inherited: `TerrainView` takes the renderer from the
	# balance when nothing sets it, and the balance now ships the continuous ground ON — so without this
	# line both passes would draw the new renderer and the comparison would be of a thing with itself
	# (measured: byte-identical frames, same pixel counts, in `districts_v41`).
	terrain.set_continuous_ground(false)
	# The landmark contract, mirrored from `MainSceneController`: a landmark whose geometry spans its own
	# hex OWNS that hex's floor, so the district's ground tile and foundation are not drawn there (see
	# `TerrainView.set_ground_suppressor`). The harness builds its own views, so it has to wire this
	# itself — without it the district's tile draws over the rift's plate and the rift is invisible,
	# which is exactly what the first look at `districts_v12_site_ley_line_-7_17` showed.
	var obj_sys: Variant = gs.get("objective_system")
	if obj_sys != null:
		terrain.set_ground_suppressor(Callable(obj_sys, "hides_ground_at"))
		for hex: Vector2i in (obj_sys.call("get_objective_hexes") as Array):
			terrain.refresh_hex(hex)
	var path_view := _PathView.new()
	path_view.name = "PathView"
	add_child(path_view)
	# The objective overlay draws the sites' rings, ground fills and glyphs — and, once a district has
	# authored landmarks, the landmark models. Without it a site shot would show bare ground.
	var overlay := _OverlayView.new()
	overlay.name = "OverlayView"
	add_child(overlay)
	# The whole drawn area: a radius wide enough that the camera never leaves built chunks. The view
	# amortizes chunk builds across frames, so a harness shooting a COMPLETE world empties the queue
	# rather than waiting for it.
	for focus: Vector2i in [seam, spawn_end, Vector2i.ZERO, _crossing_anchor]:
		terrain.call("refresh_around_hex", focus, 3, true)
	terrain.call("build_all_pending_chunks")
	path_view.call("refresh_lanes", pgen.lanes)
	overlay.call("refresh_path_overlays", pgen)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 400.0
	cam.current = true
	add_child(cam)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# The seam at gameplay-adjacent sizes: this is the frame a player would actually see while pushing
	# a lane into the next district.
	await _shoot(cam, "seam_mid", _HexMath.hex_to_world(seam, 0.0), 20.0, 34.0)
	await _shoot(cam, "seam_close", _HexMath.hex_to_world(seam, 0.0), 11.0, 22.0)
	# Each seam prop TIGHT, one frame per hex: at the sizes above a marker is a few pixels across, and the
	# question a seam prop has to answer — does the thing it puts on the ground read as the district's edge
	# and not as a mistake — can only be asked of one hex at a time.
	for i: int in range(mini(_seam_prop_hexes.size(), 3)):
		var sh: Vector2i = _seam_prop_hexes[i]
		await _shoot(cam, "seam_prop_%d_%d" % [sh.x, sh.y], _HexMath.hex_to_world(sh, 0.0), 4.0, 12.0)
	# The CROSSING, both ways: tight (are the three pieces lined up on one axis, each on its own
	# district's ground?) and mid (does the line read as a transition at a distance a player plays at?).
	if not _crossing_hexes.is_empty():
		var cross_world: Vector3 = _HexMath.hex_to_world(_crossing_anchor, 0.0)
		await _shoot(cam, "crossing_tight", cross_world, 4.5, 13.0)
		await _shoot(cam, "crossing_close", cross_world, 7.0, 14.0)
		await _shoot(cam, "crossing_mid", cross_world, 18.0, 30.0)
	# The patch blocks, on the ground the new renderer draws.
	# The district FABRIC with the per-hex renderer: the same anchor the continuous pair below frames, so
	# the two shots are a controlled A/B of the renderer and of nothing else.
	if _patch_placed > 0:
		await _shoot(cam, "fabric_%s_legacy_close" % _patch_district, _patch_focus, 8.0, 16.0)
		await _shoot(cam, "fabric_%s_legacy_mid" % _patch_district, _patch_focus, 20.0, 32.0)
	# The frontier: mapped ground, then the unmapped slab, with the road's end in frame.
	await _shoot(cam, "frontier", _HexMath.hex_to_world(spawn_end, 0.0), 24.0, 38.0)
	# The whole territory, so the place sizes can be judged against each other.
	await _shoot(cam, "territory", _HexMath.hex_to_world(seam, 0.0), OVERVIEW_SIZE, OVERVIEW_DIST)

	# Diagnostic: what the per-hex resolver actually hands each hex near the seam. A ground that draws
	# wrong has to be attributed to an ARCHETYPE rather than guessed at from a frame — this prints, for
	# every hex in the seam's neighbourhood: the id, whether it is authored, and whether the renderer
	# treats it as ground at all.
	var counts: Dictionary = {}
	for dh: Vector2i in _HexGrid.hex_disk(seam, 10):
		var db: BiomeData = _TerrainView.resolve_display_biome_for_hex(dh, dm, _BiomeLibrary.get_default_biome())
		var da: String = _TerrainView.resolve_archetype_for_hex(
			dh, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome(), db)
		var is_auth: bool = not _AuthoredTileModels.get_entry(da, db.id).is_empty()
		var is_ground: bool = _TerrainView._is_district_ground_archetype(da)
		var kind: String = "%s/%s" % [
			"authored" if is_auth else "procedural", "ground" if is_ground else "NOT-ground"]
		counts["%s (%s, drawn as %s)" % [da, kind, db.id]] = int(counts.get("%s (%s, drawn as %s)" % [da, kind, db.id], 0)) + 1
	var ckeys: Array = counts.keys()
	ckeys.sort()
	for ck: String in ckeys:
		print("[%s]   near-seam archetype %-64s x%d" % [BUILD_TAG, ck, counts[ck]])

	# A/B: the SAME camera, seed, growth count and reveal — the ground drawn as one continuous surface
	# instead of one tile per hex (`ROADMAP.md` §17). Shot back to back so a difference between the two
	# frames can only be the renderer, which is the one thing a comparison like this has to guarantee.
	terrain.call("set_continuous_ground", true)
	terrain.call("build_all_pending_chunks")
	await _shoot(cam, "seam_mid_continuous", _HexMath.hex_to_world(seam, 0.0), 20.0, 34.0)
	await _shoot(cam, "seam_close_continuous", _HexMath.hex_to_world(seam, 0.0), 11.0, 22.0)
	for i: int in range(mini(_seam_prop_hexes.size(), 3)):
		var ch: Vector2i = _seam_prop_hexes[i]
		await _shoot(cam, "seam_prop_%d_%d_continuous" % [ch.x, ch.y],
			_HexMath.hex_to_world(ch, 0.0), 4.0, 12.0)
	if not _crossing_hexes.is_empty():
		var cross_world_c: Vector3 = _HexMath.hex_to_world(_crossing_anchor, 0.0)
		await _shoot(cam, "crossing_tight_continuous", cross_world_c, 4.5, 13.0)
		await _shoot(cam, "crossing_close_continuous", cross_world_c, 7.0, 14.0)
		await _shoot(cam, "crossing_mid_continuous", cross_world_c, 18.0, 30.0)
	await _shoot(cam, "frontier_continuous", _HexMath.hex_to_world(spawn_end, 0.0), 24.0, 38.0)
	if _patch_placed > 0:
		# The acceptance pair, first arm: overlay OFF, the city read as a city. If a viewer can count
		# hexes from the ground and the silhouettes here, the overhaul has not done its job.
		await _shoot(cam, "fabric_%s_close" % _patch_district, _patch_focus, 8.0, 16.0)
		await _shoot(cam, "fabric_%s_mid" % _patch_district, _patch_focus, 20.0, 32.0)
		_probe_ground(cam, dm, grid, pgen, reveal, _patch_anchor_hex, _patch_kit)
		await _shoot(cam, "fabric_%s_playzoom" % _patch_district, _patch_focus, 30.0, 44.0)
	terrain.call("set_continuous_ground", false)
	terrain.call("build_all_pending_chunks")

	# Objective SITES: the district's gameplay payload. The overlay draws their rings, fills and glyphs
	# and — once a district has authored landmarks — the landmark model itself, resolved from the site
	# hex's own district. Shot per site and once at the PLAY ZOOM, because a landmark that only reads in
	# a close-up has not read. With nothing registered this still captures the shipped glyph marker and
	# says so, which is the honest "before" for the kit.
	await _shoot_sites(cam, gs)

	# BUILD MODE over a district whose blocked hexes are LOW industry: the one thing the Basin's kit
	# put at risk. In the city "tall = cannot build"; here the obstacles are a squat tower, a canal and
	# a gantry, so this frame is the check that a player can still tell the two apart from the cues.
	await _shoot_build_cues(cam, gs, overlay, "cooling_basin")

	# …and the SAME frame with the continuous ground on. The build cue is the one thing the renderer swap
	# moves house: it lived in each ground tile's vertex colours and now lives in the continuous surface's
	# alpha, so "can the player still see where a tower may go" is a gameplay question, not a look, and it
	# is answered here from the same camera and the same overlay.
	terrain.call("set_continuous_ground", true)
	terrain.call("build_all_pending_chunks")
	await _shoot_build_cues(cam, gs, overlay, "cooling_basin", "_continuous")

	# The acceptance pair, second arm: the SAME fabric with the build overlay on. "Can the player still
	# see where a tower may go" is a gameplay question, and here it is asked over ground a composition
	# stands on — which must read as taken, not as a legal hex.
	if _patch_placed > 0:
		var td_f: TowerData = load("res://data/towers/hexed_nail_gun.tres") as TowerData
		var ts_f: TowerSystem = gs.get("tower_system") as TowerSystem
		if td_f != null and ts_f != null:
			var val_f: Dictionary = gs.call("validate_placement", _patch_anchor_hex, td_f) as Dictionary
			overlay.call("update_hover", _patch_anchor_hex, true, td_f, val_f, null, ts_f)
			await _shoot(cam, "fabric_%s_buildmode" % _patch_district, _patch_focus, 20.0, 32.0)

	# The SEIZURE, as the player meets it: the state flip runs through the real capture path and the
	# real signal chain, and the real TelegraphLayer draws the banner over the ground it describes.
	await _shoot_seizure(cam, gs)

	get_tree().quit()


## Build mode over a district: paints the real build-zone cues with a real `TowerData` and a real
## placement validation, then frames ground that holds BOTH buildable hexes and the district's blocked
## ones, so "can the player tell?" is answered from the shipping overlay rather than from an argument.
func _shoot_build_cues(cam: Camera3D, gs: Node, overlay: Node, biome_id: String, tag_suffix: String = "") -> void:
	var dm: DistrictMap = gs.get("district_map") as DistrictMap
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var ts: TowerSystem = gs.get("tower_system") as TowerSystem
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	if dm == null or reveal == null or ts == null or grid == null or overlay == null:
		print("[%s] cannot shoot build cues: missing a system" % BUILD_TAG)
		return
	var td: TowerData = load("res://data/towers/hexed_nail_gun.tres") as TowerData
	if td == null:
		print("[%s] cannot shoot build cues: no TowerData" % BUILD_TAG)
		return
	# Anchor on a hex of this district that HAS blocked neighbours, so one frame holds both states.
	var anchor := Vector2i.ZERO
	var best: int = -1
	var both: int = 0
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			var h := Vector2i(q, r)
			if not reveal.is_revealed(h) or dm.biome_at(h) == null or dm.biome_at(h).id != biome_id:
				continue
			var free_n: int = 0
			var blocked_n: int = 0
			for off: Vector2i in HexGrid.get_disk_2_offsets():
				var n: Vector2i = h + off
				if not reveal.is_revealed(n):
					continue
				if grid.is_buildable_terrain(n) and not grid.is_path_hex(n):
					free_n += 1
				else:
					blocked_n += 1
			both = mini(free_n, blocked_n)
			if both > best:
				best = both
				anchor = h
	var validation: Dictionary = gs.call("validate_placement", anchor, td) as Dictionary
	overlay.call("update_hover", anchor, true, td, validation, null, ts)
	print("[%s] build cues over %s at %s: %d valid neighbours, %d blocked" % [
		BUILD_TAG, biome_id, str(anchor), best, 19 - best])
	await _shoot(cam, "buildmode_%s%s" % [biome_id, tag_suffix], _HexMath.hex_to_world(anchor, 0.0), 17.0, 32.0)


## Loses one site to the corporations and shoots the moment. Nothing here calls a private handler: the
## site is contested for the waves `capture_waves_required` asks for, `ObjectiveSystem` flips the state,
## `GameState` forwards it and `TelegraphLayer` renders its banner -- so what is captured is the shipped
## chain, including whether the banner's text actually fits and reads at gameplay resolution.
func _shoot_seizure(cam: Camera3D, gs: Node) -> void:
	var obj: ObjectiveSystem = gs.get("objective_system") as ObjectiveSystem
	if obj == null or obj.objectives.is_empty():
		print("[%s] no site to seize" % BUILD_TAG)
		return
	var tl := _TelegraphLayer.new()
	tl.name = "TelegraphLayer"
	add_child(tl)
	await get_tree().process_frame

	var target: ObjectiveInstance = obj.objectives[0]
	var wave: int = int(gs.get("current_wave"))
	# An unclaimed site is captured by consecutive waves with an enemy inside its capture radius, so the
	# harness feeds it the one enemy hex it is waiting for: the site's own.
	for i in range(4):
		obj.begin_wave(wave + i)
		obj.note_contested([target.hex] as Array[Vector2i])
		obj.end_wave(wave + i)
		if target.state == ObjectiveInstance.State.CAPTURED:
			break
	if target.state != ObjectiveInstance.State.CAPTURED:
		print("[%s] site %s did not reach CAPTURED (state %d); banner not shot" % [
			BUILD_TAG, target.get_id(), target.state])
		return
	print("[%s] seized through the real path: '%s' [%s] -> banner: %s" % [
		BUILD_TAG, target.get_display_name(), target.landmark_id,
		tl.get("_banner_label").text.replace("\n", " | ")])
	await _shoot(cam, "site_seized", _HexMath.hex_to_world(target.hex, 0.0) + Vector3(0.0, 0.3, 0.0), 18.0, 34.0)
	tl.queue_free()


## Forces one site of each kind onto ground belonging to [param biome_id], so a district's landmark
## models can be photographed where they belong. Uses `debug_force_site`, which applies the real
## candidate rules AND the real landmark stamping -- so what is shot is what the game would place,
## not a hand-placed prop.
func _seed_district_sites(gs: Node, biome_id: String, count: int) -> void:
	var obj: ObjectiveSystem = gs.get("objective_system") as ObjectiveSystem
	var dm: DistrictMap = gs.get("district_map") as DistrictMap
	var reveal: RevealField = gs.get("reveal_field") as RevealField
	var grid: HexGrid = gs.get("hex_grid") as HexGrid
	var ts: TowerSystem = gs.get("tower_system") as TowerSystem
	var catalog: Array = gs.get("objective_catalog") as Array
	if obj == null or dm == null or reveal == null or grid == null or ts == null or catalog.is_empty():
		print("[%s] cannot seed %s sites: missing a system" % [BUILD_TAG, biome_id])
		return
	# Deterministic order, and the reason this is not "nearest the Sanctum first": `debug_force_site`
	# places on a legal candidate hex NEAR the centre, not on it, so a centre on the district's inner
	# BORDER leaks the site back into the neighbouring district -- measured: sorting by distance from
	# the base picked the basin's urban edge and all three sites came out urban. Score by how much of
	# the placement neighbourhood (disk 2) belongs to the district instead, deepest first.
	var spots: Array[Vector2i] = []
	var depth: Dictionary = {}
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			var h := Vector2i(q, r)
			if not reveal.is_revealed(h) or dm.biome_at(h) == null or dm.biome_at(h).id != biome_id:
				continue
			var inside: int = 0
			for off: Vector2i in HexGrid.get_disk_2_offsets():
				var n: Vector2i = h + off
				if reveal.is_revealed(n) and dm.biome_at(n) != null and dm.biome_at(n).id == biome_id:
					inside += 1
			# Only a fully-interior hex is safe: the candidate list reaches 2 hexes out.
			if inside < 19:
				continue
			spots.append(h)
			depth[h] = _HexMath.hex_distance(h, Vector2i.ZERO)
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return int(depth[a]) > int(depth[b]))
	var seeded: int = 0
	for i in range(mini(count, catalog.size())):
		# Spread the picks: skip a spot that is already cheek-by-jowl with one we took.
		var center := Vector2i.ZERO
		var found: bool = false
		for s: Vector2i in spots:
			var clear: bool = true
			for other: ObjectiveInstance in obj.objectives:
				if _HexMath.hex_distance(s, other.hex) < 4:
					clear = false
					break
			if clear:
				center = s
				found = true
				break
		if not found:
			break
		var inst: ObjectiveInstance = obj.debug_force_site(catalog[i], center, grid, ts, int(gs.get("current_wave")))
		if inst == null:
			continue
		seeded += 1
		print("[%s] seeded '%s' [%s] at %s (district %s)" % [
			BUILD_TAG, inst.get_display_name(), inst.landmark_id, str(inst.hex),
			dm.biome_at(inst.hex).id if dm.biome_at(inst.hex) != null else "?"])
	print("[%s] seeded %d/%d sites in %s" % [BUILD_TAG, seeded, count, biome_id])


## Finds the crossing nearest [param near] — a corridor, not a single hex — and records it.
##
## A crossing is a PLACE with a shape, so the harness reports its whole line: every hex, the district
## under it, and the archetype it wears. That makes "each piece stands on its own district's ground"
## checkable from the log, independently of how the frame happens to read. Silent but loud about it when
## the seed places none in range: the composition is a density along a boundary, not a guarantee on
## every boundary, and a missing shot must not look like a broken one.
func _find_crossing(
	dm: DistrictMap, reveal: RevealField, grid: HexGrid, near: Vector2i, radius: int
) -> void:
	if dm == null or dm.compositions.is_empty():
		print("[%s] no crossing catalogue: crossing shots will be skipped" % BUILD_TAG)
		return
	var comps: Dictionary = _CompositionLibrary.load_compositions()
	var found: bool = false
	var best: Vector2i = Vector2i.ZERO
	var best_dist: int = 1 << 30
	for h: Vector2i in _HexGrid.hex_disk(near, radius):
		var worn: String = dm.composition_archetype_at(h, grid)
		if worn.is_empty():
			continue
		var dir: Vector2i = dm.seam_installation_direction(h)
		if dir == Vector2i.ZERO:
			continue
		var comp: CompositionData = comps.get(
			_CompositionData.pair_key(dm.district_id_at(h), dm.district_id_at(h + dir))
		) as CompositionData
		# The crossing is enumerated from ONE end — the pair's first district — so the anchor is the
		# first district's hex wearing the first piece, with the second piece across the boundary.
		if comp == null or dm.district_id_at(h) != comp.first_id() or worn != comp.first_archetype:
			continue
		if dm.composition_archetype_at(h + dir, grid) != comp.second_archetype:
			continue
		var d: int = _HexGrid.hex_distance(near, h)
		if not found or d < best_dist:
			found = true
			best_dist = d
			best = h
			_crossing_axis = dir
			_crossing_anchor = h
	if not found:
		print("[%s] no crossing within %d hexes of %s" % [BUILD_TAG, radius, str(near)])
		return
	var comp_hit: CompositionData = comps.get(
		_CompositionData.pair_key(dm.district_id_at(best), dm.district_id_at(best + _crossing_axis))
	) as CompositionData
	_crossing_hexes.clear()
	var parts: Array[String] = []
	for k: int in range(-(comp_hit.first_hexes - 1), comp_hit.second_hexes + 1):
		var hh: Vector2i = best + _crossing_axis * k
		var worn_hh: String = dm.composition_archetype_at(hh, grid)
		_crossing_hexes.append(hh)
		parts.append("%s %s %s" % [
			str(hh), dm.district_id_at(hh),
			worn_hh if not worn_hh.is_empty() else "NONE"])
	print("[%s] crossing anchor %s axis %s (%d hexes from the seam): %s" % [
		BUILD_TAG, str(best), str(_crossing_axis), best_dist, " | ".join(parts)])
	# A crossing is placed by GEOMETRY, not by the player's progress: on this seed it sits 17 hexes out,
	# on ground the run has not reached, and the unmapped slab would hide the very thing the frame
	# exists to judge (measured: a mean of 0.21 against the seam's 0.40, i.e. a picture of the frontier).
	# The harness force-reveals it — before the terrain is constructed below, so the chunks resolve it as
	# mapped ground — which is the same kind of shortcut as force-setting the wave and seeding sites.
	if reveal != null:
		reveal.call("_reveal_around", _crossing_hexes, 8)



## Reports the district FABRIC the real layout composes — no hand-placed blocks, no hand-picked hexes,
## no offsets chosen for the screenshot. It also runs the reserve pass `GameState` runs, because the
## harness builds its own views and the GRID has to be told which hexes a composition stands on: without
## it the build overlay would offer the player ground a block is standing on, which is the one thing
## this slice must not do.
func _report_fabric(
	gs: Node, dm: DistrictMap, grid: HexGrid, reveal: RevealField, pgen: PathGenerator, near: Vector2i
) -> void:
	var anchors: Array[Vector2i] = []
	for h: Vector2i in _HexGrid.hex_disk(near, 22):
		if not reveal.is_revealed(h):
			continue
		if dm.patch_anchor_at(h, grid, pgen, reveal) != null:
			anchors.append(h)
	if gs != null:
		gs.call("_refresh_fabric_reserves")
	var reserved: Array[Vector2i] = grid.get_composition_hexes()
	print("[%s] district fabric: %d composition(s) within 22 hexes of %s, %d hex(es) reserved" % [
		BUILD_TAG, anchors.size(), str(near), reserved.size()])
	for a: Vector2i in anchors:
		var kit: PatchKitData = dm.patch_anchor_at(a, grid, pgen, reveal)
		var fp: Array[Vector2i] = _PatchLayout.footprint(a, kit)
		print("[%s]   anchor %s in %s: %d block(s), %d hex(es) %s" % [
			BUILD_TAG, str(a), dm.district_id_at(a), kit.block_count(), fp.size(), str(fp)])
	if anchors.is_empty():
		print("[%s] no composition near %s: the fabric shots will show a city with no fabric" % [
			BUILD_TAG, str(near)])
		return
	anchors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _HexGrid.hex_distance(a, near) < _HexGrid.hex_distance(b, near))
	var chosen: Vector2i = anchors[0]
	for a2: Vector2i in anchors:
		if dm.district_id_at(a2) == PATCH_PREFERRED_DISTRICT:
			chosen = a2
			break
	_patch_anchor_hex = chosen
	_patch_district = dm.district_id_at(chosen)
	_patch_kit = dm.patch_anchor_at(_patch_anchor_hex, grid, pgen, reveal)
	_patch_focus = _HexMath.hex_to_world(_patch_anchor_hex, 0.0)
	_patch_placed = anchors.size()
	print("[%s] framing the fabric in %s at %s (%d composition(s) in range)" % [
		BUILD_TAG, _patch_district, str(_patch_anchor_hex), anchors.size()])


## Ground probes. The eye is the gate for a look, but "the floor under a composition reads darker than
## the floor beside it" needs a number before it can be fixed and the same number after to show it was:
## this projects the footprint's ground and the surrounding district's ground to screen and reads the
## RENDERED pixels — the number the eye is reacting to, not an argument about materials.
##
## Both sets are sampled identically, and each sample is taken off the hex CENTRE toward the camera: on a
## tiled hex the centre is the building, and the visible ground is the strip in front of it.
func _probe_ground(
	cam: Camera3D, dm: DistrictMap, grid: HexGrid, pgen: PathGenerator, reveal: RevealField,
	anchor: Vector2i, kit: PatchKitData
) -> void:
	if kit == null:
		return
	var img: Image = get_viewport().get_texture().get_image()
	var toward: Vector3 = Vector3(VIEW_DIR.x, 0.0, VIEW_DIR.z).normalized()
	var fp: Array[Vector2i] = _PatchLayout.footprint(anchor, kit)
	var claimed: Dictionary = {}
	for h: Vector2i in fp:
		claimed[h] = true
	# The composition's FLOOR is the ground it stands on that no block covers. It is not "the footprint's
	# outer ring": `reach_hexes()` counts the coverage slack as well as the blocks, so the outer ring can
	# be a ring of nothing at all (which is exactly what this probe measured when it first tried that).
	var fabric: Array[Vector2i] = []
	var anchor_w: Vector3 = _HexMath.hex_to_world(anchor, 0.0)
	for h2: Vector2i in fp:
		var hw: Vector3 = _HexMath.hex_to_world(h2, 0.0)
		var bare: bool = true
		for i: int in range(kit.block_count()):
			var bc: Vector3 = anchor_w + kit.block_offsets[i]
			if Vector2(hw.x - bc.x, hw.z - bc.z).length() <= kit.block_width * 0.5 + 0.9:
				bare = false
				break
		if bare:
			fabric.append(h2)
	var pads: Array[Vector2i] = []
	for d: Vector2i in _HexGrid.hex_disk(anchor, kit.reach_hexes()):
		if claimed.has(d) or not reveal.is_revealed(d) or grid.is_blocked(d):
			continue
		if dm.district_id_at(d) != kit.biome:
			continue
		# The reference arm is CLEARED GROUND of the same district — the object a composition hex draws
		# too. Both of this project's vocabularies count: the city's `street_lot_*` and the basin's
		# `pad_*`. Sampling raw neighbour hexes measured building FACADES (a building's model is wider
		# than the probe offset), which is how a matched pair of floors once read as a 0.27 ratio.
		var aid: String = _TerrainView.resolve_archetype_for_hex(
			d, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome())
		if not (aid.begins_with("street_lot") or aid.begins_with("pad_")):
			continue
		pads.append(d)
	print("[%s] ground probe over %s at %s: composition floor %s  |  neighbouring %s cleared ground %s  |  ratio %s" % [
		BUILD_TAG, kit.block_archetype, str(anchor),
		_sample_lum(img, cam, fabric, toward), kit.biome,
		_sample_lum(img, cam, pads, toward),
		_ratio_lum(img, cam, fabric, pads, toward)])


## Mean luminance of the rendered pixels at [param hexes]' ground, or -1.0 when none of them landed in the
## image.
##
## The projection is in the CAMERA'S viewport coordinates and the image is whatever the window rendered
## at; they are not always the same size (a stretch mode or a capture viewport makes them differ), so the
## projection is scaled into image space rather than compared against image bounds raw. Without that the
## probe reported `n/a (offscreen)` for compositions that were dead centre in frame.
func _lum_of(img: Image, cam: Camera3D, hexes: Array[Vector2i], toward: Vector3) -> float:
	var vp_size: Vector2 = cam.get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return -1.0
	var to_image := Vector2(
		float(img.get_width()) / vp_size.x, float(img.get_height()) / vp_size.y)
	var acc: Vector3 = Vector3.ZERO
	var n: int = 0
	var first := Vector2(-1.0, -1.0)
	for h: Vector2i in hexes:
		var w: Vector3 = _HexMath.hex_to_world(h, 0.02) + toward * PROBE_OFFSET
		var vp: Vector2 = cam.unproject_position(w) * to_image
		if n == 0:
			first = vp
		var px: int = int(vp.x)
		var py: int = int(vp.y)
		if px < 1 or py < 1 or px >= img.get_width() - 1 or py >= img.get_height() - 1:
			continue
		var c: Color = img.get_pixel(px, py)
		acc += Vector3(c.r, c.g, c.b)
		n += 1
	if n == 0:
		if not hexes.is_empty():
			print("[%s]   probe: %d hex(es), first projected to %s, image %dx%d, viewport %s" % [
				BUILD_TAG, hexes.size(), str(first), img.get_width(), img.get_height(), str(vp_size)])
		return -1.0
	var m: Vector3 = acc / float(n)
	return 0.2126 * m.x + 0.7152 * m.y + 0.0722 * m.z


func _sample_lum(img: Image, cam: Camera3D, hexes: Array[Vector2i], toward: Vector3) -> String:
	# Two different failures, named separately: an empty set means there was nothing of that kind to
	# measure (the basin has almost no tower-cleared pads yet), a projected miss means the camera is
	# framed elsewhere. Saying "offscreen" for both cost an afternoon of chasing the wrong one.
	if hexes.is_empty():
		return "n/a (none in range)"
	var lum: float = _lum_of(img, cam, hexes, toward)
	if lum < 0.0:
		return "n/a (offscreen)"
	return "lum %.3f (n=%d)" % [lum, hexes.size()]


## The ratio the complaint is about: 1.00 means the composition's floor is lit like the ground it stands
## in, below 1.00 means it reads as a shadow or a hole.
func _ratio_lum(
	img: Image, cam: Camera3D, a: Array[Vector2i], b: Array[Vector2i], toward: Vector3
) -> String:
	var la: float = _lum_of(img, cam, a, toward)
	var lb: float = _lum_of(img, cam, b, toward)
	if la < 0.0 or lb <= 0.0:
		return "n/a"
	return "%.2f" % (la / lb)


func _shoot_sites(cam: Camera3D, gs: Node) -> void:
	var obj: ObjectiveSystem = gs.get("objective_system") as ObjectiveSystem
	if obj == null:
		print("[%s] no ObjectiveSystem: nothing to shoot" % BUILD_TAG)
		return
	var registered: int = _AuthoredObjectiveModels.registered_keys().size()
	print("[%s] landmarks registered: %d; sites alive: %d" % [BUILD_TAG, registered, obj.objectives.size()])
	if obj.objectives.is_empty():
		return
	for inst: ObjectiveInstance in obj.objectives:
		var world: Vector3 = _HexMath.hex_to_world(inst.hex, 0.0)
		var pulled: Vector3 = world + (_HexMath.hex_to_world(inst.hex + Vector2i(1, -1), 0.0) - world) * 0.35
		await _shoot(cam, "site_%s_%d_%d" % [inst.data.id, inst.hex.x, inst.hex.y], pulled + Vector3(0.0, 0.3, 0.0), 9.0, 18.0)
	# One play-zoom frame holding every site, so "can a player see the district's landmarks and still
	# read the road and the build cues" is answered at the size the game is actually played.
	var centroid := Vector3.ZERO
	for inst: ObjectiveInstance in obj.objectives:
		centroid += _HexMath.hex_to_world(inst.hex, 0.0)
	centroid /= float(obj.objectives.size())
	await _shoot(cam, "sites_playzoom", centroid + Vector3(0.0, 0.3, 0.0), 18.0, 34.0)


## The seam to shoot: by default the nearest boundary that can WEAR props (`_wears_wanted_prop`), or — when
## `SEAM_WANT_ID` is set — the nearest boundary whose ground actually RESOLVES to that archetype, so a pair
## this seed does not happen to put nearest the Sanctum can still be looked at.
##
## Falling back to the nearest boundary keeps the pre-seam behaviour if a run declares no seam props.
func _nearest_seam(dm: DistrictMap, reveal: RevealField, grid: HexGrid, pgen: PathGenerator) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d: int = 1 << 30
	var found: bool = false
	var best_props := Vector2i.ZERO
	var best_props_d: int = 1 << 30
	var found_props: bool = false
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			var h := Vector2i(q, r)
			if not reveal.is_revealed(h) or not dm.is_boundary(h) or dm.is_core(h):
				continue
			var d: int = _HexMath.hex_distance(h, Vector2i.ZERO)
			if d < best_d:
				best_d = d
				best = h
				found = true
			if d >= best_props_d:
				continue
			if _wears_wanted_prop(dm, reveal, h, grid, pgen):
				best_props_d = d
				best_props = h
				found_props = true
	if found_props:
		return best_props
	return best if found else Vector2i(14, -6)


## True when this boundary hex is one the seam channel will decorate — and, when `SEAM_WANT_ID` is set,
## specifically with THAT archetype. Read through the same resolution the terrain uses, so this cannot
## disagree with what the world draws.
func _wears_wanted_prop(dm: DistrictMap, reveal: RevealField, hex: Vector2i, grid: HexGrid, pgen: PathGenerator) -> bool:
	if not _wears_seam_props(dm, hex):
		return false
	if SEAM_WANT_ID.is_empty():
		return true
	var drawn: BiomeData = _TerrainView.resolve_display_biome_for_hex(
		hex, dm, _BiomeLibrary.get_default_biome()
	)
	var resolved: String = _TerrainView.resolve_archetype_for_hex(
		hex, grid, pgen, dm, reveal, _BiomeLibrary.get_default_biome(), drawn
	)
	return resolved == SEAM_WANT_ID

## True when a hex's DRAWN biome would actually put a seam prop on THIS boundary — i.e. it declares seam
## props at all (either list) and the neighbour it faces is not one it has declined.
##
## Checking the neighbour matters more than it looks: on this seed the nearest city boundary faces the
## GREENBELT, which the city deliberately names no pair for (those pairs are deferred), so a seam frame
## taken there shows the channel working correctly and proves nothing. Read through the same resolution
## the terrain uses, so this cannot disagree with what the world draws.
func _wears_seam_props(dm: DistrictMap, hex: Vector2i) -> bool:
	var b: BiomeData = _TerrainView.resolve_display_biome_for_hex(
		hex, dm, _BiomeLibrary.get_default_biome()
	)
	if b == null or not b.has_seam_props():
		return false
	if b.seam_pair_archetypes.is_empty():
		return true
	var nb: String = dm.neighbour_district_id(hex)
	if b.seam_pair_archetypes.has(nb):
		return not String(b.seam_pair_archetypes[nb]).is_empty()
	return not b.seam_archetypes.is_empty()


## The numbers behind the pixels: which districts the run has mapped, and how much of each. A capture
## of a map that is 99% one district argues nothing, and this is how a reader tells.
func _report(dm: DistrictMap, reveal: RevealField, pgen: PathGenerator, seam: Vector2i) -> void:
	var counts: Dictionary = {}
	var revealed: int = 0
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			var h := Vector2i(q, r)
			if not reveal.is_revealed(h):
				continue
			revealed += 1
			var id: String = dm.district_id_at(h)
			counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array[String] = []
	for id: String in counts.keys():
		parts.append("%s=%d" % [id, int(counts[id])])
	parts.sort()
	print("[%s] seed=%d growths=%d lanes=%d path_hexes=%d" % [
		BUILD_TAG, RUN_SEED, GROWTHS, pgen.lanes.size(), pgen.get_all_path_hexes().size()])
	print("[%s] mapped hexes=%d  %s" % [BUILD_TAG, revealed, ", ".join(parts)])
	print("[%s] nearest seam %s is %d hexes from the Sanctum" % [
		BUILD_TAG, str(seam), _HexMath.hex_distance(seam, Vector2i.ZERO)])


func _shoot(cam: Camera3D, tag: String, look: Vector3, size: float, dist: float) -> void:
	cam.size = size
	cam.position = look + VIEW_DIR * dist
	cam.look_at(look, Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(OUT_DIR + "%s_%s.png" % [BUILD_TAG, tag])
	img.save_png(path)
	print("[%s] %s -> %s" % [BUILD_TAG, tag, _stats(img)])


## Mean colour of the non-background pixels: enough to see at a glance that two shots are lit the same
## way and that a palette change actually moved the pixels.
func _stats(img: Image) -> String:
	var sum := Vector3.ZERO
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.r + c.g + c.b <= 0.05:
				continue
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return "no model pixels"
	var mean: Vector3 = sum / float(n)
	return "px=%d mean RGB=(%.3f,%.3f,%.3f)" % [n, mean.x, mean.y, mean.z]


func _apply_game_lighting() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	# Instantiated but NEVER added to the tree, so no gameplay _ready fires.
	var probe: Node = packed.instantiate()
	var we := probe.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dl := probe.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if we != null and we.environment != null:
		var env: Environment = (we.environment as Environment).duplicate() as Environment
		var holder := WorldEnvironment.new()
		holder.environment = env
		add_child(holder)
		print("[lighting] ambient=%s e=%.2f tonemap=%d" % [
			str(env.ambient_light_color), env.ambient_light_energy, env.tonemap_mode])
	if dl != null:
		var key := DirectionalLight3D.new()
		key.transform = dl.transform
		key.light_color = dl.light_color
		key.light_energy = dl.light_energy
		key.shadow_enabled = true
		add_child(key)
		print("[lighting] key=%s e=%.2f" % [str(dl.light_color), dl.light_energy])
	probe.free()
