extends "res://tests/test_base.gd"
## The world clock (architecture.md 4): a place's legal time, its sun, its
## time of day, waiting for another one (PRD F3), and the screens following the
## clock. The sun's times are checked against an independent calculation
## (Python astral 3.2): WorldClock.sun agrees with it within 3 minutes at
## every spot through 2026, and the values below are astral's.


func _utc(y: int, mo: int, d: int, h: int, mi: int = 0, s: int = 0) -> float:
	return float(Time.get_unix_time_from_datetime_dict({"year": y, "month": mo, "day": d, "hour": h, "minute": mi, "second": s}))


func _jur(id: String) -> Dictionary:
	return Regulations.jurisdiction(Db.database(), id)


func _at(spot_id: String, utc: float) -> Dictionary:
	return WorldClock.at(Db.database(), Db.constants(), Db.record("spot", spot_id), utc)


func _reset_clock() -> void:
	Game.fixed_utc = NAN
	Game.waited_s = 0.0


func test_legal_time_follows_the_eu_rule_and_turkey_stays_on_three() -> void:
	var it := _jur("it_national")
	assert_eq(WorldClock.offset_h(it, _utc(2026, 3, 29, 0, 59, 59)), 1.0, "Rome before summer time (last Sunday of March, 01:00 UTC)")
	assert_eq(WorldClock.offset_h(it, _utc(2026, 3, 29, 1)), 2.0, "and in it")
	assert_eq(WorldClock.offset_h(it, _utc(2026, 10, 25, 0, 59, 59)), 2.0, "summer time until the last Sunday of October, 01:00 UTC")
	assert_eq(WorldClock.offset_h(it, _utc(2026, 10, 25, 1)), 1.0, "and winter time after")
	for utc: float in [_utc(2026, 1, 15, 12), _utc(2026, 7, 15, 12)]:
		assert_eq(WorldClock.offset_h(_jur("tr_national"), utc), 3.0, "Turkey: +3 all year")
	assert_eq(WorldClock.offset_h(_jur("pt_national"), _utc(2026, 7, 15, 12)), 1.0, "Lisbon in summer")
	assert_eq(WorldClock.offset_h(_jur("gr_national"), _utc(2026, 1, 15, 12)), 2.0, "Athens in winter")
	assert_eq(WorldClock.offset_h(_jur("es_andalusia"), _utc(2026, 1, 15, 12)), 1.0, "Andalusia in winter")


func test_the_sun_rises_and_sets_as_it_does_there() -> void:
	var g := Db.record("spot", "galata_bridge")
	var s := WorldClock.sun(float(g["lat"]), float(g["lon"]), 2026, 12, 4, 3.0)
	assert_true(absf(float(s["rise_min"]) - (8 * 60 + 12.7)) < 3.0, "Galata, 4 December: sunrise 08:12 (%s)" % WorldClock.hhmm(s["rise_min"]))
	assert_true(absf(float(s["set_min"]) - (17 * 60 + 35.6)) < 3.0, "and sunset 17:35 (%s)" % WorldClock.hhmm(s["set_min"]))
	var n := Db.record("spot", "napoli_moli")
	var day_h := func(mo: int, d: int) -> float:
		var t := WorldClock.sun(float(n["lat"]), float(n["lon"]), 2026, mo, d, 1.0)
		return (float(t["set_min"]) - float(t["rise_min"])) / 60.0
	assert_true(absf(float(day_h.call(6, 21)) - 15.10) < 0.1, "Naples: 15 h 6 min of day at midsummer")
	assert_true(absf(float(day_h.call(12, 21)) - 9.23) < 0.1, "9 h 14 min at midwinter")
	assert_true(absf(float(day_h.call(3, 20)) - 12.13) < 0.1, "a little over 12 h at the equinox")
	var polar := WorldClock.sun(80.0, 15.0, 2026, 6, 21, 2.0)
	assert_true(is_nan(float(polar["rise_min"])), "no sunrise in a polar day")
	assert_eq(WorldClock.slot_at(Db.constants(), polar, 0.0), "day", "which reads as day")


