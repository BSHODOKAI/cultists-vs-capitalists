## Authored biome tile guard.
##
## The Urban Center tiles ship as authored GLBs (Ziva's image-to-3D tool) instead of procedural
## meshes. Four things can silently break them:
##   * the GLB failing to load — it would fall back to the procedural tile and nothing would say so,
##   * the load-time normalization over- or under-scaling it — a tile overflowing its hex, or
##     sunk into / floating above the ground,
##   * the surface stack unwiring — it renders flat, and
##   * the foundation archetype disappearing — the hex becomes a hole under the model.
##
## These iterate [code]AuthoredTileModels.TILES[/code] and read the real assets THROUGH it, so a new
## tile is covered the moment it is registered and a retired model take cannot stay green.
extends Node

const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")

## Hex inradius: geometry past this is inside a neighbouring hex.
const APOTHEM := 0.866
## Terrain is NOT bound by HexMath.TOWER_MAX_HEIGHT (1.5) — that caps player towers. A tile that
## rises past this would be a landmark the size of a tower.
const MAX_TILE_HEIGHT := 2.60
## A 40k-triangle tile is acceptable at the current view radius; a runaway export is not.
const MAX_TRIANGLES := 60000
## Every registered tile's ground base must stay low or it hides units walking past it.
const MAX_FOUNDATION_TOP := 0.50


func _tile_ids() -> Array:
	return _AuthoredTileModels.TILES.keys()


## Loads the exported GLB and normalizes it. A missing/renamed asset would otherwise degrade to the
## procedural tile with only a push_error in a log nobody reads.
func test_01_every_registered_tile_loads() -> void:
	var ids: Array = _tile_ids()
	assert(not ids.is_empty(), "No authored tiles are registered")
	for id: String in ids:
		var entry: Dictionary = _AuthoredTileModels.get_entry(id)
		assert(not entry.is_empty(),
			"'%s' has no authored entry: its GLB did not load (terrain would silently fall back)" % id)
		assert(entry.get("mesh") != null, "'%s' produced no mesh" % id)
		assert(entry.get("material") != null, "'%s' produced no material" % id)
		assert(String(entry.get("foundation", "")) != "",
			"'%s' has no foundation archetype: the hex would be a hole under the model" % id)


## The normalization contract, per tile: seated on the ground, inside its hex, and scaled to its
## declared height — UNLESS the width cap bound instead, which is the case for wide, flat ground
## tiles (there the footprint is the constraint and the height is whatever falls out of it).
func test_02_every_tile_is_grounded_scaled_and_inside_one_hex() -> void:
	for id: String in _tile_ids():
		var entry: Dictionary = _AuthoredTileModels.get_entry(id)
		var mesh: ArrayMesh = entry.get("mesh") as ArrayMesh
		assert(mesh != null, "'%s' has no baked mesh to measure" % id)
		var aabb: AABB = mesh.get_aabb()
		var target: float = float(entry.get("target_height", 0.0))

		assert(absf(aabb.position.y) <= 0.03,
			"'%s' base is at Y = %.3f, expected ~0 (grounded)" % [id, aabb.position.y])
		assert(aabb.size.y <= MAX_TILE_HEIGHT + 0.05,
			"'%s' is %.2f tall, over the %.2f tile ceiling" % [id, aabb.size.y, MAX_TILE_HEIGHT])

		# Centred on the hex, and inside it. Measured on the ACTUAL VERTICES, not the bounding box:
		# the AABB of a rotated model is a conservative envelope whose corner is usually empty space,
		# and it rejected an elongated tile that fits the hex comfortably. A pointy-top hex (corners
		# on +/-z at radius 1.0, flats facing +/-x at 0.866) is two half-planes: |x| <= 0.866 and
		# 0.5*|x| + 0.866*|z| <= 0.866.
		var worst_flat: float = 0.0
		var worst_x: float = 0.0
		var worst_at := Vector2.ZERO
		for s: int in range(mesh.get_surface_count()):
			var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				var wz: float = absf(v.z)
				var wx: float = absf(v.x)
				var flat_m: float = 0.5 * wx + 0.866 * wz
				if flat_m > worst_flat:
					worst_flat = flat_m
					worst_at = Vector2(v.x, v.z)
				worst_x = maxf(worst_x, wx)
		assert(worst_x <= APOTHEM,
			"'%s' reaches x = %.3f, past the hex flat at %.3f" % [id, worst_x, APOTHEM])
		assert(worst_flat <= APOTHEM,
			"'%s' reaches (x %.3f, z %.3f), crossing the 60-degree hex flat (0.5|x| + 0.866|z| = %.3f > %.3f)"
				% [id, worst_at.x, worst_at.y, worst_flat, APOTHEM])

		if bool(entry.get("capped", false)):
			# Width-capped: the footprint is the binding constraint, so it must be near the cap.
			assert(aabb.size.y <= target + 0.05,
				"'%s' is width-capped yet stands %.2f tall, over its %.2f target"
					% [id, aabb.size.y, target])
		else:
			assert(absf(aabb.size.y - target) <= 0.05,
				"'%s' is %.2f tall, expected ~%.2f" % [id, aabb.size.y, target])


