extends "res://tests/test_base.gd"
## The weather (Weather, data/climates.json): seeded by place and date, as
## often as the real climate rains, and what it does to the fish.


func _k() -> Dictionary:
	return Db.constants()


func _spot(id: String) -> Dictionary:
	return Db.record("spot", id)


func _clim(id: String) -> Dictionary:
	return Weather.climate(Db.database(), _spot(id))


func _date(y: int, m: int, d: int, h: int) -> Dictionary:
	return {"year": y, "month": m, "day": d, "hour": h}


func test_every_place_has_a_climate_with_a_named_wind() -> void:
	for s: Dictionary in Db.database()["spot"]:
		var c := Weather.climate(Db.database(), s)
		assert_true(not c.is_empty(), "%s has a climate" % s["id"])
		assert_true((c["provenance"]["fields"] as Dictionary).has("gale_dir"), "%s names a sourced wind" % s["id"])
		assert_true(tr(String(c["gale_name_key"])) != String(c["gale_name_key"]), "%s has a name for it" % s["id"])


func test_the_same_date_has_the_same_weather_for_everyone() -> void:
	for h in 24:
		assert_eq(Weather.kind_at(_k(), _clim("galata_bridge"), _date(2026, 12, 23, h)), Weather.kind_at(_k(), _clim("moda"), _date(2026, 12, 23, h)), "Istanbul's shores share a sky at %d" % h)
	var seen := {}
	for d in range(1, 29):
		for m in range(1, 13):
			seen[Weather.kind_at(_k(), _clim("galata_bridge"), _date(2026, m, d, 9))] = true
	assert_eq(seen.size(), Weather.KINDS.size(), "a year in Istanbul has every kind")


func test_it_rains_as_often_as_the_climate_says() -> void:
	for place: String in ["galata_bridge", "almeria_espigon", "trieste_audace"]:
		for m: int in [1, 7]:
			var wet := 0
			var days := 0
			for y in range(2000, 2040):
				for d in range(1, Weather.DAYS[m - 1] + 1):
					days += 1
					for part in 4:
						if Weather.kind_at(_k(), _clim(place), _date(y, m, d, part * 6)) == "rain":
							wet += 1
							break
			var want := float(_clim(place)["rain_days_by_month"][m - 1]) / float(Weather.DAYS[m - 1])
			assert_near(float(wet) / days, want, "%s, month %d: the share of days with rain" % [place, m], 0.05)


func test_a_gale_blows_from_its_own_quarter_and_fog_is_still() -> void:
	var c := {"slot": "day", "wind_dir": "N", "wind_ms": 6.0}
	Weather.blow(_k(), _clim("galata_bridge"), c, "gale", 0.5)
	assert_eq(c["wind_dir"], "SW", "the lodos comes from the south-west")
	assert_eq(float(c["wind_ms"]), 10.0, "and it is strong")
	assert_eq(tr(Weather.name_key("gale", _clim("trieste_audace"))), "bora", "Trieste's is the bora")
	c = {"slot": "dawn", "wind_dir": "N", "wind_ms": 6.0}
	Weather.blow(_k(), _clim("galata_bridge"), c, "fog", 0.5)
	assert_true(float(c["wind_ms"]) <= 1.5, "fog comes with next to no wind")


func test_no_weather_in_the_conditions_means_a_clear_sky() -> void:
	var sp: Dictionary = Db.record("species", "lufer")
	var spot := _spot("galata_bridge")
	var pos: Dictionary = spot["positions"][0]
	var cond := {"slot": "day", "month": 10, "wind_dir": "SW", "wind_ms": 3}
	var clear := cond.merged({"weather": "clear"})
	assert_eq(CatchModel.environment(_k(), spot, pos, cond)["visibility"], CatchModel.environment(_k(), spot, pos, clear)["visibility"], "the same water")
	var env := CatchModel.environment(_k(), spot, pos, cond)
	assert_eq(CatchModel.presence(_k(), sp, spot, pos, cond, env, 8.0)["presence"], CatchModel.presence(_k(), sp, spot, pos, clear, env, 8.0)["presence"], "the same fish")


func test_dull_light_carries_the_dawn_feeding_into_the_day() -> void:
	var sp := {"activity_by_slot": {"dawn": 1.0, "day": 0.4, "evening": 0.8, "night": 0.2}}
	assert_near(Weather.activity(sp, {"slot": "day"}, 0.0), 0.4, "a bright day", 0.001)
	assert_near(Weather.activity(sp, {"slot": "day"}, 0.5), 0.7, "half way to the dawn's", 0.001)
	assert_near(Weather.activity(sp, {"slot": "night"}, 0.5), 0.2, "nights stay as they are", 0.001)
	assert_true(Weather.rough_factor(1.0, 0.4) > 1.0 and Weather.rough_factor(0.0, 0.4) < 1.0, "rough water: hunters come, grazers leave")


func test_rain_dims_the_water_and_the_why_panel_says_what_it_did() -> void:
	var spot := _spot("galata_bridge")
	var pos: Dictionary = spot["positions"][0]
	var dry := {"slot": "day", "month": 10, "wind_dir": "W", "wind_ms": 2, "weather": "clear"}
	var wet := dry.merged({"weather": "rain"}, true)
	assert_true(float(CatchModel.environment(_k(), spot, pos, wet)["visibility"]) < float(CatchModel.environment(_k(), spot, pos, dry)["visibility"]), "less to see by")
	var ctx := FightSetup.build(Db.database(), "istavrit", "lrf", pos["id"], 0.5, wet)
	var lines := WhyReport.lines(CatchModel.resolve(ctx, _k()), ctx, "Horse mackerel", "Day", "landed", {"max_tension_kg": 0.5, "drag_kg": 0.5, "line_strength_kg": 2.0})
	var said := lines.filter(func(l: Dictionary) -> bool: return l["key"] == "WHY_WEATHER")
	assert_eq(said.size(), 1, "the rain has its line")


