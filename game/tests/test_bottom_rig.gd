extends "res://tests/test_base.gd"
## The bottom rig (2026-12-17): a natural bait lying on the bottom under a
## pear lead, the commonest way to fish from Istanbul's shores.


func _cond() -> Dictionary:
	return {"slot": "dawn", "month": 10, "wind_dir": "NE", "wind_ms": 3}


## The Karaköy end of the Galata Bridge: 8 m at the wall, 22 m at 40 m out.
func _pos() -> String:
	return "karakoy_east"


func _ctx(rig: String, species: String = "istavrit", overrides: Dictionary = {}) -> Dictionary:
	return FightSetup.build(Db.database(), species, rig, _pos(), 0.5, _cond(), overrides)


func test_the_bait_lies_on_the_bottom_where_it_was_cast() -> void:
	var ctx := _ctx("bottom", "istavrit", {"cast_m": 40.0})
	assert_true(Presentation.is_bottom(ctx["lure"]) and Presentation.is_bait(ctx["lure"]), "a bait on the bottom")
	assert_true(not Presentation.is_float(ctx["lure"]), "not under a float")
	assert_near(float(ctx["lure"]["weight_g"]), 50.0, "the pear lead's weight", 0.01)
	assert_near(float(ctx["play"]["lure_depth_m"]), 22.0 * FightSetup.BOTTOM_ON_BED, "as deep as the water there", 0.01)
	var w := WaitSim.new(ctx, Db.constants(), [], 40.0, 3)
	for i in 300:
		w.advance(0.1, {})
	assert_near(w.lure_distance_m, 40.0, "it stays where it fell", 0.001)
	assert_near(w.depth_m, 22.0 * FightSetup.BOTTOM_ON_BED, "on the bed", 0.01)


func test_dragged_in_it_follows_the_bed() -> void:
	var w := WaitSim.new(_ctx("bottom"), Db.constants(), [], 40.0, 3)
	for i in 100:
		w.advance(0.1, {"reel": 1.0})
	assert_true(w.lure_distance_m < 35.0, "reeling drags it in (%.1f m)" % w.lure_distance_m)
	assert_near(w.depth_m, w.water_depth() * FightSetup.BOTTOM_ON_BED, "still on the bottom", 0.01)


func test_it_casts_further_than_a_float_rig() -> void:
	var k := Db.constants()
	var cond := _cond()
	var pos: Dictionary = {}
	for p: Dictionary in FightSetup.spot_of(Db.database(), _pos())["positions"]:
		if p["id"] == _pos():
			pos = p
	var bottom := _ctx("bottom")
	var float_ctx := _ctx("float")
	var a := CatchModel.cast(k, bottom["rod"], bottom["lure"], bottom["angler"], pos, cond, 1.0)
	var b := CatchModel.cast(k, float_ctx["rod"], float_ctx["lure"], float_ctx["angler"], pos, cond, 1.0)
	assert_true(not a["lure_out_of_range"], "the lead suits the bottom rod")
	assert_true(float(a["cast_max_m"]) > float(b["cast_max_m"]) * 1.3, "a lead flies further than a float (%.0f against %.0f m)" % [a["cast_max_m"], b["cast_max_m"]])


func test_a_deep_feeder_finds_a_bait_on_the_bottom_better_than_one_under_a_float() -> void:
	var k := Db.constants()
	var bottom := _ctx("bottom", "mercan", {"cast_m": 40.0})
	var float_ctx := _ctx("float", "mercan", {"cast_m": 40.0})
	var env := CatchModel.environment(k, bottom["spot"], bottom["position"], bottom["conditions"])
	var on_bed := CatchModel.attraction(k, bottom["species"], bottom["lure"], bottom["play"], env, 22.0)
	var hung := CatchModel.attraction(k, float_ctx["species"], float_ctx["lure"], float_ctx["play"], env, 22.0)
	assert_true(float(on_bed["G"]) > float(hung["G"]), "a common pandora feeds deep: the bottom bait is in reach (%.2f against %.2f)" % [on_bed["G"], hung["G"]])


func test_lying_still_it_does_not_snag_but_dragged_it_can() -> void:
	var k := Db.constants().duplicate()
	k["SNAG_RATE_PER_S"] = 5.0
	k["WEED_RATE_PER_S"] = 0.0
	var still := WaitSim.new(_ctx("bottom"), k, [], 30.0, 3)
	for i in 100:
		still.advance(0.1, {})
	assert_eq(still.phase, WaitSim.PHASE_FISHING, "a lead lying still holds no snag")
	var dragged := WaitSim.new(_ctx("bottom"), k, [], 30.0, 3)
	for i in 100:
		dragged.advance(0.1, {"reel": 1.0})
		if dragged.phase == WaitSim.PHASE_TAKE:
			break
	assert_eq(dragged.phase, WaitSim.PHASE_TAKE, "dragged over the bottom it catches")


func test_the_session_baits_it_and_a_snag_takes_the_bait_not_a_lure() -> void:
	var s := FishingSession.new(Db.database(), Db.constants(), "bottom", _pos(), _cond())
	s.save = SaveGame.fresh()
	Inventory.add(s.save, "shrimp", 3)
	var ctx := s.context("istavrit")
	assert_true(s.needs_baiting(ctx), "the hook must be baited first")
	assert_true(s.bait_hook(ctx, 0.8), "a shrimp goes on")
	assert_eq(Inventory.count(s.save, "shrimp"), 2, "from the bag")
	assert_eq(s.stock(ctx), 3, "two in the bag and one on the hook")
	s.lose_to_snag(ctx)
	assert_true(s.needs_baiting(s.context("istavrit")), "the bait went with the snag")
	assert_eq(Baiting.kind_of(ctx["lure"]), "shrimp", "baited like a shrimp under a float")


func test_it_opens_with_the_first_rank_and_has_its_names() -> void:
	var u := Mastery.unlock_for(Db.unlocks(), "rig", "bottom")
	assert_eq(int(u.get("rank", -1)), 1, "the bottom rig opens at the first rank")
	for key: String in ["TACKLE_ROD_BOTTOM", "TACKLE_REEL_BOTTOM", "TACKLE_LINE_BOTTOM", "TACKLE_LEADER_BOTTOM", "TACKLE_BOTTOM_RIG", "BAIT_ON_BOTTOM", "BAIT_ON_FLOAT"]:
		assert_true(TranslationServer.get_translation_object("tr").get_message(key) != "", "%s is translated" % key)
	assert_eq(TerminalTackle.look_of(_ctx("bottom")["lure"], "shrimp", true), "bottom_shrimp", "a shrimp on the bottom rig")
	assert_eq(TerminalTackle.look_of(_ctx("bottom")["lure"], "live_istavrit", true), "bottom_live", "a live bait on it")
