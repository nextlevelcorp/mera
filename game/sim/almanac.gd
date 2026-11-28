class_name Almanac
extends RefCounted
## What is running at a place now (proof sprint, 2026-11-28: the buyer panel
## asked for a game that helps real fishing, "which fish are running at my
## spot by season and time, plus the legal sizes"). From the data the game
## already holds, and saying which part is which: the species found there,
## the sea temperature, the legal size, the closed season and the day limit
## are sourced; how likely each fish is this month and at this hour is the
## game's own estimate (its abundance and activity are design fills).
## Pure: no nodes, no randomness.

const SLOTS: Array[String] = ["dawn", "day", "evening", "night"]


## The place's almanac for a month (1-12) and a time-of-day slot.
## {temp_c, temp_sourced, day_limit_kg, official, species: [{species_id,
## name_key, scientific_name, chance, level, best_slot, min_length_cm,
## closed_season, rule_status}]}, the likeliest fish first.
static func today(db: Dictionary, k: Dictionary, spot: Dictionary, month: int, slot: String) -> Dictionary:
	var jur := Regulations.jurisdiction(db, String(spot.get("jurisdiction", "")))
	var temps: Array = spot.get("water_temp_by_month_c", [])
	var fields: Dictionary = (spot.get("provenance", {}) as Dictionary).get("fields", {})
	var out := {
		"temp_c": float(temps[month - 1]) if temps.size() == 12 else NAN,
		"temp_sourced": fields.has("water_temp_by_month_c"),
		"day_limit_kg": float(jur.get("day_limit_kg", 0.0)),
		"official": bool(jur.get("official", false)),
		"species": [],
	}
	var rows: Array[Dictionary] = []
	for entry: Dictionary in spot.get("species", []):
		var sp := _species(db, String(entry["species_id"]))
		if sp.is_empty():
			continue
		var months: Array = entry["abundance_by_month"]
		var activity: Dictionary = sp["activity_by_slot"]
		var best := slot
		for s: String in SLOTS:
			if float(activity.get(s, 0.0)) > float(activity.get(best, 0.0)):
				best = s
		var chance := float(months[month - 1]) * float(activity.get(slot, 0.0))
		var rule := Regulations.rule(db, String(spot.get("jurisdiction", "")), String(sp["id"]))
		rows.append({
			"species_id": String(sp["id"]), "name_key": String(sp["name_key"]), "scientific_name": String(sp.get("scientific_name", "")),
			"chance": chance, "level": level(k, chance), "best_slot": best,
			"min_length_cm": float(rule.get("min_length_cm", 0.0)), "closed_season": String(rule.get("closed_season", "")),
			"rule_status": String(rule.get("status", "")),
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["chance"]) > float(b["chance"]))
	out["species"] = rows
	return out


## "good", "some", "few" or "out" (out of season) for a chance 0..1.
static func level(k: Dictionary, chance: float) -> String:
	if chance >= float(k["ALMANAC_GOOD"]):
		return "good"
	if chance >= float(k["ALMANAC_SOME"]):
		return "some"
	if chance >= float(k["ALMANAC_FEW"]):
		return "few"
	return "out"


static func _species(db: Dictionary, id: String) -> Dictionary:
	for s: Dictionary in db.get("species", []):
		if s["id"] == id:
			return s
	return {}
