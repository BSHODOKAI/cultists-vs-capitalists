## RoadTileModels
##
## Procedural roadway pieces for the committed path hexes. ONE piece per hex, shaped by that hex's
## CONNECTIONS -- the hex edges the road runs in and out through -- so a hex the road passes straight
## through draws a straight carriageway, a hex the road bends in draws a proper mitered bend, and the
## spawn hex draws a stub. Every piece ships in 3 deterministic surface variants so a long street
## does not read as one stamped tile repeated.
##
## WHY A SHAPED CARRIAGEWAY, AND WHY NO CHEVRON. The renderer this replaces stamped one generic tile
## per path hex and then painted an explicit direction chevron on it, because the tile itself carried
## no road FORM: a hex-wide slab of asphalt is the same shape whichever way the road runs through it,
## so the direction had to be drawn on. A carriageway that enters one edge and leaves another is
## self-describing -- a straight reads straight and a corner reads as a corner, because the tarmac
## physically bends -- and the kerbs and painted lines are what make it read as a street rather than
## as a coloured hex. The chevron went away with the tile that needed it (see PathView).
##
## TWO MESHES PER PIECE, deliberately:
##   • SURFACE -- the tarmac. Drawn with the same triplanar asphalt material TerrainView gives the
##     path hex's ground, so the road and the city beneath it are lit and textured identically.
##   • DETAIL -- kerbs, painted lines and wear. Drawn flat and UNtextured, because one material cannot
##     do both jobs: `vertex_color_use_as_albedo` makes albedo = vertex_colour * texture, and the
##     asphalt texture is dark (mean luminance ~0.29), so a white painted line would need a vertex
##     colour near 3 to come out white through it.
##
## GEOMETRY. Everything here is axis-aligned local geometry in XZ, built for the WORLD azimuths of
## the hex's edges: the hex grid is pointy-top and never rotates, so a connection at 60 degrees is at
## 60 degrees in every hex and no per-instance rotation is needed.
class_name RoadTileModels
extends RefCounted

const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")

# --- Carriageway geometry (world units: HEX_SIZE = 1.0, apothem 0.866, edge length 1.0) ---------

## Half the carriageway width. It has to stay well under the hex edge's half-length (0.5): the band
## crosses the shared edge between two neighbouring hexes, and a wider band would spill past that
## edge and paint tarmac across whatever the neighbour is (a building, a plaza, the void).
const HALF_W := 0.35
## How far each arm reaches towards its edge midpoint (the apothem is 0.866). Deliberately a little
## PAST it so two neighbouring pieces overlap rather than leaving a hairline crack along the edge.
## The overlap is coplanar with an identical material and identical world-space (triplanar) texture
## coordinates, so the two fragments are identical and cannot z-fight visibly.
const ARM_REACH := 0.88
const BAND_THICK := 0.05
## Top of the tarmac. The path hex's ground slab (TerrainView) tops out at Y = 0.0.
const ROAD_Y := 0.012
const KERB_W := 0.075
const KERB_TOP := 0.038
## The kerb skirt reaches down past the ground plane so no sliver of daylight shows under its foot.
const KERB_SINK := -0.03
const MARK_Y := 0.020
const DASH_W := 0.055
const DASH_LEN := 0.33
const PATCH_Y := 0.018
const RIB_THICK := 0.005
## A single-connection hex -- the spawn end of a lane -- ends on an apron: a wider slab of tarmac at
## the hex centre that the road runs onto, so the carriageway stops at a drop pad instead of being
## cut off square in the middle of a hex. The kerbs stop short of it, which is what leaves it open.
const END_APRON_W := 1.04
const END_APRON_L := 0.46
const END_APRON_REACH := 0.34
## Surface variants per hex type, picked deterministically from the hex coordinate.
const VARIANT_COUNT := 3

## Vertex colours. The two materials resolve them differently, and the gap is easy to get wrong:
## on the DETAIL mesh a colour IS the linear albedo, while on the SURFACE mesh it MULTIPLIES the
## asphalt albedo texture, which is sRGB-decoded to about 0.068 linear. So the tarmac's own albedo is
## roughly 0.72 * 0.068 = 0.049, and a "darker than the tarmac" detail tone has to be written as a
## value near 0.02-0.03 -- not near 0.15, which is three times BRIGHTER than the road and turns a
## repair patch into a pale slab painted across the carriageway.
const ASPHALT_COL := Color(0.72, 0.72, 0.76)
const KERB_COL := Color(0.34, 0.34, 0.36)
const PAINT_COL := Color(0.66, 0.64, 0.56)
const PATCH_COL := Color(0.020, 0.020, 0.024)
const GRATE_COL := Color(0.012, 0.012, 0.014)
const WEAR_COL := Color(0.026, 0.026, 0.030)

