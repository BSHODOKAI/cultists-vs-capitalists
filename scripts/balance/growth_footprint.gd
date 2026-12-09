## GrowthFootprint
##
## Measurement harness for the multi-biome groundwork: how big does a run's TERRITORY actually get,
## and how fast does its frontier travel? A district field has to be sized against these numbers, not
## against taste and not against path length — the path deliberately coils (S-hook walk modes plus a
## loop-back score term), so its LENGTH and its FOOTPRINT are very different quantities.
##
## Driven exactly as `GameState` drives growth (`preview_next_extension(boss_wave)` -> `commit_extension`),
## one main-lane extension or fork per boss wave, with no towers placed. The only thing this harness
## does NOT reproduce is tower condemnation pressure near the spawn end — a real run carpets the map
## with towers, which pushes routes around. That makes these figures the OPTIMISTIC footprint.
##
## Usage (from a Node-based test, a debug panel, or `execute_script`):
##   var probe := GrowthFootprint.new()
##   var report: Dictionary = probe.run_suite([1, 7, 12345], 20)
##   print(report["markdown"])
class_name GrowthFootprint
extends RefCounted

const _PathGen = preload("res://scripts/path/path_generator.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")

## The initial path length `GameState` passes at run setup.
const INITIAL_PATH_LENGTH: int = 18
## Boss wave interval: growth is committed once per boss wave from FIRST_BOSS_WAVE.
const BOSS_INTERVAL: int = 5
const FIRST_BOSS_WAVE: int = 10

## Candidate district spacings (Voronoi site-to-site hex distance) to report crossings for. A
## boundary sits roughly halfway between two sites, so a core of radius ~half the spacing is where
## the first district change would land.
const CANDIDATE_SPACINGS: Array[int] = [16, 20, 24, 30, 38, 48]

## When true, the build zone is occupied by towers after each growth — from the SPAWN END backwards,
## and growing with the wave (`wave * towers_per_wave` up to [member carpet_cap]) so the board ramps
## the way a real run's does: a handful of towers at wave 10, a full carpet by wave 100. Towers
## matter TWICE here: they block the clean growth route (so the search falls back to condemnation),
## and a blocked NEAR ground is what forces growth to head outward instead of coiling back on itself.
var carpet_towers: bool = false
## Towers added per wave of the ramped carpet (a real run carpeted ~198 towers across a long run).
var towers_per_wave: int = 2
## Upper bound on towers placed.
var carpet_cap: int = 220


## Runs [param max_boss_waves] boss waves for every seed and returns the report.
## `report["markdown"]` is the human table, `report["summary"]` the aggregate, and
## `report["per_seed"]` the per-wave samples (each an Array[Dictionary]).
func run_suite(seeds: Array, max_boss_waves: int = 20) -> Dictionary:
	var per_seed: Array = []
	for seed_val: int in seeds:
		per_seed.append(_run_one(seed_val, max_boss_waves))
	var summary: Dictionary = _summarise(per_seed, max_boss_waves)
	return {
		"markdown": _render(seeds, per_seed, summary, max_boss_waves),
		"summary": summary,
		"per_seed": per_seed,
	}


