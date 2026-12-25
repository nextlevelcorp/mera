extends "res://tests/test_base.gd"
## A phone's page is closed at the water, not after walking home (2026-12-25):
## the file on the phone always holds the trip as if it had ended just then,
## and a trip that does end is still counted once.

const FILE := "user://test_closed_tab.json"
const COD := {"species_id": "colas", "length_cm": 42.0, "weight_kg": 0.9, "kept": true, "position_id": "arlet_ponton", "slot": "dawn", "dives": 0}


func _fresh() -> void:
	DirAccess.remove_absolute(FILE)
	Profile.open(FILE)
	Profile.flush()


func _trip(fish: int) -> Dictionary:
	var trip := Game.empty_result()
	trip["casts"] = 3
	for i in fish:
		trip["catches"].append(COD.merged({"at_s": Game.now_utc()}))
	return trip


func _done() -> void:
	DirAccess.remove_absolute(FILE)
	Profile.open("")


func test_the_file_holds_the_trip_so_far() -> void:
	_fresh()
	Profile.flush_trip(_trip(2), Profile.level(), Profile.level_parts())
	assert_eq(Inventory.fish_count(Profile.save), 0, "the bag in the game waits for the trip's end")
	Profile.open(FILE)
	assert_eq(Inventory.fish_count(Profile.save), 2, "the page was closed: both fish are in the bag")
	assert_eq((Profile.save["day_catch"] as Array).size(), 2, "and count for the day's limit")
	assert_eq([int(Profile.save["stats"]["casts"]), int(Profile.save["stats"]["fish_landed"])], [3, 2], "with the counters")
	assert_eq(int(Streak.of(Profile.save)["total"]), 1, "and the day fished")
	_done()


func test_a_trip_written_on_the_way_is_counted_once() -> void:
	_fresh()
	var from := Profile.level()
	var parts := Profile.level_parts()
	Profile.flush_trip(_trip(1), from, parts)
	Profile.flush_trip(_trip(2), from, parts)
	var up := Profile.apply(_trip(3), from, parts)
	var money := Economy.money(Profile.save)
	var revision := int(Profile.save["revision"])
	Profile.open(FILE)
	assert_eq(Inventory.fish_count(Profile.save), 3, "three fish, not six")
	assert_eq([int(Profile.save["stats"]["casts"]), Economy.money(Profile.save)], [3, money], "one trip's casts and one level's pay")
	assert_true(int(up["to"]) > from and money > 0, "the trip did raise the level")
	assert_eq(revision, 4, "each write raises the revision, the last one too")
	_done()


func test_a_save_in_memory_only_writes_nothing() -> void:
	Profile.open("")
	Profile.flush_trip(_trip(1), 1, Profile.level_parts())
	assert_eq([Inventory.fish_count(Profile.save), int(Profile.save["revision"])], [0, 0], "nothing happens")


func test_a_fish_landed_on_the_screen_is_safe_at_once() -> void:
	_fresh()
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("anses_arlet", "arlet_ponton", "lrf", {"slot": "day", "month": 6, "wind_dir": "E", "wind_ms": 2.0})
	screen.setup(FILE)
	screen._set_phase(FishingScreen.Phase.READY)
	screen.cast_with_power(0.8)
	assert_eq(int(Streak.of(SaveFile.load_save(FILE)["save"])["total"]), 1, "the first cast makes it a day fished")
	screen._land_lure()
	screen._start_fight({"species_id": "colas", "u": 0.98, "timing_quality": 0.9, "hook": 0.9, "distance_m": 12.0})
	screen.debug_land()
	screen._step_fight(1.0 / 30.0)
	assert_eq(_bag_on_file(), 1, "over the rail and already in the file")
	screen._show_result()
	screen.release_landed()
	assert_eq(_bag_on_file(), 0, "let go again: the file follows")
	screen.free()
	_done()


func _bag_on_file() -> int:
	return Inventory.fish_count(SaveFile.load_save(FILE)["save"])


func test_a_page_that_lost_its_picture_says_so() -> void:
	assert_true(not LostPicture.came_back(), "never off the web")
	assert_true((LostPicture.JS % LostPicture.AGAIN_MS).contains("< 60000"), "the restart is not repeated within a minute")
	for lang: String in ["en", "tr", "es", "pt"]:
		assert_true(String(TranslationServer.get_translation_object(lang).get_message("PICTURE_LOST")).length() > 20, "the title's words in " + lang)


func test_the_page_keeps_only_what_the_game_writes() -> void:
	# The browser goes through every entry under user:// on each write; the
	# engine's shader folders stay empty on the web and made a save take longer.
	assert_eq(ProjectSettings.get_setting("rendering/shader_compiler/shader_cache/enabled.web"), false, "no shader folders on the web")
	DirAccess.make_dir_recursive_absolute("user://test_cache/One/abc")
	DirAccess.make_dir_recursive_absolute("user://test_cache/Two")
	FileAccess.open("user://test_cache/One/abc/x.bin", FileAccess.WRITE).store_8(1)
	SaveFile.drop_folder("user://test_cache")
	assert_true(not DirAccess.dir_exists_absolute("user://test_cache"), "an older version's folders go")
	SaveFile.drop_folder("user://test_cache")   # none there: nothing happens
