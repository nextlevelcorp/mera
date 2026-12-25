extends "res://tests/test_base.gd"
## An iPhone's browser may erase a page's save after seven days without a
## visit; opened from the home screen the game keeps it, but starts with an
## empty save of its own. So the title says so there, and how to take the
## save along (owner, 2026-12-25). And the thanks say what the game keeps.


func _title(landed: bool) -> Control:
	Profile.open("")
	if landed:
		Profile.save["log"] = {"istavrit": {"count": 1, "best_cm": 14.0}}
	var main: Control = (load("res://scenes/main.gd") as GDScript).new()
	main._keep_key = Button.new()
	main.add_child(main._keep_key)
	return main


func test_the_key_is_there_only_where_the_save_can_be_erased() -> void:
	for landed: bool in [false, true]:
		for on_iphone: bool in [false, true]:
			HomeScreen.pretend = on_iphone
			var main := _title(landed)
			main._show_keep_key()
			assert_eq(main._keep_key.visible, landed and on_iphone, "a fish landed: %s, an iPhone's browser: %s" % [landed, on_iphone])
			main.free()
	HomeScreen.pretend = false
	Profile.open("")


func test_the_sheet_tells_the_steps_there_and_only_there() -> void:
	Profile.open("")
	var sheet := BackupSheet.new()
	sheet.open()
	assert_true(not sheet.steps.visible, "elsewhere the sheet is as it was")
	HomeScreen.pretend = true
	sheet.open()
	assert_true(sheet.steps.visible, "in an iPhone's browser it tells the steps")
	for key: String in ["SET_BUTTON", "BACKUP_KEY", "BACKUP_PASTE", "BACKUP_COPY"]:
		assert_true(sheet.steps.text.contains(sheet.tr(key)), "and names the key %s as it is written on it" % key)
	HomeScreen.pretend = false
	sheet.free()


func test_the_steps_fit_the_screen_in_every_language() -> void:
	Profile.open("")
	HomeScreen.pretend = true
	for locale: String in SaveGame.LANGUAGES:
		TranslationServer.set_locale(locale)
		var sheet := BackupSheet.new()
		sheet.open()
		sheet.answer.text = sheet.tr("KEEP_COPIED")
		var least := await room_of(sheet)
		assert_true(least.x <= 1240.0 and least.y <= 700.0, "%s: %s" % [locale, least])
		sheet.free()
	HomeScreen.pretend = false
	TranslationServer.set_locale("en")


func test_the_thanks_open_what_the_game_keeps() -> void:
	var main: Control = (load("res://scenes/main.gd") as GDScript).new()
	for locale: String in SaveGame.LANGUAGES:
		TranslationServer.set_locale(locale)
		var words: String = main.privacy_text()
		assert_true(not words.contains("PRIVACY_"), "%s: every paragraph is translated" % locale)
		assert_true(words.contains("IP"), "%s: it says who sees the address" % locale)
		var card: Control = main.privacy_card()
		var need := await room_of(card)
		assert_true(need.x <= 1200.0 and need.y <= 660.0, "%s: it fits the screen: %s" % [locale, need])
		card.free()
	TranslationServer.set_locale("en")
	main.free()
