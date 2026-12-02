## TowerIdleAnimation
##
## What the AUTHORED (image-to-3D) cult towers and their summoned blockers DO while nothing is
## happening: the idle vocabulary, as pure data plus pure functions.
##
## WHY THERE IS NO SKELETON IN THIS. A generated tower GLB is one baked mesh (the pipeline joins
## everything into a single `ArrayMesh` so a tower is one draw call), so there are no limbs to pose and
## no `AnimationPlayer` to play -- see [code]AuthoredTowerModels.bake_parts[/code]. The things a view
## can move are therefore OBJECTS: the base emplacement, each mounted upgrade module, each summoned
## blocker token. This module says how each of those breathes; [TowerView] applies it.
##
## A MODULE HINGES AT ITS OWN BRACKET. The module mesh is baked in the TOWER's local space (the anchor
## is applied when the mesh is built, not on the node), so rotating the mesh node directly would swing
## it around the hex centre on a half-metre arm. [TowerView] mounts every module under a pivot placed
## at the module's own `at`, so `rotation` here means "about the bracket" -- which is the only reading
## that makes a hanging bell a pendulum instead of a shop sign.
##
## LEGIBILITY BUDGET. The default camera is orthographic size 18 over 648 px, i.e. ~36 px per hex
## unit, so a tower is ~36 px tall and a blocker ~20 px. Worked through, that means:
##   * a 1 deg rotation of a 0.5 u arm is 0.3 px -- a sway this size is a close-up read, felt at the
##     default zoom as "not perfectly still" rather than seen as movement;
##   * 8 deg on a 1 u element is ~4 px -- the amplitudes that carry a tower at the default zoom are
##     the ones with a LONG arm (the choir's horn, the congregation's banner poles, the strike siren);
##   * a 0.015 u bob is 0.5 px, and is what makes a blocker look alive when the player leans in.
## So the amplitudes below are deliberately split: small on bodies, larger on long-lever parts, and
## nothing anywhere near large enough to look like a malfunction.
##
## EVERY TERM IS A SINE, so t = 0 is exactly the identity pose and nothing carries a constant offset
## into the tower's placement. Variety comes from per-axis PERIODS (two axes at 5.9 s and 3.6 s trace
## a slow ellipse instead of a stiff lean) and from the per-tower PHASE OFFSET below, never from a
## phase shift inside a single axis. Guarded by `tests/test_tower_idle_animation.gd`.
##
## This is VIEW-ONLY state driven by wall clock: the simulation never reads it, so determinism,
## `command_log` replays and `DirectorSimulator` runs are untouched.
class_name TowerIdleAnimation
extends RefCounted

const _UpgradeNode = preload("res://scripts/towers/upgrade_node.gd")

## Period used by any axis that does not set its own.
const DEFAULT_PERIOD: float = 4.5

# --- Amplitude caps. Guarded by tests/test_tower_idle_animation.gd, so a future tuning pass cannot
# --- quietly turn an idle loop into a shaking tower.
## Base emplacement: a whole hex-boundary object, so the tightest budget of the three.
const MAX_BASE_TILT_DEG: float = 3.0
## A mounted module, hinged at its own bracket -- allowed to swing properly (the bells, the siren).
const MAX_MODULE_TILT_DEG: float = 9.0
## A blocker mob: a 0.55 u figure on the path (~20 px at the default camera, ~50 px at the closest
## zoom the player has). It must never look like it is dancing -- but the cap is the SUM of its two
## terms, because the slow sway and the engaged lurch use different periods and can peak together.
const MAX_BLOCKER_TILT_DEG: float = 8.0
## Translation anywhere (metres = hex units).
const MAX_OFFSET: float = 0.04
## Fractional scale deviation anywhere ("breath").
const MAX_BREATH: float = 0.06
## Half-span of the nail gun's idle sweep across its front.
const MAX_SCAN_DEG: float = 45.0

## Distinct phase buckets a hex can map to. Prime, so the phase of a tower is spread as evenly as the
## hash allows and neighbouring hexes cannot land on the same one by arithmetic accident.
const PHASE_BUCKETS: int = 977

