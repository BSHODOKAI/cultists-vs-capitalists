## PlaytestRecorder
##
## Coordinates playtest telemetry for Cultists vs. Capitalists:
##   1. Persists full deterministic command logs, wave-by-wave strategy digests,
##      and Director feedback profiles to `user://playtest_logs/*.json`.
##   2. Streams compact, structured telemetry events (`run_started`, `wave_completed`,
##      `boss_outcome`, `reckoning_triggered`, `run_ended`) to the `ZivaAnalytics`
##      autoload during live play while suppressing network telemetry during
##      headless test suites, bot simulations, and deterministic replays.
##   3. Persists the optional Playtester Handle (`user://playtest_profile.cfg`)
##      and provides 1-click clipboard export for GameOverScreen / InGameMenu.
class_name PlaytestRecorder
extends Node

const LOG_DIR: String = "user://playtest_logs"
const PROFILE_CFG_PATH: String = "user://playtest_profile.cfg"
const MAX_DIGEST_CHARS: int = 1500
const SCHEMA_VERSION: int = 1

var _gs: Node = null
var current_run_id: String = ""
var started_at_utc: String = ""
var started_msec: int = 0
var peak_corruption: int = 0
var reckonings_triggered: int = 0
var rites_drawn_count: int = 0
## Doctrines sworn this run, and how many intermissions a waiting draft had to be reminded about.
## The first Phase C playtest showed exactly why both are needed: a draft opened at w25 and was
## never taken, and the collector was blind to it -- the finding had to be read out of the raw log.
var doctrines_taken_count: int = 0
var doctrine_draft_reminders: int = 0
## THE GRID (Rigged 2.0): how many LOAD SHEDDING outages the run actually suffered, and the
## biggest overage a sealed call carried -- how hard the Scrap path's own collector bit.
var load_sheddings: int = 0
var peak_grid_overage: int = 0
## Highest Rogue Entity level seen this run (at a settlement call or a pack's spawn). The level is
## written down per settlement, so the run's PEAK is the number that says how steep the packs got.
var peak_rogue_level: int = 0
var last_saved_log_path: String = ""
var _run_finalized: bool = false
var _boss_spawn_time_s: float = 0.0

## Testing / inspection hook: records every analytics event emitted by this recorder
## in memory (`Array[Dictionary]` of `{"name": event_name, "props": props}`).
var recorded_analytics_events: Array[Dictionary] = []
## When true, forces analytics tracking into `recorded_analytics_events` even in headless tests.
var force_enable_in_tests: bool = false


