extends "res://tests/test_base.gd"
## The first launch asks one thing, the language (owner, 2026-12-25). Who
## fishes and from which shore is settled by itself and changed later; and
## the debug build has a way into the real game.


func _main() -> Control:
	return (load("res://scenes/main.gd") as GDScript).new()


func test_only_a_first_launch_asks_for_the_language() -> void:
	var main := _main()
	var save := SaveGame.fresh()
	assert_true(main.asks_language(save), "a new save: ask")
	SaveGame.set_setting(save, "language", "tr")
	assert_true(not main.asks_language(save), "answered: never again")
	var old := SaveGame.fresh()
	old["log"] = {"istavrit": {"count": 3}}
	assert_true(not main.asks_language(old), "someone who has fished in the phone's language goes on in it")
	main.free()


func test_the_picker_offers_every_language_by_its_own_name() -> void:
	TranslationServer.set_locale("es")
	var got: Array[String] = []
	var picker := LanguagePicker.new()
	picker.picked.connect(func(code: String) -> void: got.append(code))
	assert_eq(picker.keys.size(), SaveGame.LANGUAGES.size(), "a key each")
	for code: String in picker.keys:
		var key: Button = picker.keys[code]
		assert_eq(key.text, SaveGame.LANGUAGES[code], "%s in its own words" % code)
		assert_eq(key.theme_type_variation == UiTheme.PRIMARY, code == "es", "%s: the phone's language stands out" % code)
		assert_true(key.custom_minimum_size.y >= UiTheme.LEAST_KEY, "a finger finds it")
	(picker.keys["pt"] as Button).pressed.emit()
	assert_eq(got, ["pt"] as Array[String], "a tap answers")
	var need := await room_of(picker.panel)
	assert_true(need.x <= 1200.0 and need.y <= 680.0, "it fits the screen: %s" % need)
	picker.free()
	TranslationServer.set_locale("en")


func test_the_language_settles_the_first_shore_without_asking() -> void:
	for pair: Array in [["tr", "istanbul"], ["en", "sesimbra"], ["es", "sesimbra"], ["pt", "sesimbra"]]:
		Profile.open("")
		TranslationServer.set_locale(pair[0])
		var main := _main()
		main._settle_home()
		assert_eq(Homes.chosen(Profile.save, Db.constants())["id"], pair[1], "%s starts there" % pair[0])
		TranslationServer.set_locale("tr" if pair[0] != "tr" else "en")
		main._settle_home()
		assert_eq(Homes.chosen(Profile.save, Db.constants())["id"], pair[1], "and another language later does not move them")
		main.free()
	Profile.open("")
	Profile.save["log"] = {"istavrit": {"count": 3}}
	var main := _main()
	main._settle_home()
	assert_eq(SaveGame.settings_of(Profile.save)["home"], "", "a save from before homes stays at the Galata Bridge")
	main.free()
	TranslationServer.set_locale("en")
	Profile.open("")


func test_the_debug_build_leads_to_the_real_game() -> void:
	var main := _main()
	assert_eq(main.release_page("https://nextlevelcorp.github.io/mera/debug/"), "https://nextlevelcorp.github.io/mera/", "from its folder")
	assert_eq(main.release_page("https://nextlevelcorp.github.io/mera/debug/index.html?c=1#x"), "https://nextlevelcorp.github.io/mera/", "from its page")
	assert_eq(main.release_page("http://127.0.0.1:8765/debug/index.html"), "http://127.0.0.1:8765/", "from a test server")
	main.free()
	for locale: String in SaveGame.LANGUAGES:
		assert_true(TranslationServer.get_translation_object(locale).get_message("DBG_RELEASE") != "", "%s: the key's words" % locale)
