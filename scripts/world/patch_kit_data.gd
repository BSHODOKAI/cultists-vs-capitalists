## PatchKitData
##
## A KIT of patch blocks: the objects that compose a district's fabric where the hex grid is only
## superimposed on it (`ROADMAP.md` §17).
##
## The distinction from every other tile in the project: a tile is authored to ONE HEX and placed at
## that hex's centre, so a district built from tiles can only read as a board. A patch block is authored
## to a FOOTPRINT (`AuthoredTileModels.fit_into_patch`), placed at an offset the kit chooses, and its
## silhouette crosses hex edges. One kit composes a group of them around one anchor hex.
##
## A composition stands only where the rules never needed the ground anyway: outside the build band, off
## the road, off the base, off rubble. That is not a limitation, it is the contract that keeps a
## display-side arrangement from taking a decision away from the player — see `PatchLayout`.
class_name PatchKitData
extends Resource

## World units per hex step when turning a radius into a hex count. The minimum centre-to-centre
## distance between two hexes, so a radius divided by it never under-covers.
const HEX_STEP: float = 1.5

## The district whose fabric this kit composes. One kit per district for now; the catalogue is keyed by
## biome id and holds a list, so a district can carry several later.
@export var biome: String = ""
## The archetype id this kit stands: a registered PATCH entry (`AuthoredTileModels.TILES`), so the kit
## never names a GLB and a re-take of the model needs no change here.
@export var block_archetype: String = ""
## The block's authored long side, in world units — the same number the WIDEST block's registry entry
## fits it to. The footprint math uses this one number for every block in the kit, so naming the widest
## over-covers rather than under-covers (a narrower block claims ground it does not need; a wider one
## would leave a corner of itself unreserved).
@export var block_width: float = 2.2
## Where each block stands, relative to the anchor hex's centre, in WORLD units. Deliberately not hex
## steps: half a hex of stagger is what stops a group from reading as a lattice.
@export var block_offsets: PackedVector3Array = PackedVector3Array()
## The archetype each block draws, in the same order as [member block_offsets]. Empty entries fall back
## to [member block_archetype], so a kit of one repeated block stays one line of data — and a kit that
## mixes models (a commercial slab beside a low shed beside a tenement) is what keeps a composed street
## from reading as the same building stamped six times.
@export var block_archetypes: PackedStringArray = PackedStringArray()
## Each block's rotation about Y, in radians, in the same order as [member block_offsets]. The registry
## entry's own yaw presents the model to the camera; this one turns it where the kit wants it.
@export var block_yaws: PackedFloat32Array = PackedFloat32Array()
## One composition per this many candidate hexes, along the district. Compositions closer than their own
## footprint to another candidate lose to it (`PatchLayout` ranks them), so this is a density.
@export_range(1, 40) var spacing_hexes: int = 3
## How many hexes clear of the PATH a composition must stand. The build zone is 2, so 3 means a
## composition can only ever stand on ground the player was never offered — which is what makes
## reserving its hexes free rather than a tax.
@export_range(1, 12) var min_path_distance: int = 3


func block_count() -> int:
	return block_offsets.size()


## The archetype block [param index] draws: its own when the kit names one, the kit's single archetype
## otherwise.
func archetype_at(index: int) -> String:
	if index < block_archetypes.size() and not block_archetypes[index].is_empty():
		return block_archetypes[index]
	return block_archetype


func yaw_at(index: int) -> float:
	return block_yaws[index] if index < block_yaws.size() else 0.0


## Half the composition's longest axis plus a block, in world units: how far the whole group reaches
## from the anchor. The footprint and the conflict radius are both derived from it, so a kit that places
## its blocks further apart automatically claims more room and pushes its neighbours further away.
func radius_units() -> float:
	var r: float = 0.0
	for o: Vector3 in block_offsets:
		r = maxf(r, Vector2(o.x, o.z).length())
	return r + block_width * 0.5


## Hexes from the anchor the composition can reach. Two things have to fit inside it, and leaving either
## out is a live bug, not a rounding detail: how far the blocks stand (plus half a block), AND the slack
## the coverage test allows a hex centre beyond that. `_covers` counts a hex as covered when its centre
## is within half a block plus a hex step of a block's centre, so the farthest covered centre sits
## `radius_units() + HEX_STEP` from the anchor — a reach one ring short of that leaves a hex suppressed
## by a composition whose own footprint does not claim it, drawn but unreserved. `test_05` catches it.
func reach_hexes() -> int:
	return clampi(ceili((radius_units() + HEX_STEP) / HEX_STEP), 1, 6)


## True when the kit is complete enough to compose. A half-authored kit is worse than none: it would
## place a block whose offset, size or rotation came from a default nobody chose.
func is_valid() -> bool:
	if biome.is_empty():
		return false
	if block_count() < 1 or block_yaws.size() != block_count():
		return false
	if block_archetypes.size() > 0 and block_archetypes.size() != block_count():
		return false
	for i: int in range(block_count()):
		if archetype_at(i).is_empty():
			return false
	if block_width <= 0.0 or spacing_hexes < 1 or min_path_distance < 1:
		return false
	return true
