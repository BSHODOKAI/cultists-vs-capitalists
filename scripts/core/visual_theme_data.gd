## VisualThemeData
##
## Data-driven Resource holding colors, dimensions, and material/mesh settings
## for placeholder 3D primitives and UI styling so nothing is hardcoded in logic.
class_name VisualThemeData
extends Resource

const _C = preload("res://scripts/path/path_constants.gd")

@export_group("World Geometry")
@export var hex_size: float = 1.0
@export var hex_prism_height: float = 0.16
@export var blocked_prism_height: float = 0.55
@export var path_prism_height: float = 0.12
@export var air_altitude: float = 1.8
@export var tower_max_height: float = 1.5

@export_group("Terrain Colors")
@export var buildable_color: Color = Color(0.18, 0.22, 0.20, 1.0)
@export var buildable_zone_color: Color = Color(0.24, 0.30, 0.26, 1.0)
@export var blocked_color: Color = Color(0.32, 0.24, 0.22, 1.0)
@export var path_color: Color = Color(0.14, 0.16, 0.22, 1.0)
@export var base_marker_color: Color = Color(0.65, 0.25, 0.90, 1.0)
@export var spawn_marker_color: Color = Color(0.95, 0.25, 0.30, 1.0)

@export_group("Overlay Colors")
@export var hover_valid_color: Color = Color(0.25, 0.92, 0.45, 0.55)
@export var hover_invalid_color: Color = Color(0.95, 0.25, 0.25, 0.55)
@export var hover_neutral_color: Color = Color(0.85, 0.90, 1.0, 0.35)
@export var ghost_path_color: Color = Color(0.30, 0.88, 1.0, 0.78)
@export var preview_overlap_color: Color = Color(1.0, 0.85, 0.25, 0.85)
@export var persistent_overlap_color: Color = Color(0.78, 0.68, 0.42, 0.38)
@export var reserved_hex_color: Color = Color(0.90, 0.35, 0.20, 0.28)

## --- THE DROP ROUTE PALETTE (one distinct hue per surveyed route) -------------------------------
##
## The survey used to draw every candidate in the same colour with a bare "Route A / Route B" label,
## and nothing said which was which. A route now has a COLOUR and it keeps it everywhere it is named:
## the ribbon on the map, its billboard label, its card in the decision panel, the Hold button that
## commits to it, and the banner that announces it. "Route B" is the pink one, always.
##
## The hues are picked to be FREE OF THE MAP'S EXISTING VOCABULARY, because a route drawn in a colour
## the map already uses reads as that thing instead of as a route. Measured against what the field
## draws: the crossroads sigils and other preview furniture are GOLD (an amber Route B disappeared
## into them), build-zone highlights are GREEN, condemned towers are RED, and the cult's own overlays
## are CYAN. Azure and pink are the two hues nothing else on the field owns; violet and lime are the
## fallbacks for a survey with more routes than a fork will realistically offer.
##
## Static (not an @export) because the map, the panel and the alert banner all need the same answer and
## none of them should be able to disagree; index is the candidate index, wrapping past the last hue.
const FORK_ROUTE_COLORS: Array[Color] = [
	Color(0.34, 0.84, 1.00),  # Route A — azure
	Color(1.00, 0.36, 0.70),  # Route B — pink
	Color(0.74, 0.55, 1.00),  # Route C — violet
	Color(0.60, 1.00, 0.35),  # Route D — lime
]


static func fork_route_color(route_index: int) -> Color:
	if FORK_ROUTE_COLORS.is_empty():
		return Color.WHITE
	return FORK_ROUTE_COLORS[maxi(0, route_index) % FORK_ROUTE_COLORS.size()]


## The same hue, dimmed for a route that is NOT the one the drop will cut. Same colour at lower
## strength (never a different colour): "the road you are looking at" vs "the roads you are not". The
## default is the alpha `OverlayView.FORK_DIM_ALPHA` uses -- measured in-game, anything much below it
## stops reading as a road at all over the dark districts.
static func fork_route_dim(color: Color, alpha: float = 0.62) -> Color:
	return Color(color.r, color.g, color.b, alpha)


## Corporate Directive notices (a wave's own rules, filed in advance and shown in the Intel panel
## through the whole build phase). Cold steel rather than any threat colour: a notice is paperwork,
## not an omen -- the register is the enemy's, and the enemy announces itself.
const DIRECTIVE_NOTICE_COLOR: Color = Color(0.70, 0.84, 1.0)

## THE GRID -- the Scrap path's collector (draw / capacity / OVERDRAWN / LOAD SHEDDING). Read in
## the register of utility infrastructure: an amber plant meter, hotting up as the draw approaches
## capacity and going red when the block trips. It is deliberately NOT a mystical colour -- the
## cult wired itself into the corporation's kind of meter, and the meter reads like one.
const GRID_COLOR: Color = Color(0.95, 0.78, 0.42)
const GRID_NEAR_COLOR: Color = Color(1.0, 0.62, 0.22)
const GRID_OVER_COLOR: Color = Color(1.0, 0.38, 0.30)