func test_dawn_and_evening_sit_round_sunrise_and_sunset() -> void:
	# Galata, 4 December 2026 (UTC+3): sunrise 08:12, sunset 17:35.
	var midnight_local := _utc(2026, 12, 4, 0) - 3.0 * 3600.0
	for row: Array in [[4, 0, "night"], [7, 30, "dawn"], [9, 30, "dawn"], [10, 0, "day"], [16, 0, "day"], [16, 30, "evening"], [18, 30, "evening"], [18, 45, "night"], [23, 0, "night"]]:
		var c := _at("galata_bridge", midnight_local + float(row[0]) * 3600.0 + float(row[1]) * 60.0)
		assert_eq(c["slot"], row[2], "%02d:%02d is %s" % [row[0], row[1], row[2]])
		assert_eq(int(c["hour"]), int(row[0]), "the local hour")
	assert_eq(_at("galata_bridge", _utc(2026, 7, 1, 18, 30))["slot"], "evening", "a July evening runs late: 21:30 is still evening")
	assert_eq(_at("galata_bridge", _utc(2026, 7, 1, 16, 0))["slot"], "day", "and 19:00 is still day")


func test_each_place_keeps_its_own_time() -> void:
	var noon := _utc(2026, 12, 4, 12)
	var hours := {}
	for id: String in ["galata_bridge", "napoli_moli", "almeria_espigon", "thessaloniki_paralia", "cascais_bay"]:
		hours[id] = int(_at(id, noon)["hour"])
	assert_eq(hours, {"galata_bridge": 15, "napoli_moli": 13, "almeria_espigon": 13, "thessaloniki_paralia": 14, "cascais_bay": 12}, "12:00 UTC on 4 December at each place")
	assert_eq(int(_at("napoli_moli", _utc(2026, 7, 4, 12))["hour"]), 14, "Naples in summer time")
	assert_eq(_at("napoli_moli", noon), _at("napoli_moli", noon), "the same place and moment give the same conditions")


func test_waiting_goes_to_where_the_slot_next_begins() -> void:
	var db := Db.database()
	var k := Db.constants()
	var spot := Db.record("spot", "galata_bridge")
	var noon := _utc(2026, 12, 4, 9)   # 12:00 at Galata
	var to_evening := WorldClock.until(db, k, spot, noon, "evening")
	assert_true(absf(to_evening - (4 * 3600 + 5 * 60 + 37)) < 180.0, "to 16:05 the same day (%.0f s)" % to_evening)
	assert_eq(WorldClock.at(db, k, spot, noon + to_evening)["slot"], "evening", "it is evening then")
	assert_eq(WorldClock.at(db, k, spot, noon + to_evening - 60.0)["slot"], "day", "and a minute before it was not")
	var dawn := WorldClock.at(db, k, spot, noon + WorldClock.until(db, k, spot, noon, "dawn"))
	assert_true(dawn["slot"] == "dawn" and int(dawn["day"]) == 5, "dawn is the next morning")
	# The night the clocks go back in Italy (25 October 2026).
	var naples := Db.record("spot", "napoli_moli")
	var late := _utc(2026, 10, 24, 20)   # 22:00 in Naples, summer time
	var w := WorldClock.until(db, k, naples, late, "dawn")
	assert_eq(WorldClock.at(db, k, naples, late + w)["slot"], "dawn", "dawn after the change")
	assert_eq(WorldClock.at(db, k, naples, late + w - 60.0)["slot"], "night", "not a minute early")
	assert_true(absf(late + w - _utc(2026, 10, 25, 4, 25, 26)) < 180.0, "at 05:25 winter time, an hour before the 06:25 sunrise")


func test_the_world_shows_the_time_and_waits_for_the_evening() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 9)   # 12:00 at Galata
	var world := WorldScreen.new()
	world.profile_path = ""
	world.setup()
	assert_eq(world.conditions["slot"], "day", "midday")
	assert_true(world.clock_text().begins_with("12:00"), "the time shows: %s" % world.clock_text())
	world.open_wait()
	var keys := world._wait.choice_texts()
	assert_eq(keys.size(), 3, "the three other times of day")
	assert_true(keys[0].begins_with(tr("SLOT_EVENING")) and keys[2].begins_with(tr("SLOT_DAWN")), "in the order they come: %s" % str(keys))
	world.wait_for("evening")
	assert_eq(world.conditions["slot"], "evening", "it is evening")
	assert_true(Game.waited_s > 4.0 * 3600.0, "four hours later")
	assert_true(world._toast_s > 0.0 and world._toast.text.begins_with(tr("CLOCK_NOW_EVENING")), "and the world says so: %s" % world._toast.text)
	var sky := String(world.conditions["weather"])
	Game.fixed_utc += 3.0 * 3600.0   # time passes while walking
	world.follow_clock()
	assert_eq(world.conditions["slot"], "night", "night falls by itself")
	var turned := String(world.conditions["weather"])
	assert_eq(world._toast.text, tr("CLOCK_NOW_NIGHT") if turned == sky else WaitPanel.weather_text(turned, world.climate()), "with a word, of the weather if that turned too")
	world.free()
	_reset_clock()


