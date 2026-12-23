extends "res://tests/test_base.gd"
## Fight feel (2026-12-12): a buzz that grows with the strain on the line,
## and a short slow motion at the catch.


func test_a_slack_line_does_not_buzz() -> void:
	var r := FightFeel.step(0.0, 0.4, 0.016, Db.constants())
	assert_eq(int(r["ms"]), 0, "no pulse below the threshold")


func test_the_buzz_comes_faster_and_longer_near_the_limit() -> void:
	var k := Db.constants()
	var low := FightFeel.step(0.0, 0.8, 0.016, k)
	var high := FightFeel.step(0.0, 1.0, 0.016, k)
	assert_true(int(low["ms"]) > 0 and int(high["ms"]) > int(low["ms"]), "longer pulse near the limit")
	assert_true(float(high["clock"]) < float(low["clock"]), "shorter gap near the limit")
	var wait := FightFeel.step(float(high["clock"]), 1.0, 0.016, k)
	assert_eq(int(wait["ms"]), 0, "no pulse until the gap has passed")


func test_the_pulse_rate_does_not_depend_on_the_frame_rate() -> void:
	var k := Db.constants()
	var counts := []
	for dt: float in [1.0 / 30.0, 1.0 / 60.0]:
		var clock := 0.0
		var n := 0
		for i in int(round(3.0 / dt)):
			var r := FightFeel.step(clock, 0.9, dt, k)
			clock = float(r["clock"])
			if int(r["ms"]) > 0:
				n += 1
		counts.append(n)
	assert_true(absi(int(counts[0]) - int(counts[1])) <= 1, "same pulses in 3 s at 30 and 60 fps")


func test_the_catch_slows_then_returns_to_normal_speed() -> void:
	var k := Db.constants()
	assert_near(FightFeel.landing_scale(0.0, k), float(k["FEEL_LAND_SLOW"]), "slow at the catch", 0.001)
	assert_true(FightFeel.landing_scale(0.5 * float(k["FEEL_LAND_S"]), k) < 1.0, "still easing back")
	assert_eq(FightFeel.landing_scale(float(k["FEEL_LAND_S"]), k), 1.0, "normal speed after the span")


func test_the_strike_all_but_stops_the_clock_for_a_blink() -> void:
	var k := Db.constants()
	assert_near(FightFeel.moment_scale("strike", 0.0, k), float(k["FEEL_STRIKE_SLOW"]), "held as the hook goes home", 0.001)
	assert_near(FightFeel.moment_scale("strike", float(k["FEEL_STRIKE_HOLD_S"]), k), float(k["FEEL_STRIKE_SLOW"]), "held to the end of the hold", 0.001)
	assert_eq(FightFeel.moment_scale("strike", float(k["FEEL_STRIKE_S"]), k), 1.0, "then the clock runs again")
	assert_true(float(k["FEEL_STRIKE_S"]) < 0.4, "too short to cost the player a reaction")


func test_a_jump_is_slowed_while_the_fish_is_in_the_air() -> void:
	var k := Db.constants()
	assert_near(FightFeel.moment_scale("jump", 0.3, k), float(k["FEEL_JUMP_SLOW"]), "slow in the air", 0.001)
	assert_eq(FightFeel.moment_scale("jump", float(k["FEEL_JUMP_S"]), k), 1.0, "normal speed after it")
	assert_eq(FightFeel.moment_scale("land", 0.0, k), FightFeel.landing_scale(0.0, k), "the catch keeps its own curve")
	assert_eq(FightFeel.moment_scale("", 0.1, k), 1.0, "no moment, no change")


func test_the_strike_is_named_by_its_timing() -> void:
	var k := Db.constants()
	assert_eq(FightFeel.strike_word(1.0, k), "FEEL_STRIKE_PERFECT", "in the middle of the window")
	assert_eq(FightFeel.strike_word(0.6, k), "FEEL_STRIKE_GOOD", "near it")
	assert_eq(FightFeel.strike_word(0.05, k), "FEEL_STRIKE_BARELY", "at its edge")