func bind_to_game_state(gs: Node) -> void:
	if _gs == gs and _gs != null:
		return
	_gs = gs
	if _gs == null:
		return

	var saved_handle: String = load_playtester_handle()
	if not saved_handle.is_empty():
		_gs.set("playtester_handle", saved_handle)
		_identify_analytics_player(saved_handle)

	if not _gs.is_connected("state_changed", _on_state_changed):
		_gs.connect("state_changed", _on_state_changed)
	if not _gs.is_connected("wave_started", _on_wave_started):
		_gs.connect("wave_started", _on_wave_started)
	if not _gs.is_connected("wave_strategy_evaluated", _on_wave_strategy_evaluated):
		_gs.connect("wave_strategy_evaluated", _on_wave_strategy_evaluated)
	if not _gs.is_connected("boss_killed", _on_boss_killed):
		_gs.connect("boss_killed", _on_boss_killed)
	if not _gs.is_connected("boss_leaked", _on_boss_leaked):
		_gs.connect("boss_leaked", _on_boss_leaked)
	if not _gs.is_connected("reckoning_started", _on_reckoning_started):
		_gs.connect("reckoning_started", _on_reckoning_started)
	if not _gs.is_connected("corruption_changed", _on_corruption_changed):
		_gs.connect("corruption_changed", _on_corruption_changed)
	if not _gs.is_connected("settlement_called", _on_settlement_called):
		_gs.connect("settlement_called", _on_settlement_called)
	if _gs.has_signal("load_shedding_called") and not _gs.is_connected("load_shedding_called", _on_grid_overdrawn_called):
		_gs.connect("load_shedding_called", _on_grid_overdrawn_called)
	if _gs.has_signal("load_shedding_started") and not _gs.is_connected("load_shedding_started", _on_load_shedding_started):
		_gs.connect("load_shedding_started", _on_load_shedding_started)
	if not _gs.is_connected("rites_changed", _on_rites_changed):
		_gs.connect("rites_changed", _on_rites_changed)
	if _gs.has_signal("doctrine_draft_opened") and not _gs.is_connected("doctrine_draft_opened", _on_doctrine_draft_opened):
		_gs.connect("doctrine_draft_opened", _on_doctrine_draft_opened)
	if _gs.has_signal("doctrine_draft_reminder") and not _gs.is_connected("doctrine_draft_reminder", _on_doctrine_draft_reminder):
		_gs.connect("doctrine_draft_reminder", _on_doctrine_draft_reminder)
	if _gs.has_signal("doctrine_taken") and not _gs.is_connected("doctrine_taken", _on_doctrine_taken):
		_gs.connect("doctrine_taken", _on_doctrine_taken)
	if not _gs.is_connected("loss_report_ready", _on_loss_report_ready):
		_gs.connect("loss_report_ready", _on_loss_report_ready)
	if not _gs.is_connected("run_about_to_restart", _on_run_about_to_restart):
		_gs.connect("run_about_to_restart", _on_run_about_to_restart)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		finalize_active_run("window_close")


# --- Playtester Handle Profile -----------------------------------------------

static func load_playtester_handle() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE_CFG_PATH) != OK:
		return ""
	return String(cfg.get_value("playtester", "handle", "")).strip_edges()


func set_playtester_handle(handle: String) -> void:
	var clean: String = handle.strip_edges().left(48)
	var cfg := ConfigFile.new()
	cfg.load(PROFILE_CFG_PATH)
	cfg.set_value("playtester", "handle", clean)
	cfg.save(PROFILE_CFG_PATH)
	if _gs != null:
		_gs.set("playtester_handle", clean)
	if not clean.is_empty():
		_identify_analytics_player(clean)


func _identify_analytics_player(handle: String) -> void:
	if handle.is_empty() or not _should_emit_analytics():
		return
	var za: Node = _get_ziva_analytics()
	if za != null and za.has_method("identify"):
		za.call("identify", handle, {
			"debug_build": OS.is_debug_build(),
		})
	var mirror: Node = _get_analytics_mirror()
	if mirror != null and mirror.has_method("identify"):
		mirror.call("identify", handle, {
			"debug_build": OS.is_debug_build(),
		})


# --- Run Lifecycle & Signal Handlers -----------------------------------------

func on_new_run_initialized() -> void:
	if _gs == null:
		return
	var dt: String = Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "").replace("T", "_")
	var seed_val: int = int(_gs.get("run_seed"))
	current_run_id = "%s_s%d" % [dt, seed_val]
	started_at_utc = Time.get_datetime_string_from_system(true)
	started_msec = Time.get_ticks_msec()
	peak_corruption = int(_gs.get("corruption"))
	reckonings_triggered = 0
	rites_drawn_count = 0
	doctrines_taken_count = 0
	doctrine_draft_reminders = 0
	load_sheddings = 0
	peak_grid_overage = 0
	_run_finalized = false
	_boss_spawn_time_s = 0.0

	_track_event("run_started", {
		"run_id": current_run_id,
		"seed": seed_val,
		"biome": String(_gs.get("active_biome_id")),
		"playtester": String(_gs.get("playtester_handle")),
		"debug_tainted": bool(_gs.get("debug_tainted")),
	})


