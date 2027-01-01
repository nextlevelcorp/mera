class_name NeighborAnglers
extends RefCounted
## Other anglers along the bridge rail (Zengin 2009 counted hundreds a day),
## so the player fishes among people who are fishing too: they jig or wind
## all the time, reel in and cast again somewhere else, walk to another place
## on the edge, get bites, fight (_fight), lift a fish of the
## place over the rail and take it off the hook, at a pace that follows how
## often a bite comes at this place and hour (set_pace). Visual only; seeded and
## deterministic for the same updates. The screen reads take_events() for the
## fish they lift ("lift"), lose ("lost") and the water it throws up ("splash"). One who sees the water boil within
## reach (see_boil) casts to it, soon, and a bite comes sooner there.

enum S { IDLE, NIBBLE, FIGHT, LIFT, RECAST, BAIT, REST, WIND, WALK }

const COUNT := 6
const RIGHT := 2                         ## of them, how many stand to the right of the player; the last ones
const FIGHT_S := Vector2(5.0, 14.0)     ## from the smallest fish to the largest
const LIFT_S := 2.4
const NEAR_M := 3.0                     ## how far out the fish is when it is lifted
const PUMP_ONE_S := 2.0                 ## in a fight: the rod comes up, then winds down again
const RUN_S := Vector2(0.8, 2.0)        ## the fish takes line
const LOSE := 0.10                      ## chance to lose the fish at the end of a run
const LEAP_S := 0.9                     ## in the air
const RECAST_S := 1.8
const CAST_AT := 0.62                   ## the share of a cast at which the line flies
const NIBBLE_S := 0.7
const BAIT_S := Vector2(4.0, 9.0)       ## rod up, putting a new bait on
const REST_S := Vector2(8.0, 16.0)      ## rod laid on the rail, a break
const UNHOOK_S := 2.6                   ## the first part of BAIT after a catch: the fish is in the hand
const WIND_MS := 5.0                    ## reeling in to cast again, metres of line a second
const STAY_S := Vector2(16.0, 34.0)     ## how long a cast is left out without a bite
const PUMP_S := Vector2(2.0, 5.0)       ## between two bouts of jigging
const PACE_S := Vector2(20.0, 75.0)     ## the shortest and longest mean wait
const PACE_ROOT := 5.2
const LIFT_MAX_CM := 45.0               ## the longest fish they swing over the rail
const JIG_ONE_S := 1.1                  ## one lift of the rod
const JIG_S := 4.4                      ## a bout: a whole number of lifts
const CASTS_M := {"sabiki": Vector2(5.0, 15.0), "spin": Vector2(13.0, 30.0)}   ## how far out each rig is cast
const OTHER_WAY := 0.25                 ## how much the next cast turns from the last, at least
const CLEAR_M := 2.0                    ## their lines stay this far to the side of the player
const WALK_MS := 0.9
const ROAM_M := 5.0                     ## how far past the last place the last one may go
const WALK_MIN_M := 1.0                 ## a shorter walk is not worth taking
const FAR_CAST_M := 20.0                ## the farthest and the most aslant they cast to a boil
const SIDE_MAX := 0.7
const BOIL_SEEN_S := 20.0               ## how long they remember one
const MIN_GAP_M := 1.6                  ## how close two anglers stand along the rail

var people: Array[Dictionary] = []
var events: Array[Dictionary] = []
var _reach: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]   ## the stretch of the edge they fish from, on the left and on the right
var local: Array[Dictionary] = []       ## what they catch: {id, from_cm, to_cm}, the likeliest first

var _rng := RandomNumberGenerator.new()
var _mean_wait_s := 60.0
var _line := PackedVector2Array()


