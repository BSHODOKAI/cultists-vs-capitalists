## Frontier guard: the unmapped ground is the DISTRICT'S OWN SURFACE, unlit — never a black tile.
##
## The frontier was a near-black hex prism (0.019) with its own inner plate, one per unrevealed hex, and a
## player reads that as a broken black hex: a hole in the world, one hexagon at a time, with a rim that
## draws the very grid the overhaul is trying to lose. What makes the fix work is that the mesh stays
## NEUTRAL and FLAT while the dim lives in the renderer's instance colour — two things a later edit can
## quietly undo, which is what these tests are for.
extends Node

const _BiomeTileModels = preload("res://scripts/world/biome_tile_models.gd")
const _BiomeLibrary = preload("res://scripts/world/biome_library.gd")
const _TerrainView = preload("res://scripts/world/terrain_view.gd")


func _frontier_mesh() -> ArrayMesh:
	var biome: BiomeData = _BiomeLibrary.get_default_biome()
	return _BiomeTileModels.get_tile_mesh(biome, _TerrainView.UNMAPPED_ARCHETYPE)


## The mesh must not bake the fog. If it does, the tint stops being something the renderer can vary per
## district and per hex (and the moment a district has no surface of its own, its frontier goes black).
func test_01_the_frontier_mesh_bakes_no_darkness() -> void:
	var mesh: ArrayMesh = _frontier_mesh()
	assert(mesh != null and mesh.get_surface_count() > 0, "the frontier has no mesh")
	var arrays: Array = mesh.surface_get_arrays(0)
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	assert(colours.size() > 0, "the frontier mesh carries no vertex colours")
	var darkest: float = 1.0
	for c: Color in colours:
		darkest = minf(darkest, minf(c.r, minf(c.g, c.b)))
	assert(darkest >= 0.5,
		"the frontier mesh bakes a colour as dark as %.3f: the dim belongs to the instance colour, or the ground under the fog reads as a hole" % darkest)


## Flat, and level with the ground it meets. A prism has a rim and a rim draws the hex grid; a proud top
## is a visible step along the whole seam where the lit ground begins.
func test_02_the_frontier_is_flat_and_flush_with_the_ground() -> void:
	var box: AABB = _frontier_mesh().get_aabb()
	assert(box.size.y <= 0.10,
		"the frontier is %.3f tall: a prism's rim draws the grid it stands in" % box.size.y)
	assert(absf(box.end.y - (-0.02)) <= 0.011,
		"the frontier tops at %.3f, not at the ground's own level (-0.02, `ContinuousGround.GRADE_SINK`)" % box.end.y)
	# And it has to COVER its cell: a circumradius under 1.0 leaves a margin, and the frontier has no
	# continuous surface underneath to fill it, so the margin becomes a trench that draws the grid.
	# The LONG axis is the one that carries the circumradius: a pointy-top hexagon's x extent is
	# 2 x apothem = 1.732 x R, and its z extent is 2 x R.
	assert(maxf(box.size.x, box.size.z) >= 2.0,
		"the frontier plate spans only %.3f of its cell and leaves the margin showing: a trench per hex reads as a dark hex outline" % maxf(box.size.x, box.size.z))


## The one number that decides how the frontier reads: dark enough to recede, light enough to be ground.
func test_03_the_frontier_tint_recedes_without_going_black() -> void:
	var lum: float = _TerrainView.FRONTIER_GROUND_TINT.get_luminance()
	assert(lum >= 0.20,
		"the frontier tint is at %.3f luminance: that is a black hex again, however flat it is" % lum)
	assert(lum <= 0.60,
		"the frontier tint is at %.3f luminance: it no longer recedes from the ground the road has reached" % lum)
