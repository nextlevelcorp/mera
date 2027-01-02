extends "res://tests/test_base.gd"
## The day's limit in words: the guide, the fish's page, the card after a
## landing with its key to let a fish go, and the quests that wait.


func _screen(position := "arlet_ponton", spot := "anses_arlet") -> FishingScreen:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request(spot, position, "lrf", {"slot": "day", "month": 6, "wind_dir": "E", "wind_ms": 2.0})
	screen.setup("")
	return screen


## A fish of that share of its size range comes up on the screen.
func _land(screen: FishingScreen, species_id: String, u: float) -> void:
	screen._hud = {}
	screen._set_phase(FishingScreen.Phase.READY)
	screen.cast_with_power(0.8)
	screen._land_lure()
	screen._start_fight({"species_id": species_id, "u": u, "timing_quality": 0.9, "hook": 0.9, "distance_m": 12.0})
	screen.debug_land()
	screen._step_fight(1.0 / 30.0)
	screen._show_result()


func test_the_card_counts_the_day_and_lets_a_fish_go() -> void:
	var screen := _screen()
	_land(screen, "colas", 0.98)
	var words := "%s + %s" % [tr("SPECIES_YELLOWTAIL_SNAPPER"), tr("SPECIES_GREY_SNAPPER")]
	assert_true(screen._ui.result_detail.text.contains(tr("LIMIT_TODAY_COUNT") % [words, 1, 3]), "one of three: " + screen._ui.result_detail.text)
	assert_true(screen._ui.release_button.visible, "it may go back")
	assert_eq(screen._ui.release_button.text, tr("LIMIT_LET_GO") % 1, "by choice")
	screen._ui.release_button.pressed.emit()
	assert_true(not screen._session.trip["catches"][-1]["kept"], "and goes")
	assert_true(not screen._ui.release_button.visible, "once")
	assert_true(screen._ui.result_detail.text.contains(tr("LIMIT_TODAY_COUNT") % [words, 0, 3]), "the count follows")
	for i in 3:
		_land(screen, "colas", 0.98)
	_land(screen, "colas", 0.98)
	assert_true(screen._ui.result_detail.text.contains(tr("LIMIT_BACK") % 1), "the fourth went back: " + screen._ui.result_detail.text)
	assert_true(not screen._ui.release_button.visible, "with nothing left to choose")
	assert_eq(screen._session.kept_today(Game.now_utc()).size(), 3, "three in the bucket")
	screen.free()


func test_why_a_fish_may_go_stands_under_the_fish() -> void:
	# A newcomer's first card is longer than its room: the key to let a fish go
	# must not stand there without its reason (seen in the browser, 2026-12-24).
	var screen := _screen()
	_land(screen, "colas", 0.98)
	screen._result["unhook"] = {"clean": true, "time_s": 3.0, "cut": false}
	screen._show_result()
	var text := screen._ui.result_detail.text
	var limit := text.find(tr("LIMIT_TODAY_COUNT") % ["%s + %s" % [tr("SPECIES_YELLOWTAIL_SNAPPER"), tr("SPECIES_GREY_SNAPPER")], 1, 3])
	assert_true(limit > 0 and limit < text.find(tr("UNHOOK_RESULT_CLEAN") % 3.0), "the day's count comes first: " + text)
	screen.free()


func test_the_debug_menu_fills_the_day() -> void:
	var screen := _screen()
	screen.debug_fill_limit("sarde")
	assert_eq(screen._session.kept_today(Game.now_utc()).size(), 3, "three snappers")
	screen.debug_fill_limit("gorette")
	assert_eq(screen._session.kept_today(Game.now_utc()).size(), 3, "no limit on grunts, nothing to fill")
	_land(screen, "colas", 0.98)
	assert_eq(String(screen._session.trip["catches"][-1]["over"]), "count", "the next snapper goes back")
	assert_eq(Profile.save["day_catch"], [], "and the save knows nothing of it")
	screen.free()


func test_an_undersize_fish_is_still_put_back_as_one() -> void:
	var screen := _screen()
	screen.save["log"] = {"istavrit": {"count": 1}}   # a newcomer's first fish is never undersize
	_land(screen, "colas", 0.0)
	assert_eq(screen._ui.release_button.text, tr("FISH_RELEASE_SMALL") % 1, "the undersize key")
	screen._ui.release_button.pressed.emit()
	assert_true(not screen._session.trip["catches"][-1].has("let_go"), "as an undersize fish")
	assert_true(not screen._ui.release_button.visible, "no second key")
	screen.free()