func test_fishing_follows_the_clock_between_casts() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 14)   # 17:00 at Galata: evening
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("galata_bridge")
	screen.setup("")
	# A save makes the real game follow the clock; the test keeps the save in memory.
	screen._clock_driven = true
	screen._clock_applied = WorldClock.at(Db.database(), Db.constants(), screen.spot(), Game.now_utc())
	screen.conditions.merge(screen._clock_applied, true)
	screen.apply_conditions()
	assert_eq(screen.conditions["slot"], "evening", "evening at the rail")
	Game.fixed_utc += 2.0 * 3600.0   # 19:00: night
	screen.phase = FishingScreen.Phase.WAIT
	screen.follow_clock()
	assert_eq(screen.conditions["slot"], "evening", "a cast in the water keeps its conditions")
	assert_true(screen._ui.status_label.text.contains("19:00"), "but the time moves on: %s" % screen._ui.status_label.text)
	screen.phase = FishingScreen.Phase.READY
	screen.follow_clock()
	assert_eq(screen.conditions["slot"], "night", "night before the next cast")
	screen.free()
	_reset_clock()


func test_the_times_to_wait_for_come_in_order() -> void:
	var galata := Db.record("spot", "galata_bridge")
	var now := _utc(2026, 12, 4, 12)   # 15:00 at Galata: day
	var c := WorldClock.choices(Db.database(), Db.constants(), galata, now, "day")
	assert_eq(c.size(), 3, "the three other times of day")
	assert_eq([c[0]["slot"], c[1]["slot"], c[2]["slot"]], ["evening", "night", "dawn"], "in the order they come, dawn tomorrow")
	for choice: Dictionary in c:
		var then := now + float(choice["in_s"])
		var t := WorldClock.at(Db.database(), Db.constants(), galata, then)
		assert_eq(t["slot"], choice["slot"], "waiting %.0f s gives %s" % [float(choice["in_s"]), choice["slot"]])
		assert_eq(choice["at"], "%02d:%02d" % [int(t["hour"]), int(t["minute"])], "which begins at the time shown")
		assert_true(WorldClock.at(Db.database(), Db.constants(), galata, then - 2.0)["slot"] != choice["slot"], "and not a moment sooner")


func test_fishing_waits_for_a_time_of_day() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 9)   # 12:00 at Galata: day
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("galata_bridge")
	screen.setup("")
	screen._set_phase(FishingScreen.Phase.READY)
	assert_true(not screen._ui.wait_button.visible, "not before the first fish, nor without the clock")
	screen.save["log"] = {"istavrit": {"count": 1}}
	screen._clock_driven = true   # as with a save; the test keeps the save in memory
	screen.follow_clock()
	screen._set_phase(FishingScreen.Phase.READY)
	assert_true(screen._ui.wait_button.visible, "after it, between casts, the key to wait")
	assert_eq(screen.conditions["slot"], "day", "midday at the rail")
	screen.open_wait()
	assert_eq(screen._ui.wait_panel.choice_texts().size(), 3, "it offers the other three times of day")
	screen.wait_for("night")
	assert_eq(screen.conditions["slot"], "night", "night falls at the rail")
	assert_true(screen._ui.toast_label.text.begins_with(tr("CLOCK_NOW_NIGHT")), "and the screen says so: %s" % screen._ui.toast_label.text)
	assert_true(screen._ui.status_label.text.contains("18:3"), "after the dusk: %s" % screen._ui.status_label.text)
	screen._set_phase(FishingScreen.Phase.WAIT)
	assert_true(not screen._ui.wait_button.visible, "no waiting with a cast in the water")
	screen.free()
	_reset_clock()


