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
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")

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
		var foundation: String = String(entry.get("foundation", ""))
		var depth: float = float(entry.get("depth", 0.0))
		if bool(entry.get("patch", false)):
			# A PATCH asset is authored to a FOOTPRINT, not to a hex (`ROADMAP.md` §17): it crosses hex
			# edges by design and stands on the cleared ground its composition hex draws, so it must NOT
			# carry a foundation — a pad under a footprint object is exactly the hex-shaped ground the
			# fabric slice removed.
			assert(foundation.is_empty(),
				"'%s' is a PATCH and must not declare a foundation (patches carry no pad)" % id)
		elif depth > 0.005:
			# A tile with DEPTH carries its own ground: the hex's foundation slab is not drawn (its top
			# face sits at Y = 0 and would cap the hole — `_build_entry` drops it loudly). What has to
			# hold instead is that the tile's own plate really does COVER the hex, or an unslabbed hex
			# is a hole in the board.
			assert(foundation.is_empty(),
				"'%s' has depth and declares a foundation, which caps its own hole" % id)
			var mesh: ArrayMesh = entry.get("mesh") as ArrayMesh
			var reach: float = 0.0
			for s: int in range(mesh.get_surface_count()):
				var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for v: Vector3 in verts:
					reach = maxf(reach, maxf(absf(v.x), absf(v.x * 0.5) + 0.866025 * absf(v.z)))
			assert(reach >= 0.95 * APOTHEM,
				"'%s' draws no foundation, so its own plate must fill the hex; it reaches only %.3f of the %.3f apothem"
					% [id, reach, APOTHEM])
		else:
			assert(not foundation.is_empty(),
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
		# DEPTH: a tile may descend below its own ground plane (an open rift, a shaft mouth). Then the
		# mesh reaches down by `depth` and the ceiling and the height target both apply to what stands
		# ABOVE grade, not to the total extent — the hole is not "height".
		var depth: float = float(entry.get("depth", 0.0))
		var above: float = aabb.size.y - depth

		assert(absf(aabb.position.y + depth) <= 0.03,
			"'%s' ground plane is at Y = %.3f, expected ~0 (grounded), with %.2f of depth below it"
				% [id, aabb.position.y + depth, depth])
		assert(above <= MAX_TILE_HEIGHT + 0.05,
			"'%s' stands %.2f above grade, over the %.2f tile ceiling" % [id, above, MAX_TILE_HEIGHT])

		# Centred on the hex, and inside it. Measured on the ACTUAL VERTICES, not the bounding box:
		# the AABB of a rotated model is a conservative envelope whose corner is usually empty space,
		# and it rejected an elongated tile that fits the hex comfortably. A pointy-top hex (corners
		# on +/-z at radius 1.0, flats facing +/-x at 0.866) is two half-planes: |x| <= 0.866 and
		# 0.5*|x| + 0.866*|z| <= 0.866.
		#
		# A PATCH is exempt: it is authored to a WIDTH and its silhouette is free to cross hex edges
		# by design, so containment in one hex is the one thing it must NOT do. What has to hold
		# instead is the fit's own contract — that the baked footprint really measures its declared
		# width. That is checked by un-rotating the baked mesh by the placement's yaw and taking the
		# long side of the recovered (unrotated) box, exactly the quantity `fit_into_patch` sized.
		if bool(entry.get("patch", false)):
			var declared: float = float((_AuthoredTileModels.TILES[id] as Dictionary).get("target_width", 0.0))
			var yaw: float = float((_AuthoredTileModels.TILES[id] as Dictionary).get("yaw", 0.0))
			var cos_y: float = cos(yaw)
			var sin_y: float = sin(yaw)
			var min_x: float = 1e9
			var max_x: float = -1e9
			var min_z: float = 1e9
			var max_z: float = -1e9
			for s_p: int in range(mesh.get_surface_count()):
				for v: Vector3 in mesh.surface_get_arrays(s_p)[Mesh.ARRAY_VERTEX]:
					# Un-rotate by the yaw (the inverse of Basis(UP, yaw)): the frame the width was
					# measured in before the placement turned the block.
					var rx: float = v.x * cos_y - v.z * sin_y
					var rz: float = v.x * sin_y + v.z * cos_y
					min_x = minf(min_x, rx)
					max_x = maxf(max_x, rx)
					min_z = minf(min_z, rz)
					max_z = maxf(max_z, rz)
			var measured: float = maxf(max_x - min_x, max_z - min_z)
			assert(absf(measured - declared) <= 0.02,
				"'%s' is a %.2f-wide PATCH; its baked footprint measures %.2f (the width fit regressed)"
					% [id, declared, measured])
			continue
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
			assert(above <= target + 0.05,
				"'%s' is width-capped yet stands %.2f tall, over its %.2f target"
					% [id, above, target])
		else:
			assert(absf(above - target) <= 0.05,
				"'%s' stands %.2f above grade, expected ~%.2f" % [id, above, target])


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
		var entry: Dictionary = _AuthoredTileModels.get_entry(id)
		var mat: StandardMaterial3D = entry.get("material") as StandardMaterial3D
		assert(mat != null, "'%s' has no material" % id)
		var albedo: Texture2D = mat.albedo_texture
		assert(albedo != null, "'%s' material has no albedo texture" % id)
		# A GLB bake ships at 2048+. Two kinds of tile legitimately wear a SMALLER map instead: an authored
		# CAVITY, and any tile that wears one of the district's own GROUND SURFACE maps so it reads as the
		# same material as the ground it stands in — both are drawn at the surface's own scale, so a
		# bigger file would buy nothing. Read the albedo from the REGISTRY (the resolved entry carries the
		# mesh and material, not the config).
		var min_res: int = 2048
		var cfg: Dictionary = _AuthoredTileModels.TILES[id] as Dictionary
		if entry.has("procedural") or _is_ground_surface_map(String(cfg.get("albedo", ""))):
			min_res = 512
		assert(mini(albedo.get_width(), albedo.get_height()) >= min_res,
			"'%s' albedo is only %dx%d; expected at least %d"
				% [id, albedo.get_width(), albedo.get_height(), min_res])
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
##
## Checked in EVERY biome that authors tiles, not just the city: a district kit names its own ground, and
## a foundation that fits under a city block can still be wrong on a lakebed.
func test_06_every_foundation_is_one_hex_and_flat() -> void:
	var biomes: Array[BiomeData] = _BiomeLibrary.load_biomes()
	assert(not biomes.is_empty(), "no biomes registered")
	for b: BiomeData in biomes:
		for id: String in _tile_ids():
			if not _AuthoredTileModels.is_authored_for_biome(id, b.id):
				continue
			var entry_d: Dictionary = _AuthoredTileModels.get_entry(id, b.id)
			# A PATCH block carries no pad by design (`ROADMAP.md` §17): it stands on the cleared
			# ground its composition hex draws, so there is no foundation shape to validate for it.
			if bool(entry_d.get("patch", false)):
				continue
			var found_id: String = String(entry_d.get("foundation", ""))
			# A tile with depth declares no foundation ON PURPOSE (test_01 says why: the slab would cap
			# its cavity), so there is no foundation shape to validate for it.
			if found_id.is_empty() and float(entry_d.get("depth", 0.0)) > 0.005:
				continue
			assert(not found_id.is_empty(), "'%s' declares no foundation" % id)
			for in_zone in [false, true]:
				var mesh: ArrayMesh = _BiomeTileModels.get_tile_mesh(b, found_id, in_zone)
				assert(mesh != null and mesh.get_surface_count() > 0,
					"foundation '%s' (for '%s', biome '%s', in_zone=%s) produced no mesh"
						% [found_id, id, b.id, in_zone])
				var aabb: AABB = mesh.get_aabb()
				# Pointy-top hex of radius 1.0: +/-0.866 across the flats (x), +/-1.0 across the corners.
				assert(aabb.size.x <= 1.80,
					"foundation '%s' is %.2f wide; a hex is only 1.73" % [found_id, aabb.size.x])
				assert(aabb.size.z <= 2.05,
					"foundation '%s' is %.2f deep; a hex is only 2.0" % [found_id, aabb.size.z])
				assert(aabb.position.y + aabb.size.y <= MAX_FOUNDATION_TOP,
					"foundation '%s' rises to Y=%.2f; a base must stay low or it hides units"
						% [found_id, aabb.position.y + aabb.size.y])


## DEPTH: a tile may descend BELOW its own ground plane — an open rift, a shaft mouth, a sunken trench
## — and two things about the fit are load-bearing for that, both checked here on synthetic meshes so
## the capability is proven without waiting on any art.
##
##   1. The scale must come from what stands ABOVE grade. Deriving it from the full extent (the old
##      rule) makes a deep tile eat its own height budget: a 0.6-tall tile with a 0.5-deep hole scales
##      as if it were 1.1 tall, so its surface lands at half the intended height.
##   2. The GRADE plane must land on Y = 0 — not the model's lowest point. Grounding the bottom (the old
##      rule) floats the whole tile up by the depth of its hole, which is exactly how a "shaft" renders
##      as a decal sitting on the ground.
func test_07_a_tile_may_descend_below_grade() -> void:
	# A narrow pillar standing 0.6 ABOVE grade, on top of a shaft descending 0.5 below it — the shape
	# of a real depth tile (a shaft mouth with something standing at its edge). Narrow on purpose, so
	# the height term sizes it: on a WIDE model the hex apothem's width cap binds first and the scale
	# says nothing about the height rule.
	# NOTE: the offset goes in the part's XFORM, not in `MeshInstance3D.position` — `_bounds_of` reads
	# `xform * mesh.get_aabb()`, so a node position set directly is invisible to it (this test read
	# 0.182 instead of 0.364 for the depth until that was found).
	var pillar := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.3, 0.6, 0.3)
	pillar.mesh = am
	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.3, 0.5, 0.3)
	shaft.mesh = sm
	var parts: Array = [
		{"node": pillar, "xform": Transform3D(Basis(), Vector3(0.0, 0.30, 0.0))},   # spans Y  0.00 .. 0.60
		{"node": shaft, "xform": Transform3D(Basis(), Vector3(0.0, -0.25, 0.0))},   # spans Y -0.50 .. 0.00
	]

	# WITHOUT a declared grade, the old behaviour stands (and is the bug): the lowest point — the bottom
	# of the shaft — is grounded, so the whole 1.1-tall model is squeezed into the height budget and the
	# hole ends up ABOVE the ground as a lump. This half is also the backward-compatibility guarantee:
	# every tile shipped before depth existed takes this exact path.
	var plain: Dictionary = _AuthoredTileModels.fit_into_hex(parts, 0.60, 0.823, 0.0)
	assert(is_equal_approx(float(plain["depth"]), 0.0),
		"an undeclared grade must report no depth, got %.3f" % float(plain["depth"]))
	var plain_probe := Node3D.new()
	plain_probe.transform = plain["xform"] as Transform3D
	var plain_grade: Vector3 = plain_probe.transform * Vector3(0.0, 0.0, 0.0)
	# The lift-off is depth * (target / full extent) = 0.50 * (0.60 / 1.10) = 0.273: the hole's rim
	# stands 0.27 clear of the hex and the visible pillar is only 0.33 of its 0.60 — the shaft ate a
	# third of the building as well as floating it.
	assert(plain_grade.y > 0.20,
		"with no declared grade the model's own floor must float up off the hex (expected ~0.27), got %.3f"
			% plain_grade.y)
	assert(absf((plain_probe.transform * Vector3(0.0, 0.60, 0.0)).y - 0.60) < 0.02,
		"the old rule still fits the whole model inside the height budget, top at target height")
	plain_probe.free()

	# WITH the grade declared at Y = 0, the surface lands on Y = 0 and the shaft descends below it.
	var fit: Dictionary = _AuthoredTileModels.fit_into_hex(parts, 0.60, 0.823, 0.0, 0.0)
	var depth: float = float(fit["depth"])
	assert(absf(depth - 0.50) < 0.01, "the shaft's depth must survive the fit, got %.3f" % depth)
	var probe := Node3D.new()
	probe.transform = fit["xform"] as Transform3D
	var grade_plane: Vector3 = probe.transform * Vector3(0.0, 0.0, 0.0)
	assert(absf(grade_plane.y) < 0.001,
		"the declared grade plane must land on Y = 0, got %.3f" % grade_plane.y)
	# The scale came from the 0.6 that stands above grade, so the pillar reaches its full 0.60 — with the
	# old rule it would come out at 0.60 * 0.60/1.10 = 0.33, i.e. a shaft that eats its own building.
	var pillar_top: Vector3 = probe.transform * Vector3(0.0, 0.60, 0.0)
	assert(absf(pillar_top.y - 0.60) < 0.01,
		"the above-grade height must scale to its target (0.60), got %.3f" % pillar_top.y)
	var shaft_bottom: Vector3 = probe.transform * Vector3(0.0, -0.50, 0.0)
	assert(absf(shaft_bottom.y + depth) < 0.01,
		"the shaft bottom must sit at -depth (%.3f), got %.3f" % [-depth, shaft_bottom.y])
	assert(depth <= _AuthoredTileModels.MAX_TILE_DEPTH,
		"the fixture must stay inside the depth cap; got %.2f" % depth)
	probe.free()
	# The fixture's own nodes are freed with it: a MeshInstance3D left alive holds a rasterizer page and
	# the headless run reports it as a leak at exit.
	pillar.free()
	shaft.free()


