extends "res://tests/test_base.gd"
## The first five minutes (owner, 2027-01-02): what a newcomer meets before
## the first fish, played from an empty save.


func _foggy_utc(spot: Dictionary) -> float:
	var utc := 1798761600.0   # 2027-01-01
	for h in 24 * 365:
		if WorldClock.at(Db.database(), Db.constants(), spot, utc)["weather"] == "fog":
			return utc
		utc += 3600.0
	return NAN


func test_the_first_trip_is_in_clear_weather() -> void:
	var spot := Db.record("spot", "sesimbra_port")
	var utc := _foggy_utc(spot)
	assert_true(not is_nan(utc), "there is fog there some day")
	var real := WorldClock.at(Db.database(), Db.constants(), spot, utc)
	var fair := WorldClock.at(Db.database(), Db.constants(), spot, utc, true)
	assert_eq(String(fair["weather"]), "clear", "not for a newcomer")
	for key: String in ["slot", "hour", "minute", "month"]:
		assert_eq(fair[key], real[key], "%s stays the real one" % key)
	var was := Profile.save
	Profile.save = SaveGame.fresh()
	assert_true(Profile.newcomer(), "an empty log is a newcomer's")
	Profile.save["log"]["lufer"] = {"count": 1}
	assert_true(not Profile.newcomer(), "a fish ends that")
	Profile.save = was


func _screen(slot: String) -> FishingScreen:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.save_enabled = false
	screen.request = Game.fishing_request("sesimbra_port", "", "", {"slot": slot, "month": 1, "wind_dir": "N", "wind_ms": 3})
	screen.setup("")
	screen._time = 30.0
	screen._toast_s = 0.0
	return screen


func test_the_screen_asks_for_one_thing_until_it_is_done() -> void:
	for slot: String in ["day", "night"]:   # the gulls roost at night, the hints do not
		var screen := _screen(slot)
		var said := func() -> String:
			screen._step_hints()
			return screen._ui.toast_label.text if screen._toast_s > 60.0 else ""
		assert_eq(said.call(), screen.tr("FISH_CAST_HINT"), "%s: hold Cast" % slot)
		screen.cast_with_power(0.7)
		assert_eq(said.call(), "", "%s: cast, it is done" % slot)
		screen._flight_s = screen._flight_total_s
		screen._land_lure()
		screen._step_wait(0.01)
		assert_eq(said.call(), screen.tr("FISH_WAIT_HINT"), "%s: now wait" % slot)
		screen._toast("Something else", 2.0)
		assert_eq(said.call(), "", "%s: it gives way" % slot)
		screen._toast_s = 0.0
		assert_eq(said.call(), screen.tr("FISH_WAIT_HINT"), "%s: and comes back" % slot)
		screen._wait_state["phase"] = WaitSim.PHASE_TAKE
		assert_eq(said.call(), "", "%s: not while a fish has it" % slot)
		screen.save["log"] = {"scad": {"count": 1}}
		screen._wait_state["phase"] = WaitSim.PHASE_FISHING
		assert_eq(said.call(), "", "%s: not after the first fish" % slot)
		screen.free()


func _wait(seed_value: int, beginner: bool) -> WaitSim:
	var ctx := FightSetup.build(Db.database(), "istavrit", "capari", "sesimbra_breakwater", 0.5, {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3})
	var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 50.0, seed_value)
	w.beginner = beginner
	return w


func test_a_newcomers_curious_tap_frightens_no_fish() -> void:
	for beginner: bool in [true, false]:
		var w := _wait(1, beginner)
		w.advance(0.1, {"strike": true})
		assert_eq(w._wary_until > w.time_s, not beginner, "beginner %s" % beginner)


func test_a_newcomers_strike_holds() -> void:
	var held := {true: 0, false: 0}
	for beginner: bool in held:
		for i in 60:
			var w := _wait(i, beginner)
			w._open_take("istavrit")
			w.advance(0.3, {})   # early in the window
			if w.phase == WaitSim.PHASE_TAKE:
				w.advance(0.02, {"strike": true})
				held[beginner] += 1 if w.phase == WaitSim.PHASE_HOOKED else 0
	assert_true(held[true] >= 50 and held[true] > held[false] + 10, "%d of 60 hold for a newcomer, %d later" % [held[true], held[false]])


