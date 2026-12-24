extends "res://tests/test_base.gd"
## Roadmap R11: quests given by the people of the world.


func _quests() -> Array:
	var area: WorldArea = WorldArea.load_area("galata_bridge", Db.database())["area"]
	var npcs: Array = NpcRoster.load_roster(area)["all"]   # every place's people give quests
	var q := Quests.load_quests(npcs, Db.database(), Db.shop())
	assert_true(q["ok"], "the quests load: %s" % str(q["errors"]))
	return q["quests"]


func _save() -> Dictionary:
	return SaveGame.fresh()


func test_quests_are_valid_labelled_and_translated() -> void:
	var quests := _quests()
	assert_true(quests.size() >= 4, "several quests")
	for q: Dictionary in quests:
		for key: String in ["title_key", "ask_key", "thanks_key"]:
			assert_true(TranslationServer.translate(q[key]) != q[key], "%s: %s is translated" % [q["id"], key])
		if Quests.is_event(q):
			continue   # a deed hands nothing over (test_deed_quests.gd)
		var species := Db.record("species", q["need"]["species"])
		assert_true(Quests.min_length(q, species) >= float((species["regulation"] as Dictionary).get("min_length_cm", 0.0)), "%s never asks for an undersize fish" % q["id"])


func test_every_quest_fish_can_really_be_caught() -> void:
	var law := {}   # each giver's country
	for n: Dictionary in NpcRoster.load_roster(WorldArea.load_area("galata_bridge", Db.database())["area"])["all"]:
		var place: WorldArea = WorldArea.load_area(String(n.get("area", "galata_bridge")), Db.database())["area"]
		law[n["id"]] = String(Db.record("spot", place.spot_id)["jurisdiction"])
	for q: Dictionary in _quests():
		if Quests.is_event(q):
			continue
		var species := {}
		for sp: Dictionary in Regulations.species_at(Db.database(), law[q["giver"]]):
			if sp["id"] == q["need"]["species"]:
				species = sp
		var least := Quests.min_length(q, species)
		var big := 0
		for i in 1000:
			if FightController.draw_length_cm(species, (i + 0.5) / 1000.0) >= least:
				big += 1
		assert_true(big >= 80, "%s: at least one %s in twelve is long enough (%d in 1000 reach %.0f cm)" % [q["id"], species["id"], big, least])


func test_a_giver_offers_quests_one_after_another() -> void:
	var quests := _quests()
	var save := _save()
	var first := Quests.current(quests, "hasan", save)
	assert_eq(first["id"], "hasan_supper", "Hasan starts with supper")
	assert_true(not Quests.is_active(save, first["id"]), "not taken yet")
	Quests.accept(save, first)
	Quests.accept(save, first)
	assert_eq((save["quests"]["active"] as Array).size(), 1, "accepting twice takes it once")
	assert_true(Quests.current(quests, "selma", save).is_empty(), "someone with no quests has none")


func test_handing_over_needs_enough_legal_fish_and_pays() -> void:
	var quests := _quests()
	var save := _save()
	var k := Db.constants()
	var q := Quests.current(quests, "hasan", save)
	var species := Db.record("species", "istavrit")
	Quests.accept(save, q)
	Inventory.add_fish(save, "istavrit", 18.0, 0.06, "2026-11-18")
	Inventory.add_fish(save, "istavrit", 10.0, 0.01, "2026-11-18")   # undersize: does not count
	Inventory.add_fish(save, "lufer", 30.0, 0.3, "2026-11-18")
	Inventory.add_fish(save, "istavrit", 15.0, 0.04, "2026-11-18")
	assert_true(not Quests.can_complete(save, q, species), "two legal fish are not three")
	assert_true(not Quests.complete(save, q, species, k)["ok"], "and cannot be handed over")
	Inventory.add_fish(save, "istavrit", 14.0, 0.03, "2026-11-18")
	assert_true(Quests.can_complete(save, q, species), "three legal fish are enough")
	var money := Economy.money(save)
	var lures := Inventory.count(save, "capari_rig")
	var done := Quests.complete(save, q, species, k)
	assert_true(done["ok"], "handed over")
	assert_eq(Inventory.count(save, "fish:istavrit"), 1, "the three legal fish left the bag, the undersize one stayed")
	assert_eq(Inventory.count(save, "fish:lufer"), 1, "other fish stay")
	assert_eq(Economy.money(save), money + int(q["reward"]["money"]), "the money is paid")
	assert_eq(Inventory.count(save, "capari_rig"), lures + int(q["reward"]["items"]["capari_rig"]), "the lures are given")
	assert_eq(Progress.xp(save, "cast"), int(q["reward"]["xp"]["cast"]), "the experience is given")
	assert_true(Quests.is_done(save, q["id"]) and not Quests.is_active(save, q["id"]), "the quest is done")
	assert_eq(Quests.current(quests, "hasan", save)["id"], "hasan_bluefish", "and Hasan has the next one")