## DOCTRINES -- the run-long policies sworn after a survived reckoning. Bone-white for the vow
## itself: uncrowded on the field (gold is crossroads, green is the build zone, red is condemned,
## amber belongs to the two meters), and cold enough to read as an oath rather than a threat.
## The BILL is printed in the condemned red -- a bill is what the policy crushes, and it is never
## hidden (see the draft cards, the TopBar tooltip and the settlement pre-warning).
const DOCTRINE_COLOR: Color = Color(0.90, 0.93, 1.0)
const DOCTRINE_BILL_COLOR: Color = Color(1.0, 0.50, 0.42)

@export_group("Objective Colors")
## Site nobody holds yet: corporations can still take it. Kept bright, because an
## unclaimed site is the one a player most needs to FIND -- a faint version of this
## colour proved invisible over dark district art.
@export var objective_unclaimed_color: Color = Color(0.90, 0.90, 0.95, 0.92)
## Site held by the cult (a tower stands within its claim radius).
@export var objective_claimed_color: Color = Color(0.35, 1.0, 0.62, 0.80)
## Site seized by the corporations: it is buffing the enemy right now.
@export var objective_captured_color: Color = Color(1.0, 0.22, 0.32, 0.85)
@export var range_ring_color: Color = Color(0.45, 0.85, 1.0, 0.65)
@export var buff_range_ring_color: Color = Color(1.0, 0.78, 0.22, 0.78)
@export var build_zone_valid_color: Color = Color(0.20, 0.95, 0.55, 0.52)
@export var build_zone_invalid_color: Color = Color(0.95, 0.22, 0.28, 0.48)
@export var ambient_build_zone_border_color: Color = Color(0.28, 0.82, 0.58, 0.45)
## The ambient build cue's BAND: the continuous ground tints the corridor inside the build zone with
## this colour — RGB is the multiplier, ALPHA the strength. A hint of place, not a repaint: the ground
## under it is still the district's own surface. The BORDER colour above is the same cue's edge LINE,
## and both now live on the ground itself (the per-hex ambient ring layer is retired in `OverlayView`).
## The strengths were tuned UP on the 2026-12-10 play-zoom plates: at 0.22 the band was invisible under
## the night lighting and the line could not separate from the in-zone tiles' own green kerbs.
@export var ambient_build_zone_color: Color = Color(0.62, 0.92, 0.72, 0.32)

@export_group("Branch Tints")
@export var branch_shared_color: Color = Color(0.60, 0.68, 0.76, 1.0)
@export var branch_revealed_color: Color = Color(0.68, 0.24, 0.96, 1.0)
@export var branch_rigged_color: Color = Color(0.96, 0.54, 0.16, 1.0)
## Rite branch: blood-debt crimson. Deliberately distinct from Revealed purple,
## Rigged orange, the cyan attack range ring, gold buff ring and objective greens.
@export var branch_rite_color: Color = Color(0.92, 0.28, 0.42, 1.0)

@export_group("Faction Colors")
@export var faction_swarm_syndicate: Color = Color(0.98, 0.78, 0.18, 1.0)
@export var faction_iron_board: Color = Color(0.56, 0.64, 0.74, 1.0)
@export var faction_hostile_takeover: Color = Color(0.92, 0.22, 0.48, 1.0)
@export var faction_skyline_logistics: Color = Color(0.22, 0.82, 0.96, 1.0)
@export var faction_coalition: Color = Color(0.88, 0.88, 0.95, 1.0)

@export_group("Damage Tag Colors")
@export var damage_kinetic_color: Color = Color(0.92, 0.88, 0.76, 1.0)
@export var damage_corrosive_color: Color = Color(0.42, 0.92, 0.24, 1.0)
@export var damage_psychic_color: Color = Color(0.92, 0.36, 0.84, 1.0)
@export var damage_void_color: Color = Color(0.58, 0.20, 0.96, 1.0)
@export var damage_electric_color: Color = Color(0.24, 0.84, 1.0, 1.0)


func get_faction_color(faction_id: String) -> Color:
	match faction_id:
		"swarm_syndicate":
			return faction_swarm_syndicate
		"iron_board":
			return faction_iron_board
		"hostile_takeover":
			return faction_hostile_takeover
		"skyline_logistics":
			return faction_skyline_logistics
		"coalition":
			return faction_coalition
		_:
			return Color(0.8, 0.4, 0.4, 1.0)


func get_damage_tag_color(damage_tag: int) -> Color:
	match damage_tag:
		_C.DamageTag.KINETIC:
			return damage_kinetic_color
		_C.DamageTag.CORROSIVE:
			return damage_corrosive_color
		_C.DamageTag.PSYCHIC:
			return damage_psychic_color
		_C.DamageTag.VOID:
			return damage_void_color
		_C.DamageTag.ELECTRIC:
			return damage_electric_color
		_:
			return Color.WHITE
