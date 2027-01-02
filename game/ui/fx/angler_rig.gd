class_name AnglerRig
extends RefCounted
## The motion of the angler's first-person rig: the smoothed rod curve, the
## reel handle with inertia, the spool that turns backwards when the fish
## takes line, the cast pose. The fishing screen owns the state (rod points
## from RodSpring, phase, tension) and calls update() once per frame; Rig3D
## draws the rod, reel, hands and forearms from it. Visual only,
## deterministic (no randf).

const SMOOTH_STEPS := 4
const GUIDES: Array[float] = [0.3, 0.44, 0.57, 0.68, 0.78, 0.87, 0.94]
const CRANK_TAU := 0.15        ## s for the handle to reach a new speed (inertia)
const SPOOL_TURNS_PER_M := 6.0 ## spool radians per metre of line taken

## Set by the screen each frame.
var light := 0.6
var tension := 0.0             ## the load in the hands, over what the rod can lift
var bail_open := false
var cast_pose := 0.0           ## 0..1: the left hand leaves the handle for the cast
var charging := false          ## the cast is being drawn back
var flying := false            ## the lure is in the air

var crank := 0.0
var crank_speed := 0.0
var spool := 0.0
var time := 0.0
## The hands (2026-12-20, owner: "the hands and their movements should be
## more realistic"). All 0..1.
var index_hold := 0.0          ## the casting hand's index finger holds the line for the cast
var flick := 0.0               ## fading: the index finger has just let the line go
var squeeze := 0.0             ## how hard the casting hand grips the rod
var fidget := 0.0              ## an idle tap of the index finger on the rod
var _was_flying := false
## The arms under load (2027-01-01): where the pull has drawn the hands, in
## pixels of a 720 px high picture. A spring: they are yanked towards the fish
## and fight their way back.
var give := Vector2.ZERO
var _give_v := Vector2.ZERO

const GIVE_PX := 46.0          ## drawn forward by a pull at the line's limit
const GIVE_STIFF := 150.0
const GIVE_DAMP := 11.0
const HEAVE := Vector2(26.0, 30.0)   ## the hands come down to the hip as the rod is heaved up
const TREMOR_PX := 2.2         ## tired arms shake near the limit
## While nothing happens the angler taps the rod with a finger now and then.
const TAP_EVERY := 6.5
const TAP_S := 0.45

## The held wrist is never quite still: it follows the breath a little late
## and trembles faintly over it. Hz, then radians at the rod and pixels.
const BREATH_HZ := 0.25
const WRIST_HZ := 1.1
const BREATH_TILT := 0.0032
const WRIST_TILT := 0.0016
const WRIST_PX := 0.5

var _curve := PackedVector2Array()
var _s := PackedFloat32Array()


## crank_target: rad/s the reel handle should turn; line_out: m/s of line the
## fish takes (positive) which turns the spool backwards against the drag.
func update(dt: float, crank_target: float, line_out: float) -> void:
	time += dt
	crank_speed += (crank_target - crank_speed) * minf(dt / CRANK_TAU, 1.0)
	crank = fmod(crank + crank_speed * dt, TAU * 64.0)
	if line_out > 0.0:
		spool = fmod(spool - line_out * SPOOL_TURNS_PER_M * dt, TAU * 64.0)
	else:
		spool = fmod(spool + crank_speed * 0.5 * dt, TAU * 64.0)
	# The index finger picks up the line as the cast is drawn back and lets
	# it go, with a flick, as the lure flies.
	index_hold = move_toward(index_hold, 1.0 if charging else 0.0, dt * (7.0 if charging else 4.0))
	if flying and not _was_flying:
		flick = 1.0
	_was_flying = flying
	flick = maxf(0.0, flick - dt * 2.5)
	squeeze = move_toward(squeeze, grip_squeeze(tension), dt * 5.0)
	var calm := not charging and not flying and tension < 0.05 and absf(crank_speed) < 0.5 and cast_pose < 0.05
	fidget = move_toward(fidget, idle_tap(time) if calm else 0.0, dt * 10.0)


