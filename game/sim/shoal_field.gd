class_name ShoalField
extends RefCounted
## The living water in front of the angler (owner, 2026-12-31: a food chain,
## for the whole game). Nobody places a shoal or times a boil: bait fish and
## the fish that hunt them follow a few simple rules each, after Reynolds'
## steering behaviours, and the rest comes from those.
##  - A bait fish keeps off its neighbours, heads their way, stays with them,
##    drifts with the position's current and bolts from a hunter on the hunt.
##  - A hunter grows hungry, makes for the nearest bait fish and strikes until
##    it is fed. A strike sets off the other hunters near it.
## The signs of it (dimples, strikes) are what the gulls, the neighbours and
## the player read. Pure and seeded, in fixed steps: the same seed gives the
## same water, until the angler's own splash (scare) changes it. Positions are
## water metres: x to the angler's right, z (Vector2.y) out from the edge.
## All numbers are design fills (constants.json SHOAL_FIELD_*).

const TICK_S := 0.1          ## about 40 fish need no more, and the phone notices less
const NEAR_Z := 8.0
const FAR_Z := 55.0
const ACCEL := 1.5           ## m/s2, how fast a bait fish takes up a new course

var bait := PackedVector2Array()
var hunters := PackedVector2Array()
var hunger := PackedFloat32Array()   ## per hunter: 1 and over sets it hunting, 0 is fed
var boils: Array[Vector3] = []       ## recent strikes: x, z, age in s
var flow_ms: float                   ## the current, to the angler's right

var _k: Dictionary
var _rng := RandomNumberGenerator.new()
var _accum := 0.0
var _bait_vel := PackedVector2Array()
var _hunter_vel := PackedVector2Array()
var _hunting: Array[bool] = []
var _pass_s := PackedFloat32Array()  ## per hunter: how long it shoots on after a strike
var _strikes: Array[Vector2] = []


func _init(k: Dictionary, seed_value: int, flow: float = 0.0) -> void:
	_k = k
	_rng.seed = seed_value
	flow_ms = flow
	for s in int(k["SHOAL_FIELD_COUNT"]):
		var z := _rng.randf_range(14.0, 38.0)
		var middle := Vector2(_rng.randf_range(-0.35, 0.35) * z, z)
		for i in int(k["SHOAL_FIELD_FISH"]):
			bait.append(middle + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * 3.0)
			_bait_vel.append(Vector2.ZERO)
	for i in int(k["SHOAL_FIELD_HUNTERS"]):
		hunters.append(Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(30.0, 50.0)))
		hunger.append(_rng.randf_range(0.3, 0.9))
		_hunter_vel.append(Vector2.from_angle(_rng.randf() * TAU) * 0.5)
		_hunting.append(false)
		_pass_s.append(0.0)


func advance(dt: float) -> void:
	_accum += clampf(dt, 0.0, 1.0)
	while _accum >= TICK_S - 1e-6:
		_accum -= TICK_S
		_step_hunters()
		_step_bait()
		for i in range(boils.size() - 1, -1, -1):
			boils[i].z += TICK_S
			if boils[i].z > float(_k["SHOAL_FIELD_BOIL_S"]):
				boils.remove_at(i)


## Multiplier on the interest rate for a lure at (x, z): 1 on empty water,
## some of SHOAL_FIELD_GAIN among quiet bait fish, all of it in a boil.
func boost_at(x: float, z: float) -> float:
	var quiet := float(_k["SHOAL_FIELD_QUIET"])
	var at := Vector2(x, z)
	var r2 := pow(float(_k["SHOAL_FIELD_RADIUS_M"]), 2.0)
	var crowd := 0.0
	for p in bait:
		crowd += exp(-p.distance_squared_to(at) / r2)
	crowd = minf(crowd / float(_k["SHOAL_FIELD_FISH"]), 1.0)
	return 1.0 + float(_k["SHOAL_FIELD_GAIN"]) * (quiet * crowd + (1.0 - quiet) * feeding_at(x, z))


## How hard the water boils around (x, z), 0..1.
func feeding_at(x: float, z: float) -> float:
	var r2 := pow(float(_k["SHOAL_FIELD_RADIUS_M"]), 2.0)
	var sum := 0.0
	for b in boils:
		sum += exp(-Vector2(b.x, b.y).distance_squared_to(Vector2(x, z)) / r2) * (1.0 - b.z / float(_k["SHOAL_FIELD_BOIL_S"]))
	return minf(sum / float(_k["SHOAL_FIELD_BOIL_STRIKES"]), 1.0)


## Distance from (x, z) to the nearest bait fish, in metres (for the debug view).
func nearest_m(x: float, z: float) -> float:
	return bait[_nearest_bait(Vector2(x, z))].distance_to(Vector2(x, z))


## A hunter breaks the surface at a point: a boil, and bait fish bolting.
func strike(at: Vector2) -> void:
	boils.append(Vector3(at.x, at.y, 0.0))
	_strikes.append(at)
	scare(at, 2.0)