func test_a_challenge_carries_its_weather_and_old_links_stay_clear() -> void:
	var db := Db.database()
	var cond := {"slot": "day", "month": 12, "hour": 12, "wind_dir": "SW", "wind_ms": 9.0, "weather": "gale"}
	var ch := Challenge.make("galata_bridge", "karakoy_east", "lrf", cond)
	ch["score_g"] = 900
	ch["best_mm"] = 240
	var back := Challenge.decode(db, Challenge.encode(ch, true))
	assert_eq(back["weather"], "gale", "the gale is in the link")
	assert_eq(int(back["score_g"]), 900, "and the score after it")
	assert_eq(Challenge.conditions_of(back)["weather"], "gale", "the friend fishes the same gale")
	var old := Challenge.decode(db, "1.galata_bridge.karakoy_east.lrf.12.12.day.SW.6")
	assert_eq(old["weather"], "clear", "a link from before the weather is clear")
	assert_true(Challenge.encode(Challenge.make("galata_bridge", "karakoy_east", "lrf", cond.merged({"weather": "clear"}, true))).begins_with("1."), "a clear one still reads in the old form")
	assert_true(Challenge.decode(db, "2.galata_bridge.karakoy_east.lrf.12.12.day.SW.6.hail").is_empty(), "no weather this game does not know")


func test_the_forecast_is_what_comes() -> void:
	var db := Db.database()
	var spot := _spot("galata_bridge")
	var utc := float(Time.get_unix_time_from_datetime_string("2026-12-23T07:00:00"))
	for c: Dictionary in WorldClock.choices(db, _k(), spot, utc, "day"):
		assert_eq(c["weather"], WorldClock.at(db, _k(), spot, utc + float(c["in_s"]))["weather"], "the %s's weather" % c["slot"])
	var f := Almanac.forecast(db, _k(), spot, utc)
	assert_eq(f.map(func(x: Dictionary) -> String: return x["slot"]), ["dawn", "day", "evening", "night"], "a line for each time of day")


func test_the_sky_goes_grey_with_the_weather() -> void:
	for kind: String in Weather.KINDS:
		assert_true(WaterView.SKIES.has(kind), "the sea has a look for %s" % kind)
		assert_true(WorldScreen.SKIES.has(kind), "the streets have a look for %s" % kind)
	var day: Array = WaterView.PALETTES["day"]
	assert_eq(WaterView.grey_palette(day, 0.0), day, "a clear sky keeps its colours")
	var wet := WaterView.grey_palette(day, 1.0)
	assert_true((wet[0] as Color).s < (day[0] as Color).s * 0.6, "the sky loses its blue under cloud")


func test_rain_leans_with_the_wind() -> void:
	var screen := FishingScreen.new()
	screen._ctx = {"position": {"facing": "N"}}
	screen.conditions = {"wind_dir": "W", "wind_ms": 7.0}
	assert_near(screen.wind_lean().x, 0.5, "a westerly carries it to the right of someone facing north", 0.01)
	screen.conditions["wind_dir"] = "N"
	assert_near(screen.wind_lean().y, 0.5, "a wind in the face carries it towards the angler", 0.01)
	screen.free()


func test_nothing_of_the_street_is_left_over_the_fishing_view() -> void:
	var w := WorldScreen.new()
	w.profile_path = ""
	w.conditions = {"slot": "day", "month": 12, "hour": 12, "wind_dir": "W", "wind_ms": 4.0, "weather": "rain"}
	w.setup()
	w.pause()
	var layers := w.find_children("*", "CanvasLayer", true, false)
	assert_true(layers.size() >= 3, "the street has its layers")
	for layer: CanvasLayer in layers:
		assert_true(not layer.visible, "layer %d of the street is hidden" % layer.layer)
	w.free()


## Les Anses-d'Arlet (2026-12-24): clear, shallow water over pale sand.
func test_a_tropical_sea_is_turquoise() -> void:
	for slot: String in WaterView.PALETTES:
		var plain := WaterView.palette_of(slot, "")
		var reef := WaterView.palette_of(slot, "tropical")
		assert_eq(plain, WaterView.PALETTES[slot], "every other sea keeps its colours at %s" % slot)
		assert_true(reef[0] == plain[0] and reef[1] == plain[1], "the sky is the sky at %s" % slot)
		assert_true((reef[3] as Color).get_luminance() > (plain[3] as Color).get_luminance() * 1.15, "its shallows are brighter at %s" % slot)
	var day: Color = WaterView.palette_of("day", "tropical")[3]
	assert_true(day.h > 0.44 and day.h < 0.54 and day.s > 0.7, "turquoise by day: %s" % str(day))
	var street: Array = WorldScreen.water_of("day", "tropical")
	assert_true((street[1] as Color).h > 0.44 and (street[1] as Color).h < 0.53, "and in the street: %s" % str(street[1]))
	assert_eq(WorldScreen.water_of("day", ""), WorldScreen.WATER["day"], "other streets keep theirs")
