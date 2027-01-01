extends "res://tests/test_base.gd"
## A fish takes only a hook its mouth goes round (2027-01-01): one with too
## small a mouth pulls at the bait, so a strike in time is not lost to
## something the angler could not see. And how well every bait bites here now.

const EVENING := {"slot": "evening", "month": 6, "wind_dir": "SW", "wind_ms": 3}


func _wait(rig: String, seed_value: int, position := "karakoy_east", cast_m := 30.0) -> WaitSim:
	var s := FishingSession.new(Db.database(), Db.constants(), rig, position, EVENING)
	s.seed_counter = seed_value
	return s.start_wait(s.context("istavrit"), cast_m, 0.0)


func test_a_mouth_too_small_for_the_hook_only_pulls_at_the_bait() -> void:
	var pulls := 0
	for i in 20:
		var w := _wait("bottom", i)
		while not w.is_over() and w.time_s < 120.0:
			w.advance(WaitSim.DT, {"reel": 0.0})
		for e: Dictionary in w.events:
			if e.get("species_id", "") == "izmarit":
				assert_eq(e["event"], "nibble", "an izmarit's mouth does not go round the bottom hook")
				pulls += 1 if e.get("mouth", false) else 0
	assert_true(pulls >= 5, "it is seen pulling at the bait instead (%d times)" % pulls)


func test_once_it_is_in_the_mouth_the_strike_decides() -> void:
	for id: String in ["istavrit", "izmarit"]:
		var hooked := 0
		for i in 60:
			var w := _wait("float", i, "karakoy_east", 20.0)
			w.force_take(id)
			while float(w.snapshot()["take_progress"]) < 0.5:
				w.step()
			w.advance(0.0, {"strike": true})
			hooked += 1 if w.phase == WaitSim.PHASE_HOOKED else 0
		assert_true(hooked >= 50, "%s: a strike in time hooks it (%d of 60)" % [id, hooked])


func test_a_failed_strike_says_whether_it_was_early() -> void:
	var said := {}
	for i in 60:
		for at: float in [0.02, 0.9]:
			var w := _wait("float", i, "karakoy_east", 20.0)
			w.force_take("istavrit")
			while float(w.snapshot()["take_progress"]) < at:
				w.step()
			w.advance(0.0, {"strike": true})
			if w.events[-1]["event"] == "hook_failed":
				said[at] = w.events[-1]["early"]
	assert_eq(said, {0.02: true, 0.9: false}, "before the middle of the window is early, after it late")


func _forecast(rig: String, item: String, position: String, cond: Dictionary) -> Dictionary:
	return BiteForecast.of(Db.database(), Db.constants(), {"rig": rig, "item_id": item, "float_bait": item if FightSetup.is_bait_rig(rig) else ""}, position, cond)


func test_the_forecast_follows_the_place_the_hour_and_the_season() -> void:
	assert_eq(_forecast("capari", "capari_rig", "karakoy_east", EVENING)["level"], 3, "istavrit crowd a sabiki at Galata in the evening")
	assert_eq(_forecast("spin", "spin_minnow", "karakoy_east", {"slot": "day", "month": 6, "wind_dir": "SW", "wind_ms": 3})["level"], 0, "no bluefish at noon in June")
	assert_true(int(_forecast("spin", "spin_minnow", "karakoy_east", {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3})["level"]) >= 2, "they run in October")
	assert_eq(_forecast("spin", "spin_minnow", "banus_benabola", EVENING)["level"], 0, "nothing at Puerto Banús takes a minnow")
	assert_eq(_forecast("capari", "capari_rig", "karakoy_east", EVENING)["species_id"], "istavrit", "and it names the fish")


func test_the_forecast_agrees_with_the_water() -> void:
	# The fish hooked in ten simulated hours are about as many as it says.
	var per_min := float(_forecast("float", "shrimp", "moda_inciburnu", EVENING)["per_min"])
	var takes := 0
	var total_s := 0.0
	for i in 60:
		var s := FishingSession.new(Db.database(), Db.constants(), "float", "moda_inciburnu", EVENING)
		s.seed_counter = i
		s.float_depth_m = BiteForecast.of(Db.database(), Db.constants(), {"rig": "float", "item_id": "shrimp", "float_bait": "shrimp"}, "moda_inciburnu", EVENING)["depth_m"]
		var w := s.start_wait(s.context("istavrit"), BiteForecast.CAST_M, 0.0)
		while w.phase != WaitSim.PHASE_TAKE and w.time_s < 300.0:
			w.advance(WaitSim.DT, {"reel": 0.0})
		total_s += w.time_s
		takes += 1 if w.phase == WaitSim.PHASE_TAKE and String(w._take.get("kind", "")) == "" else 0
	assert_near(takes * 60.0 / total_s, per_min, "takes a minute", per_min * 0.35)


func test_every_bait_in_the_box_shows_how_it_bites() -> void:
	var screen := FishingScreen.new()
	screen.save_enabled = false
	Engine.get_main_loop().root.add_child(screen)
	screen.open_baiting()
	for o: Dictionary in screen._bait_screen.options:
		assert_true(int(o["bites"]) in [0, 1, 2, 3], "%s has a level" % o["item_id"])
	assert_eq(screen._bait_screen.find_children("*", "BitePips", true, false).size(), FightSetup.TACKLES.size() + screen._bait_screen._cards.get_child_count(), "on every tray and every compartment")
	screen.free()


func test_two_casts_without_a_fish_point_to_what_bites_better() -> void:
	for c: Array in [["spin", true], ["capari", false]]:
		var screen := FishingScreen.new()
		screen.save_enabled = false
		Engine.get_main_loop().root.add_child(screen)
		screen.save["log"] = {"istavrit": {"count": 1}}
		screen.set_rig(c[0], "karakoy_east")
		screen.conditions.merge({"slot": "day", "month": 6, "wind_dir": "SW", "wind_ms": 3}, true)
		screen.apply_conditions()
		for cast in 2:
			screen.cast_with_power(0.7)
			screen._flight_s = screen._flight_total_s
			screen._land_lure()
			screen._wait.time_s = 20.0
			screen._ui.toast_label.text = ""
			screen.reel_in()
			assert_eq(screen._ui.toast_label.text == tr("FISH_QUIET_HINT"), c[1] and cast == 1, "%s at Galata at noon in June, cast %d" % [c[0], cast + 1])
		screen.free()
