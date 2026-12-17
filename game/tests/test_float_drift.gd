extends "res://tests/test_base.gd"
## The drifting float (2026-12-17): from the shore, a float whose line is given
## out travels with the position's current along the edge.


func _cond() -> Dictionary:
	return {"slot": "dawn", "month": 10, "wind_dir": "NE", "wind_ms": 3}


## The Karaköy end of the Galata Bridge, current 10.
func _ctx(rig: String = "float", species: String = "istavrit", position: String = "karakoy_east") -> Dictionary:
	return FightSetup.build(Db.database(), species, rig, position, 0.5, _cond(), {"cast_m": 30.0})


func _species() -> Array:
	return Db.database()["species"]


func test_the_current_sets_the_float_s_speed() -> void:
	var k := Db.constants()
	var w := WaitSim.new(_ctx(), k, [], 30.0, 1)
	assert_near(w.float_drift_ms, float(k["FLOAT_DRIFT_PER_CURRENT"]) * 10.0, "current 10 at the Karaköy end", 0.0001)
	var strong := WaitSim.new(_ctx("float", "istavrit", "sarayburnu_tip"), k, [], 30.0, 1)
	assert_true(strong.float_drift_ms > w.float_drift_ms, "Sarayburnu's tip runs faster (current 16)")
	assert_near(WaitSim.new(_ctx("capari"), k, [], 30.0, 1).float_drift_ms, 0.0, "a lure does not drift", 0.0001)
	assert_near(WaitSim.new(_ctx("bottom"), k, [], 30.0, 1).float_drift_ms, 0.0, "nor does a bait on the bottom", 0.0001)


func test_given_line_the_float_travels_along_the_edge_until_the_end_of_the_drift() -> void:
	var k := Db.constants()
	var w := WaitSim.new(_ctx(), k, [], 30.0, 1)
	for i in 50:
		w.advance(0.1, {"reel": 0.0})
	assert_near(w.float_drift_m, 0.0, "the bail shut, it stays", 0.0001)
	for i in 50:
		w.advance(0.1, {"reel": 0.0, "drift": true})
	assert_near(w.float_drift_m, w.float_drift_ms * 5.0, "five seconds of line given", 0.05)
	assert_true(w.snapshot()["drifting"], "and the snapshot says it moves")
	assert_near(w.lure_distance_m, 30.0, "as far out as before", 0.0001)
	assert_near(w.lure_x(), w.lure_x0 + w.lure_x_per_m * 30.0 + w.float_drift_m, "to the right of the cast's line", 0.0001)
	for i in 3000:
		w.advance(0.1, {"reel": 0.0, "drift": true})
		if w.is_over():
			break
	assert_near(w.float_drift_m, float(k["FLOAT_DRIFT_MAX_M"]), "it stops at the end of the drift", 0.0001)
	assert_true(not w.drifting, "and no longer moves")


func test_reeling_stops_the_drift_and_draws_the_float_back() -> void:
	var w := WaitSim.new(_ctx(), Db.constants(), [], 30.0, 1)
	for i in 100:
		w.advance(0.1, {"reel": 0.0, "drift": true})
	var along := w.float_drift_m
	for i in 20:
		w.advance(0.1, {"reel": 1.0, "drift": true})
	assert_true(not w.drifting, "reeling, the float does not drift")
	assert_true(w.lure_distance_m < 30.0, "it comes in")
	assert_near(w.float_drift_m / along, w.lure_distance_m / 30.0, "along the line to the angler", 0.001)


func test_a_drifting_float_meets_more_fish() -> void:
	var k := Db.constants()
	assert_near(FloatDrift.ground_gain(k, 0.0), 1.0, "still water, no gain", 0.0001)
	assert_near(FloatDrift.ground_gain(k, 10.0), 1.0 + float(k["FLOAT_DRIFT_GAIN"]), "capped", 0.0001)
	# The time to the first take, over 40 casts each way.
	var wait_s := {"still": 0.0, "drift": 0.0}
	for mode: String in wait_s:
		for s in 40:
			var w := WaitSim.new(_ctx(), k, _species(), 30.0, 100 + s)
			for i in 1800:
				w.advance(0.1, {"reel": 0.0, "drift": mode == "drift"})
				if w.phase == WaitSim.PHASE_TAKE or w.is_over():
					break
			wait_s[mode] += w.time_s / 40.0
	assert_true(wait_s["drift"] < wait_s["still"] * 0.9, "the first take comes sooner while drifting (%.1f s against %.1f s)" % [wait_s["drift"], wait_s["still"]])


func test_a_long_drift_hooks_worse() -> void:
	var k := Db.constants()
	assert_near(FloatDrift.hook_factor(k, 0.0), 1.0, "no drift, the usual hook", 0.0001)
	assert_near(FloatDrift.hook_factor(k, float(k["FLOAT_DRIFT_MAX_M"])), 1.0 - float(k["FLOAT_DRIFT_HOOK_LOSS"]), "the end of the drift", 0.0001)
	var hook := {}
	for drift: bool in [false, true]:
		var w := WaitSim.new(_ctx(), k, _species(), 30.0, 7)
		for i in 3000:
			w.advance(0.1, {"reel": 0.0, "drift": drift})
			if w.float_drift_m >= float(k["FLOAT_DRIFT_MAX_M"]) or not drift:
				break
		w.force_take("istavrit")
		while w.phase == WaitSim.PHASE_TAKE and float(w.snapshot()["take_progress"]) < 0.5:
			w.advance(WaitSim.DT, {"reel": 0.0})
		w.advance(WaitSim.DT, {"reel": 0.0, "strike": true})
		for e: Dictionary in w.events:
			if e["event"] in ["hooked", "hook_failed"]:
				hook[drift] = float(e["stage_hook"]["hook"])
	assert_true(hook.has(false) and hook.has(true), "both strikes were made")
	assert_near(hook[true] / hook[false], 1.0 - float(k["FLOAT_DRIFT_HOOK_LOSS"]), "the belly in the line costs the hook", 0.02)


func test_the_float_settles_even_on_a_slow_frame_rate() -> void:
	# Seen 2026-12-17 at 7 frames a second: after a take the float swung ever
	# wider and left the water. Stepped at most 1/60 s at a time, it settles.
	var s := Vector2(18.0, 0.0)
	for i in 40:
		s = FishingScreen.spring_step(s.x, s.y, 0.0, 80.0, 10.0, 0.25)
	assert_true(absf(s.x) < 0.5, "back at the surface after 10 s of quarter-second frames (%.2f)" % s.x)
	var fast := Vector2(18.0, 0.0)
	for i in 600:
		fast = FishingScreen.spring_step(fast.x, fast.y, 0.0, 80.0, 10.0, 1.0 / 60.0)
	assert_near(s.x, fast.x, "the same as at 60 frames a second", 0.05)
