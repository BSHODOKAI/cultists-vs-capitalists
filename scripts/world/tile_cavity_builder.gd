class_name TileCavityBuilder
extends RefCounted

## Authors the interiors that image-to-3D cannot: a cavity is OCCLUDED geometry, so a single-view
## reconstruction always closes it and puts the depth OUTSIDE the object instead (measured twice on the
## Cooling Basin's intake shaft: a narrow reference and a hole-dominant reference both came back as a
## solid pipe / a barrel with a shallow dish, with nothing below the plate). A shaft mouth, an open
## rift and a sunken trench therefore have to be built by hand — which is also the right place for them,
## because an interior is exactly the part that has to read as SOMEWHERE, and that is a composition
## problem rather than a texture problem.
##
## Everything here is authored in TILE-LOCAL space: Y up, the hex floor at Y = 0, distances in hex
## units (the hex apothem is 0.866). A procedural entry needs no fit pass — the numbers already ARE the
## hex budget — so `AuthoredTileModels` bakes these meshes across unchanged.
##
## Winding and normals: an interior wall is seen from INSIDE, so its faces wind the other way round
## from a solid's and its normals point at the axis. Getting that backwards renders a black shaft.

## A SEAM MARKER: a deliberately OBVIOUS stand-in for a district's seam prop.
##
## This is not art, and it is not meant to ship as the look: it is a WIRING DIAGNOSTIC for the seam
## channel (`BiomeData.seam_archetypes`). A placeholder that reused an existing district tile would be
## indistinguishable from that district's own ground in a capture, and the whole point of the channel is
## that seam tiles stand in a particular PLACE — so the proof has to be visible. It draws the district's
## own ground surface with a hard dark bar across it: flat, 4 mm proud, unmistakable in a frame.
##
## It also keeps two things checkable: a seam prop is its own archetype (never one of the district's
## ordinary tiles, or "on the seam" cannot be told from "in the district"), and it stays registered as
## the fallback for a real seam prop whose GLB is missing — the same degrade-loudly rule the kit follows.
const SEAM_MARKER_DEFAULTS := {
	"apothem": 0.866,
	# Just clear of the foundation slab it stands on (the district's ground reaches Y = 0.008), so the two
	# are not coplanar and the slab cannot poke through the plate.
	"plate_h": 0.016,
	"bar_reach": 0.85,       # spans the hex's flats, well inside its corners
	"bar_half": 0.20,        # the dark bar's half-width across the hex
	"plate_color": Color(1.0, 1.0, 1.0),
	"bar_color": Color(0.09, 0.08, 0.08),
	"sides": 24,
}


static func _build_seam_marker(overrides: Dictionary) -> ArrayMesh:
	var cfg: Dictionary = SEAM_MARKER_DEFAULTS.duplicate()
	for k: Variant in overrides:
		cfg[k] = overrides[k]
	var apothem: float = float(cfg["apothem"])
	var plate_h: float = float(cfg["plate_h"])
	var reach: float = float(cfg["bar_reach"])
	var half: float = float(cfg["bar_half"])
	var plate: Color = cfg["plate_color"]
	var bar: Color = cfg["bar_color"]
	var sides: int = int(cfg["sides"])

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The plate is the hex's own profile, so the marker covers its hex exactly like any other ground tile
	# (it has no foundation to fall back on) and meets its neighbours' tiles edge to edge.
	var ring: Array = _crust_ring(apothem, 0.0, sides)
	for i in range(sides):
		var a: Vector3 = (ring[i] as Vector3) + Vector3.UP * plate_h
		var b: Vector3 = (ring[(i + 1) % sides] as Vector3) + Vector3.UP * plate_h
		_tri(st, Vector3(0.0, plate_h, 0.0), a, b, plate, Vector3.UP)
	# The bar: four coplanar triangles 4 mm above the plate, in a colour no ground surface comes near.
	# Coplanar-with-a-lift rather than a box, because the only thing it has to do is be seen from a camera
	# that is always looking down at it.
	var y: float = plate_h + 0.004
	_tri(st, Vector3(-reach, y, -half), Vector3(reach, y, -half), Vector3(reach, y, 0.0), bar, Vector3.UP)
	_tri(st, Vector3(-reach, y, -half), Vector3(reach, y, 0.0), Vector3(-reach, y, 0.0), bar, Vector3.UP)
	_tri(st, Vector3(-reach, y, 0.0), Vector3(reach, y, 0.0), Vector3(reach, y, half), bar, Vector3.UP)
	_tri(st, Vector3(-reach, y, 0.0), Vector3(reach, y, half), Vector3(-reach, y, half), bar, Vector3.UP)
	st.index()
	return st.commit()


