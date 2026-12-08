## Headless tests for RunDiagnostics -- the silent-death forensics breadcrumbs.
##
## The behaviour worth protecting is not "it writes a file"; it is that (a) a crumb is on
## disk BEFORE the heavy operation runs, so a process killed inside it still names it,
## (b) a stall is reported with the active crumb and the live run state, (c) the file cannot
## grow without bound over an endless run, and (d) the whole thing stays inert headless so
## automation never writes.
extends Node

const _RunDiagnostics = preload("res://scripts/core/run_diagnostics.gd")

const TEST_PATH: String = "user://test_run_diagnostics.log"


func _make(path: String = TEST_PATH, enabled: bool = true) -> RunDiagnostics:
	var diag := _RunDiagnostics.new()
	diag.file_path = path
	add_child(diag)
	# _ready() forces `enabled` off headless; the tests drive the behaviour explicitly.
	diag.enabled = enabled
	if enabled:
		diag._write("session start")
	return diag


func _read(path: String = TEST_PATH) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _cleanup(diag: RunDiagnostics, path: String = TEST_PATH) -> void:
	if diag != null and diag.get_parent() == self:
		remove_child(diag)
		diag.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- 1. A crumb reaches the disk before the work it names --------------------

func test_01_crumb_is_on_disk_before_the_operation_it_names() -> void:
	var diag: RunDiagnostics = _make()
	RunDiagnostics.crumb("post_boss:commit_growth:w55")
	# Read it back the way a post-mortem would: from the file, with the crumb still open.
	var mid: String = _read()
	assert(mid.contains("BEGIN post_boss:commit_growth:w55"),
		"the crumb must be flushed before the heavy call, not after it")
	assert(diag.get_active_crumb() == "post_boss:commit_growth:w55",
		"the active crumb must be readable while the operation is running")
	RunDiagnostics.end_crumb()
	assert(_read().contains("END   post_boss:commit_growth:w55"), "the crumb must be closed")
	assert(diag.get_active_crumb().is_empty(), "closing a crumb clears it")
	_cleanup(diag)


func test_02_nested_crumbs_report_the_whole_path_and_unwind_in_order() -> void:
	var diag: RunDiagnostics = _make()
	RunDiagnostics.crumb("wave_start:tower_system:w51")
	RunDiagnostics.crumb("settlement_collect:w51")
	assert(diag.get_active_crumb() == "settlement_collect:w51", "the innermost crumb is active")
	diag._last_frame_ms = 1000
	var line: String = diag._check_stall(3000)
	assert(line.contains("wave_start:tower_system:w51 > settlement_collect:w51"),
		"a stall inside a nested crumb must name the whole path: got '%s'" % line)
	RunDiagnostics.end_crumb("wave_start:tower_system:w51")
	assert(diag.get_active_crumb() == "settlement_collect:w51",
		"ending a crumb that is not the innermost must be a no-op")
	RunDiagnostics.end_crumb()
	assert(diag.get_active_crumb() == "wave_start:tower_system:w51",
		"closing the inner crumb must restore the outer one")
	RunDiagnostics.end_crumb()
	assert(diag.get_active_crumb().is_empty(), "the stack must empty out")
	_cleanup(diag)


# --- 2. Stall / slow-frame detection ----------------------------------------

func test_03_a_stall_is_reported_with_the_active_crumb_and_run_state() -> void:
	var diag: RunDiagnostics = _make()
	RunDiagnostics.crumb("path_preview:ext=10:w53")
	diag._last_frame_ms = 1000
	assert(diag._check_stall(2000).is_empty(), "1.0 s is a slow frame, not a stall")
	var line: String = diag._check_stall(3000)
	assert(line.begins_with("STALL"), "a >= 1.5 s frame gap is a stall: got '%s'" % line)
	assert(line.contains("path_preview:ext=10:w53"), "the stall must name the active crumb")
	assert(line.contains("wave "), "the stall must carry the run state: got '%s'" % line)
	assert(line.contains("mem "), "the stall must carry memory: got '%s'" % line)
	RunDiagnostics.end_crumb()
	_cleanup(diag)


func test_04_a_slow_frame_is_reported_once_per_cooldown() -> void:
	var diag: RunDiagnostics = _make()
	diag._last_frame_ms = 0
	assert(diag._check_slow_frame(10_000).is_empty(), "the first frame after start is not a slow frame")
	diag._last_frame_ms = 10_000
	var first: String = diag._check_slow_frame(10_400) # 400 ms
	assert(first.begins_with("SLOW FRAME"), "400 ms must be reported: got '%s'" % first)
	diag._last_frame_ms = 10_400
	var second: String = diag._check_slow_frame(10_800) # 400 ms again, inside the cooldown
	assert(second.is_empty(), "the cooldown must suppress a repeat inside 2 s")
	diag._last_frame_ms = 10_800
	var third: String = diag._check_slow_frame(13_000) # past the cooldown
	assert(third.begins_with("SLOW FRAME"), "past the cooldown a slow frame is reported again")
	_cleanup(diag)


# --- 3. Bounded over an endless run -----------------------------------------

func test_05_the_file_is_trimmed_and_never_grows_without_bound() -> void:
	var diag: RunDiagnostics = _make()
	var filler: String = "x".repeat(2000)
	for i: int in range(400):
		diag._write("line %d %s" % [i, filler])
	var size_before: int = FileAccess.open(TEST_PATH, FileAccess.READ).get_length()
	assert(size_before > RunDiagnostics.MAX_BYTES,
		"the fixture must exceed the cap to exercise trimming (%d bytes)" % size_before)
	diag._trim_if_needed()
	var size_after: int = FileAccess.open(TEST_PATH, FileAccess.READ).get_length()
	assert(size_after < size_before, "trimming must shrink the file")
	assert(size_after <= RunDiagnostics.MAX_BYTES, "trimming must bring the file back under the cap")
	var text: String = _read()
	assert(text.contains("[trim] kept newest"), "a trimmed file must say so, so it is never read as complete")
	_cleanup(diag)


# --- 4. Inert where it must be ----------------------------------------------

func test_06_it_is_inert_without_an_explicit_enable() -> void:
	var diag: RunDiagnostics = _make(TEST_PATH, false)
	RunDiagnostics.crumb("should not be written")
	RunDiagnostics.note("nor this")
	assert(not FileAccess.file_exists(TEST_PATH),
		"a disabled run must not create the file at all (headless suites, bot harnesses, replays)")
	_cleanup(diag)


func test_07_headless_sessions_default_to_disabled() -> void:
	var diag := _RunDiagnostics.new()
	diag.file_path = TEST_PATH
	add_child(diag) # _ready() runs here, with the real (headless) DisplayServer
	assert(DisplayServer.get_name() == "headless", "this suite only proves the headless case")
	assert(not diag.enabled, "headless sessions must default to disabled")
	_cleanup(diag)


# --- 5. The state snapshot is real ------------------------------------------

func test_08_the_context_snapshot_names_the_live_run() -> void:
	var diag: RunDiagnostics = _make()
	var ctx: String = diag._context_suffix()
	assert(ctx.contains("mem "), "the snapshot must carry static memory: got '%s'" % ctx)
	assert(ctx.contains("wave "), "the snapshot must carry the wave: got '%s'" % ctx)
	assert(ctx.contains("state "), "the snapshot must carry the run state: got '%s'" % ctx)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.get("tower_system") != null:
		assert(ctx.contains("towers "), "with a TowerSystem present the snapshot must carry counts: got '%s'" % ctx)
	_cleanup(diag)
