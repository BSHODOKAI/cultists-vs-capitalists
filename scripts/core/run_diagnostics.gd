## RunDiagnostics
##
## Crash-and-hang forensics for a run that dies with NO trace of any kind.
##
## On 2026-12-06 a 30-minute, 55-wave run ended silently right after a boss died. Every
## usual source of truth came back empty: the recorder never saved a run log (it only
## writes on a *clean* exit), the game's own stdout log ended mid-session with no error,
## Windows logged no crash for the process, there was no WER report and no minidump, the
## machine never rebooted, and the collector received its last telemetry event 50 s before
## the process stopped. A memory or performance death was ruled out by measurement
## (static memory flat at ~50-61 MB across 37 waves; ~1.4 ms per sim tick at 107 towers).
## Nothing in the project could say what the game had been doing when it died.
##
## This node closes that hole. It appends ONE flushed line to `user://run_diagnostics.log`
## at three moments, so a process that is killed while wedged still leaves a file naming
## the operation it was inside:
##   • a CRUMB written *before* a heavy or risky operation starts (path growth search,
##     growth commit, objective settling, wave start, settlement collection). The line is
##     flushed immediately, so it survives a hard kill.
##   • a STALL line when a frame takes longer than [constant STALL_WARN_MS] -- the signature
##     of a hang -- carrying the active crumb, the wave/state, unit and tower counts,
##     static memory, and the tail of the deterministic event log.
##   • a HEARTBEAT every [constant HEARTBEAT_MS] with the same state, so even a silent death
##     still shows the last knowable state of the run.
##
## Deliberately inert headless (`DisplayServer.get_name() == "headless"`), which is how the
## test suites, bot harnesses and replays run, so it never writes during automation. The
## file is size-bounded (`MAX_BYTES`), so an endless run cannot grow it without limit.
##
## Usage from any system (no plumbing required -- a run has exactly one instance):
##   RunDiagnostics.crumb("path_preview:ext=%d" % ext_idx)
##   ... heavy call ...
##   RunDiagnostics.end_crumb()
class_name RunDiagnostics
extends Node

const DEFAULT_PATH: String = "user://run_diagnostics.log"
## A frame gap at or above this is reported as a stall (a hang, a force-close in progress,
## or a heavy one-off). Above the usual frame budget by orders of magnitude on purpose:
## gameplay frames at 3x speed on a saturated map are ~30-90 ms, not seconds.
const STALL_WARN_MS: int = 1500
## A frame at or above this is reported as a slow frame (creeping cost), throttled by
## [constant SLOW_FRAME_REPORT_COOLDOWN_MS] so a genuinely slow stretch cannot flood the file.
const SLOW_FRAME_MS: int = 250
const SLOW_FRAME_REPORT_COOLDOWN_MS: int = 2000
const HEARTBEAT_MS: int = 5000
## Beyond this the file keeps only its newest [constant TRIM_KEEP_RATIO] of lines.
const MAX_BYTES: int = 512 * 1024
const TRIM_KEEP_RATIO: float = 0.8
## How many writes may pass between bound checks (see [member _writes_since_size_check]).
const SIZE_CHECK_INTERVAL: int = 64

## The live instance, set in [method _ready]. Static so callers need no reference.
static var _instance: RunDiagnostics = null

var file_path: String = DEFAULT_PATH
var enabled: bool = true

## Open crumbs, outermost first. A crumb may be opened inside another (a wave start contains a
## settlement collection), so the report names the whole path and closing the inner one restores
## the outer rather than clearing everything.
var _crumb_stack: Array[String] = []
var _last_frame_ms: int = 0
var _last_heartbeat_ms: int = 0
var _last_slow_report_ms: int = 0
## Writes since the last size check. The bound is enforced by measuring the file, and a
## measurement is a second file open -- amortized over this many lines so the steady-state
## cost of a crumb stays one open/append/close.
var _writes_since_size_check: int = 0


# --- Static API --------------------------------------------------------------

## Records that [param tag] is about to start. Flushed immediately, so it survives a kill.
static func crumb(tag: String) -> void:
	if _instance == null:
		return
	_instance._crumb_stack.append(tag)
	_instance._write("BEGIN %s" % tag)


