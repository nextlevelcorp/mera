extends "res://tests/test_base.gd"
## The ten minutes after the first fish (owner, 2027-01-02): out to the street,
## someone who wants to see the fish, the first sale.


func _save(fish: int, days := 1) -> Dictionary:
	var s := SaveGame.fresh()
	s["log"]["istavrit"] = {"count": 1}
	s["days"]["total"] = days
	for i in fish:
		Inventory.add_fish(s, "istavrit", 17.0, 0.04, "2027-01-02")
	return s


func _next(s: Dictionary, marks: Dictionary, skipped: Array = [], quests: Array = []) -> String:
	var people := {"far": Vector2(20, 0), "near": Vector2(5, 0)}
	var step := FirstSteps.next(s, quests, marks, people, [{"id": "tackle", "pos": Vector2.ZERO}, {"id": "fishmonger", "pos": Vector2(9, 9)}],
		Db.database()["species"], Db.shop(), Vector2.ZERO, skipped)
	return "" if step.is_empty() else "%s:%s" % [step["step"], step["id"]]


func test_the_street_points_to_one_thing_at_a_time() -> void:
	var offers := {"far": "offer", "near": "offer"}
	var s := _save(2)
	assert_eq(_next(s, offers), "show:near", "first the nearest who asks for something")
	assert_eq(_next(s, offers, ["show"]), "sell:fishmonger", "who said no goes on to the sale")
	s["quests"] = {"active": ["q"], "done": [], "progress": {}}
	assert_eq(_next(s, {"far": "ready", "near": "offer"}), "bring:far", "what was asked for goes first")
	assert_eq(_next(s, offers), "sell:fishmonger", "one promise is enough for a first day")
	assert_eq(_next(s, offers, ["sell"]), "", "then back to the water")
	assert_eq(_next(_save(0), {}), "", "with no fish there is nothing to sell")


func test_a_promised_fish_is_not_sent_to_the_fishmonger() -> void:
	var s := _save(2)
	var q := {"id": "q", "giver": "near", "need": {"species": "istavrit", "count": 3}}
	s["quests"] = {"active": ["q"], "done": [], "progress": {}}
	assert_eq(_next(s, {}, [], [q]), "", "both are wanted")
	Inventory.add_fish(s, "istavrit", 18.0, 0.05, "2027-01-02")
	Inventory.add_fish(s, "istavrit", 18.0, 0.05, "2027-01-02")
	assert_eq(_next(s, {}, [], [q]), "sell:fishmonger", "the fourth is to spare")


func test_only_the_first_day_points() -> void:
	assert_eq(_next(_save(2, 2), {"near": "offer"}), "", "a second day fished knows the way")
	assert_eq(_next(SaveGame.fresh(), {"near": "offer"}), "", "without a fish the arrow shows the water")


func test_the_street_says_it_and_the_arrow_shows_it() -> void:
	var was := Profile.save
	for home: Dictionary in Db.constants()["HOMES"]:
		Profile.save = _save(2)
		var world := WorldScreen.new()
		world.profile_path = ""
		world.area_id = home["area_id"]
		world.conditions = {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3}
		world.setup()
		Profile.save = _save(2)
		world._goal_s = 0.0
		world._process(0.016)
		world._process(0.016)
		assert_true(world._step.get("step", "") in [FirstSteps.SHOW, FirstSteps.SELL], "%s: there is a step: %s" % [home["id"], world._step])
		assert_eq(world._prompt.text, world._step_text(), "%s: in words" % home["id"])
		assert_true(world._step_text() != "" and not world._step_text().contains("%"), "%s: %s" % [home["id"], world._step_text()])
		world.free()
	Profile.save = was


func test_the_trips_words_wait_for_the_level_card() -> void:
	var world := WorldScreen.new()
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.show_toast("Last trip", 4.0)
	world.celebrate_level({"from": 1, "to": 2})
	world._process(0.016)
	assert_true(not world._toast.visible and world._toast_s == 4.0, "behind the card it waits")
	world._level_card.free()
	world._process(0.016)
	assert_true(world._toast.visible and world._toast_s < 4.0, "then it has its full time")
	world.free()


func test_sell_all_is_always_in_sight() -> void:
	var was := Profile.save
	Profile.save = _save(1)
	var panel := ShopPanel.new()
	panel.open("fishmonger")
	assert_true(not panel._all.visible, "one fish has its own key")
	for i in 20:
		Inventory.add_fish(Profile.save, "istavrit", 17.0, 0.04, "2027-01-02")
	panel.open("fishmonger")
	assert_true(panel._all.visible and not panel._scroll.is_ancestor_of(panel._all), "under the list, not in it")
	var one := panel._scroll.custom_minimum_size.y
	panel._all.pressed.emit()
	assert_eq(Inventory.fish_count(Profile.save), 0, "and it sells")
	assert_true(not panel._all.visible and panel._scroll.custom_minimum_size.y > one, "then gives its room back")
	panel.open("tackle")
	assert_true(not panel._all.visible, "the tackle shop buys nothing")
	panel.free()
	Profile.save = was


func test_the_first_card_leads_to_the_street() -> void:
	var home: Dictionary = Db.constants()["HOMES"][0]
	for case: Array in [[true, home["spot_id"], true], [false, home["spot_id"], false], [true, "maro", false]]:
		var first: bool = case[0]
		var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
		screen.save_enabled = false
		screen.request = Game.fishing_request(String(case[1]), "", "", {"slot": "day", "month": 1, "wind_dir": "N", "wind_ms": 3})
		screen.setup("")
		SaveGame.set_setting(screen.save, "home", home["id"])
		screen._began_newcomer = first
		screen._fight_ctx = {"species": Db.record("species", "istavrit")}
		screen._result = {"outcome": FightSim.OUTCOME_LANDED, "species_id": "istavrit", "length_cm": 17.0, "weight_kg": 0.04, "kept": true}
		screen._show_result()
		assert_eq(screen._ui.street_button.visible, case[2], "first fish %s at %s" % [first, case[1]])
		screen.free()


func test_the_trip_reads_right_with_one_cast() -> void:
	for l: String in ["en", "tr", "es", "pt"]:
		var t := TranslationServer.get_translation_object(l).get_message("TRIP_SUMMARY")
		assert_true(String(t).contains(": %d"), "%s: a count after its word needs no plural" % l)
