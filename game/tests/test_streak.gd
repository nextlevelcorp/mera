extends "res://tests/test_base.gd"
## Days fished (2026-12-19): the streak, its best, the days in all, the
## milestones' rewards, the level's days part and the save's days field.


func _k() -> Dictionary:
	return Db.constants()


func test_days_in_a_row_grow_and_a_missed_day_starts_again() -> void:
	var save := SaveGame.fresh()
	var r := Streak.record(save, "2026-12-30", _k())
	assert_eq([r["new_day"], int(r["streak"]), int(r["total"])], [true, 1, 1], "the first day fished")
	r = Streak.record(save, "2026-12-30", _k())
	assert_eq([r["new_day"], int(r["streak"]), int(r["total"])], [false, 1, 1], "a second trip the same day changes nothing")
	r = Streak.record(save, "2026-12-31", _k())
	assert_eq(int(r["streak"]), 2, "the next day")
	r = Streak.record(save, "2027-01-01", _k())
	assert_eq([int(r["streak"]), int(r["milestone"])], [3, 3], "across the new year, and the first milestone")
	r = Streak.record(save, "2027-01-03", _k())
	assert_eq([int(r["streak"]), int(r["best"]), int(r["total"])], [1, 3, 4], "a missed day starts again at 1, the best and the days in all stay")


func test_the_streak_today_reads_alive_at_risk_or_broken() -> void:
	var save := SaveGame.fresh()
	assert_eq(int(Streak.current(save, "2026-12-19")["streak"]), 0, "none before the first day")
	Streak.record(save, "2026-12-18", _k())
	Streak.record(save, "2026-12-19", _k())
	var today := Streak.current(save, "2026-12-19")
	assert_eq([int(today["streak"]), today["at_risk"]], [2, false], "fished today")
	var tomorrow := Streak.current(save, "2026-12-20")
	assert_eq([int(tomorrow["streak"]), tomorrow["at_risk"]], [2, true], "tomorrow it still stands, if fished that day")
	var main_script: GDScript = load("res://scenes/main.gd")
	assert_eq(main_script.title_streak_text(tomorrow), TranslationServer.translate("STREAK_TITLE_RISK") % [2, 3], "and the title says what a trip makes of it")
	var later := Streak.current(save, "2026-12-22")
	assert_eq([int(later["streak"]), int(later["best"]), int(later["total"])], [0, 2, 2], "two days missed: broken, the best kept")


func test_milestones_pay_money_and_shrimp() -> void:
	var r := Streak.reward(7, _k())
	assert_eq(int(r["money"]), 7 * int(_k()["STREAK_MONEY_PER_DAY"]), "money by the day reached")
	assert_eq(int((r["items"] as Dictionary)["shrimp"]), 7 * int(_k()["STREAK_SHRIMP_PER_DAY"]), "and shrimp")
	assert_eq(int(Streak.reward(0, _k())["money"]), 0, "no milestone, nothing")
	assert_true(Streak.is_milestone(3, _k()) and not Streak.is_milestone(2, _k()), "the first milestone is day 3")


func test_every_day_fished_adds_to_the_level() -> void:
	var save := SaveGame.fresh()
	Streak.record(save, "2026-12-18", _k())
	Streak.record(save, "2026-12-20", _k())
	assert_eq(int(AnglerLevel.parts(save, Db.goals(), _k())["days"]), 2 * int(_k()["LEVEL_XP_DAY"]), "two days fished, broken streak or not")


func test_a_trip_with_a_cast_counts_the_day_and_one_without_does_not() -> void:
	Profile.open("")
	var none := Game.empty_result()
	var up := Profile.apply(none, Profile.level(), Profile.level_parts())
	assert_true(not (up["day"] as Dictionary)["new_day"], "no cast, no day")
	var trip := Game.empty_result()
	trip["casts"] = 2
	up = Profile.apply(trip, Profile.level(), Profile.level_parts())
	assert_true((up["day"] as Dictionary)["new_day"] and int(up["day"]["streak"]) == 1, "a cast makes the day a day fished")
	assert_eq(int(Streak.of(Profile.save)["total"]), 1, "it is in the save")
	assert_true(WorldScreen.day_text(up["day"]) == TranslationServer.translate("STREAK_FIRST") % 1, "the trip summary says so")
	Profile.open("")


func test_a_version_3_save_gains_its_days_fished() -> void:
	var v3 := SaveGame.fresh()
	v3.erase("days")
	v3["version"] = 3
	SaveGame.record_catch(v3, "lufer", 30.0, 0.3, "2026-12-01")
	var loaded := SaveGame.from_data(v3)
	assert_eq(loaded["status"], SaveGame.STATUS_MIGRATED, "version 3 migrates")
	var s: Dictionary = loaded["save"]
	assert_eq(int(s["version"]), SaveGame.VERSION, "to the current version")
	assert_eq(Streak.of(s), {"last": "", "streak": 0, "best": 0, "total": 0}, "with no days fished yet")
	assert_eq(int(s["log"]["lufer"]["count"]), 1, "the log is kept")
	var broken: Dictionary = s.duplicate(true)
	broken["days"] = []
	assert_eq(SaveGame.from_data(broken)["status"], SaveGame.STATUS_RESET, "a broken days field resets the save")
