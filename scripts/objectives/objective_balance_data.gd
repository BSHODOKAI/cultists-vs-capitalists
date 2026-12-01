## ObjectiveBalanceData
##
## Resource container for Objective placement, claim and capture tunables, stored
## at res://data/objective_balance.tres per engineering conventions.
class_name ObjectiveBalanceData
extends Resource

## Sites created per completed path growth.
const SITES_PER_GROWTH: int = 1
## A tower within this hex distance of a site keeps it CLAIMED.
const CLAIM_RADIUS_HEXES: int = 2
## An enemy within this hex distance of an unclaimed site pushes it toward capture.
const CAPTURE_RADIUS_HEXES: int = 2
## Consecutive waves of enemy presence before an unclaimed site flips to CAPTURED.
const CAPTURE_WAVES_REQUIRED: int = 2
## Hex radius of a site's local EFFECT aura. Sites buff the cult (or, when captured,
## the enemy) only inside this radius, so ground matters and not just ownership.
## Kept equal to CLAIM_RADIUS_HEXES on purpose: a wider aura swallows most of the
## buildable band (sites spawn within 2 hexes of the path), which makes "local"
## indistinguishable from "global". Widen only with that in mind.
const AURA_RADIUS_HEXES: int = 2
## No site is placed before this wave, so the opening stays about tower placement.
const FIRST_OBJECTIVE_WAVE: int = 10
## Max sites alive at once (older captured sites are the interesting ones).
const MAX_SITES: int = 8
## Ceiling on the TOTAL Corruption headroom all held Reservoir sites can grant at once. A
## Reservoir's headroom -- and the Rogue threshold it raises in lockstep -- is a bounded global
## safety valve, NOT an unbounded stacking one: without a cap, several Reservoirs let the cult park
## Corruption far above the base line (3 sites -> ceiling/line 175) and push THE RECKONING out of
## reach, so a run's flagship danger would scale with map luck. Set to TWO sites' worth (50) as a
## middle ground: 1 site grants +25, a 2nd grants another +25 (ceiling/line 150), and any further
## Reservoir is redundant here (it is still another site to defend, or a corporate hazard if taken).
const MAX_CORRUPTION_CAP_BONUS: int = 50
## Ceiling on the TOTAL Rite-cost discount all held Reservoir sites can grant at once. Stacking the
## discount made late Rites nearly FREE (3 sites -> Rites cost 1 Corruption), gutting the "Rites are
## Corruption spent as a resource" tension. Two sites' worth (6): 1 site -> Rites cost 6, 2 sites ->
## cost 4, no cheaper however many more you hold.
const MAX_RITE_COST_DISCOUNT: int = 6

@export var sites_per_growth: int = SITES_PER_GROWTH
@export var claim_radius_hexes: int = CLAIM_RADIUS_HEXES
@export var capture_radius_hexes: int = CAPTURE_RADIUS_HEXES
@export var capture_waves_required: int = CAPTURE_WAVES_REQUIRED
@export var aura_radius_hexes: int = AURA_RADIUS_HEXES
@export var first_objective_wave: int = FIRST_OBJECTIVE_WAVE
@export var max_sites: int = MAX_SITES
## Aggregate caps on Reservoir global effects (see MAX_CORRUPTION_CAP_BONUS / MAX_RITE_COST_DISCOUNT).
@export var max_corruption_cap_bonus: int = MAX_CORRUPTION_CAP_BONUS
@export var max_rite_cost_discount: int = MAX_RITE_COST_DISCOUNT