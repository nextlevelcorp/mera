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


## The place's almanac for a month (1-12), a time-of-day slot and a weather.
## {temp_c, temp_sourced, official, species: [{species_id,
## name_key, scientific_name, chance, level, best_slot, min_length_cm,
## closed_season, rule_status, day_limits: those that name the species}]}, the
## likeliest fish first.
static func today(db: Dictionary, k: Dictionary, spot: Dictionary, month: int, slot: String, weather := "clear") -> Dictionary:
	var jur := Regulations.jurisdiction(db, String(spot.get("jurisdiction", "")))
	var temps: Array = spot.get("water_temp_by_month_c", [])
	var fields: Dictionary = (spot.get("provenance", {}) as Dictionary).get("fields", {})
	var out := {
		"temp_c": float(temps[month - 1]) if temps.size() == 12 else NAN,
		"temp_sourced": fields.has("water_temp_by_month_c"),
		"official": bool(jur.get("official", false)),
		"species": [],
	}
	var rows: Array[Dictionary] = []
	var sky := {"slot": slot, "weather": weather}
	for entry: Dictionary in spot.get("species", []):
		var sp := _species(db, String(entry["species_id"]))
		if sp.is_empty():
			continue
		var activity: Dictionary = sp["activity_by_slot"]
		var best := slot
		for s: String in SLOTS:
			if float(activity.get(s, 0.0)) > float(activity.get(best, 0.0)):
				best = s
		var chance := chance_of(k, entry, sp, month, sky)
		var rule := Regulations.rule(db, String(spot.get("jurisdiction", "")), String(sp["id"]))
		rows.append({
			"species_id": String(sp["id"]), "name_key": String(sp["name_key"]), "scientific_name": String(sp.get("scientific_name", "")),
			"chance": chance, "level": level(k, chance), "best_slot": best,
			"min_length_cm": float(rule.get("min_length_cm", 0.0)), "closed_season": String(rule.get("closed_season", "")),
			"rule_status": String(rule.get("status", "")),
			"day_limits": DayLimits.on(db, String(spot.get("jurisdiction", "")), String(sp["id"])).filter(func(l: Dictionary) -> bool: return l.has("count")),
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["chance"]) > float(b["chance"]))
	out["species"] = rows
	return out


## How likely a species of a place is in a month under a sky ({slot, weather}):
## its abundance there that month, times how much it feeds then.
static func chance_of(k: Dictionary, entry: Dictionary, sp: Dictionary, month: int, sky: Dictionary) -> float:
	var effect := Weather.effect(k, sky)
	return float(entry["abundance_by_month"][month - 1]) * Weather.activity(sp, sky, float(effect["dull"])) * Weather.rough_factor(CatchModel.n(float(sp["aggression"])), float(effect["rough"]))