## The registry-driven half: any tile that DOES have depth must obey the two rules that are silent in a
## screenshot — it may not be capped by a foundation (a foundation's top face sits at Y = 0 and would
## hide the hole, which is precisely the decal artifact depth exists to remove), and it must carry its
## own ground plate raised just clear of the hex's ground so the two do not z-fight.
func test_08_every_depth_tile_declares_its_grade_and_keeps_its_hole_open() -> void:
	var checked: int = 0
	for id: String in _tile_ids():
		var entry: Dictionary = _AuthoredTileModels.get_entry(id)
		var depth: float = float(entry.get("depth", 0.0))
		if depth <= 0.005:
			continue
		checked += 1
		assert(String(entry.get("foundation", "")).is_empty(),
			"'%s' has %.2f of depth but draws a foundation, which caps its hole" % [id, depth])
		# NO lift is required. It exists to keep a depth tile's own ground plate clear of the hex's
		# ground — but a depth tile never has a foundation (the rule above), so nothing is ever drawn
		# under it and there is nothing to fight. The key stays available as a deliberate nudge.
		assert(depth <= _AuthoredTileModels.MAX_TILE_DEPTH,
			"'%s' descends %.2f, past the %.2f cap" % [id, depth, _AuthoredTileModels.MAX_TILE_DEPTH])
		var mesh: ArrayMesh = entry.get("mesh") as ArrayMesh
		assert(mesh != null, "'%s' has no mesh to check its grade plane" % id)
		assert(absf(mesh.get_aabb().position.y + depth) < 0.02,
			"'%s' should reach %.3f below Y=0 for its depth, reaches %.3f"
				% [id, -depth, mesh.get_aabb().position.y])
	# Not an assertion: the first depth tile is art that has not been generated yet, so this documents
	# the state honestly instead of failing until a model exists.
	if checked == 0:
		print("[test_biome_authored_tiles] no depth tile registered yet; the rules above are unexercised")


