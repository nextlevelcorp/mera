extends "res://tests/test_base.gd"
## Link challenges (owner, 2026-12-12): a code that carries a place, a rig,
## fixed conditions and a score, read back the same, and the same water for
## the friend who opens it.

const CONDITIONS := {"slot": "dawn", "month": 2, "hour": 7, "minute": 12, "wind_dir": "NE", "wind_ms": 3.2}


func _made() -> Dictionary:
	return Challenge.make("galata_bridge", "karakoy_east", "capari", CONDITIONS)


func test_a_challenge_reads_back_as_it_was_made() -> void:
	var ch := _made()
	assert_eq(ch["wind_ms"], 3.0, "wind kept to half metres a second")
	var code := Challenge.encode(ch)
	assert_eq(code, "1.galata_bridge.karakoy_east.capari.2.7.dawn.NE.6", "the code is short plain text")
	assert_eq(Challenge.decode(Db.database(), code), ch, "decoded as made")
	assert_true(not Challenge.has_rival(ch), "no score yet")


func test_a_challenge_with_a_score_carries_the_score() -> void:
	var ch := _made()
	ch["score_g"] = 1240
	ch["best_mm"] = 182
	var back := Challenge.decode(Db.database(), Challenge.encode(ch, true))
	assert_true(Challenge.has_rival(back), "a score to beat")
	assert_eq(back["score_g"], 1240, "grams")
	assert_eq(back["best_mm"], 182, "best fish")


func test_a_code_the_game_cannot_fish_is_refused() -> void:
	var db := Db.database()
	for code: String in [
		"", "2.galata_bridge.karakoy_east.capari.2.7.dawn.NE.6",
		"1.nowhere.karakoy_east.capari.2.7.dawn.NE.6",
		"1.galata_bridge.nowhere.capari.2.7.dawn.NE.6",
		"1.galata_bridge.galata_bridge_boat.capari.2.7.dawn.NE.6",
		"1.galata_bridge.karakoy_east.harpoon.2.7.dawn.NE.6",
		"1.galata_bridge.karakoy_east.capari.13.7.dawn.NE.6",
		"1.galata_bridge.karakoy_east.capari.2.24.dawn.NE.6",
		"1.galata_bridge.karakoy_east.capari.2.7.noon.NE.6",
		"1.galata_bridge.karakoy_east.capari.2.7.dawn.NNE.6",
		"1.galata_bridge.karakoy_east.capari.2.7.dawn.NE.0",
		"1.galata_bridge.karakoy_east.capari.2.7.dawn.NE.x",
		"1.galata_bridge.karakoy_east.capari.2.7.dawn.NE.6.-5.10",
		"1.galata_bridge.karakoy_east.capari.2.7.dawn.NE.6.100",
	]:
		assert_eq(Challenge.decode(db, code), {}, "refused: '%s'" % code)


func test_the_conditions_are_fixed_for_the_whole_visit() -> void:
	var c := Challenge.conditions_of(_made())
	assert_true(not c.has("minute"), "no minute: the clock does not move them")
	assert_eq(c["slot"], "dawn", "slot")
	assert_eq(c["hour"], 7, "hour: the shoals of that hour")


func test_the_score_is_the_weight_landed_then_the_longest_fish() -> void:
	var trip := Game.empty_result()
	trip["catches"] = [
		{"species_id": "istavrit", "length_cm": 14.2, "weight_kg": 0.031, "kept": true},
		{"species_id": "istavrit", "length_cm": 18.1, "weight_kg": 0.0525, "kept": false},
	]
	var s := Challenge.score(trip)
	assert_eq(s["score_g"], 84, "grams, fish put back included")
	assert_eq(s["best_mm"], 181, "longest")
	assert_eq(Challenge.score(Game.empty_result()), {"score_g": 0, "best_mm": 0}, "nothing landed")
	assert_eq(Challenge.verdict({"score_g": 90, "best_mm": 100}, {"score_g": 84, "best_mm": 181}), "win", "more grams wins")
	assert_eq(Challenge.verdict({"score_g": 84, "best_mm": 150}, {"score_g": 84, "best_mm": 181}), "lose", "same grams: the longer fish wins")
	assert_eq(Challenge.verdict({"score_g": 84, "best_mm": 181}, {"score_g": 84, "best_mm": 181}), "tie", "tie")
	assert_eq(Challenge.casts_left(10, 3), 7, "casts left")
	assert_eq(Challenge.casts_left(10, 12), 0, "never below none")


