## RevealField
##
## Which ground the player has MAPPED. Unmapped ground is not drawn as scenery: it is the unmapped
## tile, and the frontier of this field is the edge the road's growth pushes outward — the reason a
## district transition has a place to happen rather than a hard cut (`ROADMAP.md` §16).
##
## **Derived, monotone, and view-only.** Revealed ground is a function of the road (committed lanes,
## the current preview, and the Sanctum footprint), so it needs no stored state to be reproducible in
## a replay — and it is deliberately NOT part of the simulation: it never touches `SimClock`, never
## enters the command log, and never feeds a gameplay decision. That is what keeps it free.
##
## **Monotone** is the load-bearing property: `refresh()` only ever ADDS hexes. Once the player has
## seen a stretch of ground it stays on the map even if a previewed route is abandoned, a fork is
## chosen instead, or the chunk under it is unloaded and rebuilt. A reveal that could shrink would
## flicker as the camera moved, which is exactly the "appears out of nowhere" failure this exists to
## prevent.
class_name RevealField
extends RefCounted

const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _MapBalanceData = preload("res://scripts/world/map_balance_data.gd")

var balance: MapBalanceData

## Vector2i -> true for every mapped hex.
var _revealed: Dictionary = {}
## Hexes mapped since the last [method take_added], so a view can rebuild only the chunks the mapped
## edge moved INTO rather than the whole board. A view that never drains loses the shortcut, not
## correctness: the set itself is still the truth.
var _added: Array[Vector2i] = []
## Bumped whenever membership GROWS. Views compare it instead of diffing the set, so a chunk rebuild
## only happens when the mapped edge actually moved.
var _revision: int = 0
var _min_q: int = 0
var _max_q: int = 0
var _min_r: int = 0
var _max_r: int = 0
var _has_bounds: bool = false


func _init(p_balance: MapBalanceData = null) -> void:
	balance = p_balance if p_balance != null else _MapBalanceData.load_default()


## Maps the ground around [param committed] (committed lane hexes), [param ghost] (the current preview)
## and [param base_hexes] (the Sanctum footprint). Returns how many hexes are newly mapped.
##
## The preview gets its own, smaller radius: the survey is a look at what the road would open, and it
## should not hand the player the whole district two waves early.
func refresh(committed: Array, ghost: Array = [], base_hexes: Array = []) -> int:
	var before: int = _revealed.size()
	var full: int = maxi(0, balance.reveal_radius)
	var preview: int = maxi(0, balance.preview_reveal_radius)
	_reveal_around(committed, full)
	_reveal_around(base_hexes, full)
	_reveal_around(ghost, preview)
	var added: int = _revealed.size() - before
	if added > 0:
		_revision += 1
	return added


## True when [param hex] has been mapped.
func is_revealed(hex: Vector2i) -> bool:
	return _revealed.has(hex)


## The revision counter (see [member _revision]). Starts at 0 and only ever increases.
func revision() -> int:
	return _revision


func revealed_count() -> int:
	return _revealed.size()


## Every mapped hex, as a snapshot list. For reporting only — telemetry's district composition and the
## diagnostics heartbeat — never for gameplay decisions, which ask [method is_revealed] per hex.
func revealed_hexes() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_revealed.keys())
	return out


## Bounds of the mapped ground as `{ "min_q", "max_q", "min_r", "max_r" }`, or `{}` when nothing is
## mapped yet. Hex axial bounds, not world units.
func bounds() -> Dictionary:
	if not _has_bounds:
		return {}
	return {
		"min_q": _min_q,
		"max_q": _max_q,
		"min_r": _min_r,
		"max_r": _max_r,
	}


## [method bounds] expanded by [member MapBalanceData.reveal_bound_slack]: what the camera may pan to.
## The mapped edge is a soft edge, not a wall, so the player can always look a little way into the
## ground that has not been reached yet.
func bounds_with_slack() -> Dictionary:
	if not _has_bounds:
		return {}
	var slack: int = maxi(0, balance.reveal_bound_slack)
	return {
		"min_q": _min_q - slack,
		"max_q": _max_q + slack,
		"min_r": _min_r - slack,
		"max_r": _max_r + slack,
	}


## Forgets everything (a new run).
func clear() -> void:
	_revealed.clear()
	_added.clear()
	_has_bounds = false
	_min_q = 0
	_max_q = 0
	_min_r = 0
	_max_r = 0
	_revision += 1


## Drains the hexes mapped since the last call. See [member _added].
func take_added() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_added)
	_added.clear()
	return out


func _reveal_around(hexes: Array, radius: int) -> void:
	for h: Variant in hexes:
		var center: Vector2i = h as Vector2i
		for r_hex: Vector2i in _HexGrid.hex_disk(center, radius):
			if _revealed.has(r_hex):
				continue
			_revealed[r_hex] = true
			_added.append(r_hex)
			_grow_bounds(r_hex)


func _grow_bounds(hex: Vector2i) -> void:
	if not _has_bounds:
		_min_q = hex.x
		_max_q = hex.x
		_min_r = hex.y
		_max_r = hex.y
		_has_bounds = true
		return
	_min_q = mini(_min_q, hex.x)
	_max_q = maxi(_max_q, hex.x)
	_min_r = mini(_min_r, hex.y)
	_max_r = maxi(_max_r, hex.y)