func _on_state_changed(old_state: int, new_state: int) -> void:
	# RUN_SETUP (0) -> INTERMISSION (1) at wave 0 marks a freshly initialized run
	if old_state == 0 and new_state == 1 and _gs != null and int(_gs.get("current_wave")) == 0:
		on_new_run_initialized()


func _on_wave_started(_wave_number: int) -> void:
	if current_run_id.is_empty():
		on_new_run_initialized()
	_boss_spawn_time_s = 0.0


func _on_corruption_changed(new_corruption: int) -> void:
	if new_corruption > peak_corruption:
		peak_corruption = new_corruption


func _on_rites_changed(_rites: int, _attention: int) -> void:
	# `rites_changed` fires on SPENDS as well as draws, so it must never be counted as if every
	# emission were a draw (that inflated this number). Sync from the authoritative total instead.
	rites_drawn_count = _rites_drawn_total()


## The authoritative number of Rites DRAWN this run, straight from the system (never the signal
## count). Falls back to the counter when there is no run wired up yet.
func _rites_drawn_total() -> int:
	var tsys: TowerSystem = null
	if _gs != null:
		tsys = _gs.get("tower_system") as TowerSystem
	return tsys.rites_drawn_total if tsys != null else rites_drawn_count


## Meter settlements this run (Ledger reckonings excluded) -- the cycle counter for the run meta.
func _meter_settlements() -> int:
	var tsys: TowerSystem = null
	if _gs != null:
		tsys = _gs.get("tower_system") as TowerSystem
	return tsys.meter_settlements() if tsys != null else 0


## Ledger reckonings this run -- a different creditor from the meter's cycle.
func _ledger_reckonings() -> int:
	var tsys: TowerSystem = null
	if _gs != null:
		tsys = _gs.get("tower_system") as TowerSystem
	return tsys.ledger_reckonings if tsys != null else 0


func _leveling() -> UnitLeveling:
	var tsys: TowerSystem = null
	if _gs != null:
		tsys = _gs.get("tower_system") as TowerSystem
	return tsys.leveling if tsys != null else null


## The Rogue Entity level RIGHT NOW: kills banked since the last settlement (a pack's own severity
## is reported alongside it, never folded in).
func _rogue_level() -> int:
	var lev: UnitLeveling = _leveling()
	return lev.get_rogue_entity_level() if lev != null else 0


func _note_rogue_level() -> void:
	peak_rogue_level = maxi(peak_rogue_level, _rogue_level())


## Rogues killed across the WHOLE run. The cycle-scoped level is written down per settlement, so
## the running counter is the wrong number for the run meta -- this one is never written off.
func _rogues_killed() -> int:
	var lev: UnitLeveling = _leveling()
	return lev.rogue_entity_kills_total if lev != null else 0


## THE DEBT IS CALLED: the meter reached its ceiling and the pack is now SEALED, so this is the
## moment its numbers stop changing. Recorded here rather than at the collection because the
## promise is what the player was shown, and because a call that is never collected (run over)
## still froze one.
func _on_settlement_called(rogue_count: int, severity: int, leak_cost: int) -> void:
	if _gs == null:
		return
	_note_rogue_level()
	_track_event("settlement_called", {
		"run_id": current_run_id,
		"wave": int(_gs.get("current_wave")),
		"count": rogue_count,
		"severity": severity,
		"leak_cost": leak_cost,
		"corruption": int(_gs.get("corruption")),
		"rogue_level": _rogue_level(),
	})


func _on_reckoning_started(rogue_count: int, severity: int, leak_cost: int, _spawn_world_pos: Vector3, kind: String) -> void:
	reckonings_triggered += 1
	if _gs == null:
		return
	_note_rogue_level()
	_track_event("reckoning_triggered", {
		"run_id": current_run_id,
		"wave": int(_gs.get("current_wave")),
		"kind": kind,
		"rogue_count": rogue_count,
		"severity": severity,
		"leak_cost": leak_cost,
		"corruption": int(_gs.get("corruption")),
	})


