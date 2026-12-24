class_name Quests
extends RefCounted
## Quests given by the people of the world (roadmap R11; architecture.md 7).
## A quest asks for fish from the bag: a species, how many, and at least the
## legal size (or a longer minimum). Handing them over removes them from the
## bag and pays the reward: money, stackable items (lures) and experience.
## Each giver offers their quests one after another. Pure functions over the
## save (optional key quests: {active: [id], done: [id]}); the quests are
## design fills in game/data/quests.json.
## A quest can instead ask for a deed in one trip (need.event, 2026-12-20):
## nothing is handed over; the trip that does it completes the quest and
## pays when it ends (complete_events). With need.times the deed is done that
## many times over any trips; the count so far is kept in quests.progress
## (owner approved the save field, 2026-12-20).

const FILE := "res://data/quests.json"
## The deeds a quest can ask for, each within one trip (event_met).
const EVENTS: Array[String] = ["dawn_catch", "night_catch", "clean_unhook", "turned_dive", "release_undersize", "species_variety"]


## Loads and validates the quests against the roster, species and shop.
## Returns {"ok", "errors", "quests"}.
static func load_quests(npcs: Array, database: Dictionary, shop: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json(FILE, errors)
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "errors": errors, "quests": []}
	var d: Dictionary = raw
	if d.get("design_fill", false) != true and not d.has("source"):
		errors.append("quests: needs a source or design_fill true")
	var givers := {}
	for n: Dictionary in npcs:
		givers[n["id"]] = true
	var species := {}
	for s: Dictionary in database.get("species", []):
		species[s["id"]] = true
	var items := {}
	for l: Dictionary in shop.get("lures", []):
		items[l["id"]] = true
	var seen := {}
	for q: Dictionary in d.get("quests", []):
		var id := String(q.get("id", ""))
		if id == "" or seen.has(id):
			errors.append("quests: missing or duplicate id %s" % id)
		seen[id] = true
		if not givers.has(String(q.get("giver", ""))):
			errors.append("quests:%s: unknown giver" % id)
		for key: String in ["title_key", "ask_key", "thanks_key"]:
			if String(q.get(key, "")) == "":
				errors.append("quests:%s: missing %s" % [id, key])
		var need: Dictionary = q.get("need", {})
		if need.has("event"):
			if not String(need["event"]) in EVENTS:
				errors.append("quests:%s: unknown event %s" % [id, need["event"]])
			if need.has("species") and not species.has(String(need["species"])):
				errors.append("quests:%s: unknown species" % id)
			if need["event"] == "clean_unhook" and float(need.get("within_s", 0.0)) <= 0.0:
				errors.append("quests:%s: a clean unhook needs within_s" % id)
			if need["event"] == "species_variety" and int(need.get("count", 0)) < 2:
				errors.append("quests:%s: species_variety needs a count of 2 or more" % id)
			if need.has("times") and (int(need["times"]) < 2 or need["event"] == "species_variety"):
				errors.append("quests:%s: times is 2 or more, and not for species_variety" % id)
		elif not species.has(String(need.get("species", ""))) or int(need.get("count", 0)) < 1:
			errors.append("quests:%s: needs a known species and a count" % id)
		var reward: Dictionary = q.get("reward", {})
		for item: String in (reward.get("items", {}) as Dictionary):
			if not items.has(item):
				errors.append("quests:%s: reward item %s is not sold" % [id, item])
		for skill: String in (reward.get("xp", {}) as Dictionary):
			if not skill in Progress.SKILLS:
				errors.append("quests:%s: unknown skill %s" % [id, skill])
	return {"ok": errors.is_empty(), "errors": errors, "quests": d.get("quests", [])}


## Every quest as written, for the end of a trip, wherever it was fished
## (load_quests checks them against the roster).
static func all() -> Array:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json(FILE, errors)
	return (raw as Dictionary).get("quests", []) if typeof(raw) == TYPE_DICTIONARY else []


static func state(save: Dictionary) -> Dictionary:
	if not save.has("quests") or typeof(save["quests"]) != TYPE_DICTIONARY:
		save["quests"] = {"active": [], "done": [], "progress": {}}
	var st: Dictionary = save["quests"]
	if typeof(st.get("progress")) != TYPE_DICTIONARY:
		st["progress"] = {}   # a save from before 2026-12-20
	return st