## Closes the innermost crumb. With [param tag], closes only when that crumb is the innermost
## open one, so an out-of-order caller cannot pop someone else's crumb.
static func end_crumb(tag: String = "") -> void:
	if _instance == null:
		return
	var stack: Array[String] = _instance._crumb_stack
	if stack.is_empty():
		return
	if tag != "" and stack[stack.size() - 1] != tag:
		return
	var closed: String = stack.pop_back()
	_instance._write("END   %s" % closed)


## Writes an arbitrary line (used by tests and by systems that want a one-off note).
static func note(line: String) -> void:
	if _instance == null:
		return
	_instance._write(line)


## True when a live diagnostics node is recording. Callers can use this to skip building
## expensive strings for the crumb tag itself.
static func is_active() -> bool:
	return _instance != null and _instance.enabled


static func get_instance() -> RunDiagnostics:
	return _instance


# --- Lifecycle ---------------------------------------------------------------

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		enabled = false
	_instance = self
	_last_frame_ms = Time.get_ticks_msec()
	_last_heartbeat_ms = _last_frame_ms
	if not enabled:
		return
	_write("===== session %s =====" % Time.get_datetime_string_from_system(false, true))
	_write(_context_line(_last_frame_ms))


func _process(_delta: float) -> void:
	if not enabled:
		return
	var now: int = Time.get_ticks_msec()
	var stall: String = _check_stall(now)
	if not stall.is_empty():
		_write(stall)
	var slow: String = _check_slow_frame(now)
	if not slow.is_empty():
		_write(slow)
	if now - _last_heartbeat_ms >= HEARTBEAT_MS:
		_last_heartbeat_ms = now
		_write(_context_line(now))
	_last_frame_ms = now


# --- Detection (pure: both take "now" so tests can drive them) ---------------

## Returns a STALL line when the gap since the previous frame is a stall, else "".
func _check_stall(now_ms: int) -> String:
	if _last_frame_ms <= 0:
		return ""
	var gap_ms: int = now_ms - _last_frame_ms
	if gap_ms < STALL_WARN_MS:
		return ""
	return "STALL %.1fs while in '%s' | %s" % [
		float(gap_ms) / 1000.0, _crumb_label(), _context_suffix(),
	]


## Returns a SLOW FRAME line for a creeping frame cost, rate-limited, else "".
func _check_slow_frame(now_ms: int) -> String:
	if _last_frame_ms <= 0:
		return ""
	var frame_ms: int = now_ms - _last_frame_ms
	if frame_ms < SLOW_FRAME_MS:
		return ""
	if now_ms - _last_slow_report_ms < SLOW_FRAME_REPORT_COOLDOWN_MS:
		return ""
	_last_slow_report_ms = now_ms
	return "SLOW FRAME %d ms while in '%s' | %s" % [frame_ms, _crumb_label(), _context_suffix()]


func _crumb_label() -> String:
	if _crumb_stack.is_empty():
		return "(between operations)"
	return " > ".join(_crumb_stack)


func get_active_crumb() -> String:
	return _crumb_stack[_crumb_stack.size() - 1] if not _crumb_stack.is_empty() else ""


# --- State snapshot ----------------------------------------------------------

func _context_line(_now_ms: int) -> String:
	return "HEARTBEAT %s | %s" % [Time.get_time_string_from_system(true), _context_suffix()]


