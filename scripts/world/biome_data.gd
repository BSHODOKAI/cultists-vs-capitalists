## BiomeData
##
## Data-driven Resource defining a map biome's palette, unbuildable obstacle
## variants (e.g. skyscrapers in Urban Center), buildable district variants
## (e.g. commercial, industrial, residential, and transit/plaza districts),
## and cleared street-lot underlays shown when a tower is placed on a tile.
class_name BiomeData
extends Resource

@export var id: String = "urban_center"
@export var display_name: String = "Urban Center"
@export_multiline var description: String = "Dense corporate metropolis of glass skyscrapers, neon-lit commercial avenues, industrial warehouses, tenement blocks, and paved street intersections."

@export_group("Palette")
@export var street_asphalt_color: Color = Color(0.15, 0.16, 0.20, 1.0)
@export var sidewalk_curb_color: Color = Color(0.30, 0.33, 0.38, 1.0)
@export var build_zone_curb_color: Color = Color(0.32, 0.44, 0.38, 1.0)
@export var road_surface_color: Color = Color(0.11, 0.12, 0.16, 1.0)
@export var road_marking_color: Color = Color(0.92, 0.76, 0.22, 1.0)
@export var skyscraper_glass_color: Color = Color(0.16, 0.22, 0.30, 1.0)
@export var skyscraper_frame_color: Color = Color(0.28, 0.32, 0.38, 1.0)
@export var window_glow_primary: Color = Color(0.35, 0.88, 1.0, 1.0)
@export var window_glow_secondary: Color = Color(0.98, 0.78, 0.30, 1.0)
@export var window_glow_accent: Color = Color(0.95, 0.32, 0.68, 1.0)

@export_group("Tile Archetypes")
## Variants used on unbuildable (BLOCKED) hexes.
@export var unbuildable_variants: PackedStringArray = PackedStringArray([
	"skyscraper_monolith",
	"skyscraper_stepped",
	"skyscraper_twin_spire",
	"skyscraper_helipad",
])

## District archetypes used on buildable hexes before a tower is placed.
@export var district_types: PackedStringArray = PackedStringArray([
	"commercial_district",
	"industrial_district",
	"residential_district",
	"plaza_district",
])

## Cleared street-level tile variants used underneath placed towers (buildings removed).
@export var street_lot_variants: PackedStringArray = PackedStringArray([
	"street_lot_crosswalk",
	"street_lot_plaza",
	"street_lot_utility",
])


## Deterministic 32-bit positive hash for a hex coordinate + salt.
static func hash_hex(run_seed: int, hex: Vector2i, salt: int = 0) -> int:
	var h: int = (run_seed ^ (salt * 1664525)) * 1103515245 + 12345
	h = (h ^ (hex.x * 374761393)) * 668265263
	h = (h ^ (hex.y * 2147483647)) * 1274126177
	h = h ^ (h >> 15)
	return absi(h)


## Axial neighbour offsets, matching `PathConstants.HEX_DIRECTIONS`. Repeated locally so this
## Resource carries no dependency on the path layer. `tests/test_biome_tile_spread.gd` walks the
## grid with these, so the guard measures the same adjacency the picker is built around.
const _NBRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]


## Picks a deterministic unbuildable (skyscraper) variant for [param hex].
func pick_unbuildable_variant(run_seed: int, hex: Vector2i) -> String:
	if unbuildable_variants.is_empty():
		return "skyscraper_monolith"
	var idx: int = pick_constrained_variant(run_seed, hex, unbuildable_variants.size(), 101)
	return unbuildable_variants[idx]


## Picks a deterministic urban district type for [param hex].
##
## This used to hash a coarse 3x3 ZONE, so up to nine identical districts sat next to each other and
## the map read as a handful of huge blocks. Districts are now picked per hex under the same
## no-run-of-three rule as every other variant list.
func pick_district_type(run_seed: int, hex: Vector2i) -> String:
	if district_types.is_empty():
		return "commercial_district"
	var idx: int = pick_constrained_variant(run_seed, hex, district_types.size(), 202)
	return district_types[idx]


## Picks a deterministic cleared street-lot variant for a tower-occupied [param hex].
func pick_street_lot_variant(run_seed: int, hex: Vector2i) -> String:
	if street_lot_variants.is_empty():
		return "street_lot_crosswalk"
	var idx: int = pick_constrained_variant(run_seed, hex, street_lot_variants.size(), 303)
	return street_lot_variants[idx]


## Deterministic variant index where NO two adjacent hexes share a variant.
##
## The hex grid is 3-colourable in closed form — class `(q - r) mod 3`, which no two neighbours share
## — and splitting one class by a coarse checkerboard yields a fourth, so all four district and
## skyscraper variants still appear. Splitting cannot break the property: the two halves are subsets
## of a class whose members were already mutually non-adjacent.
##
## WHY NOT "seeded hash, then repair runs". A hex's variant MUST be a pure function of its own
## coordinate — terrain chunks are built lazily, in whatever order the camera wanders, so reading
## already-assigned state would give a hex a different tile depending on how the player got there.
## A pure LOCAL function cannot know its neighbours' final picks, and that is not a detail to work
## around: a window-based repair was built and MEASURED, and the hex being asked about is the centre
## of its own window but an edge of each neighbour's window, so it is resolved against a different
## configuration than the one that actually ships. The largest identical group stayed at 10-16 tiles
## over a 33x33 sample, against a target of 2 — both with plain sweeps and with repair-only sweeps
## that lock in whatever is already legal.
##
## A closed-form colouring is the only kind of rule that can promise anything about neighbours, so it
## is deliberately STRICTER than the ask: no identical adjacency at all, where the requirement was
## merely "no run of three". A run is what read as "samey" — a random field throws one about every
## sixteenth tile along a line — and rotating a tile never breaks a run up, so the VARIANT has to be
## the thing that moves.
static func pick_constrained_variant(run_seed: int, hex: Vector2i, count: int, salt: int) -> int:
	if count <= 1:
		return 0
	if count > 4:
		# More variants than the colouring has classes: fall back rather than waste a variant.
		return hash_hex(run_seed, hex, salt) % count
	var cls: int = _variant_class(hex, count)
	# A seeded relabelling only rotates which class wears which variant; it cannot make two
	# neighbours collide.
	var shift: int = hash_hex(run_seed, Vector2i.ZERO, salt) % count
	return posmod(cls + shift, count)


## A proper colouring class in `0..count-1`: two adjacent hexes never share one.
static func _variant_class(hex: Vector2i, count: int) -> int:
	var cls: int = posmod(hex.x - hex.y, 3)
	if count <= 3:
		return cls % count
	# `>> 1` is an arithmetic shift, i.e. floor(n / 2) for negatives too — which `n / 2` is not.
	if cls == 0 and posmod((hex.x >> 1) + (hex.y >> 1), 2) == 1:
		return 3
	return cls


## Returns a deterministic 60-degree rotation step (0..5) for [param hex].
func pick_orientation_steps(run_seed: int, hex: Vector2i) -> int:
	return hash_hex(run_seed, hex, 404) % 6
