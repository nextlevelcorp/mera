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


## A save at an angler level, by fish landed.
func _at_level(level: int) -> Dictionary:
	var save := SaveGame.fresh()
	SaveGame.record_catch(save, "istavrit", 14.0, 0.03, "2026-12-24")
	while AnglerLevel.level_of(save, Db.goals(), _k) < level:
		save["stats"]["fish_landed"] = int(save["stats"]["fish_landed"]) + 1
	return save


## On the bottom with the right bait at the right hour, for a fish that feeds
## higher: the card must not call the bait wrong under its green tick.
func test_a_bait_on_the_bed_is_called_too_deep_not_wrong() -> void:
	var seen := 0
	for spot: Dictionary in _db["spot"]:
		var pos: Dictionary = spot["positions"][-1]
		for bait: String in ["shrimp", "ragworm"]:
			for slot: String in ["dawn", "day"]:
				var ctx := FightSetup.build(_db, spot["species"][0]["species_id"], "bottom", pos["id"], 0.5, {"slot": slot, "month": 7, "wind_dir": "N", "wind_ms": 0}, {"float_bait": bait, "cast_m": 25.0})
				var card := CastCard.new()
				card.set_cast(ctx, _at_level(9))
				var water := CatchModel.depth_at(pos["depth_profile"], 25.0)
				if not card.check.is_empty() and card.check["hour"] and card.check["bait"]:
					card.follow(water, water)
					if card.where == "higher":
						seen += 1
						var better: Dictionary = card.check["better"]
						assert_eq(CastCheck.say(card.check, ctx["lure"], card.where), "CHECK_OFF_BED", "%s, %s: it feeds above the bed" % [spot["id"], card.check["species_id"]])
						assert_true(better["rig"] != "bottom", "%s: and what gets there is on another rig: %s" % [spot["id"], better])
				card.free()
	assert_true(seen > 0, "it happens somewhere")


## What the card says to try can be put on at this level.
func test_the_card_never_advises_a_locked_bait() -> void:
	var said := 0
	for level: int in [1, 3, 5, 8]:
		var save := _at_level(level)
		for spot: Dictionary in _db["spot"]:
			for rig: String in ["lrf", "egi"]:
				if not Db.is_open(save, "rig", rig):
					continue
				for at: Array in [["dawn", 10], ["night", 12]]:
					var card := CastCard.new()
					card.set_cast(_ctx(spot["positions"][0]["id"], rig, at[0], at[1]), save)
					if not card.check.is_empty() and not card.check["bait"]:
						said += 1
						var better: Dictionary = card.check["better"]
						assert_eq(Db.opens_at(save, better["rig"], better["item_id"]), 0, "level %d, %s, %s: %s is open" % [level, spot["id"], rig, better["item_id"]])
					card.free()
	assert_true(said > 0, "it does advise something")


## The advice fits the card's foot in every language, whatever bait it names.
func test_the_advice_fits_the_card() -> void:
	UiTheme.install()
	var was := TranslationServer.get_locale()
	var card := CastCard.new()
	card._ctx = _ctx("karakoy_east", "bottom", "dawn", 11)
	var baits := Baiting.options(_db, SaveGame.fresh())
	for locale: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(locale)
		for right: bool in [true, false]:
			for o: Dictionary in baits:
				card.check = {"hour": true, "bait": right, "best_slot": "dawn", "better": o}
				card.where = "higher"
				var words := card.line()
				var tall := ThemeDB.fallback_font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, CastCard.OPEN.x - 32.0, 15).y
				assert_true(tall <= CastCard.OPEN.y - 300.0, "%s: %s (%.0f px)" % [locale, words, tall])
	TranslationServer.set_locale(was)
	card.free()
