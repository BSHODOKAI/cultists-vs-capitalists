## ObjectiveInstance
##
## Pure-logic (RefCounted) runtime state for one placed Objective site.
class_name ObjectiveInstance
extends RefCounted

enum State {
	UNCLAIMED = 0,
	CLAIMED = 1,
	CAPTURED = 2,
}

const STATE_NAMES: Dictionary = {
	State.UNCLAIMED: "UNCLAIMED",
	State.CLAIMED: "CLAIMED",
	State.CAPTURED: "CAPTURED",
}

var data: ObjectiveData
var hex: Vector2i = Vector2i.ZERO
var state: int = State.UNCLAIMED
## Consecutive waves an enemy has been within capture radius while unclaimed.
var capture_progress: int = 0
var placed_wave: int = 0
var last_state_change_wave: int = 0
static var state_epoch: int = 1

## Presentation identity of THIS site, stamped once at placement from the landmark record for its
## (kind, district) pair. Empty when the district has no record authored, in which case every
## getter below falls back to the generic [ObjectiveData] text.
##
## Stamped rather than looked up on every read: what a site IS gets decided when it settles, so a
## later data edit can never retroactively rename a place the player has already been told about.
var landmark_id: String = ""
var presentation_name: String = ""
var presentation_description: String = ""
var seizure_message: String = ""


func _init(p_data: ObjectiveData = null, p_hex: Vector2i = Vector2i.ZERO, p_wave: int = 0) -> void:
	data = p_data
	hex = p_hex
	placed_wave = p_wave
	state_epoch += 1


func get_id() -> String:
	return data.id if data != null else ""


## Stamps the district's own identity onto this site. Called once, at placement.
func apply_landmark(rec: ObjectiveLandmarkData) -> void:
	if rec == null:
		return
	landmark_id = rec.landmark_id
	presentation_name = rec.display_name
	presentation_description = rec.description
	seizure_message = rec.seizure_message


## The place's name: the district's landmark name when one was stamped, else the mechanic's name.
func get_display_name() -> String:
	if not presentation_name.is_empty():
		return presentation_name
	return data.display_name if data != null else ""


## The place's flavour line, falling back to the mechanic's description.
func get_description() -> String:
	if not presentation_description.is_empty():
		return presentation_description
	return data.description if data != null else ""


## The line the seizure banner speaks. Falls back to the mechanic's own wording, then to a plain
## statement of what a captured site means, so the banner is never silent about a lost site.
func get_seizure_message() -> String:
	if not seizure_message.is_empty():
		return seizure_message
	if data != null and not data.capture_banner_text.is_empty():
		return data.capture_banner_text
	return "CORPORATE SEIZURE: hostile ground runs through this hex!"


func get_state_name() -> String:
	return String(STATE_NAMES.get(state, "UNKNOWN"))


func is_claimed() -> bool:
	return state == State.CLAIMED


func is_captured() -> bool:
	return state == State.CAPTURED


## Sets the state, resetting capture progress on any change. Returns true when the
## state actually changed.
func set_state(new_state: int, wave: int = 0) -> bool:
	if new_state == state:
		return false
	state = new_state
	capture_progress = 0
	last_state_change_wave = wave
	state_epoch += 1
	return true


func to_dict() -> Dictionary:
	return {
		"id": get_id(),
		"display_name": get_display_name(),
		"landmark_id": landmark_id,
		"hex": hex,
		"state": state,
		"state_name": get_state_name(),
		"capture_progress": capture_progress,
		"placed_wave": placed_wave,
	}