extends "res://tests/test_base.gd"
## The opening a newcomer sees (audit, 2026-12-24: it was three plain pages
## of text on a grey shade): the title's own picture comes closer to what each
## page tells of.

const LANGS: Array[String] = ["en", "tr", "es", "pt"]


func _opening(home: Dictionary) -> OpeningView:
	var o := OpeningView.new(home, TitleScene.new())
	o.calm = true
	o.size = Vector2(1280, 720)
	o.show_page(0)
	return o


func _drop(o: OpeningView) -> void:
	o.scene.free()
	o.free()


func test_the_picture_comes_closer_without_leaving_itself() -> void:
	for area: Vector2 in [Vector2(1280, 720), Vector2(1558, 720), Vector2(1720, 720)]:
		var wide := TitleScene.crop_for(area)
		assert_eq(TitleScene.crop_for(area, 1.0, Vector2(0.9, 0.9)), wide, "%s: not nearer, not moved" % area)
		for at: Vector2 in [Vector2(TitleScene.FOCUS, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 1.0)]:
			var near := TitleScene.crop_for(area, 2.0, at)
			assert_near(near.size.x, wide.size.x * 0.5, "%s %s: half as wide" % [area, at], 0.0001)
			assert_near(near.size.y, wide.size.y * 0.5, "%s %s: and half as high" % [area, at], 0.0001)
			assert_true(Rect2(-0.0001, -0.0001, 1.0002, 1.0002).encloses(near), "%s %s: inside the picture: %s" % [area, at, near])
		var on_angler := TitleScene.crop_for(area, 2.0, Vector2(TitleScene.FOCUS, 0.5))
		assert_near(on_angler.get_center().x, TitleScene.FOCUS, "%s: the angler in the middle" % area, 0.0001)


func test_every_page_shows_what_it_tells_of() -> void:
	var k := Db.constants()
	for h: Dictionary in Homes.all(k):
		assert_eq((h["intro"] as Array).size(), OpeningView.SHOTS.size(), "%s: a view for every page" % h["id"])
		var o := _opening(h)
		assert_true(not o.lure.visible and not o.places.visible, "%s: the shore alone first" % h["id"])
		o.show_page(1)
		assert_true(o.lure.visible, "%s: the rig the angler lends" % h["id"])
		assert_eq(o.lure.item, FightSetup.lure_id(FishingScreen.pick_rig("", SaveGame.fresh(), "lrf")), "%s: is the one on the first rod" % h["id"])
		assert_true(o.scene.nearer > 1.5, "%s: the angler from close by" % h["id"])
		o.show_page(2)
		assert_true(o.places.visible and not o.lure.visible, "%s: the other shores last" % h["id"])
		var countries := 0
		for c: Dictionary in MapModel.countries(Db.database()):
			countries += 0 if (c["spots"] as Array).is_empty() else 1
		assert_eq(o.places.get_child_count(), countries, "%s: one shore of every country" % h["id"])
		assert_eq(o.shores[0], h["spot_id"], "%s: their own first" % h["id"])
		for id: String in o.shores:
			assert_true(ResourceLoader.exists(MapScreen.PLACES + id + ".webp"), "%s: a picture of %s" % [h["id"], id])
		assert_near(o.scene.nearer, 1.0, "%s: the picture is whole again" % h["id"], 0.001)
		_drop(o)


func test_the_keys_lead_to_the_rail_once() -> void:
	var home: Dictionary = Homes.all(Db.constants())[0]
	for way: String in ["pages", "skip"]:
		var o := _opening(home)
		var ends := [0]
		o.ended.connect(func() -> void: ends[0] += 1)
		if way == "pages":
			o.next.pressed.emit()
			o.next.pressed.emit()
			assert_eq(ends[0], 0, "still on the last page")
			assert_eq(o.next.text, TranslationServer.translate("INTRO_GO"), "whose key says where it goes")
			o.next.pressed.emit()
		else:
			o.skip.pressed.emit()
		assert_eq(ends[0], 1, "%s: ends" % way)
		o.next.pressed.emit()
		o.skip.pressed.emit()
		assert_eq(ends[0], 1, "%s: a second tap does nothing" % way)
		_drop(o)


func test_the_next_key_stays_where_the_thumb_is() -> void:
	var o := _opening(Homes.all(Db.constants())[0])
	var wide: Array[float] = []
	for i in OpeningView.SHOTS.size():
		o.show_page(i)
		wide.append((await room_of(o.card)).x)
	assert_eq(wide, [wide[0], wide[0], wide[0]] as Array[float], "the card is as wide on every page")
	_drop(o)


func test_a_tap_anywhere_turns_the_page() -> void:
	var o := _opening(Homes.all(Db.constants())[0])
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	o._gui_input(tap)
	assert_eq(o._page, 0, "not with the tap that opened it")
	o._shown_ms -= 1000
	o._gui_input(tap)
	assert_eq(o._page, 1, "the next page")
	_drop(o)


func test_the_words_fit_in_every_language() -> void:
	var before := TranslationServer.get_locale()
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		for h: Dictionary in Homes.all(Db.constants()):
			var o := _opening(h)
			for i in OpeningView.SHOTS.size():
				o.show_page(i)
				var need := await room_of(o.card)
				var over := await room_of(o.places) if o.places.visible else Vector2.ZERO
				assert_true(need.x <= 1240.0 and over.x <= 1240.0, "%s %s page %d: %s and %s wide" % [lang, h["id"], i + 1, need.x, over.x])
				assert_true(need.y + over.y + 60.0 <= 720.0, "%s %s page %d: %s high" % [lang, h["id"], i + 1, need.y + over.y])
				assert_true(o.words.text.length() > 10 and not o.words.text.begins_with("INTRO"), "%s %s page %d is told" % [lang, h["id"], i + 1])
			_drop(o)
	TranslationServer.set_locale(before)
