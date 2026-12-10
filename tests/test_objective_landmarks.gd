## Objective landmark guard: the district's sites as PLACES.
##
## A site is the district's gameplay payload — claimable, capturable, and it changes what the ground does
## — and it used to be a ring, a fill and a floating glyph. The landmark layer adds the place: the
## district's own model of that site kind, on the site's hex.
##
## Two rules that are easy to get wrong and invisible in a screenshot:
##   * the model is resolved from the SITE HEX's OWN district, never the seam's borrowed display biome —
##     a site on a boundary must look like the ground it stands on;
##   * a hex a tower has taken draws NO landmark, because a site hex stays buildable (that is what makes
##     a site claimable at all) and the landmark is ground furniture the player replaces.
##
## The layout half is checked through the real `OverlayView` with a SEEDED registry entry, so the layer's
## behaviour is testable before a single landmark GLB exists. The registry half is registry-driven: it
## iterates `SITES`, so a newly registered landmark is covered the moment it is added, and a retired take
## cannot stay green.
extends Node

const _OverlayView = preload("res://scripts/world/overlay_view.gd")
const _AuthoredObjectiveModels = preload("res://scripts/world/authored_objective_models.gd")
const _AuthoredTileModels = preload("res://scripts/world/authored_tile_models.gd")
const _ObjectiveInstance = preload("res://scripts/objectives/objective_instance.gd")
const _ObjectiveLibrary = preload("res://scripts/objectives/objective_library.gd")
const _ObjectiveData = preload("res://scripts/objectives/objective_data.gd")
const _GameState = preload("res://scripts/core/game_state.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _HexMath = preload("res://scripts/core/hex_math.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")

## The apothem: geometry past this is inside a neighbouring hex.
const APOTHEM := 0.866
const MAX_TRIANGLES := 40000


func _get_gs() -> Node:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		gs = _GameState.new()
		gs.name = "GameState"
		get_tree().root.add_child(gs)
	return gs


## A registry entry's mesh must fit the hex and respect the cap that keeps a site hex buildable.
func test_01_every_registered_landmark_is_grounded_short_and_inside_one_hex() -> void:
	for key: String in _AuthoredObjectiveModels.registered_keys():
		var parts: PackedStringArray = key.split("@")
		assert(parts.size() == 2,
			"'%s' is not a '<kind>@<biome>' key — the view could never look it up" % key)
		var entry: Dictionary = _AuthoredObjectiveModels.get_entry(parts[0], parts[1])
		assert(not entry.is_empty(), "'%s' produced no entry" % key)
		var mesh: ArrayMesh = entry.get("mesh") as ArrayMesh
		assert(mesh != null and mesh.get_surface_count() > 0, "'%s' has no mesh" % key)
		assert(entry.get("material") != null, "'%s' has no material" % key)

		var aabb: AABB = mesh.get_aabb()
		# DEPTH-AWARE: a landmark may descend below its own ground plane (the ley-line rift is a real
		# cavity), and then its base is the rift's bed. What must still land on Y = 0 is the GROUND the
		# landmark draws — and the height budget applies to what stands ABOVE that plane, since the hole
		# is not height. A landmark with no depth takes the same path as before.
		var depth: float = maxf(-aabb.position.y, 0.0)
		assert(absf(aabb.position.y + depth) <= 0.03,
			"'%s' is not grounded at Y=0 (base at %.3f)" % [key, aabb.position.y])
		assert(aabb.size.y - depth <= _AuthoredObjectiveModels.SITE_MAX_HEIGHT + 0.02,
			"'%s' stands %.2f above grade; a site hex stays buildable, so a landmark must stay under the tower cap"
				% [key, aabb.size.y - depth])
		# Hex containment on the VERTICES, not the AABB: a rotated model's box corner is empty space.
		var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var flat_radius: float = maxf(absf(v.x), absf(v.x * 0.5 + v.z * 0.866035))
			assert(flat_radius <= APOTHEM + 0.02,
				"'%s' reaches %.3f from its centre; the apothem is %.3f" % [key, flat_radius, APOTHEM])
		assert(verts.size() / 3 < MAX_TRIANGLES,
			"'%s' is %d triangles; the budget is %d" % [key, verts.size() / 3, MAX_TRIANGLES])


## A district's landmark is scoped to its district: the same kind in another biome is a different model,
## and an unregistered pair falls back to the glyph rather than borrowing a neighbour's landmark.
func test_02_a_landmark_belongs_to_its_district_and_never_borrows_anothers() -> void:
	var kinds: Array[String] = []
	for data: ObjectiveData in _ObjectiveLibrary.load_all():
		kinds.append(data.id)
	assert(not kinds.is_empty(), "no objective kinds registered")

	for key: String in _AuthoredObjectiveModels.registered_keys():
		var parts: PackedStringArray = key.split("@")
		var kind: String = parts[0]
		var biome_id: String = parts[1]
		assert(kinds.has(kind), "'%s' names a kind no ObjectiveData declares" % key)
		var entry: Dictionary = _AuthoredObjectiveModels.get_entry(kind, biome_id)
		# The same kind anywhere else in the catalogue must NOT return this model.
		for other: String in _biome_ids():
			if other == biome_id:
				continue
			var other_entry: Dictionary = _AuthoredObjectiveModels.get_entry(kind, other)
			var other_key: String = _AuthoredObjectiveModels.key_for(kind, other)
			if other_entry.is_empty():
				continue   # falls back to the glyph: correct
			assert(other_entry.get("mesh") != entry.get("mesh") or other_key == key,
				"'%s' returned the same mesh for '%s'" % [key, other])


func _biome_ids() -> Array[String]:
	var out: Array[String] = []
	for b: BiomeData in _BiomeLibrary.load_biomes():
		if b != null:
			out.append(b.id)
	return out


## The layer itself: one node per site that has a landmark for its hex's district, none where a tower
## stands, and no rebuild at all when nothing changed.
func test_03_the_layer_mounts_a_landmark_per_site_and_clears_it_under_a_tower() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", 90210)
	var obj: ObjectiveSystem = gs.get("objective_system") as ObjectiveSystem
	obj.reset()

	# A real district map decides which biome a site hex belongs to, so the fixture asks the SAME
	# resolver the layer does rather than assuming a district is nearby.
	var district_map: DistrictMap = gs.get("district_map") as DistrictMap
	var catalog: Array[ObjectiveData] = _ObjectiveLibrary.load_all()

	# Two sites of the SAME kind in the SAME district (so one seeded entry covers both), plus one of a
	# kind with no entry at all.
	var hexes: Array[Vector2i] = []
	for q: int in range(-6, 7):
		for r: int in range(-6, 7):
			var h := Vector2i(q, r)
			if district_map.district_id_at(h) == district_map.core_biome_id:
				if not gs.get("hex_grid").is_path_hex(h):
					hexes.append(h)
			if hexes.size() >= 3:
				break
		if hexes.size() >= 3:
			break
	assert(hexes.size() >= 3, "fixture needs three non-path hexes in the core district")

	var kind_with: String = catalog[0].id
	var kind_without: String = catalog[1].id
	var a := _ObjectiveInstance.new(catalog[0], hexes[0], 10)
	var b := _ObjectiveInstance.new(catalog[0], hexes[1], 10)
	var c := _ObjectiveInstance.new(catalog[1], hexes[2], 10)
	obj.objectives.append_array([a, b, c])

	# Seed a synthetic registry entry for the core district's biome — a real mesh and material, so the
	# layer is exercised end to end without shipping an art fixture.
	_AuthoredObjectiveModels._cache.clear()
	_AuthoredObjectiveModels._cache[_AuthoredObjectiveModels.key_for(kind_with, district_map.core_biome_id)] = {
		"mesh": _fixture_mesh(),
		"material": StandardMaterial3D.new(),
		"height": 0.4,
		"capped": false,
	}

	var overlay: OverlayView = _OverlayView.new()
	add_child(overlay)
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	overlay.refresh_path_overlays(pgen)

	assert(overlay._objective_model_nodes.size() == 2,
		"expected 2 landmarks (the third kind has none), got %d" % overlay._objective_model_nodes.size())
	var seen_hexes: Dictionary = {}
	for node: Node3D in overlay._objective_model_nodes:
		assert(node.mesh != null, "a landmark node must carry its mesh")
		var h: Vector2i = _HexMath.world_to_hex(node.position)
		seen_hexes[h] = true
	assert(seen_hexes.has(hexes[0]) and seen_hexes.has(hexes[1]),
		"landmarks must stand on their own site hexes")

	# No-op contract: refresh_path_overlays runs every frame.
	var before: Array[Node3D] = overlay._objective_model_nodes.duplicate()
	overlay.refresh_path_overlays(pgen)
	assert(overlay._objective_model_nodes.size() == before.size()
			and overlay._objective_model_nodes[0] == before[0],
		"an unchanged landmark signature must not rebuild the layer")

	# A tower on a site hex: the hex is a tower now, so the prop goes — and the OTHER site is untouched.
	gs.get("hex_grid").set_tower(hexes[0], null)
	overlay.refresh_path_overlays(pgen)
	assert(overlay._objective_model_nodes.size() == 1,
		"a tower on a site hex must drop that landmark (got %d nodes)"
			% overlay._objective_model_nodes.size())
	var remaining: Vector2i = _HexMath.world_to_hex(overlay._objective_model_nodes[0].position)
	assert(remaining == hexes[1], "the wrong landmark was dropped")

	# And it comes back when the tower goes.
	gs.get("hex_grid").remove_tower(hexes[0])
	overlay.refresh_path_overlays(pgen)
	assert(overlay._objective_model_nodes.size() == 2,
		"selling the tower must bring the landmark back")

	_AuthoredObjectiveModels._cache.clear()
	overlay.queue_free()


## An empty registry is the SHIPPED state until the Basin's landmarks are authored: the layer must draw
## nothing and leave the rings, fills and glyphs exactly as they were.
func test_04_with_no_registered_landmarks_the_marker_is_unchanged() -> void:
	var gs: Node = _get_gs()
	gs.call("start_new_run", 4242)
	var obj: ObjectiveSystem = gs.get("objective_system") as ObjectiveSystem
	obj.reset()
	var catalog: Array[ObjectiveData] = _ObjectiveLibrary.load_all()
	for i: int in range(mini(2, catalog.size())):
		obj.objectives.append(_ObjectiveInstance.new(catalog[i], Vector2i(4 + i, 1), 10))
	_AuthoredObjectiveModels._cache.clear()

	var overlay: OverlayView = _OverlayView.new()
	add_child(overlay)
	var pgen: PathGenerator = gs.get("path_generator") as PathGenerator
	overlay.refresh_path_overlays(pgen)

	assert(overlay._objective_model_nodes.is_empty(),
		"no authored landmark for a district must draw no node at all")
	assert(overlay._objective_unclaimed_multimesh.multimesh != null,
		"the ring layer must be untouched by an empty landmark registry")
	var kind: String = catalog[0].id
	assert(overlay._icon_layers.has(kind)
			or overlay._icon_layers.has(catalog[1].id),
		"the floating glyph must still be the marker when there is no landmark model")
	overlay.queue_free()


func _fixture_mesh() -> ArrayMesh:
	var acc = _PlaceholderModels.MeshAccumulator.new()
	acc.add_box(Vector3(0.6, 0.4, 0.6), Vector3(0.0, 0.2, 0.0), Color(0.5, 0.5, 0.55))
	return acc.build()


## A landmark may descend BELOW GRADE (the ley-line rift does: the fissure is a real void, not a painted
## crack), and two things have to hold for that to exist on a board.
##
##   1. It must OWN its hex's ground. The district draws a ground tile there and a foundation slab under
##      it, and that slab's top face sits at exactly Y = 0 — so a landmark that descends without owning
##      its floor is capped by the very slab it stands on and renders as a decal again. This is asserted
##      over the whole registry, not just the rift, so the next deep landmark cannot forget it.
##   2. It must fit the landmark budget: a site hex stays BUILDABLE, so whatever it is, a tower has to be
##      able to replace it (`SITE_MAX_HEIGHT`).
func test_05_a_landmark_that_descends_owns_its_hex_and_stays_low() -> void:
	var checked: int = 0
	for key: String in _AuthoredObjectiveModels.registered_keys():
		var parts: PackedStringArray = String(key).split("@")
		if parts.size() != 2:
			continue
		var cfg: Dictionary = _AuthoredObjectiveModels.SITES[key]
		var entry: Dictionary = _AuthoredObjectiveModels.get_entry(parts[0], parts[1])
		assert(not entry.is_empty(), "'%s' resolved to no landmark at all" % key)
		var mesh: ArrayMesh = entry.get("mesh") as ArrayMesh
		assert(mesh != null, "'%s' has no mesh" % key)
		var aabb: AABB = mesh.get_aabb()
		var depth: float = maxf(-aabb.position.y, 0.0)
		assert(aabb.end.y <= _AuthoredObjectiveModels.SITE_MAX_HEIGHT + 0.02,
			"'%s' stands %.2f tall, over the %.2f landmark budget — a tower must be able to replace it"
				% [key, aabb.end.y, _AuthoredObjectiveModels.SITE_MAX_HEIGHT])
		if depth <= 0.01:
			continue
		checked += 1
		assert(_AuthoredObjectiveModels.owns_ground(parts[0], parts[1]),
			"'%s' descends %.2f below grade but does not own its hex's ground — the district's own foundation slab (top face at Y=0) will cap it" % [key, depth])
		assert(depth <= _AuthoredTileModels.MAX_TILE_DEPTH,
			"'%s' descends %.2f, past the %.2f depth cap" % [key, depth, _AuthoredTileModels.MAX_TILE_DEPTH])
		# A cavity, not a block: there has to be real geometry down inside it (walls and a floor), which
		# is what separates a rift that reads from a slab with a dark shape painted on it.
		var below: int = 0
		var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			if v.y < -0.30:
				below += 1
		assert(below >= 40,
			"'%s' reaches below grade with only %d vertices down there — that is a decal, not a rift"
				% [key, below])
	if checked == 0:
		print("[test_objective_landmarks] no landmark descends below grade yet; the own-your-ground rule is unexercised")
