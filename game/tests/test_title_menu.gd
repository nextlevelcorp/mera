extends "res://tests/test_base.gd"
## The title (owner, 2026-12-25: it looked like an amateur's game): the
## water's edge from the side with the player on a jetty and the fish found
## there now (TitleWater), the name as its own mark (Wordmark), one large key
## and a row of small ones.

const SAVE := "user://test_title_menu.json"
const SCREENS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1558, 720)]


## The whole title in a view of its own, for a newcomer or for someone with
## fish in the log.
func _open(area: Vector2i, landed: bool, home := "istanbul") -> Control:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Profile.open(SAVE)
	SaveGame.set_setting(Profile.save, "language", TranslationServer.get_locale())
	if landed:
		SaveGame.record_catch(Profile.save, "istavrit", 14.0, 0.025, "2026-12-01")
	Profile.set_home(home)
	Profile.flush()
	var view := SubViewport.new()
	view.size = area
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var main: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.profile_path = SAVE
	view.add_child(main)
	return main


func _settle() -> void:
	for i in 4:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _close(main: Control) -> void:
	main.get_parent().free()
	Game.challenge = {}
	Profile.open("")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## Every word and key that stands on the picture.
func _parts(main: Control) -> Array[Control]:
	var out: Array[Control] = [main._mark.get_parent(), main._note, main._promise, main._story_key, main._keep_key, main._update_key,
		main._home_key, main._settings_button, main._streak_chip, main._event_key, main._primary]
	for k: Control in main._dock.get_children():
		out.append(k)
	return out.filter(func(c: Control) -> bool: return c.is_visible_in_tree())


func test_nothing_on_the_title_overlaps_or_leaves_the_screen() -> void:
	var long := {}   # the longest news of the year in each language
	for locale: String in SaveGame.LANGUAGES:
		TranslationServer.set_locale(locale)
		for home: Dictionary in Homes.all(Db.constants()):
			for month in 12:
				for day: int in [1, 15]:
					for e: Dictionary in CalendarEvents.current(Db.database(), Db.constants(), home["events"], {"year": 2027, "month": month + 1, "day": day}):
						var words: String = load("res://scenes/main.gd").event_text(e)
						if words.length() > String(long.get(locale, "")).length():
							long[locale] = words
	for locale: String in SaveGame.LANGUAGES:
		TranslationServer.set_locale(locale)
		for i_home in SCREENS.size() * 2:
			var area := SCREENS[i_home / 2]
			var main := _open(area, true, ["istanbul", "sesimbra"][i_home % 2])
			main._keep_key.visible = true
			main._update_key.visible = true
			main._streak_chip.text = main.title_streak_text({"at_risk": true, "streak": 128})
			main._streak_chip.visible = true
			main._say_news(String(long[locale]) + "  ›")
			main._event_key.visible = true
			await _settle()
			var parts := _parts(main)
			assert_true(parts.size() >= 17, "%s: all of them are there (%d)" % [locale, parts.size()])
			for i in parts.size():
				var r := parts[i].get_global_rect()
				var what := "%s %s: %s" % [locale, area, parts[i].get("text") if parts[i].get("text") != null else parts[i].name]
				assert_true(Rect2(Vector2.ZERO, area).encloses(r), "%s is on the screen: %s" % [what, r])
				if parts[i] is Button:
					assert_true(r.size.y >= UiTheme.LEAST_KEY and r.size.x >= UiTheme.LEAST_KEY, "%s: a finger finds it: %s" % [what, r.size])
				assert_true(not r.intersects(main._water.bait_on_screen()), "%s leaves the bait in sight" % what)
				for j in range(i + 1, parts.size()):
					assert_true(not r.intersects(parts[j].get_global_rect()), "%s is clear of %s" % [what, parts[j].get("text")])
			_close(main)
	TranslationServer.set_locale("en")


func test_a_newcomer_gets_fewer_keys() -> void:
	for landed: bool in [false, true]:
		var main := _open(SCREENS[0], landed)
		await _settle()
		for k: Button in [main._map_button, main._almanac, main._hut, main._story_key]:
			assert_eq(k.is_visible_in_tree(), landed, "%s, a fish landed: %s" % [k.text, landed])
		assert_true(main._primary == main._fishing and main._fishing.is_visible_in_tree() and main._walk.is_visible_in_tree(), "fishing and the walk are always there")
		_close(main)


func test_a_friends_link_is_the_first_key() -> void:
	Profile.open("")
	Game.challenge = (load("res://scenes/main.gd") as GDScript).new()._today()
	var main := _open(SCREENS[0], true)
	await _settle()
	assert_true(main._primary != main._fishing and main._primary.theme_type_variation == UiTheme.PRIMARY, "taking it up is the main action")
	assert_true(main._fishing.get_parent() == main._dock and main._fishing.is_visible_in_tree(), "and fishing on your own is still offered")
	_close(main)