## The procedural shaft's own rules. Unlike a GLB tile, its geometry is authored, so what has to be
## guarded is the THING THE ART IS FOR — that the shaft is genuinely open and genuinely deep — not a
## scale factor. Both rules come from measured failures: an image-to-3D take whose bore was 33% of its
## footprint was unreadable at play zoom, and a collar whose own grate capped its bore read as a decal.
func test_09_the_intake_shaft_is_open_and_generous() -> void:
	var id := "basin_intake_shaft"
	assert(_AuthoredTileModels.is_authored_for_biome(id), "the Basin's intake shaft must be registered")
	var cfg: Dictionary = _AuthoredTileModels.TILES[id]
	assert(cfg.has("procedural"), "'%s' is a cavity: its geometry has to be authored, not generated" % id)
	assert(bool(cfg.get("vertex_colors", false)),
		"'%s' must use vertex colours, or its depth darkening and water tint cannot show" % id)

	var build: Dictionary = TileCavityBuilder.INTAKE_SHAFT_DEFAULTS.duplicate()
	for k: Variant in (cfg.get("build", {}) as Dictionary):
		build[k] = (cfg["build"] as Dictionary)[k]
	var rim: float = float(build["rim_height"])
	var bore: float = float(build["bore_radius"])
	var water: float = float(build["water_y"])
	# The bar is against the RIM's own width, not the hex's: the mouth has to dominate the tile it sits
	# in (the two failed image-to-3D takes came in at 33% of their footprint and read as dimples).
	var rim_apothem: float = float(build["rim_apothem"])

	assert(bore >= 0.45 * rim_apothem,
		"'%s' bore radius %.3f is under 45%% of its rim's apothem (%.3f) — it will read as a dimple, not a shaft"
			% [id, bore, 0.45 * rim_apothem])
	assert(water < rim - 0.15,
		"'%s' has only %.3f of visible descent; the water is the shaft's floor and has to sit well below the rim"
			% [id, rim - water])

	var mesh: ArrayMesh = _AuthoredTileModels.get_entry(id).get("mesh") as ArrayMesh
	assert(mesh != null, "'%s' has no baked mesh" % id)
	var tris: int = 0
	for s: int in range(mesh.get_surface_count()):
		tris += mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3
	assert(tris <= 2000, "'%s' costs %d tris; an authored cavity should be a few hundred" % [id, tris])

	# THE OPEN RULE, measured on the geometry: inside the bore and above the water there must be no
	# large upward-facing surface. A cap (or a grate) is exactly that, and it is what made the collar
	# dead-ended. Small upward faces are fine — they are the rungs' top sides.
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst_area: float = 0.0
	var worst_at := Vector3.ZERO
	var i: int = 0
	while i + 2 < verts.size():
		var a: Vector3 = verts[i]
		var b: Vector3 = verts[i + 1]
		var c: Vector3 = verts[i + 2]
		i += 3
		if a.y <= water + 0.01 or b.y <= water + 0.01 or c.y <= water + 0.01:
			continue
		if Vector3(a.x, 0.0, a.z).length() > bore or Vector3(b.x, 0.0, b.z).length() > bore \
				or Vector3(c.x, 0.0, c.z).length() > bore:
			continue
		var cross: Vector3 = (b - a).cross(c - a)
		var area: float = 0.5 * cross.length()
		var upness: float = absf(cross.normalized().y) if cross.length() > 0.000001 else 0.0
		if upness < 0.5:
			continue
		if area > worst_area:
			worst_area = area
			worst_at = a
	assert(worst_area < 0.02,
		"'%s' has a %.3f-area %s-facing surface inside the bore above the water (at %s): the shaft is CAPPED"
			% [id, worst_area, "up", str(worst_at)])


