extends "res://tests/test_base.gd"
## Better rods and reels, and the steel leader (Gear, 2026-12-23).


func _save(items: Array = []) -> Dictionary:
	var s := SaveGame.fresh()
	for id: String in items:
		Inventory.add(s, id)
	return s


func _session(rig: String, save: Dictionary, own := true) -> FishingSession:
	var session := FishingSession.new(Db.database(), Db.constants(), rig, Db.database()["spot"][0]["positions"][0]["id"], {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	session.save = save
	session.own_gear = own
	return session


func test_every_rig_has_three_outfits_each_better_than_the_last() -> void:
	for rig: String in FightSetup.TACKLES:
		for grade in [2, 3]:
			var rod := Gear.part(Db.database(), "rod", rig, grade)
			assert_eq(rod["id"], Gear.rod_id(rig, grade), "%s has a rod of grade %d" % [rig, grade])
			assert_eq(int(Gear.part(Db.database(), "reel", rig, grade)["size"]), int(Gear.part(Db.database(), "reel", rig, 1)["size"]), "its reel is the rig's size")
			var g := Gear.gains(Db.constants(), Db.database(), rig, grade)
			for what: String in g:
				assert_true(float(g[what]) > 0.0, "%s grade %d gives more %s (%.3f)" % [rig, grade, what, g[what]])


func test_the_best_outfit_in_the_bag_is_fished_with() -> void:
	assert_eq(Gear.grade_of(_save(), "spin"), 1, "everybody has the first one")
	var save := _save(["spin_rod_2", "spin_rod_3"])
	assert_eq(Gear.grade_of(save, "spin"), 3, "the best one owned")
	assert_eq(Gear.grade_of(save, "lrf"), 1, "each rig has its own")
	assert_eq(_session("spin", save).context("lufer")["rod"]["id"], "spin_rod_3", "the visit uses it")
	assert_eq(_session("spin", save).context("lufer")["reel"]["id"], "spin_reel_3", "with its reel")
	assert_eq(_session("spin", save, false).context("lufer")["rod"]["id"], "spin_rod", "in a link challenge everybody has the first")


func test_a_steel_leader_goes_on_its_rigs_only_while_the_bag_has_one() -> void:
	var save := _save()
	var bare := _session("spin", save)
	assert_true(not bare.switch_leader(), "none to put on")
	Inventory.add(save, Gear.LEADER, 1)
	assert_true(bare.switch_leader(), "one goes on")
	assert_eq(bare.context("lufer")["leader"]["type"], "wire", "the fish meets steel")
	assert_true(bare.lose_leader(), "a break takes it")
	assert_eq(Inventory.count(save, Gear.LEADER), 0, "out of the bag")
	assert_eq(bare.context("lufer")["leader"]["id"], "spin_leader", "then the rig's own is on again")
	assert_true(not bare.lose_leader(), "which costs nothing")
	Inventory.add(save, Gear.LEADER, 1)
	assert_true(not _session("lrf", save).switch_leader(), "not on the light rig")


func test_steel_stops_teeth_and_puts_off_a_wary_fish() -> void:
	var save := _save([Gear.LEADER])
	var plain := _session("spin", save)
	var own: Dictionary = plain.context("lufer")
	var own_stats := CatchModel.resolve(own, Db.constants())
	plain.switch_leader()
	var steel := CatchModel.resolve(plain.context("lufer"), Db.constants())
	assert_true(float(own_stats["fight"]["cut_rate_per_s"]) > 0.0, "a bluefish cuts the rig's own leader")
	assert_eq(float(steel["fight"]["cut_rate_per_s"]), 0.0, "never the steel one")
	assert_true(float(steel["commit"]["commit"]) < float(own_stats["commit"]["commit"]), "but fewer take by day")


func test_the_result_says_when_steel_puts_a_wary_fish_off() -> void:
	for fish: Array in [["levrek", true], ["lufer", false]]:
		var session := _session("spin", _save([Gear.LEADER]))
		session.switch_leader()
		var ctx := session.context(fish[0])
		var stats := {"max_tension_kg": 1.4, "drag_kg": 1.0, "line_strength_kg": 2.1, "distance_m": 0.0, "cap_applied": false}
		var keys := WhyReport.lines(CatchModel.resolve(ctx, Db.constants()), ctx, "", "", "landed", stats).map(func(l: Dictionary) -> String: return l["key"])
		assert_eq("WHY_WIRE" in keys, fish[1], "%s by day" % fish[0])


func test_the_rig_is_told_when_its_last_steel_leader_is_gone() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "spin", {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	scr.setup("")
	scr._session.own_gear = true
	Inventory.add(scr.save, Gear.LEADER, 1)
	scr.switch_leader()
	assert_eq(scr._ctx["leader"]["id"], Gear.LEADER, "steel is on")
	scr._on_wait_event({"event": "snag_break", "lure_distance_m": 20.0})
	assert_eq(scr._ctx["leader"]["id"], "spin_leader", "the snag took it, and the rig's own is back")
	assert_true(not "(" in scr._ui.leader_key.text, "the key counts no steel ones")
	scr.free()


func test_the_shop_sells_an_outfit_once() -> void:
	var save := _save()
	save["money"] = 5000
	assert_true(Economy.buy(save, Db.shop(), "spin_rod_2"), "the first is sold")
	assert_true(not Economy.buy(save, Db.shop(), "spin_rod_2"), "a second one is not")
	assert_eq(Economy.money(save), 5000 - Economy.lure_price(Db.shop(), "spin_rod_2"), "and costs nothing")
	assert_true(Economy.buy(save, Db.shop(), Gear.LEADER), "leaders are sold")
	assert_true(Economy.buy(save, Db.shop(), Gear.LEADER), "by the piece")


func test_every_outfit_opens_at_a_level_and_has_a_picture() -> void:
	for g: Dictionary in Db.shop()["gear"]:
		var id := String(g["id"])
		assert_true(Db.opens_at(_save(), id.split("_")[0], id) > 1, "%s opens at a level" % id)
		assert_true(TackleArt.FRAME.has(id), "%s has a picture" % id)
	assert_eq((Db.shop()["gear"] as Array).size(), FightSetup.TACKLES.size() * 2, "two for every rig")