## A part's motion is one or more SINE axes:
##   [code]"period"[/code]  default period for every axis in the spec, seconds
##   [code]pitch / yaw / roll[/code]  rotation amplitudes, DEGREES, about the part's own pivot
##   [code]bob[/code]      vertical translation amplitude, hex units
##   [code]breath[/code]   fractional uniform scale deviation (0.03 = +/-3%)
## Each axis value is either a float (amplitude at the default period) or
## [code]{"amp": float, "period": float}[/code] to give one axis its own rate.
## An axis that is absent simply does not move.
const IDLE: Dictionary = {
	"hexed_nail_gun": {
		## A salvaged AA emplacement, engine running, watching the road. The base settle is a
		## close-up read; the SWEEP is what carries this tower at any zoom.
		"base": {
			"period": 4.6,
			"pitch": {"amp": 0.5, "period": 6.1},
			"roll": {"amp": 0.7, "period": 4.6},
			"bob": {"amp": 0.006, "period": 5.3},
		},
		## With no target for `delay` seconds the emplacement drifts slowly across its own front and
		## hands straight back to the aim servo the moment something is worth shooting at. Fed to the
		## servo as an additive offset (see [TowerView._step_scan]), so it can never fight the aim.
		"scan": {"delay": 2.5, "span_deg": 35.0, "period": 26.0, "ramp_in": 2.5, "ramp_out": 1.2},
		"modules": {
			## The ammo train ticking over: fast and tiny reads as MACHINERY, not as breathing.
			"rapid_cycling": {"period": 0.62, "pitch": 0.9, "bob": {"amp": 0.004, "period": 0.31}},
			## Charms and nails hung off the barrel, swinging on their strings.
			"whispering_nails": {"period": 3.1, "roll": 1.6},
			"nails_that_remember": {"period": 5.4, "pitch": 1.2},
			## The drone shifting its weight on the frame.
			"drone_feeder": {"period": 1.5, "pitch": 2.0},
			"pneumatic_belt_rig": {"period": 0.75, "pitch": 1.6, "bob": {"amp": 0.006, "period": 0.38}},
			## Rite nodes: the ledger charm weighing and settling, never quite balanced.
			"nail_of_accounting": {"period": 3.6, "roll": 1.5},
			"the_audit_comes_due": {"period": 2.8, "pitch": 1.4},
		},
	},
	"chanting_choir": {
		## The horn mast sways on its foot and carries the ring of choristers with it; two axes at
		## different periods make the horn tip trace a slow ellipse rather than lean on one line.
		"base": {
			"period": 6.5,
			"pitch": {"amp": 0.9, "period": 6.5},
			"roll": {"amp": 1.6, "period": 8.2},
			"bob": {"amp": 0.005, "period": 6.5},
		},
		"modules": {
			## Two more choristers, breathing as a pair.
			"deeper_harmony": {"period": 4.4, "breath": 0.03},
			## The bells. A hanging bell IS a pendulum, so this is the one place a big swing is the
			## honest reading -- and the module is hinged at its own bracket to make it one.
			"dissonant_hymn": {"period": 3.2, "pitch": 7.0},
			"the_unspoken_verse": {"period": 4.1, "pitch": 8.0},
			## The amplifiers crackling: fast and tiny, an electrical shiver rather than a sway.
			"bullhorn_array": {"period": 0.14, "pitch": 0.4},
			"jammer_choir": {"period": 0.11, "pitch": 0.45, "roll": {"amp": 0.35, "period": 0.17}},
			## Rite nodes: the plate and the ledger tipping, as if being fed.
			"the_song_is_billed": {"period": 3.4, "roll": 1.8},
			"unspoken_receipts": {"period": 4.0, "roll": 1.8},
		},
	},
	"the_congregation": {
		## A crowd that cannot stand still. The base IS the gathering (preacher, kneeling ring,
		## banner poles), so this sway is what moves the banners: the poles' long lever is the
		## biggest arc on the tower even though the rotation is the smallest in the table.
		"base": {
			"period": 3.6,
			"roll": 1.4,
			"pitch": {"amp": 0.7, "period": 5.9},
			"bob": {"amp": 0.006, "period": 3.6},
		},
		"modules": {
			## Spare robes hung on the muster rack: cloth, so it lags and swings wider than the crowd.
			"bigger_flock": {"period": 2.4, "roll": 3.0},
			## The reliquary, cradled: it lifts and settles rather than swinging.
			"devoted": {"period": 4.8, "breath": 0.025, "bob": {"amp": 0.008, "period": 4.8}},
			## The chained bier stirring, as if breathing out the next wraith.
			"martyrs_chorus": {"period": 5.6, "pitch": 1.5, "bob": {"amp": 0.010, "period": 5.6}},
			## The picket line shifting from foot to foot: a fast small yaw plus a quicker bob, which
			## is what makes a line of standing figures read as restless instead of as statues.
			"picket_line": {"period": 1.1, "yaw": 1.8, "bob": {"amp": 0.012, "period": 0.55}},
			## The strike siren turning on its post -- the loudest read in the table, and the one that
			## says the branch out loud.
			"union_strike": {"period": 9.0, "yaw": 8.0},
			## The beam scale dipping and levelling.
			"paid_in_flesh": {"period": 2.0, "roll": 2.5},
			"audit_of_the_flock": {"period": 2.6, "roll": 2.0, "bob": {"amp": 0.006, "period": 1.3}},
		},
		## The summoned mobs. Standing is a slow breath and a sway; ENGAGED adds a lurch on top, since
		## a blocker that is body-checking an enemy should look like it is doing something.
		##
		## The mob is the SMALLEST thing animated here, so it needs the LARGEST amplitudes to register at
		## all: 2.6 deg of sway and 4.5% of breath is ~1.4 px and ~2.4 px at the closest zoom the camera
		## has (size 7), where a tower's own 1 deg tilts would be invisible on a figure this size.
		## Measured on `graphics_generation/idle/captures/idle_v1_mobs_phases_close.png`.
		##
		## `bob` stays deliberately SMALL and the breath carries the vertical read: scale grows upward
		## from the feet, where a symmetric bob would push the mob's feet through the tarmac.
		"blockers": {
			"standing": {"period": 4.6, "pitch": 2.6, "bob": 0.012, "breath": 0.045},
			"engaged": {"period": 0.9, "pitch": 4.0, "bob": 0.014},
		},
	},
}