## OVERDRAWN: THE GRID's block tripped and the call is sealed (collected on the next clean wave).
func _on_grid_overdrawn_called(overage: int, next_wave: int) -> void:
	if _gs == null:
		return
	peak_grid_overage = maxi(peak_grid_overage, overage)
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem
	_track_event("grid_overdrawn_called", {
		"run_id": current_run_id,
		"wave": int(_gs.get("current_wave")),
		"overage": overage,
		"next_wave": next_wave,
		"draw": int(tsys.power_grid.last_draw) if tsys != null and tsys.power_grid != null else 0,
		"capacity": int(tsys.power_grid.last_capacity) if tsys != null and tsys.power_grid != null else 0,
	})


## LOAD SHEDDING: the outage itself -- how many rigs went dark.
func _on_load_shedding_started(wave_number: int) -> void:
	load_sheddings += 1
	if _gs == null:
		return
	var rigs: int = 0
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem
	if tsys != null:
		for t: TowerInstance in tsys.towers.values():
			if t.is_rigged():
				rigs += 1
	_track_event("load_shedding_started", {
		"run_id": current_run_id,
		"wave": wave_number,
		"rigs": rigs,
	})


## DOCTRINES -- the run-long draft loop. Without these hooks the collector cannot tell whether the
## progression is engaged at all: the first Phase C run's draft was invisible to the dashboard and
## had to be forensically extracted from the raw run log. `doctrine_draft_reminder` is the
## missability signal -- one per intermission while a draft waits, so "left face-up for 22 waves"
## becomes a number in the data instead of a post-mortem story.
func _on_doctrine_draft_opened(options: Array) -> void:
	if _gs == null:
		return
	_track_event("doctrine_draft_opened", {
		"run_id": current_run_id,
		"wave": int(_gs.get("current_wave")),
		"options": options.duplicate(),
	})


func _on_doctrine_draft_reminder(wave_number: int) -> void:
	doctrine_draft_reminders += 1
	if _gs == null:
		return
	_track_event("doctrine_draft_reminder", {
		"run_id": current_run_id,
		"wave": int(_gs.get("current_wave")),
		"upcoming_wave": wave_number,
	})


func _on_doctrine_taken(doctrine_id: String, owned_count: int) -> void:
	doctrines_taken_count += 1
	if _gs == null:
		return
	_track_event("doctrine_taken", {
		"run_id": current_run_id,
		"wave": int(_gs.get("current_wave")),
		"doctrine": doctrine_id,
		"owned": owned_count,
		"settlement_debt": _doctrine_debt(),
	})


func _doctrine_debt() -> int:
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem if _gs != null else null
	return tsys.get_doctrine_debt() if tsys != null else 0


