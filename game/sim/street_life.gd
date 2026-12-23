class_name StreetLife
extends RefCounted
## The animals of a street (2026-12-23), which notice the player: pigeons
## that burst up and settle somewhere else, cats that sit, wander, let
## themselves be stroked and then trot along for a while, fish that leap in
## the water, and the prints left on the sand. They are company, not rules:
## nothing here pays or costs. Speeds and distances are design fills in
## constants.json. Pure: seeded, stepped by the screen.

const COATS := 4               ## PixelArt.cat
const PRINT_S := 14.0
const LEAP_S := 0.9            ## in the air; its rings last as long again

var birds: Array[Dictionary] = []   ## {pos, height, from, to, t, long, wait, right, air}
var cats: Array[Dictionary] = []    ## {pos, to, wait, right, phase, walking, coat, heart_s, follow_s}
var leaps: Array[Dictionary] = []   ## {pos, right, t}
var prints: Array[Dictionary] = []  ## {pos, t, along}
var took_off := false               ## a flock went up in the last step
var _area: WorldArea
var _k: Dictionary
var _rng := RandomNumberGenerator.new()
var _next_leap_s := 1.5


func _init(area: WorldArea, k: Dictionary, slot: String, seed_value: int) -> void:
	_area = area
	_k = k
	_rng.seed = seed_value
	if slot != "night" and area.pigeons.has_area():
		for i in int(k["PIGEONS"]):
			var p := area.pigeons.position + Vector2(_rng.randf(), _rng.randf()) * area.pigeons.size
			birds.append({"pos": p, "height": 0.0, "from": p, "to": p, "t": 0.0, "long": 1.0, "wait": _rng.randf_range(0.3, 3.0), "right": _rng.randf() < 0.5, "air": false})
	for i in int(k["CATS"]):
		# The first one knows where the fish is sold.
		var home := _open_spot(area.size_m * 0.5, 0.0, area.size_m.x)
		if i == 0 and not area.shops.is_empty():
			home = _open_spot(area.shops[0]["pos"], 2.0, 4.0)
		cats.append({"pos": home, "to": home, "wait": _rng.randf_range(2.0, 8.0), "right": _rng.randf() < 0.5, "phase": 0.0, "walking": false,
			"coat": _rng.randi() % COATS, "heart_s": 0.0, "follow_s": 0.0})


func step(dt: float, player: Vector2, moving: bool) -> void:
	took_off = false
	_step_birds(dt, player, moving)
	for c: Dictionary in cats:
		_step_cat(c, dt, player)
	_step_water(dt, player)
	for p: Dictionary in prints:
		p["t"] += dt
	while not prints.is_empty() and prints[0]["t"] > PRINT_S:
		prints.pop_front()


## The cat within reach, -1 for none.
func cat_near(p: Vector2, reach_m: float) -> int:
	var best := -1
	var best_d := reach_m
	for i in cats.size():
		var d := p.distance_to(cats[i]["pos"])
		if d <= best_d and float(cats[i]["heart_s"]) <= 0.0:
			best = i
			best_d = d
	return best


## A stroked cat is content, and comes along for a while.
func stroke(i: int) -> void:
	cats[i]["heart_s"] = 1.8
	cats[i]["follow_s"] = float(_k["CAT_FOLLOW_S"])
	cats[i]["walking"] = false


## A foot set down; it leaves a print only on sand.
func foot_down(p: Vector2, facing: Vector2, left: bool) -> void:
	if _area.ground_at(p) == "beach":
		prints.append({"pos": p + facing.orthogonal() * (0.12 if left else -0.12), "t": 0.0, "along": absf(facing.y) > absf(facing.x)})


