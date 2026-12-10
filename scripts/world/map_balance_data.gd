## MapBalanceData
##
## Tunables for the multi-biome groundwork: how the DISTRICTS are laid out across the ground, and how
## much ground a lane's growth REVEALS. Pure data, read by [DistrictMap] and [RevealField].
##
## The layout numbers are not taste — they are measured. `tests/baselines/growth_footprint.md` reports
## what a run's territory actually is: roughly 35 hexes across, with each lane's spawn end about 20
## hexes from the Sanctum, and only ~0.4 hexes of outward travel per growth. Districts are sized
## against THAT, not against the length of the road (which coils to ~200 hexes inside that footprint).
class_name MapBalanceData
extends Resource

const DEFAULT_PATH: String = "res://data/map_balance.tres"

@export_group("District layout")
## Hex radius around the Sanctum that is ALWAYS the core biome, whatever the lattice says.
##
## Two constraints pin this, and they pull in opposite directions:
##   * **At least the initial path's own reach (~10-11 hexes).** The run opens with an 18-hex road
##     that already spreads that far, so a smaller disc would put a seam through the Sanctum's own
##     neighbourhood on wave 1.
##   * **Small enough that the first change is a beat, not an ending.** Reach passes 12 between waves
##     15 and 20 (measured), so ~12 puts the first district change around wave 20.
##
## It is a floor, not the whole story: [member core_anchor_radius] closes the gap the disc cannot.
@export var core_radius: int = 12
## Hexes around any [member DistrictMap.core_anchors] (the run's opening path) that are core too.
##
## The disc alone leaves the opening in two districts on some seeds — measured over 200 seeds, the
## initial path's spawn end sits 2 to 17 hexes from the Sanctum (median 14, and 62 seeds at 17), so a
## 12-hex disc strands the tail of the road, and the spawn end the first growth extends FROM, out in
## whatever district the lattice rolled. Anchoring the opening route with a small margin makes the
## opening unambiguously the city on every seed, and puts the first district change at the FIRST
## growth (which is the beat §16 asks for) instead of leaving it to the lattice's luck.
@export var core_anchor_radius: int = 2
## Distance between neighbouring lattice sites, in hexes. A boundary sits roughly halfway between two
## sites, so the spacing is really "how big is a place" — and it is bounded from BOTH sides:
##   * large enough to read as a district rather than a patch (at gameplay zoom the view is ~10 hexes
##     across, so 14 hexes fills more than a screen);
##   * small enough that several fit inside a run's reach. The territory is ~20 hexes in radius and
##     the core claims the middle ~12, so the outer band is only ~8 hexes thick: at 18 hexes of
##     spacing a whole run saw exactly ONE district outside the city, which is decoration rather than
##     geography. At 14 it sees three or four.
## Wider spacings (38, 48) are never crossed at all in a 20-boss-wave run.
@export var lattice_spacing: int = 14
## How far a site's centre may wander from its lattice cell, as a fraction of the spacing. Keeps the
## boundaries organic instead of a lattice of straight rays, while staying small enough that a hex's
## nearest site is always found by checking the 3x3 cell neighbourhood.
@export var site_jitter: float = 0.28

@export_group("Reveal")
## Hexes around any committed lane hex that are mapped ground. Must exceed the 2-hex build zone plus
## the overlap band, or the player could be asked to build on ground that does not exist yet.
@export var reveal_radius: int = 6
## Hexes around a PREVIEWED (ghost) lane: the survey the player is shown two waves before the boss.
@export var preview_reveal_radius: int = 5
## Slack added to the revealed bounds when the camera clamps its pan (the mapped edge is a soft edge,
## not a wall — the player should be able to look a little way into the unmapped ground).
@export var reveal_bound_slack: int = 2

@export_group("Districts")
## Biome id used for the core, and the fallback when the catalogue has nothing else.
@export var core_biome_id: String = "urban_center"
## Share (percent) of a district BOUNDARY hex's ground that wears the NEIGHBOURING district's tiles
## instead of its own, so a seam reads as a ragged band rather than a razor edge between two palettes.
##
## Bounded from below because a seam nobody can see is not a transition, and from above because past
## roughly half the boundary stops describing either place: the player should still be able to tell
## which district they are building in. 0 disables blending entirely (the crisp-seam look).
@export_range(0, 100) var seam_mix_percent: int = 35
## How many hexes from a district boundary may wear that district's SEAM PROPS
## (`BiomeData.seam_archetypes`) — the "short seam of shared props" of `ROADMAP.md` §16.
##
## 1 is the boundary hexes themselves, 2 adds one ring in from the border, and 0 disables the seam
## channel outright (in which case nothing about it is even asked). Kept short on purpose: the seam is a
## place where two districts MEET, and a wide band stops describing a meeting and starts describing a
## third kind of ground.
@export_range(0, 4) var seam_band_hexes: int = 1


@export_group("Ground surface (experimental)")
## Draw the ground as ONE continuous surface per chunk instead of one tile per hex.
##
## This is the overhaul's opt-in switch and it is OFF by default: the per-hex renderer is the shipped
## look, and the continuous one is being proved against it on a single crossing before it goes anywhere
## near the rest of the map. See `ROADMAP.md` §17.
##
## The reason it exists: a district boundary drawn hex by hex can only ever be a stair of six-sided
## patches, and a patch that carries no surface of its own reads as a HOLE in the world rather than as
## ground. A single surface per chunk, sampled in world space and cross-faded across the boundary, has
## neither problem — and it is what lets the hexes go back to being a rules layer rather than art.
@export var continuous_ground: bool = false
## How wide the cross-fade between two districts' ground is, in HEXES, measured either side of the
## boundary. At 2.0 a district's own surface is pure from two hexes inside its edge inward and the two
## meet over the four hexes in between.
##
## Wide enough to hide the boundary's hex staircase, and narrow enough that the middle of a district
## still reads as that district rather than as a gradient. It is a DISTANCE, in the gameplay metric
## (hexes), like every other length in this file.
@export var ground_blend_hexes: float = 2.0


## The shipped tunables, or built-in defaults when the resource is missing (so a headless test or a
## tool never has to guard the load).
static func load_default() -> MapBalanceData:
	var res: MapBalanceData = null
	if ResourceLoader.exists(DEFAULT_PATH):
		res = load(DEFAULT_PATH) as MapBalanceData
	return res if res != null else MapBalanceData.new()
