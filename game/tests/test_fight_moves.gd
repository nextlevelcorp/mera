extends "res://tests/test_base.gd"
## Species moves in the fight (docs/data_model.md 5.5, added 2026-12-19): a
## fish with a high dive bores for cover when it runs and a held rod turns it;
## a fish with a high head_shake shakes when it stops and a hard rod during
## the shake can throw the hook. Fixtures are illustrative design fills.

const Helper := preload("res://tests/test_catch_model.gd")
const SEEDS := 150

var _h
var _k: Dictionary


func _setup() -> void:
	_h = Helper.new()
	_h._setup()
	_k = _h._k


## The C2 example (a bluefish on light tackle) with the species, the ground
## and the leader changed as asked.
func _ctx(dive: int, shake: int, structure: int, abrasion: int) -> Dictionary:
	var example: Dictionary = {}
	for e: Dictionary in _h._examples():
		if e["name"] == "C2":
			example = e
	var ctx: Dictionary = _h._ctx(example)
	ctx["species"] = (ctx["species"] as Dictionary).duplicate(true)
	ctx["species"]["dive"] = dive
	ctx["species"]["head_shake"] = shake
	ctx["position"] = (ctx["position"] as Dictionary).duplicate(true)
	ctx["position"]["structure"] = structure
	ctx["leader"] = (ctx["leader"] as Dictionary).duplicate(true)
	ctx["leader"]["abrasion_resistance"] = abrasion
	return ctx


## Runs SEEDS fights with a policy; counts events and the moves' outcomes.
func _survey(ctx: Dictionary, policy: Callable) -> Dictionary:
	var out := {"dive": 0, "shake": 0, "jump": 0, "cut_on_dive": 0, "thrown_on_shake": 0, "landed": 0}
	for i in SEEDS:
		var f := FightSim.new(ctx, _k, 0.5, i + 1)
		var s := f.run(policy)
		for e: Dictionary in f.events:
			if out.has(e["event"]):
				out[e["event"]] += 1
		if s["cut_on_dive"]:
			out["cut_on_dive"] += 1
		if s["thrown_on_shake"]:
			out["thrown_on_shake"] += 1
		if s["outcome"] == FightSim.OUTCOME_LANDED:
			out["landed"] += 1
	return out


## Reels, holds the rod up through dives and eases it in shakes and jumps.
func _skilled(state: Dictionary) -> Dictionary:
	var rod := 1.0 if state["diving"] else 0.0
	return {"reel": 0.0 if state["kicking"] else 1.0, "rod": rod, "drag_kg": 1.2}


func _reel_only(state: Dictionary) -> Dictionary:
	return {"reel": 0.0 if state["kicking"] else 1.0, "rod": 0.0, "drag_kg": 1.2}


func _hard_rod(state: Dictionary) -> Dictionary:
	return {"reel": 0.0 if state["kicking"] else 1.0, "rod": 1.0, "drag_kg": 1.2}


func test_dives_and_shakes_follow_the_species() -> void:
	_setup()
	var calm := _survey(_ctx(1, 1, 10, 10), _reel_only)
	assert_eq(calm["dive"], 0, "a species with dive 1 never dives")
	assert_eq(calm["shake"], 0, "a species with head_shake 1 never shakes its head")
	var wild := _survey(_ctx(20, 20, 10, 10), _reel_only)
	assert_true(wild["dive"] > SEEDS, "a species with dive 20 dives on most runs (%d dives)" % wild["dive"])
	assert_true(wild["shake"] > SEEDS, "a species with head_shake 20 shakes on most stops (%d shakes)" % wild["shake"])
	var some := _survey(_ctx(10, 10, 10, 10), _reel_only)
	assert_true(some["dive"] > 0 and some["dive"] < wild["dive"], "a middling diver dives less often (%d against %d)" % [some["dive"], wild["dive"]])
	assert_true(some["shake"] > 0 and some["shake"] < wild["shake"], "a middling shaker shakes less often (%d against %d)" % [some["shake"], wild["shake"]])


func test_a_held_rod_turns_a_dive() -> void:
	_setup()
	var ctx := _ctx(20, 1, 20, 1)
	var left := _survey(ctx, _reel_only)
	var turned := _survey(ctx, _skilled)
	assert_true(left["cut_on_dive"] > 10, "a diver left alone over rough ground chafes the line (%d)" % left["cut_on_dive"])
	assert_eq(turned["cut_on_dive"], 0, "a rod held up through every dive never lets it reach the cover")
	assert_true(turned["landed"] > left["landed"], "turning the dives lands more fish (%d against %d)" % [turned["landed"], left["landed"]])


func test_the_ground_and_the_leader_set_the_chafe() -> void:
	_setup()
	var sand := _survey(_ctx(20, 1, 1, 1), _reel_only)
	assert_eq(sand["cut_on_dive"], 0, "on clean ground (structure 1) a dive never chafes the line")
	var tough := _survey(_ctx(20, 1, 20, 20), _reel_only)
	assert_eq(tough["cut_on_dive"], 0, "an abrasion-proof leader (20) never chafes")
	var rough := _survey(_ctx(20, 1, 20, 1), _reel_only)
	var middling := _survey(_ctx(20, 1, 20, 12), _reel_only)
	assert_true(middling["cut_on_dive"] < rough["cut_on_dive"], "a tougher leader chafes less often (%d against %d)" % [middling["cut_on_dive"], rough["cut_on_dive"]])