func test_a_quest_minimum_above_the_legal_size_counts() -> void:
	var quests := _quests()
	var save := _save()
	var q: Dictionary = {}
	for x: Dictionary in quests:
		if x["id"] == "hasan_bluefish":
			q = x
	var species := Db.record("species", "lufer")
	Quests.accept(save, q)
	Inventory.add_fish(save, "lufer", 20.0, 0.1, "2026-11-18")
	assert_true(not Quests.can_complete(save, q, species), "a legal but small bluefish is not enough")
	Inventory.add_fish(save, "lufer", 26.0, 0.2, "2026-11-18")
	assert_true(Quests.can_complete(save, q, species), "a 26 cm one is")


func test_nearest_person_in_reach() -> void:
	var people := {"a": Vector2(1, 0), "b": Vector2(0.5, 0), "c": Vector2(5, 0)}
	assert_eq(NpcRoster.nearest(Vector2.ZERO, people, 2.0), "b", "the nearest in reach")
	assert_eq(NpcRoster.nearest(Vector2(10, 10), people, 2.0), "", "nobody far away")


func test_talking_in_the_world_takes_and_completes_a_quest() -> void:
	var world := WorldScreen.new()
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3}
	world.setup()
	world.settle_npcs()
	var st: Dictionary = world._npc_state["hasan"]
	world.walk.teleport((st["pos"] as Vector2) + Vector2(-1.0, 0.0))
	world._process(0.016)
	assert_eq(world.talk_target().get("id", ""), "hasan", "Hasan is in reach")
	assert_true(world._action.visible and world._action.text.contains("Hasan"), "the action button offers to talk")
	world.act()
	assert_true(world._talk.visible and world._talk.quest["id"] == "hasan_supper", "the talk panel shows his quest")
	world._talk._on_act()
	assert_true(Quests.is_active(Profile.save, "hasan_supper"), "accepted")
	world._process(0.016)
	assert_true(world._journal.text.contains(tr("QUEST_HASAN_SUPPER_TITLE")), "the HUD lists it")
	for i in 3:
		Inventory.add_fish(Profile.save, "istavrit", 16.0, 0.05, "2026-11-18")
	world._talk._refresh()
	assert_true(not world._talk._act.disabled, "hand over is possible with the fish")
	world._talk._on_act()
	assert_true(Quests.is_done(Profile.save, "hasan_supper"), "done")
	assert_true(world._toast_s > 0.0, "with a toast")
	world.free()


func test_every_reward_names_its_items() -> void:
	for q: Dictionary in _quests():
		var text := TalkPanel.reward_text(q)
		for id: String in (q["reward"]["items"] as Dictionary):
			var record := Db.record("lure", id)
			if record.is_empty():
				record = Db.record("bait", id)
			assert_true(not record.is_empty() and text.contains(tr(String(record["name_key"]))), "%s names %s: %s" % [q["id"], id, text])


# --------------------------------------- the season and the bait (2026-12-24)