func test_a_newcomers_first_bite_is_a_fish_and_waits_to_be_read() -> void:
	var kinds: Array[String] = []
	for i in 40:
		var w := _wait(i, true)
		while w.phase == WaitSim.PHASE_FISHING and w.time_s < 200.0:
			w.advance(0.1, {})
		if w.phase == WaitSim.PHASE_TAKE:
			kinds.append(String(w._take.get("kind", "fish")))
			w.advance(2.5, {})   # read what it says, then tap
			assert_eq(w.phase, WaitSim.PHASE_TAKE, "seed %d: still on after 2.5 s" % i)
	assert_true(kinds.size() > 25, "%d bites" % kinds.size())
	assert_eq(kinds.count("fish"), kinds.size(), "no weed and no snag")


func test_the_first_fight_asks_for_the_reel_first() -> void:
	var screen := _screen("day")
	screen.cast_with_power(0.7)
	screen.force_bite("istavrit")
	screen.phase = FishingScreen.Phase.FIGHT
	assert_eq(screen.standing_hint(), "FIGHT_REEL_HINT", "hold the reel")
	screen._first_reel_s = FishingScreen.FIRST_REEL_S
	assert_eq(screen.standing_hint(), "", "held: now the finer things")
	screen.free()


func test_a_newcomers_first_fight_goes_wrong_less_by_chance() -> void:
	var k := Db.constants()
	var landed := {true: 0, false: 0}
	for beginner: bool in landed:
		var session := FishingSession.new(Db.database(), k, "capari", "sesimbra_breakwater", {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3})
		session.beginner = beginner
		for i in 40:
			session.seed_counter = i
			var ctx := FightSetup.build(Db.database(), "sargoz", "capari", "sesimbra_breakwater", 0.3, {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3}, {"hook_distance_m": 30.0, "cast_m": 30.0})
			var sim := session.start_fight(ctx).sim
			while not sim.is_over() and sim.time_s < 200.0:   # only holds the reel
				sim.step({"reel": 1.0, "rod": 0.0, "drag_kg": float(ctx["play"]["drag_kg"])})
			landed[beginner] += 1 if sim.outcome == FightSim.OUTCOME_LANDED else 0
	assert_true(landed[true] >= landed[false] + 8, "%d of 40 landed by a newcomer, %d later" % [landed[true], landed[false]])


func test_a_newcomers_fish_is_one_to_keep() -> void:
	var small := {true: 0, false: 0}
	for beginner: bool in small:
		var session := FishingSession.new(Db.database(), Db.constants(), "capari", "sesimbra_breakwater", {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3})
		session.beginner = beginner
		for i in 20:
			var ctx := session.fight_context({"species_id": "istavrit", "u": i / 20.0, "distance_m": 30.0, "timing_quality": 1.0})
			var cms: Array = [float(ctx["play"]["fish_length_cm"])]
			for x: Dictionary in session.sabiki_extras(ctx):
				cms.append(float(x["length_cm"]))
			var legal := float(Regulations.rule(Db.database(), session.jurisdiction(), "istavrit")["min_length_cm"])
			small[beginner] += cms.filter(func(cm: float) -> bool: return cm < legal).size()
	assert_eq(small[true], 0, "none the law sends back")
	assert_true(small[false] > 5, "later the sea is the sea: %d" % small[false])


func test_the_first_fish_is_praised_by_the_homes_own_angler() -> void:
	for pair: Array in [["istanbul", "Hasan"], ["sesimbra", "João"]]:
		var key := String(Homes.of(Db.constants(), pair[0])["first_key"])
		assert_true(String(TranslationServer.get_translation_object("en").get_message(key)).begins_with(pair[1]), "%s: %s" % [pair[0], key])
