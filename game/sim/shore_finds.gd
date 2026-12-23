class_name ShoreFinds
extends RefCounted
## What the sea leaves by the water each day (2026-12-23): a few small things
## in every street, somewhere new tomorrow, to be picked up by walking over
## them. Where and what follow from the place and the date, so everybody
## finds the same ones. Kinds and coins are design fills (FIND_* in
## constants.json); a bottle holds no coins but a note on today's fish.
## The save keeps the day's taken ones and how many of each kind there are in
## all, which fill the hut's shelf: {day, taken: {area id: [index]}, counts}.
## Pure: no nodes, seeded.

const KINDS: Array[String] = ["sea_glass", "shell", "float", "coin", "bottle"]
const GROUND: Array[String] = ["plaza", "walkway", "pier", "beach", "rocks"]


## The day's finds in an area for a date ({year, month, day}): [{pos, kind}].
static func today(area: WorldArea, date: Dictionary, k: Dictionary) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d-%d-%d" % [area.id, date["year"], date["month"], date["day"]])
	var out: Array[Dictionary] = []
	for _try in 600:
		if out.size() >= int(k["FINDS_PER_DAY"]):
			break
		var p := Vector2(rng.randf_range(2.0, area.size_m.x - 2.0), rng.randf_range(2.0, area.size_m.y - 2.0))
		if fits(area, p) and out.all(func(f: Dictionary) -> bool: return p.distance_to(f["pos"]) >= float(k["FINDS_APART_M"])):
			out.append({"pos": p, "kind": KINDS[rng.randi() % KINDS.size()]})
	return out


## By the water, on open ground, and clear of what the player does there.
static func fits(area: WorldArea, p: Vector2) -> bool:
	if area.player_blocked_at(p, 0.6) or not area.ground_at(p) in GROUND:
		return false
	for places: Array in [area.markers, area.shops, area.ways]:
		for m: Dictionary in places:
			if p.distance_to(m["pos"]) < 2.5:
				return false
	return [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN].any(func(d: Vector2) -> bool: return area.ground_at(p + d * 2.4) == "water")


## Which of the finds lies within reach of a point, -1 for none; `taken`
## holds the indices picked up already.
static func in_reach(finds: Array[Dictionary], taken: Array, p: Vector2, reach_m: float) -> int:
	for i in finds.size():
		if not i in taken and p.distance_to(finds[i]["pos"]) <= reach_m:
			return i
	return -1


## The save's finds before the first one.
static func none() -> Dictionary:
	return {"day": "", "taken": {}, "counts": {}}


## The indices of a day's finds taken in an area. date: "YYYY-MM-DD".
static func taken(save: Dictionary, area_id: String, date: String) -> Array[int]:
	var out: Array[int] = []
	var f: Dictionary = save["finds"]
	if String(f["day"]) == date:
		for i: Variant in (f["taken"] as Dictionary).get(area_id, []):
			out.append(int(i))
	return out


## Picks one up: gone for the day, and one more of its kind on the shelf.
static func take(save: Dictionary, area_id: String, date: String, index: int, kind: String) -> void:
	var f: Dictionary = save["finds"]
	var here := taken(save, area_id, date)
	if String(f["day"]) != date:
		f["day"] = date
		f["taken"] = {}
	here.append(index)
	f["taken"][area_id] = here
	f["counts"][kind] = count(save, kind) + 1


static func count(save: Dictionary, kind: String) -> int:
	return int((save["finds"]["counts"] as Dictionary).get(kind, 0))


static func coins(kind: String, k: Dictionary) -> int:
	return int((k["FIND_COINS"] as Dictionary).get(kind, 0))
