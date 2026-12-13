class_name GridSystem
extends RefCounted

## THE GRID -- the Scrap path's own collector.
##
## The Revelation path carries the Corruption meter and the Settlement cycle; a run that buys
## its power with Scrap (Rigged branches) used to carry no bill at all, so "spend Scrap on rigs,
## dodge Corruption" was strictly safe. The Grid closes that: every Rigged tower draws feed, the
## cult's substations carry capacity, and Draw above capacity accrues as OVERDRAW. At the line
## the block is OVERDRAWN (sealed and announced -- no spend can un-call it), the next eligible
## wave suffers LOAD SHEDDING (the rigs go unreliable), and then the account SETTLES: every rig's
## Jank drops back to its built-in set value and the overdraw clears. The bill is paid in
## downtime, never in lives, and the outage is the only thing that cools wear for free.
##
## Pure logic (`RefCounted`), state passed in, no scene tree and no TowerSystem back-reference,
## so it is headless-testable and can never form a preload cycle with `tower_system.gd`.
##
## The clock comes down two ways: a settlement clears it, and -- the player's own lever -- while
## the draw FITS capacity, unsealed overdraw decays each wave. Cool the rigs, sell a rig or add
## feed and the meter visibly retreats; stay over the line and it climbs. A settlement also buys
## `grid_shed_cooldown_waves` of quiet before the block can trip again, so a build that cannot
## catch up is still billed at a bounded rate instead of every other wave.

const _T = preload("res://scripts/towers/tower_instance.gd")
const _B = preload("res://scripts/towers/tower_balance_data.gd")

## Accrued overdraw since the last settlement (gains while over, decays while under).
var overdraw: int = 0
## True once accrued overdraw reached the line: the call is SEALED. The pack -- here, the shape
## of the outage -- is frozen at this moment and collected at the next eligible wave start.
var called: bool = false
## True during the wave that is collecting the call: the LOAD SHEDDING itself.
var shedding_active: bool = false
## Frozen at the call so every readout and the outage itself can never drift.
var called_overage: int = 0
## The wave of the last completed outage (settle). Gates when the next call may be sealed.
var last_shed_wave: int = -999
## Last measured draw / capacity, for the HUD, the panels and telemetry.
var last_draw: int = 0
var last_capacity: int = 0


## Fully idle: used by run reset and by the dormant case (no rigged towers at all).
func reset() -> void:
	overdraw = 0
	called = false
	shedding_active = false
	called_overage = 0
	last_shed_wave = -999
	last_draw = 0
	last_capacity = 0


## True when the run holds at least one Rigged tower. With none, the Grid is DORMANT -- no
## draw, no accrual, no signal -- so the early game (and any pure-Revealed build) is untouched.
func has_any_rigs(towers: Dictionary) -> bool:
	for t_var: Variant in towers.values():
		var t: TowerInstance = t_var as TowerInstance
		if t != null and t.is_rigged():
			return true
	return false


## Current feed draw: a flat connection cost per Rigged tower plus its own Jank (a hot rig
## pulls more). State-independent -- it is what is installed, not what is running tonight.
func draw_for(towers: Dictionary, balance: TowerBalanceData) -> int:
	var draw: int = 0
	for t_var: Variant in towers.values():
		var t: TowerInstance = t_var as TowerInstance
		if t == null or not t.is_rigged():
			continue
		draw += maxi(0, balance.grid_draw_per_rig)
		draw += int(ceilf(maxf(0.0, balance.grid_draw_per_jank_point) * float(t.jank)))
	return draw


## Installed capacity: the base feed plus every `substation_effigy` the run holds (the tower's
## own `grid_capacity` behavior params add on top, so an upgrade node can route more current).
## Deliberately independent of a substation's jam/misfire state: capacity is infrastructure,
## and the Grid's answer is "add feed or cool the rigs", not "keep one building un-jammed".
## [param capacity_bonus] is the run's doctrinal feed (HEAVY FEED): a policy raises the installed
## feed exactly the way built infrastructure does.
func capacity_for(towers: Dictionary, balance: TowerBalanceData, capacity_bonus: int = 0) -> int:
	var capacity: int = maxi(0, balance.grid_base_capacity) + maxi(0, capacity_bonus)
	for t_var: Variant in towers.values():
		var t: TowerInstance = t_var as TowerInstance
		if t == null or t.get_type_id() != "substation_effigy":
			continue
		var bonus: int = int(balance.grid_substation_capacity) + int(t.get_behavior_param_sum("grid_capacity"))
		capacity += maxi(0, bonus)
	return capacity