static func is_active(save: Dictionary, id: String) -> bool:
	return (state(save)["active"] as Array).has(id)


static func is_done(save: Dictionary, id: String) -> bool:
	return (state(save)["done"] as Array).has(id)


## The quest this giver is on now, of theirs not done: one whose fish are in
## the bag, else one promised, else the next; {} when all are done. away
## (Almanac.away): the fish out of season here, whose quests step aside
## while there is another. species: the records with the place's own sizes.
static func current(quests: Array, giver: String, save: Dictionary, away: Array[String] = [], species: Array = []) -> Dictionary:
	var promised := {}
	var next := {}
	var waits := {}
	for q: Dictionary in quests:
		if q["giver"] != giver or is_done(save, q["id"]):
			continue
		if _in_bag(save, q, species):
			return q
		if away.has(String((q["need"] as Dictionary).get("species", ""))):
			waits = q if waits.is_empty() else waits
		elif is_active(save, q["id"]):
			promised = q if promised.is_empty() else promised
		elif next.is_empty():
			next = q
	for q: Dictionary in [promised, next]:
		if not q.is_empty():
			return q
	return waits


static func _in_bag(save: Dictionary, quest: Dictionary, species: Array) -> bool:
	for sp: Dictionary in species:
		if sp["id"] == (quest["need"] as Dictionary).get("species", ""):
			return can_complete(save, quest, sp)
	return false


## What a giver is marked with in the street: "offer" for something new to
## ask, "ready" when what they asked for is in the bag, "" for neither.
static func mark(quests: Array, giver: String, save: Dictionary, away: Array[String] = [], species: Array = []) -> String:
	var q := current(quests, giver, save, away, species)
	if q.is_empty():
		return ""
	if is_active(save, q["id"]):
		return "ready" if _in_bag(save, q, species) else ""
	return "offer"


static func accept(save: Dictionary, quest: Dictionary) -> void:
	if not is_active(save, quest["id"]) and not is_done(save, quest["id"]):
		(state(save)["active"] as Array).append(quest["id"])


## The smallest length that counts: the quest's own minimum or the legal one.
static func min_length(quest: Dictionary, species: Dictionary) -> float:
	var legal := float((species.get("regulation", {}) as Dictionary).get("min_length_cm", 0.0))
	return maxf(legal, float(quest["need"].get("min_length_cm", 0.0)))


## Bag indexes of the fish that count for this quest, at most the number asked.
static func matching(save: Dictionary, quest: Dictionary, species: Dictionary) -> Array[int]:
	var want := Inventory.FISH_PREFIX + String(quest["need"]["species"])
	var least := min_length(quest, species)
	var out: Array[int] = []
	var items := Inventory.items(save)
	for i in items.size():
		var it: Dictionary = items[i]
		if it["id"] == want and float(it["meta"].get("length_cm", 0.0)) >= least:
			out.append(i)
			if out.size() == int(quest["need"]["count"]):
				break
	return out


static func can_complete(save: Dictionary, quest: Dictionary, species: Dictionary) -> bool:
	if is_event(quest):
		return false   # a deed completes itself at the end of the trip that does it
	return is_active(save, quest["id"]) and matching(save, quest, species).size() >= int(quest["need"]["count"])


static func is_event(quest: Dictionary) -> bool:
	return (quest.get("need", {}) as Dictionary).has("event")


## How many times a deed quest asks for its deed (need.times, else once).
static func times(quest: Dictionary) -> int:
	return maxi(1, int((quest.get("need", {}) as Dictionary).get("times", 1)))


## The deeds counted so far towards a quest done over several trips.
static func progress(save: Dictionary, id: String) -> int:
	return int((state(save)["progress"] as Dictionary).get(id, 0))