## True when an albedo path is one of the terrain's registered GROUND SURFACE maps (TerrainView's own
## table, never a naming convention): a tile wearing the surface it stands in cannot out-resolve the
## ground around it, so the surface's resolution is the right one for both.
static func _is_ground_surface_map(path: String) -> bool:
	if path.is_empty():
		return false
	var tv: GDScript = load("res://scripts/world/terrain_view.gd")
	# A constant is read through the script's constant map, not as a property: `tv.GROUND_SURFACES`
	# silently yields null for an uninstantiated script, which is how this check first passed nothing.
	var surfaces: Dictionary = tv.get_script_constant_map().get("GROUND_SURFACES", {}) as Dictionary
	for surf_id: String in surfaces:
		if String((surfaces[surf_id] as Dictionary).get("albedo", "")) == path:
			return true
	return false


## The shaft's SILHOUETTE rules — the ones this tile taught the hard way.
##
## Three passes went into this tile's SURFACE (the lip's tint, the crack texture's scale and projection,
## the direction of its normals) and it kept rendering in game as a "hex nut", because none of them
## touched the SHAPE: a uniform-height plate filling the hex, with a vertical skirt all round it and a
## perfectly centred circular bore, is a washer however it is painted. These four assertions ARE that
## shape, so a future edit that quietly reverts to one is caught here instead of in a playtest frame.
func test_10_the_intake_shaft_is_not_a_washer() -> void:
	var cfg: Dictionary = _AuthoredTileModels.TILES["basin_intake_shaft"]
	var build: Dictionary = TileCavityBuilder.INTAKE_SHAFT_DEFAULTS.duplicate()
	for k: Variant in (cfg.get("build", {}) as Dictionary):
		build[k] = (cfg["build"] as Dictionary)[k]

	# 1. The mouth is OFF-CENTRE. A circle concentric with the hexagon it sits in reads as a machined
	#    part; a break that is off to one side reads as crust that gave way where it was weakest.
	var off: Vector2 = build["mouth_offset"]
	assert(off.length() >= 0.03,
		"the mouth must be offset from the hex's centre, got %.3f" % off.length())

	# 2. The mouth's rim is BROKEN per vertex, and INWARD only — inward so the break can only ever
	#    remove crust, never open a gap between the crust's edge and the pipe's wall.
	assert(float(build["mouth_jitter"]) >= 0.01,
		"the mouth's rim must be broken per vertex, got %.3f" % float(build["mouth_jitter"]))

	# 3. The crust TAPERS to grade, so it has no plate edge and no skirt for the eye to read as a rim.
	assert(float(build["crust_edge_h"]) <= 0.02,
		"the crust's edge must sit at grade (<= 0.02): a raised edge all round is a plate, got %.3f"
			% float(build["crust_edge_h"]))

	# 4. ...and the pipe's wall stays inside the mouth's SMALLEST radius, so its joint lips can never
	#    poke out past the break and re-cap the hole with a collar of their own.
	var smallest_mouth: float = float(build["bore_radius"]) - float(build["mouth_jitter"])
	var pipe_lip: float = float(build["pipe_radius"]) + float(build["segment_lip"])
	assert(pipe_lip <= smallest_mouth + 0.006,
		"the pipe's lip (%.3f) may not outgrow the mouth's smallest radius (%.3f)"
			% [pipe_lip, smallest_mouth])

	# 5. THE OUTLINE IS NOT A HEXAGON. This is the assertion the fourth pass needed and the previous
	#    three did not have: the tile fills its own hex, so a crust ring laid on the hex's own boundary
	#    draws a hexagon with a hole in it — a washer — whatever its surface is doing. The mound is
	#    measured, not described: its reach around the ring has to vary by a real amount.
	var ring: Array = TileCavityBuilder._mound_ring(float(build["mound_radius"]), int(build["sides"]))
	var r_min: float = 99.0
	var r_max: float = 0.0
	for p: Vector3 in ring:
		var r: float = Vector2(p.x, p.z).length()
		r_min = minf(r_min, r)
		r_max = maxf(r_max, r)
	assert(r_max - r_min >= 0.06,
		"the crust mound must be an irregular blob, not a hexagon (reach varies by only %.3f)"
			% (r_max - r_min))

	# 6. ...it must still leave a RIM: the mound's smallest reach has to clear the mouth's furthest edge,
	#    or the taper inverts and the crust cuts into its own hole.
	var mouth_far: float = float(build["bore_radius"]) + Vector2(build["mouth_offset"]).length()
	assert(r_min > mouth_far,
		"the mound (min reach %.3f) must leave a rim around the mouth (reach %.3f)" % [r_min, mouth_far])

	# 7. ...and the flat base plate still COVERS the hex, because that is its entire job: with the mound
	#    no longer reaching the boundary, a plate that came up short would be a hole through the board.
	var plate: Array = TileCavityBuilder._crust_ring(
		float(build["rim_apothem"]), 0.0, int(build["sides"]))
	var plate_min: float = 99.0
	for p: Vector3 in plate:
		plate_min = minf(plate_min, Vector2(p.x, p.z).length())
	assert(plate_min >= float(build["rim_apothem"]) - 0.001,
		"the base plate must cover the hex: its smallest reach is %.3f against the flat %.3f"
			% [plate_min, float(build["rim_apothem"])])
