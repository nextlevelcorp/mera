extends "res://tests/test_base.gd"
## The catch card (proof sprint, 2026-11-28): a picture of a landed fish to
## keep or share, saved on the phone or handed to the phone's share sheet; the
## game sends nothing itself.


func test_the_card_names_the_fish_its_size_place_and_time() -> void:
	var db := Db.database()
	var spot: Dictionary = db["spot"][0]
	var info := CatchCard.info_of(Db.record("species", "istavrit"), 21.43, 0.087, spot, spot["positions"][0], "evening", "2026-11-28")
	assert_eq(String(info["name"]), tr("SPECIES_HORSE_MACKEREL"), "the local name")
	assert_eq(String(info["scientific"]), String(Db.record("species", "istavrit")["scientific_name"]), "and the scientific one")
	assert_eq(String(info["size"]), "21.4 cm · 0.09 kg", "length to a millimetre, weight to ten grams")
	assert_true(String(info["place"]).contains(tr(String(spot["name_key"]))), "the real place")
	assert_true(String(info["when"]).begins_with("2026-11-28"), "the date and the time of day")
	assert_eq(String(info["file"]), "mera-istavrit-2026-11-28.png", "a file name to save it under")


func test_a_shared_card_says_what_where_and_how_to_play() -> void:
	var db := Db.database()
	var spot: Dictionary = db["spot"][0]
	var info := CatchCard.info_of(Db.record("species", "istavrit"), 21.43, 0.087, spot, spot["positions"][0], "evening", "2026-11-28")
	var text := CatchCard.share_text(info)
	for part: String in [String(info["name"]), String(info["size"]), String(info["place"])]:
		assert_true(text.contains(part), "the words name the fish, its size and the place: " + part)
	assert_true(text.ends_with("https://nextlevelcorp.github.io/mera/"), "and end with the game's address")
	assert_true(not CardShare.can_share(), "off the web nothing can be shared; the card is saved")


func test_the_card_key_shows_only_after_a_landed_fish() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("", "", "lrf")
	screen.setup("")
	assert_true(screen.card_info().is_empty(), "nothing landed, no card")
	var species_id: String = Db.database()["spot"][0]["species"][0]["species_id"]
	var landed := false
	for attempt in 12:
		screen.cast_with_power(0.8)
		screen._land_lure()
		screen._start_fight({"species_id": species_id, "u": 0.2, "timing_quality": 0.9, "hook": 0.9, "distance_m": 12.0})
		for i in 4000:
			if screen.phase != FishingScreen.Phase.FIGHT:
				break
			var kicking: bool = screen._hud["in_landing"] and screen._hud["kicking"]
			screen.set_fight_input(not kicking, 0.0, false, 0.4)
			screen._step_fight(1.0 / 30.0)
		if screen._result["outcome"] == FightSim.OUTCOME_LANDED:
			landed = true
			break
		screen._hud = {}
		screen._set_phase(FishingScreen.Phase.READY)
	assert_true(landed, "a small fish on matched tackle is landed")
	screen._show_result()
	assert_true(screen._ui.card_button.visible, "the card key shows")
	assert_eq(screen._ui.card_button.text, tr("CARD_SAVE"), "and saves where the browser cannot share")
	assert_eq(String(screen.card_info()["species_id"]), species_id, "for the fish just landed")
	screen.free()
