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
	screen.pick("istavrit")
	assert_true(screen._page.visible and not screen._list_box.visible, "a tap opens the fish's page")
	assert_true(screen._sheet.rules().contains(tr("ALMANAC_MIN") % 12.0), "which says the legal size")
	assert_true(not screen._sheet.baits.is_empty(), "and what to put on")
	assert_eq(screen._water.picked, "istavrit", "and marks its water in the picture")
	screen.pick("")
	assert_eq(screen._rows.get_child_count(), (Db.database()["spot"][0]["species"] as Array).size(), "the list has every fish of the place")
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
	screen.pick("palamut")
	assert_true(screen._sheet.rules().contains(tr("MONTH_4")) and screen._sheet.closed_now, "the page writes the months in the player's language and says it is closed now")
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
	var words: Array = screen._ui.log_rows.get_children().map(func(r: FishRow) -> String: return r.log_words())
	assert_eq(words.size(), (screen.spot()["species"] as Array).size(), "a row for every fish of the place")
	assert_true(words.has(tr("LOG_ROW") % [1, 14.0, 0.03]) and words.has(tr("LOG_EMPTY_ROW")), "caught or not yet")
	screen.open_guide("istavrit")
	var guide := screen.get_child(-1) as AlmanacScreen
	assert_eq([guide.spot_id(), guide.month, guide.slot, guide.picked], ["galata_bridge", 11, "evening", "istavrit"], "a tap opens its page, here and now")
	assert_true(not guide._go_key.visible and not screen._water.visible, "over the water, which rests")
	guide.closed.emit()
	assert_true(screen._water.visible, "and comes back")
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


func test_the_year_of_a_fish_says_when_to_go() -> void:
	var db := Db.database()
	var k := Db.constants()
	var spot := Db.record("spot", "galata_bridge")
	var year := Almanac.year(db, k, spot, "dawn", "palamut")
	assert_eq(year.size(), 12, "twelve months")
	assert_eq(year[3]["level"], "out", "no bonito in April")
	assert_eq(year[3]["share"], 0.0, "and no bar")
	assert_true(bool(year[5]["closed"]) and not bool(year[9]["closed"]), "June is closed and October is not")
	assert_true(float(year[9]["share"]) > float(year[7]["share"]), "October is better than August")
	for month: int in range(1, 13):
		for row: Dictionary in Almanac.today(db, k, spot, month, "dawn")["species"]:
			if row["species_id"] == "palamut":
				assert_eq(row["level"], year[month - 1]["level"], "the year agrees with the day in month %d" % month)
	var day := Almanac.day(db, k, spot, 10, "lufer")
	assert_eq(day.keys(), Almanac.SLOTS as Array, "the four times of day")
	assert_true(float(day["dawn"]["share"]) > float(day["day"]["share"]), "bluefish hunt at dawn")
	var all := Almanac.year(db, k, spot, "evening")
	assert_true(float(all[9]["share"]) > float(all[2]["share"]), "more kinds are about in October than in March")


func test_sliding_along_the_months_moves_the_picture() -> void:
	_reset_guide()
	var screen := AlmanacScreen.new()
	screen.refresh()
	assert_true(screen.at_now() and not screen._now_key.visible, "it opens on now")
	screen._bar.size = Vector2(812, 98)
	screen._bar.pick(screen._bar.month_rect(9).get_center())
	assert_eq(screen.month, 10, "October")
	assert_true(not screen.at_now() and screen._now_key.visible, "with a way back to now")
	screen._bar.pick(screen._bar.hour_rect(3).get_center())
	assert_eq([screen.month, screen.slot], [10, "night"], "and night, in the same month")
	screen._now_key.pressed.emit()
	assert_true(screen.at_now(), "back")
	screen.free()


func _reset_guide() -> void:
	Game.fixed_utc = NAN
	Game.waited_s = 0.0


func test_every_fish_has_a_page_that_fits() -> void:
	var sheet := FishSheet.new()
	sheet.size = Vector2(376, 560)
	for spot: Dictionary in Db.database()["spot"]:
		for row: Dictionary in Almanac.today(Db.database(), Db.constants(), spot, 10, "evening")["species"]:
			sheet.show_fish(row, SaveGame.fresh(), 15, 10)
			assert_true(sheet.baits.size() in [1, 2, 3], "%s has something to put on" % row["species_id"])
			assert_true(sheet.eats() != "", "and says what it eats")
			var most := float(sheet.species["length_max_cm"])
			var look: Dictionary = FishModel.looks()["species"][row["species_id"]]
			var px := most * (376.0 - 24.0) / FishSheet.ruler_cm(most, float(look.get("depth", 0.2)))
			assert_true(px <= 352.0 and px * float(look.get("depth", 0.2)) <= 90.0, "%s fits over its ruler" % row["species_id"])
	sheet.free()


func test_ways_for_a_fish_are_different_ways() -> void:
	var best := Baiting.best_for(Db.database(), Db.constants(), Db.record("species", "lufer"))
	var ways := Baiting.ways_for(best, 3)
	assert_eq(ways.size(), 3, "three ways to a bluefish")
	assert_true(ways[0]["rig"] != ways[1]["rig"] and ways[1]["rig"] != ways[2]["rig"] and ways[0]["rig"] != ways[2]["rig"], "on three rigs")
	assert_eq(ways[0]["item_id"], best[0]["item_id"], "the best first")
