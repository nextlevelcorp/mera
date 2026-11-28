extends "res://tests/test_base.gd"
## A sabiki fish that is not struck often hooks itself (2026-11-28).


func _left_alone(rig: String, seed_value: int) -> WaitSim:
	var cond := {"slot": "evening", "month": 11, "wind_dir": "NE", "wind_ms": 3}
	var ctx := FightSetup.build(Db.database(), "istavrit", rig, "karakoy_east", 0.5, cond)
	var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 15.0, seed_value)
	w.force_take("istavrit")
	for i in 120:   # 4 s, longer than any window, no strike
		w.advance(1.0 / 30.0, {"reel": 0.0})
		if w.phase != WaitSim.PHASE_TAKE:
			break
	return w


func test_an_unstruck_sabiki_take_often_hooks_itself() -> void:
	var hooked := 0
	for seed_value in 60:
		var w := _left_alone("capari", seed_value)
		if w.phase == WaitSim.PHASE_HOOKED:
			hooked += 1
			assert_true(bool(w.hooked["self_hooked"]), "marked as self-hooked")
	assert_true(hooked >= 15 and hooked <= 45, "about SABIKI_SELF_HOOK x hook of the takes (%d of 60)" % hooked)


func test_a_single_hook_lure_never_hooks_itself() -> void:
	for seed_value in 30:
		assert_true(_left_alone("lrf", seed_value).phase != WaitSim.PHASE_HOOKED, "a jig head needs a strike (seed %d)" % seed_value)