## Cooling Basin intake shaft: a BROKEN crust mound around a shaft that descends BELOW GRADE, rungs down
## one side, and still water at the bottom.
##
## The SILHOUETTE is the whole story of this tile, and it took four passes to learn it. The first
## version kept all its depth above the floor, which forced a tall raised collar and read in game as a
## fat pale "hex nut". The next two fixed the tile's SURFACE — the lip's tint, the crack texture's scale
## and projection, the direction of its normals, and even a taper with no plate edge and a broken,
## off-centre mouth — and the frame still showed a washer, because **the outline was still a HEXAGON**:
## the tile fills its hex, so the crust ring sat on the hex's own boundary, and a hexagon with a hole in
## it is a washer however its surface is treated.
##
## So the shape is now:
##   • a FLAT PLATE of the district's own pan covering the hex (coverage, and — because it wears the same
##     world-space pan as the ground around it — NO hex outline at all in game);
##   • a crust MOUND on top of it whose boundary is an irregular blob of lobes, not a hexagon, and which
##     carries no coverage duty because the plate under it is what covers the hex;
##   • a mouth that is OFFSET from the hex's centre and broken inward per vertex;
##   • a pipe whose wall stays inside the mouth's smallest radius, so its lips can never outgrow the break
##     and re-cap the hole with a collar.
const HEX_APOTHEM_LIMIT := 0.83
const INTAKE_SHAFT_DEFAULTS := {
	"rim_height": 0.16,      # the lip's height AT THE MOUTH. All the depth is below it
	"rim_apothem": 0.866,    # the hex's own flat: the base PLATE below covers the tile out to here
	"base_h": 0.002,         # the flat pan plate, just clear of the neighbours' ground at Y = 0
	"mound_radius": 0.78,    # the mound's nominal reach — an irregular blob, deliberately not a hexagon
	"crust_edge_h": 0.012,   # where the mound meets the plate: low enough to have no plate edge
	"crust_rim_color": Color(0.84, 0.81, 0.77),   # the spalled, darker apron around the mouth
	"bore_radius": 0.45,     # the mouth; the guard's generosity bar is measured on this
	"mouth_offset": Vector2(0.075, -0.055),   # NOT concentric with the hex it sits in
	"mouth_jitter": 0.045,   # inward-only, per rim vertex, so the break line is irregular
	"pipe_radius": 0.385,    # the pipe's wall: under the mouth's smallest radius, by construction
	"sides": 24,
	"segments": 5,           # stacked pipe rings, from the water up to the lip
	"segment_lip": 0.022,    # each ring's top lip: what makes the joints read from above
	"rungs": 5,
	"rung_from": -0.32,      # the ladder is IN the shaft, below the lip
	"rung_step": 0.075,
	"floor_y": -0.40,
	"water_y": -0.375,
	"crust_color": Color(1.0, 1.0, 1.0),        # times the tile material's albedo — unchanged pan
	"wall_top": Color(0.62, 0.58, 0.54),        # wet spalled concrete, darkening with depth
	"wall_bottom": Color(0.16, 0.14, 0.13),
	"rust_color": Color(0.72, 0.42, 0.22),
	"water_color": Color(0.05, 0.15, 0.11),     # black water with a cold green cast
}


## Builds one cavity archetype by id. Returns an empty ArrayMesh for an unknown id, so an entry that
## names a builder this file does not have fails visibly at its own guard instead of silently drawing
## nothing.
static func build(builder_id: String, cfg: Dictionary = {}) -> ArrayMesh:
	match builder_id:
		"intake_shaft":
			return _build_intake_shaft(cfg)
		"ley_line_rift":
			return _build_ley_line_rift(cfg)
		"seam_marker":
			return _build_seam_marker(cfg)
		_:
			push_error("TileCavityBuilder: no builder named '%s'" % builder_id)
			return ArrayMesh.new()


