## PatchLibrary
##
## Central catalogue for district FABRIC kits (`PatchKitData`) — the blocks that compose a district's
## built area where the hex grid is only superimposed on it (`ROADMAP.md` §17).
##
## Keyed by biome id, each holding a LIST, so a district can compose from more than one kit later
## without a schema change. Paths are listed rather than globbed, for the same reason every other
## catalogue in this project lists them: a data set that ships a new kit is edited in two readable
## places, and a missing file is a loud warning instead of a silently absent feature.
class_name PatchLibrary
extends RefCounted

const PATCH_PATHS: Array[String] = [
	"res://data/patches/city_block_kit.tres",
	"res://data/patches/city_row_kit.tres",
	"res://data/patches/basin_works_kit.tres",
]


## Biome id -> Array[PatchKitData], for every kit complete enough to compose.
static func load_kits() -> Dictionary:
	var out: Dictionary = {}
	for path: String in PATCH_PATHS:
		var kit: PatchKitData = null
		if ResourceLoader.exists(path):
			kit = load(path) as PatchKitData
		if kit == null:
			push_warning("[PatchLibrary] missing patch kit resource: " + path)
			continue
		if not kit.is_valid():
			push_warning("[PatchLibrary] ignoring an incomplete patch kit: " + path)
			continue
		if not out.has(kit.biome):
			out[kit.biome] = []
		(out[kit.biome] as Array).append(kit)
	return out