## Measures the wave just ended and moves the account:
## - a wave that WAS the LOAD SHEDDING settles the grid (Jank -> baseline, account clears, and
##   the cooldown clock starts);
## - otherwise, draw above capacity accrues overdraw, draw that FITS lets unsealed overdraw
##   decay, and reaching the line -- once the cooldown has expired -- seals the call.
## Returns a summary dictionary for the caller's signals and telemetry.
func evaluate_wave_end(
	towers: Dictionary,
	balance: TowerBalanceData,
	wave: int,
	capacity_bonus: int = 0,
	settle_to_zero: bool = false
) -> Dictionary:
	var res: Dictionary = {
		"draw": 0,
		"capacity": 0,
		"overage": 0,
		"settled": false,
		"called_now": false,
		"decayed": 0,
		"cooldown_held": false,
	}
	# Dormant (no rigged towers at all): the Grid forgets everything, including a stale call.
	if not has_any_rigs(towers):
		reset()
		return res
	if shedding_active:
		_settle(towers, balance, wave, settle_to_zero)
		res["settled"] = true
		res["draw"] = last_draw
		res["capacity"] = last_capacity
		return res
	if not balance.grid_enabled:
		last_draw = draw_for(towers, balance)
		last_capacity = capacity_for(towers, balance, capacity_bonus)
		res["draw"] = last_draw
		res["capacity"] = last_capacity
		return res
	var draw: int = draw_for(towers, balance)
	var capacity: int = capacity_for(towers, balance, capacity_bonus)
	last_draw = draw
	last_capacity = capacity
	var overage: int = maxi(0, draw - capacity)
	if overage > 0:
		overdraw += overage
	elif overdraw > 0:
		# The missing lever: back under the line, the unsealed clock comes DOWN. A SEALED call
		# is unaffected -- once called, only the outage clears it.
		var decay: float = clampf(balance.grid_overdraw_decay_per_wave, 0.0, 1.0)
		if decay > 0.0:
			var before: int = overdraw
			overdraw = int(floor(float(overdraw) * (1.0 - decay)))
			res["decayed"] = before - overdraw
	res["draw"] = draw
	res["capacity"] = capacity
	res["overage"] = overage
	if not called:
		var cooldown: int = maxi(0, balance.grid_shed_cooldown_waves)
		var cooldown_ok: bool = cooldown <= 0 or last_shed_wave < 0 or wave >= last_shed_wave + cooldown
		if overdraw >= maxi(1, balance.grid_overdraw_threshold) and cooldown_ok:
			called = true
			called_overage = overdraw
			res["called_now"] = true
		else:
			res["cooldown_held"] = overdraw >= maxi(1, balance.grid_overdraw_threshold)
	return res


## The wave that follows a sealed call collects it: the rigs run unreliable for that wave.
func begin_collection() -> bool:
	if not called or shedding_active:
		return false
	shedding_active = true
	return true


## The frozen promise: overdraw at the moment of the call (drives the HUD readout).
func get_pending_overage() -> int:
	return called_overage


## Accrued-overdraw line this run is playing against.
func get_threshold(balance: TowerBalanceData) -> int:
	return maxi(1, balance.grid_overdraw_threshold)


## Compact state for the HUD / panels: they must never re-derive the cycle themselves.
func describe_state(balance: TowerBalanceData) -> Dictionary:
	return {
		"draw": last_draw,
		"capacity": last_capacity,
		"overdraw": overdraw,
		"threshold": get_threshold(balance),
		"called": called,
		"overage": called_overage,
		"shedding": shedding_active,
	}


## The settlement: every rig's Jank drops to its built-in set value and the account clears.
## The outage cools the WEAR, never the design -- a T4's `jank_set` is where the rig lands.
## FUSED OUT overrides the landing to 0: a doctrinal outage is thorough.
func _settle(
	towers: Dictionary, balance: TowerBalanceData, wave: int, jank_to_zero: bool = false
) -> void:
	for t_var: Variant in towers.values():
		var t: TowerInstance = t_var as TowerInstance
		if t == null or not t.is_rigged():
			continue
		var target: int = 0 if jank_to_zero else t.jank_baseline
		t.jank = clampi(target, balance.jank_min, balance.jank_cap)
	shedding_active = false
	called = false
	overdraw = 0
	called_overage = 0
	last_shed_wave = wave
