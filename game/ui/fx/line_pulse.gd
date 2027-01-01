class_name LinePulse
extends RefCounted
## What the hands feel of a fish on the line (2027-01-01, owner: "the rod's
## movement and the strain must be felt"). FightSim's tension is the mean pull;
## on it lie the beats of the fish's tail, slow and heavy from a big fish and
## quick from a small one, the yank at the start of a run and the knocks of a
## shaken head. The rod, the line, the arms and the phone's buzz take the load
## from here. Visual only: the tension bar and the line's limit stay with the sim.

const HZ_SMALL := 5.5        ## tail beats a second of a 15 cm fish
const HZ_LARGE := 2.0        ## and of one of 85 cm
const PACE := {"run": 1.0, "rest": 0.45, "thrash": 1.3}
const DEPTH := {"run": 0.20, "rest": 0.07, "thrash": 0.38}   ## share of the mean pull
const YANK := 0.4
const YANK_S := 0.45

var load := 1.0            ## of the mean pull, 1 = the pull as the sim has it
var beat := 0.0            ## 0..1, how hard the last frame's tail beat was, 0 between beats
var _hz: float
var _phase := 0.0
var _depth := 0.0
var _yank := 0.0
var _last := ""
var _t := 0.0


func _init(length_m: float) -> void:
	_hz = lerpf(HZ_SMALL, HZ_LARGE, clampf((length_m - 0.15) / 0.7, 0.0, 1.0))


## state: run, rest or thrash; shake_hz: above 0 while it shakes its head.
func step(dt: float, state: String, shake_hz := 0.0) -> void:
	_t += dt
	if state != _last:
		if state == "run":
			_yank = 1.0
		_last = state
	_yank = maxf(_yank - dt / YANK_S, 0.0)
	var depth: float = DEPTH.get(state, 0.0)
	var hz: float = _hz * float(PACE.get(state, 0.0))
	if shake_hz > 0.0:
		depth = 0.5
		hz = shake_hz
	# No two beats are alike.
	depth *= 0.75 + 0.45 * sin(_t * 1.9) * sin(_t * 3.1 + 1.0)
	_depth = lerpf(_depth, depth, minf(dt * 9.0, 1.0))
	var was := _phase
	_phase = fmod(_phase + hz * dt, 1.0)
	beat = _depth if _phase < was else 0.0
	# A beat comes on fast and fades slowly.
	var s := sin(TAU * _phase + 0.6 * sin(TAU * _phase))
	load = maxf(1.0 + _depth * s + YANK * _yank * _yank, 0.0)