func _on_wave_strategy_evaluated(wave_number: int, digest: Dictionary) -> void:
	if _gs == null:
		return
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem
	var dir: WaveDirector = _gs.get("director") as WaveDirector
	_track_event("wave_completed", {
		"run_id": current_run_id,
		"wave": wave_number,
		"interval": int(_gs.get("current_interval")),
		"faction": String(digest.get("faction", "")),
		"is_boss": bool(digest.get("is_boss", false)),
		"event_id": String(digest.get("event_id", "")),
		"duration_s": float(digest.get("duration_s", 0.0)),
		"kills": int(digest.get("kills", 0)),
		"leaks": int(digest.get("leaks", 0)),
		"lives_after": int(_gs.get("lives")),
		"offerings": int(_gs.get("offerings")),
		"scrap": int(_gs.get("scrap")),
		"corruption": int(_gs.get("corruption")),
		"rites": tsys.rites if tsys != null else 0,
		# Cycle state at wave end: differencing `settlements` across waves gives the run's CYCLE
		# LENGTH, `rite_debt` how deep the next collection is, and `settlement_pending` whether the
		# meter was already called during this wave (so the next one will collect it).
		"settlements": _meter_settlements(),
		"ledger_reckonings": _ledger_reckonings(),
		"rite_debt": tsys.rite_debt if tsys != null else 0,
		"settlement_pending": tsys.is_settlement_called() if tsys != null else false,
		"rubber_factor": snappedf(dir.rubber_factor, 0.01) if dir != null else 1.0,
		"tower_count": int(digest.get("tower_count", 0)),
		"branch_counts": digest.get("branch_counts", {}),
		"avg_kill_depth": float(digest.get("avg_kill_depth", 0.0)),
		"unscouted_attack_towers": int(digest.get("unscouted_attack_towers", 0)),
		"counters_spawned": int(digest.get("counters_spawned", 0)),
		"counters_leaked": int(digest.get("counters_leaked", 0)),
		"counter_abilities_fired": int(digest.get("counter_abilities_fired", 0)),
		"intermission_churn_ratio": float(digest.get("intermission_churn_ratio", 0.0)),
		"strategy_flags": digest.get("strategy_flags", []),
		# The ground the wave happened on. `district` is where the run's front stood at wave end, and
		# `district_operator` is the faction that ground prefers — so a run's faction history can be read
		# against the ground it was fought over rather than inferred from the map afterwards.
		"district": _front_district_id(),
		"district_operator": _front_district_operator(),
		"debug_tainted": bool(_gs.get("debug_tainted")),
	})


## The district the run's front is standing in, as `GameState` resolves it ("" when this run has no
## district field — a headless harness, or a replay of a run recorded before districts existed).
func _front_district_id() -> String:
	if _gs == null or not _gs.has_method("get_front_district_id"):
		return ""
	return String(_gs.call("get_front_district_id"))


## The faction that ground prefers — the same claim the director weighted its faction roll by, so a
## wave's faction can be read against the ground rather than assumed from it.
func _front_district_operator() -> String:
	var dir: WaveDirector = _gs.get("director") as WaveDirector if _gs != null else null
	if dir == null:
		return ""
	return dir.lane_operator(0)


## How much MAPPED ground each district had at the end of the run, `{ district_id: hex_count }`, or `{}`
## when the run had no district field (a headless harness, or a replay recorded before districts).
func _district_composition() -> Dictionary:
	if _gs == null or not _gs.has_method("get_district_composition"):
		return {}
	return _gs.call("get_district_composition") as Dictionary


func _on_boss_killed(wave_number: int) -> void:
	_emit_boss_outcome(wave_number, "killed")


func _on_boss_leaked(wave_number: int) -> void:
	_emit_boss_outcome(wave_number, "leaked")


func _emit_boss_outcome(wave_number: int, outcome: String) -> void:
	if _gs == null:
		return
	var roster: WaveRoster = _gs.get("locked_roster") as WaveRoster
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem
	var st: StrategyTracker = _gs.get("strategy_tracker") as StrategyTracker
	var boss_id: String = roster.boss_id if roster != null else ""
	var dur: float = snappedf(tsys.wave_elapsed_time - _boss_spawn_time_s, 0.01) if tsys != null else 0.0
	var ab_used: int = st._boss_abilities_used if st != null else 0
	_track_event("boss_outcome", {
		"run_id": current_run_id,
		"wave": wave_number,
		"boss_id": boss_id,
		"outcome": outcome,
		"duration_s": maxf(0.0, dur),
		"abilities_used": ab_used,
	})


func _on_loss_report_ready(report: LossReport) -> void:
	var reason: String = "game_over"
	if _gs != null:
		var ev_log: Array = _gs.get("event_log") as Array
		for i in range(ev_log.size() - 1, -1, -1):
			var e: Dictionary = ev_log[i] as Dictionary
			if String(e.get("event", "")) == "game_over":
				reason = String((e.get("payload", {}) as Dictionary).get("reason", "game_over"))
				break
	finalize_active_run(reason, report)


func _on_run_about_to_restart(_previous_wave: int) -> void:
	finalize_active_run("restart", null)


