class_name FirstSteps
extends RefCounted
## What the street points a beginner to on the first day fished (2027-01-02):
## one thing at a time, read from the save, nothing new kept. Who just landed
## a first fish was sent back to the water by the arrow, and nobody said who
## would like to see the fish or where it is sold.

const BRING := "bring"   ## a person asked for what is in the bag
const SHOW := "show"     ## a person has something to ask, and nothing was promised yet
const SELL := "sell"     ## fish in the bag that nobody here asked for


## {step, id, pos}, or {} for none: then the arrow shows the water. marks:
## {id: Quests.mark} and people: {id: position} of who stands here now; the
## nearest of several is meant. skipped: the steps already answered this time.
static func next(save: Dictionary, quests: Array, marks: Dictionary, people: Dictionary, shops: Array, species: Array, catalog: Dictionary, from: Vector2, skipped: Array) -> Dictionary:
	if (save["log"] as Dictionary).is_empty() or int(save["days"]["total"]) > 1:
		return {}
	var st := Quests.state(save)
	var steps := {"ready": BRING}
	if (st["active"] as Array).is_empty() and (st["done"] as Array).is_empty():
		steps["offer"] = SHOW
	for mark: String in steps:
		if steps[mark] in skipped:
			continue
		var best := {}
		for id: String in people:
			if marks.get(id, "") == mark and (best.is_empty() or from.distance_to(people[id]) < from.distance_to(best["pos"])):
				best = {"step": steps[mark], "id": id, "pos": people[id]}
		if not best.is_empty():
			return best
	if SELL in skipped or not _spare_fish(save, quests, species, catalog):
		return {}
	for sh: Dictionary in shops:
		if sh["id"] == "fishmonger":
			return {"step": SELL, "id": "fishmonger", "pos": sh["pos"]}
	return {}


## Whether the bag holds a fish the fishmonger buys and no promise wants.
static func _spare_fish(save: Dictionary, quests: Array, species: Array, catalog: Dictionary) -> bool:
	var wanted: Array[int] = []
	for q: Dictionary in quests:
		if Quests.is_active(save, q["id"]) and not Quests.is_event(q):
			for sp: Dictionary in species:
				if sp["id"] == q["need"]["species"]:
					wanted.append_array(Quests.matching(save, q, sp))
	return Economy.bag_fish(save, catalog, species).any(func(row: Dictionary) -> bool:
		return int(row["value"]) > 0 and not row["undersize"] and not int(row["index"]) in wanted)
