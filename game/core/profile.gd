class_name Profile
extends RefCounted
## The player's save: the one place that holds it and writes it
## (architecture.md 3, data_model.md 12). Local only; nothing leaves the
## device. A static holder, like Db. With an empty path the save lives in
## memory only (tests).

const BEFORE := ".before"   ## the file of the save that a code replaced

static var save := SaveGame.fresh()
static var status := ""
static var path := ""


## Loads the save at save_path, or starts a fresh one in memory for "".
## Nothing is in the log yet.
static func newcomer() -> bool:
	return (save.get("log", {}) as Dictionary).is_empty()


## The conditions at a spot now (WorldClock). Until the first fish the weather
## is clear: fog hid the whole sea from who came on a foggy day (2027-01-02).
static func clock_at(spot: Dictionary) -> Dictionary:
	return WorldClock.at(Db.database(), Db.constants(), spot, Game.now_utc(), newcomer())


static func open(save_path: String) -> void:
	path = save_path
	var loaded := SaveFile.load_save(save_path) if save_path != "" else SaveGame.from_data(null)
	save = loaded["save"]
	status = loaded["status"]
	# The welcome lures, once (also for a save from before the shop).
	var gave := Db.ok() and Economy.give_starting_stock(save, Db.shop())
	# Keep the file as it was before a migrated save is first written.
	if status == SaveGame.STATUS_MIGRATED and save_path != "":
		DirAccess.copy_absolute(save_path, save_path + ".bak")
	if gave and save_path != "":
		SaveFile.store(save, save_path)
	if Db.ok():
		_forget_past_days()


## The day's limit needs the fish of the date the game's clock shows and of
## the date it really is: what the angler waited for is over with the page.
static func _forget_past_days() -> void:
	var now := Game.now_utc()
	DayLimits.forget_past(Db.database(), save, [now, now - Game.waited_s])


static func persistent() -> bool:
	return path != ""


static func flush() -> void:
	if persistent():
		save["revision"] = int(save.get("revision", 0)) + 1
		SaveFile.store(save, path)


## The write of a trip under way: the file gets the save as it would be if the
## trip ended now, so a page closed at the water loses nothing. The save in
## the game stays without the trip, which is counted once, when it ends
## (apply, which also explains from_level and parts_before).
static func flush_trip(trip: Dictionary, from_level: int, parts_before: Dictionary) -> void:
	if not persistent():
		return
	var here := save
	save = here.duplicate(true)
	apply(trip, from_level, parts_before)
	here["revision"] = save["revision"]
	save = here


## Puts another save in this one's place (SaveCode) and writes it. The old
## one is written beside it first, so that the player can go back.
static func replace(other: Dictionary) -> void:
	if persistent():
		SaveFile.store(save, path + BEFORE)
	save = other
	_forget_past_days()
	flush()


## The save that a code replaced last, {} if none did.
static func before() -> Dictionary:
	if not persistent() or not FileAccess.file_exists(path + BEFORE):
		return {}
	var read := SaveFile.load_save(path + BEFORE)
	return read["save"] if read["status"] != SaveGame.STATUS_RESET else {}


## The shore the title starts from (Homes), kept in the settings.
static func set_home(home_id: String) -> void:
	SaveGame.set_setting(save, "home", home_id)
	flush()


## The angler's level now (AnglerLevel).
static func level() -> int:
	return AnglerLevel.level_of(save, Db.goals(), Db.constants())


## The angler's experience by part now (AnglerLevel.parts).
static func level_parts() -> Dictionary:
	return AnglerLevel.parts(save, Db.goals(), Db.constants())


## Pays every level reached above from_level (money and gifts) into the save,
## without writing it: the caller writes it with what raised the level, so a
## reward is never paid twice or lost. Returns {from, to, money, items}.
static func pay_levels(from_level: int) -> Dictionary:
	var to := maxi(level(), from_level)
	var r := AnglerLevel.rewards(Db.levels(), from_level, to)
	AnglerLevel.give(save, r)
	r["from"] = from_level
	r["to"] = to
	return r


## A month of the angler's year learnt: marked, paid and written. Returns
## pay_levels' result with the money of the lesson itself in "paid" (0 when
## it was learnt before).
static func finish_lesson(month: int) -> Dictionary:
	var from := level()
	var paid := YearLessons.finish(save, Db.year(), month, Db.constants())
	var up := pay_levels(from)
	up["paid"] = paid
	flush()
	return up


## The story's end told (Story): kept, and paid as a quest is.
static func tell_story() -> void:
	var from := level()
	Story.tell(save)
	pay_levels(from)
	flush()


## A finished fishing session goes into the save and is written, with the
## rewards of any level it reached. from_level and parts_before: the level
## and experience when the trip began (the trip already saved some of its
## experience on the way). Returns pay_levels' result plus "day" (Streak.record's
## result, or no new day for a trip without a cast), "xp": what each part
## gained over the trip, and "quests": the deed quests the trip completed or
## moved on (Quests.complete_events).
static func apply(result: Dictionary, from_level: int, parts_before: Dictionary) -> Dictionary:
	var date := Time.get_date_string_from_system()
	SaveGame.apply_result(save, result, date)
	# A trip with a cast makes the day a day fished; a milestone of the
	# streak pays in the same write (Streak).
	var day := {"new_day": false, "streak": 0, "milestone": 0}
	if int(result.get("casts", 0)) > 0:
		day = Streak.record(save, date, Db.constants())
		AnglerLevel.give(save, Streak.reward(int(day["milestone"]), Db.constants()))
	var quests := Quests.complete_events(save, Quests.all(), result, Db.constants())
	var up := pay_levels(from_level)
	up["day"] = day
	up["quests"] = quests
	up["xp"] = AnglerLevel.gained(parts_before, level_parts())
	flush()
	return up