func test_a_hard_rod_in_a_head_shake_can_throw_the_hook() -> void:
	_setup()
	var ctx := _ctx(1, 20, 10, 10)
	var hard := _survey(ctx, _hard_rod)
	var eased := _survey(ctx, func(s: Dictionary) -> Dictionary: return {"reel": 0.0 if s["kicking"] else 1.0, "rod": 0.0 if (s["shaking"] or s["jumping"]) else 1.0, "drag_kg": 1.2})
	assert_true(hard["thrown_on_shake"] > 0, "pulling hard through the shakes throws some hooks (%d)" % hard["thrown_on_shake"])
	assert_eq(eased["thrown_on_shake"], 0, "easing the rod in a shake never lets it throw the hook")


func test_moves_are_seeded_and_end_with_the_landing() -> void:
	_setup()
	var ctx := _ctx(16, 16, 15, 8)
	var a := FightSim.new(ctx, _k, 0.5, 11)
	var b := FightSim.new(ctx, _k, 0.5, 11)
	while not a.is_over():
		var sa := a.step(_skilled(a.snapshot()))
		var sb := b.step(_skilled(b.snapshot()))
		assert_eq(sa["diving"], sb["diving"], "the same seed dives at the same tick")
		assert_eq(sa["shaking"], sb["shaking"], "the same seed shakes at the same tick")
		if sa["in_landing"]:
			assert_true(not sa["diving"] and not sa["shaking"], "a fish on the lift neither dives nor shakes")
		if sa["fish_state"] == "run":
			assert_true(not sa["shaking"], "a running fish does not shake its head")
		else:
			assert_true(not sa["diving"], "only a running fish dives")
	assert_eq(a.events.size(), b.events.size(), "the same seed logs the same events")


func test_the_result_names_the_move_that_lost_the_fish() -> void:
	assert_eq(FightSim.outcome_key(FightSim.OUTCOME_LINE_BREAK, {"cut_on_dive": true}), "FIGHT_DIVE_CUT", "a chafe on a dive")
	assert_eq(FightSim.outcome_key(FightSim.OUTCOME_HOOK_PULLED, {"thrown_on_shake": true}), "FIGHT_SHAKE_THROWN", "a hook thrown in a head shake")
	assert_eq(FightSim.outcome_key(FightSim.OUTCOME_HOOK_PULLED, {"thrown_on_jump": true}), "FIGHT_JUMP_THROWN", "a hook thrown on a jump")
	assert_eq(FightSim.outcome_key(FightSim.OUTCOME_LINE_BREAK, {}), "FIGHT_LINE_BREAK", "a plain break")
	assert_eq(FightSim.outcome_key(FightSim.OUTCOME_LANDED, {"cut_on_dive": true}), "FIGHT_LANDED", "a landed fish is landed whatever happened")


func test_why_report_explains_the_moves() -> void:
	_setup()
	var ctx := _ctx(20, 20, 15, 8)
	var resolved := CatchModel.resolve(ctx, _k)
	var dive := WhyReport._outcome_line(resolved, FightSim.OUTCOME_LINE_BREAK, {"cut_on_dive": true, "max_tension_kg": 1.0, "line_strength_kg": 2.0, "drag_kg": 1.0})
	assert_eq(dive["key"], "WHY_OUT_DIVE", "a chafe on a dive is explained as one")
	assert_near(float(dive["args"][0]), 15.0, "it names the ground's roughness")
	assert_near(float(dive["args"][1]), 8.0, "it names the leader's abrasion resistance")
	var shake := WhyReport._outcome_line(resolved, FightSim.OUTCOME_HOOK_PULLED, {"thrown_on_shake": true})
	assert_eq(shake["key"], "WHY_OUT_SHAKE", "a hook thrown in a head shake is explained as one")


func test_the_callout_names_the_move() -> void:
	var calm := {"in_landing": false, "jumping": false, "diving": false, "shaking": false, "loose_m": 0.0, "top_s": 0.0, "flat_s": 0.0}
	assert_eq(FishingScreen.move_hint_key(calm), "", "no move, no callout")
	assert_eq(FishingScreen.move_hint_key({}), "", "no fight, no callout")
	var d := calm.duplicate()
	d["diving"] = true
	assert_eq(FishingScreen.move_hint_key(d), "FIGHT_DIVE_HINT", "a dive asks for the rod up")
	var s := calm.duplicate()
	s["shaking"] = true
	assert_eq(FishingScreen.move_hint_key(s), "FIGHT_SHAKE_HINT", "a head shake asks for the rod eased")
	var j := s.duplicate()
	j["jumping"] = true
	assert_eq(FishingScreen.move_hint_key(j), "FIGHT_JUMP_HINT", "a jump comes first")
	var l := d.duplicate()
	l["in_landing"] = true
	assert_eq(FishingScreen.move_hint_key(l), "", "the landing has its own hints")
