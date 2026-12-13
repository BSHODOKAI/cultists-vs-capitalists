## AuthoredObjectiveModels
##
## The district's LANDMARKS: one authored model per (site kind, district). An objective site is the
## district's gameplay payload — it is claimable, it can be captured, it changes what the ground does —
## and until now it was a ring, a ground fill and a floating glyph. Those carry the STATE; this carries
## the PLACE. A site should read as a thing that belongs where it stands, which is why the model is
## resolved per (kind, district) rather than per kind alone.
##
## Same pipeline as the terrain tiles (`graphics_generation/biome_tiles/README.md`, and the concepts in
## `graphics_generation/concepts/objectives/`): image-to-3D, derived normal/ORM, registered here.
##
## THE FOOTPRINT RULE, and why a landmark is SHORT:
## a site hex stays BUILDABLE, and that is not decoration — a site is claimable only while a tower stands
## within its claim radius, and the site's own hex counts toward that. So a landmark may not occupy its
## hex; it is ground furniture a tower replaces, and it must not occlude the lane either (a buildable
## hex's tile budget is deliberately low for the same reason). `SITE_MAX_HEIGHT` therefore sits under
## `HexMath.TOWER_MAX_HEIGHT`, and the state ring, the ground fill and the floating glyph keep working
## over it.
class_name AuthoredObjectiveModels
extends RefCounted

const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")

## Registry key: `"<site kind id>@<biome id>"`, e.g. `"ley_line@cooling_basin"`. Kind ids come from
## `ObjectiveData.id`; the biome is the one at the SITE HEX (its own district, never the seam's borrowed
## display biome — a site on a boundary must look like the ground it stands on, which is what §16 says).
const SITES: Dictionary = {
	# The Cooling Basin's three places. Each is a LOW prop (SITE_MAX_HEIGHT) because the site hex
	# stays buildable -- a tower built here hides the landmark, so the prop may never be something
	# the player would rather not overwrite. The fault slab and the intake ring keep flat normals
	# (they are mostly surface, the `street_lot_plaza` precedent); the transformer and the well head
	# are OBJECTS and keep their geometric normals, which is what makes them read as machines.
	# The Cooling Basin's fault is PROCEDURAL, and it owns its hex's floor. The earlier authored take was
	# a slab with the fissure painted on it: a decal, because image-to-3D cannot author a cavity (the
	# interior is occluded, so the depth comes back outside the object — measured three times, see
	# `TileCavityBuilder`). This one is a plate of crust spanning the hex with a real jagged rift in it
	# that descends BELOW grade, so the district's ground tile is not drawn on its hex at all
	# (`owns_ground`), which is also what stops that hex's foundation slab from capping the rift.
	"ley_line@cooling_basin": {
		"procedural": "ley_line_rift",
		"owns_ground": true,
		# The district's own cracked-crust tile, not the smooth pan surface: the plate IS this hex's
		# ground, so a bare flat pad here read as a cleared lot next to the speckled crust around it.
		"albedo": "res://assets/generated/models/tile_basin_salt_plates_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_salt_plates_normal.png",
		"orm": "res://assets/generated/models/tile_basin_salt_plates_orm.png",
		"vertex_colors": true,
		"albedo_tint": Color(0.88, 0.88, 0.86),
		"target_height": 0.72,
		"build": {
			"apothem": 0.82,
			"plate_h": 0.14,
			"floor_y": -0.42,
			"water_y": -0.395,
		},
	},
	"converted_data_center@cooling_basin": {
		"glb": "res://assets/generated/models/site_basin_data_center.glb",
		"albedo": "res://assets/generated/models/site_basin_data_center_texture_20250901.png",
		"normal": "res://assets/generated/models/site_basin_data_center_normal.png",
		"orm": "res://assets/generated/models/site_basin_data_center_orm.png",
		"target_height": 0.78,
		"yaw": PI * 0.25,
	},
	"corruption_reservoir@cooling_basin": {
		"glb": "res://assets/generated/models/site_basin_reservoir.glb",
		"albedo": "res://assets/generated/models/site_basin_reservoir_texture_20250901.png",
		"normal": "res://assets/generated/models/site_basin_reservoir_normal.png",
		"orm": "res://assets/generated/models/site_basin_reservoir_orm.png",
		"target_height": 0.70,
		"yaw": PI * 0.25,
	},
}

## A landmark may not be taller than this. Under the tower cap on purpose: the hex stays buildable.
const SITE_MAX_HEIGHT: float = 0.80
## A hair inside the 0.866 apothem, so a landmark reads as standing ON its hex with a margin rather
## than spilling toward the lane. The width term binds for a squat, wide model (see `fit_into_hex`).
const SITE_FIT_RADIUS: float = 0.80

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


## The registry key for a (kind, district) pair. Public so readers and guards agree on one definition.
static func key_for(kind_id: String, biome_id: String) -> String:
	return "%s@%s" % [kind_id, biome_id]


static func has_site(kind_id: String, biome_id: String) -> bool:
	return SITES.has(key_for(kind_id, biome_id))


## Returns `{ mesh, material, height }` for a site, or `{}` when that district has no authored landmark
## for that kind (in which case the caller keeps the state glyph — the shipped marker — and says so).
##
## The cache is consulted FIRST: it holds every entry already resolved from [member SITES] (and, in a
## harness, an entry a test or a capture has seeded), so this is the resolved registry, not a memo in
## front of it.
static func get_entry(kind_id: String, biome_id: String) -> Dictionary:
	var key: String = key_for(kind_id, biome_id)
	if _cache.has(key):
		return _cache[key] as Dictionary
	if not SITES.has(key):
		return {}
	var entry: Dictionary = _build_entry(key)
	_cache[key] = entry
	return entry


