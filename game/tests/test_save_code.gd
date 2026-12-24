extends "res://tests/test_base.gd"
## The save as a code the player can keep or carry to another phone (owner,
## 2026-12-24): it comes back whole, a damaged one is refused, and nothing is
## replaced before the player has seen what the code holds.

const FILE := "user://test_save_code.json"


func _played() -> Dictionary:
	var s := SaveGame.fresh()
	for i in 40:
		SaveGame.record_catch(s, "istavrit", 12.0 + i * 0.1, 0.03, "2026-12-20")
		Inventory.add_fish(s, "istavrit", 12.0 + i * 0.1, 0.03, "2026-12-20")
	SaveGame.record_catch(s, "lufer", 31.0, 0.4, "2026-12-21")
	s["money"] = 340
	s["stats"]["fish_landed"] = 41
	s["days"] = {"last": "2026-12-21", "streak": 2, "best": 5, "total": 9}
	return s


func test_a_save_comes_back_whole_from_its_code() -> void:
	var s := _played()
	var code := SaveCode.encode(s)
	assert_true(code.begins_with("MERA1."), "it says what it is")
	assert_true(RegEx.create_from_string("^[A-Za-z0-9._-]+$").search(code) != null, "only signs a chat leaves alone")
	assert_true(code.length() < JSON.stringify(s).length() / 3, "packed: %d signs" % code.length())
	var back := SaveCode.decode(code)
	assert_eq(back["status"], SaveCode.WHOLE, "read")
	assert_eq(JSON.stringify(back["save"]), JSON.stringify(JSON.parse_string(JSON.stringify(s))), "the same save")
	assert_eq(SaveCode.decode("Mera yedek\n" + code.insert(30, "\n ").insert(90, " ") + "\n")["status"], SaveCode.WHOLE, "also with a chat's words and line breaks around it")


func test_a_damaged_or_foreign_code_is_refused() -> void:
	var code := SaveCode.encode(_played())
	var middle := code.length() / 2
	var other := "A" if code[middle] != "A" else "B"
	for bad: String in ["", "hello", "MERA1.", "MERA1.abc.12345678", code.left(-20), code.substr(0, middle) + other + code.substr(middle + 1), "MERA1." + "A".repeat(3000000)]:
		var r := SaveCode.decode(bad)
		assert_eq(r["status"], SaveCode.DAMAGED, "refused: %s..." % bad.left(16))
		assert_true((r["save"] as Dictionary).is_empty(), "and gives no save")
	var later := _played()
	later["version"] = SaveGame.VERSION + 1
	assert_eq(SaveCode.decode(SaveCode.encode(later))["status"], SaveCode.NEWER, "a later game's code asks for an update")
	var broken := _played()
	broken["log"] = "none"
	assert_eq(SaveCode.decode(SaveCode.encode(broken))["status"], SaveCode.DAMAGED, "a save that is none")


func test_an_older_games_code_is_brought_up_to_date() -> void:
	var r := SaveCode.decode(SaveCode.encode({"version": 1, "log": {}, "last_rig": "lrf", "last_position": "karakoy_east"}))
	assert_eq(r["status"], SaveCode.WHOLE, "read")
	assert_eq(int(r["save"]["version"]), SaveGame.VERSION, "and migrated")


func test_the_player_sees_what_a_save_holds() -> void:
	var h := SaveCode.holds(_played(), Db.goals(), Db.constants())
	assert_eq(h["fish"], 41, "fish landed")
	assert_eq(h["species"], 2, "kinds")
	assert_eq(h["last_day"], "2026-12-21", "the last day fished")
	assert_eq(h["level"], AnglerLevel.level_of(_played(), Db.goals(), Db.constants()), "the level")


func test_a_replaced_save_can_be_taken_back() -> void:
	for f: String in [FILE, FILE + Profile.BEFORE]:
		DirAccess.remove_absolute(f)
	Profile.open(FILE)
	Profile.save["money"] = 11
	Profile.flush()
	assert_true(Profile.before().is_empty(), "nothing was replaced yet")
	Profile.replace(_played())
	assert_eq(int(SaveFile.load_save(FILE)["save"]["money"]), 340, "the code's save is on the phone")
	assert_eq(int(Profile.save["money"]), 340, "and in the game")
	assert_eq(int(Profile.before()["money"]), 11, "the old one is kept beside it")
	Profile.replace(Profile.before())
	assert_eq(int(Profile.save["money"]), 11, "and comes back")
	assert_eq(int(Profile.before()["money"]), 340, "the two have changed places")
	for f: String in [FILE, FILE + Profile.BEFORE]:
		DirAccess.remove_absolute(f)
	Profile.open("")


func test_nothing_is_replaced_before_the_player_says_so() -> void:
	Profile.open("")
	Profile.save["money"] = 11
	var sheet := BackupSheet.new()
	var done := [0]
	sheet.replaced.connect(func() -> void: done[0] += 1)
	sheet.offer("nonsense")
	assert_true(not sheet.question.visible, "a bad code asks nothing")
	assert_eq(sheet.answer.text, sheet.tr("BACKUP_DAMAGED"), "and says so")
	sheet.offer(SaveCode.encode(_played()))
	assert_true(sheet.question.visible, "a good one asks first")
	assert_eq(int(Profile.save["money"]), 11, "and nothing changed yet")
	sheet.keep.pressed.emit()
	assert_true(not sheet.question.visible, "keep mine: back to the keys")
	assert_eq(int(Profile.save["money"]), 11, "still mine")
	sheet.offer(SaveCode.encode(_played()))
	sheet.take.pressed.emit()
	assert_eq(int(Profile.save["money"]), 340, "now it is the code's")
	assert_eq(done[0], 1, "and the title is told")
	sheet.free()
	Profile.open("")


func test_the_sheet_fits_the_screen_in_every_language() -> void:
	Profile.open("")
	for locale: String in SaveGame.LANGUAGES:
		TranslationServer.set_locale(locale)
		var sheet := BackupSheet.new()
		sheet.offer(SaveCode.encode(_played()))
		for asked: bool in [true, false]:
			sheet.show_question(asked)
			var least := sheet.get_combined_minimum_size()
			assert_true(least.x <= 1240.0 and least.y <= 700.0, "%s, asked %s: %s" % [locale, asked, least])
		sheet.free()
	TranslationServer.set_locale("en")