func _init(seed_value: int = 5) -> void:
	_rng.seed = seed_value
	# Screen fractions along the rail (left of the player), size by distance along the bridge.
	var xs := [0.045, 0.13, 0.2, 0.30, 0.95, 0.85]
	var scales := [1.0, 0.86, 0.78, 0.66, 1.0, 0.8]
	var reach := [0.16, 0.14, 0.11, 0.10, 0.16, 0.12]     # rod length across the screen
	var rig := ["sabiki", "sabiki", "spin", "sabiki", "sabiki", "spin"]
	for i in COUNT:
		people.append({
			"x": xs[i], "scale": scales[i], "reach": reach[i], "rig": rig[i],
			"state": S.IDLE, "t": 0.0, "wait": _draw_wait(), "bend": 0.0, "bob": _rng.randf() * TAU,
			"cast_m": 5.0 + _rng.randf() * 9.0, "side": _rng.randf_range(-0.2, 0.6),
			"tint": _rng.randf(), "kick": 0.0, "raise": 0.0, "lay": 0.0, "swing": 0.0, "boil": Vector2.ZERO, "boil_s": 0.0,
			"lift": 0.0, "pump": _rng.randf() * PUMP_S.y, "wind": 0.0, "out": 1.0, "stay": _rng.randf_range(STAY_S.x, STAY_S.y), "dur": 5.0, "species": "", "length_m": 0.15, "in_hand": 0.0,
			# The place on the edge (metres; below 0 until stand() is called), where they walk to, and which way they face.
			# way: 1 to the left of the player, -1 to the right; at and side count away from the player on both.
			"way": 1.0, "at": -1.0, "post": -1.0, "turn": 0.0, "face": 0.0, "walk": 0.0, "casts": 0, "watch": 0.0,
			# The fish on the line: its strength 0..1, whether it runs, how hard that drags at the angler, its way aside (m).
			"strong": 0.3, "runs": false, "beat": 1.0, "yank": 0.0, "swerve": 0.0, "fx": 0.0, "leap": 0.0, "slump": 0.0,
		})
	# Each session finds them in the middle of something different (owner,
	# 2026-11-21: "not robots in a row"): waiting, baiting, resting or into a fish.
	for p: Dictionary in people:
		var roll := _rng.randf()
		if roll < 0.5:
			p["wait"] = _draw_wait() * _rng.randf()
		elif roll < 0.68:
			_to(p, S.BAIT)
			p["dur"] = _rng.randf_range(BAIT_S.x, BAIT_S.y)
			p["t"] = _rng.randf() * float(p["dur"])
		elif roll < 0.86:
			_to(p, S.REST)
			p["dur"] = _rng.randf_range(REST_S.x, REST_S.y)
			p["t"] = _rng.randf() * float(p["dur"])
		else:
			_hook_one(p)
			_to(p, S.FIGHT)


## Where the anglers stand this session: along the rail between first_m and
## last_m, at random but never closer than MIN_GAP_M, a little nearer or
## further from the edge and turned a little. Same seed, same layout.
static func layout(seed_value: int, n: int, first_m: float, last_m: float) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var span := maxf(last_m - first_m - MIN_GAP_M * (n - 1), 0.0)
	var cuts: Array[float] = []
	for i in n:
		cuts.append(rng.randf() * span)
	cuts.sort()
	var out: Array[Dictionary] = []
	for i in n:
		out.append({"x": first_m + cuts[i] + MIN_GAP_M * i, "back": rng.randf_range(0.0, 0.35), "turn": rng.randf_range(-0.45, 0.45)})
	return out


## The places for n anglers on an edge, the last RIGHT of them on the right:
## left and right hold the stretch on each side, nearest and farthest (metres
## from the player, Stage3D).
static func places(seed_value: int, n: int, left: Vector2, right: Vector2) -> Array[Dictionary]:
	var out := layout(seed_value, n - RIGHT, left.x, left.y)
	for s: Dictionary in layout(seed_value + 1, RIGHT, right.x, right.y):
		s["way"] = -1.0
		out.append(s)
	return out


