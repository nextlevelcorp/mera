extends "res://tests/test_base.gd"
## The tide (2026-12-25): Saint-Malo has one of the greatest in Europe, and
## there the depth, the current and the fish's appetite follow it. The curve
## is a fit of two waves, so it is checked against published figures.

const MEAN_M := 6.76   ## Saint-Malo's mean level over the chart datum (maree.info 52, from SHOM)
const HOUR := 3600.0


func _malo() -> Dictionary:
	return Db.record("spot", "saint_malo")


func _utc(date: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(date))


## Highest and lowest level in a stretch of time: {high, low, high_s, highs}.
func _swing(from_s: float, hours: float) -> Dictionary:
	var t: Dictionary = _malo()["tide"]
	var out := {"high": -99.0, "low": 99.0, "high_s": 0.0, "highs": 0}
	var s := from_s
	while s < from_s + hours * HOUR:
		var h := Tide.level(t, s)
		if h > float(out["high"]):
			out["high"] = h
			out["high_s"] = s
		out["low"] = minf(float(out["low"]), h)
		if Tide.level(t, s - 300.0) < h and Tide.level(t, s + 300.0) <= h:
			out["highs"] = int(out["highs"]) + 1
		s += 300.0
	return out


func test_only_saint_malo_has_a_tide() -> void:
	for s: Dictionary in Db.database()["spot"]:
		assert_eq(s.has("tide"), s["id"] == "saint_malo", "%s" % s["id"])


func test_the_range_is_the_published_one() -> void:
	# Coefficient 95, a mean spring: 10.55 m; 45, a mean neap: 5.0 m.
	var spring := _swing(_utc("2026-09-28T00:00:00"), 25.0)
	var neap := _swing(_utc("2026-10-05T12:00:00"), 25.0)
	assert_near(float(spring["high"]) - float(spring["low"]), 10.55, "a mean spring tide", 0.4)
	assert_near(float(neap["high"]) - float(neap["low"]), 5.0, "a mean neap tide", 0.6)
	assert_eq(int(spring["highs"]), 2, "two high waters a day")


func test_high_water_comes_when_the_tables_say() -> void:
	# 26 September 2026: 8:20 French time, 12.15 m.
	var s := _swing(_utc("2026-09-26T02:00:00"), 8.0)
	assert_near(float(s["high_s"]), _utc("2026-09-26T06:20:00"), "within three quarters of an hour", 45.0 * 60.0)
	assert_near(MEAN_M + float(s["high"]), 12.15, "its height", 0.6)


func test_the_great_tides_fall_on_the_published_days() -> void:
	# st-malo.com's great tides of 2026: 19-22 March, 13-15 August, 27-29 September.
	for days: Array in [["2026-03-14", "2026-03-19", "2026-03-22"], ["2026-08-08", "2026-08-13", "2026-08-15"], ["2026-09-22", "2026-09-27", "2026-09-29"]]:
		var best := 0.0
		var at := 0.0
		for d in 14:
			var from := _utc(days[0] + "T00:00:00") + d * 24.0 * HOUR
			var s := _swing(from, 25.0)
			if float(s["high"]) - float(s["low"]) > best:
				best = float(s["high"]) - float(s["low"])
				at = from
		assert_true(at >= _utc(days[1] + "T00:00:00") - 36.0 * HOUR and at <= _utc(days[2] + "T00:00:00") + 36.0 * HOUR,
			"the greatest near %s: %s" % [days[1], Time.get_datetime_string_from_unix_time(int(at))])


func test_the_water_stands_still_at_its_ends_and_runs_between() -> void:
	var t: Dictionary = _malo()["tide"]
	var high := Tide.turn(t, _utc("2026-09-28T03:00:00"), true)
	assert_true(absf(Tide.flow(t, high)) < 0.03, "still at high water")
	assert_true(Tide.flow(t, high - 3.1 * HOUR) > 0.8, "rising hard three hours before")
	assert_true(Tide.flow(t, high + 3.1 * HOUR) < -0.8, "falling hard three hours after")
	var low := Tide.turn(t, high, false)
	assert_true(low - high > 5.5 * HOUR and low - high < 7.0 * HOUR, "low water about six hours later")
	assert_true(Tide.level(t, low) < -4.5, "and low")


func test_the_clock_gives_the_tide_where_there_is_one() -> void:
	var now := _utc("2026-09-28T04:30:00")
	var c := WorldClock.at(Db.database(), Db.constants(), _malo(), now)
	assert_true(c.has("tide"), "at Saint-Malo")
	assert_near(float((c.get("tide", {}) as Dictionary).get("level_m", 99.0)), Tide.level(_malo()["tide"], now), "its level", 1e-6)
	assert_true(not WorldClock.at(Db.database(), Db.constants(), Db.record("spot", "galata_bridge"), now).has("tide"), "not on the Bosphorus")