## One seed's growth series: one sample per boss wave.
##
## Commits are counted as growth only when they actually ADD hexes. A commit can succeed as a
## "skip_growth" relaxation (the search found no legal route), which is exactly the failure this
## harness exists to measure.
func _run_one(run_seed: int, max_boss_waves: int) -> Array:
	var grid := _HexGrid.new(run_seed)
	var gen := _PathGen.new(run_seed, grid)
	gen.generate_initial_path(Vector2i.ZERO, INITIAL_PATH_LENGTH)
	if carpet_towers:
		_carpet(gen, grid, FIRST_BOSS_WAVE)

	var samples: Array = []
	samples.append(_sample(gen, grid, FIRST_BOSS_WAVE - BOSS_INTERVAL, false, 0, true))

	for boss_i in range(max_boss_waves):
		var boss_wave: int = FIRST_BOSS_WAVE + boss_i * BOSS_INTERVAL
		var hexes_before: int = gen.get_all_path_hexes().size()
		gen.current_wave = boss_wave
		var preview: Dictionary = gen.preview_next_extension(boss_wave)
		var is_fork: bool = bool(preview.get("is_fork", false))
		var committed: Dictionary = gen.commit_extension()
		var lane_id: int = int(committed.get("lane_id", 0))
		# A condemning growth crushes the towers it routed through -- `GameState._commit_growth_and_crush`
		# does this against TowerSystem; at the grid level it is `remove_tower`.
		for h: Vector2i in (committed.get("condemned_hexes", []) as Array):
			gen.remove_tower(h as Vector2i)
		var grew: bool = gen.get_all_path_hexes().size() > hexes_before
		if carpet_towers and grew:
			_carpet(gen, grid, boss_wave)
		samples.append(_sample(gen, grid, boss_wave, is_fork, lane_id, grew))
	return samples


## Occupies legal build-zone hexes around the committed road, up to the wave's tower budget, walking
## from the SPAWN END backwards (that is where enemies enter, so that is where a player's towers
## thicken first).
func _carpet(gen: PathGenerator, grid: HexGrid, wave: int) -> void:
	var budget: int = mini(carpet_cap, wave * towers_per_wave)
	var placed: int = grid.get_tower_hexes().size()
	if placed >= budget:
		return
	var path: Array[Vector2i] = gen.get_all_path_hexes()
	var seen: Dictionary = {}
	for i in range(path.size() - 1, -1, -1):
		for off: Vector2i in _HexGrid.get_disk_2_offsets():
			if placed >= budget:
				return
			var h: Vector2i = path[i] + off
			if seen.has(h):
				continue
			seen[h] = true
			if gen.place_tower(h):
				placed += 1


## One measurement point, read off the generator and the grid.
##
## Geometry is measured PER LANE, because a fork lane does NOT start at the frontier: it branches off
## lane 0 near the Sanctum (`FORK_MAX_JOIN_INDEX`) and extends outward from there. So the newest
## lane's spawn end is often CLOSER to home than the main lane's, and "the frontier" as a single
## number is meaningless once a run has forked. What matters for district sizing is the run's REACH:
## the farthest spawn end of any lane, i.e. the outermost ground the road has touched.
func _sample(gen: PathGenerator, grid: HexGrid, wave: int, is_fork: bool, lane_id: int, grew: bool) -> Dictionary:
	var lanes: Array = gen.lanes
	var lane_dists: Array[int] = []
	var newest_lane: int = lanes.size() - 1
	# A fork lane's JOIN INDEX is how far along the existing road its branch leaves lane 0. Only a
	# fork lane has one: comparing lane 0 with itself returns its whole length, which reads as a
	# huge join index and is meaningless.
	var newest_join: int = 0
	var main_spawn: Vector2i = Vector2i.ZERO
	var farthest_spawn: Vector2i = Vector2i.ZERO
	var max_dist: int = 0
	for lid in range(lanes.size()):
		var lane: Array = lanes[lid]
		if lane.is_empty():
			continue
		var spawn_hex: Vector2i = lane[lane.size() - 1]
		var d: int = _HexGrid.hex_distance(spawn_hex, Vector2i.ZERO)
		lane_dists.append(d)
		if lid == 0:
			main_spawn = spawn_hex
		if d > max_dist:
			max_dist = d
			farthest_spawn = spawn_hex
		if lid == newest_lane and lid > 0:
			newest_join = _shared_prefix_length(lanes[0] as Array, lane)

	var min_q: int = int(gen.get("_min_q"))
	var max_q: int = int(gen.get("_max_q"))
	var min_r: int = int(gen.get("_min_r"))
	var max_r: int = int(gen.get("_max_r"))
	var centroid := gen._bounding_center()
	var main_dist: int = _HexGrid.hex_distance(main_spawn, Vector2i.ZERO)
	var max_drift: float = gen.max_drift_factor * gen._average_extension_length()

	var path_chunks: Dictionary = {}
	for h: Vector2i in gen.get_all_path_hexes():
		path_chunks[grid.hex_to_chunk(h)] = true

	return {
		"wave": wave,
		"is_fork": is_fork,
		"grew": grew,
		"lane_id": lane_id,
		"lane_count": lanes.size(),
		"lane_dists": lane_dists,
		"newest_join_index": newest_join,
		"total_path_hexes": gen.get_all_path_hexes().size(),
		"main_lane_length": (lanes[0] as Array).size() if not lanes.is_empty() else 0,
		"bbox_w": max_q - min_q + 1,
		"bbox_h": max_r - min_r + 1,
		"main_dist": main_dist,
		"max_dist": max_dist,
		"centroid_dist": _HexGrid.hex_distance_to_point(farthest_spawn, centroid),
		"max_drift": max_drift,
		"drift_penalised": _HexGrid.hex_distance_to_point(farthest_spawn, centroid) > max_drift,
		"path_chunks": path_chunks.size(),
		"loaded_chunks": grid.get_loaded_chunks().size(),
		"relaxations": (gen.relaxation_logs as Array).size(),
		"errors": (gen.error_logs as Array).size(),
	}