func test_a_closed_season_says_its_dates() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("saint_malo", "malo_noires", "lrf", {"slot": "day", "month": 3, "wind_dir": "E", "wind_ms": 2.0})
	screen.setup("")
	_land(screen, "levrek", 0.9)
	var dates := "1 %s – 31 %s" % [tr("MONTH_2"), tr("MONTH_3")]
	assert_true(screen._ui.result_detail.text.contains(tr("LIMIT_BACK_CLOSED") % dates), "bass in March: " + screen._ui.result_detail.text)
	assert_true(not screen._session.trip["catches"][-1]["kept"], "not in the bucket")
	screen.free()


func test_a_weight_is_told_once_it_matters() -> void:
	var k := Db.constants()
	assert_true(not DayLimits.near(k, {"kind": "kg", "have": 0.1, "max": 5.0}), "a hundred grams of five kilos is no news")
	assert_true(DayLimits.near(k, {"kind": "kg", "have": 2.6, "max": 5.0}), "past the half it is")
	assert_true(DayLimits.near(k, {"kind": "count", "have": 1.0, "max": 10.0}), "a number always")
	assert_true(not DayLimits.near(k, {}), "no limit, nothing to tell")
	assert_eq(LimitWords.today({"kind": "kg", "have": 2.64, "max": 5.0, "rest": false}), tr("LIMIT_TODAY_KG") % [2.6, 5.0], "in all")
	assert_eq(LimitWords.today({"kind": "kg", "have": 3.0, "max": 4.0, "rest": true}), tr("LIMIT_TODAY_REST") % [3.0, 4.0], "beside the largest")


func test_the_guide_tells_every_places_limits_in_four_languages() -> void:
	var was := TranslationServer.get_locale()
	for lang: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(lang)
		for j: Dictionary in Db.database()["jurisdiction"]:
			var lines := LimitWords.of_place(Db.database(), j["id"])
			assert_eq(lines.size(), maxi((j.get("day_limits", []) as Array).size(), 1), "%s %s: a line a limit, or that none was read" % [lang, j["id"]])
			for line: String in lines:
				assert_true(not line.contains("%") and not line.contains("LIMIT_") and not line.contains("SPECIES_"), "%s: %s" % [lang, line])
	TranslationServer.set_locale("en")
	assert_true(LimitWords.of_place(Db.database(), "tr_national")[0].contains("4 kg"), "Turkey's four kilos beside the largest")
	assert_eq(LimitWords.of_place(Db.database(), "es_canarias"), [tr("LIMIT_NOT_READ")] as Array[String], "the Canary Islands' is not known")
	assert_true(LimitWords.of_place(Db.database(), "gr_national")[0] == tr("LIMIT_GUIDES") % 5.0, "Greece's is from guides")
	TranslationServer.set_locale(was)


func test_a_fish_page_tells_its_own_limit() -> void:
	var sheet := FishSheet.new()
	var rows: Array = Almanac.today(Db.database(), Db.constants(), Db.record("spot", "saint_malo"), 6, "day")["species"]
	for row: Dictionary in rows:
		sheet.show_fish(row, {}, 15, 6)
		var first := sheet.rules().split("\n")[0]
		if row["species_id"] == "lieu":
			assert_true(first.ends_with(tr("LIMIT_A_DAY") % 2), "two pollack: " + first)
		elif row["species_id"] == "congre":
			assert_eq(sheet.rules(), tr("ALMANAC_MIN") % 60.0, "no number for a conger")
	sheet.free()


func test_the_words_on_a_fish_page_keep_their_size() -> void:
	var was := TranslationServer.get_locale()
	var sheet := FishSheet.new()
	for lang: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(lang)
		for spot: Dictionary in Db.database()["spot"]:
			for row: Dictionary in Almanac.today(Db.database(), Db.constants(), spot, 3, "day")["species"]:
				sheet.show_fish(row, {}, 15, 3)
				var lines := sheet.rules().split("\n")
				assert_true(lines.size() + int(sheet.closed_now) <= 3, "%s %s: room for the baits below: %s" % [lang, row["species_id"], sheet.rules()])
				for line: String in lines:
					assert_eq(UiTheme.fit_size(line, 376.0, 20), 20, "%s: %s" % [lang, line])
	sheet.free()
	TranslationServer.set_locale(was)


func test_a_quest_for_a_closed_fish_says_when_it_opens() -> void:
	var spot := Db.record("spot", "saint_malo")
	var hint := QuestFish.of("lieu", spot, {"month": 3, "day": 10, "slot": "day", "weather": "clear"}, SaveGame.fresh())
	assert_true(String(hint["away"]).contains("30 " + tr("MONTH_4")), "closed to 30 April: " + String(hint["away"]))
	hint = QuestFish.of("lieu", spot, {"month": 9, "day": 10, "slot": "day", "weather": "clear"}, SaveGame.fresh())
	assert_eq(String(hint["away"]), "", "open in September")