func _position(id: String, conditions: Dictionary) -> Dictionary:
	return FightSetup.build(Db.database(), "lieu", "spin", id, 0.5, conditions, {}, Db.constants())["position"]


func _cond(level_m: float, flow: float) -> Dictionary:
	return {"slot": "day", "month": 9, "wind_dir": "W", "wind_ms": 3, "tide": {"level_m": level_m, "flow": flow}}


func test_the_depth_follows_the_tide() -> void:
	var usual := _position("malo_noires", {"slot": "day", "month": 9, "wind_dir": "W", "wind_ms": 3})
	assert_eq(usual, (_malo()["positions"] as Array)[0], "without a tide the record itself")
	var high := _position("malo_noires", _cond(5.0, 0.0))
	var low := _position("malo_noires", _cond(-5.0, 0.0))
	for i in 3:
		var d := float(usual["depth_profile"][i]["depth_m"])
		assert_near(float(high["depth_profile"][i]["depth_m"]), d + 5.0, "deeper at high water", 1e-6)
		assert_near(float(low["depth_profile"][i]["depth_m"]), maxf(d - 5.0, d * float(Db.constants()["TIDE_DEPTH_MIN"])), "shallower at low water, never dry", 1e-6)
	# On the sand the angler walks down with the edge.
	var sand := _position("malo_sillon", _cond(-5.0, 0.0))
	assert_true(float(sand["depth_profile"][2]["depth_m"]) > 8.0, "the beach changes little: %s" % str(sand["depth_profile"]))
	assert_eq((_malo()["positions"] as Array)[0]["depth_profile"][0]["depth_m"], usual["depth_profile"][0]["depth_m"], "the data is left as it was")


func test_every_position_there_keeps_water_and_a_seabed_that_only_deepens() -> void:
	for p: Dictionary in _malo()["positions"]:
		for level: float in [-6.5, -3.0, 0.0, 3.0, 6.5]:
			var prof: Array = _position(p["id"], _cond(level, 0.5))["depth_profile"]
			assert_true(float(prof[0]["depth_m"]) > 0.4, "%s at %+.1f: water at the edge" % [p["id"], level])
			for i in range(1, prof.size()):
				assert_true(float(prof[i]["depth_m"]) >= float(prof[i - 1]["depth_m"]), "%s at %+.1f deepens" % [p["id"], level])


func test_the_current_and_the_appetite_follow_the_flow() -> void:
	var still := _position("malo_noires", _cond(5.0, 0.0))
	var run := _position("malo_noires", _cond(0.0, -1.0))
	assert_true(float(still["current"]) < 0.5 * float(run["current"]), "slack water hardly pulls")
	assert_near(float(run["current"]), 9.0, "at its strongest the position's own current", 1e-6)
	var k := Db.constants()
	assert_true(Tide.appetite(k, _cond(5.0, 0.0)) < 1.0 and Tide.appetite(k, _cond(0.0, 1.0)) > 1.0, "moving water feeds")
	assert_eq(Tide.appetite(k, {"slot": "day"}), 1.0, "no tide, no change")
	var ctx := FightSetup.build(Db.database(), "lieu", "spin", "malo_varde", 0.5, _cond(0.0, 0.0), {}, k)
	var slack := float(CatchModel.resolve(ctx, k)["presence"]["presence"])
	ctx["conditions"] = _cond(0.0, 1.0)
	assert_near(float(CatchModel.resolve(ctx, k)["presence"]["presence"]) / slack, Tide.appetite(k, _cond(0.0, 1.0)) / Tide.appetite(k, _cond(0.0, 0.0)), "in the catch model", 1e-4)


func test_a_wall_stands_higher_over_low_water() -> void:
	var k := Db.constants()
	var low := _position("malo_noires", _cond(-5.0, 0.0))
	var high := _position("malo_noires", _cond(5.0, 0.0))
	assert_true(float(low["drop_m"]) > 2.0, "the quay is high over the sea at low water")
	assert_true(float(high["drop_m"]) <= 0.0 and float(high["drop_m"]) > -0.4, "and just above it at high water")
	assert_true(FightSim.lift_height(k, low) > FightSim.lift_height(k, high) + 2.0, "the fish has further to come up")
	assert_eq(float(_position("malo_sillon", _cond(-5.0, 0.0)).get("drop_m", 0.0)), 0.0, "on the sand the angler is at the edge")
	assert_eq(float(_position("malo_varde", _cond(-5.0, 0.0)).get("drop_m", 0.0)), 0.0, "and climbs down the rocks")


