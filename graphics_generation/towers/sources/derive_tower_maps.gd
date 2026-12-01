## Derives the normal + roughness/metallic (ORM) maps for every registered authored TOWER (base and
## each of its upgrade modules) from its baked albedo — the same treatment `derive_tile_maps.gd` applies
## to terrain tiles and the Rogue Entity's tool applies to the unit.
##
## Ziva's image-to-3D generator bakes ONE soft albedo and no surface maps, so under the game's lighting
## an authored tower reads flat next to the procedural ones. The normal derives from the albedo ITSELF
## (never a separate height source) so the two cannot disagree.
##
## REGISTRY-DRIVEN: the job list comes out of `AuthoredTowerModels.TOWERS`, so registering a tower (or a
## module) is enough — there is no second list here to forget.
##
## Run through Ziva's `execute_script`:
##   var d = load(".../derive_tower_maps.gd").new()
##   d.work_size = 512         # optional; the default. See the texel note below.
##   d.run_all()
##
## THEN: the derived PNGs are NEW files with no `.import`, so `ResourceLoader.exists(normal)` is false
## and the material silently ships without them. Force one editor import pass (any `execute_script` that
## `load()`s the paths) before you trust a capture or a test.
##
## RE-DERIVING OVER A MAP THAT ALREADY EXISTS is the harder case, and it fails SILENTLY. A PNG's content
## changing does NOT change its `.import`: the imported file name is a hash of the source PATH + params,
## never of the pixels. So the editor can keep serving the previous `.ctex`, `load()` reports the OLD
## resolution, and a fresh capture looks identical to the last one. Delete the stale
## `res://.godot/imported/<name>-<hash>.ctex` and its `.md5` -- and leave the `.import` alone. Modifying
## the `.import` (or deleting it) makes Godot re-import at the IMPORTER's defaults (VRAM/mode 2) and
## silently diverges from the shipped maps, which are lossless (mode 0) on purpose.
extends RefCounted

const _AuthoredTowerModels = preload("res://scripts/world/authored_tower_models.gd")
const _DeriveTileMaps = preload("res://graphics_generation/biome_tiles/sources/derive_tile_maps.gd")

## Overridable. 512 is the SHIPPED resolution. A tower is UV'd at roughly one texture tile per world
## unit, so 512 is still several texels per screen pixel at the closest zoom the camera allows (ortho
## size 7 spans ~7 world units over ~650 px, i.e. ~93 px per unit) -- 1024 buys no visible pixel and
## doubles the shipped file. The whole authored set (towers AND tiles, the latter from 2048) moved to
## 512 for a 74 MB cut in tracked source PNGs and ~0.9 MB of `.ctex` per mesh.
var work_size := 512


func run_all() -> void:
	var jobs: Array = []
	for tower_id: String in _AuthoredTowerModels.TOWERS.keys():
		var cfg: Dictionary = _AuthoredTowerModels.TOWERS[tower_id] as Dictionary
		_append(jobs, cfg)
		var modules: Dictionary = cfg.get("modules", {}) as Dictionary
		for node_id: String in modules.keys():
			_append(jobs, modules[node_id] as Dictionary)
	print("[derive_tower_maps] %d jobs at %dpx" % [jobs.size(), work_size])
	var tool: RefCounted = _DeriveTileMaps.new()
	tool.work_size = work_size
	tool.jobs = jobs
	tool.run_all()


func _append(jobs: Array, cfg: Dictionary) -> void:
	var albedo: String = String(cfg.get("albedo", ""))
	var normal: String = String(cfg.get("normal", ""))
	var orm: String = String(cfg.get("orm", ""))
	if albedo.is_empty() or normal.is_empty() or orm.is_empty():
		return
	jobs.append([albedo, normal, orm])