## Puts them on the edge: places()'s spots, and the stretches they may walk.
func stand(spots: Array[Dictionary], left: Vector2, right: Vector2) -> void:
	_reach = [left, right]
	for i in mini(people.size(), spots.size()):
		people[i]["way"] = float(spots[i].get("way", 1.0))
		people[i]["at"] = float(spots[i]["x"])
		people[i]["post"] = people[i]["at"]
		people[i]["turn"] = float(spots[i]["turn"])
		people[i]["face"] = _facing(people[i])


## Where the line of p meets the water: how far out from the edge, and how
## far aslant to the left (Stage3D.lure_water).
static func line_at(p: Dictionary) -> Vector2:
	var m := maxf(float(p["cast_m"]) * float(p["out"]), 0.5)
	return Vector2(m, float(p["way"]) * (float(p["side"]) + float(p["fx"]) / m))


## The one whose fight is worth a look now, the nearest first; -1 for none.
func fighting() -> int:
	var near := -1
	for i in people.size():
		if int(people[i]["state"]) in [S.FIGHT, S.LIFT] and (near < 0 or float(people[i]["at"]) < float(people[near]["at"])):
			near = i
	return near


## bite_s: how long a bite takes here and now (the player's median wait).
## They follow it, but squeezed into PACE_S: with the player's own rig and
## hour it can be ten minutes or never, and a row of people who catch nothing
## looks like a row of dolls (owner, 2026-12-31). Design fill.
func set_pace(bite_s: float) -> void:
	_mean_wait_s = clampf(PACE_ROOT * sqrt(minf(bite_s, 1e4)), PACE_S.x, PACE_S.y)


