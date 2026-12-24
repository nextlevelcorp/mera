class_name SaveGame
extends RefCounted
## The player's save as plain data (PRD F9, F14; owner decision 15): the catch
## log (first-seen date, count, biggest length and weight per species), the
## last rig and the last standing position, and from version 2 the bag, money
## and session counters, from version 3 the best score of today's water,
## from version 4 the days fished (Streak), from version 5 the wall of
## records: the named big fish, what was heard of them and which were landed
## (Legends), from version 6 the hut's tank (Hut) and what was picked up
## along the shore (ShoreFinds), and from version 7 the fish kept today, for
## the day's limit (DayLimits; data_model.md 12).
## Pure functions: reading and writing the file is SaveFile's job, so the
## migration and record rules are unit-tested headless.

const VERSION := 7

## The languages of the string table, each by its own name.
const LANGUAGES := {"en": "English", "tr": "Türkçe", "es": "Español", "pt": "Português"}

const STATUS_NEW := "new"
const STATUS_OK := "ok"
const STATUS_MIGRATED := "migrated"
const STATUS_RESET := "reset"


static func fresh() -> Dictionary:
	return {
		"version": VERSION, "revision": 0, "log": {}, "last_rig": "lrf", "last_position": "", "settings": default_settings(),
		"inventory": {"items": []}, "money": 0, "stats": default_stats(), "daily": {},
		"days": {"last": "", "streak": 0, "best": 0, "total": 0}, "wall": {"legends": {}},
		"hut": {"tank": []}, "finds": ShoreFinds.none(), "day_catch": [],
	}


## Counters over every session (version 2).
static func default_stats() -> Dictionary:
	return {"casts": 0, "fish_landed": 0, "fish_lost": 0, "lures_lost": 0, "play_s": 0}


## Player settings kept on the phone only. volume 0..1 (sound), motion_sens
## 0.5..2 (1 = default thresholds), motion_flip (reverse the motion direction
## relative to what the browser's platform needs), home (the shore the
## title starts from, Homes; "" until the player chooses one), language (one
## of LANGUAGES; "" for the phone's own), angler (who the player is,
## AnglerLook; "" for the first).
static func default_settings() -> Dictionary:
	return {"volume": 0.8, "motion_sens": 1.0, "motion_flip": false, "home": "", "language": "", "angler": ""}


## The settings of a save with defaults filled in and values clamped, so an
## older save (no settings) or a hand-edited one still gives usable values.
static func settings_of(save: Dictionary) -> Dictionary:
	var out := default_settings()
	var raw: Variant = save.get("settings")
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var r: Dictionary = raw
	if typeof(r.get("volume")) in [TYPE_INT, TYPE_FLOAT]:
		out["volume"] = clampf(float(r["volume"]), 0.0, 1.0)
	if typeof(r.get("motion_sens")) in [TYPE_INT, TYPE_FLOAT]:
		out["motion_sens"] = clampf(float(r["motion_sens"]), 0.5, 2.0)
	if typeof(r.get("motion_flip")) == TYPE_BOOL:
		out["motion_flip"] = r["motion_flip"]
	if typeof(r.get("home")) == TYPE_STRING:
		out["home"] = r["home"]
	if typeof(r.get("language")) == TYPE_STRING and LANGUAGES.has(r["language"]):
		out["language"] = r["language"]
	if typeof(r.get("angler")) == TYPE_STRING:
		out["angler"] = r["angler"]
	return out


static func set_setting(save: Dictionary, key: String, value: Variant) -> void:
	var s := settings_of(save)
	if s.has(key):
		s[key] = value
	save["settings"] = settings_of({"settings": s})


## data: whatever was parsed from the file (null when there is no file).
## Returns {"save": Dictionary, "status": one of STATUS_*}. Never fails: an
## unreadable or newer save is replaced by a fresh one and reported as reset.
static func from_data(data: Variant) -> Dictionary:
	if data == null:
		return {"save": fresh(), "status": STATUS_NEW}
	if typeof(data) != TYPE_DICTIONARY:
		return {"save": fresh(), "status": STATUS_RESET}
	var d: Dictionary = data
	var version := int(d.get("version", 0)) if typeof(d.get("version", 0)) in [TYPE_INT, TYPE_FLOAT] else -1
	if version < 0 or version > VERSION:
		return {"save": fresh(), "status": STATUS_RESET}
	var status := STATUS_OK
	if version < VERSION:
		d = _migrate(d, version)
		status = STATUS_MIGRATED
	if not is_valid(d):
		return {"save": fresh(), "status": STATUS_RESET}
	return {"save": d, "status": status}


