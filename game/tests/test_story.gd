extends "res://tests/test_base.gd"
## The game's story has an end (owner, 2026-12-24: "make the last
## improvements and finish the game"): the old hand who lends the first rig
## asks three things, and when all three are done the player hands that rig on.

const LANGS: Array[String] = ["en", "tr", "es", "pt"]


func _k() -> Dictionary:
	return Db.constants()


## A save at this home with so many lessons learnt and these named fish landed.
func _save(home: String, lessons: int, legends: Array) -> Dictionary:
	var save := SaveGame.fresh()
	SaveGame.set_setting(save, "home", home)
	for m in range(1, lessons + 1):
		(Quests.state(save)["done"] as Array).append(YearLessons.id_of(m))
	for l: Dictionary in Db.legends():
		if l["id"] in legends:
			Legends.land(save, l, 5.0, "2026-12-24")
	SaveGame.record_catch(save, "lufer", 78.0, 5.0, "2026-12-24")
	return save


func _others(home: String) -> Array:
	var own := String(Homes.of(_k(), home)["story"]["legend"])
	return Db.legends().map(func(l: Dictionary) -> String: return l["id"]).filter(func(id: String) -> bool: return id != own)


func test_every_home_has_its_own_big_fish_to_land() -> void:
	for h: Dictionary in Homes.all(_k()):
		var own := Db.legends().filter(func(l: Dictionary) -> bool: return l["id"] == h["story"]["legend"])
		assert_eq(own.size(), 1, "%s: the fish exists" % h["id"])
		assert_eq(own[0]["spot"], h["spot_id"], "%s: and lives at that shore" % h["id"])


func test_the_three_steps_count_what_the_save_holds() -> void:
	for h: Dictionary in Homes.all(_k()):
		var id := String(h["id"])
		var own := String(h["story"]["legend"])
		var need := int(_k()["STORY_SHORES"])
		var values := func(save: Dictionary) -> Array: return Story.steps(save, _k()).map(func(s: Dictionary) -> int: return s["value"])
		assert_eq(values.call(_save(id, 0, [])), [0, 0, 0], "%s: nothing yet" % id)
		assert_eq(values.call(_save(id, 5, [own])), [5, 0, 1], "%s: the home's fish is not another shore's" % id)
		assert_eq(values.call(_save(id, 12, _others(id).slice(0, need + 2))), [12, need, 0], "%s: no more than is asked" % id)
		assert_eq(Story.done_count(_save(id, 12, _others(id).slice(0, need)), _k()), 2, "%s: two of three" % id)


func test_the_end_is_ready_once_and_told_once() -> void:
	var all := _save("istanbul", 12, _others("istanbul").slice(0, int(_k()["STORY_SHORES"])) + ["galata_sultan"])
	var short := _save("istanbul", 11, _others("istanbul") + ["galata_sultan"])
	assert_true(not Story.is_ready(short, _k()), "a month is missing")
	assert_true(Story.is_ready(all, _k()), "all three are done")
	assert_true(not Story.is_told(all), "and it waits to be told")
	Story.tell(all)
	Story.tell(all)
	assert_true(Story.is_told(all), "told")
	assert_eq((Quests.state(all)["done"] as Array).count(Story.ID), 1, "and kept once, with the quests done: no new save field")
	assert_true(SaveGame.is_valid(all), "the save is a save")
	assert_eq(YearLessons.done_count(all), 12, "it is not a lesson")


func test_a_told_story_stays_told_when_the_home_changes() -> void:
	var save := _save("istanbul", 12, _others("istanbul").slice(0, 4) + ["galata_sultan"])
	Story.tell(save)
	SaveGame.set_setting(save, "home", "sesimbra")
	assert_true(Story.is_told(save), "the end is not taken back")


# ------------------------------------------------- goals that fit the game now

func test_the_last_goals_ask_for_all_there_is() -> void:
	var last := {}
	for g: Dictionary in Db.goals():
		if g["kind"] in ["species_caught", "legends_landed", "story_steps"]:
			last[g["kind"]] = maxi(int(last.get(g["kind"], 0)), int(g["target"]))
	var living := {}
	for s: Dictionary in Db.database()["spot"]:
		for e: Dictionary in s["species"]:
			living[e["species_id"]] = true
	assert_eq(last["species_caught"], living.size(), "every kind that lives somewhere")
	assert_eq(last["legends_landed"], Db.legends().size(), "every named big fish")
	assert_eq(last["story_steps"], 3, "and the story")


func test_the_story_is_a_goal() -> void:
	var g: Dictionary = Db.goals().filter(func(x: Dictionary) -> bool: return x["kind"] == "story_steps")[0]
	var p := Mastery.progress(g, _save("istanbul", 12, []), _k())
	assert_eq([p["value"], p["done"]], [1.0, false], "a step done counts")


# --------------------------------------------------------------- the end itself

func _ending(home: String, save: Dictionary) -> EndingView:
	var o := EndingView.new(Homes.of(_k(), home), TitleScene.new(), save)
	o.calm = true
	o.size = Vector2(1280, 720)
	o.show_page(0)
	return o