## The arms' spring for a frame. pull: the load in the hands (tension over the
## line's strength, with the fish's beats on it); way: to the fish on the
## picture; heave: 0..1, how far the rod is lifted.
func strain(dt: float, pull: float, way: Vector2, heave: float) -> void:
	var to := way * GIVE_PX * pow(clampf(pull, 0.0, 1.4), 0.7) + HEAVE * heave * clampf(pull * 3.0, 0.0, 1.0)
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 1.0 / 120.0)
		_give_v += ((to - give) * GIVE_STIFF - _give_v * GIVE_DAMP) * h
		give += _give_v * h
		left -= h


## The shake of arms held near their limit, pixels.
static func tremor(t: float, pull: float) -> Vector2:
	return Vector2(sin(t * 61.0), sin(t * 73.0 + 1.0)) * TREMOR_PX * smoothstep(0.45, 1.0, pull)


## How hard the casting hand grips at a tension (a share of the line's
## strength): a light hold on a slack line, a full grip near breaking.
static func grip_squeeze(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), 0.8)


## The idle tap: 0..1 for a short while every TAP_EVERY seconds.
static func idle_tap(t: float) -> float:
	var p := fmod(t, TAP_EVERY)
	return sin(PI * p / TAP_S) if p < TAP_S else 0.0


## The wrist's small motion at a time: x and y in screen pixels, z the
## rod's turn in radians. Laid over every other motion of the rig.
static func wrist_sway(t: float) -> Vector3:
	var breath := sin(TAU * BREATH_HZ * t - 0.6)
	var wrist := sin(TAU * WRIST_HZ * t)
	return Vector3(WRIST_PX * sin(TAU * WRIST_HZ * t + 0.8), WRIST_PX * 0.7 * wrist,
			BREATH_TILT * breath + WRIST_TILT * wrist)


## The left hand's way for the cast: from the handle's knob to the bail,
## which it flips open, then down to hold the rod's butt; back the same way
## once the lure lands, closing the bail as it passes.
static func knob_to_bail(cast_pose: float) -> float:
	return clampf(cast_pose * 2.0, 0.0, 1.0)


static func bail_to_butt(cast_pose: float) -> float:
	return clampf(cast_pose * 2.0 - 1.0, 0.0, 1.0)


## The bail is drawn open once the left hand has reached it.
static func bail_shown(cast_pose: float) -> bool:
	return cast_pose > 0.45


## Catmull-Rom through the spring points into _curve, with arc-length share in _s.
func _smooth(pts: PackedVector2Array) -> void:
	var n := pts.size()
	var count := (n - 1) * SMOOTH_STEPS + 1
	if _curve.size() != count:
		_curve.resize(count)
		_s.resize(count)
	var k := 0
	for i in n - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		for j in SMOOTH_STEPS:
			var t := float(j) / SMOOTH_STEPS
			var t2 := t * t
			var t3 := t2 * t
			_curve[k] = 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)
			k += 1
	_curve[k] = pts[n - 1]
	var total := 0.0
	_s[0] = 0.0
	for i in range(1, count):
		total += _curve[i].distance_to(_curve[i - 1])
		_s[i] = total
	for i in count:
		_s[i] = _s[i] / maxf(total, 0.001)


## For the 3D rig: smooth the spring points, then read points with at().
func prepare(pts: PackedVector2Array) -> void:
	_smooth(pts)


func at(t: float) -> Vector2:
	return _at(t)


## Point at share t (0 butt, 1 tip) of the smoothed blank's length.
func _at(t: float) -> Vector2:
	var count := _curve.size()
	for i in range(1, count):
		if _s[i] >= t:
			var span := maxf(_s[i] - _s[i - 1], 1e-6)
			return _curve[i - 1].lerp(_curve[i], (t - _s[i - 1]) / span)
	return _curve[count - 1]