## The friend fishes the same water: two sessions of one challenge give the
## same cast and the same wait, step by step, for the same angling.
func test_both_anglers_fish_the_same_water() -> void:
	var ch := _made()
	var runs: Array = []
	for i in 2:
		var cond := Challenge.conditions_of(ch)
		var shoals := ShoalField.new(Db.constants(), int(cond["month"]) * 1000 + int(cond["hour"]))
		var s := FishingSession.new(Db.database(), Db.constants(), ch["rig"], ch["position_id"], cond, shoals)
		var ctx := s.context("istavrit")
		var cast := s.cast(ctx, 0.8)
		var w := s.start_wait(ctx, float(cast["cast_m"]), 0.0)
		var log: Array = [cast["cast_m"]]
		for step in 900:
			var st: Dictionary = w.advance(1.0 / 30.0, {"strike": false, "reel": step % 90 < 30})
			log.append([st["phase"], snappedf(float(st.get("depth_m", 0.0)), 0.001)])
		runs.append(log)
	assert_eq(runs[0], runs[1], "the same cast and wait for both")


func test_a_link_carries_the_code() -> void:
	assert_eq(ChallengeLink.url_for("1.a.b", "https://x.test/mera/"), "https://x.test/mera/?c=1.a.b", "the code in the address")


## Today's water (2026-12-12): one challenge a date, the same for everyone.
func test_todays_water_is_the_same_for_a_date_and_moves_between_dates() -> void:
	var db := Db.database()
	var k := Db.constants()
	var a := Challenge.daily(db, k, {"year": 2026, "month": 12, "day": 12})
	assert_eq(Challenge.daily(db, k, {"year": 2026, "month": 12, "day": 12}), a, "the same date, the same water")
	assert_eq(a["daily"], "2026-12-12", "it carries its date")
	assert_eq(a["rig"], "capari", "the sabiki")
	assert_eq(a["month"], 12, "the date's month")
	var back := Challenge.decode(db, Challenge.encode(a))
	assert_true(Challenge.same_water(back, a), "a link to it is known as today's water")
	var spots := {}
	var slots := {}
	for d in 60:
		var t := Time.get_datetime_dict_from_unix_time(1767225600 + d * 86400)   # from 1 January 2027
		var ch := Challenge.daily(db, k, t)
		spots[ch["spot_id"]] = true
		slots[ch["slot"]] = true
		assert_true(ch["spot_id"] in k["DAILY_SPOTS"], "an Istanbul place")
		assert_eq(ch["hour"], int(k["DAILY_SLOT_HOURS"][ch["slot"]]), "the time of day's hour")
		assert_true(not Challenge.decode(db, Challenge.encode(ch)).is_empty(), "a valid code, never a boat")
	assert_true(spots.size() >= 3, "it moves between places (%d)" % spots.size())
	assert_eq(slots.size(), 4, "and between times of day")


## Every place of today's water has a fish that takes the sabiki there.
func test_every_place_of_todays_water_has_a_sabiki_fish() -> void:
	for spot_id: String in Db.constants()["DAILY_SPOTS"]:
		var ids: Array = (Db.record("spot", spot_id)["species"] as Array).map(func(e: Dictionary) -> String: return e["species_id"])
		assert_true("istavrit" in ids, "%s has horse mackerel" % spot_id)
