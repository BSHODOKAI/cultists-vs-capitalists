## DoctrineSystem
##
## Run-scoped book of DOCTRINES: the run-long policies the cult adopts after surviving a reckoning.
## Pure logic (RefCounted), owned by GameState, fully deterministic -- the deck is shuffled from the
## run seed with its own salt and drawn WITHOUT replacement, and every take arrives as a logged
## command, so a replay reads the same deck, gets the same three cards, and applies the same picks.
##
## The loop: survive a reckoning (a settlement or a Ledger pack is collected and the wave is
## cleared) -> the NEXT intermission opens a draft of three cards -> the cult MUST take one (the
## debt is the progression; there is no standing still) -> [member owned] grows, the deck shrinks.
## Each card carries its bill line, and the bills aggregate into what the settlement pre-warning
## itemizes (`+N from doctrines`), so the price of every policy is stated before it is charged.
class_name DoctrineSystem
extends RefCounted

## The draft opens with this many cards (from the deck head, skipping owned ids).
const DRAFT_SIZE := 3

## Own RNG salt: the impact of serving a doctrine never perturbs any other seeded stream
## (events, directives, rosters), and vice versa.
const DOCTRINE_SEED_SALT := 0x00D0C7

## Ids the run has adopted, in take order (order is display order; effects aggregate commutatively).
var owned: Array[String] = []
## Ids still face DOWN in the deck, in shuffled draw order.
var _deck: Array[String] = []
## Ids face-up in the open draft (empty when no draft is pending).
var current_draft: Array[String] = []
## True while a draft awaits a pick. The draft does NOT hold the wave: it is a reward moment, and a
## reward that gates the next wave would be a chore -- the player picks when they are ready.
var pending: bool = false
## Drafts opened this run (telemetry / HUD count of adoption opportunities).
var drafts_opened: int = 0


## Rewinds the book for a new run and reshuffles the deck deterministically from [param run_seed].
func reset(run_seed: int) -> void:
	owned.clear()
	current_draft.clear()
	pending = false
	drafts_opened = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed ^ DOCTRINE_SEED_SALT
	var ids: Array[String] = []
	for d: DoctrineData in DoctrineLibrary.load_doctrines():
		ids.append(d.id)
	# Fisher-Yates from the seeded RNG -- deterministic and unbiased.
	for i: int in range(ids.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	_deck = ids


## Opens a draft from the deck head, skipping ids already owned, and returns true when at least one
## card is available. The deck is NOT refilled: twelve doctrines is a long run's worth, and a book
## that has read every page is finished.
func open_draft() -> bool:
	current_draft.clear()
	pending = false
	for id: String in _deck:
		if owned.has(id):
			continue
		current_draft.append(id)
		if current_draft.size() >= DRAFT_SIZE:
			break
	if current_draft.is_empty():
		return false
	pending = true
	drafts_opened += 1
	return true


## Takes the draft card at [param index] (0-based). Returns the adopted id, or "" when the index is
## invalid or no draft is open. This is the one mutation the command log drives.
func take(index: int) -> String:
	if not pending or index < 0 or index >= current_draft.size():
		return ""
	var id: String = current_draft[index]
	current_draft.clear()
	pending = false
	owned.append(id)
	return id


## True when the book holds [param doctrine_id].
func has(doctrine_id: String) -> bool:
	return owned.has(doctrine_id)


## The DoctrineData for every owned id, in take order (ids that no longer resolve are skipped).
func get_owned_data() -> Array[DoctrineData]:
	var out: Array[DoctrineData] = []
	for id: String in owned:
		var d := DoctrineLibrary.get_doctrine(id)
		if d != null:
			out.append(d)
	return out


## The DoctrineData for the open draft, in card order (empty when no draft is pending).
func get_draft_data() -> Array[DoctrineData]:
	var out: Array[DoctrineData] = []
	for id: String in current_draft:
		var d := DoctrineLibrary.get_doctrine(id)
		if d != null:
			out.append(d)
	return out


## Every owned doctrine's effects, aggregated: additive keys sum, multiplier keys multiply,
## booleans OR. Neutral when nothing is owned, so every call site reads unconditionally.
func get_effects() -> Dictionary:
	var out: Dictionary = {
		"grid_capacity_add": 0,
		"keep_cost_mult": 1.0,
		"shed_jank_to_zero": false,
		"jam_duration_mult": 1.0,
		"kill_scrap_mult": 1.0,
		"kill_offering_mult": 1.0,
		"income_mult": 1.0,
		"build_cost_mult": 1.0,
		"sell_refund_add": 0.0,
		"tower_damage_mult": 1.0,
		"detection_range_add": 0.0,
		"corruption_accrual_mult": 1.0,
		"settlement_threshold_add": 0,
	}
	for d: DoctrineData in get_owned_data():
		for key: String in DoctrineLibrary.EFFECT_KEYS:
			match key:
				"grid_capacity_add", "settlement_threshold_add":
					out[key] = int(out[key]) + int(d.get_effects()[key])
				"shed_jank_to_zero":
					out[key] = bool(out[key]) or bool(d.get_effects()[key])
				_:
					out[key] = float(out[key]) * float(d.get_effects()[key])
	return out


## Every owned doctrine's bill, aggregated (all three keys sum). Zeroes when nothing is owned.
func get_bill() -> Dictionary:
	var out: Dictionary = {
		"settlement_debt_add": 0,
		"rite_cost_add": 0,
		"shed_jam_chance_add": 0.0,
	}
	for d: DoctrineData in get_owned_data():
		var bill: Dictionary = d.get_bill()
		out["settlement_debt_add"] = int(out["settlement_debt_add"]) + int(bill["settlement_debt_add"])
		out["rite_cost_add"] = int(out["rite_cost_add"]) + int(bill["rite_cost_add"])
		out["shed_jam_chance_add"] = float(out["shed_jam_chance_add"]) + float(bill["shed_jam_chance_add"])
	return out


## The one-line summary the TopBar tooltip opens with, e.g. `4 doctrines carry +21 settlement debt`.
func get_bill_summary() -> String:
	if owned.is_empty():
		return "No doctrines sworn."
	var bill: Dictionary = get_bill()
	var parts: Array[String] = []
	var debt: int = int(bill["settlement_debt_add"])
	if debt > 0:
		parts.append("+%d settlement debt" % debt)
	var rites: int = int(bill["rite_cost_add"])
	if rites > 0:
		parts.append("Rites +%d Corruption" % rites)
	var shed: float = float(bill["shed_jam_chance_add"])
	if shed > 0.0:
		parts.append("+%d%% shed jam chance" % int(round(shed * 100.0)))
	var bill_text: String = "no bill" if parts.is_empty() else " - ".join(parts)
	return "%d doctrine%s carry %s" % [owned.size(), "" if owned.size() == 1 else "s", bill_text]


## Serializes the book's state for save/telemetry-style consumers (replay rebuilds it from commands
## instead; this is for readouts and the run log).
func to_dict() -> Dictionary:
	return {
		"owned": owned.duplicate(),
		"pending": pending,
		"draft": current_draft.duplicate(),
		"drafts_opened": drafts_opened,
		"deck_remaining": _deck.size(),
	}
