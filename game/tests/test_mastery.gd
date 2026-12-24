extends "res://tests/test_base.gd"
## Roadmap R22 part 1: goals, badges and the next goal (owner decision D8).


func _k() -> Dictionary:
	return Db.constants()


func test_the_goals_load_and_stay_inside_the_sourced_lengths() -> void:
	var loaded := Mastery.load_goals(Db.database())
	assert_true(loaded["ok"], "the goals load: %s" % str(loaded["errors"]))
	assert_true((loaded["goals"] as Array).size() >= 10, "there are enough goals for a progression")
	var bad := {"design_fill": true, "goals": [{"id": "x", "title_key": "T", "kind": "record_length", "species": "istavrit", "target": 60}]}
	assert_true(not Mastery.validate(bad, Db.database())["ok"], "a record target above the species' range is refused")
	var unsourced := {"goals": []}
	assert_true(not Mastery.validate(unsourced, Db.database())["ok"], "the file must say it is a design fill")
	for g: Dictionary in Db.goals():
		assert_true(TranslationServer.get_translation_object("en").get_message(g["title_key"]) != "", "%s has a title" % g["id"])


func test_a_new_angler_has_no_badges_and_a_first_goal() -> void:
	var save := SaveGame.fresh()
	assert_eq(Mastery.badges(Db.goals(), save, _k()).size(), 0, "no badges at the start")
	assert_eq(Mastery.next_goal(Db.goals(), save, _k())["id"], "first_fish", "the first goal is the first fish")
	assert_eq(AnglerLevel.level_of(save, Db.goals(), _k()), 1, "a newcomer is level 1")


func test_badges_come_from_what_the_save_already_keeps() -> void:
	var save := SaveGame.fresh()
	SaveGame.record_catch(save, "istavrit", 17.5, 0.05, "2026-11-20")
	save["stats"]["fish_landed"] = 1
	var got := Mastery.badges(Db.goals(), save, _k())
	assert_true(got.has("first_fish") and got.has("first_istavrit") and got.has("istavrit_17"), "first fish, first horse mackerel and the 17 cm record: %s" % str(got))
	assert_true(not got.has("first_lufer"), "no bluefish yet")
	var before := got.duplicate()
	SaveGame.record_catch(save, "lufer", 20.0, 0.1, "2026-11-20")
	save["stats"]["fish_landed"] = 2
	var earned := Mastery.earned(before, Mastery.badges(Db.goals(), save, _k()))
	assert_eq(earned, ["first_lufer"], "the new badge is announced once")
	save["quests"] = {"active": [], "done": ["a"]}
	save["angler_xp"] = {"cast": Progress.xp_for_level(_k(), 2)}
	got = Mastery.badges(Db.goals(), save, _k())
	assert_true(got.has("first_quest") and got.has("cast_2"), "quests and skills count too")


func test_the_next_goal_is_the_nearest_to_done() -> void:
	var save := SaveGame.fresh()
	save["stats"]["fish_landed"] = 9
	SaveGame.record_catch(save, "istavrit", 12.0, 0.02, "2026-11-20")
	var g := Mastery.next_goal(Db.goals(), save, _k())
	var p := Mastery.progress(g, save, _k())
	assert_eq(g["id"], "ten_fish", "nine of ten fish is the nearest goal")
	assert_eq([p["value"], p["target"]], [9.0, 10.0], "with its progress")
	assert_true(WorldScreen.next_goal_text(save).contains("9/10"), "the world shows it: %s" % WorldScreen.next_goal_text(save))


func test_the_bag_lists_the_level_and_every_badge() -> void:
	var save := SaveGame.fresh()
	var l := BagPanel.lines(save)
	assert_eq((l["badges"] as Array).size(), Db.goals().size(), "one line per goal")
	assert_true(String(l["rank"]).contains(tr("RANK_0")) and String(l["rank"]).contains("1"), "and the level, its title and the count: %s" % l["rank"])


func test_a_span_of_levels_names_what_it_opens() -> void:
	var opened := Mastery.opened_between(Db.unlocks(), 1, 3)
	assert_eq(opened.size(), 2, "levels 2 and 3 open the spinning and float rods")
	for u: Dictionary in opened:
		assert_true(int(u["level"]) in [2, 3], "%s opens at level 2 or 3" % u["id"])
	assert_true(Mastery.opened_between(Db.unlocks(), 3, 3).is_empty(), "an empty span opens nothing")


# ------------------------------------------- every shore has goals (2026-12-24)

