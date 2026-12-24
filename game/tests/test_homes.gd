extends "res://tests/test_base.gd"
## The first shore a new angler chooses (Homes, 2026-12-19): the game opens
## to the world, so a newcomer picks Istanbul or Sesimbra instead of always
## starting at the Galata Bridge.


func test_every_home_names_a_real_spot_a_street_and_its_words() -> void:
	var k := Db.constants()
	assert_true(Homes.all(k).size() >= 2, "at least two shores to start from")
	for h: Dictionary in Homes.all(k):
		var spot := MapModel.spot(Db.database(), String(h["spot_id"]))
		assert_true(not spot.is_empty(), "%s: spot %s" % [h["id"], h["spot_id"]])
		assert_true(not BoatDrift.is_boat(spot["positions"][0]), "%s: a visit starts ashore" % h["id"])
		assert_true(FileAccess.file_exists("res://data/areas/%s.json" % h["area_id"]), "%s: street %s" % [h["id"], h["area_id"]])
		assert_true(String(h["look"]) in ["istanbul", "sesimbra"], "%s: a skyline the title draws" % h["id"])
		for spot_id: String in h["events"]:
			assert_true(not MapModel.spot(Db.database(), spot_id).is_empty(), "%s: news from %s" % [h["id"], spot_id])
		var keys: Array = [h["name_key"], h["blurb_key"], h["fish_key"], h["walk_key"]]
		keys.append_array(h["intro"])
		for key: String in keys:
			assert_true(TranslationServer.translate(key) != key, "%s: %s is translated" % [h["id"], key])


func test_the_phone_language_suggests_a_home() -> void:
	var k := Db.constants()
	assert_eq(Homes.suggested(k, "pt"), "sesimbra", "Portuguese")
	assert_eq(Homes.suggested(k, "tr"), "istanbul", "Turkish")
	assert_eq(Homes.suggested(k, "en"), "istanbul", "any other language: the first home")
	assert_eq(Homes.suggested(k, ""), "istanbul", "no language")


func test_a_newcomer_chooses_once_and_an_old_angler_is_never_asked() -> void:
	var k := Db.constants()
	var save := SaveGame.fresh()
	assert_eq(SaveGame.settings_of(save)["home"], "", "no home in a new save")
	assert_true(Homes.needs_choice(save, k), "a newcomer chooses")
	SaveGame.set_setting(save, "home", "sesimbra")
	assert_true(not Homes.needs_choice(save, k), "chosen")
	assert_eq(Homes.chosen(save, k)["spot_id"], "sesimbra_port", "the chosen home")
	var old := SaveGame.fresh()
	old["log"] = {"istavrit": {"count": 3}}
	assert_true(not Homes.needs_choice(old, k), "fish in the log before homes: not asked")
	assert_eq(Homes.chosen(old, k)["id"], "istanbul", "and still at the Galata Bridge")
	var odd := SaveGame.fresh()
	odd["settings"] = {"home": "atlantis"}
	assert_true(Homes.needs_choice(odd, k), "an unknown home asks again")
	odd["settings"] = {"home": 7}
	assert_eq(SaveGame.settings_of(odd)["home"], "", "a home that is not text is dropped")


func test_the_picker_counts_the_shores_that_open_by_travelling() -> void:
	var away := Homes.elsewhere(Db.database(), Db.constants())
	assert_eq(away[0], Db.database()["spot"].size() - Homes.all(Db.constants()).size(), "every other spot")
	assert_eq(away[1], 6, "Turkey, Spain, Italy, Portugal, Greece and France: the Canary Islands have their own chart and are Spain")


