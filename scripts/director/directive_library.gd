## DirectiveLibrary
##
## Central catalog loader for CORPORATE DIRECTIVES (under res://data/directives/): the wave-scoped
## rule notices the Wave Director may serve from `DirectorBalanceData.directives_start_wave`
## onward (see WaveDirector._pick_wave_directives).
class_name DirectiveLibrary
extends RefCounted

## All directive .tres paths, in spec order.
const DIRECTIVE_PATHS: Array[String] = [
	"res://data/directives/reinforced.tres",
	"res://data/directives/insured.tres",
	"res://data/directives/non_refundable.tres",
	"res://data/directives/surge_pricing.tres",
	"res://data/directives/overtime.tres",
	"res://data/directives/deregulated.tres",
	"res://data/directives/compound_interest.tres",
	"res://data/directives/blackout.tres",
]

## Every modifier key that MULTIPLIES when several directives are served at once.
const _MULTIPLIER_KEYS: Array[String] = [
	"enemy_speed_mult",
	"enemy_hp_mult",
	"kill_offering_mult",
	"kill_scrap_mult",
	"slow_strength_mult",
	"detection_range_mult",
	"kinetic_resist_mult",
]


## Loads all Directive definitions from res://data/directives/.
static func load_directives() -> Array[DirectiveData]:
	var out: Array[DirectiveData] = []
	for path: String in DIRECTIVE_PATHS:
		var d := load(path) as DirectiveData
		if d != null:
			out.append(d)
	return out


## Returns a Dictionary mapping directive id (String) -> DirectiveData for all directives.
static func load_directive_map() -> Dictionary:
	var out: Dictionary = {}
	for d: DirectiveData in load_directives():
		out[d.id] = d
	return out


## Returns a specific DirectiveData by id, or null if not found.
static func get_directive(directive_id: String) -> DirectiveData:
	for d: DirectiveData in load_directives():
		if d.id == directive_id:
			return d
	return null


## A fresh, neutral aggregate (all multipliers 1.0, additive feeds 0, no cap, no ids).
static func neutral_modifiers() -> Dictionary:
	return {
		"enemy_speed_mult": 1.0,
		"enemy_hp_mult": 1.0,
		"kill_offering_mult": 1.0,
		"kill_scrap_mult": 1.0,
		"corruption_per_kill": 0,
		"slow_strength_mult": 1.0,
		"detection_range_mult": 1.0,
		"kinetic_resist_mult": 1.0,
		"hit_damage_cap": 0.0,
		"ids": [],
	}


## Fold one directive's wave modifiers into a running aggregate. Multipliers multiply, additive
## feeds add, and the hit cap keeps the STRONGEST (lowest) non-zero cap. `ids` collects every
## directive in the aggregate, in service order.
static func merge_modifiers(dst: Dictionary, src: Dictionary) -> void:
	for key: String in _MULTIPLIER_KEYS:
		dst[key] = float(dst.get(key, 1.0)) * float(src.get(key, 1.0))
	dst["corruption_per_kill"] = (
		int(dst.get("corruption_per_kill", 0)) + int(src.get("corruption_per_kill", 0))
	)
	var cap_src: float = float(src.get("hit_damage_cap", 0.0))
	if cap_src > 0.0:
		var cap_dst: float = float(dst.get("hit_damage_cap", 0.0))
		dst["hit_damage_cap"] = cap_src if cap_dst <= 0.0 else minf(cap_dst, cap_src)
	var ids: Array = dst.get("ids", []) as Array
	ids.append(String(src.get("id", "")))
	dst["ids"] = ids
