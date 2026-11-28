extends "res://tests/test_base.gd"
## A new player's first minutes (proof sprint, 2026-11-28): one tap to the
## rail, the bridge's sabiki in hand, and a word at the first take.


func _screen() -> FishingScreen:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("", "", "", {"slot": "evening", "month": 11, "wind_dir": "NE", "wind_ms": 3})
	screen.setup("")
	return screen


func test_a_first_trip_starts_at_the_galata_rail_with_the_sabiki() -> void:
	var screen := _screen()
	assert_true(screen.first_trip(), "nothing in the log")
	assert_eq(screen.rig, FishingScreen.FIRST_TRIP_RIG, "the sabiki")
	assert_eq(screen.spot()["id"], "galata_bridge", "at the Galata Bridge")
	assert_true(not screen._session.needs_baiting(screen._ctx), "ready to cast: no baiting before the first cast")
	assert_true(not screen._ui.boat_button.visible, "and no boat key before the first fish")
	screen.free()


func test_the_first_take_says_what_to_do() -> void:
	var screen := _screen()
	screen._on_wait_event({"event": "take", "lure_distance_m": 12.0})
	assert_eq(screen._ui.toast_label.text, tr("FISH_FIRST_TAKE_HINT"), "tap Strike now")
	screen._on_wait_event({"event": "take_missed", "lure_distance_m": 12.0})
	assert_eq(screen._ui.toast_label.text, tr("FISH_FIRST_MISS_HINT"), "and how to catch the next one")
	screen.free()
