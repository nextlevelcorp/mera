class_name AnglerLevel
extends RefCounted
## The angler's level (2026-12-18): one number that grows with everything
## the angler does, so every trip moves a bar and every few trips something
## opens (data_model.md "Angler level"). It is derived from what the save
## already keeps (skill experience, fish landed, the catch log, quests and
## badges), so it needs no save field and never goes down. The weights and
## the curve are game-design fills in constants.json (LEVEL_*); the rewards
## and titles are in data/levels.json.

const LEVELS_FILE := "res://data/levels.json"
## The parts of the experience, in the order the trip summary lists them.
const PARTS: Array[String] = ["fish", "species", "records", "badges", "quests", "skills", "days", "legends"]


## The experience by part: {fish, species, records, badges, quests, skills,
## days, legends}; days are the days fished (Streak), since 2026-12-19;
## legends the named big fish landed (Legends), since 2026-12-23.
static func parts(save: Dictionary, goals: Array, k: Dictionary) -> Dictionary:
	var log: Dictionary = save.get("log", {})
	var skills := 0
	for skill: String in Progress.SKILLS:
		skills += Progress.xp(save, skill)
	var record_cm := 0.0
	for id: String in log:
		record_cm += float((log[id] as Dictionary).get("best_length_cm", 0.0))
	var done: Array = (save.get("quests", {}) as Dictionary).get("done", [])
	return {
		"fish": int((save.get("stats", {}) as Dictionary).get("fish_landed", 0)) * int(k["LEVEL_XP_FISH"]),
		"species": log.size() * int(k["LEVEL_XP_SPECIES"]),
		"records": int(roundf(record_cm * float(k["LEVEL_XP_RECORD_CM"]))),
		"badges": Mastery.badges(goals, save, k).size() * int(k["LEVEL_XP_BADGE"]),
		"quests": done.size() * int(k["LEVEL_XP_QUEST"]),
		"skills": int(roundf(float(skills) * float(k["LEVEL_XP_SKILL"]))),
		"days": int(Streak.of(save)["total"]) * int(k["LEVEL_XP_DAY"]),
		"legends": _legends_landed(save) * int(k["LEVEL_XP_LEGEND"]),
	}


static func _legends_landed(save: Dictionary) -> int:
	var n := 0
	for id: String in ((save.get("wall", {}) as Dictionary).get("legends", {}) as Dictionary):
		if Legends.is_caught(save, id):
			n += 1
	return n


static func total(p: Dictionary) -> int:
	var sum := 0
	for part: String in p:
		sum += int(p[part])
	return sum


## What went up between two parts readings, only the parts that grew.
static func gained(before: Dictionary, after: Dictionary) -> Dictionary:
	var out := {}
	for part: String in PARTS:
		var d := int(after.get(part, 0)) - int(before.get(part, 0))
		if d > 0:
			out[part] = d
	return out


## The experience level n starts at: LEVEL_XP_BASE x (n - 1)^LEVEL_XP_EXP.
static func xp_for(k: Dictionary, n: int) -> int:
	return int(roundf(float(k["LEVEL_XP_BASE"]) * pow(float(maxi(n - 1, 0)), float(k["LEVEL_XP_EXP"]))))


## The level (1..LEVEL_MAX) for an amount of experience.
static func level(k: Dictionary, xp: int) -> int:
	var n := 1
	while n < int(k["LEVEL_MAX"]) and xp >= xp_for(k, n + 1):
		n += 1
	return n


## The angler's level now.
static func level_of(save: Dictionary, goals: Array, k: Dictionary) -> int:
	return level(k, total(parts(save, goals, k)))


## How far into the level: {level, xp, have, need, share}. have and need are
## counted from the level's start; at the top level share is 1.
static func progress(k: Dictionary, xp: int) -> Dictionary:
	var n := level(k, xp)
	if n >= int(k["LEVEL_MAX"]):
		return {"level": n, "xp": xp, "have": 0, "need": 0, "share": 1.0}
	var lo := xp_for(k, n)
	var span := xp_for(k, n + 1) - lo
	return {"level": n, "xp": xp, "have": xp - lo, "need": span, "share": clampf(float(xp - lo) / float(span), 0.0, 1.0)}


## The title index (RANK_<i>) a level carries: the last title whose level is reached.
static func title(levels: Dictionary, n: int) -> int:
	var t := 0
	var titles: Array = levels.get("titles", [])
	for i in titles.size():
		if n >= int(titles[i]):
			t = i
	return t


## Everything levels from+1..to pay: {money, items}. Each level pays
## money_base + money_per_level x level, and a level with a gift adds it.
static func rewards(levels: Dictionary, from: int, to: int) -> Dictionary:
	var money := 0
	var items := {}
	for n in range(from + 1, to + 1):
		money += int(levels["money_base"]) + int(levels["money_per_level"]) * n
		for g: Dictionary in levels.get("gifts", []):
			if int(g["level"]) == n:
				var gift: Dictionary = g["items"]
				for id: String in gift:
					items[id] = int(items.get(id, 0)) + int(gift[id])
	return {"money": money, "items": items}


## Pays a rewards dictionary into the save.
static func give(save: Dictionary, reward: Dictionary) -> void:
	save["money"] = Economy.money(save) + int(reward.get("money", 0))
	var items: Dictionary = reward.get("items", {})
	for id: String in items:
		Inventory.add(save, id, int(items[id]))


## Reads and checks data/levels.json. Returns {ok, errors, levels}. item_ids:
## the ids a gift may name (lures and bait).
static func load_levels(k: Dictionary, item_ids: Array) -> Dictionary:
	var f := FileAccess.open(LEVELS_FILE, FileAccess.READ)
	if f == null:
		return {"ok": false, "errors": ["cannot open %s" % LEVELS_FILE], "levels": {}}
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "errors": ["%s is not a JSON object" % LEVELS_FILE], "levels": {}}
	var errors: Array[String] = []
	if d.get("design_fill") != true and not d.has("source"):
		errors.append("levels: needs design_fill or a source")
	for key: String in ["money_base", "money_per_level"]:
		if typeof(d.get(key)) not in [TYPE_INT, TYPE_FLOAT] or float(d[key]) < 0.0:
			errors.append("levels: %s must be a number >= 0" % key)
	var titles: Array = d.get("titles", [])
	if titles.is_empty() or int(titles[0]) != 1:
		errors.append("levels: the first title starts at level 1")
	for i in range(1, titles.size()):
		if int(titles[i]) <= int(titles[i - 1]) or int(titles[i]) > int(k["LEVEL_MAX"]):
			errors.append("levels: titles must rise and stay within LEVEL_MAX")
	for g: Dictionary in d.get("gifts", []):
		if int(g.get("level", 0)) < 2 or int(g.get("level", 0)) > int(k["LEVEL_MAX"]):
			errors.append("levels: a gift at level %s is outside 2..LEVEL_MAX" % g.get("level"))
		for id: String in (g.get("items", {}) as Dictionary):
			if not item_ids.has(id):
				errors.append("levels: gift item %s is not a lure or bait" % id)
	return {"ok": errors.is_empty(), "errors": errors, "levels": d}
