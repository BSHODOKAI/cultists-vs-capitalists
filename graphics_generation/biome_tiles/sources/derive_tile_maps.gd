## Derives the normal + roughness/metallic (ORM) maps for authored biome tiles from each tile's baked
## albedo — the same treatment the Rogue Entity's derive_rogue_maps.gd applies.
##
## Ziva's image-to-3D generator bakes one soft, painterly albedo with no surface maps, so under
## the game's lighting an authored tile reads flat next to the procedural ones. The normal is
## derived from the albedo ITSELF (never a separate height source) so the two cannot disagree —
## the rule the Sanctum's derive_maps.gd documents.
##
## Two deliberate differences from the Rogue Entity's tool:
##   • NORMAL_STRENGTH is lower (1.4 vs 2.2): the tower's albedo is full of high-contrast glowing
##     window bands, and a strong Sobel turns every band edge into a plastic rib.
##   • Roughness stays HIGH (0.66..0.94). `main.tscn` has no reflection source, so a low-roughness
##     surface renders near-BLACK (the Sanctum's courtyard lesson), not glossy.
##
## BATCH: the whole kit is derived in one pass. Runtime is set by WORK_SIZE: a 4096 albedo resized to
## 2048 is ~4.2M pixels of GDScript Sobel ≈ a minute per TILE -- which is why this note used to say
## "a few tiles per call, the harness caps a call at 300 s". At the shipped 512 it is ~0.26M pixels
## ≈ 1 s per tile, so all thirty-eight tower + tile jobs now fit in a single call.
##
## Metallic stays 0 — no reflection source, so metal renders black.
##
## Run through Ziva's `execute_script`: load this file, fill `jobs`, and call `run_all()`.
##   var d = load(".../derive_tile_maps.gd").new()
##   d.work_size = 512          # optional; the default
##   d.jobs = [ ["<albedo>", "<normal>", "<orm>"], ... ]
##   d.run_all()
extends RefCounted

## One job's paths, kept for single-tile use (the original tool's shape).
var src := "res://assets/generated/models/tile_skyscraper_monolith_v2_texture_20250901.png"
var out_normal := "res://assets/generated/models/tile_skyscraper_monolith_v2_normal.png"
var out_orm := "res://assets/generated/models/tile_skyscraper_monolith_v2_orm.png"

## Batch jobs: each [albedo_path, out_normal_path, out_orm_path].
var jobs: Array = []

## Overridable so a batch can trade speed for detail. 512 is the SHIPPED resolution: tiles are cube-
## projected at UV_TILE 0.55 (world units per texture tile), so 512 spans ~930 texels per world unit,
## i.e. ~10 texels per screen pixel even at the closest zoom (ortho size 7 ≈ 93 px per unit). 2048 was
## 16x the pixels of the shipped map for detail no zoom can resolve. A DISTRICT tile is small on screen
## anyway; only re-derive a tile higher if it becomes a close-up hero asset.
var work_size := 512
const NORMAL_STRENGTH := 1.4
const ROUGHNESS_BASE := 0.80
const ROUGHNESS_VARIATION := 0.14


func run() -> void:
	_derive(src, out_normal, out_orm)


func run_all() -> void:
	for job: Array in jobs:
		_derive(String(job[0]), String(job[1]), String(job[2]))


func _derive(albedo_path: String, normal_path: String, orm_path: String) -> void:
	var t0 := Time.get_ticks_msec()
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(albedo_path))
	if img == null:
		push_error("derive_tile_maps: cannot read %s" % albedo_path)
		return
	img.convert(Image.FORMAT_RGB8)
	img.resize(work_size, work_size, Image.INTERPOLATE_LANCZOS)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var d: PackedByteArray = img.get_data()

	var norm := PackedByteArray()
	norm.resize(w * h * 3)
	var orm := PackedByteArray()
	orm.resize(w * h * 3)

	for y in h:
		var yu: int = (y - 1 + h) % h
		var yd: int = (y + 1) % h
		for x in w:
			var xl: int = (x - 1 + w) % w
			var xr: int = (x + 1) % w
			var dx: float = (_lum(d, xr, y, w) - _lum(d, xl, y, w)) / 255.0
			var dy: float = (_lum(d, x, yu, w) - _lum(d, x, yd, w)) / 255.0
			var n: Vector3 = Vector3(-dx * NORMAL_STRENGTH, -dy * NORMAL_STRENGTH, 1.0).normalized()
			var i: int = (y * w + x) * 3
			norm[i] = int(clampf(n.x * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			norm[i + 1] = int(clampf(n.y * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			norm[i + 2] = int(clampf(n.z * 0.5 + 0.5, 0.0, 1.0) * 255.0)

			var lum: float = _lum(d, x, y, w) / 255.0
			var r: float = clampf(ROUGHNESS_BASE + (lum - 0.5) * ROUGHNESS_VARIATION, 0.40, 1.0)
			orm[i] = 255
			orm[i + 1] = int(r * 255.0)
			orm[i + 2] = 0  # metallic

	_write(normal_path, w, h, norm)
	_write(orm_path, w, h, orm)
	print("derived %s -> %s + %s  (%d ms)" % [
		albedo_path.get_file(), normal_path.get_file(), orm_path.get_file(),
		Time.get_ticks_msec() - t0])


func _lum(d: PackedByteArray, x: int, y: int, w: int) -> float:
	var i: int = (y * w + x) * 3
	return d[i] * 0.2126 + d[i + 1] * 0.7152 + d[i + 2] * 0.0722


func _write(path: String, w: int, h: int, rgb: PackedByteArray) -> void:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	img.set_data(w, h, false, Image.FORMAT_RGB8, rgb)
	img.save_png(ProjectSettings.globalize_path(path))