func test_the_bonito_is_away_in_spring() -> void:
	var galata := Db.record("spot", "galata_bridge")
	assert_true(Almanac.away(Db.database(), Db.constants(), galata, 4).has("palamut"), "no bonito in April")
	assert_true(not Almanac.away(Db.database(), Db.constants(), galata, 10).has("palamut"), "in October it runs")
	assert_eq(Almanac.runs(Db.database(), Db.constants(), galata, "palamut"), [[8, 12]] as Array[Array], "August to December")
	assert_eq(Almanac.runs(Db.database(), Db.constants(), galata, "istavrit"), [] as Array[Array], "the horse mackerel is there all year")
	assert_eq(Almanac.runs(Db.database(), Db.constants(), Db.record("spot", "napoli_moli"), "kalamar"), [[8, 5]] as Array[Array], "the squid runs over the new year")


func test_a_quest_for_a_fish_that_is_away_does_not_hold_up_its_giver() -> void:
	var quests := _quests()
	var save := _save()
	var away: Array[String] = ["palamut"]
	assert_eq(Quests.current(quests, "nuri", save)["id"], "nuri_bonito", "in autumn Nuri asks for his bonito")
	assert_eq(Quests.current(quests, "nuri", save, away)["id"], "nuri_dive", "in spring for the next thing")
	Quests.accept(save, Quests.current(quests, "nuri", save))
	assert_eq(Quests.current(quests, "nuri", save, away)["id"], "nuri_dive", "even if the bonito was promised")
	(Quests.state(save)["done"] as Array).append("nuri_dive")
	assert_eq(Quests.current(quests, "nuri", save, away)["id"], "nuri_bonito", "with nothing else to ask, the bonito, to wait for")


func test_a_promised_fish_in_the_bag_can_always_be_handed_over() -> void:
	var quests := _quests()
	var save := _save()
	Quests.accept(save, Quests.current(quests, "nuri", save))
	Inventory.add_fish(save, "palamut", 40.0, 0.8, "2026-12-30")
	var q := Quests.current(quests, "nuri", save, ["palamut"] as Array[String], Db.database()["species"])
	assert_eq(q["id"], "nuri_bonito", "a bonito kept from December is taken in January")


func test_a_quest_tells_when_and_with_what() -> void:
	var galata := Db.record("spot", "galata_bridge")
	for q: Dictionary in _quests():
		if Quests.is_event(q):
			continue
		var hint := QuestFish.of(q["need"]["species"], galata, {"month": 10, "slot": "dawn", "weather": "clear"}, _save())
		if hint["row"].is_empty():
			continue   # not a Galata fish
		assert_true((hint["ways"] as Array).size() >= 1, "%s: something to put on" % q["id"])
		assert_eq((hint["year"] as Array).size(), 12, "%s: its year" % q["id"])
	var april := QuestFish.of("palamut", galata, {"month": 4, "slot": "day", "weather": "clear"}, _save())
	assert_true(String(april["away"]).contains(tr("MONTH_8")) and String(april["away"]).contains(tr("MONTH_12")), "away in April, and says when it comes: %s" % april["away"])
	assert_eq(QuestFish.of("palamut", galata, {"month": 10, "slot": "day", "weather": "clear"}, _save())["away"], "", "nothing to say in October")


func test_a_quest_never_names_a_bait_the_level_keeps_closed_alone() -> void:
	var hint := QuestFish.of("levrek", Db.record("spot", "izmir_kordon"), {"month": 11, "slot": "dawn", "weather": "clear"}, _save())
	assert_true((hint["ways"] as Array).any(func(w: Dictionary) -> bool: return Db.opens_at(SaveGame.fresh(), w["rig"], w["item_id"]) == 0), "one a new angler can use: %s" % str(hint["ways"]))


func test_who_waits_is_marked() -> void:
	var quests := _quests()
	var save := _save()
	assert_eq(Quests.mark(quests, "hasan", save), "offer", "Hasan has something to ask")
	assert_eq(Quests.mark(quests, "selma", save), "", "Selma does not")
	Quests.accept(save, Quests.current(quests, "hasan", save))
	assert_eq(Quests.mark(quests, "hasan", save), "", "once promised he only waits")
	for i in 3:
		Inventory.add_fish(save, "istavrit", 15.0, 0.04, "2026-12-24")
	assert_eq(Quests.mark(quests, "hasan", save, [] as Array[String], Db.database()["species"]), "ready", "three fish in the bag: go and hand them over")
