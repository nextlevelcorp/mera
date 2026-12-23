extends "res://tests/test_base.gd"
## Several lures and baits for each rig (U7): each belongs to a rod, has its
## picture, words and price, and the choice reaches the catch model; what it
## offers, where it runs and the daylight decide what it is good for.


func _pos() -> String:
	return Db.database()["spot"][0]["positions"][0]["id"]


func _cond(slot: String = "day") -> Dictionary:
	return {"slot": slot, "month": 10, "wind_dir": "NE", "wind_ms": 3.0}


func _attraction(species: String, tackle: String, over: Dictionary, slot: String = "day") -> Dictionary:
	var k := Db.constants()
	var c := FightSetup.build(Db.database(), species, tackle, _pos(), 0.5, _cond(slot), over)
	var env := CatchModel.environment(k, c["spot"], c["position"], _cond(slot))
	return CatchModel.attraction(k, c["species"], c["lure"], c["play"], env, 20.0)


func test_every_lure_and_bait_is_complete() -> void:
	var tr_table := TranslationServer.get_translation_object("tr")
	var sold: Array = (Db.shop()["lures"] as Array).map(func(l: Dictionary) -> String: return l["id"])
	for rig: String in ["lrf", "spin", "capari", "egi"]:
		var lures := FightSetup.lures_of(Db.database(), rig)
		assert_true(lures.size() >= 2 and lures.size() <= 4, "%s has a tray of lures (%d)" % [rig, lures.size()])
		assert_true(Db.is_open(SaveGame.fresh(), "lure", lures[0]["id"]), "the first of %s is open to a newcomer" % rig)
	for kind: String in ["lure", "bait"]:
		for r: Dictionary in Db.database()[kind]:
			assert_true(tr_table.get_message(BaitScreen.tip_key(r["id"])) != "", "%s says what it is for" % r["id"])
			assert_true(r["id"] in sold or r.has("from_species"), "%s is sold" % r["id"])
	for id: String in TackleArt.FRAME:
		var t: Texture2D = load(TackleArt.DIR + id + ".webp")
		assert_true(t != null, "%s has its picture" % id)
		var f: Vector2 = TackleArt.FRAME[id]
		assert_near(float(t.get_width()) / t.get_height(), f.x / f.y, "%s keeps its shape" % id, 0.05)


func test_the_chosen_lure_reaches_the_water() -> void:
	var s := FishingSession.new(Db.database(), Db.constants(), "spin", _pos(), _cond())
	assert_eq(s.context("lufer")["lure"]["id"], "spin_minnow", "a rig starts with its first lure")
	s.lures["spin"] = "spin_spoon"
	assert_eq(s.context("lufer")["lure"]["id"], "spin_spoon", "then the chosen one")
	assert_true(s.needs_baiting(s.context("lufer")), "which must be tied on")
	s.bait_hook(s.context("lufer"), 1.0)
	assert_true(not s.needs_baiting(s.context("lufer")), "once")
	s.lures["spin"] = "spin_minnow"
	assert_true(s.needs_baiting(s.context("lufer")), "and changing it is work again")


func test_the_choice_is_the_run_s_and_not_a_challenge_s() -> void:
	var kept := Game.lures.duplicate()
	Game.lures["lrf"] = "lrf_metal"
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "lrf", _cond())
	scr.setup("")
	assert_eq(scr._ctx["lure"]["id"], "lrf_soft", "a visit that keeps nothing starts with the rig's first lure")
	scr.free()
	Game.lures.clear()
	Game.lures.merge(kept)


