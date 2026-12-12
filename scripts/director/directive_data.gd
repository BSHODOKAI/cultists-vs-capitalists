## DirectiveData
##
## Designer-editable definition of a single CORPORATE DIRECTIVE -- a wave-scoped rule the
## Adaptive Wave Director may serve alongside (never instead of) the ordinary roster.
##
## A directive is a NOTICE, not a stat: it changes the rules of one wave, it is filed in advance
## (the Intel panel shows it through the whole build phase), and every notice names the tool that
## answers it ([member counter_text]) -- the answer is always a tool the run can already field.
## Directives deliberately do NOT inflate the wave's HP or body count: the budget still buys what
## it always bought, and the notice changes the SHAPE of the wave instead. That is what keeps the
## ramp from ever cliffing (see WaveDirector._pick_wave_directives).
##
## Stored as .tres files under res://data/directives/ and loaded via [DirectiveLibrary].
class_name DirectiveData
extends Resource

## Deck bucket. At most one directive per family may be served on the same wave, so two notices
## can never stack into one unanswerable demand.
enum Family {
	PLATING,   # damage shape: how hits land
	CLAIMS,    # per-hit settlement rules
	PRICING,   # kill payouts and the wave's own economy
	TEMPO,     # the speed and delivery of the wave
	CONTROL,   # how the cult's slows and roots land
	UTILITY,   # detection and visibility
	CREDITOR,  # the notice that pushes the player's own Corruption clock
}

@export var id: String = ""
@export var display_name: String = "DIRECTIVE"
## One line: what the notice DOES this wave (shown verbatim in the Intel panel).
@export_multiline var description: String = ""
## One line: the tool the wave is asking for. Never hidden -- a notice that cannot be answered in
## the player's own language is a gotcha, and this game does not do gotchas.
@export_multiline var counter_text: String = ""
@export var family: Family = Family.PLATING
## Notice slots this directive consumes (1 = one slot). Bounded by the per-wave slot count, so
## the number of active notices can never grow without limit.
@export var slot_cost: int = 1
## First wave this directive may be served at all (per-directive gate on top of the director's
## start wave).
@export var min_wave: int = 0
## When true, the director serves it only on a wave whose roster actually fields Cloaked units:
## a notice that changes nothing about tonight's wave is a wasted slot.
@export var require_cloaked_roster: bool = false

@export_group("Wave Effects (aggregated by WaveDirector, applied by TowerSystem)")
## Multiplier on spawned enemy speed (1.0 = neutral).
@export var enemy_speed_mult: float = 1.0
## Multiplier on spawned enemy max HP (1.0 = neutral).
@export var enemy_hp_mult: float = 1.0
## Multiplier on Offerings paid per kill (0.0 = kills pay no Offerings).
@export var kill_offering_mult: float = 1.0
## Multiplier on Scrap paid per kill (1.0 = neutral).
@export var kill_scrap_mult: float = 1.0
## Corruption fed per kill this wave (routed through the same per-wave kill-feed cap as Rite
## kills, so one enormous night cannot hand the creditor a whole cycle).
@export var corruption_per_kill: int = 0
## Multiplier on the strength of slows applied to enemies (0.5 = slows run at half strength).
@export var slow_strength_mult: float = 1.0
## Multiplier on continuous detector-aura radii (0.5 = detection ranges halved).
@export var detection_range_mult: float = 1.0
## Multiplier on KINETIC damage taken (0.75 = Kinetic damage settles 25% lower).
@export var kinetic_resist_mult: float = 1.0
## When > 0.0: no single hit an enemy takes may settle above this many damage (0.0 = disabled).
@export var hit_damage_cap: float = 0.0


func get_family_name() -> String:
	return Family.keys()[family] as String


## Wave-scoped modifiers with every effect lerped from its NEUTRAL value by [param scale]
## (1.0 = full strength). The director passes the first-contact softening so each directive is
## always introduced at half strength before it bites -- the same "gentle on first contact"
## doctrine the first settlement and the first Ledger follow.
func get_wave_modifiers(scale: float = 1.0) -> Dictionary:
	var s: float = clampf(scale, 0.0, 1.0)
	return {
		"id": id,
		"family": family,
		"enemy_speed_mult": lerpf(1.0, enemy_speed_mult, s),
		"enemy_hp_mult": lerpf(1.0, enemy_hp_mult, s),
		"kill_offering_mult": lerpf(1.0, kill_offering_mult, s),
		"kill_scrap_mult": lerpf(1.0, kill_scrap_mult, s),
		"corruption_per_kill": int(floor(float(maxi(0, corruption_per_kill)) * s)),
		"slow_strength_mult": lerpf(1.0, slow_strength_mult, s),
		"detection_range_mult": lerpf(1.0, detection_range_mult, s),
		"kinetic_resist_mult": lerpf(1.0, kinetic_resist_mult, s),
		"hit_damage_cap": maxf(0.0, hit_damage_cap) * s,
	}
