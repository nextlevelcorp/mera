class_name FishFlap
extends RefCounted
## A fish out of the water, fighting (2027-01-01, owner: "the way the fish
## thrashes is not realistic"). Its muscles pull the body to one side and then
## the other in quick, uneven flips; the tail follows a little late, so the body
## goes through a C and an S and never beats like a clock. Each flip throws the
## whole fish about: it turns on the line, jerks it, hops on the sand. Between
## the bouts it hangs limp and quivers, and it tires. Springs and oscillation
## (pillar 3); seeded, visual only, no rule is decided here.

const STEP_S := 1.0 / 120.0
const FLIP_SMALL_S := 0.075   ## from one side to the other, a fish of 15 cm
const FLIP_LARGE_S := 0.17    ## and one of 80 cm: a long body is slower
const FRONT_RAD := 1.15       ## how far the front half bends at most
const REAR_RAD := 1.25
const HEAD_RAD := 0.5         ## the head swings the other way by this share
const POINTS := 14
const GRAVITY := 9.8

var thrash := 0.5          ## n(surface_thrash): how wild the species is
var front := 0.0           ## -1..1: the bend of the front half
var rear := 0.0            ## and of the tail, a little behind it
var roll := 0.0            ## the body's twist about its own length (rad)
var turn := 0.0            ## how far it has turned on the line, or on the ground (rad)
var hop := 0.0             ## metres off the ground, or up the line when it hangs
var vigor := 1.0
var _flip_s: float
var _front_v := 0.0
var _rear_v := 0.0
var _turn_v := 0.0
var _hop_v := 0.0
var _aim := 0.0
var _side := 1.0
var _left := 0.0
var _t := 0.0
var _accum := 0.0
var _hits: Array[float] = []
var _rng := RandomNumberGenerator.new()


func _init(length_m: float, thrash_n: float, seed_value: int = 1) -> void:
	thrash = thrash_n
	_rng.seed = seed_value
	_flip_s = lerpf(FLIP_SMALL_S, FLIP_LARGE_S, clampf((length_m - 0.15) / 0.65, 0.0, 1.0))


## kicking: a bout of it is on; grounded: it lies on something; held: 0..1, a
## hand closed on it, which leaves it little room.
func step(dt: float, kicking: bool, grounded := false, held := 0.0) -> void:
	_accum += minf(dt, 0.1)
	while _accum >= STEP_S:
		_accum -= STEP_S
		_tick(STEP_S, kicking, grounded, held)


func _tick(h: float, kicking: bool, grounded: bool, held: float) -> void:
	_t += h
	_left -= h
	var hard := (0.55 + 0.45 * thrash) * vigor * (1.0 - 0.6 * held)
	if kicking:
		vigor = maxf(vigor - 0.05 * h, 0.55)
		if _left <= 0.0:
			_side = -_side
			var how := _rng.randf_range(0.55, 1.0) * hard
			_aim = _side * how
			_left = _flip_s * _rng.randf_range(0.7, 1.5)
			_turn_v += _side * how * _rng.randf_range(1.0, 7.0)
			if not grounded:
				_hop_v += how * 0.55
			elif hop <= 0.0:
				_hop_v = how * (0.5 + 0.9 * thrash) * (1.0 - held)
			_hits.append(how)
	else:
		_aim = 0.05 * sin(_t * 2.3) + 0.035 * sin(_t * 17.0) * maxf(sin(_t * 1.1), 0.0)
	# The front follows the muscle, the tail the front.
	var w := PI / _flip_s
	_front_v += ((_aim - front) * w * w - 2.0 * 0.5 * w * _front_v) * h
	front += _front_v * h
	_rear_v += ((front * 1.15 - rear) * w * w * 0.8 - 2.0 * 0.32 * w * _rear_v) * h
	rear += _rear_v * h
	roll += (clampf(_front_v * 0.045, -0.9, 0.9) - roll) * minf(h * 14.0, 1.0)
	if grounded:
		# On the ground it slides a little and stays as it fell.
		_turn_v *= exp(-h * (1.5 if hop > 0.0 else 12.0))
		_hop_v -= GRAVITY * h
		hop += _hop_v * h
		if hop <= 0.0:
			hop = 0.0
			_hop_v = maxf(_hop_v, 0.0)
	else:
		# On the line it turns until the twist in it turns it back, and its
		# weight draws it down again after each jerk.
		_turn_v += (-6.0 * turn - 1.4 * _turn_v) * h
		_hop_v += (-420.0 * hop - 13.0 * _hop_v) * h
		hop += _hop_v * h
	turn += _turn_v * h


## How hard each flip since the last call was, for the sound, the hand and the
## water thrown off.
func take_hits() -> Array[float]:
	var out := _hits
	_hits = []
	return out


## The body from the mouth along a direction. up: its back, before the twist.
## The mouth stays where it is: the line holds it.
func spine(mouth: Vector3, along: Vector3, up: Vector3, length: float) -> PackedVector3Array:
	var side := along.cross(back(along, up)).normalized()
	var out := PackedVector3Array([mouth])
	var at := mouth
	for i in POINTS - 1:
		var a := bend_at((i + 0.5) / float(POINTS - 1))
		at += (along * cos(a) + side * sin(a)) * length / float(POINTS - 1)
		out.append(at)
	return out


## The body's direction at a share of its length from the mouth, off its line (rad).
func bend_at(u: float) -> float:
	return FRONT_RAD * front * (smoothstep(0.12, 0.6, u) - HEAD_RAD) + REAR_RAD * rear * smoothstep(0.45, 1.0, u)


func back(along: Vector3, up: Vector3) -> Vector3:
	return up.slide(along).normalized().rotated(along, roll)