static var _mesh_cache: Dictionary = {}


static func clear_caches() -> void:
	_mesh_cache.clear()


## Deterministic surface variant for a hex. A pure function of the coordinate (never a global RNG),
## so a hex's road looks the same on every rebuild, after a reload, and in a replayed run.
##
## The mix matters: a plain `x * K1 ^ y * K2` is LINEAR in the coordinate, so along a straight run of
## hexes -- which is exactly what a lane is -- the variant advanced by a constant and settled into a
## visible period-3 repeat, three tiles cycling down the whole street. The shifts and multiplies below
## break that, so consecutive hexes on a straight lane look unrelated.
static func pick_variant(hex: Vector2i) -> int:
	var mixed: int = hex.x * 374761393 + hex.y * 668265263
	mixed = (mixed ^ (mixed >> 13)) * 1274126177
	mixed = mixed ^ (mixed >> 16)
	return posmod(absi(mixed), VARIANT_COUNT)


## Builds (and caches) the roadway piece for a hex whose road connects through the given edge
## directions, as WORLD azimuths in degrees, plus the surface variant.
## Returns {"surface": ArrayMesh, "detail": ArrayMesh}.
static func get_road_meshes(dirs_deg: Array, variant: int) -> Dictionary:
	var dirs: Array[int] = normalize_dirs(dirs_deg)
	var v: int = posmod(variant, VARIANT_COUNT)
	var key: String = "%s|%d" % [describe_dirs(dirs), v]
	var cached: Dictionary = _mesh_cache.get(key, {}) as Dictionary
	if not cached.is_empty():
		return cached
	var built: Dictionary = _build(dirs, v)
	_mesh_cache[key] = built
	return built


## Snaps a list of world azimuths to the hex grid's 6 edge directions, deduplicated and sorted.
## Public so PathView and the tests agree on what a hex's connection set is.
static func normalize_dirs(dirs_deg: Array) -> Array[int]:
	var out: Array[int] = []
	var seen: Dictionary = {}
	for raw: Variant in dirs_deg:
		var d: int = posmod(roundi(float(raw)), 360)
		if seen.has(d):
			continue
		seen[d] = true
		out.append(d)
	out.sort()
	return out


## Human-readable, stable key for a connection set (used for cache keys and debug output).
static func describe_dirs(dirs: Array[int]) -> String:
	var parts: PackedStringArray = []
	for d: int in dirs:
		parts.append(str(d))
	return ",".join(parts)


# ==============================================================================
# BUILD
# ==============================================================================

static func _build(dirs: Array[int], variant: int) -> Dictionary:
	var surf := _PlaceholderModels.MeshAccumulator.new()
	# --- Carriageway: one band per connection arm ---------------------------------------------
	# The UNION of those bands IS the carriageway, mitered around a bend and continuous through a
	# straight, at no extra cost: for a bend the two arms overlap near the hex centre, and their
	# outer edges cross exactly at the miter point an explicit offset polyline would have produced.
	for d: int in dirs:
		var u: Vector2 = _dir2(float(d))
		var pos := Vector3(u.x * ARM_REACH * 0.5, ROAD_Y - BAND_THICK * 0.5, u.y * ARM_REACH * 0.5)
		surf.add_box(
			Vector3(HALF_W * 2.0, BAND_THICK, ARM_REACH),
			pos,
			ASPHALT_COL,
			Vector3(0.0, _yaw_deg(u), 0.0)
		)
	if dirs.size() == 1:
		var u0: Vector2 = _dir2(float(dirs[0]))
		surf.add_box(
			Vector3(END_APRON_W, BAND_THICK, END_APRON_L),
			Vector3(0.0, ROAD_Y - BAND_THICK * 0.5, 0.0),
			ASPHALT_COL,
			Vector3(0.0, _yaw_deg(u0), 0.0)
		)

	var det := _PlaceholderModels.MeshAccumulator.new()
	var strokes: Array[PackedVector2Array] = _strokes(dirs)

	# --- Kerbs ----------------------------------------------------------------------------------
	# Only for a through-road or a bend. At a junction (3+ arms) the arms' bands genuinely overlap
	# and any kerb run would cut straight across another arm's tarmac, so the junction is left open
	# -- which is also what a real junction looks like.
	if dirs.size() <= 2:
		var kerb: ArrayMesh = _kerb_mesh(strokes)
		if kerb != null and kerb.get_surface_count() > 0:
			det.append_primitive(kerb, Transform3D.IDENTITY, KERB_COL)

	# --- Painted centre line + surface wear ------------------------------------------------------
	for pts: PackedVector2Array in strokes:
		_add_centre_line(det, pts)
		_add_variant_details(det, pts, variant)

	return {"surface": surf.build(), "detail": det.build()}