func test_03_triangle_budget() -> void:
	for id: String in _tile_ids():
		var mesh: ArrayMesh = _AuthoredTileModels.get_entry(id).get("mesh") as ArrayMesh
		assert(mesh != null, "'%s' has no baked mesh to count" % id)
		var tris: int = 0
		for s: int in range(mesh.get_surface_count()):
			var idx: PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			tris += int(idx.size() / 3.0)
		assert(tris < MAX_TRIANGLES,
			"'%s' has %d triangles, budget is < %d" % [id, tris, MAX_TRIANGLES])


## The surface stack: a high-res albedo plus the derived normal and roughness maps, wired into the
## material the REGISTRY actually ships. Read THROUGH AuthoredTileModels rather than hardcoded
## paths — a hardcoded path stays green against a retired model take, which is exactly the silent
## drift this guard exists to catch.
func test_04_surface_stack_is_wired() -> void:
	for id: String in _tile_ids():
		var mat: StandardMaterial3D = _AuthoredTileModels.get_entry(id).get("material") as StandardMaterial3D
		assert(mat != null, "'%s' has no material" % id)
		var albedo: Texture2D = mat.albedo_texture
		assert(albedo != null, "'%s' material has no albedo texture" % id)
		assert(mini(albedo.get_width(), albedo.get_height()) >= 2048,
			"'%s' albedo is only %dx%d; expected a high-resolution map"
				% [id, albedo.get_width(), albedo.get_height()])
		assert(mat.normal_enabled and mat.normal_texture != null,
			"'%s' material must enable the derived normal map" % id)
		assert(mat.roughness_texture != null,
			"'%s' material must read roughness from the ORM map" % id)
		# main.tscn has no reflection source: a metallic surface renders black.
		assert(mat.metallic <= 0.10, "'%s' metallic is %.2f, must be <= 0.10" % [id, mat.metallic])


## The loud-fallback contract: an unauthored archetype returns {} so the caller draws the procedural
## tile. If this ever returned an entry, terrain would render a hole.
func test_05_unauthored_archetype_falls_back() -> void:
	var absent := "__not_an_archetype__"
	assert(not _AuthoredTileModels.has_authored(absent), "'%s' must not be authored" % absent)
	assert(_AuthoredTileModels.get_entry(absent).is_empty(),
		"An unauthored archetype must return {} so terrain falls back to the procedural tile")


## Every registered tile's GROUND base must exist as a real archetype and stay inside ONE hex: a
## base that overhangs steals buildable ground from its neighbours, and one that is tall hides units
## walking past. A missing foundation leaves the hex as a hole under the model.
func test_06_every_foundation_is_one_hex_and_flat() -> void:
	var b: BiomeData = load("res://data/biomes/urban_center.tres") as BiomeData
	assert(b != null, "urban_center biome did not load")
	for id: String in _tile_ids():
		var found_id: String = String(_AuthoredTileModels.get_entry(id).get("foundation", ""))
		assert(not found_id.is_empty(), "'%s' declares no foundation" % id)
		for in_zone in [false, true]:
			var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, found_id, in_zone)
			assert(mesh != null and mesh.get_surface_count() > 0,
				"foundation '%s' (for '%s', in_zone=%s) produced no mesh" % [found_id, id, in_zone])
			var aabb: AABB = mesh.get_aabb()
			# Pointy-top hex of radius 1.0: +/-0.866 across the flats (x), +/-1.0 across the corners.
			assert(aabb.size.x <= 1.80,
				"foundation '%s' is %.2f wide; a hex is only 1.73" % [found_id, aabb.size.x])
			assert(aabb.size.z <= 2.05,
				"foundation '%s' is %.2f deep; a hex is only 2.0" % [found_id, aabb.size.z])
			assert(aabb.position.y + aabb.size.y <= MAX_FOUNDATION_TOP,
				"foundation '%s' rises to Y=%.2f; a base must stay low or it hides units"
					% [found_id, aabb.position.y + aabb.size.y])
