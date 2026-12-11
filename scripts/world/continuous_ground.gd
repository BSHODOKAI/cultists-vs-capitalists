## ContinuousGround
##
## Builds a chunk's GROUND as one surface instead of one tile per hex (`ROADMAP.md` §17).
##
## The output is a single [ArrayMesh] per chunk: a fan of six triangles per hex, in world space, with
## every vertex carrying its own district blend and build-zone cue in its colour.
##
## Nothing is shared between hexes, deliberately. A shared corner would have to carry ONE hex's cue, and
## the build band's edge is a gameplay boundary that has to stay as crisp as the hexes that define it —
## interpolating it would smear a rule across the ground. Sharing positions costs a few hundred vertices;
## sharing semantics costs the cue.
##
## What makes the surface continuous is not shared vertices but WHERE the blend is sampled: at every
## vertex POSITION, from the same field, so two hexes meeting along an edge agree exactly at the two
## positions they share. The colour therefore varies smoothly across a join while the geometry stays
## flush — no stair-step, no seam, and no per-hex patch that can read as a hole in the world.
class_name ContinuousGround
extends RefCounted

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _DistrictMap = preload("res://scripts/world/district_map.gd")

## The ground sits a hair BELOW the objects that stand on it.
##
## The per-hex tiles it supplements are topped at Y = 0, and so are the authored tiles that remain
## (buildings, props, street lots): two coplanar surfaces z-fight, which at play zoom reads as a
## shimmering patch rather than as ground. Two centimetres of sink is invisible under a ~35-degree camera
## and settles every overlap in the objects' favour — which is the right priority, since an object
## standing on the ground must win against it.
const GRADE_SINK: float = -0.02

## Corner angles are the project's hex convention (`HexMath.build_hex_prism_mesh`): pointy top, corner
## `i` at `60 * i - 30` degrees, measured from +X toward +Z.
const CORNERS: int = 6
const CORNER_STEP_DEG: float = 60.0
const CORNER_OFFSET_DEG: float = -30.0

## The most districts one chunk's ground may name. The shader blends three, so a chunk holding more folds
## the remainder into the districts it keeps (see [method fold_weights]).
const MAX_DISTRICTS: int = 3


## The districts a chunk's ground names: the [constant MAX_DISTRICTS] carrying the most hexes, returned
## in a stable (sorted) order so the samplers can be bound to slots that do not move.
static func chunk_districts(hexes: Array[Vector2i], district_map: DistrictMap) -> Array[String]:
	var counts: Dictionary = {}
	for h: Vector2i in hexes:
		var id: String = district_map.district_id_at(h)
		counts[id] = int(counts.get(id, 0)) + 1
	var ids: Array = counts.keys()
	if ids.size() > MAX_DISTRICTS:
		ids.sort_custom(func(x: String, y: String) -> bool:
			var cx: int = int(counts[x])
			var cy: int = int(counts[y])
			if cx != cy:
				return cx > cy
			return x < y)
		ids.resize(MAX_DISTRICTS)
	ids.sort()
	var out: Array[String] = []
	for id: String in ids:
		out.append(String(id))
	return out


## A field reading folded into [param districts]: the share of each named district, renormalised to 1.
##
## A district the chunk does not name has its share REDISTRIBUTED over the ones it does, in proportion to
## what they already hold — which is arithmetically the same as dividing by their total.
##
## It is deliberately NOT "give the remainder to the biggest share". That rule is unstable exactly where
## it matters most: at a Voronoi vertex two districts are equidistant, so their shares differ in the last
## bits, and an argmax then flips between them on a rounding error. Measured on the prototype, at the
## shared corner of two hexes: a FULL swap of the two districts' shares (0.063 of the ground moving from
## one to the other) between two vertices that are the same point — the one thing a continuous surface
## must never do. Proportional redistribution depends only on the shares themselves, so it moves with
## them and cannot flip.
static func fold_weights(field: Dictionary, districts: Array[String]) -> Vector3:
	var w: Array[float] = [0.0, 0.0, 0.0]
	var names: Array[String] = [
		String(field.get("a", "")), String(field.get("b", "")), String(field.get("c", "")),
	]
	var shares: Array[float] = [
		float(field.get("wa", 0.0)), float(field.get("wb", 0.0)), float(field.get("wc", 0.0)),
	]
	for i: int in range(names.size()):
		var slot: int = districts.find(names[i])
		if slot >= 0:
			w[slot] += shares[i]
	var total: float = w[0] + w[1] + w[2]
	if total <= 0.0:
		# Nothing this chunk can name — give the vertex to the first district it does have rather than to
		# nothing at all, so the ground always draws a surface.
		return Vector3(1.0, 0.0, 0.0)
	return Vector3(w[0] / total, w[1] / total, w[2] / total)


