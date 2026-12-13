## DoctrineData
##
## Designer-editable definition of a single DOCTRINE -- a RUN-LONG policy the cult adopts after
## surviving a reckoning (a settlement or a Ledger pack), drafted three-at-a-time from a shuffled
## deck with no repeats.
##
## A doctrine is progression with a bill attached, and the bill is never hidden:
##   * [member effects] is what the doctrine DOES for the rest of the run.
##   * [member bill] is what it COSTS the rest of the run -- chiefly `settlement_debt_add`, debt the
##     next settlement carries (severity, i.e. rogue levels and spawn count), itemized in the
##     settlement pre-warning line so the number is always legible before it is collected.
##
## Bills use a deliberately narrow vocabulary (three keys): `settlement_debt_add` (uniform across
## almost every doctrine), `rite_cost_add` and `shed_jam_chance_add` (a handful of specific
## surcharges). Adding a bill key means teaching every readout that itemizes bills about it, so the
## vocabulary stays small on purpose.
##
## Stored as .tres files under res://data/doctrines/ and loaded via [DoctrineLibrary].
class_name DoctrineData
extends Resource

## Grouping used for telemetry and future draft shaping (at most one per family is NOT enforced --
## a doctrine draft always offers three distinct cards from the deck; family is for the books).
enum Family {
	GRID,      # the Scrap path's plant: capacity, service and outages
	ECONOMY,   # how the run earns and spends
	POWER,     # the cult's own numbers
	CREDITOR,  # the meter and the settlement cycle itself
}

@export var id: String = ""
@export var display_name: String = "DOCTRINE"
## One line: what the doctrine DOES for the rest of the run (shown verbatim on the draft card).
@export_multiline var description: String = ""
@export var family: Family = Family.ECONOMY

@export_group("Effects (run-long; read at their natural call sites)")
## Additive grid capacity in draw units (TowerSystem/GridSystem capacity).
@export var grid_capacity_add: int = 0
## Multiplier on KEEP servicing cost (0.75 = a quarter cheaper). 1.0 = neutral.
@export var keep_cost_mult: float = 1.0
## When true, a LOAD SHEDDING settle restores every rig to 0 Jank instead of its baseline.
@export var shed_jank_to_zero: bool = false
## Multiplier on jam duration (0.8 = jams burn out 20% faster). 1.0 = neutral.
@export var jam_duration_mult: float = 1.0
## Multiplier on Scrap paid per kill. 1.0 = neutral.
@export var kill_scrap_mult: float = 1.0
## Multiplier on Offerings paid per kill. 1.0 = neutral.
@export var kill_offering_mult: float = 1.0
## Multiplier on passive Offering income (tithe boxes). 1.0 = neutral.
@export var income_mult: float = 1.0
## Multiplier on tower build costs (0.92 = 8% off). 1.0 = neutral.
@export var build_cost_mult: float = 1.0
## Additive sell-refund ratio (0.15 turns the 0.70 refund into 0.85). 0.0 = neutral.
@export var sell_refund_add: float = 0.0
## Multiplier on all tower damage. 1.0 = neutral.
@export var tower_damage_mult: float = 1.0
## Additive continuous-detector aura radius, in hexes. 0.0 = neutral.
@export var detection_range_add: float = 0.0
## Multiplier on Corruption LANDED (the settlement's accrued clock). 0.85 = the clock gains 15% less
## from every feed; it never changes the standing meter itself, only how fast the cycle fills.
@export var corruption_accrual_mult: float = 1.0
## Additive settlement threshold (the line the accrued clock must reach). 0 = neutral.
@export var settlement_threshold_add: int = 0

@export_group("Bill (run-long; itemized in the settlement pre-warning)")
## Debt the next settlement carries (severity -> rogue levels and spawn count). 0 = none.
@export var bill_settlement_debt_add: int = 0
## Corruption added to the price of every Rite drawn. 0 = none.
@export var bill_rite_cost_add: int = 0
## Jam chance added to every rig's LOAD SHEDDING roll. 0.0 = none.
@export var bill_shed_jam_chance_add: float = 0.0


func get_family_name() -> String:
	return Family.keys()[family] as String


## The doctrine's effects as a Dictionary keyed for [DoctrineSystem]'s aggregation.
func get_effects() -> Dictionary:
	return {
		"grid_capacity_add": grid_capacity_add,
		"keep_cost_mult": keep_cost_mult,
		"shed_jank_to_zero": shed_jank_to_zero,
		"jam_duration_mult": jam_duration_mult,
		"kill_scrap_mult": kill_scrap_mult,
		"kill_offering_mult": kill_offering_mult,
		"income_mult": income_mult,
		"build_cost_mult": build_cost_mult,
		"sell_refund_add": sell_refund_add,
		"tower_damage_mult": tower_damage_mult,
		"detection_range_add": detection_range_add,
		"corruption_accrual_mult": corruption_accrual_mult,
		"settlement_threshold_add": settlement_threshold_add,
	}


## The doctrine's bill as a Dictionary keyed for [DoctrineSystem]'s aggregation.
func get_bill() -> Dictionary:
	return {
		"settlement_debt_add": bill_settlement_debt_add,
		"rite_cost_add": bill_rite_cost_add,
		"shed_jam_chance_add": bill_shed_jam_chance_add,
	}


## One short, ready-to-show line naming every part of the bill, e.g.
## "+6 next settlement debt - Rites cost +1 Corruption". Never empty when a bill exists, and
## rendered from the data so a new bill key cannot silently stop being printed.
func get_bill_line() -> String:
	var parts: Array[String] = []
	if bill_settlement_debt_add > 0:
		parts.append("+%d next settlement debt" % bill_settlement_debt_add)
	if bill_rite_cost_add > 0:
		parts.append("Rites cost +%d Corruption" % bill_rite_cost_add)
	if bill_shed_jam_chance_add > 0.0:
		parts.append("+%d%% jam chance when the block sheds" % int(round(bill_shed_jam_chance_add * 100.0)))
	return " - ".join(parts)