func test_every_shore_has_a_goal_for_its_own_fish() -> void:
	for spot: Dictionary in Db.database()["spot"]:
		var own := Db.goals().filter(func(g: Dictionary) -> bool: return g["kind"] == "spot_species" and g["spot"] == spot["id"])
		assert_eq(own.size(), 1, "%s has its goal" % spot["id"])
		if own.is_empty():
			continue
		assert_true(int(own[0]["target"]) <= (spot["species"] as Array).size(), "%s: no more fish than live there" % spot["id"])
		var save := SaveGame.fresh()
		SaveGame.record_catch(save, spot["species"][0]["species_id"], 20.0, 0.1, "2026-12-24")
		assert_eq(int(Mastery.progress(own[0], save, _k())["value"]), 1, "%s counts a fish it has" % spot["id"])
	var bad := {"design_fill": true, "goals": [{"id": "x", "title_key": "T", "kind": "spot_species", "spot": "kavala_port", "target": 99}]}
	assert_true(not Mastery.validate(bad, Db.database())["ok"], "a shore goal above the fish it has is refused")


func test_there_is_a_goal_left_after_a_long_season() -> void:
	var save := SaveGame.fresh()
	save["stats"]["fish_landed"] = 120
	save["quests"] = {"active": [], "done": ["a", "b", "c", "d", "e"]}
	save["angler_xp"] = {"cast": 500, "strike": 500, "knots": 500}
	save["days"]["total"] = 12
	for id: String in ["istavrit", "lufer", "palamut", "izmarit", "kalamar", "cipura"]:
		SaveGame.record_catch(save, id, float(Db.record("species", id)["length_max_cm"]), 0.3, "2026-12-24")
	assert_true(Db.goals().size() - Mastery.badges(Db.goals(), save, _k()).size() >= 20, "twenty more to go for: %d of %d reached" % [Mastery.badges(Db.goals(), save, _k()).size(), Db.goals().size()])


func test_days_lessons_and_big_fish_count_towards_goals() -> void:
	var save := SaveGame.fresh()
	save["days"]["total"] = 4
	Legends.land(save, Db.legends()[1], 3.0, "2026-12-24")
	(Quests.state(save)["done"] as Array).append(YearLessons.id_of(3))
	var goal := func(kind: String) -> float: return float(Mastery.progress({"kind": kind, "target": 5}, save, _k())["value"])
	assert_eq(goal.call("days_fished"), 4.0, "the days fished")
	assert_eq(goal.call("lessons_done"), 1.0, "the months learnt at sea")
	assert_eq(goal.call("legends_landed"), 1.0, "the big fish landed")


func test_the_next_goal_can_be_reached_where_the_angler_stands() -> void:
	var save := SaveGame.fresh()
	save["stats"]["fish_landed"] = 1
	SaveGame.record_catch(save, "lufer", 34.0, 0.4, "2026-12-24")
	SaveGame.record_catch(save, "palamut", 49.0, 1.4, "2026-12-24")
	var spot := Db.record("spot", "thessaloniki_paralia")
	var fish := (spot["species"] as Array).map(func(e: Dictionary) -> String: return e["species_id"])
	for i in Db.goals().size():
		var g := Mastery.next_goal(Db.goals(), save, _k(), spot)
		if g.is_empty() or g["kind"] in ["record_length", "species_count"] and not fish.has(g["species"]):
			assert_true(false, "asks for %s at Thessaloniki" % str(g.get("id")))
			break
		assert_true(g["kind"] != "spot_species" or g["spot"] == spot["id"], "asks for its own shore, not %s" % str(g.get("spot")))
		if g["kind"] in ["species_count", "record_length"]:
			SaveGame.record_catch(save, g["species"], float(g["target"]) if g["kind"] == "record_length" else 15.0, 0.3, "2026-12-24")
		elif g["kind"] == "fish_landed":
			save["stats"]["fish_landed"] = int(g["target"])
		else:
			break


func test_the_next_goal_does_not_ask_for_a_fish_that_is_away() -> void:
	var save := SaveGame.fresh()
	SaveGame.record_catch(save, "palamut", 49.0, 1.4, "2026-12-24")
	save["stats"]["fish_landed"] = 1
	var spot := Db.record("spot", "galata_bridge")
	assert_eq(Mastery.next_goal(Db.goals(), save, _k(), spot)["id"], "palamut_50", "49 of 50 cm is the nearest")
	assert_true(Mastery.next_goal(Db.goals(), save, _k(), spot, ["palamut"] as Array[String])["id"] != "palamut_50", "but not in spring, when the bonito is away")


func test_a_badge_reads_with_the_name_of_its_shore() -> void:
	for g: Dictionary in Db.goals():
		var words := BadgeTile.title(g)
		assert_true(words != "" and not words.contains("GOAL_") and not words.contains("%"), "%s: %s" % [g["id"], words])
		if g["kind"] == "spot_species":
			assert_true(words.contains(tr(Db.record("spot", g["spot"])["name_key"])), "names its shore: %s" % words)
