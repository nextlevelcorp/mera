extends "res://tests/test_base.gd"
## The angler level (2026-12-18): experience derived from the save, a rising
## curve to LEVEL_MAX, rewards paid once per level, titles and unlocks by level.


func _k() -> Dictionary:
	return Db.constants()


func test_the_levels_file_loads_and_its_gifts_are_real_tackle() -> void:
	var ids: Array = []
	for l: Dictionary in Db.shop()["lures"]:
		ids.append(l["id"])
	var loaded := AnglerLevel.load_levels(_k(), ids)
	assert_true(loaded["ok"], "levels.json loads: %s" % str(loaded["errors"]))
	assert_true(not AnglerLevel.load_levels(_k(), [])["ok"], "a gift naming no known item is refused")
	for i in (Db.levels()["titles"] as Array).size():
		assert_true(TranslationServer.get_translation_object("tr").get_message("RANK_%d" % i) != "", "title %d is translated" % i)


func test_a_fresh_save_is_level_1_with_no_experience() -> void:
	var save := SaveGame.fresh()
	assert_eq(AnglerLevel.total(AnglerLevel.parts(save, Db.goals(), _k())), 0, "no experience")
	assert_eq(AnglerLevel.level_of(save, Db.goals(), _k()), 1, "level 1")
	var p := AnglerLevel.progress(_k(), 0)
	assert_eq([int(p["level"]), int(p["have"]), int(p["need"])], [1, 0, AnglerLevel.xp_for(_k(), 2)], "none of the way to level 2")


func test_the_curve_rises_and_stops_at_the_top() -> void:
	var k := _k()
	assert_eq(AnglerLevel.xp_for(k, 1), 0, "level 1 starts at 0")
	var last_step := 0
	for n in range(2, int(k["LEVEL_MAX"]) + 1):
		var step := AnglerLevel.xp_for(k, n) - AnglerLevel.xp_for(k, n - 1)
		assert_true(step >= last_step, "each level takes at least as long as the one before (%d)" % n)
		last_step = step
		assert_eq(AnglerLevel.level(k, AnglerLevel.xp_for(k, n)), n, "the threshold of %d is level %d" % [n, n])
		assert_eq(AnglerLevel.level(k, AnglerLevel.xp_for(k, n) - 1), n - 1, "one short is the level below")
	var top := AnglerLevel.progress(k, AnglerLevel.xp_for(k, int(k["LEVEL_MAX"])) * 3)
	assert_eq(int(top["level"]), int(k["LEVEL_MAX"]), "capped at LEVEL_MAX")
	assert_near(float(top["share"]), 1.0, "and the bar is full", 0.001)


func test_the_first_fish_raises_the_level_and_names_what_it_brought() -> void:
	var save := SaveGame.fresh()
	var before := AnglerLevel.parts(save, Db.goals(), _k())
	SaveGame.record_catch(save, "istavrit", 15.0, 0.03, "2026-12-18")
	save["stats"]["fish_landed"] = 1
	save["angler_xp"] = {"cast": 5, "strike": 8, "knots": 2}
	var after := AnglerLevel.parts(save, Db.goals(), _k())
	var g := AnglerLevel.gained(before, after)
	assert_eq(int(g["fish"]), int(_k()["LEVEL_XP_FISH"]), "a fish landed")
	assert_eq(int(g["species"]), int(_k()["LEVEL_XP_SPECIES"]), "a new species")
	assert_eq(int(g["records"]), 30, "15 cm of record at 2 per cm")
	assert_eq(int(g["skills"]), 15, "the skills' experience")
	assert_true(int(g["badges"]) >= 2 * int(_k()["LEVEL_XP_BADGE"]), "first fish and first horse mackerel badges")
	assert_true(not g.has("quests"), "nothing for quests")
	assert_true(AnglerLevel.level(_k(), AnglerLevel.total(after)) >= 3, "the first fish lifts a newcomer to level 3 or more (%d XP)" % AnglerLevel.total(after))
	assert_true(WorldScreen.xp_text(g).begins_with("+%d XP" % AnglerLevel.total(g)), "the summary leads with the total: %s" % WorldScreen.xp_text(g))


func test_rewards_add_up_over_a_span_and_name_the_gifts() -> void:
	var levels := Db.levels()
	var one := AnglerLevel.rewards(levels, 1, 2)
	assert_eq(int(one["money"]), int(levels["money_base"]) + 2 * int(levels["money_per_level"]), "level 2's money")
	assert_eq(int((one["items"] as Dictionary).get("shrimp", 0)), 10, "and its gift")
	var span := AnglerLevel.rewards(levels, 1, 4)
	assert_eq(int(span["money"]), int(AnglerLevel.rewards(levels, 1, 2)["money"]) + int(AnglerLevel.rewards(levels, 2, 3)["money"]) + int(AnglerLevel.rewards(levels, 3, 4)["money"]), "a jump of three levels pays all three")
	assert_true(AnglerLevel.rewards(levels, 5, 5)["items"].is_empty() and int(AnglerLevel.rewards(levels, 5, 5)["money"]) == 0, "no level, no reward")


func test_a_trip_that_raises_the_level_pays_once() -> void:
	Profile.open("")
	var save := Profile.save
	var money0 := Economy.money(save)
	var from := Profile.level()
	var parts := Profile.level_parts()
	SaveGame.record_catch(save, "istavrit", 15.0, 0.03, "2026-12-18")
	var result := Game.empty_result()
	result["casts"] = 3
	result["catches"] = [{"species_id": "istavrit", "length_cm": 15.0, "weight_kg": 0.03}]
	var up := Profile.apply(result, from, parts)
	assert_true(int(up["to"]) > from, "the trip raised the level (%d to %d)" % [from, int(up["to"])])
	assert_eq(Economy.money(save), money0 + int(up["money"]), "its money was paid")
	assert_true(int((up["xp"] as Dictionary).get("fish", 0)) > 0, "and the trip's experience is listed")
	var again := Profile.pay_levels(int(up["to"]))
	assert_eq([int(again["money"]), int(again["to"])], [0, int(up["to"])], "paying again from the new level pays nothing")
	Profile.open("")


func test_titles_follow_the_level() -> void:
	var levels := Db.levels()
	var titles: Array = levels["titles"]
	assert_eq(AnglerLevel.title(levels, 1), 0, "a newcomer")
	assert_eq(AnglerLevel.title(levels, int(titles[1])), 1, "the second title at its level")
	assert_eq(AnglerLevel.title(levels, int(titles[1]) - 1), 0, "not one level before")
	assert_eq(AnglerLevel.title(levels, int(_k()["LEVEL_MAX"])), titles.size() - 1, "the last title at the top")


func test_every_unlock_is_reachable_and_in_order() -> void:
	var last := 1
	for u: Dictionary in Db.unlocks():
		assert_true(int(u["level"]) >= 2 and int(u["level"]) <= int(_k()["LEVEL_MAX"]), "%s opens within the levels" % u["id"])
		assert_true(int(u["level"]) >= last, "the unlocks are listed in level order")
		last = int(u["level"])