## Strikes since the last call.
func take_strikes() -> Array[Vector2]:
	var out := _strikes.duplicate()
	_strikes.clear()
	return out


## Something hits the water: bait fish within radius bolt away from it.
func scare(at: Vector2, radius: float) -> void:
	for i in bait.size():
		if bait[i].distance_to(at) < radius:
			_bait_vel[i] = _away(bait[i], at, i) * float(_k["SHOAL_FIELD_BOLT_M_PER_S"])


func _step_bait() -> void:
	var sees := float(_k["SHOAL_FIELD_SEES_M"])
	var keep := float(_k["SHOAL_FIELD_KEEP_M"])
	var cruise := float(_k["SHOAL_FIELD_SWIM_M_PER_S"])
	var bolt := float(_k["SHOAL_FIELD_BOLT_M_PER_S"])
	var next := _bait_vel.duplicate()
	for i in bait.size():
		var p := bait[i]
		var apart := Vector2.ZERO
		var heading := Vector2.ZERO
		var middle := Vector2.ZERO
		var n := 0
		for j in bait.size():
			var d := bait[j].distance_squared_to(p)
			if j == i or d > sees * sees:
				continue
			n += 1
			heading += _bait_vel[j]
			middle += bait[j]
			if d < keep * keep:
				apart += _away(p, bait[j], i)
		var want := apart
		if n > 0:
			want += (middle / n - p) / sees * 1.5 + (heading / n) * 0.8
		# Back from the shore and the deep.
		want.y += clampf(NEAR_Z + 3.0 - p.y, 0.0, 3.0) - clampf(p.y - FAR_Z + 8.0, 0.0, 3.0)
		want = want.limit_length(1.0) * cruise
		var accel := ACCEL
		for h in hunters.size():
			if _hunting[h] and hunters[h].distance_to(p) < 2.5:
				want = _away(p, hunters[h], i) * bolt
				accel = ACCEL * 4.0
		next[i] = _bait_vel[i].move_toward(want, accel * TICK_S)
	_bait_vel = next
	for i in bait.size():
		var p := bait[i] + (_bait_vel[i] + Vector2(flow_ms, 0.0)) * TICK_S
		p.y = clampf(p.y, NEAR_Z, FAR_Z)
		# What the current carries out on the right comes in again on the left:
		# the next shoal along the shore.
		var left := -2.0 - 0.6 * p.y
		if p.x > 8.0 + 0.4 * p.y:
			p.x = left
		p.x = maxf(p.x, left)
		bait[i] = p


func _step_hunters() -> void:
	var swim := float(_k["SHOAL_FIELD_HUNT_M_PER_S"])
	for i in hunters.size():
		hunger[i] += TICK_S / float(_k["SHOAL_FIELD_HUNGER_S"])
		_pass_s[i] -= TICK_S
		if hunger[i] >= 1.0:
			_hunting[i] = true
		var p := hunters[i]
		if _pass_s[i] <= 0.0 and _hunting[i]:
			var prey := bait[_nearest_bait(p)]
			if p.distance_to(prey) < 0.6:
				_strike_by(i, prey)
			else:
				_hunter_vel[i] = _hunter_vel[i].move_toward((prey - p).normalized() * swim, 6.0 * TICK_S)
		elif _pass_s[i] <= 0.0:
			# Fed: it loafs about over the deeper water.
			var course := _hunter_vel[i].rotated(_rng.randf_range(-0.3, 0.3)).normalized()
			var home := (Vector2(0.0, 32.0) - p) / 15.0
			_hunter_vel[i] = _hunter_vel[i].move_toward((course + home).limit_length(1.0) * 0.6, 1.0 * TICK_S)
		p += _hunter_vel[i] * TICK_S
		hunters[i] = Vector2(p.x, clampf(p.y, NEAR_Z, FAR_Z))


func _strike_by(i: int, at: Vector2) -> void:
	strike(at)
	_pass_s[i] = _rng.randf_range(0.8, 2.0)
	hunger[i] -= 1.0 / float(_k["SHOAL_FIELD_MEALS"])
	if hunger[i] <= 0.0:
		_hunting[i] = false
	# The others near enough to notice join in, unless they have just fed.
	for j in hunters.size():
		if hunger[j] > 0.4 and hunters[j].distance_to(at) < float(_k["SHOAL_FIELD_FRENZY_M"]):
			_hunting[j] = true


func _nearest_bait(at: Vector2) -> int:
	var best := 0
	for i in bait.size():
		if bait[i].distance_squared_to(at) < bait[best].distance_squared_to(at):
			best = i
	return best


## The way from b to a; for two at one point, a way of i's own.
static func _away(a: Vector2, b: Vector2, i: int) -> Vector2:
	return (a - b).normalized() if a.distance_squared_to(b) > 1e-6 else Vector2.from_angle(i * 2.4)