func _step_birds(dt: float, player: Vector2, moving: bool) -> void:
	var scare := float(_k["PIGEON_SCARE_M"])
	if moving and birds.any(func(b: Dictionary) -> bool: return not b["air"] and player.distance_to(b["pos"]) < scare):
		took_off = true
		var roost := _open_spot(player, 9.0, 18.0)
		for b: Dictionary in birds:
			if not b["air"] and player.distance_to(b["pos"]) < scare * 3.0:
				b["from"] = b["pos"]
				b["to"] = _near(roost, 2.2)
				b["long"] = (b["from"] as Vector2).distance_to(b["to"]) / _rng.randf_range(5.0, 7.5) + 0.5
				b["t"] = -_rng.randf_range(0.0, 0.25)   # not all at once
				b["air"] = true
				b["right"] = (b["to"] as Vector2).x > (b["from"] as Vector2).x
	for b: Dictionary in birds:
		if b["air"]:
			b["t"] += dt / float(b["long"])
			var u := clampf(b["t"], 0.0, 1.0)
			b["pos"] = (b["from"] as Vector2).lerp(b["to"], smoothstep(0.0, 1.0, u))
			b["height"] = 2.6 * sin(PI * u)
			if u >= 1.0:
				b["air"] = false
				b["height"] = 0.0
		else:
			b["wait"] -= dt
			if b["wait"] <= 0.0:   # a small hop to the next crumb
				b["wait"] = _rng.randf_range(0.6, 3.2)
				var hop := _near(b["pos"], 0.35)
				b["right"] = hop.x > (b["pos"] as Vector2).x
				b["pos"] = hop


func _step_cat(c: Dictionary, dt: float, player: Vector2) -> void:
	c["heart_s"] = maxf(float(c["heart_s"]) - dt, 0.0)
	c["follow_s"] = maxf(float(c["follow_s"]) - dt, 0.0)
	var away := (c["pos"] as Vector2).distance_to(player)
	var speed := float(_k["CAT_WALK_M_PER_S"])
	if c["heart_s"] > 0.0:
		return
	if c["follow_s"] > 0.0:
		c["walking"] = away > (0.9 if c["walking"] else 1.5)
		c["to"] = player
		speed = float(_k["CAT_FOLLOW_M_PER_S"])
	elif away < 2.2:
		c["walking"] = false   # somebody is here: sit and look at them
		c["right"] = player.x > (c["pos"] as Vector2).x
	elif not c["walking"]:
		c["wait"] -= dt
		if c["wait"] <= 0.0:
			c["to"] = _open_spot(c["pos"], 2.0, 6.0)
			c["walking"] = true
	if not c["walking"]:
		return
	var way: Vector2 = (c["to"] as Vector2) - c["pos"]
	var go := way.limit_length(speed * dt)
	var before: Vector2 = c["pos"]
	for axis in [Vector2(go.x, 0.0), Vector2(0.0, go.y)]:
		if not _area.player_blocked_at((c["pos"] as Vector2) + axis, 0.25):
			c["pos"] += axis
	c["phase"] = float(c["phase"]) + before.distance_to(c["pos"]) * 5.0
	if absf(way.x) > 0.05:
		c["right"] = way.x > 0.0
	var stuck := before.distance_to(c["pos"]) < speed * dt * 0.2
	if c["follow_s"] <= 0.0 and (way.length() < 0.15 or stuck):
		c["walking"] = false
		c["wait"] = _rng.randf_range(4.0, 11.0)


func _step_water(dt: float, player: Vector2) -> void:
	for l: Dictionary in leaps:
		l["t"] += dt / LEAP_S
	leaps = leaps.filter(func(l: Dictionary) -> bool: return l["t"] < 2.0)
	_next_leap_s -= dt
	if _next_leap_s > 0.0:
		return
	_next_leap_s = _rng.randf_range(2.0, 5.5)
	for _try in 12:
		var p := player + Vector2(_rng.randf_range(-17.0, 17.0), _rng.randf_range(-9.0, 9.0))
		var open := [Vector2.ZERO, Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, -1.6)].all(func(d: Vector2) -> bool: return _area.ground_at(p + d) == "water")
		if open:
			leaps.append({"pos": p, "right": _rng.randf() < 0.5, "t": 0.0})
			return


## Open ground between two distances from a point; the point itself if there is none.
func _open_spot(p: Vector2, least: float, most: float) -> Vector2:
	for _try in 40:
		var at := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(least, most)
		if not _area.player_blocked_at(at, 0.5) and _area.ground_at(at) in ["plaza", "walkway"]:
			return at
	return p


func _near(p: Vector2, most: float) -> Vector2:
	for _try in 8:
		var at := p + Vector2(_rng.randf_range(-most, most), _rng.randf_range(-most, most))
		if not _area.player_blocked_at(at, 0.2):
			return at
	return p
