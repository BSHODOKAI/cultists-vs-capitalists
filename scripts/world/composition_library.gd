## CompositionLibrary
##
## Central catalogue for district CROSSINGS (`CompositionData`). One composition per pair of districts;
## a pair with no entry simply has no crossing, and its boundary is dressed by the scattered seam props
## alone, which is what every boundary is today except the one below.
##
## Paths are listed rather than globbed, for the same reason `BiomeLibrary` lists its biomes: a data set
## that ships a new crossing is edited in two places, both of them readable, and a missing file is a
## loud warning instead of a silently absent feature.
class_name CompositionLibrary
extends RefCounted

const COMPOSITION_PATHS: Array[String] = [
	"res://data/compositions/urban_center__cooling_basin.tres",
]


## Pair key -> CompositionData, for every composition that is complete enough to place.
static func load_compositions() -> Dictionary:
	var out: Dictionary = {}
	for path: String in COMPOSITION_PATHS:
		var c: CompositionData = null
		if ResourceLoader.exists(path):
			c = load(path) as CompositionData
		if c == null:
			push_warning("[CompositionLibrary] missing composition resource: " + path)
			continue
		if not c.is_valid():
			push_warning("[CompositionLibrary] ignoring an incomplete composition: " + path)
			continue
		out[CompositionData.pair_key(c.first_id(), c.second_id())] = c
	return out
