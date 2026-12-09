## AuthoredTileModels
##
## Authored (GLB) replacements for procedural [BiomeTileModels] terrain tiles — the analogue of
## [code]PathView.SANCTUM_GLB_PATH[/code] and EnemyMoverView's Rogue model, for the terrain grid.
##
## The model is **normalized into the hex budget at load time**: uniformly scaled to a target
## height, recentered on the hex and grounded at Y = 0. The normalization is **baked into the
## vertices** so the result is an ordinary [ArrayMesh] that drops straight into the existing
## MultiMesh bucket path — no special-cased per-hex node tree, no per-instance scale.
##
## A tile is authored as a BUILDING only; the ground is still drawn from a procedural
## [BiomeTileModels] "foundation" archetype under it, so the hex is not left as a hole
## (the same reason terrain_view omits the tile under the Sanctum).
##
## The procedural mesh is ALWAYS the fallback: a missing or broken GLB logs an error and the
## caller keeps drawing the procedural tile, so a bad asset degrades instead of vanishing.
class_name AuthoredTileModels
extends RefCounted

## How wide a model may sit, as the radius of its XZ bounding circle. Every terrain tile is ONE hex,
## and geometry past the hex inradius (0.866) is inside a neighbour: the bounding CIRCLE is used so
## the cap cannot be defeated by the yaw rotation below. It only binds a model that is WIDE for its
## height (a flat roadway, a plaza pad); a tower's scale is set by target_height alone.
const FIT_RADIUS := 0.823  # 0.866 apothem * 0.95

