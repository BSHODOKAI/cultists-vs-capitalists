## DoctrineLibrary
##
## Central catalog loader for DOCTRINES (under res://data/doctrines/): the run-long policies the
## cult drafts after surviving a reckoning (see [DoctrineSystem] and GameState's draft trigger).
class_name DoctrineLibrary
extends RefCounted

## Every effect key a doctrine may carry. [DoctrineSystem] aggregates exactly these keys, and each
## key has exactly one natural call site -- adding an effect means adding it here, in
## DoctrineData.get_effects(), and at that call site.
const EFFECT_KEYS: Array[String] = [
	"grid_capacity_add",
	"keep_cost_mult",
	"shed_jank_to_zero",
	"jam_duration_mult",
	"kill_scrap_mult",
	"kill_offering_mult",
	"income_mult",
	"build_cost_mult",
	"sell_refund_add",
	"tower_damage_mult",
	"detection_range_add",
	"corruption_accrual_mult",
	"settlement_threshold_add",
]

## Every bill key. Kept deliberately short (three) -- every readout that itemizes doctrine debt
## must know every key, so the vocabulary grows only with a deliberate, documented decision.
const BILL_KEYS: Array[String] = [
	"settlement_debt_add",
	"rite_cost_add",
	"shed_jam_chance_add",
]

## All doctrine .tres paths, in spec order.
const DOCTRINE_PATHS: Array[String] = [
	"res://data/doctrines/heavy_feed.tres",
	"res://data/doctrines/night_shift.tres",
	"res://data/doctrines/fused_out.tres",
	"res://data/doctrines/long_hours.tres",
	"res://data/doctrines/salvage_rights.tres",
	"res://data/doctrines/rolling_tithe.tres",
	"res://data/doctrines/bulk_rate.tres",
	"res://data/doctrines/widows_share.tres",
	"res://data/doctrines/standing_order.tres",
	"res://data/doctrines/sleepless_watch.tres",
	"res://data/doctrines/cold_ledger.tres",
	"res://data/doctrines/patient_debt.tres",
]


## Loads all Doctrine definitions from res://data/doctrines/.
static func load_doctrines() -> Array[DoctrineData]:
	var out: Array[DoctrineData] = []
	for path: String in DOCTRINE_PATHS:
		var d := load(path) as DoctrineData
		if d != null:
			out.append(d)
	return out


## Returns a Dictionary mapping doctrine id (String) -> DoctrineData for all doctrines.
static func load_doctrine_map() -> Dictionary:
	var out: Dictionary = {}
	for d: DoctrineData in load_doctrines():
		out[d.id] = d
	return out


## Returns a specific DoctrineData by id, or null if not found.
static func get_doctrine(doctrine_id: String) -> DoctrineData:
	for d: DoctrineData in load_doctrines():
		if d.id == doctrine_id:
			return d
	return null