## Splits a connection set into the STROKES the painted line and the kerbs follow: a polyline per
## run of road through the hex.
##   • Opposite pair (straight) -> one stroke straight through the centre, so the line never
##     restarts halfway along a road that has no corner there.
##   • Two non-opposite (a bend)  -> ONE stroke through the centre, so a mitered kerb corner is
##     produced instead of two kerbs stopping short of each other.
##   • A single connection (the spawn end) -> a stub from the centre out.
##   • A junction -> the through run plus a stub per remaining arm.
static func _strokes(dirs: Array[int]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if dirs.is_empty():
		return out
	if dirs.size() == 1:
		# The spawn end: a stub starting clear of the terminus apron, so the kerbs and the centre line
		# do not run straight through the pad the road ends on.
		var end_u: Vector2 = _dir2(float(dirs[0]))
		out.append(PackedVector2Array([end_u * END_APRON_REACH, end_u * ARM_REACH]))
		return out
	var used: Dictionary = {}
	var paired: Array[int] = []
	for d: int in dirs:
		if used.has(d):
			continue
		var opp: int = posmod(d + 180, 360)
		if not dirs.has(opp):
			continue
		paired.append(d)
		used[d] = true
		used[opp] = true
	var singles: Array[int] = []
	for d: int in dirs:
		if not used.has(d):
			singles.append(d)

	for d: int in paired:
		var u: Vector2 = _dir2(float(d))
		out.append(PackedVector2Array([u * -ARM_REACH, u * ARM_REACH]))

	if singles.size() == 2 and paired.is_empty():
		out.append(PackedVector2Array([
			_dir2(float(singles[0])) * ARM_REACH,
			Vector2.ZERO,
			_dir2(float(singles[1])) * ARM_REACH,
		]))
	else:
		for d: int in singles:
			out.append(PackedVector2Array([Vector2.ZERO, _dir2(float(d)) * ARM_REACH]))
	return out


# ==============================================================================
# KERBS
# ==============================================================================

## Builds the kerb geometry for every stroke: a raised lip straddling each carriageway edge, with a
## road-side face and a sidewalk-side skirt. Built as raw triangles because a kerb has to follow a
## MITERED offset of a bent stroke -- a row of rotated boxes would leave a notch at the outside of
## every corner, which is precisely where a kerb has to turn.
static func _kerb_mesh(strokes: Array[PackedVector2Array]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pts: PackedVector2Array in strokes:
		if pts.size() < 2:
			continue
		for side: float in [1.0, -1.0]:
			var d_in: float = side * HALF_W
			var d_out: float = side * (HALF_W + KERB_W)
			_st_ribbon(st, pts, d_in, d_out, KERB_TOP)
			_st_wall(st, pts, d_in, ROAD_Y, KERB_TOP, -side)
			_st_wall(st, pts, d_out, KERB_SINK, KERB_TOP, side)
	return st.commit()


# ==============================================================================
# MARKINGS & WEAR
# ==============================================================================

## The painted centre line: evenly spaced dashes down the stroke.
##
## The pattern is anchored to the STROKE, and the stroke spans the hex from one shared edge to the
## other, so a whole number of periods fits and the dashes tile seamlessly into the neighbours' --
## the spacing across a hex boundary is the same as the spacing inside one. A pattern anchored to a
## dash count instead would double or skip a dash at every hex line.
static func _add_centre_line(det: _PlaceholderModels.MeshAccumulator, pts: PackedVector2Array) -> void:
	var total: float = _polyline_length(pts)
	if total < 0.2:
		return
	var period: float = maxf(total / 3.0, DASH_LEN + 0.14)
	var s: float = 0.0
	while s < total - 0.02:
		_add_arc_boxes(det, pts, s, minf(s + DASH_LEN, total), PAINT_COL, DASH_W * 0.5, MARK_Y, 0.006)
		s += period


static func _add_variant_details(
	det: _PlaceholderModels.MeshAccumulator, pts: PackedVector2Array, variant: int
) -> void:
	var total: float = _polyline_length(pts)
	if total < 0.35:
		return
	match variant:
		1:
			# A patched repair: a darker rectangle of newer tarmac laid off-axis over the seam,
			# plus a manhole cover off the centre of the lane.
			_add_box_at(det, pts, total * 0.54, 0.0, 0.50, 0.46, PATCH_COL, PATCH_Y, 11.0)
			_add_disc_at(det, pts, total * 0.22, -0.17, 0.085, GRATE_COL)
		2:
			# A gutter drain beside the kerb, and the two darker wheel tracks a busy lane wears
			# into its surface.
			_add_box_at(det, pts, total * 0.72, HALF_W - 0.11, 0.15, 0.24, GRATE_COL, MARK_Y, 0.0)
			for lateral: float in [-0.17, 0.17]:
				_add_arc_boxes(det, pts, 0.0, total, WEAR_COL, 0.075, PATCH_Y, 0.004, lateral)
		_:
			pass


static func _add_box_at(
	det: _PlaceholderModels.MeshAccumulator,
	pts: PackedVector2Array,
	s: float,
	lateral: float,
	width: float,
	length: float,
	col: Color,
	y: float,
	extra_yaw: float
) -> void:
	var smp: Dictionary = _sample(pts, s)
	var dir: Vector2 = smp["dir"]
	var pos: Vector2 = smp["pos"] + _perp(dir) * lateral
	var yaw: float = _yaw_deg(dir) + extra_yaw
	det.add_box(Vector3(width, 0.005, length), Vector3(pos.x, y, pos.y), col,
		Vector3(0.0, yaw, 0.0))


static func _add_disc_at(
	det: _PlaceholderModels.MeshAccumulator,
	pts: PackedVector2Array,
	s: float,
	lateral: float,
	radius: float,
	col: Color
) -> void:
	var smp: Dictionary = _sample(pts, s)
	var dir: Vector2 = smp["dir"]
	var pos: Vector2 = smp["pos"] + _perp(dir) * lateral
	det.add_cyl(radius, radius, 0.006, Vector3(pos.x, MARK_Y, pos.y), col, Vector3.ZERO, 10)


## Lays a straight box along one arc-length span of a polyline, splitting it at any corner it
## crosses so a dash that straddles a bend follows the bend instead of cutting the corner.
static func _add_arc_boxes(
	det: _PlaceholderModels.MeshAccumulator,
	pts: PackedVector2Array,
	s0: float,
	s1: float,
	col: Color,
	half_w: float,
	y: float,
	thick: float,
	lateral: float = 0.0
) -> void:
	if s1 - s0 < 0.005:
		return
	var cuts: Array[float] = [s0, s1]
	var run: float = 0.0
	for i in range(pts.size() - 1):
		run += pts[i + 1].distance_to(pts[i])
		if i < pts.size() - 2 and run > s0 + 0.001 and run < s1 - 0.001:
			cuts.append(run)
	cuts.sort()
	for j in range(cuts.size() - 1):
		var a: float = cuts[j]
		var b: float = cuts[j + 1]
		if b - a < 0.005:
			continue
		var smp: Dictionary = _sample(pts, a)
		var dir: Vector2 = smp["dir"]
		var start: Vector2 = smp["pos"]
		var centre: Vector2 = start + dir * ((b - a) * 0.5) + _perp(dir) * lateral
		det.add_box(Vector3(half_w * 2.0, thick, b - a), Vector3(centre.x, y, centre.y), col,
			Vector3(0.0, _yaw_deg(dir), 0.0))


# ==============================================================================
# POLYLINE HELPERS
# ==============================================================================

static func _polyline_length(pts: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(pts.size() - 1):
		total += pts[i + 1].distance_to(pts[i])
	return total


## Position and direction at arc length [param s] along a polyline, clamped to its ends.
static func _sample(pts: PackedVector2Array, s: float) -> Dictionary:
	var remaining: float = maxf(s, 0.0)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: Vector2 = b - a
		var seg_len: float = seg.length()
		if seg_len <= 0.0001:
			continue
		var seg_dir: Vector2 = seg / seg_len
		if remaining <= seg_len:
			return {"pos": a + seg_dir * remaining, "dir": seg_dir}
		remaining -= seg_len
	var last_a: Vector2 = pts[pts.size() - 2]
	var last_b: Vector2 = pts[pts.size() - 1]
	var d: Vector2 = last_b - last_a
	var last_dir: Vector2 = d.normalized() if d.length() > 0.0001 else Vector2.RIGHT
	return {"pos": last_b, "dir": last_dir}


## Offsets a polyline sideways by [param dist], mitering interior corners. The miter is clamped
## (never sharper than ~2.2x) so a hairpin could not fire a spike across the hex.
static func _offset(pts: PackedVector2Array, dist: float) -> PackedVector2Array:
	var n: int = pts.size()
	var out := PackedVector2Array()
	for i in range(n):
		var nrm: Vector2
		if n == 1:
			nrm = Vector2(0.0, 1.0)
		elif i == 0:
			nrm = _perp((pts[1] - pts[0]).normalized())
		elif i == n - 1:
			nrm = _perp((pts[n - 1] - pts[n - 2]).normalized())
		else:
			var n1: Vector2 = _perp((pts[i] - pts[i - 1]).normalized())
			var n2: Vector2 = _perp((pts[i + 1] - pts[i]).normalized())
			var bis: Vector2 = n1 + n2
			if bis.length() < 0.0001:
				nrm = n1
			else:
				bis = bis.normalized()
				nrm = bis / maxf(bis.dot(n1), 0.45)
		out.append(pts[i] + nrm * dist)
	return out


static func _dir2(deg: float) -> Vector2:
	return Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))


## Yaw in degrees that turns a box's local +Z (its length axis) onto the XZ direction [param u].
static func _yaw_deg(u: Vector2) -> float:
	return rad_to_deg(atan2(u.x, u.y))


## Left-hand perpendicular of a direction in XZ.
static func _perp(v: Vector2) -> Vector2:
	return Vector2(-v.y, v.x)


# ==============================================================================
# RAW TRIANGLE HELPERS (kerbs)
# ==============================================================================

static func _st_v(st: SurfaceTool, v: Vector3, col: Color, nrm: Vector3) -> void:
	st.set_color(col)
	st.set_normal(nrm)
	st.add_vertex(v)


static func _st_quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, nrm: Vector3
) -> void:
	_st_v(st, a, col, nrm)
	_st_v(st, b, col, nrm)
	_st_v(st, c, col, nrm)
	_st_v(st, a, col, nrm)
	_st_v(st, c, col, nrm)
	_st_v(st, d, col, nrm)