## Branch weighting for the mobs: the same motion, worn differently. A Revealed zealot is light on
## its feet; a Rite offering has already given up; a Rigged picket is carrying a shield.
const BLOCKER_BRANCH_WEIGHT: Dictionary = {
	_UpgradeNode.Branch.SHARED: 1.0,
	_UpgradeNode.Branch.REVEALED: 1.25,
	_UpgradeNode.Branch.RIGGED: 0.85,
	_UpgradeNode.Branch.RITE: 0.70,
}


# --- queries -----------------------------------------------------------------

## Every tower id with an idle entry.
static func animated_ids() -> Array:
	return IDLE.keys()


## True when this tower has any idle motion at all. A tower with no entry is simply still, which is
## also what the procedural placeholders are.
static func is_animated(tower_id: String) -> bool:
	return IDLE.has(tower_id)


## The upgrade node ids this tower animates. A node named here that the tower does not actually ship
## is dead config -- `tests/test_tower_idle_animation.gd` cross-checks it against the model registry.
static func animated_module_ids(tower_id: String) -> Array:
	return (module_specs(tower_id) as Dictionary).keys()


static func base_spec(tower_id: String) -> Dictionary:
	return (entry(tower_id).get("base", {}) as Dictionary)


static func module_specs(tower_id: String) -> Dictionary:
	return (entry(tower_id).get("modules", {}) as Dictionary)


static func module_spec(tower_id: String, node_id: String) -> Dictionary:
	return (module_specs(tower_id).get(node_id, {}) as Dictionary)


