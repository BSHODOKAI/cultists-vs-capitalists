## Derives the Rogue Entity's normal + roughness/metallic (ORM) maps from its baked albedo.
##
## The image-to-3D pipeline bakes a single soft, painterly albedo with no surface maps: under
## lighting the creature reads flat. This tool gives it relief, and it derives the normal from
## the albedo itself (never a separate height source) so the two cannot disagree -- the rule the
## Sanctum's derive_maps.gd documents.
##
## The maps are derived at 2048, not the albedo's 4096: a normal/roughness map carries no colour
## detail and 2048 is already more than the on-screen unit can show, while a 4096 Sobel in
## GDScript is minutes of work. Metallic stays 0 -- main.tscn has no reflection source, so a
## metallic surface renders black.
##
## Run through Ziva's `execute_script`: load this file and call `run()` on a new instance.
extends RefCounted

const SRC := "res://assets/generated/models/rogue_entity_texture_20250901.png"
const OUT_NORMAL := "res://assets/generated/models/rogue_entity_normal.png"
const OUT_ORM := "res://assets/generated/models/rogue_entity_orm.png"

const WORK_SIZE := 2048
const NORMAL_STRENGTH := 2.2
const ROUGHNESS_BASE := 0.62
const ROUGHNESS_VARIATION := 0.20


func run() -> void:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(SRC))
	img.convert(Image.FORMAT_RGB8)
	img.resize(WORK_SIZE, WORK_SIZE, Image.INTERPOLATE_LANCZOS)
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
			var r: float = clampf(ROUGHNESS_BASE + (lum - 0.5) * ROUGHNESS_VARIATION, 0.10, 1.0)
			orm[i] = 255
			orm[i + 1] = int(r * 255.0)
			orm[i + 2] = 0  # metallic

	_write(OUT_NORMAL, w, h, norm)
	_write(OUT_ORM, w, h, orm)


func _lum(d: PackedByteArray, x: int, y: int, w: int) -> float:
	var i: int = (y * w + x) * 3
	return d[i] * 0.2126 + d[i + 1] * 0.7152 + d[i + 2] * 0.0722


func _write(path: String, w: int, h: int, rgb: PackedByteArray) -> void:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	img.set_data(w, h, false, Image.FORMAT_RGB8, rgb)
	img.save_png(ProjectSettings.globalize_path(path))
	print("wrote ", path)