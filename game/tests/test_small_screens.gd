extends "res://tests/test_base.gd"
## What a phone shows of the game (audit, 2026-12-24): a design pixel is about
## half a pixel of a phone's screen, so small words and keys that grow past
## the edge are lost there first.

const LANGS: Array[String] = ["en", "tr", "es", "pt"]


func _scripts(dir: String, out: Array[String]) -> Array[String]:
	for d: String in DirAccess.get_directories_at(dir):
		if d not in ["water_prototype", "sea", "audio"]:   # a debug page, and no words of their own
			_scripts(dir.path_join(d), out)
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out


func test_no_words_are_set_smaller_than_a_phone_can_show() -> void:
	var set_size := RegEx.create_from_string("fs := (\\d\\d)$|font_size\", (\\d+)\\)|_label\\((\\d+)[,)]|fit_size\\(.*?, (\\d+)(?:, \\d+)?\\)|draw_(?:multiline_)?string\\(.*?, (\\d\\d+), (?:\\d, )?(?:Color\\()?UiTheme")
	var made := RegEx.create_from_string("(?:_button|_plain_label|_card_label)\\(.*?, (\\d+)[,)]")
	var small: Array[String] = []
	for path: String in _scripts("res://scenes", []) + _scripts("res://ui", []):
		var n := 0
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			n += 1
			if line.strip_edges().begins_with("#") or line.contains("func ") and not line.contains("func()") or line.contains("Debug"):
				continue
			for re: RegEx in [set_size, made]:
				for m: RegExMatch in re.search_all(line):
					for g in range(1, m.get_group_count() + 1):
						if m.get_string(g) != "" and int(m.get_string(g)) < UiTheme.LEAST:
							small.append("%s:%d" % [path.get_file(), n])
	assert_eq(small, [], "no words under %d" % UiTheme.LEAST)


func test_a_key_at_the_right_edge_grows_to_the_left() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "lrf", {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	scr.setup("")
	for c: Node in scr._ui.get_children():
		if c is Button and (c as Button).anchor_left == 1.0:
			assert_eq((c as Button).grow_horizontal, Control.GROW_DIRECTION_BEGIN, "'%s' never passes the edge" % (c as Button).text)
	scr.free()


func test_the_shops_fit_the_screen_with_a_clue_on_top() -> void:
	var was := TranslationServer.get_locale()
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		for l: Dictionary in Db.legends():
			for clue: String in ["who", "how"]:
				var words := ShopPanel.story_text(l, clue, SaveGame.fresh())
				var rows := ShopPanel.rows_height(words)
				assert_true(rows >= 200.0, "%s %s leaves room for the wares in %s: %.0f" % [l["id"], clue, lang, rows])
				assert_true(rows + ShopPanel.story_height(words) <= ShopPanel.ROWS_H, "and the panel stays as tall as without it")
	assert_eq(ShopPanel.rows_height(""), ShopPanel.ROWS_H, "without a clue the wares have all of it")
	var shop := ShopPanel.new()
	shop.open("fishmonger")   # no big fish to tell of here
	assert_eq(shop._scroll.custom_minimum_size.y, ShopPanel.ROWS_H, "the open shop shows them")
	shop.free()
	TranslationServer.set_locale(was)


func test_the_street_card_names_one_quest_and_counts_the_rest() -> void:
	var titles: Array[String] = ["Supper", "One fish", "Night"]
	assert_eq(WorldScreen.quests_line([] as Array[String]), "", "none, no line")
	assert_true(WorldScreen.quests_line(["Supper"] as Array[String]).ends_with("Supper"), "one by its name")
	assert_true(WorldScreen.quests_line(titles).ends_with("Supper +2"), "more as a number")


func test_a_shops_board_is_as_wide_as_its_name() -> void:
	for locale: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(locale)
		for key: String in ["SHOP_TACKLE", "SHOP_FISHMONGER"]:
			var text := TranslationServer.translate(key)
			var words := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9 * WorldPainter.TEXT_SCALE).x / WorldPainter.TEXT_SCALE / WorldPainter.PX
			assert_true(WorldPainter.board_width(text, 3.6) >= words + 0.4, "%s in %s: %.1f m of words on a board of %.1f m" % [text, locale, words, WorldPainter.board_width(text, 3.6)])
	TranslationServer.set_locale("en")
