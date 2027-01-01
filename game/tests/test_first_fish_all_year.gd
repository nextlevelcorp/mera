extends "res://tests/test_base.gd"
## A newcomer can land a first fish at the Galata Bridge in any month
## (2026-12-11). Zengin (2009) records horse mackerel and picarel at the
## bridge all year; their temperature minima used to keep both away from
## January to April, so a first trip in winter rarely saw a take.


func test_the_fish_found_at_the_bridge_all_year_are_there_every_month() -> void:
	var spot := Db.record("spot", "galata_bridge")
	for id: String in ["istavrit", "izmarit"]:
		var sp := Db.record("species", id)
		for month in 12:
			var temp := float(spot["water_temp_by_month_c"][month])
			var theta := CatchModel.band(temp, float(sp["temp_min_c"]), float(sp["temp_max_c"]), float(Db.constants()["TEMP_M"]))
			# August's 24.2 °C is a little over the maxima (24): nearly all there.
			assert_true(theta >= 0.9, "%s at the bridge in month %d (%.1f °C, %.2f)" % [id, month + 1, temp, theta])


## A newcomer's first trip by day, the slowest time: the sabiki at the
## Karaköy end, a strike 0.6 to 1.5 s after a take, 12 s to cast again.
## True when a fish is hooked within five minutes.
func _hooks_within_five_minutes(month: int, seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cond := {"slot": "day", "month": month, "wind_dir": "NE", "wind_ms": 3}
	var t := 6.0
	var cast := 0
	while t < 300.0:
		var ctx := FightSetup.build(Db.database(), "istavrit", "capari", "karakoy_east", 0.5, cond)
		var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 18.0, seed_value * 101 + cast)
		w.beginner = true
		cast += 1
		var strike_at := -1.0
		while not w.is_over() and t < 300.0:
			if w.phase == WaitSim.PHASE_TAKE and strike_at < 0.0:
				strike_at = w.time_s + rng.randf_range(0.6, 1.5)
			elif w.phase != WaitSim.PHASE_TAKE:
				strike_at = -1.0
			var strike := strike_at >= 0.0 and w.time_s >= strike_at
			var before := w.time_s
			w.advance(1.0 / 30.0, {"strike": strike})
			t += w.time_s - before
		if w.phase == WaitSim.PHASE_HOOKED:
			return true
		t += 12.0
	return false


func test_a_newcomer_hooks_a_fish_within_five_minutes_all_year() -> void:
	var hooked := 0
	for month: int in [2, 3, 7]:
		for seed_value in 20:
			hooked += 1 if _hooks_within_five_minutes(month, seed_value) else 0
	assert_true(hooked >= 45, "%d of 60 newcomers hooked a fish within five minutes, by day in February, March and July" % hooked)


func test_beginners_luck_ends_with_the_first_fish_and_is_not_in_a_challenge() -> void:
	for c: Array in [[{}, "", true], [{"istavrit": {"count": 1}}, "", false], [{}, "a link", false]]:
		var screen := FishingScreen.new()
		screen.save_enabled = false
		Engine.get_main_loop().root.add_child(screen)
		screen.save["log"] = c[0]
		screen.challenge = {} if c[1] == "" else {"id": c[1]}
		screen._session.beginner = not bool(c[2])
		screen.cast_with_power(0.7)
		screen._flight_s = screen._flight_total_s
		screen._land_lure()
		assert_eq(screen._wait.beginner, c[2], "log %s, challenge '%s'" % [c[0], c[1]])
		screen.free()


func test_a_newcomer_whose_lure_lies_near_the_bottom_is_told_to_reel() -> void:
	assert_true(FishingScreen.needs_reel_hint(true, 17.2, 19.0, 9.0), "17 m of 19 m, the reel still for 9 s")
	assert_true(not FishingScreen.needs_reel_hint(true, 6.0, 19.0, 60.0), "fishing mid-water")
	assert_true(not FishingScreen.needs_reel_hint(true, 17.2, 19.0, 3.0), "the reel was turned a moment ago")
	assert_true(not FishingScreen.needs_reel_hint(false, 17.2, 19.0, 60.0), "not after the first fish")


func test_a_newcomer_sees_the_intro_once_and_only_before_the_first_fish() -> void:
	var main_script := load("res://scenes/main.gd")
	assert_true(main_script.needs_intro({"log": {}}, false), "an empty log, not yet seen")
	assert_true(not main_script.needs_intro({"log": {}}, true), "already seen in this run")
	assert_true(not main_script.needs_intro({"log": {"scad": {}}}, false), "a fish in the log")


func test_the_first_fish_of_a_newcomer_trip_is_celebrated_once() -> void:
	assert_true(FishingScreen.first_fish_moment(true, false, FightSim.OUTCOME_LANDED), "a newcomer lands a fish")
	assert_true(not FishingScreen.first_fish_moment(true, true, FightSim.OUTCOME_LANDED), "the second fish of that trip")
	assert_true(not FishingScreen.first_fish_moment(false, false, FightSim.OUTCOME_LANDED), "a trip that began with fish in the log")
	assert_true(not FishingScreen.first_fish_moment(true, false, FightSim.OUTCOME_LINE_BREAK), "a broken line")
