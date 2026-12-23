class_name Hut
extends RefCounted
## The angler's hut (2026-12-23, approved by the owner): the tank and which
## fish may go in it, and the records its wall shows. What the save keeps is hut.tank, a list of {species_id,
## length_cm, date} (data_model.md 5.7.7 and 12); the records come from the
## catch log, so they need no field. Pure functions over the save.


static func tank(save: Dictionary) -> Array:
	return save["hut"]["tank"]


## How many fish the tank has room for at an angler's level.
static func room(level: int, k: Dictionary) -> int:
	return mini(int(k["TANK_START"]) + floori(level / float(k["TANK_LEVELS_PER_PLACE"])), int(k["TANK_MAX"]))


## Why a fish of the bag (a row of Economy.bag_fish) stays out of the tank:
## "small" (the law sends it back to the sea), "big" (longer than the tank
## suits), "full", or "" when it may go in.
static func refusal(save: Dictionary, row: Dictionary, level: int, k: Dictionary) -> String:
	if row["undersize"]:
		return "small"
	if float(row["length_cm"]) > float(k["TANK_FISH_CM"]):
		return "big"
	if tank(save).size() >= room(level, k):
		return "full"
	return ""


## Moves a fish from the bag into the tank; false, and nothing moved, when it
## may not go in.
static func put_in(save: Dictionary, row: Dictionary, level: int, k: Dictionary) -> bool:
	if refusal(save, row, level, k) != "":
		return false
	var it: Dictionary = Inventory.items(save)[int(row["index"])]
	tank(save).append({"species_id": String(row["species_id"]), "length_cm": float(row["length_cm"]), "date": String((it["meta"] as Dictionary).get("caught_at", ""))})
	Inventory.items(save).remove_at(int(row["index"]))
	return true


## Lets a fish of the tank go into the sea.
static func let_go(save: Dictionary, index: int) -> void:
	tank(save).remove_at(index)


## The records on the wall: the best fish of the catch log, the ones nearest
## to their species' largest first: {species_id, length_cm, weight_kg, medal}.
static func records(save: Dictionary, species_list: Array, count: int, k: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sp: Dictionary in species_list:
		var e: Dictionary = (save["log"] as Dictionary).get(sp["id"], {})
		if not e.is_empty():
			var cm := float(e["best_length_cm"])
			out.append({"species_id": String(sp["id"]), "length_cm": cm, "weight_kg": float(e["best_weight_kg"]),
				"medal": Album.medal_for(sp, cm, k), "share": cm / float(sp["length_max_cm"])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["share"] > b["share"])
	return out.slice(0, count)