static func is_valid(d: Dictionary) -> bool:
	if int(d.get("version", -1)) != VERSION:
		return false
	if typeof(d.get("log")) != TYPE_DICTIONARY:
		return false
	if typeof(d.get("last_rig")) != TYPE_STRING or typeof(d.get("last_position")) != TYPE_STRING:
		return false
	var inv: Variant = d.get("inventory")
	if typeof(inv) != TYPE_DICTIONARY or typeof((inv as Dictionary).get("items")) != TYPE_ARRAY:
		return false
	for it: Variant in inv["items"]:
		if typeof(it) != TYPE_DICTIONARY or typeof((it as Dictionary).get("id")) != TYPE_STRING or not (it as Dictionary).has("count") or typeof((it as Dictionary).get("meta")) != TYPE_DICTIONARY:
			return false
	if typeof(d.get("money")) not in [TYPE_INT, TYPE_FLOAT] or typeof(d.get("stats")) != TYPE_DICTIONARY:
		return false
	if typeof(d.get("daily")) != TYPE_DICTIONARY or typeof(d.get("days")) != TYPE_DICTIONARY:
		return false
	if typeof(d.get("wall")) != TYPE_DICTIONARY or typeof((d["wall"] as Dictionary).get("legends")) != TYPE_DICTIONARY:
		return false
	for id: Variant in d["wall"]["legends"]:
		var fish: Variant = d["wall"]["legends"][id]
		if typeof(fish) != TYPE_DICTIONARY or typeof((fish as Dictionary).get("heard")) != TYPE_ARRAY or typeof((fish as Dictionary).get("caught")) != TYPE_DICTIONARY:
			return false
	if typeof(d.get("hut")) != TYPE_DICTIONARY or typeof((d["hut"] as Dictionary).get("tank")) != TYPE_ARRAY:
		return false
	for f: Variant in d["hut"]["tank"]:
		if typeof(f) != TYPE_DICTIONARY or typeof((f as Dictionary).get("species_id")) != TYPE_STRING or not (f as Dictionary).has("length_cm"):
			return false
	var finds: Variant = d.get("finds")
	if typeof(finds) != TYPE_DICTIONARY or typeof((finds as Dictionary).get("taken")) != TYPE_DICTIONARY or typeof((finds as Dictionary).get("counts")) != TYPE_DICTIONARY:
		return false
	if typeof(d.get("day_catch")) != TYPE_ARRAY:
		return false
	for f: Variant in d["day_catch"]:
		if typeof(f) != TYPE_DICTIONARY or typeof((f as Dictionary).get("species_id")) != TYPE_STRING or typeof((f as Dictionary).get("position_id")) != TYPE_STRING:
			return false
		for key: String in ["weight_kg", "at_s"]:
			if typeof((f as Dictionary).get(key)) not in [TYPE_INT, TYPE_FLOAT]:
				return false
	for id: Variant in d["log"]:
		var e: Variant = d["log"][id]
		if typeof(e) != TYPE_DICTIONARY:
			return false
		for key: String in ["first_seen", "count", "best_length_cm", "best_weight_kg"]:
			if not (e as Dictionary).has(key):
				return false
	return true


## Adds a landed fish. date: "YYYY-MM-DD" from the caller (the clock is not
## read here). Returns what the result screen announces.
static func record_catch(save: Dictionary, species_id: String, length_cm: float, weight_kg: float, date: String) -> Dictionary:
	var entries: Dictionary = save["log"]
	var first := not entries.has(species_id)
	if first:
		entries[species_id] = {"first_seen": date, "count": 0, "best_length_cm": 0.0, "best_weight_kg": 0.0}
	var e: Dictionary = entries[species_id]
	e["count"] = int(e["count"]) + 1
	var length_record := not first and length_cm > float(e["best_length_cm"])
	var weight_record := not first and weight_kg > float(e["best_weight_kg"])
	e["best_length_cm"] = maxf(float(e["best_length_cm"]), length_cm)
	e["best_weight_kg"] = maxf(float(e["best_weight_kg"]), weight_kg)
	return {"first": first, "length_record": length_record, "weight_record": weight_record}


static func set_rig(save: Dictionary, rig: String, position_id: String) -> void:
	save["last_rig"] = rig
	save["last_position"] = position_id


