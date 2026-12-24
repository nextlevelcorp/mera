class_name Db
extends RefCounted
## The game's static data, loaded and validated once (PRD F12) and shared by
## every screen (architecture.md 3). A static holder instead of an autoload
## node, so the headless test runner and the game reach it the same way.

const DATA_DIR := "res://data"

static var _database := {}
static var _constants := {}
static var errors: Array[String] = []
static var _shop := {}
static var _goals: Array = []
static var _weekly: Array = []
static var _unlocks: Array = []
## The debug menu: everything is open, whatever the level.
static var locks_off := false
static var _levels := {}
static var _legends: Array = []
static var _year := {}


## The validated records by kind (species, spot, rod, ...); empty if loading failed.
static func database() -> Dictionary:
	_load()
	return _database


## Simulation constants (data_model.md 5.8).
static func constants() -> Dictionary:
	_load()
	return _constants


## The shop catalogue (Economy.load_catalog); empty if it failed to load.
static func shop() -> Dictionary:
	_load()
	if _shop.is_empty() and errors.is_empty():
		var loaded := Economy.load_catalog(_database)
		if loaded["ok"]:
			_shop = loaded["catalog"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _shop


## The mastery goals (Mastery.load_goals); empty if they failed to load.
static func goals() -> Array:
	_load()
	if _goals.is_empty() and errors.is_empty():
		var loaded := Mastery.load_goals(_database)
		if loaded["ok"]:
			_goals = loaded["goals"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _goals


## The fixed weekly tasks (Weekly.load_tasks); empty if they failed to load.
static func weekly() -> Array:
	_load()
	if _weekly.is_empty() and errors.is_empty():
		var loaded := Weekly.load_tasks(_database)
		if loaded["ok"]:
			_weekly = loaded["tasks"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _weekly


## What opens with the angler's level (Mastery.load_unlocks); empty if it failed to load.
static func unlocks() -> Array:
	_load()
	if _unlocks.is_empty() and errors.is_empty():
		var loaded := Mastery.load_unlocks(_constants)
		if loaded["ok"]:
			_unlocks = loaded["unlocks"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _unlocks


## True when the player's level opens this rig, bait or the boat (R22).
static func is_open(save: Dictionary, kind: String, target: String) -> bool:
	return locks_off or Mastery.is_open(unlocks(), goals(), save, constants(), kind, target)


## The level that still closes this lure, bait or outfit on this rig (the rig's own
## level counts too), or 0 when the player can use it.
static func opens_at(save: Dictionary, rig: String, item_id: String) -> int:
	var level := 0
	for pair: Array in [["rig", rig], ["bait", item_id], ["lure", item_id], ["gear", item_id]]:
		if not is_open(save, pair[0], pair[1]):
			level = maxi(level, int(Mastery.unlock_for(unlocks(), pair[0], pair[1])["level"]))
	return level


## What each angler level pays and its titles (AnglerLevel.load_levels); empty if it failed to load.
static func levels() -> Dictionary:
	_load()
	if _levels.is_empty() and errors.is_empty():
		var ids: Array = []
		for l: Dictionary in shop().get("lures", []):
			ids.append(l["id"])
		var loaded := AnglerLevel.load_levels(_constants, ids)
		if loaded["ok"]:
			_levels = loaded["levels"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _levels


## The named big fish (Legends.load_legends); empty if they failed to load.
static func legends() -> Array:
	_load()
	if _legends.is_empty() and errors.is_empty():
		var loaded := Legends.load_legends(_database, shop())
		if loaded["ok"]:
			_legends = loaded["legends"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _legends


## The angler's year (YearLessons.load_year); empty if it failed to load.
static func year() -> Dictionary:
	_load()
	if _year.is_empty() and errors.is_empty():
		var loaded := YearLessons.load_year(_database)
		if loaded["ok"]:
			_year = loaded["year"]
		else:
			for e: Variant in loaded["errors"]:
				errors.append(str(e))
	return _year


static func ok() -> bool:
	_load()
	shop()
	goals()
	weekly()
	unlocks()
	levels()
	legends()
	year()
	return errors.is_empty()


## The record of a kind with this id, or an empty dictionary.
static func record(kind: String, id: String) -> Dictionary:
	for r: Dictionary in database().get(kind, []):
		if r["id"] == id:
			return r
	return {}


## What an item of the bag is: a lure, a bait, a leader or a rod; {} for none.
static func item(id: String) -> Dictionary:
	for kind: String in ["lure", "bait", "leader", "rod"]:
		var r := record(kind, id)
		if not r.is_empty():
			return r
	return {}


static func _load() -> void:
	if not _constants.is_empty():
		return
	errors = []
	var loaded := DataStore.load_all(DATA_DIR)
	if loaded["ok"]:
		_database = loaded["database"]
	else:
		for e: Variant in loaded["errors"]:
			errors.append(str(e))
	_constants = DataStore.load_constants(errors)
