extends "res://tests/test_base.gd"
## What is biting now (proof sprint, 2026-11-28): the game's estimate next
## to the sourced facts of a real place.


func _galata() -> Dictionary:
	return Db.record("spot", "galata_bridge")


func test_a_november_evening_at_galata_leads_with_horse_mackerel() -> void:
	var a := Almanac.today(Db.database(), Db.constants(), _galata(), 11, "evening")
	var first: Dictionary = a["species"][0]
	assert_eq(String(first["species_id"]), "istavrit", "the likeliest fish first")
	assert_eq(String(first["level"]), "good", "and it is likely now")
	assert_eq(float(first["min_length_cm"]), 12.0, "with its legal size from the official text")
	assert_true(bool(a["temp_sourced"]) and float(a["temp_c"]) == float(_galata()["water_temp_by_month_c"][10]), "the sea temperature of the month, sourced")
	assert_eq(float(a["day_limit_kg"]), 5.0, "and the day limit")
	for i in range(1, (a["species"] as Array).size()):
		assert_true(float(a["species"][i - 1]["chance"]) >= float(a["species"][i]["chance"]), "sorted by chance")


func test_bonito_is_out_of_season_in_spring_and_shows_its_closed_season() -> void:
	var a := Almanac.today(Db.database(), Db.constants(), _galata(), 4, "dawn")
	var bonito := {}
	for row: Dictionary in a["species"]:
		if row["species_id"] == "palamut":
			bonito = row
	assert_eq(String(bonito["level"]), "out", "no bonito in April")
	assert_true(String(bonito["closed_season"]) != "", "and its closed season is named")


func test_each_place_has_an_almanac_and_the_screen_steps_round() -> void:
	for spot: Dictionary in Db.database()["spot"]:
		var a := Almanac.today(Db.database(), Db.constants(), spot, 6, "day")
		assert_true(not (a["species"] as Array).is_empty(), "%s lists its fish" % spot["id"])
	var screen := AlmanacScreen.new()
	screen.clock = {}
	screen.month = 11
	screen.slot = "evening"
	screen.refresh()
	assert_true(screen._body.text.contains(tr("ALMANAC_MIN") % 12.0), "the screen shows the legal size")
	screen.step(-1)
	assert_eq(screen.spot_index, (Db.database()["spot"] as Array).size() - 1, "and steps round the list")
	screen.free()


func test_a_closed_season_reads_as_dates_and_knows_today() -> void:
	var dates := Almanac.closed_dates("1 April - 14 August")
	assert_eq(dates, [1, 4, 14, 8] as Array[int], "day and month of each end")
	assert_true(Almanac.is_closed(dates, 10, 6), "June is closed")
	assert_true(not Almanac.is_closed(dates, 15, 8) and not Almanac.is_closed(dates, 31, 3), "the day after and the day before are open")
	assert_true(Almanac.is_closed(Almanac.closed_dates("15 December - 15 January"), 3, 1), "a season over the new year")
	assert_true(Almanac.closed_dates("spring").is_empty(), "text it cannot read is left as it is")
	var screen := AlmanacScreen.new()
	screen.clock = {}
	screen.month = 6
	screen.day = 10
	screen.slot = "dawn"
	screen.refresh()
	assert_true(screen._body.text.contains(tr("MONTH_4")) and screen._body.text.contains(tr("ALMANAC_CLOSED_NOW")), "the screen writes the months in the player's language and says it is closed now")
	screen.free()


func test_the_log_says_which_fish_of_the_season_are_missing() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("", "", "", {"slot": "evening", "month": 11, "wind_dir": "NE", "wind_ms": 3})
	screen.setup("")
	screen._update_log()
	var a := Almanac.today(Db.database(), Db.constants(), screen.spot(), 11, "evening")
	var in_season := (a["species"] as Array).filter(func(r: Dictionary) -> bool: return r["level"] != "out").size()
	assert_true(screen._ui.log_text.text.begins_with(tr("LOG_SEASON_GOAL") % [in_season, in_season]), "nothing caught: every fish in season is missing")
	screen.save["log"] = {"istavrit": {"count": 1, "best_length_cm": 14.0, "best_weight_kg": 0.03, "first_seen": "2026-11-28"}}
	screen._update_log()
	assert_true(screen._ui.log_text.text.begins_with(tr("LOG_SEASON_GOAL") % [in_season - 1, in_season]), "one fewer after a horse mackerel")
	assert_true(screen._ui.log_text.text.contains(tr("ALMANAC_LEVEL_GOOD")), "and each row says how likely it is now")
	screen.free()


func test_rare_fish_are_the_high_rarity_ones() -> void:
	var k := Db.constants()
	var rare: Array[String] = []
	for sp: Dictionary in Db.database()["species"]:
		if Almanac.is_rare(k, sp):
			rare.append(String(sp["id"]))
	rare.sort()
	assert_eq(rare, ["eskina", "mercan", "minekop"], "brown meagre, common pandora and shi drum are the rare fish")


func test_istanbul_has_twenty_species_and_every_fish_has_a_look() -> void:
	var ids := {}
	for spot: Dictionary in Db.database()["spot"]:
		if spot["id"] in ["galata_bridge", "sarayburnu", "moda"]:
			for e: Dictionary in spot["species"]:
				ids[e["species_id"]] = true
	assert_true(ids.size() >= 20, "at least 20 species across Istanbul's three shores (%d)" % ids.size())
	for sp: Dictionary in Db.database()["species"]:
		assert_true(FishModel.looks()["species"].has(sp["id"]), "%s has its look" % sp["id"])