## Length of the prefix two lanes share: for a fork lane this is its JOIN INDEX, i.e. how far along
## the existing road the branch leaves it.
func _shared_prefix_length(a: Array, b: Array) -> int:
	var n: int = mini(a.size(), b.size())
	var i: int = 0
	while i < n and a[i] == b[i]:
		i += 1
	return i


## Aggregates the per-seed series into the numbers the district spacing is chosen from.
func _summarise(per_seed: Array, max_boss_waves: int) -> Dictionary:
	var main_by_wave: Dictionary = {}
	var reach_by_wave: Dictionary = {}
	var centroid_by_wave: Dictionary = {}
	var drift_events: int = 0
	var fork_count: int = 0
	var relaxations: int = 0
	var errors: int = 0
	var final_chunks: int = 0
	var final_bbox: int = 0
	var max_join: int = 0
	var stalled_growths: int = 0
	var seeds_stalled: int = 0
	var first_stall_waves: Array = []
	var stall_by_wave: Dictionary = {}

	for series: Array in per_seed:
		var first_stall: int = -1
		for s: Dictionary in series:
			var w: int = int(s["wave"])
			main_by_wave[w] = int(main_by_wave.get(w, 0)) + int(s["main_dist"])
			reach_by_wave[w] = int(reach_by_wave.get(w, 0)) + int(s["max_dist"])
			centroid_by_wave[w] = float(centroid_by_wave.get(w, 0.0)) + float(s["centroid_dist"])
			if bool(s["drift_penalised"]):
				drift_events += 1
			if bool(s["is_fork"]):
				fork_count += 1
			max_join = maxi(max_join, int(s["newest_join_index"]))
			relaxations = maxi(relaxations, int(s["relaxations"]))
			# error_logs is cumulative per generator, so the MAX is the count for the run.
			errors = maxi(errors, int(s["errors"]))
			if w >= FIRST_BOSS_WAVE and not bool(s["grew"]):
				stalled_growths += 1
				stall_by_wave[w] = int(stall_by_wave.get(w, 0)) + 1
				if first_stall < 0:
					first_stall = w
		if first_stall >= 0:
			seeds_stalled += 1
			first_stall_waves.append(first_stall)
		if not series.is_empty():
			var last: Dictionary = series[series.size() - 1]
			final_chunks += int(last["path_chunks"])
			final_bbox += maxi(int(last["bbox_w"]), int(last["bbox_h"]))

	var n: float = float(maxi(1, per_seed.size()))
	var mean_main: Dictionary = {}
	var mean_reach: Dictionary = {}
	var mean_centroid: Dictionary = {}
	for w: int in main_by_wave.keys():
		mean_main[w] = float(main_by_wave[w]) / n
		mean_reach[w] = float(reach_by_wave[w]) / n
		mean_centroid[w] = float(centroid_by_wave[w]) / n

	return {
		"seeds": per_seed.size(),
		"max_boss_waves": max_boss_waves,
		"carpet_towers": carpet_towers,
		"stall_by_wave": stall_by_wave,
		"stalled_growths": stalled_growths,
		"seeds_stalled": seeds_stalled,
		"first_stall_waves": first_stall_waves,
		"mean_first_stall_wave": _mean_ints(first_stall_waves),
		"mean_main_by_wave": mean_main,
		"mean_reach_by_wave": mean_reach,
		"mean_centroid_dist_by_wave": mean_centroid,
		# How much outward travel one growth buys, in the middle of a run. This is what converts
		# "a boundary is N hexes away" into "that is M boss waves from now".
		"main_travel_per_growth": _travel_per_growth(mean_main),
		"reach_travel_per_growth": _travel_per_growth(mean_reach),
		"drift_penalised_samples": drift_events,
		"forks_committed": fork_count,
		"max_newest_join_index": max_join,
		"max_relaxations": relaxations,
		"errors": errors,
		"mean_final_path_chunks": float(final_chunks) / n,
		"mean_final_bbox_across": float(final_bbox) / n,
		"crossings_main": _crossing_table(mean_main, max_boss_waves),
		"crossings_reach": _crossing_table(mean_reach, max_boss_waves),
	}


