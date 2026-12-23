class_name Legends
extends RefCounted
## The named big fish (roadmap R24, 2026-12-23): each shore has one old fish
## its people talk about. Four people each tell one thing about it (who it
## is, where, when, with what tackle); it is there on some days only, at its
## own place and hour, and it takes only its own rig. Lost, it is gone for the
## day; landed, it is let go and goes on the wall of records for good. Pure
## functions over the save (wall.legends: {id: {heard: [kind], met, last,
## caught: {} or {length_cm, weight_kg, date}}}); the fish are design fills in
## data/legends.json, the numbers LEGEND_* in constants.json (data_model.md 5.9).

const FILE := "res://data/legends.json"
## What the four people tell, in the order the notes list them.
const CLUES: Array[String] = ["who", "where", "when", "how"]
const SLOTS: Array[String] = ["dawn", "day", "evening", "night"]


## Loads and checks the legends against the spots, species, shop and people.
## Returns {"ok", "errors", "legends"}.
static func load_legends(database: Dictionary, shop: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json(FILE, errors)
	var people: Variant = DataStore.read_json(NpcRoster.FILE, errors)
	if typeof(raw) != TYPE_DICTIONARY or typeof(people) != TYPE_DICTIONARY:
		return {"ok": false, "errors": errors, "legends": []}
	var d: Dictionary = raw
	if d.get("design_fill", false) != true and not d.has("source"):
		errors.append("legends: needs a source or design_fill true")
	var homes := {}
	for n: Dictionary in (people as Dictionary).get("npcs", []):
		homes[n["id"]] = String(n.get("area", NpcRoster.DEFAULT_AREA))
	var items := {}
	for l: Dictionary in shop.get("lures", []):
		items[l["id"]] = true
	var ids := {}
	var spots := {}
	for l: Dictionary in d.get("legends", []):
		var id := String(l.get("id", ""))
		if id == "" or ids.has(id):
			errors.append("legends: missing or duplicate id %s" % id)
		ids[id] = true
		var spot := _by_id(database.get("spot", []), String(l.get("spot", "")))
		if spot.is_empty() or spots.has(spot.get("id")):
			errors.append("legends:%s: needs a known spot of its own" % id)
			continue
		spots[spot["id"]] = true
		if _by_id(spot["positions"], String(l.get("position", ""))).is_empty():
			errors.append("legends:%s: unknown position" % id)
		var resident := false
		for e: Dictionary in spot["species"]:
			if e["species_id"] == l.get("species"):
				resident = (e["abundance_by_month"] as Array).min() > 0.0
		if not resident:
			errors.append("legends:%s: its species must live here all year" % id)
		if not String(l.get("slot", "")) in SLOTS or not String(l.get("rig", "")) in FightSetup.TACKLES:
			errors.append("legends:%s: unknown slot or rig" % id)
		if float(l.get("length_cm", 0.0)) <= 0.0:
			errors.append("legends:%s: needs a length" % id)
		for key: String in ["name_key", "story_key"]:
			if String(l.get(key, "")) == "":
				errors.append("legends:%s: missing %s" % [id, key])
		for kind: String in CLUES:
			if String(homes.get(String((l.get("tellers", {}) as Dictionary).get(kind, "")), "")) != spot["id"]:
				errors.append("legends:%s: nobody here tells %s" % [id, kind])
		for key: String in ["strength", "stamina", "teeth"]:
			if not (l.get("fight", {}) as Dictionary).has(key):
				errors.append("legends:%s: fight needs %s" % [id, key])
		for item: String in ((l.get("reward", {}) as Dictionary).get("items", {}) as Dictionary):
			if not items.has(item):
				errors.append("legends:%s: reward item %s is not sold" % [id, item])
	return {"ok": errors.is_empty(), "errors": errors, "legends": d.get("legends", [])}


## The legend of a shore, or {}.
static func of_spot(legends: Array, spot_id: String) -> Dictionary:
	for l: Dictionary in legends:
		if l["spot"] == spot_id:
			return l
	return {}


## What the save holds about a legend, for reading ({heard, met, last, caught}).
static func entry(save: Dictionary, id: String) -> Dictionary:
	var e: Dictionary = ((save.get("wall", {}) as Dictionary).get("legends", {}) as Dictionary).get(id, {})
	return {"heard": e.get("heard", []), "met": int(e.get("met", 0)), "last": String(e.get("last", "")), "caught": e.get("caught", {})}


static func has_heard(save: Dictionary, id: String, kind: String) -> bool:
	return (entry(save, id)["heard"] as Array).has(kind)


static func is_caught(save: Dictionary, id: String) -> bool:
	return not (entry(save, id)["caught"] as Dictionary).is_empty()


static func caught_count(legends: Array, save: Dictionary) -> int:
	return legends.filter(func(l: Dictionary) -> bool: return is_caught(save, l["id"])).size()


## The clue this person has for the player now ("" for none). The story comes
## first, at the fishmonger's; the tackle seller answers whoever has heard it,
## and an angler tells what they know once the player has done them a turn (a
## quest of theirs).
static func clue_from(legend: Dictionary, npc_id: String, save: Dictionary, quests: Array) -> String:
	if legend.is_empty() or is_caught(save, legend["id"]):
		return ""
	for kind: String in CLUES:
		if String(legend["tellers"][kind]) != npc_id or has_heard(save, legend["id"], kind):
			continue
		if kind == "who":
			return kind
		if not has_heard(save, legend["id"], "who"):
			return ""
		return kind if kind == "how" or trusts(npc_id, save, quests) else ""
	return ""


## Whether an angler trusts the player with a secret: one of their quests is done.
static func trusts(npc_id: String, save: Dictionary, quests: Array) -> bool:
	for q: Dictionary in quests:
		if q["giver"] == npc_id and Quests.is_done(save, q["id"]):
			return true
	return false


static func hear(save: Dictionary, id: String, kind: String) -> void:
	var e := _writable(save, id)
	if not (e["heard"] as Array).has(kind):
		(e["heard"] as Array).append(kind)


## Whether the fish is about on this date: the same for every player, on
## LEGEND_HERE_SHARE of the days.
static func is_about(k: Dictionary, id: String, date: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %s" % [id, date])   # the hash alone gives long runs of the same answer
	return rng.randf() < float(k["LEGEND_HERE_SHARE"])


## The legend that can be met from this position at this hour, or {}: the
## player has heard of it, it is about, and it was not met already today.
static func hunted(legends: Array, k: Dictionary, save: Dictionary, spot_id: String, position_id: String, conditions: Dictionary, date: String) -> Dictionary:
	var l := of_spot(legends, spot_id)
	if l.is_empty() or l["position"] != position_id or l["slot"] != String(conditions.get("slot", "")):
		return {}
	var e := entry(save, l["id"])
	if (e["heard"] as Array).is_empty() or not (e["caught"] as Dictionary).is_empty() or e["last"] == date:
		return {}
	return l if is_about(k, l["id"], date) else {}


## The species record as this old fish fights: its own strength, stamina and
## teeth, so that it can be beaten on its own rig inside the fight's limit.
static func species_of(legend: Dictionary, species: Dictionary) -> Dictionary:
	var out := species.duplicate()
	out.merge(legend["fight"], true)
	return out


## The fish was hooked and lost, or spooked: it does not come back today.
static func lost(save: Dictionary, id: String, date: String) -> void:
	var e := _writable(save, id)
	e["met"] = int(e["met"]) + 1
	e["last"] = date


## The fish was landed (and let go): on the wall for good, and its reward is
## paid. date: "YYYY-MM-DD" from the caller.
static func land(save: Dictionary, legend: Dictionary, weight_kg: float, date: String) -> void:
	lost(save, legend["id"], date)
	_writable(save, legend["id"])["caught"] = {"length_cm": float(legend["length_cm"]), "weight_kg": weight_kg, "date": date}
	AnglerLevel.give(save, legend["reward"])


static func _writable(save: Dictionary, id: String) -> Dictionary:
	if typeof(save.get("wall")) != TYPE_DICTIONARY:
		save["wall"] = {}
	var wall: Dictionary = save["wall"]
	if typeof(wall.get("legends")) != TYPE_DICTIONARY:
		wall["legends"] = {}
	if not (wall["legends"] as Dictionary).has(id):
		wall["legends"][id] = {"heard": [], "met": 0, "last": "", "caught": {}}
	return wall["legends"][id]


static func _by_id(records: Array, id: String) -> Dictionary:
	for r: Dictionary in records:
		if r["id"] == id:
			return r
	return {}
