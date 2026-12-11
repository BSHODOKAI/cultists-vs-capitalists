## CompositionData
##
## A CROSSING: what a district boundary looks like where two districts MEET PROPERLY, instead of merely
## stopping against each other. One hex of scattered seam dressing (`BiomeData.seam_pair_archetypes`)
## says "this ground changes here"; a crossing says "this is the place where the city's storm drain
## becomes the basin's open canal", which is a thing the eye can follow across the boundary.
##
## A composition is a LINE of hexes — a corridor — that runs along the axis across the boundary: some
## hexes of the first district, then some of the second, each wearing the piece ITS OWN district
## declares. The corridor is enumerated from one end only (the pair's first district, in sorted order),
## so both sides of the boundary compute the same crossing whichever side is asking, and every hex in it
## resolves the same way no matter which chunk is built first. See `CompositionField`.
class_name CompositionData
extends Resource

## The two district ids this crossing joins, in SORTED order. The order is load-bearing: `first_*` is
## always the alphabetically-first district, and the corridor is always measured from its side.
@export var pair: PackedStringArray = PackedStringArray()
## One crossing per this many boundary hexes, along the boundary. Crossings that land closer than their
## own length to another candidate lose to it (`CompositionField` ranks them), so this is a density, not
## a stride.
@export_range(1, 40) var spacing_hexes: int = 6
## The piece that stands INSIDE the run, one hex before the boundary hex — a gate, a lock, a headwall —
## or "" for a corridor that is only ever one piece per district.
##
## A run of one piece is a run of ONE piece: with `first_hexes` above 1 the corridor would otherwise lay
## the same model on two hexes in a row, and two spillway gates side by side read as a mistake rather
## than as a canal. The gate is owned by the FIRST district — it stands on one of its hexes — so it must
## be authored for `first_id()`, like any other piece on that side. It does not take the boundary hex:
## the hex that meets the other district stays the run piece, so the corridor reads gate -> canal mouth
## -> the other district's piece, in one line.
@export var gate_archetype: String = ""
## How many hexes of the FIRST district the corridor covers, the boundary hex included.
@export_range(1, 4) var first_hexes: int = 2
## How many hexes of the SECOND district it reaches across the boundary.
@export_range(1, 4) var second_hexes: int = 1
## The piece the first district stands on its stretch of the corridor.
@export var first_archetype: String = ""
## The piece the second district stands on its stretch.
@export var second_archetype: String = ""
## Crossings are held back this many hexes from a place where THREE districts meet. A triple point needs
## its own composition (not built yet); until it has one, a two-district crossing next to it reads as a
## transition that ignores the third district standing beside it.
@export_range(0, 8) var junction_margin_hexes: int = 2


## A stable key for the unordered pair of district ids, so the catalogue, the data resources and the
## resolver all agree about which composition belongs to a boundary regardless of which side asks.
## Lives here, on the data, to keep the resolver's dependency on the district field one-way.
static func pair_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


## The corridor's length in hexes.
func total_hexes() -> int:	return first_hexes + second_hexes


## The furthest any of its hexes sits from the boundary hex — the radius a query has to search, and the
## extra band width a hex must be inside to belong to a crossing.
func reach_hexes() -> int:
	return maxi(maxi(first_hexes, second_hexes) - 1, 0)


func first_id() -> String:
	return String(pair[0]) if pair.size() > 0 else ""


func second_id() -> String:
	return String(pair[1]) if pair.size() > 1 else ""


## True when the resource is complete enough to place. A half-authored crossing is worse than none: it
## would put one district's piece on the other district's ground.
func is_valid() -> bool:
	if pair.size() != 2 or first_id().is_empty() or second_id().is_empty():
		return false
	if first_id() >= second_id():
		return false   # the pair must be in sorted order; the corridor's enumeration depends on it
	if first_archetype.is_empty() or second_archetype.is_empty():
		return false
	if not gate_archetype.is_empty() and gate_archetype == first_archetype:
		return false   # a gate that IS the run piece is not a gate
	if first_hexes < 1 or second_hexes < 1 or spacing_hexes < 1:
		return false
	return true


## The piece [param district_id] stands on its stretch of this corridor, or "" when it is not part of
## the pair at all.
func archetype_for(district_id: String) -> String:
	if district_id == first_id():
		return first_archetype
	if district_id == second_id():
		return second_archetype
	return ""