## A flat ribbon between two sideways offsets of [param pts], at height [param y].
static func _st_ribbon(
	st: SurfaceTool, pts: PackedVector2Array, d_a: float, d_b: float, y: float
) -> void:
	var pa: PackedVector2Array = _offset(pts, d_a)
	var pb: PackedVector2Array = _offset(pts, d_b)
	for i in range(pts.size() - 1):
		_st_quad(
			st,
			Vector3(pa[i].x, y, pa[i].y),
			Vector3(pa[i + 1].x, y, pa[i + 1].y),
			Vector3(pb[i + 1].x, y, pb[i + 1].y),
			Vector3(pb[i].x, y, pb[i].y),
			Color.WHITE,
			Vector3.UP
		)


## A vertical face between two heights along one sideways offset of [param pts].
static func _st_wall(
	st: SurfaceTool, pts: PackedVector2Array, dist: float, y_lo: float, y_hi: float, face: float
) -> void:
	var p: PackedVector2Array = _offset(pts, dist)
	for i in range(pts.size() - 1):
		var seg: Vector2 = p[i + 1] - p[i]
		var nrm := Vector3(-seg.y, 0.0, seg.x).normalized() * face
		if nrm.length_squared() < 0.0001:
			nrm = Vector3.UP
		_st_quad(
			st,
			Vector3(p[i].x, y_lo, p[i].y),
			Vector3(p[i + 1].x, y_lo, p[i + 1].y),
			Vector3(p[i + 1].x, y_hi, p[i + 1].y),
			Vector3(p[i].x, y_hi, p[i].y),
			Color.WHITE,
			nrm
		)