## Finalizes the current run (if not already finalized and if meaningful play occurred),
## writes the JSON log to `user://playtest_logs/`, and sends `run_ended` + `flush()`.
func finalize_active_run(outcome: String, report: LossReport = null) -> String:
	if _run_finalized or _gs == null:
		return last_saved_log_path
	if not has_meaningful_activity():
		return ""
	_run_finalized = true

	var st: StrategyTracker = _gs.get("strategy_tracker") as StrategyTracker
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem
	var fb: Dictionary = (
		st.get_director_feedback_profile(tsys)
		if st != null
		else {}
	)
	var cmd_log: Array = _gs.get("command_log") as Array
	var cmd_digest: String = build_compact_command_digest(cmd_log)
	var playtime_s: float = snappedf(float(Time.get_ticks_msec() - started_msec) / 1000.0, 0.1)

	var counts_by_type: Dictionary = {}
	if tsys != null:
		for t: TowerInstance in tsys.towers.values():
			if t != null:
				var tid: String = t.get_type_id()
				counts_by_type[tid] = int(counts_by_type.get(tid, 0)) + 1

	var fatal_unit: String = report.leaked_unit_id if report != null else ""
	var fatal_idx: int = report.leaked_path_index if report != null else -1
	var dmg_10s: Dictionary = report.damage_by_tower_type_last_10s if report != null else {}

	_track_event("run_ended", {
		"run_id": current_run_id,
		"seed": int(_gs.get("run_seed")),
		"playtester": String(_gs.get("playtester_handle")),
		"outcome": outcome,
		"reached_wave": int(_gs.get("current_wave")),
		"fatal_unit_id": fatal_unit,
		"fatal_path_index": fatal_idx,
		"playtime_s": maxf(0.0, playtime_s),
		"peak_corruption": peak_corruption,
		"rites_drawn": _rites_drawn_total(),
		"settlements": _meter_settlements(),
		"ledger_reckonings": _ledger_reckonings(),
		"rogues_killed": _rogues_killed(),
		"peak_rogue_level": peak_rogue_level,
		"reckonings": reckonings_triggered,
		"load_sheddings": load_sheddings,
		"peak_grid_overage": peak_grid_overage,
		"doctrines_taken": doctrines_taken_count,
		"doctrine_draft_reminders": doctrine_draft_reminders,
		"doctrine_debt": _doctrine_debt(),
		"debug_tainted": bool(_gs.get("debug_tainted")),
		"tower_counts_by_type": counts_by_type,
		# Which places the run actually reached, and how much of the map each one was. `district` on each
		# wave says where the front stood; this says what the run's world ended up made of, so a run's
		# faction and difficulty history can be read against the ground it happened on.
		"district_composition": _district_composition(),
		"front_district": _front_district_id(),
		"damage_last_10s": dmg_10s,
		"dominant_strategies": fb.get("dominant_strategies", []),
		"strategy_scores": fb.get("strategy_scores", {}),
		"command_digest": cmd_digest,
	})
	_flush_analytics()

	if _should_auto_save_disk_log():
		save_run_log_to_disk(outcome, report)
	return last_saved_log_path


## True when the player has either started at least wave 1 or issued commands beyond `start_run`.
func has_meaningful_activity() -> bool:
	if _gs == null:
		return false
	if int(_gs.get("current_wave")) >= 1:
		return true
	var cmd_log: Array = _gs.get("command_log") as Array
	return cmd_log.size() > 1


# --- Disk Persistence & Clipboard Export -------------------------------------

