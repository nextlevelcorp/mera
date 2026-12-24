class_name DayLimits
extends RefCounted
## How much an angler may keep in a day (data_model.md 19.1): the limits of a
## jurisdiction (`day_limits` in jurisdictions.json), each a weight ({kg,
## beside_largest_kg?}) or a number of some species together ({count,
## species}). Only a limit read in the official text is applied; the guide
## tells the others. The fish kept are dictionaries with species_id and
## weight_kg.

const EPS := 0.000001


## Every limit of a jurisdiction, also those from guides.
static func all_of(db: Dictionary, jur_id: String) -> Array:
	return Regulations.jurisdiction(db, jur_id).get("day_limits", [])


## The limits applied to a species, those that name it first.
static func on(db: Dictionary, jur_id: String, species_id: String) -> Array:
	var named: Array = []
	var weighed: Array = []
	for l: Dictionary in all_of(db, jur_id):
		if l["status"] != "read":
			continue
		if l.has("kg"):
			weighed.append(l)
		elif (l["species"] as Array).has(species_id):
			named.append(l)
	return named + weighed


## Why a fish may not be kept beside those already kept today: "closed" (its
## closed season), "count", "kg", or "" when it may.
static func refusal(db: Dictionary, jur_id: String, kept: Array, fish: Dictionary, day: int, month: int) -> String:
	var species_id := String(fish["species_id"])
	if closed(db, jur_id, species_id, day, month):
		return "closed"
	for l: Dictionary in on(db, jur_id, species_id):
		if not _holds(l, kept + [fish]):
			return "kg" if l.has("kg") else "count"
	return ""


static func closed(db: Dictionary, jur_id: String, species_id: String, day: int, month: int) -> bool:
	return Almanac.is_closed(Almanac.closed_dates(String(Regulations.rule(db, jur_id, species_id).get("closed_season", ""))), day, month)


## Where today's fish stand against the first limit on a species: {kind:
## "count" or "kg", have, max, species (of a count), rest: the weight is that
## beside the largest fish}; {} when no limit is on it.
static func tally(db: Dictionary, jur_id: String, kept: Array, species_id: String) -> Dictionary:
	var limits := on(db, jur_id, species_id)
	if limits.is_empty():
		return {}
	var l: Dictionary = limits[0]
	if l.has("count"):
		return {"kind": "count", "have": float(_number(l, kept)), "max": float(l["count"]), "species": l["species"], "rest": false}
	var kg := _weight(kept)
	if kg > float(l["kg"]) + EPS and l.has("beside_largest_kg"):
		return {"kind": "kg", "have": kg - _largest(kept), "max": float(l["beside_largest_kg"]), "species": [], "rest": true}
	return {"kind": "kg", "have": kg, "max": float(l["kg"]), "species": [], "rest": false}


## Whether a tally is worth telling: a number always, a weight from
## LIMIT_TELL_SHARE of the limit on.
static func near(k: Dictionary, t: Dictionary) -> bool:
	return not t.is_empty() and (t["kind"] == "count" or float(t["have"]) >= float(k["LIMIT_TELL_SHARE"]) * float(t["max"]))


## Whether the text lets an angler put a legal fish of a species back.
static func may_let_go(db: Dictionary, jur_id: String, species_id: String) -> bool:
	return not on(db, jur_id, species_id).any(func(l: Dictionary) -> bool: return l.get("no_release", false))


## The fish of the place's day that at_s falls in, from fish with an at_s
## (UTC seconds on the game's clock).
static func of_day(db: Dictionary, spot: Dictionary, fish: Array, at_s: float) -> Array:
	return fish.filter(func(f: Dictionary) -> bool: return WorldClock.same_day(db, spot, float(f["at_s"]), at_s))


## The bag's fish caught on a date, as kept at at_s: what the day starts from
## when the game is opened. The save keeps no other trace of them, so a fish
## sold before that is not known.
static func from_bag(save: Dictionary, date: String, at_s: float) -> Array:
	var out: Array = []
	for it: Dictionary in Inventory.items(save):
		if String(it["id"]).begins_with(Inventory.FISH_PREFIX) and String((it["meta"] as Dictionary).get("caught_at", "")) == date:
			out.append({"species_id": String(it["id"]).trim_prefix(Inventory.FISH_PREFIX), "weight_kg": float(it["meta"]["weight_kg"]), "at_s": at_s})
	return out


static func _holds(l: Dictionary, kept: Array) -> bool:
	if l.has("count"):
		return _number(l, kept) <= int(l["count"])
	var kg := _weight(kept)
	return kept.size() == 1 or kg <= float(l["kg"]) + EPS \
		or (l.has("beside_largest_kg") and kg - _largest(kept) <= float(l["beside_largest_kg"]) + EPS)


static func _number(l: Dictionary, kept: Array) -> int:
	return kept.filter(func(f: Dictionary) -> bool: return (l["species"] as Array).has(f["species_id"])).size()


static func _weight(kept: Array) -> float:
	var kg := 0.0
	for f: Dictionary in kept:
		kg += float(f["weight_kg"])
	return kg


static func _largest(kept: Array) -> float:
	var kg := 0.0
	for f: Dictionary in kept:
		kg = maxf(kg, float(f["weight_kg"]))
	return kg
