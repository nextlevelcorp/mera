extends "res://tests/test_base.gd"
## Roadmap R21: one theme for every control.


func test_the_theme_styles_keys_and_panels() -> void:
	var t := UiTheme.make()
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		assert_true(t.get_stylebox(state, &"Button") is StyleBoxFlat, "a button has a %s look" % state)
		assert_true(t.get_stylebox(state, UiTheme.PRIMARY) is StyleBoxFlat, "the primary key has a %s look" % state)
	var up := t.get_stylebox(&"normal", &"Button") as StyleBoxFlat
	var down := t.get_stylebox(&"pressed", &"Button") as StyleBoxFlat
	assert_true(down.border_width_bottom < up.border_width_bottom and down.content_margin_top > up.content_margin_top, "a pressed key sinks onto its lip")
	assert_eq(t.get_type_variation_base(UiTheme.PRIMARY), &"Button", "the primary key is a button")
	assert_true((t.get_stylebox(&"normal", UiTheme.PRIMARY) as StyleBoxFlat).bg_color.is_equal_approx(UiTheme.APRICOT), "and apricot")
	assert_true(t.get_stylebox(&"panel", &"PanelContainer") is StyleBoxFlat, "panels share one look")


func test_every_word_can_be_read_on_what_it_stands_on() -> void:
	assert_true(UiTheme.contrast(UiTheme.INK, UiTheme.PEARL) >= 7.0, "ink on pearl")
	assert_true(UiTheme.contrast(UiTheme.INK, UiTheme.MIST) >= 7.0, "ink on mist")
	for tint: Color in [UiTheme.APRICOT, UiTheme.SEA_GLASS, UiTheme.SKY, UiTheme.LILAC, UiTheme.BUTTER, UiTheme.CORAL, UiTheme.LINE]:
		assert_true(UiTheme.contrast(UiTheme.INK, tint) >= 4.5, "ink on #%s" % tint.to_html(false))
	for paper: Color in [UiTheme.PEARL, UiTheme.MIST]:
		assert_true(UiTheme.contrast(UiTheme.INK_SOFT, paper) >= 4.5, "soft ink on #%s" % paper.to_html(false))
		assert_true(UiTheme.contrast(UiTheme.CORAL_INK, paper) >= 4.5, "coral ink on #%s" % paper.to_html(false))
	assert_true(absf(UiTheme.contrast(Color.BLACK, Color.WHITE) - 21.0) < 0.01, "the measure itself")


func test_the_font_has_every_letter_the_game_writes() -> void:
	# The web build has no system font to fall back on: a missing letter is an
	# empty box there (the rare mark was one until 2026-12-22).
	var file := FileAccess.open("res://locale/translations.csv", FileAccess.READ)
	assert_true(file != null, "the table opens")
	var missing := {}
	for c: String in file.get_as_text():
		if c.unicode_at(0) >= 32 and not ThemeDB.fallback_font.has_char(c.unicode_at(0)):
			missing[c] = true
	assert_eq(missing.keys(), [], "no letter is missing")


func test_every_tile_word_fits_its_tile_in_every_language() -> void:
	assert_eq(UiTheme.fit_size("Yem", 102.0, 18), 18, "a short word keeps its size")
	var was := TranslationServer.get_locale()
	for lang: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(lang)
		for key: String in ["FISH_LOG", "FISH_RIG", "FISH_BAIT", "SET_BUTTON", "FISH_SPEED", "FISH_REEL_IN", "PROTO_BACK", "BAG_TITLE", "ALBUM_TITLE"]:
			var word := String(TranslationServer.translate(key))
			var s := UiTheme.fit_size(word, 94.0, 18)
			assert_true(ThemeDB.fallback_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= 94.0, "%s fits (%s)" % [word, lang])
	TranslationServer.set_locale(was)


func test_a_long_result_scrolls_and_keeps_its_keys_on_the_screen() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "lrf", {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	scr.setup("")
	var ui: FishingHud = scr._ui
	ui.release_button.visible = false
	ui.result_detail.size = Vector2(540, 120)
	ui._fit_result()
	assert_eq(ui.result_scroll.custom_minimum_size.y, 120.0, "a short one stands in full")
	ui.result_detail.size = Vector2(540, 900)
	ui._fit_result()
	assert_eq(ui.result_scroll.custom_minimum_size.y, FishingHud.RESULT_WORDS_H, "a long one stops and scrolls")
	ui.release_button.visible = true
	ui._fit_result()
	assert_true(ui.result_scroll.custom_minimum_size.y < FishingHud.RESULT_WORDS_H, "and gives way to the release key")
	scr.free()


func test_the_cast_key_is_the_primary_one() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "lrf", {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	scr.setup("")
	assert_eq(scr._ui.main_button.theme_type_variation, UiTheme.PRIMARY, "Cast stands out")
	assert_true(scr._ui.main_button.custom_minimum_size.y >= FishingHud.TOUCH_MIN * 0.8, "and is big enough for a thumb")
	scr.free()


func test_a_pressed_tile_does_not_grow() -> void:
	UiTheme.install()
	var t := ThemeDB.get_default_theme()
	var up := t.get_stylebox(&"normal", UiTheme.HUD_TILE).get_minimum_size().y
	for state: StringName in [&"pressed", &"hover_pressed"]:
		assert_true(t.get_stylebox(state, UiTheme.HUD_TILE).get_minimum_size().y <= up + 4.0, "%s: %.0f px, up %.0f" % [state, t.get_stylebox(state, UiTheme.HUD_TILE).get_minimum_size().y, up])