## Builds the complete JSON-serializable Dictionary for the current run.
func build_run_payload(outcome: String = "snapshot", report: LossReport = null) -> Dictionary:
	if _gs == null:
		return {}
	if current_run_id.is_empty():
		var seed_v: int = int(_gs.get("run_seed"))
		current_run_id = "run_s%d" % seed_v
	var tsys: TowerSystem = _gs.get("tower_system") as TowerSystem
	var st: StrategyTracker = _gs.get("strategy_tracker") as StrategyTracker
	var export_dict: Dictionary = _gs.call("export_command_log_dict") as Dictionary
	var cmd_log: Array = _gs.get("command_log") as Array
	var playtime_s: float = snappedf(float(Time.get_ticks_msec() - started_msec) / 1000.0, 0.1) if started_msec > 0 else 0.0

	var loss_rep: LossReport = report
	if loss_rep == null and tsys != null:
		loss_rep = tsys.last_loss_report

	return {
		"schema_version": SCHEMA_VERSION,
		"meta": {
			"run_id": current_run_id,
			"playtester_handle": String(_gs.get("playtester_handle")),
			"seed": int(_gs.get("run_seed")),
			"biome": String(_gs.get("active_biome_id")),
			"started_at_utc": started_at_utc,
			"ended_at_utc": Time.get_datetime_string_from_system(true),
			"duration_s": maxf(0.0, playtime_s),
			"outcome": outcome,
			"reached_wave": int(_gs.get("current_wave")),
			"total_ticks": int(export_dict.get("total_ticks", 0)),
			"debug_tainted": bool(_gs.get("debug_tainted")),
			"peak_corruption": peak_corruption,
			"rites_drawn": _rites_drawn_total(),
			"settlements": _meter_settlements(),
			"ledger_reckonings": _ledger_reckonings(),
			"rogues_killed": _rogues_killed(),
			"peak_rogue_level": peak_rogue_level,
			"reckonings": reckonings_triggered,
		},
		"command_digest": build_compact_command_digest(cmd_log),
		"strategy_summary": (
			GameStateNode.to_json_safe(st.get_director_feedback_profile(tsys))
			if st != null
			else {}
		),
		"wave_digests": (
			GameStateNode.to_json_safe(st.wave_digests)
			if st != null
			else []
		),
		"loss_report": (
			GameStateNode.to_json_safe(loss_rep.to_dict())
			if loss_rep != null
			else {}
		),
		"command_log": export_dict.get("command_log", []),
		"event_log": GameStateNode.to_json_safe(_gs.get("event_log")),
		"spend_log": GameStateNode.to_json_safe(_gs.get("spend_log")),
	}


## Serializes the current run to a formatted JSON string.
func to_json_string(outcome: String = "snapshot", report: LossReport = null) -> String:
	var payload: Dictionary = build_run_payload(outcome, report)
	return JSON.stringify(payload, "\t")


## Saves the current run log to `user://playtest_logs/` and returns the `user://` file path.
func save_run_log_to_disk(outcome: String = "manual", report: LossReport = null) -> String:
	if _gs == null:
		return ""
	var abs_dir: String = ProjectSettings.globalize_path(LOG_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var wave_num: int = int(_gs.get("current_wave"))
	var safe_outcome: String = outcome.replace(":", "_").replace(" ", "_").replace("/", "_")
	if current_run_id.is_empty():
		current_run_id = "%s_s%d" % [
			Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "").replace("T", "_"),
			int(_gs.get("run_seed")),
		]
	var filename: String = "run_%s_w%d_%s.json" % [current_run_id, wave_num, safe_outcome]
	var full_path: String = LOG_DIR + "/" + filename

	var json_text: String = to_json_string(outcome, report)
	var f: FileAccess = FileAccess.open(full_path, FileAccess.WRITE)
	if f == null:
		push_warning("PlaytestRecorder: could not write %s" % full_path)
		return ""
	f.store_string(json_text)
	f.close()
	last_saved_log_path = full_path
	return full_path


## Copies the full run JSON to the system clipboard (and ensures a local file copy exists).
func copy_run_log_to_clipboard(outcome: String = "clipboard_export") -> String:
	var json_text: String = to_json_string(outcome)
	if last_saved_log_path.is_empty() and has_meaningful_activity():
		save_run_log_to_disk(outcome)
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(json_text)
	return json_text