func test_conditions_set_by_hand_stay_set() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 9)   # 12:00 at Galata: day
	var world := WorldScreen.new()
	world.profile_path = ""
	world.setup()
	world.conditions["slot"] = "night"   # the debug menu's key
	world.stop_clock()
	world.apply_conditions()
	Game.fixed_utc += 2.0 * 3600.0
	world.follow_clock()
	assert_eq(world.conditions["slot"], "night", "the clock does not undo a slot set by hand")
	assert_true(world.clock_text().begins_with(tr("SLOT_NIGHT")), "and no time is shown")
	assert_true(not world.conditions.has("minute"), "so the fishing view gets the conditions without a time")
	world.free()
	# With a save, the fishing view follows the clock unless its conditions
	# came without a time.
	var path := "user://test_clock_save.json"
	var cases := [
		[{"slot": "night", "month": 12, "wind_dir": "NE", "wind_ms": 3.0}, false, "conditions without a time stay as they are set"],
		[{}, true, "no conditions: the clock's"],
		[WorldClock.at(Db.database(), Db.constants(), Db.record("spot", "galata_bridge"), Game.now_utc()), true, "the world's conditions keep following the clock"],
	]
	for case: Array in cases:
		var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
		screen.request = Game.fishing_request("galata_bridge", "", "", (case[0] as Dictionary).duplicate())
		screen.setup(path)
		assert_eq(screen._clock_driven, case[1], case[2])
		var slot := String(screen.conditions["slot"])
		Game.waited_s += 6.0 * 3600.0
		screen.follow_clock()
		assert_eq(screen.conditions["slot"] != slot, case[1], "six hours later the slot %s" % ("moved" if case[1] else "stayed"))
		Game.waited_s = 0.0
		screen.free()
	Profile.open("")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_reset_clock()


func test_the_almanac_reads_each_place_at_its_own_time() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 15)   # 18:00 in Istanbul, 16:00 in Naples
	var screen := AlmanacScreen.new()
	var here := WorldClock.at(Db.database(), Db.constants(), Db.record("spot", screen.spot_id()), Game.now_utc())
	assert_eq(screen.slot, String(here["slot"]), "the first place's time of day")
	screen.refresh()
	assert_true(screen._sub.text.contains(tr("ALMANAC_SUN") % [WorldClock.hhmm(here["rise_min"]), WorldClock.hhmm(here["set_min"])]), "with its sunrise and sunset: %s" % screen._sub.text)
	var spots: Array = Db.database()["spot"]
	for i in spots.size():
		if spots[i]["id"] == "napoli_moli":
			screen.spot_index = i - 1
	screen.step(1)
	assert_eq(int(screen.clock["hour"]), 16, "Naples is two hours behind Istanbul in December")
	assert_eq(screen.slot, "evening", "and it is evening there, before the 16:35 sunset")
	screen.free()
	_reset_clock()


func _evening_at_galata() -> float:
	var noon := _utc(2026, 12, 4, 9)   # 12:00 at Galata
	return noon + WorldClock.until(Db.database(), Db.constants(), Db.record("spot", "galata_bridge"), noon, "evening")


func test_waiting_for_the_time_of_day_it_is_takes_no_time() -> void:
	var galata := Db.record("spot", "galata_bridge")
	var noon := _utc(2026, 12, 4, 9)   # 12:00 at Galata: day
	assert_eq(WorldClock.until(Db.database(), Db.constants(), galata, noon, "day"), 0.0, "it is day already")
	assert_true(WorldClock.until(Db.database(), Db.constants(), galata, noon, "evening") > 0.0, "the evening is still to come")
	assert_eq(WaitPanel.waited_text("day", 0.0), tr("CLOCK_NOW_DAY"), "and nothing is said of hours waited")


func test_back_from_fishing_the_world_is_at_the_time_it_is() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 9)   # 12:00 at Galata: day
	var world := WorldScreen.new()
	world.profile_path = ""
	world.setup()
	world.pause()
	Game.waited_s += 7.0 * 3600.0   # the angler waited for the night at the rail
	var result := Game.empty_result()
	result["casts"] = 2
	world.resume(result)
	assert_eq(world.conditions["slot"], "night", "the world wakes up at night")
	assert_true(world.clock_text().begins_with("19:00"), "at the time it is: %s" % world.clock_text())
	assert_eq(world._clock.text, world.clock_text(), "on the clock key too")
	var summary := world._toast.text
	assert_true(summary.contains("2"), "with the trip in a toast: %s" % summary)
	world.follow_clock()   # the clock's next tick
	assert_eq(world._toast.text, summary, "which the clock does not cover a second later")
	world.free()
	_reset_clock()