## Mean of an int array, or -1 when empty (so "nobody stalled" is distinguishable from "stalled at 0").
func _mean_ints(values: Array) -> float:
	if values.is_empty():
		return -1.0
	var total: int = 0
	for v: int in values:
		total += v
	return float(total) / float(values.size())


## Mean hexes of outward travel per growth between waves 25 and 75.
func _travel_per_growth(means: Dictionary) -> float:
	var mid_waves: Array = [25, 50, 75]
	var total: float = 0.0
	var count: int = 0
	var prev_w: int = 0
	for w: int in mid_waves:
		if means.has(w) and means.has(prev_w):
			total += (float(means[w]) - float(means[prev_w])) / float((w - prev_w) / BOSS_INTERVAL)
			count += 1
		prev_w = w
	return total / float(count) if count > 0 else 0.0


## For each candidate lattice spacing, the first boss wave at which the distance is far enough out to
## have changed district. `boundary_at` is taken as half the spacing — the worst case, where the
## Sanctum sits a full half-pitch from the neighbouring site.
func _crossing_table(means: Dictionary, max_boss_waves: int) -> Array:
	var out: Array = []
	for spacing: int in CANDIDATE_SPACINGS:
		var threshold: float = float(spacing) * 0.5
		var crossing_wave: int = -1
		for boss_i in range(max_boss_waves):
			var w: int = FIRST_BOSS_WAVE + boss_i * BOSS_INTERVAL
			if means.has(w) and float(means[w]) >= threshold:
				crossing_wave = w
				break
		out.append({
			"spacing": spacing,
			"boundary_at": threshold,
			"first_crossing_wave": crossing_wave,
		})
	return out