## Version 0 is the shape before the version field existed (a bare log). It
## never shipped; the step is here so the migration path is exercised by tests
## before the first real change to the save format.
static func _migrate(d: Dictionary, from_version: int) -> Dictionary:
	var out := d.duplicate(true)
	if from_version == 0:
		var old_log: Variant = out.get("log", {})
		out = fresh()
		if typeof(old_log) == TYPE_DICTIONARY:
			out["log"] = old_log
		if typeof(d.get("last_rig")) == TYPE_STRING:
			out["last_rig"] = d["last_rig"]
		if typeof(d.get("last_position")) == TYPE_STRING:
			out["last_position"] = d["last_position"]
	# Version 1 to 2 (2026-11-17): the bag, money and session counters.
	if not out.has("inventory"):
		out["inventory"] = {"items": []}
	if not out.has("money"):
		out["money"] = 0
	if not out.has("stats"):
		out["stats"] = default_stats()
	if not out.has("revision"):
		out["revision"] = 0
	# Version 2 to 3 (2026-12-13): the best score of today's water.
	if typeof(out.get("daily")) != TYPE_DICTIONARY:
		out["daily"] = {}
	# Version 3 to 4 (2026-12-19): the days fished, starting from none.
	if typeof(out.get("days")) != TYPE_DICTIONARY:
		out["days"] = {"last": "", "streak": 0, "best": 0, "total": 0}
	# Version 4 to 5 (2026-12-23): the wall of records, empty.
	if typeof(out.get("wall")) != TYPE_DICTIONARY:
		out["wall"] = {"legends": {}}
	# Version 5 to 6 (2026-12-23): the hut's tank and the finds, none yet.
	if typeof(out.get("hut")) != TYPE_DICTIONARY:
		out["hut"] = {"tank": []}
	if typeof(out.get("finds")) != TYPE_DICTIONARY:
		out["finds"] = ShoreFinds.none()
	# Version 6 to 7 (2026-12-24): the fish kept today, none known.
	if not out.has("day_catch"):
		out["day_catch"] = []
	out["version"] = VERSION
	return out


## Moves a finished session (Game's FishingResult) into the save: kept fish
## go to the bag and count for the day's limit, the counters rise. date:
## "YYYY-MM-DD" from the caller.
static func apply_result(save: Dictionary, result: Dictionary, date: String) -> void:
	var stats: Dictionary = save["stats"]
	for c: Dictionary in result["catches"]:
		if c.get("kept", false):
			Inventory.add_fish(save, c["species_id"], float(c["length_cm"]), float(c["weight_kg"]), date)
			if c.has("at_s"):
				save["day_catch"].append({"species_id": c["species_id"], "weight_kg": c["weight_kg"], "at_s": c["at_s"], "position_id": c["position_id"]})
	stats["casts"] = int(stats["casts"]) + int(result["casts"])
	stats["fish_landed"] = int(stats["fish_landed"]) + (result["catches"] as Array).size()
	stats["lures_lost"] = int(stats["lures_lost"]) + (result["lost"] as Array).size()
	# A fight is one event; the catches hold a sabiki's extra fish too. From
	# zero up: a save from before 2026-12-24 can hold a negative count.
	var lost := (result["events"] as Array).filter(func(e: Dictionary) -> bool: return e["type"] != FightSim.OUTCOME_LANDED)
	stats["fish_lost"] = maxi(int(stats["fish_lost"]), 0) + lost.size()
	stats["play_s"] = int(stats["play_s"]) + int(float(result["time_s"]))


## Keeps the best score of a day's water ({score_g, best_mm}, Challenge.score)
## for that date only: another date replaces it. Returns whether it is a new
## best (the first score of a date counts as one; an empty bag never does).
static func record_daily(save: Dictionary, date: String, score: Dictionary) -> bool:
	var d: Dictionary = save.get("daily", {})
	if int(score["score_g"]) <= 0:
		return false
	if String(d.get("date", "")) == date and Challenge.verdict(score, d) != "win":
		return false
	save["daily"] = {"date": date, "score_g": int(score["score_g"]), "best_mm": int(score["best_mm"])}
	return true


## Today's best ({score_g, best_mm}) or {} when there is none for that date.
static func daily_best(save: Dictionary, date: String) -> Dictionary:
	var d: Variant = save.get("daily")
	if typeof(d) != TYPE_DICTIONARY or String((d as Dictionary).get("date", "")) != date:
		return {}
	return d