func test_a_request_from_a_moment_ago_follows_the_clock_now() -> void:
	_reset_clock()
	var evening := _evening_at_galata()
	var asked := _at("galata_bridge", evening - 5.0)   # the world's conditions a moment before
	assert_eq(asked["slot"], "day", "asked in the day")
	Game.fixed_utc = evening
	var path := "user://test_clock_request.json"
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("galata_bridge", "", "", asked)
	screen.setup(path)
	assert_eq(screen.conditions["slot"], "evening", "the visit starts in the evening it is now")
	screen.free()
	Profile.open("")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_reset_clock()


func test_waiting_takes_conditions_set_by_hand_back_to_the_clock() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 9)   # 12:00 at Galata: day
	var world := WorldScreen.new()
	world.profile_path = ""
	world.setup()
	world.conditions["slot"] = "night"   # the debug menu's key
	world.stop_clock()
	world.apply_conditions()
	world.wait_for("day")
	assert_eq(world.conditions["slot"], "day", "back to the day it is")
	assert_eq(Game.waited_s, 0.0, "without waiting for tomorrow's")
	assert_true(world._toast.text.begins_with(tr("CLOCK_NOW_DAY")), "told in a word: %s" % world._toast.text)
	assert_true(world.clock_text().begins_with("12:00"), "and the time shows again: %s" % world.clock_text())
	world.free()
	_reset_clock()


func test_the_wait_panel_keeps_up_with_the_clock() -> void:
	_reset_clock()
	var evening := _evening_at_galata()
	Game.fixed_utc = evening - 30.0   # half a minute before the evening
	var world := WorldScreen.new()
	world.profile_path = ""
	world.setup()
	world.open_wait()
	assert_true(world._wait.choice_texts()[0].begins_with(tr("SLOT_EVENING")), "the evening comes first: %s" % str(world._wait.choice_texts()))
	Game.fixed_utc = evening
	world.follow_clock()
	assert_true(world._wait.visible, "the panel stays open as the evening begins")
	assert_eq(world._wait.choice_texts().size(), 3, "with three times of day")
	for key: String in world._wait.choice_texts():
		assert_true(not key.begins_with(tr("SLOT_EVENING")), "none of them the evening it now is: %s" % key)
	world.free()
	Game.fixed_utc = evening - 30.0
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("galata_bridge")
	screen.setup("")
	screen.save["log"] = {"istavrit": {"count": 1}}
	screen._clock_driven = true   # as with a save; the test keeps the save in memory
	screen.follow_clock()
	screen._set_phase(FishingScreen.Phase.READY)
	screen.open_wait()
	Game.fixed_utc = evening
	screen.follow_clock()
	assert_eq(screen.conditions["slot"], "evening", "evening at the rail")
	assert_true(screen._ui.wait_panel.visible, "the panel there stays open too")
	for key: String in screen._ui.wait_panel.choice_texts():
		assert_true(not key.begins_with(tr("SLOT_EVENING")), "and offers the times still to come: %s" % key)
	screen.free()
	_reset_clock()


func test_the_wait_panel_gives_way_to_the_other_panels() -> void:
	_reset_clock()
	Game.fixed_utc = _utc(2026, 12, 4, 9)   # 12:00 at Galata: day
	var world := WorldScreen.new()
	world.profile_path = ""
	world.setup()
	world.open_wait()
	for node: Node in world._hud.get_children():
		if node is Button and (node as Button).text == tr("BAG_TITLE"):
			(node as Button).pressed.emit()
	assert_true(world._bag.visible and not world._wait.visible, "the bag takes its place")
	world.free()
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("galata_bridge")
	screen.setup("")
	screen.save["log"] = {"istavrit": {"count": 1, "best_length_cm": 21.0, "best_weight_kg": 0.09, "first_seen": "2026-12-04"}}
	screen._clock_driven = true
	screen.follow_clock()
	screen._set_phase(FishingScreen.Phase.READY)
	for key: Button in [screen._ui.rig_button, screen._ui.log_button, screen._ui.settings_button, screen._ui.bait_button]:
		screen.open_wait()
		key.pressed.emit()
		assert_true(not screen._ui.wait_panel.visible, "%s closes the wait panel" % key.text)
		screen._ui.rig_panel.visible = false
		screen._ui.log_panel.visible = false
		screen._ui.settings_panel.visible = false
	screen.open_wait()
	screen.stop_clock()   # the debug menu
	assert_true(not screen._ui.wait_button.visible and not screen._ui.wait_panel.visible, "the panel goes with its key")
	screen.free()
	_reset_clock()