func _render(seeds: Array, per_seed: Array, summary: Dictionary, max_boss_waves: int) -> String:
	var lines: Array[String] = []
	lines.append("# Growth footprint — %d seeds, %d boss waves" % [seeds.size(), max_boss_waves])
	lines.append("")
	lines.append("Seeds: %s" % str(seeds))
	lines.append("")
	lines.append("Board: **%s**" % ("tower-carpeted build zone (condemnation available)" if bool(summary["carpet_towers"]) else "empty map (no towers, no condemnation)"))
	lines.append("")
	lines.append("`main` = lane 0's spawn hex distance from the Sanctum; `reach` = the farthest spawn end")
	lines.append("of any lane (a fork lane branches near home and extends outward, so it often out-reaches")
	lines.append("the main lane). Distances are in hexes. `stalls` counts the seeds whose commit added")
	lines.append("NO hexes this wave — the growth search found no legal route at all.")
	lines.append("")
	lines.append("| wave | main | reach | reach→centroid | drift cap | lanes | join | path hexes | path chunks | stalls |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|")
	var mean_main: Dictionary = summary["mean_main_by_wave"]
	var mean_reach: Dictionary = summary["mean_reach_by_wave"]
	var mean_centroid: Dictionary = summary["mean_centroid_dist_by_wave"]
	var stall_by_wave: Dictionary = summary["stall_by_wave"]
	for boss_i in range(max_boss_waves):
		var w: int = FIRST_BOSS_WAVE + boss_i * BOSS_INTERVAL
		# Size figures (lanes/hexes/chunks/join) come from the FIRST seed's series for that wave.
		var sample: Dictionary = {}
		for s: Dictionary in (per_seed[0] as Array):
			if int(s["wave"]) == w:
				sample = s
				break
		if sample.is_empty():
			continue
		lines.append("| %d | %.1f | %.1f | %.1f | %.1f | %d | %d | %d | %d | %d |" % [
			w,
			float(mean_main.get(w, 0.0)),
			float(mean_reach.get(w, 0.0)),
			float(mean_centroid.get(w, 0.0)),
			float(sample["max_drift"]),
			int(sample["lane_count"]),
			int(sample["newest_join_index"]),
			int(sample["total_path_hexes"]),
			int(sample["path_chunks"]),
			int(stall_by_wave.get(w, 0)),
		])
	lines.append("")
	lines.append("## Sizing")
	lines.append("")
	lines.append("- main-lane travel per growth (waves 25→75): **%.2f hexes**" % float(summary["main_travel_per_growth"]))
	lines.append("- reach travel per growth (waves 25→75): **%.2f hexes**" % float(summary["reach_travel_per_growth"]))
	lines.append("- samples where the drift cap is exceeded: **%d**" % int(summary["drift_penalised_samples"]))
	lines.append("- forks committed (all seeds): **%d**; highest fork join index: **%d**" % [
		int(summary["forks_committed"]), int(summary["max_newest_join_index"]),
	])
	lines.append("- max relaxations seen: **%d**; worst error-log length: **%d**" % [
		int(summary["max_relaxations"]), int(summary["errors"]),
	])
	lines.append("- **stalled growths: %d** across **%d of %d seeds**; mean first stall wave: **%s**" % [
		int(summary["stalled_growths"]),
		int(summary["seeds_stalled"]),
		int(summary["seeds"]),
		"n/a" if float(summary["mean_first_stall_wave"]) < 0.0 else "%.0f" % float(summary["mean_first_stall_wave"]),
	])
	lines.append("- mean pinned path chunks at the last wave: **%.1f**" % float(summary["mean_final_path_chunks"]))
	lines.append("- mean final bbox across: **%.1f hexes**" % float(summary["mean_final_bbox_across"]))
	lines.append("")
	lines.append("| spacing | boundary at | first crossing (main) | first crossing (reach) |")
	lines.append("|---|---|---|---|")
	var reach_rows: Array = summary["crossings_reach"]
	for i in range((summary["crossings_main"] as Array).size()):
		var row: Dictionary = (summary["crossings_main"] as Array)[i]
		var cw: int = int(row["first_crossing_wave"])
		var rw: int = int((reach_rows[i] as Dictionary)["first_crossing_wave"])
		lines.append("| %d | %.0f | %s | %s |" % [
			int(row["spacing"]),
			float(row["boundary_at"]),
			"never" if cw < 0 else str(cw),
			"never" if rw < 0 else str(rw),
		])
	return "\n".join(lines)