## Builds the chunk's ground from [param entries] — one Dictionary per hex the ground covers,
## `{ "hex": Vector2i, "cue": float }` (`cue` 1.0 inside the build zone, 0.0 outside).
##
## Returns `{ "districts": Array[String], "mesh": ArrayMesh, "hexes": int }`. The mesh is null when there
## is nothing to draw, so a caller may add it unconditionally.
static func build(entries: Array, district_map: DistrictMap) -> Dictionary:
	var out: Dictionary = {"districts": [] as Array[String], "mesh": null, "hexes": 0}
	if entries.is_empty() or district_map == null:
		return out
	var hexes: Array[Vector2i] = []
	for entry: Dictionary in entries:
		hexes.append(entry["hex"] as Vector2i)
	var districts: Array[String] = chunk_districts(hexes, district_map)
	if districts.is_empty():
		return out

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	for entry: Dictionary in entries:
		var h: Vector2i = entry["hex"] as Vector2i
		var cue: float = float(entry.get("cue", 1.0))
		var centre: Vector3 = _HexMath.hex_to_world(h, GRADE_SINK)
		var base: int = verts.size()
		_add_vertex(verts, normals, colours, uvs, tangents, centre, district_map, districts, cue)
		for i: int in range(CORNERS):
			var ang: float = deg_to_rad(CORNER_OFFSET_DEG + CORNER_STEP_DEG * float(i))
			var corner: Vector3 = centre + Vector3(
				cos(ang) * _HexMath.HEX_SIZE, 0.0, sin(ang) * _HexMath.HEX_SIZE
			)
			_add_vertex(verts, normals, colours, uvs, tangents, corner, district_map, districts, cue)
		for i: int in range(CORNERS):
			var next_i: int = (i + 1) % CORNERS
			# Wound counter-clockwise seen from above. The material disables culling as well — the ground
			# is a single-sided plane seen only from above, and a winding mistake must not be able to open
			# a hole in the world.
			indices.append(base)
			indices.append(base + 1 + next_i)
			indices.append(base + 1 + i)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out["districts"] = districts
	out["mesh"] = mesh
	out["hexes"] = entries.size()
	return out


## The colour of one vertex: the district blend in RGB (in [param districts] order) and the build-zone
## cue in A. The blend is read from the FIELD at this exact position — never from the hex that happens to
## own the vertex — which is what makes two hexes agree along the edge they share.
static func vertex_colour(
	pos: Vector3, district_map: DistrictMap, districts: Array[String], cue: float
) -> Color:
	# A chunk that names ONE district has one answer for every one of its vertices: `fold_weights` gives
	# the whole share to the districts the chunk holds, so with a single name the field's own answer is
	# discarded and the fold returns (1, 0, 0) — a CONSTANT. Reading the field anyway cost ~1,500
	# evaluations of a hash-driven Voronoi per chunk (seven vertices per hex), which measured as the
	# largest single item in a chunk build and showed up as the pan and zoom-out stutter. Only a chunk
	# that straddles a boundary needs the field, and that is a minority of them.
	if districts.size() <= 1:
		return Color(1.0, 0.0, 0.0, clampf(cue, 0.0, 1.0))
	var field: Dictionary = district_map.ground_blend_at(_HexMath.world_to_fractional_hex(pos))
	var w: Vector3 = fold_weights(field, districts)
	return Color(w.x, w.y, w.z, clampf(cue, 0.0, 1.0))


## Appends one vertex with every attribute the material needs.
##
## UV and TANGENT are not decoration: the shader blends three NORMAL MAPS, and a normal map is defined in
## a surface's tangent space. Without a tangent basis the engine has nothing to transform them with and
## the ground shades with garbage normals — which is exactly what it did, as whole dark hexes in the
## middle of the pan. The plane is flat and its UVs are world XZ, so the basis is constant: tangent +X,
## bitangent +Z, which is what the 4-component tangent below expresses.
static func _add_vertex(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	uvs: PackedVector2Array,
	tangents: PackedFloat32Array,
	pos: Vector3,
	district_map: DistrictMap,
	districts: Array[String],
	cue: float
) -> void:
	verts.append(pos)
	normals.append(Vector3.UP)
	colours.append(vertex_colour(pos, district_map, districts, cue))
	uvs.append(Vector2(pos.x, pos.z))
	# (tangent.x, tangent.y, tangent.z, binormal sign). Godot reconstructs the bitangent as
	# `cross(NORMAL, TANGENT) * w`, and for a surface facing +Y whose tangent is +X that cross product is
	# -Z — so the sign is NEGATIVE to get the +Z bitangent a world-XZ ground needs. With the sign the
	# other way the tangent space is mirrored, and every normal map sampled through it tilts the wrong way.
	tangents.append(1.0)
	tangents.append(0.0)
	tangents.append(0.0)
	tangents.append(-1.0)