func test_a_used_up_lure_opens_the_tray_with_the_others() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "lrf", _cond())
	scr.setup("")
	var had := {}
	for id: String in ["lrf_soft", "lrf_worm", "lrf_metal"]:
		had[id] = Inventory.count(scr.save, id)
		if had[id] > 0:
			Inventory.remove(scr.save, id, had[id])
	scr.begin_charge()
	assert_true(scr._bait_screen.stage != "choose", "with nothing left it only says so")
	Inventory.add(scr.save, "lrf_worm", 1)
	scr.begin_charge()
	assert_eq(scr._bait_screen.stage, "choose", "with another in the bag the box opens")
	Inventory.remove(scr.save, "lrf_worm", 1)
	for id: String in had:
		if had[id] > 0:
			Inventory.add(scr.save, id, had[id])
	scr.free()


func test_the_main_food_counts_most() -> void:
	var k := Db.constants()
	var bream := Db.record("species", "sargoz")
	assert_near(CatchModel.diet_fit(k, bream, ["mollusc"]), 1.0, "its main food", 0.001)
	assert_near(CatchModel.diet_fit(k, bream, ["worm"]), float(k["DIET_SECOND"]), "another of its foods", 0.001)
	assert_near(CatchModel.diet_fit(k, bream, ["squid"]), float(k["DIET_MISS"]), "not its food", 0.001)


func test_bright_metal_puts_a_wary_fish_off_by_day_only() -> void:
	var day := _attraction("lufer", "lrf", {"lure_id": "lrf_metal"})
	var night := _attraction("lufer", "lrf", {"lure_id": "lrf_metal"}, "night")
	assert_true(float(day["B"]) < float(night["B"]), "less in daylight (%.2f, %.2f)" % [day["B"], night["B"]])
	assert_eq(_attraction("lufer", "lrf", {"lure_id": "lrf_worm"})["B"], 1.0, "a worm does not flash")


func test_a_popper_calls_hunters_up() -> void:
	var k := Db.constants()
	var popper: Dictionary = Db.record("lure", "spin_popper").duplicate(true)
	var c := FightSetup.build(Db.database(), "lufer", "spin", _pos(), 0.5, _cond("evening"), {"lure_id": "spin_popper"})
	var deep: Dictionary = c["species"].duplicate(true)
	deep["feeding_depth_min_m"] = 6.0
	var env := CatchModel.environment(k, c["spot"], c["position"], _cond("evening"))
	var called := CatchModel.attraction(k, deep, popper, c["play"], env, 20.0)
	popper.erase("call_m")
	var silent := CatchModel.attraction(k, deep, popper, c["play"], env, 20.0)
	assert_true(float(called["attraction"]) > float(silent["attraction"]), "its splash reaches down")


func test_a_soft_bait_comes_off_more_easily() -> void:
	var lost := {}
	var s := FishingSession.new(Db.database(), Db.constants(), "float", _pos(), _cond())
	s.save = SaveGame.fresh()
	for bait: String in ["ragworm", "shrimp", "mussel"]:
		lost[bait] = 0
		Inventory.add(s.save, bait, 600)
		s.float_bait = bait
		for i in 600:
			s.bait_hook(s.context("sargoz"), 0.5)
			if s.bait_mouthed():
				lost[bait] += 1
	assert_true(lost["ragworm"] < lost["shrimp"] and lost["shrimp"] < lost["mussel"], "worm, shrimp, mussel: %s" % str(lost))


func test_the_why_view_names_the_food() -> void:
	var c := FightSetup.build(Db.database(), "sargoz", "float", _pos(), 0.5, _cond(), {"float_bait": "mussel"})
	var attr := _attraction("sargoz", "float", {"float_bait": "mussel"})
	assert_true(float(attr["inputs"]["feeding_from_m"]) >= float(c["species"]["feeding_depth_min_m"]), "the depth it feeds from is told")
	for tag: String in ["small_fish", "crustacean", "worm", "plankton", "squid", "insect", "mollusc"]:
		assert_true(TranslationServer.get_translation_object("tr").get_message(WhyReport.food_key(tag)) != "", "%s has a word" % tag)
	assert_eq(WhyReport._offered(c["species"]["diet_tags"], c["lure"]["imitates"]), "mollusc", "a mussel is shellfish to a bream")