func test_a_player_can_wait_for_the_running_tide() -> void:
	var db := Db.database()
	var k := Db.constants()
	var now := _utc("2026-09-28T07:35:00")   # high water
	var list := WorldClock.choices(db, k, _malo(), now, "day")
	var run: Array = list.filter(func(c: Dictionary) -> bool: return c["slot"] == "tide")
	assert_eq(run.size(), 1, "one more key")
	var wait_s := WorldClock.until(db, k, _malo(), now, "tide")
	assert_true(wait_s > 1.0 * HOUR and wait_s < 3.5 * HOUR, "within the falling water: %.1f h" % (wait_s / HOUR))
	assert_true(absf(Tide.flow(_malo()["tide"], now + wait_s)) >= float(k["TIDE_RUNS"]) - 0.02, "it runs then")
	assert_eq(WorldClock.until(db, k, _malo(), now + wait_s + 60.0, "tide"), 0.0, "no wait when it runs already")
	assert_true(WorldClock.choices(db, k, Db.record("spot", "galata_bridge"), now, "day").all(func(c: Dictionary) -> bool: return c["slot"] != "tide"), "none on the Bosphorus")
	# Even in the weakest week there is an hour to wait for.
	for d in 15:
		var at := now + d * 24.0 * HOUR
		assert_true(WorldClock.until(db, k, _malo(), at, "tide") < 8.0 * HOUR, "day %d" % d)


func test_the_words_of_the_tide() -> void:
	var before := TranslationServer.get_locale()
	for lang: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(lang)
		var rising := Tide.words(_cond(0.0, 0.8))
		var falling := Tide.words(_cond(0.0, -0.8))
		var slack := Tide.words(_cond(5.0, 0.05))
		var low := Tide.words(_cond(-5.0, 0.05))
		var all := [rising, falling, slack, low]
		for i in 4:
			assert_true(all[i] != "" and not String(all[i]).begins_with("TIDE_"), "%s %d: %s" % [lang, i, all[i]])
			for j in i:
				assert_true(all[i] != all[j], "%s: each its own word" % lang)
		assert_eq(Tide.words({"slot": "day"}), "", "nothing without a tide")
		var times := Tide.times(Db.database(), _malo(), _utc("2026-09-28T04:00:00"))
		assert_true(times.contains("09:3") and not times.contains("%"), "%s: high water about 9:35 there: %s" % [lang, times])
	TranslationServer.set_locale(before)


func test_the_why_panel_says_what_the_tide_did() -> void:
	var k := Db.constants()
	for flow: float in [0.0, 1.0]:
		var ctx := FightSetup.build(Db.database(), "lieu", "spin", "malo_varde", 0.5, _cond(0.0, flow), {}, k)
		var lines := WhyReport.lines(CatchModel.resolve(ctx, k), ctx, "x", "y", FightSim.OUTCOME_LANDED, {"max_tension_kg": 1.0, "drag_kg": 1.0, "line_strength_kg": 5.0})
		var want := "WHY_TIDE_RUNS" if flow > 0.5 else "WHY_TIDE_SLACK"
		assert_true(lines.any(func(l: Dictionary) -> bool: return l["key"] == want), "%s" % want)


func test_a_link_challenge_is_fished_at_the_same_water() -> void:
	var c := WorldClock.at(Db.database(), Db.constants(), _malo(), _utc("2026-09-28T04:30:00"))
	var ch := Challenge.make("saint_malo", "malo_noires", "spin", c)
	assert_true(not Challenge.conditions_of(ch).has("tide"), "at the middle of the tide, for both")


func test_the_fish_bite_at_every_state_of_the_tide() -> void:
	var k := Db.constants()
	for p: Dictionary in _malo()["positions"]:
		for state: Array in [[5.2, 0.0], [0.0, 1.0], [-5.2, 0.0], [0.0, -1.0]]:
			var ctx := FightSetup.build(Db.database(), "lieu", "spin", p["id"], 0.5, _cond(state[0], state[1]), {}, k)
			var wait := CatchModel.median_wait_s(CatchModel.total_take_rate(ctx, k, Db.database()["species"]))
			assert_true(wait < 1500.0, "%s at %s: a bite in %.0f s" % [p["id"], str(state), wait])


func test_the_view_stands_higher_over_low_water() -> void:
	var w := WaterView.new()
	w.set_stage("quay")
	var usual := WaterView.project(Vector2(0.0, 10.0), 0.0, Vector2(1280, 720)).y
	w.set_drop(2.5)
	assert_near(w.camera.position.y, WaterView.CAM_HEIGHT + 2.5, "the eye", 1e-4)
	assert_near(w.stage.position.y, Stage3D.DECK_Y + 2.5, "and the quay under it", 1e-4)
	assert_true(WaterView.project(Vector2(0.0, 10.0), 0.0, Vector2(1280, 720)).y > usual + 40.0, "the sea lies lower in the picture")
	w.set_stage("quay", "timber")
	assert_near(w.stage.position.y, Stage3D.DECK_Y + 2.5, "a new place stands as high", 1e-4)
	w.free()
	var next := WaterView.new()
	assert_eq(WaterView.drop, 0.0, "the next view starts at the usual height")
	assert_near(next.camera.position.y, WaterView.CAM_HEIGHT, "its eye too", 1e-4)
	next.free()