## The guide's year at a time of day under a clear sky, twelve of
## {share 0..1, level, closed}: how likely the species is each month (1.0 is
## twice "likely now"), and whether its closed season covers the month's
## middle. species_id "": how many of the place's species are about.
static func year(db: Dictionary, k: Dictionary, spot: Dictionary, slot: String, species_id := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in range(1, 13):
		out.append(_moment(db, k, spot, m, slot, species_id))
	return out


## The same for the times of day of one month: {slot: {share, level, closed}}.
static func day(db: Dictionary, k: Dictionary, spot: Dictionary, month: int, species_id := "") -> Dictionary:
	var out := {}
	for s: String in SLOTS:
		out[s] = _moment(db, k, spot, month, s, species_id)
	return out


static func _moment(db: Dictionary, k: Dictionary, spot: Dictionary, month: int, slot: String, species_id: String) -> Dictionary:
	var sky := {"slot": slot, "weather": "clear"}
	var about := 0
	var kinds := 0
	for entry: Dictionary in spot.get("species", []):
		var sp := _species(db, String(entry["species_id"]))
		if sp.is_empty():
			continue
		var chance := chance_of(k, entry, sp, month, sky)
		if sp["id"] == species_id:
			var rule := Regulations.rule(db, String(spot.get("jurisdiction", "")), species_id)
			return {"share": 0.0 if level(k, chance) == "out" else clampf(chance / (2.0 * float(k["ALMANAC_GOOD"])), 0.0, 1.0), "level": level(k, chance),
				"closed": is_closed(closed_dates(String(rule.get("closed_season", ""))), 15, month)}
		kinds += 1
		if chance >= float(k["ALMANAC_SOME"]):
			about += 1
	var share := float(about) / maxf(kinds, 1.0)
	return {"share": share, "level": "good" if share >= 0.5 else ("some" if share >= 0.25 else "few"), "closed": false}


## The day's weather by time of day at a place, the slots in the order they
## come from dawn: [{slot, weather}]. date: year, month, day there.
static func forecast(db: Dictionary, k: Dictionary, spot: Dictionary, utc_s: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var now := WorldClock.at(db, k, spot, utc_s)
	var midnight := utc_s - float(int(now["hour"]) * 3600 + int(now["minute"]) * 60)
	for slot: String in SLOTS:
		var at := WorldClock.until(db, k, spot, midnight, slot) if slot != "night" else 22.0 * 3600.0
		out.append({"slot": slot, "weather": String(WorldClock.at(db, k, spot, midnight + at).get("weather", "clear"))})
	return out


const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]


## A closed season as the data writes it ("1 April - 14 August") in numbers:
## [from_day, from_month, to_day, to_month]; empty if it does not read so.
static func closed_dates(text: String) -> Array[int]:
	var ends := text.split("-")
	if ends.size() != 2:
		return []
	var out: Array[int] = []
	for e: String in ends:
		var bits := e.strip_edges().split(" ")
		if bits.size() != 2 or not bits[0].is_valid_int() or not MONTHS.has(bits[1]):
			return []
		out.append_array([int(bits[0]), MONTHS.find(bits[1]) + 1])
	return out


## True when a day (day, month) falls inside closed_dates (which may run over
## the new year).
static func is_closed(dates: Array[int], day: int, month: int) -> bool:
	if dates.size() != 4:
		return false
	var at := month * 100 + day
	var from := dates[1] * 100 + dates[0]
	var to := dates[3] * 100 + dates[2]
	return (at >= from and at <= to) if from <= to else (at >= from or at <= to)


## "good", "some", "few" or "out" (out of season) for a chance 0..1.
## A rare fish (rarity at or above RARE_FROM): kept a secret in the log
## until it is caught, and its catch is announced.
static func is_rare(k: Dictionary, species: Dictionary) -> bool:
	return int(species.get("rarity", 0)) >= int(k["RARE_FROM"])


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


## The position with the most water of a place (a boat aside): its picture.
static func deepest(spot: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var most := -1.0
	for p: Dictionary in spot["positions"]:
		var prof: Array = p["depth_profile"]
		var d := float(prof[prof.size() - 1]["depth_m"])
		if not BoatDrift.is_boat(p) and d > most:
			best = p
			most = d
	return best


## The species of a place that do not come there at all in a month, whatever
## the hour: out of season.
static func away(db: Dictionary, k: Dictionary, spot: Dictionary, month: int) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in spot.get("species", []):
		var sp := _species(db, String(entry["species_id"]))
		if not sp.is_empty() and not _comes(k, entry, sp, month):
			out.append(String(sp["id"]))
	return out


## The species no one can be asked to bring from a place on a date: those out
## of season (away) and those that may not be kept then.
static func not_to_bring(db: Dictionary, k: Dictionary, spot: Dictionary, month: int, day: int) -> Array[String]:
	var out := away(db, k, spot, month)
	for entry: Dictionary in spot.get("species", []):
		if not out.has(entry["species_id"]) and DayLimits.closed(db, String(spot.get("jurisdiction", "")), entry["species_id"], day, month):
			out.append(entry["species_id"])
	return out


## The months a species comes to a place, as spans [from, to] (1-12; to
## below from runs over the new year). Empty when it is there all year, or
## never.
static func runs(db: Dictionary, k: Dictionary, spot: Dictionary, species_id: String) -> Array[Array]:
	var out: Array[Array] = []
	var here: Array = (spot.get("species", []) as Array).filter(func(e: Dictionary) -> bool: return e["species_id"] == species_id)
	if here.is_empty():
		return out
	var sp := _species(db, species_id)
	var comes := range(1, 13).map(func(m: int) -> bool: return _comes(k, here[0], sp, m))
	for i in 12:
		if comes[i] and not comes[(i + 11) % 12]:
			var last := i
			while comes[(last + 1) % 12]:
				last += 1
			out.append([i + 1, last % 12 + 1])
	return out


static func _comes(k: Dictionary, entry: Dictionary, sp: Dictionary, month: int) -> bool:
	return SLOTS.any(func(s: String) -> bool: return level(k, chance_of(k, entry, sp, month, {"slot": s, "weather": "clear"})) != "out")
