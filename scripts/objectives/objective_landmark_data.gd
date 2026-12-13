## ObjectiveLandmarkData
##
## The PRESENTATION identity of one objective site in one district: what the place is CALLED, a
## line of place-flavour, and the sentence the seizure banner speaks when the corporations take it.
##
## The EFFECT stays on [ObjectiveData] -- a landmark record only ever overrides text the player
## reads. That split is deliberate: an effect can never be tuned by editing a name file, and two
## districts can host the same mechanic under their own names (the Cooling Basin's coolant well and
## the Greenbelt's root cistern are both a [code]corruption_reservoir[/code]).
class_name ObjectiveLandmarkData
extends Resource

## Matches [member ObjectiveData.id], NOT [member ObjectiveData.kind]. Every presentation layer
## keys on the id string -- the indicator glyphs, the 3D landmark models, the telemetry -- and an
## int would tie a name to enum ORDER, so inserting a kind would silently rename every site.
@export var kind_id: String = ""

## Matches [member BiomeData.id]: the district the site's hex resolves to.
@export var biome_id: String = ""

## Stable id for the landmark's own art family (concepts, models). Informational outside the art
## pipeline -- the 3D registry keys on the [code]kind_id@biome_id[/code] pair this record is filed
## under, so the two can never drift apart.
@export var landmark_id: String = ""

@export var display_name: String = ""

## One line of PLACE, not of effect: the mechanic is already stated by the objective's own effect
## summary (TowerPanel prints it right beside this name), so restating it here would say the same
## thing twice in the same panel.
@export var description: String = ""

## Shown when the site flips to CAPTURED. Never names a company -- the attacking faction is seeded,
## so the message has to read true whoever is actually on the field.
@export var seizure_message: String = ""


## Stable lookup key for the (kind, district) pair.
static func make_key(p_kind_id: String, p_biome_id: String) -> String:
	return "%s@%s" % [p_kind_id, p_biome_id]
