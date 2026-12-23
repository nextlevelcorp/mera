class_name TankShoal
extends RefCounted
## How the fish of the hut's tank swim (2026-12-23), by steering (Nature of
## Code): each heads for a point of the water at its own level and chooses
## another when it is there; those that shoal follow the first of their kind;
## all keep out of each other's way and turn for food. Fish that lie on the
## bottom mostly lie. The body is a chain drawn along behind the head, so it
## bends through a turn, with the tail's beat over it. Visual only; seeded.

const SIZE := Vector3(2.1, 0.66, 0.70)   ## the water, from the middle of its floor (metres)
const LINKS := 13
const SHOALS := 10.0                     ## species that shoal at least this much keep together
const PELLET_S := 14.0                   ## uneaten food lies this long
const SINK := 0.05                       ## metres per second

var fish: Array[Dictionary] = []
var food: Array[Dictionary] = []         ## {pos, age}
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 7) -> void:
	_rng.seed = seed_value


## The save's tank ({species_id, length_cm}); a fish that was there already
## swims on, a new one drops in from the surface.
func set_fish(tank: Array, dropped := false) -> void:
	var old := fish.duplicate()
	fish.clear()
	for f: Dictionary in tank:
		var kept := {}
		for o: Dictionary in old:
			if o["species_id"] == String(f["species_id"]) and is_equal_approx(o["length"], float(f["length_cm"]) / 100.0):
				kept = o
				break
		if kept.is_empty():
			kept = _hatch(String(f["species_id"]), float(f["length_cm"]) / 100.0, dropped)
		else:
			old.erase(kept)
		fish.append(kept)


func _hatch(species_id: String, length: float, dropped: bool) -> Dictionary:
	var sp := Db.record("species", species_id)
	var look: Dictionary = FishModel.looks()["species"].get(species_id, {})
	var tank: Array = look.get("tank", [0.5, 0])
	var f := {"species_id": species_id, "length": length, "level": float(tank[0]), "rests": int(tank[1]) == 1,
		"shoals": float(sp.get("schooling", 8)) >= SHOALS, "cruise": lerpf(0.05, 0.16, clampf(float(sp.get("speed", 10)) / 20.0, 0.0, 1.0)),
		"deep": float(look.get("depth", 0.25)) * length * 0.5, "yaw": _rng.randf() * TAU, "pitch": 0.0, "turn": 0.0, "speed": 0.05,
		"beat": _rng.randf() * TAU, "gape": 0.0, "wait": 0.0, "target": Vector3.ZERO}
	f["pos"] = _place(f)
	if dropped:
		f["pos"].y = SIZE.y - 0.02
	f["target"] = _place(f)
	var chain := PackedVector3Array()
	for i in LINKS:
		chain.append((f["pos"] as Vector3) - _heading(f) * length * float(i) / float(LINKS - 1))
	f["chain"] = chain
	return f


## Food falls on the water over a point of the tank.
func feed(x: float, pellets: int = 7) -> void:
	for i in pellets:
		food.append({"pos": Vector3(clampf(x + _rng.randf_range(-0.14, 0.14), -SIZE.x * 0.45, SIZE.x * 0.45), SIZE.y - _rng.randf() * 0.05, _rng.randf_range(-0.2, 0.2)), "age": 0.0})


## A point a fish keeps to: anywhere along the tank, about its own level.
func _place(f: Dictionary) -> Vector3:
	var half := SIZE * 0.5
	var y := lerpf(_floor(f), SIZE.y - 0.08, clampf(float(f["level"]) + _rng.randf_range(-0.16, 0.16), 0.0, 1.0))
	if f["rests"]:
		y = _floor(f)
	return Vector3(_rng.randf_range(-half.x + 0.12, half.x - 0.12), y, _rng.randf_range(-half.z + 0.10, half.z - 0.10))


func _floor(f: Dictionary) -> float:
	return 0.05 + float(f["deep"])


static func _heading(f: Dictionary) -> Vector3:
	return Vector3(cos(f["yaw"]) * cos(f["pitch"]), sin(f["pitch"]), sin(f["yaw"]) * cos(f["pitch"]))


func step(delta: float) -> void:
	var left := minf(delta, 0.25)
	while left > 0.0:
		_step(minf(left, 0.034))
		left -= 0.034


func _step(dt: float) -> void:
	for i in range(food.size() - 1, -1, -1):
		var p: Dictionary = food[i]
		p["age"] = float(p["age"]) + dt
		p["pos"].y = maxf(float(p["pos"].y) - SINK * dt, 0.045)
		if float(p["age"]) > PELLET_S:
			food.remove_at(i)
	for i in fish.size():
		_swim(i, dt)