static func blocker_specs(tower_id: String) -> Dictionary:
	return (entry(tower_id).get("blockers", {}) as Dictionary)


## The idle muzzle sweep: {} when the tower has none. Keys: delay, span_deg, period, ramp_in,
## ramp_out.
static func scan_spec(tower_id: String) -> Dictionary:
	return (entry(tower_id).get("scan", {}) as Dictionary)


static func has_scan(tower_id: String) -> bool:
	return not scan_spec(tower_id).is_empty()


static func entry(tower_id: String) -> Dictionary:
	return IDLE.get(tower_id, {}) as Dictionary


## A stable phase offset for a tower, from its hex. Towers that never move relative to each other
## must not move in unison: a skyline that sways as one body reads as a rendering glitch, not as
## life. Derived from the coordinate, so a tower keeps its phase for the whole run.
##
## `hash()` rather than a hand-rolled multiply-and-xor: measured over a 13x13 patch of hexes, the
## usual `(q*73856093) ^ (r*19349663)` collapses to 84 distinct phases where this gives 159, and over a
## 79x79 patch it fills 976 of the 977 buckets. Nearest neighbours never collide in either case, but a
## small patch is exactly where a board is crowded.
static func phase_for_hex(hex: Vector2i) -> float:
	var h: int = absi(hash(hex))
	return float(h % PHASE_BUCKETS) / float(PHASE_BUCKETS) * TAU


# --- evaluation --------------------------------------------------------------

## The pose delta for one spec at time [param t] (seconds), offset by [param phase] (radians).
## Returns { rotation: Vector3 (radians), offset: Vector3, scale: Vector3 }. An empty spec is the
## identity, so a caller never has to special-case a part with no motion.
static func eval(spec: Dictionary, t: float, phase: float) -> Dictionary:
	if spec.is_empty():
		return identity()
	var rot := Vector3(
		deg_to_rad(_wave(spec, "pitch", t, phase)),
		deg_to_rad(_wave(spec, "yaw", t, phase)),
		deg_to_rad(_wave(spec, "roll", t, phase)))
	var offset := Vector3(0.0, _wave(spec, "bob", t, phase), 0.0)
	return {"rotation": rot, "offset": offset, "scale": Vector3.ONE * (1.0 + _wave(spec, "breath", t, phase))}


static func identity() -> Dictionary:
	return {"rotation": Vector3.ZERO, "offset": Vector3.ZERO, "scale": Vector3.ONE}


## The base emplacement's pose at [param t].
static func base_transform(tower_id: String, t: float, phase: float) -> Dictionary:
	return eval(base_spec(tower_id), t, phase)


## One mounted module's pose at [param t].
static func module_transform(tower_id: String, node_id: String, t: float, phase: float) -> Dictionary:
	return eval(module_spec(tower_id, node_id), t, phase)


## A summoned blocker's pose: the standing breath and sway, weighted by branch, plus a lurch while it
## is actually engaged. [param index] is not used here -- the CALLER offsets `phase` per token, so a
## ring of blockers does not sway as one body.
static func blocker_transform(
	tower_id: String, branch: int, engaged: bool, t: float, phase: float
) -> Dictionary:
	var specs: Dictionary = blocker_specs(tower_id)
	if specs.is_empty():
		return identity()
	var out: Dictionary = weight(eval(specs.get("standing", {}) as Dictionary, t, phase), blocker_weight(branch))
	if engaged:
		out = add(out, eval(specs.get("engaged", {}) as Dictionary, t, phase))
	return out


static func blocker_weight(branch: int) -> float:
	return float(BLOCKER_BRANCH_WEIGHT.get(branch, 1.0))


## The idle sweep's yaw offset, radians, at [param t] seconds since it engaged, ramped by
## [param envelope] (0 = fully suppressed, 1 = full span). Always 0 for a tower with no scan.
static func scan_yaw(tower_id: String, t: float, envelope: float) -> float:
	var spec: Dictionary = scan_spec(tower_id)
	if spec.is_empty() or envelope <= 0.0:
		return 0.0
	var period: float = maxf(0.5, float(spec.get("period", 26.0)))
	return deg_to_rad(float(spec.get("span_deg", 0.0))) * clampf(envelope, 0.0, 1.0) * sin(TAU * t / period)