func test_todays_water_visits_every_home_shore() -> void:
	var seen := {}
	for day in 60:
		var date := Time.get_date_dict_from_unix_time(1767225600 + day * 86400)   # from 2026-01-01
		var ch := Challenge.daily(Db.database(), Db.constants(), date)
		seen[ch["spot_id"]] = true
		var spot := MapModel.spot(Db.database(), String(ch["spot_id"]))
		var pos: Array = spot["positions"].filter(func(p: Dictionary) -> bool: return p["id"] == ch["position_id"])
		assert_true(pos.size() == 1 and not BoatDrift.is_boat(pos[0]), "%s: %s at %s, ashore" % [ch["daily"], ch["position_id"], ch["spot_id"]])
	for spot_id: String in Db.constants()["DAILY_SPOTS"]:
		assert_true(seen.has(spot_id), "%s had a day in 60" % spot_id)
	for h: Dictionary in Homes.all(Db.constants()):
		assert_true(String(h["spot_id"]) in Db.constants()["DAILY_SPOTS"], "%s's shore is among today's waters" % h["id"])


## A newcomer's first trip by day at a home's first position with the
## sabiki, as test_first_fish_all_year: true when a horse mackerel (found at
## both homes all year) is hooked within five minutes.
func _hooks_within_five_minutes(position_id: String, month: int, seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cond := {"slot": "day", "month": month, "wind_dir": "NE", "wind_ms": 3}
	var t := 6.0
	var cast := 0
	while t < 300.0:
		var ctx := FightSetup.build(Db.database(), "istavrit", "capari", position_id, 0.5, cond)
		var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 18.0, seed_value * 101 + cast)
		cast += 1
		var strike_at := -1.0
		while not w.is_over() and t < 300.0:
			if w.phase == WaitSim.PHASE_TAKE and strike_at < 0.0:
				strike_at = w.time_s + rng.randf_range(0.6, 1.5)
			elif w.phase != WaitSim.PHASE_TAKE:
				strike_at = -1.0
			var strike := strike_at >= 0.0 and w.time_s >= strike_at
			var before := w.time_s
			w.advance(1.0 / 30.0, {"strike": strike})
			t += w.time_s - before
		if w.phase == WaitSim.PHASE_HOOKED:
			return true
		t += 12.0
	return false


func test_a_newcomer_hooks_a_fish_soon_at_every_home() -> void:
	for h: Dictionary in Homes.all(Db.constants()):
		var position_id := String(MapModel.spot(Db.database(), String(h["spot_id"]))["positions"][0]["id"])
		for month: int in [2, 8]:
			var hooked := 0
			for seed_value in 20:
				hooked += 1 if _hooks_within_five_minutes(position_id, month, seed_value) else 0
			assert_true(hooked >= 8, "%s, month %d by day: %d of 20 newcomers hooked a fish within five minutes" % [position_id, month, hooked])


## The title with the parts that need the scene tree cut off: it notes where
## it would go and that it would ask for a home.
class Title extends "res://scenes/main.gd":
	var went: Array[String] = []
	var ask := Callable()

	func _go_to_spot(spot_id: String, _leaving: Control) -> void:
		went.append(spot_id)

	func _pick_angler(then: Callable) -> void:
		then.call("female-c")

	func _pick_home(then: Callable, _title_key := "", _first := "") -> void:
		ask = then

	func _apply_home() -> void:
		pass


func test_a_newcomer_chooses_a_home_before_a_lesson_takes_them_to_a_shore() -> void:
	var kept := Profile.save
	Profile.save = SaveGame.fresh()
	var title := Title.new()
	title._open_lesson(3, Control.new()).spot_chosen.emit("maro")
	assert_eq(title.went, [] as Array[String], "not before a home is chosen")
	assert_true(title.ask.is_valid(), "the homes are shown")
	if title.ask.is_valid():
		title.ask.call("sesimbra")
	assert_eq(title.went, ["maro"] as Array[String], "then to Maro")
	assert_eq(Homes.chosen(Profile.save, Db.constants())["id"], "sesimbra", "with the home chosen")
	title.ask = Callable()
	title._open_lesson(3, Control.new()).spot_chosen.emit("maro")
	assert_true(not title.ask.is_valid() and title.went.size() == 2, "asked once")
	title.free()
	Profile.save = kept