func _swim(i: int, dt: float) -> void:
	var f: Dictionary = fish[i]
	var pos: Vector3 = f["pos"]
	var length := float(f["length"])
	var wish := float(f["cruise"]) + length * 0.12
	var target: Vector3 = f["target"]
	var meal := _nearest_food(pos)
	f["wait"] = float(f["wait"]) - dt
	f["gape"] = maxf(float(f["gape"]) - dt * 2.5, 0.0)
	if meal >= 0:
		target = food[meal]["pos"]
		wish *= 2.6
		if pos.distance_to(target) < 0.035 + length * 0.06:
			food.remove_at(meal)
			f["gape"] = 0.5
	elif f["rests"]:
		if pos.distance_to(target) < 0.08:
			wish = 0.0
			if float(f["wait"]) < -float(f["length"]) * 40.0:
				f["wait"] = _rng.randf_range(6.0, 22.0)
				f["target"] = _place(f)
		elif float(f["wait"]) > 0.0:
			wish = 0.0
	else:
		var ahead := _leader(i)
		if ahead >= 0:
			var lead: Dictionary = fish[ahead]
			target = (lead["pos"] as Vector3) - _heading(lead) * (0.10 + float(lead["length"]) * 0.6) + Vector3(0.0, 0.05 * sin(float(i) * 2.4), 0.11 * cos(float(i) * 1.7))
			wish = lerpf(wish * 0.55, wish * 1.7, clampf(pos.distance_to(target) / 0.5, 0.0, 1.0))
		elif pos.distance_to(target) < 0.12 or float(f["wait"]) <= 0.0:
			f["wait"] = _rng.randf_range(5.0, 12.0)
			f["target"] = _place(f)
			target = f["target"]
	# Out of each other's way, up or down first.
	var away := Vector3.ZERO
	for j in fish.size():
		if j != i:
			var d := pos - (fish[j]["pos"] as Vector3)
			var near := 0.06 + 0.4 * (length + float(fish[j]["length"]))
			if d.length() < near and d.length() > 0.001:
				away += d.normalized() * (1.0 - d.length() / near)
	var to := (target - pos).normalized() + away * Vector3(0.8, 1.0, 0.8)
	var flat := Vector2(to.x, to.z).length()
	var err := angle_difference(float(f["yaw"]), atan2(to.z, to.x)) if flat > 0.05 else 0.0
	if wish <= 0.0:
		err = 0.0
	var turn := clampf(err * 2.6, -2.4, 2.4)
	f["turn"] = lerpf(f["turn"], turn, 1.0 - exp(-5.0 * dt))
	f["yaw"] = wrapf(float(f["yaw"]) + float(f["turn"]) * dt, -PI, PI)
	var up := clampf(atan2(to.y, maxf(flat, 0.2)), -0.5, 0.5) if wish > 0.0 else 0.0
	f["pitch"] = lerpf(f["pitch"], up, 1.0 - exp(-2.2 * dt))
	wish *= clampf(cos(err), 0.3, 1.0)
	f["speed"] = lerpf(f["speed"], wish, 1.0 - exp(-2.0 * dt))
	pos += _heading(f) * float(f["speed"]) * dt
	var half := SIZE * 0.5
	pos = Vector3(clampf(pos.x, -half.x + 0.03, half.x - 0.03), clampf(pos.y, _floor(f), SIZE.y - 0.05), clampf(pos.z, -half.z + 0.05, half.z - 0.05))
	f["pos"] = pos
	f["beat"] = float(f["beat"]) + dt * TAU * (0.35 + float(f["speed"]) / maxf(length, 0.08) * 1.5)
	_draw_along(f)


## The body follows the head: each link is pulled to its length from the one
## before, leaning towards straight, so it takes the turn's curve.
func _draw_along(f: Dictionary) -> void:
	var chain: PackedVector3Array = f["chain"]
	var link := float(f["length"]) / float(LINKS - 1)
	chain[0] = f["pos"]
	var dir := -_heading(f)
	for k in range(1, LINKS):
		var to := chain[k] - chain[k - 1]
		to = to.normalized() if to.length() > 0.0001 else dir
		dir = dir.lerp(to, 0.72).normalized()
		chain[k] = chain[k - 1] + dir * link
	f["chain"] = chain


## The spine Fish3D bends along: the chain with the swimming wave over it.
func spine(i: int) -> PackedVector3Array:
	var f: Dictionary = fish[i]
	var chain: PackedVector3Array = f["chain"]
	var out := PackedVector3Array()
	var effort := clampf(float(f["speed"]) / (float(f["length"]) * 0.9), 0.0, 1.0)
	for k in LINKS:
		var u := float(k) / float(LINKS - 1)
		var along := (chain[mini(k + 1, LINKS - 1)] - chain[maxi(k - 1, 0)]).normalized()
		var side := along.cross(Vector3.UP).normalized()
		out.append(chain[k] + side * sin(float(f["beat"]) - u * 4.6) * (0.012 + 0.055 * u * u) * float(f["length"]) * (0.25 + 0.75 * effort))
	return out


func _nearest_food(pos: Vector3) -> int:
	var best := -1
	var best_d := 1.4
	for i in food.size():
		var d := pos.distance_to(food[i]["pos"])
		if d < best_d:
			best_d = d
			best = i
	return best


## The fish this one shoals behind: the first of its kind, -1 for none.
func _leader(i: int) -> int:
	if fish[i]["shoals"]:
		for j in i:
			if fish[j]["species_id"] == fish[i]["species_id"]:
				return j
	return -1
