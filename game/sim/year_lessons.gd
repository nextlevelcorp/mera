class_name YearLessons
extends RefCounted
## The angler's year (2026-12-24, the owner: "the game should teach which
## fish is caught in which season, with which bait, in which place"): one
## fish for every month at a real place (data/year.json), learnt from a
## rowing boat with the water in view (BoatWater). What is done is kept with
## the quests done (Quests.state), so the save has no new field, and a lesson
## counts as a quest does. Pure.

const FILE := "res://data/year.json"
const PEAK := 0.7   ## a lesson's month has at least this share of the fish's best month there


## Returns {"ok", "errors", "year"}.
static func load_year(database: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json(FILE, errors)
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "errors": errors, "year": {}}
	errors.append_array(validate(raw, database))
	return {"ok": errors.is_empty(), "errors": errors, "year": raw}


static func validate(d: Dictionary, database: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if d.get("design_fill") != true and not d.has("source"):
		errors.append("year: needs design_fill or a source")
	var months := {}
	for l: Dictionary in d.get("lessons", []):
		var month := int(l.get("month", 0))
		months[month] = true
		var found := false
		for s: Dictionary in database.get("spot", []):
			for e: Dictionary in s["species"]:
				if s["id"] == l.get("spot_id") and e["species_id"] == l.get("species_id"):
					found = true
					var by_month: Array = e["abundance_by_month"]
					if month >= 1 and month <= 12 and float(by_month[month - 1]) < PEAK * float(by_month.max()):
						errors.append("year: %s is not at its best at %s in month %d" % [l["species_id"], l["spot_id"], month])
		if not found:
			errors.append("year: %s is not found at %s" % [l.get("species_id"), l.get("spot_id")])
	for m in range(1, 13):
		if not months.has(m):
			errors.append("year: no lesson for month %d" % m)
	return errors


static func of_month(year: Dictionary, month: int) -> Dictionary:
	for l: Dictionary in year.get("lessons", []):
		if int(l["month"]) == month:
			return l
	return {}


static func id_of(month: int) -> String:
	return "year_%02d" % month


static func is_done(save: Dictionary, month: int) -> bool:
	return Quests.is_done(save, id_of(month))


static func done_count(save: Dictionary) -> int:
	return range(1, 13).filter(func(m: int) -> bool: return is_done(save, m)).size()


## Marks a month's lesson done and pays for it, once; the twelfth pays for
## the whole year too. Returns what it paid, 0 when it was done before.
static func finish(save: Dictionary, year: Dictionary, month: int, k: Dictionary) -> int:
	if is_done(save, month):
		return 0
	(Quests.state(save)["done"] as Array).append(id_of(month))
	var pay := int(year["reward_money"]) + (int(year["year_money"]) if done_count(save) == 12 else 0)
	Quests.give_reward(save, {"money": pay}, k)
	return pay


## Four things to put on for a lesson, in an order that says nothing: two
## that suit the fish, on two rigs, one it does not eat, and one it eats that
## does not fit its mouth (or a second it does not eat). Baiting.options.
static func offer(database: Dictionary, k: Dictionary, lesson: Dictionary) -> Array[Dictionary]:
	var sp := {}
	for s: Dictionary in database["species"]:
		if s["id"] == lesson["species_id"]:
			sp = s
	var right := Baiting.ways_for(Baiting.best_for(database, k, sp), 2)
	var by := {"": [], "food": [], "size": []}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id_of(int(lesson["month"])))
	for o: Dictionary in Baiting.options(database, SaveGame.fresh()):
		var why := BoatWater.dislikes(k, Baiting.item_of(database, o), sp)
		for r: Dictionary in right:
			if r["item_id"] == o["item_id"] and r["rig"] == o["rig"]:
				by[""].append(o)
		if why != "" and not (by[why] as Array).any(func(x: Dictionary) -> bool: return x["item_id"] == o["item_id"]):
			by[why].append(o)
	var out: Array[Dictionary] = []
	out.assign(by[""])
	for why: String in ["size", "food", "food", "size"]:
		var some: Array = (by[why] as Array).filter(func(o: Dictionary) -> bool: return not out.has(o))
		if out.size() < 4 and not some.is_empty():
			out.append(some[rng.randi_range(0, some.size() - 1)])
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := out[i]
		out[i] = out[j]
		out[j] = held
	return out