## How many times one trip (a FishingResult) did the quest's deed: once for
## each catch that does it; species_variety once when the trip has enough
## species. Each landed catch carries slot, dives and unhook
## (FishingSession.record_outcome); a fish put back undersize has kept
## false. need.species, when given, narrows the deed to that species.
static func event_count(quest: Dictionary, trip: Dictionary) -> int:
	var need: Dictionary = quest.get("need", {})
	var event := String(need.get("event", ""))
	var only := String(need.get("species", ""))
	var kinds := {}
	var n := 0
	for c: Dictionary in trip.get("catches", []):
		if only != "" and String(c["species_id"]) != only:
			continue
		kinds[String(c["species_id"])] = true
		if _catch_does(event, need, c):
			n += 1
	if event == "species_variety":
		return 1 if kinds.size() >= int(need.get("count", 2)) else 0
	return n


static func _catch_does(event: String, need: Dictionary, c: Dictionary) -> bool:
	match event:
		"dawn_catch":
			return c.get("slot", "") == "dawn"
		"night_catch":
			return c.get("slot", "") == "night"
		"clean_unhook":
			var u: Dictionary = c.get("unhook", {})
			return bool(u.get("clean", false)) and float(u.get("time_s", 1e9)) <= float(need["within_s"])
		"turned_dive":
			return int(c.get("dives", 0)) > 0
		"release_undersize":
			# A legend, a legal fish let go and one over the day's limit go back for another reason.
			return not c.get("kept", true) and not c.has("legend") and not c.has("let_go") and c.get("small", not c.has("over"))
	return false


## Whether one trip did the quest's deed at least once.
static func event_met(quest: Dictionary, trip: Dictionary) -> bool:
	return event_count(quest, trip) > 0


## The end of a trip: the trip's deeds count towards every active deed
## quest; one that reaches its times is done and paid. Returns, in order,
## {quest, done: true, level_ups} for each quest completed and {quest, done:
## false, progress, times} for each one the trip moved on but did not finish.
static func complete_events(save: Dictionary, quests: Array, trip: Dictionary, k: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q: Dictionary in quests:
		if not is_event(q) or not is_active(save, q["id"]):
			continue
		var did := event_count(q, trip)
		if did <= 0:
			continue
		var st := state(save)
		var so_far := progress(save, q["id"]) + did
		if so_far < times(q):
			st["progress"][q["id"]] = so_far
			out.append({"quest": q, "done": false, "progress": so_far, "times": times(q)})
			continue
		var ups := give_reward(save, q.get("reward", {}), k)
		(st["progress"] as Dictionary).erase(q["id"])
		(st["active"] as Array).erase(q["id"])
		(st["done"] as Array).append(q["id"])
		out.append({"quest": q, "done": true, "level_ups": ups})
	return out


## Pays a reward {money, items, xp} into the save. Returns the skills that
## levelled up. Shared by quests and weekly tasks.
static func give_reward(save: Dictionary, reward: Dictionary, k: Dictionary) -> Array[String]:
	save["money"] = Economy.money(save) + int(reward.get("money", 0))
	var items: Dictionary = reward.get("items", {})
	for id: String in items:
		Inventory.add(save, id, int(items[id]))
	var ups: Array[String] = []
	var xp: Dictionary = reward.get("xp", {})
	if not xp.is_empty():
		if not save.has("angler_xp") or typeof(save["angler_xp"]) != TYPE_DICTIONARY:
			save["angler_xp"] = {}
		for skill: String in xp:
			var before := Progress.level(k, Progress.xp(save, skill))
			save["angler_xp"][skill] = Progress.xp(save, skill) + int(xp[skill])
			if Progress.level(k, Progress.xp(save, skill)) > before:
				ups.append(skill)
	return ups


## Hands the fish over and pays. Returns {ok, money, items, level_ups}.
static func complete(save: Dictionary, quest: Dictionary, species: Dictionary, k: Dictionary) -> Dictionary:
	if not can_complete(save, quest, species):
		return {"ok": false}
	var given := matching(save, quest, species)
	given.reverse()   # from the end, so earlier indexes stay valid
	for i in given:
		Inventory.items(save).remove_at(i)
	var reward: Dictionary = quest.get("reward", {})
	var ups := give_reward(save, reward, k)
	var items: Dictionary = reward.get("items", {})
	var st := state(save)
	(st["active"] as Array).erase(quest["id"])
	(st["done"] as Array).append(quest["id"])
	return {"ok": true, "money": int(reward.get("money", 0)), "items": items, "level_ups": ups}
