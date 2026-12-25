class_name Mastery
extends RefCounted
## The mastery progression (roadmap R22, owner decision D8): goals that become
## badges, the next goal to show, and what the angler's level (AnglerLevel)
## opens. Everything is
## read from what the save already keeps (the catch log with counts and best
## lengths, the counters, the skills' experience, the quests done), so this
## adds no save data. No timers, no energy, nothing lost. Pure; the goals are
## design fills in game/data/goals.json, the unlocks in game/data/unlocks.json.

const FILE := "res://data/goals.json"
const KINDS: Array[String] = ["fish_landed", "species_caught", "species_count", "record_length", "skill_level", "quests_done", "casts", "spot_species", "days_fished", "lessons_done", "legends_landed", "story_steps"]


## Reads and checks the goals. Returns {"ok", "errors", "goals"}.
static func load_goals(database: Dictionary) -> Dictionary:
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return {"ok": false, "errors": ["cannot open %s" % FILE], "goals": []}
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "errors": ["%s is not a JSON object" % FILE], "goals": []}
	return validate(d, database)


static func validate(d: Dictionary, database: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if d.get("design_fill") != true and not d.has("source"):
		errors.append("goals: needs design_fill or a source")
	var species := {}
	for s: Dictionary in database.get("species", []):
		species[s["id"]] = s
	var spots := {}
	for s: Dictionary in database.get("spot", []):
		spots[s["id"]] = s
	var seen := {}
	for g: Dictionary in d.get("goals", []):
		var id := String(g.get("id", ""))
		if id == "" or seen.has(id):
			errors.append("goal id missing or repeated: %s" % id)
		seen[id] = true
		if not String(g.get("kind", "")) in KINDS:
			errors.append("%s: unknown kind %s" % [id, g.get("kind")])
		if typeof(g.get("target")) not in [TYPE_INT, TYPE_FLOAT] or float(g["target"]) <= 0.0:
			errors.append("%s: target must be above 0" % id)
		if g.get("kind") in ["species_count", "record_length"]:
			if not species.has(g.get("species", "")):
				errors.append("%s: unknown species %s" % [id, g.get("species")])
			elif g["kind"] == "record_length" and float(g["target"]) > float(species[g["species"]]["length_max_cm"]):
				errors.append("%s: record target above the species' sourced length range" % id)
		if g.get("kind") == "skill_level" and not String(g.get("skill", "")) in Progress.SKILLS:
			errors.append("%s: unknown skill %s" % [id, g.get("skill")])
		if g.get("kind") == "spot_species":
			var living: Array = (spots.get(g.get("spot", ""), {}) as Dictionary).get("species", [])
			if living.size() < int(g.get("target", 0)):
				errors.append("%s: %s has %d species" % [id, g.get("spot"), living.size()])
			g["of"] = living.map(func(e: Dictionary) -> String: return e["species_id"])   # what progress counts
	return {"ok": errors.is_empty(), "errors": errors, "goals": d.get("goals", [])}


## How far the player is on one goal: {"value", "target", "done"}.
static func progress(goal: Dictionary, save: Dictionary, k: Dictionary) -> Dictionary:
	var log: Dictionary = save.get("log", {})
	var value := 0.0
	match String(goal["kind"]):
		"fish_landed":
			value = float((save.get("stats", {}) as Dictionary).get("fish_landed", 0))
		"species_caught":
			value = float(log.size())
		"species_count":
			value = float((log.get(goal["species"], {}) as Dictionary).get("count", 0))
		"record_length":
			value = float((log.get(goal["species"], {}) as Dictionary).get("best_length_cm", 0.0))
		"skill_level":
			value = float(Progress.level(k, Progress.xp(save, String(goal["skill"]))))
		"quests_done":
			value = float(((save.get("quests", {}) as Dictionary).get("done", []) as Array).size())
		"casts":
			value = float((save.get("stats", {}) as Dictionary).get("casts", 0))
		"spot_species":
			value = float((goal["of"] as Array).filter(func(id: String) -> bool: return log.has(id)).size())
		"days_fished":
			value = float(Streak.of(save)["total"])
		"lessons_done":
			value = float(YearLessons.done_count(save))
		"legends_landed":
			value = float(AnglerLevel.legends_landed(save))
		"story_steps":
			value = float(Story.done_count(save, k))
	var target := float(goal["target"])
	return {"value": value, "target": target, "done": value >= target}


## The ids of the goals reached, in the goals' order: the badges.
static func badges(goals: Array, save: Dictionary, k: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for g: Dictionary in goals:
		if progress(g, save, k)["done"]:
			out.append(String(g["id"]))
	return out


## The goal to show next: of those not reached, the nearest to done (by
## share of the target), the earlier one on a tie. Empty when all are done.
## spot: the place the angler is at, whose own goals come before another
## shore's or a fish that does not live there or is away now (away:
## Almanac.away); without it every goal counts.
static func next_goal(goals: Array, save: Dictionary, k: Dictionary, spot: Dictionary = {}, away: Array[String] = []) -> Dictionary:
	var best := {}
	var best_share := -3.0
	for g: Dictionary in goals:
		var p := progress(g, save, k)
		if p["done"]:
			continue
		var share := share_of(g, p)
		if not spot.is_empty() and not _is_here(g, spot, away):
			share -= 2.0   # below every goal of this place
		if share > best_share:
			best_share = share
			best = g
	return best


static func _is_here(goal: Dictionary, spot: Dictionary, away: Array[String]) -> bool:
	if goal["kind"] == "spot_species":
		return goal["spot"] == spot["id"]
	if not goal.has("species"):
		return true
	return not away.has(goal["species"]) and (spot["species"] as Array).any(func(e: Dictionary) -> bool: return e["species_id"] == goal["species"])


## How far along a goal is, 0..1. Skills start at level 1, so a skill goal
## counts from there: (level - 1) / (target - 1).
static func share_of(goal: Dictionary, p: Dictionary) -> float:
	var v := float(p["value"])
	var t := float(p["target"])
	if goal["kind"] == "skill_level":
		return clampf((v - 1.0) / maxf(t - 1.0, 1.0), 0.0, 1.0)
	return clampf(v / t, 0.0, 1.0)


## The badges in after that were not in before (what to announce).
static func earned(before: Array, after: Array) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in after:
		if not before.has(id):
			out.append(String(id))
	return out


# ------------------------------------------------------------------ unlocks

const UNLOCKS_FILE := "res://data/unlocks.json"
const UNLOCK_KINDS: Array[String] = ["rig", "bait", "lure", "gear", "boat"]


## Reads and checks what opens with the angler's level. Returns {"ok", "errors", "unlocks"}.
static func load_unlocks(k: Dictionary) -> Dictionary:
	var f := FileAccess.open(UNLOCKS_FILE, FileAccess.READ)
	if f == null:
		return {"ok": false, "errors": ["cannot open %s" % UNLOCKS_FILE], "unlocks": []}
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "errors": ["%s is not a JSON object" % UNLOCKS_FILE], "unlocks": []}
	var errors: Array[String] = []
	if d.get("design_fill") != true and not d.has("source"):
		errors.append("unlocks: needs design_fill or a source")
	for u: Dictionary in d.get("unlocks", []):
		if not String(u.get("kind", "")) in UNLOCK_KINDS:
			errors.append("%s: unknown kind %s" % [u.get("id"), u.get("kind")])
		if typeof(u.get("level")) not in [TYPE_INT, TYPE_FLOAT] or int(u["level"]) < 2 or int(u["level"]) > int(k["LEVEL_MAX"]):
			errors.append("%s: level must be 2..LEVEL_MAX" % u.get("id"))
	return {"ok": errors.is_empty(), "errors": errors, "unlocks": d.get("unlocks", [])}


## The unlock entry for a rig, bait, lure or the boat, or empty when it is open from the start.
static func unlock_for(unlocks: Array, kind: String, target: String) -> Dictionary:
	for u: Dictionary in unlocks:
		if u["kind"] == kind and u["target"] == target:
			return u
	return {}


## True when the angler's level opens this rig, bait, lure or the boat.
static func is_open(unlocks: Array, goals: Array, save: Dictionary, k: Dictionary, kind: String, target: String) -> bool:
	var u := unlock_for(unlocks, kind, target)
	return u.is_empty() or AnglerLevel.level_of(save, goals, k) >= int(u["level"])


## The next thing to open (the lowest level not reached), or empty.
static func next_unlock(unlocks: Array, goals: Array, save: Dictionary, k: Dictionary) -> Dictionary:
	var n := AnglerLevel.level_of(save, goals, k)
	var best := {}
	for u: Dictionary in unlocks:
		if int(u["level"]) > n and (best.is_empty() or int(u["level"]) < int(best["level"])):
			best = u
	return best


## What levels from+1..to open (the unlocks listed in that range).
static func opened_between(unlocks: Array, from: int, to: int) -> Array:
	var out: Array = []
	for u: Dictionary in unlocks:
		if int(u["level"]) > from and int(u["level"]) <= to:
			out.append(u)
	return out