## archetype_id -> { glb, albedo, normal, orm, target_height, yaw, foundation, fit_radius }
##   target_height : world height the model is scaled to (the procedural read it replaces).
##   yaw           : rotation that presents the model's front to the fixed game camera.
##   foundation    : procedural archetype drawn under the model ("" = no ground).
##   fit_radius    : optional width cap (default FIT_RADIUS); 0.0 disables the cap.
const TILES: Dictionary = {
	"skyscraper_monolith": {
		"glb": "res://assets/generated/models/tile_skyscraper_monolith_v2.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_monolith_v2_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_monolith_v2_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_monolith_v2_orm.png",
		# The procedural monolith (shaft + penthouse + spire) reads ~2.25 tall; match its weight.
		"target_height": 2.25,
		# Camera never orbits (yaw 45, pitch 35): PI*0.25 presents a Blender -Y front to it.
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"skyscraper_stepped": {
		"glb": "res://assets/generated/models/tile_skyscraper_stepped.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_stepped_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_stepped_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_stepped_orm.png",
		"target_height": 2.05,
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"skyscraper_twin_spire": {
		"glb": "res://assets/generated/models/tile_skyscraper_twin_spire.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_twin_spire_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_twin_spire_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_twin_spire_orm.png",
		# Two spires from a shared podium: the tallest of the three block variants.
		"target_height": 2.35,
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"skyscraper_helipad": {
		"glb": "res://assets/generated/models/tile_skyscraper_helipad.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_helipad_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_helipad_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_helipad_orm.png",
		# Squat and broad rather than tall: the outrigger pad wants width, not height.
		"target_height": 1.95,
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"commercial_district": {
		"glb": "res://assets/generated/models/tile_commercial_district.glb",
		"albedo": "res://assets/generated/models/tile_commercial_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_commercial_district_normal.png",
		"orm": "res://assets/generated/models/tile_commercial_district_orm.png",
		# Districts are BUILDABLE ground: kept low so the block reads as a city block walked past,
		# never occluding the lane (a tower placed here replaces the block with a street lot).
		"target_height": 0.90,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	"industrial_district": {
		"glb": "res://assets/generated/models/tile_industrial_district.glb",
		"albedo": "res://assets/generated/models/tile_industrial_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_industrial_district_normal.png",
		"orm": "res://assets/generated/models/tile_industrial_district_orm.png",
		"target_height": 0.85,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	"residential_district": {
		"glb": "res://assets/generated/models/tile_residential_district.glb",
		"albedo": "res://assets/generated/models/tile_residential_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_residential_district_normal.png",
		"orm": "res://assets/generated/models/tile_residential_district_orm.png",
		# Tenements stack higher than the other blocks; still well under the tower cap.
		"target_height": 0.98,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	"plaza_district": {
		"glb": "res://assets/generated/models/tile_plaza_district.glb",
		"albedo": "res://assets/generated/models/tile_plaza_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_plaza_district_normal.png",
		"orm": "res://assets/generated/models/tile_plaza_district_orm.png",
		# Fountain, benches and the ad totem: an open plaza, so it stays low and reads by breadth.
		"target_height": 0.85,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	# --- Ground tiles -------------------------------------------------------------------------
	# NOTE: the roadway is NOT authored any more. The old `road_tile` GLB was a narrow Z-aligned band
	# whose baked cyan lane markings were the loudest thing on the board, and path hexes are never
	# rotated, so its band never followed the road. A path hex now draws the procedural `road_tile`
	# (BiomeTileModels._build_road_tile), which is its PAVEMENT, and PathView lays the shaped
	# carriageway over it (RoadTileModels). These three lots are SURFACES, not objects: their footprint is what matters, so the width
	# cap sets their scale and target_height is only an unreachable upper bound (the boot line names
	# them WIDTH-CAPPED).
	"street_lot_crosswalk": {
		"glb": "res://assets/generated/models/tile_street_lot_crosswalk.glb",
		"albedo": "res://assets/generated/models/tile_street_lot_crosswalk_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_street_lot_crosswalk_normal.png",
		"orm": "res://assets/generated/models/tile_street_lot_crosswalk_orm.png",
		"target_height": 0.30,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.74, 0.76, 0.80),
		"foundation": "street_foundation",
	},
	"street_lot_plaza": {
		"glb": "res://assets/generated/models/tile_street_lot_plaza.glb",
		"albedo": "res://assets/generated/models/tile_street_lot_plaza_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_street_lot_plaza_normal.png",
		"orm": "res://assets/generated/models/tile_street_lot_plaza_orm.png",
		# Its lamp post makes this model tall for its width, so a low target lets the HEIGHT term
		# bind and shrink the whole pad into the middle of the hex. The target is set high enough
		# that the width cap takes over and the pad fills its hex (the lamp lands ~0.8 tall).
		"target_height": 0.90,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"foundation": "street_foundation",
	},
	"street_lot_utility": {
		"glb": "res://assets/generated/models/tile_street_lot_utility.glb",
		"albedo": "res://assets/generated/models/tile_street_lot_utility_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_street_lot_utility_normal.png",
		"orm": "res://assets/generated/models/tile_street_lot_utility_orm.png",
		"target_height": 0.30,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"foundation": "street_foundation",
	},
}

static var _cache: Dictionary = {}

## Which biome the kit in [constant TILES] belongs to. **A tile may only be drawn on ground of its own
## biome.** Every tile registered so far is part of the Urban Center kit, so this is the default for an
## entry that does not say otherwise; a second district's kit sets `"biome"` in its own entry.
##
## The filter is load-bearing rather than tidiness: a new district's `BiomeData` starts by reusing the
## existing archetype ids (that is how a district gets ground at all before its own kit exists), and
## without this the Cooling Basin would grow urban skyscrapers over its own salt flats.
const TILE_BIOME: String = "urban_center"


static func has_authored(archetype_id: String) -> bool:
	return TILES.has(archetype_id)


## True when [param archetype_id] is authored AND belongs to [param biome_id]. An EMPTY
## [param biome_id] means "do not judge the biome" — the icon renderer, the ghost preview and the
## capture harness ask for an archetype without knowing where it will end up standing.
static func is_authored_for_biome(archetype_id: String, biome_id: String = "") -> bool:
	if not TILES.has(archetype_id):
		return false
	if biome_id.is_empty():
		return true
	return String((TILES[archetype_id] as Dictionary).get("biome", TILE_BIOME)) == biome_id


static func clear_cache() -> void:
	_cache.clear()


## Returns { mesh: ArrayMesh, material: Material, foundation: String }, or {} when the archetype is
## not authored, is authored for a DIFFERENT biome than [param biome_id], or its GLB is unavailable
## (in which case a procedural fallback is expected).
static func get_entry(archetype_id: String, biome_id: String = "") -> Dictionary:
	if not is_authored_for_biome(archetype_id, biome_id):
		return {}
	if _cache.has(archetype_id):
		return _cache[archetype_id] as Dictionary
	var entry: Dictionary = _build_entry(archetype_id)
	_cache[archetype_id] = entry
	return entry


static func _build_entry(archetype_id: String) -> Dictionary:
	var cfg: Dictionary = TILES[archetype_id]
	var glb_path: String = String(cfg["glb"])
	# Type-hint-free exists(): a hinted exists(path, "PackedScene") can be FALSE for an imported
	# .glb in an exported build even when the scene is present (the Sanctum's documented trap).
	if not ResourceLoader.exists(glb_path):
		push_error("AuthoredTileModels: no GLB for '%s' at %s -- keeping the procedural tile." % [archetype_id, glb_path])
		return {}
	var scene: PackedScene = load(glb_path) as PackedScene
	if scene == null:
		push_error("AuthoredTileModels: failed to load %s -- keeping the procedural tile." % glb_path)
		return {}

	var probe: Node = scene.instantiate()
	var parts: Array = []
	_walk(probe, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		push_error("AuthoredTileModels: %s has no mesh instances -- keeping the procedural tile." % glb_path)
		probe.free()
		return {}

	var bounds: AABB = _bounds_of(parts)
	if bounds.size.y <= 0.0001:
		push_error("AuthoredTileModels: %s has no height -- keeping the procedural tile." % glb_path)
		probe.free()
		return {}

	var target_h: float = float(cfg.get("target_height", 2.0))
	var fit_r: float = float(cfg.get("fit_radius", FIT_RADIUS))
	var fit: Dictionary = fit_into_hex(parts, target_h, fit_r, float(cfg.get("yaw", 0.0)))

	var material: Material = _build_material(cfg, archetype_id)

	var mesh: ArrayMesh = bake_parts(parts, fit["xform"], material, bool(cfg.get("flat_normals", false)))
	probe.free()

	print("[AuthoredTileModels] '%s': %.0f tris, source size %s -> scaled x%.3f to h=%.2f (target %.2f%s)" % [
		archetype_id, _tri_count(mesh), str(bounds.size), float(fit["scale"]), mesh.get_aabb().size.y, target_h,
		", WIDTH-CAPPED" if bool(fit["capped"]) else ""])

	return {
		"mesh": mesh,
		"material": material,
		"foundation": String(cfg.get("foundation", "")),
		"target_height": target_h,
		"capped": bool(fit["capped"]),
	}


## The shared hex-fit: a uniform scale that makes the model fit inside ONE hex, then a recentre on the
## hex and a grounding of the base at Y = 0. Two terms, and the SMALLER wins:
##   * the HEIGHT target (`target_height / bounds.size.y`), and
##   * the WIDTH cap, the model's XZ bounding CIRCLE against `fit_radius` (the hex inradius, 0.866,
##     minus a hair). The circle, not the AABB, so the `yaw` cannot rotate a corner out past it.
## `capped` reports which term bound. A tower is sized by its height; a WIDE, FLAT tile (a roadway, a
## plaza pad, a fenced lot) is sized by its footprint, so "scale to 0.9 tall" cannot turn a 3:1 slab
## into a barge across three neighbours.
##
## `AuthoredTileModels._build_entry` uses this for every terrain tile and `SanctumModel` uses it for
## the single-hex Sanctum, so "fits in one hex" has exactly one definition in this project. Returns
## { xform, scale, capped }.
static func fit_into_hex(parts: Array, target_height: float, fit_radius: float, yaw: float) -> Dictionary:
	var bounds: AABB = _bounds_of(parts)
	var s: float = target_height / maxf(bounds.size.y, 0.0001)
	var half_diag: float = 0.5 * sqrt(bounds.size.x * bounds.size.x + bounds.size.z * bounds.size.z)
	var capped := false
	if fit_radius > 0.0 and half_diag > 0.0001:
		var s_fit: float = fit_radius / half_diag
		if s_fit < s:
			s = s_fit
			capped = true
	var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	# Map the model's ground-center (x/z center, y bottom) onto the origin: recenters the hex and
	# drops the base onto Y = 0.
	var pivot := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	return {
		"xform": Transform3D(basis, -(basis * pivot)),
		"scale": s,
		"capped": capped,
	}


## Builds the tile's material from the registry's OWN texture paths. Keeping the albedo, normal and
## ORM beside the GLB in one entry means a re-taken model cannot leave a stale side file pointing at
## the previous take's textures — the drift a per-tile `.tres` invites.
static func _build_material(cfg: Dictionary, archetype_id: String) -> Material:
	var albedo_path: String = String(cfg.get("albedo", ""))
	if albedo_path.is_empty() or not ResourceLoader.exists(albedo_path):
		push_warning("AuthoredTileModels: '%s' has no albedo; using the model's own surface materials." % archetype_id)
		return null
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(albedo_path) as Texture2D
	# Optional value trim. Needed because a `flat_normals` tile is fully lit by construction, so a
	# surface whose CONCEPT is dark wet asphalt (road, crosswalk) otherwise bounces pale and competes
	# with the buildings. The tint moves such a tile back to its own value without touching others.
	var tint: Color = cfg.get("albedo_tint", Color.WHITE)
	mat.albedo_color = tint
	var normal_path: String = String(cfg.get("normal", ""))
	if not normal_path.is_empty() and ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = 1.0
	var orm_path: String = String(cfg.get("orm", ""))
	if not orm_path.is_empty() and ResourceLoader.exists(orm_path):
		mat.roughness_texture = load(orm_path) as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	# main.tscn has no reflection source: a metallic surface renders black.
	mat.metallic = 0.0
	mat.roughness = 1.0
	return mat


## Bakes [param norm] into every mesh instance's vertices/normals/tangents, producing one normalized
## [ArrayMesh] (one surface per source surface) ready for the MultiMesh path. A null [param material]
## keeps each surface's OWN material (the Sanctum's single baked albedo), which is what a one-off
## landmark wants; the tile registry passes a rebuilt material instead.
static func bake_parts(parts: Array, norm: Transform3D, material: Material, flat_normals: bool = false) -> ArrayMesh:
	var out := ArrayMesh.new()
	var basis: Basis = norm.basis
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		var src: Mesh = mi.mesh
		if src == null:
			continue
		var xform: Transform3D = norm * (e["xform"] as Transform3D)
		for si: int in range(src.get_surface_count()):
			var arrays: Array = src.surface_get_arrays(si)
			if arrays.is_empty() or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vi: int in range(verts.size()):
				verts[vi] = xform * verts[vi]
			arrays[Mesh.ARRAY_VERTEX] = verts
			if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for ni: int in range(normals.size()):
					normals[ni] = Vector3.UP if flat_normals else (basis * normals[ni]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
			if arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
				var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for ti: int in range(0, tangents.size(), 4):
					var t := Vector3(tangents[ti], tangents[ti + 1], tangents[ti + 2])
					t = (basis * t).normalized()
					tangents[ti] = t.x
					tangents[ti + 1] = t.y
					tangents[ti + 2] = t.z
				arrays[Mesh.ARRAY_TANGENT] = tangents
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var surf: int = out.get_surface_count() - 1
			var use_mat: Material = material
			if use_mat == null:
				use_mat = src.surface_get_material(si)
			if use_mat != null:
				out.surface_set_material(surf, use_mat)
	return out


static func _walk(n: Node, xform: Transform3D, out: Array) -> void:
	# Compose transforms by hand: a node NOT in the tree reports an identity global_transform.
	var t: Transform3D = xform
	if n is Node3D:
		t = xform * (n as Node3D).transform
	if n is MeshInstance3D:
		out.append({"node": n, "xform": t})
	for c: Node in n.get_children():
		_walk(c, t, out)


static func _bounds_of(parts: Array) -> AABB:
	var aabb := AABB()
	var first := true
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var w: AABB = (e["xform"] as Transform3D) * mi.mesh.get_aabb()
		if first:
			aabb = w
			first = false
		else:
			aabb = aabb.merge(w)
	return aabb


static func _tri_count(mesh: ArrayMesh) -> int:
	var total := 0
	for si: int in range(mesh.get_surface_count()):
		var idx: PackedInt32Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
		total += int(idx.size() / 3.0)
	return total
