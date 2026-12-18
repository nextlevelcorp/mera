class_name Album
extends RefCounted
## The collection album (2026-12-18): a medal for every species, read from the
## catch log's best length, so it needs no save field. Bronze for a first
## fish, silver once the best reaches ALBUM_SILVER_SHARE of the way from the
## species' usual smallest to its usual largest length, gold at
## ALBUM_GOLD_SHARE (design fills in constants.json). Lengths are drawn as
## lo + (hi - lo) * u^2 (FightController.draw_length_cm), so a fish reaches
## share s with chance 1 - sqrt(s): about 29% for silver, 8% for gold.

const MEDALS: Array[String] = ["none", "bronze", "silver", "gold"]


## How far a length is from the species' usual smallest (0) to largest (1).
static func share(species: Dictionary, length_cm: float) -> float:
	var lo := float(species["length_min_cm"])
	var hi := float(species["length_max_cm"])
	return clampf((length_cm - lo) / (hi - lo), 0.0, 1.0)


## The medal a best length earns; none for no fish.
static func medal_for(species: Dictionary, length_cm: float, k: Dictionary) -> String:
	if length_cm <= 0.0:
		return "none"
	var s := share(species, length_cm)
	if s >= float(k["ALBUM_GOLD_SHARE"]):
		return "gold"
	if s >= float(k["ALBUM_SILVER_SHARE"]):
		return "silver"
	return "bronze"


## The medal of a species in a save's catch log.
static func medal(species: Dictionary, save: Dictionary, k: Dictionary) -> String:
	var e: Dictionary = (save.get("log", {}) as Dictionary).get(species["id"], {})
	return medal_for(species, float(e.get("best_length_cm", 0.0)), k)


## The length the next medal needs, rounded up to a whole centimetre; 0 at gold.
static func next_cm(species: Dictionary, current: String, k: Dictionary) -> float:
	var lo := float(species["length_min_cm"])
	var hi := float(species["length_max_cm"])
	# A hair below the threshold before rounding, so 14.000000001 reads 14.
	match current:
		"bronze":
			return ceilf(lo + (hi - lo) * float(k["ALBUM_SILVER_SHARE"]) - 0.0001)
		"silver":
			return ceilf(lo + (hi - lo) * float(k["ALBUM_GOLD_SHARE"]) - 0.0001)
		"none":
			return 0.0
	return 0.0


## The album's totals over a list of species: {caught, bronze, silver, gold,
## total, percent}. A medal counts once (a gold is not also a silver); the
## percent weighs bronze 1, silver 2 and gold 3 of 3 per species.
static func summary(species_list: Array, save: Dictionary, k: Dictionary) -> Dictionary:
	var out := {"caught": 0, "bronze": 0, "silver": 0, "gold": 0, "total": species_list.size(), "percent": 0}
	var points := 0
	for sp: Dictionary in species_list:
		var m := medal(sp, save, k)
		if m == "none":
			continue
		out["caught"] += 1
		out[m] += 1
		points += MEDALS.find(m)
	if not species_list.is_empty():
		out["percent"] = int(floorf(100.0 * float(points) / float(3 * species_list.size())))
	return out


## A medal a landed fish raised, or "" when it raised none.
static func raised(species: Dictionary, before_cm: float, after_cm: float, k: Dictionary) -> String:
	var a := medal_for(species, before_cm, k)
	var b := medal_for(species, after_cm, k)
	return b if MEDALS.find(b) > MEDALS.find(a) else ""


## The first spot, in the data's order, where a species lives; {} if none.
static func home_spot(spots: Array, species_id: String) -> Dictionary:
	for spot: Dictionary in spots:
		for entry: Dictionary in spot["species"]:
			if entry["species_id"] == species_id:
				return spot
	return {}
