class_name Homes
extends RefCounted
## The shores a new angler can start from (owner, 2026-12-19: the game opens
## to the world in English, and a start fixed at the Galata Bridge read as a
## Turkish game). A home (HOMES in constants.json, design fill) names its
## spot, the street walked there, the title's look and keys, its intro and
## the waters whose news the title tells, and the languages whose players it
## is suggested to. Only shores where about half of newcomers or more hook a
## fish in the first five minutes are homes (data_model.md 20); the others
## open by travelling.


## The homes in order; the first is the default.
static func all(k: Dictionary) -> Array:
	return k.get("HOMES", [])


## The home with this id, else the first.
static func of(k: Dictionary, id: String) -> Dictionary:
	for h: Dictionary in all(k):
		if String(h["id"]) == id:
			return h
	return all(k)[0]


static func is_home(k: Dictionary, id: String) -> bool:
	return all(k).any(func(h: Dictionary) -> bool: return String(h["id"]) == id)


## The home suggested to a player whose language is `language` ("pt",
## "en"): the first that lists it, else the first home.
static func suggested(k: Dictionary, language: String) -> String:
	for h: Dictionary in all(k):
		if language in (h.get("languages", []) as Array):
			return String(h["id"])
	return String(all(k)[0]["id"])


## The player's home: the one chosen, else the first (a save from before
## homes always started at the Galata Bridge).
static func chosen(save: Dictionary, k: Dictionary) -> Dictionary:
	return of(k, String(SaveGame.settings_of(save)["home"]))


## Whether the player still has to choose: no home yet and no fish yet. A
## player who fished before homes keeps the first one without being asked.
static func needs_choice(save: Dictionary, k: Dictionary) -> bool:
	return not is_home(k, String(SaveGame.settings_of(save)["home"])) and (save.get("log", {}) as Dictionary).is_empty()


## [shores that are not homes, countries with shores]: what opens by
## travelling, for the picker's last line.
static func elsewhere(db: Dictionary, k: Dictionary) -> Array[int]:
	var homes: Array = all(k).map(func(h: Dictionary) -> String: return String(h["spot_id"]))
	var spots := 0
	var countries := {}
	for c: Dictionary in MapModel.countries(db):
		if not (c["spots"] as Array).is_empty():
			countries[c["part_of"]] = true
		for s: Dictionary in c["spots"]:
			if not String(s["id"]) in homes:
				spots += 1
	return [spots, countries.size()]