## The two likeliest fish of the place now that a hand rod lifts over a rail
## and that may be kept: what local holds.
static func catches(db: Dictionary, k: Dictionary, spot: Dictionary, conditions: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var month := int(conditions["month"])
	for row: Dictionary in Almanac.today(db, k, spot, month, conditions["slot"], conditions.get("weather", "clear"))["species"]:
		for sp: Dictionary in db["species"]:
			if sp["id"] != row["species_id"] or out.size() >= 2 or float(row["chance"]) <= 0.0 or Almanac.is_closed(Almanac.closed_dates(row["closed_season"]), 15, month):
				continue
			var from := maxf(float(sp["length_min_cm"]), float(row["min_length_cm"]))
			if from <= LIFT_MAX_CM:
				out.append({"id": sp["id"], "from_cm": from, "to_cm": clampf(float(sp["length_max_cm"]), from, maxf(LIFT_MAX_CM, from))})
	return out


func update(dt: float) -> void:
	dt = clampf(dt, 0.0, 0.25)
	var drama := fighting()
	for i in people.size():
		var p: Dictionary = people[i]
		p["t"] = float(p["t"]) + dt
		p["bob"] = float(p["bob"]) + dt
		p["boil_s"] = maxf(float(p["boil_s"]) - dt, 0.0)
		p["kick"] = float(p["kick"]) * exp(-dt * 6.0)
		var st := int(p["state"])
		p["raise"] = lerpf(float(p["raise"]), 1.0 if st == S.BAIT else 0.0, minf(dt * 3.0, 1.0))
		p["lay"] = lerpf(float(p["lay"]), 1.0 if st == S.REST else 0.0, minf(dt * 2.0, 1.0))
		p["swing"] = swing_at(float(p["t"]) / RECAST_S) if st == S.RECAST else 0.0
		p["in_hand"] = maxf(float(p["in_hand"]) - dt, 0.0)
		var winds: bool = st == S.WIND or (st == S.IDLE and p["rig"] == "spin") or (st == S.FIGHT and not bool(p["runs"]) and _winds_down(p))
		p["wind"] = lerpf(float(p["wind"]), 1.0 if winds else 0.0, minf(dt * 5.0, 1.0))
		var up := 0.0
		if st == S.IDLE and not winds:
			up = _pump(p, dt)
		elif st == S.FIGHT and not bool(p["runs"]):
			up = 0.1 if winds else 1.0
		p["lift"] = lerpf(float(p["lift"]), up, minf(dt * (9.0 if st == S.IDLE else 4.0), 1.0))
		p["walk"] = lerpf(float(p["walk"]), 1.0 if st == S.WALK else 0.0, minf(dt * 4.0, 1.0))
		p["face"] = lerpf(float(p["face"]), _facing(p), minf(dt * 3.0, 1.0))
		# The others look up when someone is into a fish.
		var look := signf(float(people[drama]["way"]) * float(people[drama]["at"]) - float(p["way"]) * float(p["at"])) if drama >= 0 and drama != i and st in [S.IDLE, S.REST] else 0.0
		p["watch"] = lerpf(float(p["watch"]), look, minf(dt * 3.0, 1.0))
		p["slump"] = maxf(float(p["slump"]) - dt * 0.5, 0.0)
		if st != S.FIGHT:
			p["yank"] = lerpf(float(p["yank"]), 0.0, minf(dt * 6.0, 1.0))
		match st:
			S.IDLE:
				p["wait"] = float(p["wait"]) - dt
				p["bend"] = lerpf(float(p["bend"]), 0.05 + 0.08 * float(p["wind"]), minf(dt * 4.0, 1.0))
				if p["rig"] == "spin":   # a lure is worked back all the way
					p["out"] = maxf(1.0 - float(p["t"]) / float(p["stay"]), 0.1)
				if float(p["wait"]) <= 0.0:
					_to(p, S.NIBBLE)
				elif float(p["t"]) >= float(p["stay"]) or (_off_the_boil(p) and _rng.randf() < dt * 0.15):
					_to(p, S.WIND)
				elif _rng.randf() < dt * 0.01:
					p["dur"] = _rng.randf_range(REST_S.x, REST_S.y)
					_to(p, S.REST)
			S.WIND:
				p["bend"] = lerpf(float(p["bend"]), 0.12, minf(dt * 4.0, 1.0))
				p["out"] = maxf(float(p["out"]) - dt * WIND_MS / float(p["cast_m"]), 0.05)
				p["fx"] = lerpf(float(p["fx"]), 0.0, minf(dt, 1.0))
				if float(p["out"]) <= 0.05:
					if _moves_on(i):
						_to(p, S.WALK)
					else:
						_recast(p)
			S.WALK:
				p["bend"] = lerpf(float(p["bend"]), 0.0, minf(dt * 4.0, 1.0))
				p["at"] = move_toward(float(p["at"]), float(p["post"]), WALK_MS * dt)
				if p["at"] == p["post"]:
					_recast(p)
			S.NIBBLE:
				p["kick"] = float(p["kick"]) - 3.0 * dt * (1.0 if _rng.randf() < 0.5 else 0.2)
				if float(p["t"]) >= NIBBLE_S:
					_hook_one(p)
					_to(p, S.FIGHT)
			S.FIGHT:
				_fight(p, dt)
			S.LIFT:
				p["bend"] = lerpf(float(p["bend"]), 0.7, minf(dt * 6.0, 1.0))
				if float(p["t"]) >= LIFT_S:
					_tell("lift", p)
					# Off the hook, into the bucket, a new bait on.
					p["dur"] = _rng.randf_range(BAIT_S.x, BAIT_S.y)
					p["in_hand"] = UNHOOK_S
					_to(p, S.BAIT)
			S.BAIT, S.REST:
				p["bend"] = lerpf(float(p["bend"]), 0.0, minf(dt * 4.0, 1.0))
				if float(p["t"]) >= float(p["dur"]):
					_recast(p)
			S.RECAST:
				p["bend"] = lerpf(float(p["bend"]), 0.0, minf(dt * 5.0, 1.0))
				if float(p["t"]) >= RECAST_S:
					if float(p["wait"]) <= 0.0:   # else the same wait goes on after a new cast
						p["wait"] = _draw_wait()
					if float(p["boil_s"]) > 0.0:
						p["wait"] = float(p["wait"]) * 0.5
					_to(p, S.IDLE)


## Neighbour i sees the water boil at aim: how far out and how far to the left
## (Stage3D.aim_for). Out of their reach it is nothing to them.
func see_boil(i: int, aim: Vector2) -> void:
	if aim.x >= 5.0 and aim.x <= FAR_CAST_M and absf(aim.y) <= SIDE_MAX:
		people[i]["boil"] = Vector2(aim.x, aim.y * float(people[i]["way"]))
		people[i]["boil_s"] = BOIL_SEEN_S


func _off_the_boil(p: Dictionary) -> bool:
	var boil: Vector2 = p["boil"]
	return float(p["boil_s"]) > 0.0 and Vector2(float(p["cast_m"]), float(p["side"]) * float(p["cast_m"])).distance_to(Vector2(boil.x, boil.y * boil.x)) > 5.0


## The next cast: to the boil they have seen, else somewhere else than the
## last one, as far as the rig is cast.
func _recast(p: Dictionary) -> void:
	if float(p["boil_s"]) > 0.0:
		p["cast_m"] = clampf(float(p["boil"].x) + _rng.randf_range(-1.5, 1.5), 5.0, FAR_CAST_M)
		p["side"] = clampf(float(p["boil"].y) + _rng.randf_range(-0.08, 0.08), -SIDE_MAX, SIDE_MAX)
	else:
		var far: Vector2 = CASTS_M[p["rig"]]
		p["cast_m"] = _rng.randf_range(far.x, far.y)
		# Aslant towards the player only as far as leaves the player's water free.
		var low := -0.3 if float(p["at"]) < 0.0 else clampf((CLEAR_M - float(p["at"])) / float(p["cast_m"]), -0.5, 0.0)
		var last := float(p["side"])
		var side := _rng.randf_range(low, SIDE_MAX)
		if absf(side - last) < OTHER_WAY:
			side = last + OTHER_WAY if last + OTHER_WAY <= SIDE_MAX else last - OTHER_WAY
		p["side"] = side
	p["out"] = 1.0
	p["fx"] = 0.0
	p["casts"] = int(p["casts"]) + 1
	p["stay"] = _rng.randf_range(STAY_S.x, STAY_S.y)
	_to(p, S.RECAST)


## After a cast or two without a fish they try another place on the edge:
## anywhere between the two beside them, or nearer to a boil they have seen.
## They never pass each other.
func _moves_on(i: int) -> bool:
	var p: Dictionary = people[i]
	if float(p["at"]) < 0.0 or int(p["casts"]) < 1 or _rng.randf() > 0.25 + 0.25 * int(p["casts"]):
		return false
	var reach := _reach[0 if float(p["way"]) > 0.0 else 1]
	var low := reach.x if i == 0 or people[i - 1]["way"] != p["way"] else maxf(float(people[i - 1]["at"]), float(people[i - 1]["post"])) + MIN_GAP_M
	var high := reach.y if i == people.size() - 1 or people[i + 1]["way"] != p["way"] else minf(float(people[i + 1]["at"]), float(people[i + 1]["post"])) - MIN_GAP_M
	if high < low:
		return false
	var to := _rng.randf_range(low, high)
	if float(p["boil_s"]) > 0.0:
		to = clampf(float(p["at"]) + float(p["boil"].y) * float(p["boil"].x), low, high)
	if absf(to - float(p["at"])) < WALK_MIN_M:
		return false
	p["post"] = to
	p["casts"] = 0
	return true


## Which way they stand: along the edge while walking, else to their line.
func _facing(p: Dictionary) -> float:
	if int(p["state"]) == S.WALK:
		return PI * 0.5 * signf(float(p["post"]) - float(p["at"])) * float(p["way"])
	return atan2(line_at(p).y, 0.85) * 0.8 + float(p["turn"]) * 0.3


## A fish on: by turns it runs, taking line and dragging rod and angler
## towards the water, and is worked in, the rod heaved up and wound down
## again (PUMP_ONE_S). It swerves aside, leaps, and now and then gets off.
## The stronger it is, the longer and the harder.
func _fight(p: Dictionary, dt: float) -> void:
	var strong := float(p["strong"])
	var near := minf(NEAR_M / float(p["cast_m"]), 0.9)
	p["beat"] = float(p["beat"]) - dt
	if float(p["leap"]) > 0.0:
		p["leap"] = maxf(float(p["leap"]) - dt, 0.0)
		if p["leap"] == 0.0:
			_tell("splash", p)
	if float(p["beat"]) <= 0.0:
		if bool(p["runs"]):
			if _rng.randf() < LOSE:
				_tell("lost", p)
				p["slump"] = 1.0
				p["kick"] = -3.0   # the rod springs straight
				p["leap"] = 0.0
				_to(p, S.WIND)
				return
			p["runs"] = false
			p["beat"] = _rng.randf_range(1.0, 1.8) * PUMP_ONE_S
		elif float(p["t"]) < float(p["dur"]):
			p["runs"] = true
			p["beat"] = lerpf(RUN_S.x, RUN_S.y, strong * _rng.randf_range(0.6, 1.0))
			p["swerve"] = _rng.randf_range(0.5, 1.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
			if _rng.randf() < 0.5:
				p["leap"] = LEAP_S
			_tell("splash", p)
	var runs: bool = p["runs"]
	p["yank"] = lerpf(float(p["yank"]), 1.0 if runs else 0.0, minf(dt * 8.0, 1.0))
	if runs:
		p["out"] = minf(float(p["out"]) + dt * (0.4 + 1.6 * strong) / float(p["cast_m"]), 1.1)
		p["fx"] = clampf(float(p["fx"]) + float(p["swerve"]) * 1.6 * dt, -3.0, 3.0)
		p["kick"] = float(p["kick"]) + _rng.randf_range(-9.0, 9.0) * dt
	elif _winds_down(p):
		p["out"] = float(p["out"]) - dt * (1.0 - near) / (float(p["dur"]) * 0.3)
	p["bend"] = lerpf(float(p["bend"]), 0.45 + 0.55 * strong if runs or not _winds_down(p) else 0.35, minf(dt * 6.0, 1.0))
	if float(p["out"]) <= near and p["leap"] == 0.0:
		p["out"] = near
		_tell("splash", p)
		_to(p, S.LIFT)


static func _winds_down(p: Dictionary) -> bool:
	return fposmod(float(p["t"]), PUMP_ONE_S) > PUMP_ONE_S * 0.5


func _tell(what: String, p: Dictionary) -> void:
	events.append({"type": what, "x": p["x"], "i": people.find(p), "species": p["species"], "length_m": p["length_m"], "strong": p["strong"]})


## The fish on the hook: one of the place's own, the likeliest most often.
func _hook_one(p: Dictionary) -> void:
	if not local.is_empty():
		var f: Dictionary = local[0 if local.size() == 1 or _rng.randf() < 0.7 else 1]
		p["species"] = f["id"]
		p["length_m"] = _rng.randf_range(float(f["from_cm"]), float(f["to_cm"])) / 100.0
	p["strong"] = clampf((float(p["length_m"]) * 100.0 - 10.0) / (LIFT_MAX_CM - 10.0), 0.15, 1.0)
	p["dur"] = lerpf(FIGHT_S.x, FIGHT_S.y, float(p["strong"]))
	p["runs"] = false
	p["beat"] = 0.0
	p["fx"] = 0.0
	p["leap"] = 0.0
	p["casts"] = 0   # a place that gives fish is kept


## A large fish on neighbour i's line at once (the debug menu).
func hook(i: int) -> void:
	_hook_one(people[i])
	people[i]["strong"] = 0.8
	people[i]["dur"] = 11.0
	people[i]["out"] = 1.0
	_to(people[i], S.FIGHT)


## Jigging: a bout of rod lifts, then a pause. 0 down, 1 up.
func _pump(p: Dictionary, dt: float) -> float:
	p["pump"] = float(p["pump"]) - dt
	if float(p["pump"]) <= -JIG_S:
		p["pump"] = _rng.randf_range(PUMP_S.x, PUMP_S.y)
	return 0.5 - 0.5 * cos(float(p["pump"]) * TAU / JIG_ONE_S) if float(p["pump"]) < 0.0 else 0.0


## The rod through a cast, u from 0 to 1: back over the shoulder (+1),
## thrown forward past level (below 0), then down to fishing.
static func swing_at(u: float) -> float:
	if u < 0.45:
		return smoothstep(0.0, 0.4, u)
	if u < CAST_AT:
		return lerpf(1.0, -0.6, smoothstep(0.45, CAST_AT, u))
	return -0.6 * (1.0 - smoothstep(CAST_AT, 1.0, u))


## What happened since the last call.
func take_events() -> Array[Dictionary]:
	var out := events.duplicate()
	events.clear()
	return out


func _to(p: Dictionary, s: int) -> void:
	p["state"] = s
	p["t"] = 0.0


func _draw_wait() -> float:
	# Exponential, like the model's waits, and never instant.
	return maxf(-log(1.0 - _rng.randf()) * _mean_wait_s, 6.0)


# ------------------------------------------------------------------ drawing

## The neighbours' lines on the 2D overlay; their bodies, rods and fish are
## 3D (Stage3D). tips and lures are screen points per person, the lure where
## its fish hangs while there is one (Stage3D.fish_water).
func draw_lines(ci: CanvasItem, size: Vector2, light: float, tips: PackedVector2Array, lures: PackedVector2Array) -> void:
	var line_col := Color(1, 1, 1, 0.10 + 0.22 * light)
	for i in mini(people.size(), tips.size()):
		var p: Dictionary = people[i]
		var tip := tips[i]
		var lure := lures[i]
		var state := int(p["state"])
		var hang := size.y * 0.55 / maxf(float(i) * 0.9 + 2.0, 1.0)
		if state == S.WALK or (state == S.BAIT and float(p["in_hand"]) <= 0.0):
			lure = tip + Vector2(0.0, hang * 0.35)   # the line hangs short by the hands
		elif state == S.RECAST:
			# Hanging short from the tip, then flying out in an arc.
			var fly := clampf((float(p["t"]) / RECAST_S - CAST_AT) / (1.0 - CAST_AT), 0.0, 1.0)
			var short := tip + Vector2(0.0, hang * 0.25)
			lure = short.lerp(lure, fly) - Vector2(0.0, sin(fly * PI) * size.y * 0.10)
		# A quadratic curve tip -> lure; the belly shrinks as the line comes tight.
		var belly := (1.0 - clampf(float(p["bend"]) * 1.4, 0.0, 1.0)) * size.y * 0.07
		var ctrl := tip.lerp(lure, 0.5) + Vector2(0.0, belly)
		_line.resize(9)
		for k in 9:
			var t := float(k) / 8.0
			_line[k] = tip.lerp(ctrl, t).lerp(ctrl.lerp(lure, t), t)
		ci.draw_polyline(_line, line_col, 1.0, true)
		if state == S.FIGHT and float(p["leap"]) <= 0.0:
			_ring(ci, lure, 5.0 + 3.0 * sin(float(p["t"]) * 7.0), Color(1, 1, 1, 0.35))


func _ring(ci: CanvasItem, centre: Vector2, r: float, color: Color) -> void:
	ci.draw_set_transform(centre, 0.0, Vector2(1.0, 0.3))
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 12, color, 1.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