## Combines two poses. Scale composes additively around 1.0, which is what "breath" means.
static func add(a: Dictionary, b: Dictionary) -> Dictionary:
	return {
		"rotation": (a["rotation"] as Vector3) + (b["rotation"] as Vector3),
		"offset": (a["offset"] as Vector3) + (b["offset"] as Vector3),
		"scale": (a["scale"] as Vector3) + (b["scale"] as Vector3) - Vector3.ONE,
	}


## Scales a pose's motion (not its rest pose) by [param w].
static func weight(x: Dictionary, w: float) -> Dictionary:
	if is_equal_approx(w, 1.0):
		return x
	var breath: float = ((x["scale"] as Vector3).x - 1.0) * w
	return {
		"rotation": (x["rotation"] as Vector3) * w,
		"offset": (x["offset"] as Vector3) * w,
		"scale": Vector3.ONE * (1.0 + breath),
	}


## Largest motion on ONE axis over a single cycle of that axis's own period: DEGREES for pitch/yaw/
## roll, hex units for bob, fractional scale for breath. Sampling across the axis's own period (rather
## than a fixed window) is what stops a 0.11 s buzz from aliasing into a false zero.
##
## Measuring the evaluated motion rather than reading the amplitude key back is the point: a mistyped
## `{"amplitude": 5}` yields no motion at all, which only the real profile can reveal.
static func peak(spec: Dictionary, axis: String, samples: int = 64) -> float:
	if not spec.has(axis):
		return 0.0
	var v: Variant = spec[axis]
	var period: float = float(spec.get("period", DEFAULT_PERIOD))
	if v is Dictionary:
		period = float((v as Dictionary).get("period", period))
	period = maxf(0.05, period)
	var hi: float = 0.0
	for i: int in range(samples):
		var x: Dictionary = eval(spec, float(i) / float(samples) * period, 0.0)
		var value: float = 0.0
		match axis:
			"pitch":
				value = rad_to_deg((x["rotation"] as Vector3).x)
			"yaw":
				value = rad_to_deg((x["rotation"] as Vector3).y)
			"roll":
				value = rad_to_deg((x["rotation"] as Vector3).z)
			"bob":
				value = (x["offset"] as Vector3).y
			"breath":
				value = (x["scale"] as Vector3).x - 1.0
		hi = maxf(hi, absf(value))
	return hi


## The axes a spec can drive.
static func axes() -> Array:
	return ["pitch", "yaw", "roll", "bob", "breath"]


## The period a single axis runs at, given the spec's default.
static func axis_period(spec: Dictionary, axis: String) -> float:
	var period: float = float(spec.get("period", DEFAULT_PERIOD))
	var v: Variant = spec.get(axis, null)
	if v is Dictionary:
		period = float((v as Dictionary).get("period", period))
	return maxf(0.05, period)


## True when every axis in the spec runs at the same rate, so the whole pose repeats exactly.
static func is_single_period(spec: Dictionary) -> bool:
	var p: float = float(spec.get("period", DEFAULT_PERIOD))
	for axis: String in axes():
		if spec.has(axis) and not is_equal_approx(axis_period(spec, axis), p):
			return false
	return true


# --- internals ---------------------------------------------------------------

static func _wave(spec: Dictionary, key: String, t: float, phase: float) -> float:
	var v: Variant = spec.get(key, null)
	if v == null:
		return 0.0
	var amp: float = 0.0
	var period: float = float(spec.get("period", DEFAULT_PERIOD))
	if v is Dictionary:
		var d: Dictionary = v as Dictionary
		amp = float(d.get("amp", 0.0))
		if d.has("period"):
			period = float(d["period"])
	elif v is float or v is int:
		amp = float(v)
	if is_zero_approx(amp):
		return 0.0
	return amp * sin(TAU * t / maxf(0.05, period) + phase)
