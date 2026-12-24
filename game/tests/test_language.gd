extends "res://tests/test_base.gd"
## The language a player picks (owner, 2026-12-24): the phone's own until
## then, kept in the save's settings, on the title's sheet only, because the
## title is built again in it.


func test_the_save_keeps_a_language_the_game_speaks() -> void:
	var s := SaveGame.fresh()
	assert_eq(SaveGame.settings_of(s)["language"], "", "the phone's until the player picks one")
	for code: String in SaveGame.LANGUAGES:
		SaveGame.set_setting(s, "language", code)
		assert_eq(SaveGame.settings_of(s)["language"], code, "%s is kept" % code)
		assert_eq(SaveGame.from_data(JSON.parse_string(JSON.stringify(s)))["save"]["settings"]["language"], code, "%s after reading the file" % code)
	SaveGame.set_setting(s, "language", "xx")
	assert_eq(SaveGame.settings_of(s)["language"], "", "one it does not speak is the phone's again")
	assert_eq(SaveGame.settings_of({"settings": {"language": 3}})["language"], "", "and so is a broken one")
	var loaded := Array(TranslationServer.get_loaded_locales())
	loaded.sort()
	var offered := SaveGame.LANGUAGES.keys()
	offered.sort()
	assert_eq(offered, loaded, "every language of the table is offered")


func test_the_chosen_language_is_spoken_from_the_start() -> void:
	var before := TranslationServer.get_locale()
	var save := SaveGame.fresh()
	SaveGame.set_setting(save, "language", "es")
	SettingsSheet.speak(save)
	assert_eq(TranslationServer.get_locale(), "es", "the player's")
	SaveGame.set_setting(save, "language", "")
	SettingsSheet.speak(save)
	assert_eq(TranslationServer.get_locale(), TranslationServer.standardize_locale(OS.get_locale()), "the phone's")
	TranslationServer.set_locale(before)


func test_the_titles_sheet_offers_each_language_by_its_own_name() -> void:
	Profile.open("")
	SaveGame.set_setting(Profile.save, "language", "tr")
	var street := SettingsSheet.of_profile()
	assert_eq(street.languages.size(), 0, "not in the street or on the water")
	var sheet := SettingsSheet.of_profile()
	sheet.add_languages()
	sheet.show_values(Profile.save)
	assert_eq(sheet.languages.size(), SaveGame.LANGUAGES.size(), "a key each")
	for code: String in sheet.languages:
		var key: Button = sheet.languages[code]
		assert_eq(key.text, SaveGame.LANGUAGES[code], "in its own words")
		assert_eq(key.button_pressed, code == "tr", "%s: the one spoken is marked" % code)
	var heard: Array[String] = []
	sheet.language_chosen.connect(func(code: String) -> void: heard.append(code))
	(sheet.languages["pt"] as Button).pressed.emit()
	assert_eq(heard, ["pt"] as Array[String], "a tap says which")
	assert_eq(SaveGame.settings_of(Profile.save)["language"], "pt", "and it is in the save")
	assert_true(sheet.get_combined_minimum_size().y <= 720.0, "the sheet fits the screen: %s" % sheet.get_combined_minimum_size())
	street.free()
	sheet.free()
	Profile.open("")