## The ley-line rift: a hex plate of crust split by a jagged opening that descends BELOW GRADE, with
## the survey tripod standing on the intact crust at one end. This is the tile that genuinely needs the
## depth path (`grade_y`): the crust's own surface is the plate's top, so the fissure is free to run
## down past Y = 0 — and because a landmark that spans its hex OWNS its hex's floor, the district's
## ground slab is not drawn under it and cannot cap the rift.
##
## Built as a grid of cells rather than a ring, because a fissure's walls have to be JAGGED: the opening
## is the set of cells whose centre falls inside a tapering band, the walls are the cell faces that
## border it, and the stepped result is what broken crust looks like from above. The stepped boundary
## also cannot leave the hex — every quad comes from a cell that is inside it.
const RIFT_DEFAULTS := {
	# The plate fills the hex EXACTLY (the hex's own apothem): the landmark owns this floor, so its plate
	# is the ground here and must meet the neighbours' tiles edge to edge — clamped per vertex, because a
	# stepped cell boundary otherwise both overshoots the flat and, if inset, leaves a hole in the board.
	"apothem": 0.866,
	"plate_h": 0.14,        # crust shelf height above the hex floor
	"floor_y": -0.42,       # the rift's bed, below grade
	"water_y": -0.395,
	"cell": 0.105,
	# The mouth is the tile's whole subject, the same lesson the shaft's bore learned: at 0.17 wide this
	# fissure rendered as a hairline at play zoom. It is now wide enough to see the walls and the water
	# from the fixed camera, and its edges are jagged harder so the break reads as crust, not as a slot.
	"rift_half": 0.155,
	"rift_reach": 0.66,     # how far the fissure runs from the hex centre
	"crust_color": Color(1.0, 1.0, 1.0),
	"wall_top": Color(0.34, 0.31, 0.29),
	"wall_deep": Color(0.06, 0.05, 0.05),
	"glow_color": Color(0.10, 0.32, 0.21),   # the cold light that comes UP out of the crack
	"water_color": Color(0.05, 0.16, 0.11),
	"tripod_color": Color(0.46, 0.30, 0.16),
	"head_color": Color(0.34, 0.36, 0.38),
}


static func _build_ley_line_rift(overrides: Dictionary) -> ArrayMesh:
	var cfg: Dictionary = RIFT_DEFAULTS.duplicate()
	for k: Variant in overrides:
		cfg[k] = overrides[k]
	var apothem: float = float(cfg["apothem"])
	var plate_h: float = float(cfg["plate_h"])
	var floor_y: float = float(cfg["floor_y"])
	var water_y: float = float(cfg["water_y"])
	var cell: float = float(cfg["cell"])
	var crust: Color = cfg["crust_color"]
	var wall_hi: Color = cfg["wall_top"]
	var wall_lo: Color = cfg["wall_deep"]
	var glow: Color = cfg["glow_color"]
	var water: Color = cfg["water_color"]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cover the hexagon's CIRCUMradius (a pointy-top hex's corners reach apothem/cos 30).
	var reach: float = apothem / cos(PI / 6.0)
	var steps: int = int(ceil(reach * 2.0 / cell))
	var origin: Vector2 = Vector2(-reach, -reach)

	# Solid cells emit their top; void cells bake their floor as water; the faces BETWEEN them are the
	# rift's walls, and the faces between solid and the outside are the crust shelf's skirt.
	for i: int in range(steps + 2):
		for j: int in range(steps + 2):
			var c := Vector2(origin.x + (float(i) + 0.5) * cell, origin.y + (float(j) + 0.5) * cell)
			if not _rift_cell_inside(c, apothem):
				continue
			if _rift_cell_is_void(c, cfg):
				_water_cell(st, c, cell, water_y, water, glow, apothem)
				continue
			_top_cell(st, c, cell, plate_h, crust, apothem)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				var n: Vector2 = c + d * cell
				var n_normal := Vector3(d.x, 0.0, d.y)
				if not _rift_cell_inside(n, apothem):
					_skirt_quad(st, c, d, cell, plate_h, crust, apothem)
				elif _rift_cell_is_void(n, cfg):
					# Into the rift: a two-step wall so the depth darkens visibly and the bottom picks
					# up the glow — an interior has to be in shadow, and the light from inside is what
					# makes it a place rather than a hole.
					_wall_quad(st, c, d, cell, plate_h, 0.0, wall_hi, wall_lo, n_normal, apothem)
					_wall_quad(st, c, d, cell, 0.0, floor_y, wall_lo, glow, n_normal, apothem)
	_tripod(st, cfg)
	st.index()
	return st.commit()


static func _rift_cell_inside(c: Vector2, apothem: float) -> bool:
	return absf(c.x) <= apothem and 0.5 * absf(c.x) + 0.866 * absf(c.y) <= apothem


## Is this cell part of the fissure? A tapering band across the hex, so the crack is a lens rather than a
## trench: its half-width is jagged, and it closes before the crust's edge — which is what leaves the
## intact shelf the tripod stands on.
static func _rift_cell_is_void(c: Vector2, cfg: Dictionary) -> bool:
	var reach: float = float(cfg["rift_reach"])
	if absf(c.x) > reach:
		return false
	var half: float = float(cfg["rift_half"])
	var taper: float = clampf(1.0 - pow(absf(c.x) / reach, 3.0), 0.0, 1.0)
	var jag: float = 0.040 * sin(c.x * 11.3) + 0.026 * cos(c.x * 23.7)
	var centre: float = 0.075 * sin(c.x * 3.1)
	return absf(c.y - centre) < (half * taper + jag * taper)


