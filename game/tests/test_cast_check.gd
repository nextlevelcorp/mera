extends "res://tests/test_base.gd"
## The card beside a waiting bait (CastCheck): it must say what the bite does.

var _db: Dictionary = Db.database()
var _k: Dictionary = Db.constants()


func _ctx(position: String, rig: String, slot: String, month: int, extra: Dictionary = {}) -> Dictionary:
	return FightSetup.build(_db, "istavrit", rig, position, 0.5, {"slot": slot, "month": month, "wind_dir": "N", "wind_ms": 0}, extra)


func _species(id: String) -> Dictionary:
	for sp: Dictionary in _db["species"]:
		if sp["id"] == id:
			return sp
	return {}


## Every place, rig and hour: the fish named is on the place's list and the
## answer is one of the three kinds.
func test_every_place_and_rig_has_an_answer() -> void:
	var said := {}
	for spot: Dictionary in _db["spot"]:
		for at: Vector2i in [Vector2i(0, 2), Vector2i(-1, 6), Vector2i(-1, 10)]:   # the last one is the boat's, where there is one
			var pos: Dictionary = spot["positions"][at.x]
			var month := at.y
			for rig: String in FightSetup.TACKLES:
				for slot: String in ["day", "night"]:
					var ctx := FightSetup.build(_db, spot["species"][0]["species_id"], rig, pos["id"], 0.5, {"slot": slot, "month": month, "wind_dir": "N", "wind_ms": 0})
					var check := CastCheck.pick(_db, _k, ctx, SaveGame.fresh())
					if check.is_empty():
						continue
					assert_true(spot["species"].any(func(e: Dictionary) -> bool: return e["species_id"] == check["species_id"]), "%s lives at %s" % [check["species_id"], spot["id"]])
					assert_true(check["hour"] or check["bait"], "never both wrong: one thing to change at a time")
					assert_true(not (check["better"] as Dictionary).is_empty(), "%s has a bait to try" % check["species_id"])
					for d: float in [0.3, 3.0, 11.5]:
						said[CastCheck.say(check, ctx["lure"], CastCheck.depth(_k, ctx, _species(check["species_id"]), d, 12.0))] = true
	for key: String in ["CHECK_HOUR", "CHECK_BAIT", "CHECK_WAIT", "CHECK_SINK", "CHECK_REEL_UP"]:
		assert_true(said.has(key), "%s is said somewhere" % key)


## All three right must mean a real chance: the fish's bite rate at that
## depth is several times that far off its layer.
func test_right_means_it_bites_there() -> void:
	var ctx := _ctx("karakoy_east", "capari", "dawn", 11, {"cast_m": 25.0})
	var check := CastCheck.pick(_db, _k, ctx, SaveGame.fresh())
	assert_true(check["hour"] and check["bait"], "a sabiki at dawn in November suits something")
	var sp := _species(check["species_id"])
	var water := 15.0
	var rate := {"right": 0.0, "other": 0.0}
	for i in 31:
		var d := water * i / 30.0
		var play: Dictionary = (ctx["play"] as Dictionary).duplicate()
		play["lure_depth_m"] = d
		var env := CatchModel.environment(_k, ctx["spot"], ctx["position"], ctx["conditions"])
		var pull := float(CatchModel.attraction(_k, sp, ctx["lure"], play, env, water)["attraction"])
		var group := "right" if CastCheck.depth(_k, ctx, sp, d, water) == "right" else "other"
		rate[group] = maxf(rate[group], pull)
	var layer := CastCheck.layer(_k, ctx, sp, water)
	assert_eq(CastCheck.depth(_k, ctx, sp, (layer.x + layer.y) * 0.5, water), "right", "the drawn layer is where it is right")
	assert_true(rate["right"] > 0.0 and rate["right"] > 1.9 * rate["other"], "the layer pays: %s" % rate)


func test_the_words_fit_the_tackle() -> void:
	var ok := {"hour": true, "bait": true}
	var float_ctx := _ctx("karakoy_east", "float", "dawn", 11)
	var sink_ctx := _ctx("karakoy_east", "lrf", "dawn", 11)
	assert_eq(CastCheck.say(ok, float_ctx["lure"], "deeper"), "CHECK_FLOAT_DEEPER", "float deeper")
	assert_eq(CastCheck.say(ok, sink_ctx["lure"], "deeper"), "CHECK_SINK", "sink")
	assert_eq(CastCheck.say(ok, sink_ctx["lure"], "higher"), "CHECK_REEL_UP", "reel up")
	assert_eq(CastCheck.say(ok, sink_ctx["lure"], "farther"), "CHECK_FARTHER", "farther")
	assert_eq(CastCheck.say({"hour": false, "bait": true}, sink_ctx["lure"], "higher"), "CHECK_HOUR", "the hour before the depth")