## Encodes the command log into a compact, human-readable build-order string
## suitable for ZivaAnalytics event props (<= MAX_DIGEST_CHARS).
static func build_compact_command_digest(cmd_log: Array) -> String:
	var by_wave: Dictionary = {}
	var wave_order: Array[int] = []
	for item: Variant in cmd_log:
		if not (item is Dictionary):
			continue
		var cmd: Dictionary = item as Dictionary
		var cname: String = String(cmd.get("command", ""))
		if cname == "start_run":
			continue
		var w: int = int(cmd.get("wave", 0))
		if not by_wave.has(w):
			by_wave[w] = []
			wave_order.append(w)
		var token: String = _format_command_token(cname, cmd.get("payload", {}) as Dictionary)
		if not token.is_empty():
			(by_wave[w] as Array).append(token)

	var wave_chunks: Array[String] = []
	for w: int in wave_order:
		var tokens: Array = by_wave[w] as Array
		if tokens.is_empty():
			continue
		wave_chunks.append("W%d:%s" % [w, ",".join(PackedStringArray(tokens))])

	var full: String = "|".join(wave_chunks)
	if full.length() > MAX_DIGEST_CHARS:
		return full.left(MAX_DIGEST_CHARS - 3) + "..."
	return full


static func _format_command_token(cname: String, p: Dictionary) -> String:
	match cname:
		"place_tower":
			var h: Vector2i = GameStateNode._parse_hex_variant(p.get("hex", Vector2i.ZERO))
			var ov: String = "[ov]" if bool(p.get("is_overlap_hex", false)) else ""
			return "B(%s@%d,%d%s)" % [String(p.get("tower_id", "")), h.x, h.y, ov]
		"upgrade_tower":
			return "U(%d:%s)" % [int(p.get("tower_id", 0)), String(p.get("node_id", ""))]
		"sell_tower":
			return "X(%d)" % int(p.get("tower_id", 0))
		"start_wave":
			return "S"
		"penance":
			return "P"
		"draw_rites":
			return "R(%d)" % maxi(1, int(p.get("count", 1)))
		"maintenance":
			return "M(%d)" % int(p.get("tower_id", 0))
		"cleanse_tower":
			return "C(%d)" % int(p.get("tower_id", 0))
		"select_fork_candidate":
			return "F(%d)" % int(p.get("index", 0))
	return cname


# --- Internal Analytics Guards -----------------------------------------------

func _should_emit_analytics() -> bool:
	if _gs != null and bool(_gs.get("is_replaying")):
		return false
	if force_enable_in_tests:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	return true


func _should_auto_save_disk_log() -> bool:
	if _gs != null and bool(_gs.get("is_replaying")):
		return false
	if force_enable_in_tests:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	return true


func _get_ziva_analytics() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/ZivaAnalytics")


func _get_analytics_mirror() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/AnalyticsMirror")


func _track_event(event_name: String, props: Dictionary) -> void:
	if not _should_emit_analytics():
		return
	var safe_props: Dictionary = GameStateNode.to_json_safe(props) as Dictionary
	recorded_analytics_events.append({
		"name": event_name,
		"props": safe_props,
	})
	var za: Node = _get_ziva_analytics()
	if za != null and za.has_method("track"):
		za.call("track", event_name, safe_props)
	# Mirror to the stopgap collector, if one is configured (see AnalyticsMirror).
	var mirror: Node = _get_analytics_mirror()
	if mirror != null and mirror.has_method("track"):
		mirror.call("track", event_name, safe_props)


func _flush_analytics() -> void:
	if not _should_emit_analytics():
		return
	var za: Node = _get_ziva_analytics()
	if za != null and za.has_method("flush"):
		za.call("flush")
	var mirror: Node = _get_analytics_mirror()
	if mirror != null and mirror.has_method("flush"):
		mirror.call("flush")