static func _rift_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3,
		apothem: float) -> void:
	# Clamped to the hex: the rift's plate is the hex's FLOOR (the landmark owns it, so no ground tile is
	# drawn there), which means a stepped cell boundary must not poke past the apothem — and must not
	# fall short of it either, or the gap is a hole in the board. Clamping both ways lands the plate's
	# edge exactly on the hex.
	_tri(st, _hex_clamped(a, apothem), _hex_clamped(b, apothem), _hex_clamped(c, apothem), color, normal)


static func _hex_clamped(v: Vector3, apothem: float) -> Vector3:
	var m: float = maxf(absf(v.x), absf(v.x * 0.5) + 0.866025 * absf(v.z))
	if m <= apothem or m <= 0.000001:
		return v
	var k: float = apothem / m
	return Vector3(v.x * k, v.y, v.z * k)


static func _top_cell(st: SurfaceTool, c: Vector2, cell: float, y: float, color: Color, apothem: float) -> void:
	var h: float = cell * 0.5
	var a := Vector3(c.x - h, y, c.y - h)
	var b := Vector3(c.x + h, y, c.y - h)
	var d := Vector3(c.x + h, y, c.y + h)
	var e := Vector3(c.x - h, y, c.y + h)
	_rift_tri(st, a, b, d, color, Vector3.UP, apothem)
	_rift_tri(st, a, d, e, color, Vector3.UP, apothem)


## The crust shelf's outer edge, dropping from the plate's top to the hex floor.
static func _skirt_quad(st: SurfaceTool, c: Vector2, dir: Vector2, cell: float, plate_h: float, color: Color,
		apothem: float) -> void:
	var h: float = cell * 0.5
	var t := Vector2(-dir.y, dir.x) * h   # tangent along the shared edge
	var p0 := Vector3(c.x + dir.x * h - t.x, 0.0, c.y + dir.y * h - t.y)
	var p1 := Vector3(c.x + dir.x * h + t.x, 0.0, c.y + dir.y * h + t.y)
	var n := Vector3(dir.x, 0.0, dir.y)
	var n_skirt: Vector3 = (n + Vector3.DOWN * 0.4).normalized()
	_rift_tri(st, p0, p1, p1 + Vector3.UP * plate_h, color, n_skirt, apothem)
	_rift_tri(st, p0, p1 + Vector3.UP * plate_h, p0 + Vector3.UP * plate_h, color, n_skirt, apothem)


## One course of a rift wall, facing INTO the rift (the only side anyone sees).
static func _wall_quad(st: SurfaceTool, c: Vector2, dir: Vector2, cell: float, y_hi: float, y_lo: float,
		c_hi: Color, c_lo: Color, normal: Vector3, apothem: float) -> void:
	var h: float = cell * 0.5
	var t := Vector2(-dir.y, dir.x) * h
	var ax: float = c.x + dir.x * h
	var ay: float = c.y + dir.y * h
	# Wound so the face looks toward the void: the neighbour lies along `dir`.
	var p0 := Vector3(ax + t.x, y_hi, ay + t.y)
	var p1 := Vector3(ax - t.x, y_hi, ay - t.y)
	var p2 := Vector3(ax - t.x, y_lo, ay - t.y)
	var p3 := Vector3(ax + t.x, y_lo, ay + t.y)
	# Two triangles, coloured as courses: the upper tri carries the lit tone and the lower one the deep
	# tone, and the caller stacks two of these so the wall darkens in steps down to the glow.
	_rift_tri(st, p0, p1, p2, c_hi, normal, apothem)
	_rift_tri(st, p0, p2, p3, c_lo, normal, apothem)


static func _water_cell(st: SurfaceTool, c: Vector2, cell: float, y: float, color: Color, glow: Color,
		apothem: float) -> void:
	var h: float = cell * 0.5
	var a := Vector3(c.x - h, y, c.y - h)
	var b := Vector3(c.x + h, y, c.y - h)
	var d := Vector3(c.x + h, y, c.y + h)
	var e := Vector3(c.x - h, y, c.y + h)
	# Brighter at the centre of the fissure, so the light reads as coming from the water rather than
	# being a flat green floor.
	var t: float = clampf(absf(c.y) / 0.20, 0.0, 1.0)
	var col: Color = color.lerp(glow, 0.25 * t)
	_rift_tri(st, a, b, d, col, Vector3.UP, apothem)
	_rift_tri(st, a, d, e, col, Vector3.UP, apothem)


