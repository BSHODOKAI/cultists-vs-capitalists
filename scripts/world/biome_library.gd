## BiomeLibrary
##
## Central catalog loader for map biomes. `urban_center` is the core and the default; the other three
## are the districts a run grows into, and each is a place with its own palette, operator and — once
## their authored tile kits land — its own architecture (see `ROADMAP.md` §16).
##
## They currently reuse `urban_center`'s archetype IDS, so their ground is drawn from the urban kit in
## their own palette. That is deliberate and temporary: the ids are the seam between "which district is
## this" and "what is built here", and changing that seam later is a data-only change. What it means
## TODAY is that two districts look distinct by colour and identical by silhouette.
class_name BiomeLibrary
extends RefCounted

const DEFAULT_BIOME_ID: String = "urban_center"

const BIOME_PATHS: Array[String] = [
	"res://data/biomes/urban_center.tres",
	"res://data/biomes/cooling_basin.tres",
	"res://data/biomes/greenbelt.tres",
	"res://data/biomes/write_off_belt.tres",
]


static func load_biomes() -> Array[BiomeData]:
	var out: Array[BiomeData] = []
	for path: String in BIOME_PATHS:
		var b := load(path) as BiomeData
		if b != null:
			out.append(b)
	return out


static func get_biome(biome_id: String) -> BiomeData:
	for b: BiomeData in load_biomes():
		if b.id == biome_id:
			return b
	var fallback := BiomeData.new()
	fallback.id = biome_id if not biome_id.is_empty() else DEFAULT_BIOME_ID
	return fallback


static func get_default_biome() -> BiomeData:
	return get_biome(DEFAULT_BIOME_ID)
