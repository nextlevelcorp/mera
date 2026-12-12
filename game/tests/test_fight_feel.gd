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