## The survey tripod: three splayed legs and a boxy instrument head, standing on the intact crust at the
## +x end of the rift. Kept from the landmark's reference, and kept LOW — the site hex stays buildable.
static func _tripod(st: SurfaceTool, cfg: Dictionary) -> void:
	var base := Vector3(0.44, float(cfg["plate_h"]), 0.34)
	var top_y: float = base.y + 0.30
	var foot: float = 0.13
	var legs: Array = [Vector3(1.0, 0.0, 0.2), Vector3(-0.5, 0.0, 0.9), Vector3(-0.5, 0.0, -1.1)]
	var col: Color = cfg["tripod_color"]
	for l: Vector3 in legs:
		var d: Vector3 = (l as Vector3).normalized()
		var foot_p := base + Vector3(d.x, 0.0, d.z) * foot
		_leg(st, foot_p, Vector3(base.x, top_y, base.z), 0.022, col)
	var head: Color = cfg["head_color"]
	var hp := Vector3(base.x, top_y + 0.045, base.z)
	_box(st, hp, Vector3(0.14, 0.09, 0.10), head)
	_box(st, Vector3(base.x + 0.08, top_y + 0.075, base.z), Vector3(0.05, 0.05, 0.05), col)


## A tapered box from `a` to `b` — a tripod leg, drawn as an axis-aligned prism along the run.
static func _leg(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var side := Vector3(0.0, 0.0, 1.0) * radius
	var other := Vector3(1.0, 0.0, 0.0) * radius
	var corners: Array = [
		a - side - other, a + side - other, a + side + other, a - side + other,
	]
	var tops: Array = []
	for c: Vector3 in corners:
		tops.append(Vector3(b.x + (c.x - a.x) * 0.35, b.y, b.z + (c.z - a.z) * 0.35))
	for k: int in range(4):
		var c0: Vector3 = corners[k]
		var c1: Vector3 = corners[(k + 1) % 4]
		var t0: Vector3 = tops[k]
		var t1: Vector3 = tops[(k + 1) % 4]
		var n: Vector3 = ((c1 - c0).cross(t0 - c0)).normalized()
		_tri(st, c0, c1, t1, color, n)
		_tri(st, c0, t1, t0, color, n)


## A closed box centred on `centre` — the instrument head.
static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var c: Array = []
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				c.append(centre + Vector3(h.x * sx, h.y * sy, h.z * sz))
	# Faces by index into the 8 corners above (x fastest, then y, then z).
	var faces: Array = [
		[0, 1, 3, 2, Vector3.DOWN], [4, 5, 7, 6, Vector3.UP],
		[0, 1, 5, 4, Vector3.FORWARD * -1.0], [2, 3, 7, 6, Vector3.FORWARD],
		[0, 2, 6, 4, Vector3.LEFT], [1, 3, 7, 5, Vector3.RIGHT],
	]
	for f: Array in faces:
		var a: Vector3 = c[f[0]]
		var b: Vector3 = c[f[1]]
		var d: Vector3 = c[f[3]]
		var e: Vector3 = c[f[2]]
		var n: Vector3 = f[4]
		_tri(st, a, b, d, color, n)
		_tri(st, a, d, e, color, n)


static func _build_intake_shaft(overrides: Dictionary) -> ArrayMesh:
	var cfg: Dictionary = INTAKE_SHAFT_DEFAULTS.duplicate()
	for k: Variant in overrides:
		cfg[k] = overrides[k]
	var rim_h: float = float(cfg["rim_height"])
	var rim_apothem: float = float(cfg["rim_apothem"])
	var base_h: float = float(cfg["base_h"])
	var mound_r: float = float(cfg["mound_radius"])
	var edge_h: float = float(cfg["crust_edge_h"])
	var rim_col: Color = cfg["crust_rim_color"]
	var bore: float = float(cfg["bore_radius"])
	var mouth_off: Vector2 = cfg["mouth_offset"]
	var mouth_jit: float = float(cfg["mouth_jitter"])
	var pipe_r: float = float(cfg["pipe_radius"])
	var sides: int = int(cfg["sides"])
	var segs: int = int(cfg["segments"])
	var lip: float = float(cfg["segment_lip"])
	var water_y: float = float(cfg["water_y"])
	var crust: Color = cfg["crust_color"]
	var wall_hi: Color = cfg["wall_top"]
	var wall_lo: Color = cfg["wall_bottom"]
	var rust: Color = cfg["rust_color"]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# --- the flat pan plate, and the crust mound lying on it --------------------------------------
	# THE HEXAGON WAS THE NUT. This tile fills its own hex (no ground tile is drawn under it), so every
	# earlier rebuild put the crust on the hex's own boundary — and a hexagon with a hole in it is a
	# washer however the crust slopes and whatever it is textured with. So the ground is now drawn as a
	# FLAT PLATE of the district's own pan, and the crust is a MOUND on top of it whose boundary is an
	# irregular blob of lobes. The plate covers the hex; the mound carries no coverage duty at all and is
	# free to be any shape. Because the plate wears the same world-space pan as the ground around it,
	# the hex has no outline in game and the mound reads as crust that broke where it was weakest.
	var plate: Array = _crust_ring(rim_apothem, 0.0, sides)
	for i in range(sides):
		var p0: Vector3 = (plate[i] as Vector3) + Vector3.UP * base_h
		var p1: Vector3 = (plate[(i + 1) % sides] as Vector3) + Vector3.UP * base_h
		_tri(st, Vector3(0.0, base_h, 0.0), p0, p1, crust, Vector3.UP)
	var mound: Array = _mound_ring(mound_r, sides)
	var mouth: Array = []
	for i in range(sides):
		mouth.append(_mouth_point(bore, i, sides, mouth_off, mouth_jit))
	for i in range(sides):
		var a_edge: Vector3 = (mound[i] as Vector3) + Vector3.UP * edge_h
		var b_edge: Vector3 = (mound[(i + 1) % sides] as Vector3) + Vector3.UP * edge_h
		var c_mouth: Vector3 = (mouth[i] as Vector3) + Vector3.UP * rim_h
		var d_mouth: Vector3 = (mouth[(i + 1) % sides] as Vector3) + Vector3.UP * rim_h
		# Shaded from the crust's own colour at its broken edge to the spalled apron at the mouth, with
		# the normal taken from the SLOPE: lighting a tapered ring as if it were level is half of what
		# made it read as a machined plate.
		_crust_tri(st, a_edge, b_edge, d_mouth, crust, crust, rim_col)
		_crust_tri(st, a_edge, d_mouth, c_mouth, crust, rim_col, rim_col)
	# The mound's own edge, from its rim down onto the plate: 1 cm, but without it the blob reads as
	# floating instead of lying there.
	for i in range(sides):
		var a: Vector3 = mound[i]
		var b: Vector3 = mound[(i + 1) % sides]
		var na := Vector3(a.x, 0.0, a.z).normalized()
		var nb := Vector3(b.x, 0.0, b.z).normalized()
		var n_side: Vector3 = (na + nb).normalized()
		_tri(st, Vector3(a.x, base_h, a.z), Vector3(b.x, base_h, b.z), b + Vector3.UP * edge_h, crust, n_side)
		_tri(st, Vector3(a.x, base_h, a.z), b + Vector3.UP * edge_h, a + Vector3.UP * edge_h, crust, n_side)

	# --- the bore --------------------------------------------------------------------------------
	# Stacked pipe segments descending from the mouth to the water, carrying the mouth's OFFSET so the
	# whole descent leans with the hole it comes out of rather than sitting concentric in its hex. Radii
	# alternate so each joint reads as a lip, and the vertex colour darkens with depth: at play zoom the
	# descent has to be legible in brightness alone, because the camera can never get inside the shaft to
	# see the detail.
	var seg_h: float = (rim_h - water_y) / float(maxi(segs, 1))
	for s: int in range(segs):
		var y_hi: float = rim_h - float(s) * seg_h
		var y_lo: float = y_hi - seg_h
		var r_hi: float = pipe_r + (lip if s % 2 == 0 else 0.0)
		var r_lo: float = pipe_r + (lip if (s + 1) % 2 == 0 else 0.0)
		var t_hi: float = 1.0 - (y_hi - water_y) / maxf(rim_h - water_y, 0.001)
		var t_lo: float = 1.0 - (y_lo - water_y) / maxf(rim_h - water_y, 0.001)
		var c_hi: Color = wall_hi.lerp(wall_lo, t_hi)
		var c_lo: Color = wall_hi.lerp(wall_lo, t_lo)
		for i in range(sides):
			var p0 := _shaft_point(r_hi, i, sides, mouth_off)
			var p1 := _shaft_point(r_hi, i + 1, sides, mouth_off)
			var p2 := _shaft_point(r_lo, i + 1, sides, mouth_off)
			var p3 := _shaft_point(r_lo, i, sides, mouth_off)
			# INWARD normals: this wall is only ever seen from the shaft's axis.
			var n0: Vector3 = -Vector3(p0.x - mouth_off.x, 0.0, p0.z - mouth_off.y).normalized()
			var n1: Vector3 = -Vector3(p1.x - mouth_off.x, 0.0, p1.z - mouth_off.y).normalized()
			_tri(st, Vector3(p0.x, y_hi, p0.z), Vector3(p3.x, y_lo, p3.z), Vector3(p1.x, y_hi, p1.z), c_hi, n0)
			_tri(st, Vector3(p1.x, y_hi, p1.z), Vector3(p3.x, y_lo, p3.z), Vector3(p2.x, y_lo, p2.z), c_lo, (n0 + n1).normalized())
		# The joint's top lip, visible from above as a ring — the single cheapest cue that the wall is a
		# STACK of pipe segments rather than one smooth tube.
		for i in range(sides):
			var q0 := _shaft_point(pipe_r, i, sides, mouth_off)
			var q1 := _shaft_point(pipe_r, i + 1, sides, mouth_off)
			var q2 := _shaft_point(r_hi, i + 1, sides, mouth_off)
			var q3 := _shaft_point(r_hi, i, sides, mouth_off)
			_tri(st, Vector3(q0.x, y_hi, q0.z), Vector3(q3.x, y_hi, q3.z), Vector3(q1.x, y_hi, q1.z), c_hi, Vector3.UP)
			_tri(st, Vector3(q1.x, y_hi, q1.z), Vector3(q3.x, y_hi, q3.z), Vector3(q2.x, y_hi, q2.z), c_hi, Vector3.UP)

	# --- rungs -----------------------------------------------------------------------------------
	# A maintenance ladder down one side. Small, but it is the thing that says a PERSON goes down there,
	# which is what makes the shaft read as somewhere rather than as a hole.
	var rungs: int = int(cfg["rungs"])
	for r: int in range(rungs):
		var y: float = float(cfg["rung_from"]) + float(r) * float(cfg["rung_step"])
		if y > rim_h - 0.05:
			break
		_rung(st, y, pipe_r - 0.015, rust, mouth_off)

	# --- water -----------------------------------------------------------------------------------
	# Still black-green water. It is also load-bearing geometry: it hides whatever is under the shaft a
	# few centimetres below, which is what lets this tile stay a plain ground variant instead of needing
	# every hex beneath it drawn.
	var wc: Color = cfg["water_color"]
	var w_origin := Vector3(mouth_off.x, water_y, mouth_off.y)
	for i in range(sides):
		var w0 := _shaft_point(bore + 0.05, i, sides, mouth_off)
		var w1 := _shaft_point(bore + 0.05, i + 1, sides, mouth_off)
		_tri(st, w_origin, Vector3(w0.x, water_y, w0.z), Vector3(w1.x, water_y, w1.z), wc, Vector3.UP)

	st.index()
	return st.commit()


## The hexagon the tile's flat base PLATE is cut to. It exists for coverage — the plate is what covers
## the tile's own hex — so it follows the hexagon's own profile (apothem / cosine of the angle's offset
## from a flat) rather than a circle: a circular plate at apothem radius pokes past the hex's flats (it
## measured 0.883 against a 0.866 flat, which the tile registry's own guard caught), and one inscribed
## inside them leaves the flats bare. `jitter` is retained for a bitten edge; the shaft passes 0.0,
## because the plate must COVER.
static func _crust_ring(apothem: float, jitter: float, sides: int) -> Array:
	var out: Array = []
	for i in range(sides):
		var ang: float = TAU * (float(i) / float(sides)) + PI * 0.5
		# The hexagon's own profile: fold the angle onto its nearest FLAT (0 at a flat, 30 at a corner)
		# and take the apothem over its cosine. Unfolded, the formula keeps growing past a corner and a
		# 24-point ring reached 1.10 — well outside the hex's 0.866 flat.
		var off: float = absf(fposmod(ang + PI / 6.0, TAU / 6.0) - PI / 6.0)
		var r: float = apothem / maxf(cos(off), 0.5)
		# Corners break hardest — and breakage only ever REMOVES plate, so the ring can never grow out
		# past the hex's flat. (With a circular ring jittered both ways it reached 0.883 against the hex's
		# 0.866 flat; the registry's own inside-the-hex guard is what caught it.)
		var cornerness: float = off / (PI / 6.0)
		var h: float = float(abs(hash(i * 7919 + 13)) % 1000) / 1000.0
		r -= h * jitter * (0.4 + 0.6 * cornerness)
		out.append(Vector3(cos(ang) * r, 0.0, sin(ang) * r))
	return out


## The crust MOUND's outer boundary: an irregular blob of lobes, deliberately NOT a hexagon. A break in
## a lakebed's crust has nothing to do with the hex lattice, and a crust ring that follows the hex's own
## outline is a hexagon with a hole in it — a washer. This ring carries no coverage duty at all (the flat
## plate under it covers the hex), so it is free to be any shape, and three scales of lobe keep it from
## reading as a scalloped circle either.
static func _mound_ring(radius: float, sides: int) -> Array:
	var out: Array = []
	for i in range(sides):
		var t: float = float(i) / float(sides)
		var ang: float = TAU * t + PI * 0.5
		var lobe: float = -0.06 + 0.10 * sin(t * TAU * 3.0 + 0.7) + 0.06 * sin(t * TAU * 7.0 + 2.1) \
			+ 0.03 * cos(t * TAU * 11.0 + 0.3)
		# Clamped to the hex whatever the lobes do: the tile may never reach past its own hex (the
		# registry's inside-one-hex guard is the backstop, this is the intent).
		var r: float = minf(radius * (1.0 + lobe), HEX_APOTHEM_LIMIT)
		out.append(Vector3(cos(ang) * r, 0.0, sin(ang) * r))
	return out


## One point on the MOUTH's rim: a circle of [param radius] around [param centre], broken INWARD by a
## deterministic per-vertex hash. Inward only, deliberately: the crust may lose material to the break,
## but the mouth's smallest radius is what the pipe's wall is sized against (`pipe_radius`), so a break
## that went outward would open a gap between the crust's edge and the pipe it comes out of.
static func _mouth_point(radius: float, i: int, sides: int, centre: Vector2, jitter: float) -> Vector3:
	var ang: float = TAU * (float(i) / float(sides)) + PI * 0.5
	var h: float = float(abs(hash(i * 6151 + 977)) % 1000) / 1000.0
	var r: float = radius - h * jitter
	return Vector3(centre.x + cos(ang) * r, 0.0, centre.y + sin(ang) * r)


## The same point on the PIPE's wall, which stays round — it carries the mouth's OFFSET only, so the
## descent leans with the hole above it without inheriting the crust's break.
static func _shaft_point(radius: float, i: int, sides: int, centre: Vector2) -> Vector3:
	var p: Vector3 = _circle_point(radius, i, sides)
	return Vector3(p.x + centre.x, 0.0, p.z + centre.y)


## A crust triangle whose normal comes from its own SLOPE (flipped to face up). The crust is a tapered
## ring; lighting it like a level plate is half of what made it read as a washer.
static func _crust_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color,
		cc: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	n = Vector3.UP if n.length_squared() < 0.0000001 else n.normalized()
	if n.y < 0.0:
		n = -n
	_tri_c(st, a, b, c, ca, cb, cc, n)


## [method _tri] with a colour per vertex: the crust strip has to fade from the crust's own colour at
## its broken edge to the spalled apron at the mouth, which one colour per triangle cannot do.
static func _tri_c(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color,
		normal: Vector3) -> void:
	var pts: Array = [a, b, c]
	var cols: Array = [ca, cb, cc]
	for k: int in range(3):
		var p: Vector3 = pts[k]
		st.set_normal(normal)
		st.set_color(cols[k])
		var uv: Vector2 = Vector2(p.x, p.z) if absf(normal.y) > 0.5 \
			else Vector2(atan2(p.z, p.x) * 0.55, p.y)
		st.set_uv(uv)
		st.add_vertex(p)


static func _circle_point(radius: float, i: int, sides: int) -> Vector3:
	var ang: float = TAU * (float(i) / float(sides)) + PI * 0.5
	return Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)