func test_todays_water_is_marked_until_it_is_fished() -> void:
	var main := _open(SCREENS[0], true)
	await _settle()
	assert_true(main._new_today.visible, "not fished yet: a dot says so")
	SaveGame.record_daily(Profile.save, String(main._today()["daily"]), {"score_g": 40, "best_mm": 150})
	main._show_title(true)
	assert_true(not main._new_today.visible, "fished: the dot is gone")
	_close(main)


func test_a_sheet_lies_over_every_key() -> void:
	var main := _open(SCREENS[0], true)
	for sheet: Control in [main._settings, main._backup]:
		for under: Control in [main._keys, main._low_left, main._corner, main.get_node("Column")]:
			assert_true(sheet.get_index() > under.get_index(), "a sheet covers %s, whose keys are not pressed through it" % under.name)
	_close(main)


func test_the_first_launch_shows_the_name_over_the_question() -> void:
	var main := _open(SCREENS[0], false)
	main._ask_language()
	await _settle()
	assert_true(main._mark.is_visible_in_tree(), "the game says its name")
	for c: Control in [main._note, main._promise, main._primary, main._walk, main._home_key]:
		assert_true(not c.is_visible_in_tree(), "and asks nothing else")
	_close(main)


func test_long_news_breaks_before_its_last_part() -> void:
	var main := _open(SCREENS[0], true)
	main._say_news("This week: European anchovy running at Moda, Kadıköy · best at Evening  ›")
	assert_eq(main._event_key.text, "This week: European anchovy running at Moda, Kadıköy\nbest at Evening  ›", "two lines that each say something, and the arrow never alone")
	main._say_news("This week: closed · Moda  ›")
	assert_eq(main._event_key.text, "This week: closed · Moda  ›", "short news stays on one line")
	_close(main)


func test_the_picture_is_held_only_while_it_shows() -> void:
	var main := _open(SCREENS[0], true)
	await _settle()
	assert_true(main._water.visible and not main._scene.visible, "the water's edge; the anglers' picture waits for the opening")
	assert_eq(main._scene._dressed, "", "and holds none of its big layers")
	assert_true(main._water._figure != "", "the jetty's are loaded")
	main._show_title(false)
	assert_eq(main._water._figure, "", "and let go when a game begins")
	_close(main)


func test_the_fish_in_the_picture_are_the_ones_there_now() -> void:
	var k := Db.constants()
	for h: Dictionary in Homes.all(k):
		var spot := Db.record("spot", String(h["spot_id"]))
		for month: int in [1, 7]:
			for slot: String in Almanac.SLOTS:
				var rows: Array = Almanac.today(Db.database(), k, spot, month, slot)["species"]
				var w := TitleWater.new()
				w.set_life(rows)
				var here: Array = rows.filter(func(r: Dictionary) -> bool: return r["level"] != "out").map(func(r: Dictionary) -> String: return r["species_id"])
				var shown: Array = w._swimmers.map(func(f: Dictionary) -> String: return f["id"])
				assert_eq(shown, here.slice(0, TitleWater.NEAR.size() + TitleWater.MID.size()), "%s, month %d, %s: the likeliest, one of each" % [h["id"], month, slot])
				w.free()
	var empty := TitleWater.new()
	empty.set_life([])
	assert_true(empty._swimmers.is_empty() and empty._school == null, "no fish, no school")
	empty.free()


func test_every_angler_stands_on_the_jetty() -> void:
	for figure: String in AnglerLook.LOOKS.map(func(l: Dictionary) -> String: return l["figure"]):
		for part: String in ["", "_light"]:
			assert_true(ResourceLoader.exists("%sangler_%s%s.webp" % [TitleWater.DIR, figure, part]), "%s%s is drawn" % [figure, part])
	var w := TitleWater.new()
	for area: Vector2i in SCREENS:
		w.size = area
		var at := w.angler_on_screen()
		assert_true(Rect2(Vector2.ZERO, area).has_point(at) and at.x > area.x * 0.6, "%s: the angler is at the right: %s" % [area, at])
	w.free()


func test_the_water_has_a_light_for_every_hour_and_weather() -> void:
	var w := TitleWater.new()
	var keys: Array = (TitleWater.WATER["day"] as Dictionary).keys()
	for slot: String in TitleScene.SLOTS:
		assert_eq((TitleWater.WATER[slot] as Dictionary).keys(), keys, slot + " sets the same light")
		for kind: String in WaterView.SKIES:
			w.set_sky(slot, kind)
			assert_eq([w.slot, w.weather], [slot, kind], "%s, %s" % [slot, kind])
	w.free()


func test_the_name_is_written_stroke_by_stroke() -> void:
	var m := Wordmark.new()
	var mat := m.material as ShaderMaterial
	var last := 0
	for i in 11:
		m.written = i / 10.0
		var strokes: int = mat.get_shader_parameter("strokes")
		assert_true(strokes >= last, "it only grows: %d after %d" % [strokes, last])
		last = strokes
	assert_eq(last, Wordmark.STROKES.size(), "and ends whole")
	m.written = 0.0
	assert_eq(mat.get_shader_parameter("strokes"), 0, "nothing before it begins")
	m.free()