## The registered keys, for guards and capture harnesses. Read from the registry, never hardcoded.
static func registered_keys() -> Array:
	var out: Array = SITES.keys()
	out.sort()
	return out


## True when this district's landmark for `kind_id` OWNS the floor of the hex it stands on: its own
## geometry spans that hex, so the district's ground tile must not be drawn under it (drawn over the
## landmark's plate, it would hide it) and its foundation must not cap the landmark's hole. The
## ley-line rift is the case: a plate of crust with a real fissure in it, descending below grade.
static func owns_ground(kind_id: String, biome_id: String) -> bool:
	var key: String = key_for(kind_id, biome_id)
	if not SITES.has(key):
		return false
	return bool((SITES[key] as Dictionary).get("owns_ground", false))


## A landmark whose geometry is authored in code — a cavity, which image-to-3D cannot produce (the
## interior is occluded and every reconstruction closes it: `TileCavityBuilder` documents the three
## measurements). Authored in tile-local units already, so nothing is scaled or fitted; the entry takes
## the same material path as an authored one, so a procedural landmark stays one mesh + one material.
static func _build_procedural_entry(key: String, cfg: Dictionary) -> Dictionary:
	var builder_id: String = String(cfg["procedural"])
	var mesh: ArrayMesh = TileCavityBuilder.build(builder_id, cfg.get("build", {}) as Dictionary)
	if mesh == null or mesh.get_surface_count() == 0 or mesh.get_faces().is_empty():
		push_error("AuthoredObjectiveModels: procedural builder '%s' for '%s' produced no geometry." % [builder_id, key])
		return {}
	var material: Material = _AuthoredTileModels._build_material(cfg, key)
	var aabb: AABB = mesh.get_aabb()
	print("[AuthoredObjectiveModels] '%s': procedural '%s', %.0f tris, above grade %.2f, depth %.2f%s" % [
		key, builder_id, _AuthoredTileModels._tri_count(mesh), aabb.end.y, -aabb.position.y,
		", OWNS ITS HEX GROUND" if bool(cfg.get("owns_ground", false)) else ""])
	return {
		"mesh": mesh,
		"material": material,
		"height": aabb.size.y,
		"procedural": builder_id,
	}


static func _build_entry(key: String) -> Dictionary:
	var cfg: Dictionary = SITES[key]
	if cfg.has("procedural"):
		return _build_procedural_entry(key, cfg)
	var glb_path: String = String(cfg.get("glb", ""))
	if not ResourceLoader.exists(glb_path):
		push_error("AuthoredObjectiveModels: no GLB for '%s' at %s -- keeping the state glyph." % [key, glb_path])
		return {}
	var scene: PackedScene = load(glb_path) as PackedScene
	if scene == null:
		push_error("AuthoredObjectiveModels: failed to load %s -- keeping the state glyph." % glb_path)
		return {}

	var probe: Node = scene.instantiate()
	var parts: Array = []
	_AuthoredTileModels._walk(probe, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		push_error("AuthoredObjectiveModels: %s has no mesh instances -- keeping the state glyph." % glb_path)
		probe.free()
		return {}

	var bounds: AABB = _AuthoredTileModels._bounds_of(parts)
	if bounds.size.y <= 0.0001:
		push_error("AuthoredObjectiveModels: %s has no height -- keeping the state glyph." % glb_path)
		probe.free()
		return {}

	# The height is CAPPED, not trusted: a landmark taller than the cap would occlude the lane and would
	# quietly invalidate the reason a site hex stays buildable.
	var target_h: float = minf(float(cfg.get("target_height", SITE_MAX_HEIGHT)), SITE_MAX_HEIGHT)
	var fit_radius: float = float(cfg.get("fit_radius", SITE_FIT_RADIUS))
	# A site may have DEPTH too (an open rift in the pan, a shaft mouth), and then the same two rules
	# the tile registry documents apply: the fit grounds the model's SURFACE plane at Y = 0 rather than
	# its lowest point, and the model carries its own ground plate a hair above the hex's own ground so
	# the two coincident up-facing surfaces do not fight.
	var grade_y: float = float(cfg.get("grade_y", NAN))
	var lift: float = float(cfg.get("lift", 0.0))
	var fit: Dictionary = _AuthoredTileModels.fit_into_hex(
		parts, target_h, fit_radius, float(cfg.get("yaw", PI * 0.25)), grade_y, lift)
	var material: Material = _AuthoredTileModels._build_material(cfg, key)
	var mesh: ArrayMesh = _AuthoredTileModels.bake_parts(
		parts, fit["xform"], material, bool(cfg.get("flat_normals", false)))
	var depth: float = float(fit["depth"])
	if depth > _AuthoredTileModels.MAX_TILE_DEPTH:
		push_warning("AuthoredObjectiveModels: '%s' descends %.2f below grade, past the %.2f cap — it will hang under the board." % [key, depth, _AuthoredTileModels.MAX_TILE_DEPTH])
	probe.free()

	print("[AuthoredObjectiveModels] '%s': %.0f tris, source size %s -> scaled x%.3f, above grade %.2f (target %.2f), DEPTH %.2f, lift %.3f%s" % [
		key, _AuthoredTileModels._tri_count(mesh), str(bounds.size), float(fit["scale"]),
		mesh.get_aabb().size.y - depth, target_h, depth, lift,
		", WIDTH-CAPPED" if bool(fit["capped"]) else ""])

	return {
		"mesh": mesh,
		"material": material,
		"height": mesh.get_aabb().size.y,
		"depth": depth,
		"lift": lift,
		"capped": bool(fit["capped"]),
	}