## One rung: a short bar across the rungs' bearing, with a small bracket at each end. [param offset]
## carries the mouth's own offset, so the ladder stays against the leaning shaft's wall.
static func _rung(st: SurfaceTool, y: float, r: float, color: Color, offset: Vector2 = Vector2.ZERO) -> void:
	var half_arc: float = 0.085
	var thick: float = 0.016
	var z_out: float = 0.0
	var pts: Array = []
	for k: int in range(2):
		var sgn: float = -1.0 if k == 0 else 1.0
		pts.append(Vector3(sgn * half_arc, 0.0, 0.0))
	for k: int in range(2):
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % 2]
		for f: int in range(2):
			var ya: float = y + (thick if f == 1 else 0.0)
			var z_sq: float = r
			var z_in: float = r - 0.055
			var ox: float = offset.x
			var oz: float = offset.y
			_tri(st, Vector3(a.x + ox, ya, z_sq + z_out + oz), Vector3(b.x + ox, ya, z_sq + z_out + oz),
				Vector3(b.x + ox, ya, z_in + oz), color, Vector3.UP if f == 1 else Vector3.DOWN)
			_tri(st, Vector3(a.x + ox, ya, z_sq + z_out + oz), Vector3(b.x + ox, ya, z_in + oz),
				Vector3(a.x + ox, ya, z_in + oz), color, Vector3.UP if f == 1 else Vector3.DOWN)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_normal(normal)
		st.set_color(color)
		# UVs by facing: a top-down (x, z) projection for anything horizontal, and an ARC-LENGTH x
		# height projection for walls. A planar projection on a vertical face is degenerate — the
		# collar's side skirt first rendered as vertical smears — while the cylindrical one lets the
		# texture run DOWN a wall, which is also exactly what streaks of rust and mineral crust want.
		var uv: Vector2 = Vector2(p.x, p.z) if absf(normal.y) > 0.5 \
			else Vector2(atan2(p.z, p.x) * 0.55, p.y)
		st.set_uv(uv)
		st.add_vertex(p)