func _drop(o: OpeningView) -> void:
	o.scene.free()
	o.free()


func test_the_end_answers_the_opening() -> void:
	for h: Dictionary in Homes.all(_k()):
		var id := String(h["id"])
		var save := _save(id, 12, _others(id).slice(0, 6) + [h["story"]["legend"]])
		var o := _ending(id, save)
		assert_true(not o.lure.visible and not o.places.visible, "%s: the shore first" % id)
		o.show_page(1)
		assert_true(o.lure.visible, "%s: the rig that was lent" % id)
		assert_eq(o.lure.item, FightSetup.lure_id(FishingScreen.FIRST_TRIP_RIG), "%s: the very one" % id)
		o.show_page(2)
		assert_eq(o.places.get_child_count(), EndingView.TILES, "%s: the shores of the fish landed" % id)
		assert_eq(o.shores[0], h["spot_id"], "%s: home first" % id)
		o.show_page(3)
		assert_true(o.numbers.visible and not o.places.visible, "%s: what was fished in numbers" % id)
		var ended := [0]
		o.ended.connect(func() -> void: ended[0] += 1)
		o.next.pressed.emit()
		o.next.pressed.emit()
		assert_eq(ended[0], 1, "%s: it ends once" % id)
		_drop(o)


func test_the_numbers_are_the_players_own() -> void:
	var save := _save("istanbul", 12, ["galata_sultan"])
	SaveGame.record_catch(save, "istavrit", 18.0, 0.07, "2026-12-24")
	save["stats"]["fish_landed"] = 412
	var rows := EndingView.numbers_of(save)
	assert_eq(rows[0], ["412", TranslationServer.translate("STORY_FISH")], "the fish landed")
	assert_eq(rows[1][0], "2", "the kinds")
	assert_true(String(rows[3][0]).contains("5") and String(rows[3][1]).contains(TranslationServer.translate(Db.record("species", "lufer")["name_key"])), "the heaviest, by name: %s" % str(rows[3]))


func test_the_story_fits_the_screen_in_every_language() -> void:
	var before := TranslationServer.get_locale()
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		for h: Dictionary in Homes.all(_k()):
			var id := String(h["id"])
			var save := _save(id, 12, _others(id).slice(0, 6) + [h["story"]["legend"]])
			var o := _ending(id, save)
			for i in 4:
				o.show_page(i)
				var need := await room_of(o.card)
				var tiles := await room_of(o.places) if o.places.visible else Vector2.ZERO
				var sums := await room_of(o.numbers) if o.numbers.visible else Vector2.ZERO
				var over := maxf(tiles.y, sums.y)
				assert_true(maxf(need.x, maxf(tiles.x, sums.x)) <= 1240.0, "%s %s page %d is not too wide" % [lang, id, i + 1])
				assert_true(need.y + over + 170.0 <= 720.0, "%s %s page %d: %s high" % [lang, id, i + 1, need.y + over])
				assert_true(o.words.text.length() > 10 and not o.words.text.begins_with("STORY"), "%s %s page %d is told" % [lang, id, i + 1])
			_drop(o)
			var road := RoadCard.new(Homes.of(_k(), id), _save(id, 5, []))
			var size := await room_of(road)
			assert_true(size.x <= 1200.0 and size.y <= 680.0, "%s %s: the road is %s" % [lang, id, size])
			road.free()
	TranslationServer.set_locale(before)


func test_the_road_leads_somewhere_from_every_step() -> void:
	var road := RoadCard.new(Homes.of(_k(), "istanbul"), _save("istanbul", 12, []))
	assert_eq(road.keys.size(), 3, "three steps")
	assert_true(road.keys["year"].disabled, "a step done asks for nothing")
	var gone := []
	road.go.connect(func(step: String) -> void: gone.append(step))
	road.keys["shores"].pressed.emit()
	road.keys["own"].pressed.emit()
	assert_eq(gone, ["shores", "own"], "the others say where to")
	road.free()


# ------------------------------------------------------------------- the thanks

func test_the_credits_carry_the_engines_licence() -> void:
	var main: Control = load("res://scenes/main.gd").new()
	var words: String = main.credits_text()
	assert_true(words.contains("Godot Engine"), "the engine is named")
	assert_true(words.contains("Natural Earth"), "and the maps")
	var before := TranslationServer.get_locale()
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		var card: Control = main.credits_card()
		var need := await room_of(card)
		assert_true(need.x <= 1200.0 and need.y <= 660.0, "%s: the thanks fit the screen: %s" % [lang, need])
		card.free()
	TranslationServer.set_locale(before)
	var full: String = main.licence_text()
	assert_true(full.contains("Permission is hereby granted, free of charge"), "with its licence")
	for part: String in ["The FreeType Project", "Mbed TLS", "Noto Sans font", "The goals of the Open Font License (OFL)"]:
		assert_true(full.contains(part), "and those of what it is built from: %s" % part)
	main.free()
