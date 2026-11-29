class_name BuildInfo
extends RefCounted
## Resolves the build provenance recorded on every telemetry event as
## `app_version` (and shown as `application/config/version`).
##
## Resolution order:
##   1. In a working checkout (a `.git` exists next to the project, i.e. the
##      editor and any local dev run), the live `git describe --tags --always
##      --dirty` — so a playtest run always carries the exact tag/commit it came
##      from, even if nobody re-stamped anything.
##   2. Otherwise (an exported build, which has no `.git`), the value baked into
##      project.godot by `tools/stamp_build_version.py`.
##
## The result is cached after the first call, so the git subprocess runs at most
## once per process — and never in an exported build (no `.git` -> no exec).

static var _resolved: bool = false
static var _version: String = ""


## The build string, e.g. `release-11-28-26-thisshoulddoit` or `a4c5611-dirty`.
static func version() -> String:
	if _resolved:
		return _version
	_resolved = true
	_version = _git_describe()
	if _version.is_empty():
		_version = str(ProjectSettings.get_setting("application/config/version", ""))
	return _version


static func _git_describe() -> String:
	var dir: String = ProjectSettings.globalize_path("res://")
	if not _has_git(dir):
		return ""
	var out: Array = []
	var code: int = OS.execute(
		"git", ["-C", dir, "describe", "--tags", "--always", "--dirty"], out, true
	)
	if code != 0 or out.is_empty():
		return ""
	return String(out[0]).strip_edges()


static func _has_git(dir: String) -> bool:
	# `.git` is a directory in a normal checkout and a file in a worktree/submodule.
	var git: String = dir.path_join(".git")
	return FileAccess.file_exists(git) or DirAccess.dir_exists_absolute(git)