## Wave, run state, lives, corruption, tower/unit counts, memory and the tail of the
## deterministic event log. Every lookup is guarded and every container access is
## type-agnostic (`towers` may be a Dictionary keyed by hex, the event log an Array): a
## diagnostics snapshot must never be the thing that breaks the game it is observing -- an
## unguarded cast here cost a run's worth of heartbeat context on 2026-12-06.
func _context_suffix() -> String:
	var parts: PackedStringArray = []
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		var seed_var: Variant = gs.get("run_seed")
		if seed_var != null:
			parts.append("seed %d" % int(seed_var))
		parts.append("wave %d" % int(gs.get("current_wave")) if gs.get("current_wave") != null else "wave ?")
		parts.append("state %d" % int(gs.get("current_state")) if gs.get("current_state") != null else "state ?")
		parts.append("lives %d" % int(gs.get("lives")) if gs.get("lives") != null else "lives ?")
		parts.append("corruption %d" % int(gs.get("corruption")) if gs.get("corruption") != null else "corruption ?")
		var ts: Object = gs.get("tower_system") as Object
		if ts != null:
			var tower_count: int = _count_of(ts.get("towers"))
			var unit_count: int = _count_of(ts.get("units"))
			if tower_count >= 0:
				parts.append("towers %d" % tower_count)
			if unit_count >= 0:
				parts.append("units %d" % unit_count)
		var last_event: Variant = _last_of(gs.get("event_log"))
		if last_event != null:
			parts.append("last_event %s" % _event_label(last_event))
		# Which district the run had grown into. A run that dies silently in a place nobody has seen
		# yet is a different report from one that dies in the opening city, and this is the only line
		# that would say so.
		var front: Variant = _front_district(gs)
		if front != null and not String(front).is_empty():
			parts.append("district %s" % String(front))
	parts.append("mem %.0f MB" % (float(OS.get_static_memory_usage()) / 1048576.0))
	return " | ".join(parts)


## The district the run's front stands in, or null when this run has no district field (a headless
## harness, or a run recorded before districts existed) — null so the caller omits the field rather than
## reporting an empty place.
func _front_district(gs: Node) -> Variant:
	if not gs.has_method("get_front_district_id"):
		return null
	return gs.call("get_front_district_id")


## Size of any container a system happens to use (Array, Dictionary, Packed*), or -1 for
## "not a container / not present" so the caller can omit the field rather than lie about it.
func _count_of(value: Variant) -> int:
	if value is Array:
		return (value as Array).size()
	if value is Dictionary:
		return (value as Dictionary).size()
	if value is PackedStringArray:
		return (value as PackedStringArray).size()
	if value is PackedInt32Array:
		return (value as PackedInt32Array).size()
	return -1


## Newest element of a container used as an append-only log, or null.
func _last_of(value: Variant) -> Variant:
	if value is Array:
		var arr: Array = value as Array
		return arr[arr.size() - 1] if not arr.is_empty() else null
	if value is Dictionary:
		var dict: Dictionary = value as Dictionary
		if dict.is_empty():
			return null
		var keys: Array = dict.keys()
		return dict[keys[keys.size() - 1]]
	return null


func _event_label(entry: Variant) -> String:
	if entry is Dictionary:
		var d: Dictionary = entry as Dictionary
		for key: String in ["type", "kind", "name", "event"]:
			if d.has(key):
				return "%s(%s)" % [key, str(d[key])]
		return "dict[%d]" % d.size()
	return str(entry)


# --- IO ----------------------------------------------------------------------

func _write(line: String) -> void:
	if not enabled:
		return
	_writes_since_size_check += 1
	if _writes_since_size_check >= SIZE_CHECK_INTERVAL:
		_writes_since_size_check = 0
		_trim_if_needed()
	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(file_path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("[%s] %s" % [Time.get_time_string_from_system(true), line])
	f.close()


## Keeps the file bounded: past [constant MAX_BYTES] only the newest
## [constant TRIM_KEEP_RATIO] of its lines survive, with a marker so a trimmed file is never
## mistaken for a complete one.
func _trim_if_needed() -> void:
	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return
	var size: int = f.get_length()
	if size < MAX_BYTES:
		f.close()
		return
	var lines: PackedStringArray = f.get_as_text().split("\n")
	f.close()
	var keep: int = maxi(1, int(float(lines.size()) * TRIM_KEEP_RATIO))
	var out := FileAccess.open(file_path, FileAccess.WRITE)
	if out == null:
		return
	out.store_line("[trim] kept newest %d of %d lines" % [keep, lines.size()])
	for i: int in range(maxi(0, lines.size() - keep), lines.size()):
		out.store_line(lines[i])
	out.close()
