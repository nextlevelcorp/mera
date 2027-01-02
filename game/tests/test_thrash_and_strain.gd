extends "res://tests/test_base.gd"
## The fish out of the water, the pull in the hands and the pumped rod
## (2027-01-01).

const DT := 1.0 / 60.0


func _bouts(flap: FishFlap, seconds: float, kicking := true, grounded := false) -> Dictionary:
	var out := {"most": 0.0, "lag": 0, "hits": [], "times": [], "hop": 0.0}
	for i in int(seconds / DT):
		flap.step(DT, kicking, grounded)
		out["most"] = maxf(out["most"], absf(flap.bend_at(1.0)))
		out["hop"] = maxf(out["hop"], flap.hop)
		if flap.front * flap.rear < 0.0:
			out["lag"] += 1
		for h: float in flap.take_hits():
			(out["hits"] as Array).append(h)
			(out["times"] as Array).append(i * DT)
	return out


func test_a_kicking_fish_bends_far_and_its_tail_follows_late() -> void:
	var wild := _bouts(FishFlap.new(0.35, 1.0, 3), 4.0)
	assert_true(wild["most"] > 1.2, "the tail comes round by more than 70 degrees (%.2f rad)" % wild["most"])
	assert_true(wild["lag"] > 10, "the tail is at times on the other side: an S, not only a C")
	var calm := _bouts(FishFlap.new(0.35, 0.0, 3), 4.0)
	assert_true(calm["most"] < wild["most"], "a quiet species kicks less")


func test_the_flips_are_not_a_clock() -> void:
	var t: Array = _bouts(FishFlap.new(0.3, 0.6, 5), 4.0)["times"]
	var gaps: Array = []
	for i in t.size() - 1:
		gaps.append(float(t[i + 1]) - float(t[i]))
	assert_true(gaps.size() > 15, "a small fish flips many times (%d)" % gaps.size())
	assert_true(float(gaps.max()) > 1.5 * float(gaps.min()), "the gaps differ (%.2f to %.2f s)" % [gaps.min(), gaps.max()])
	var big := _bouts(FishFlap.new(0.9, 0.6, 5), 4.0)
	assert_true((big["hits"] as Array).size() < gaps.size() * 0.7, "a long fish flips slower")


func test_between_the_bouts_it_hangs_limp() -> void:
	var flap := FishFlap.new(0.35, 0.8, 4)
	_bouts(flap, 1.0)
	_bouts(flap, 1.5, false)
	var still := _bouts(flap, 1.5, false)
	assert_true(still["most"] < 0.3, "limp (%.2f rad)" % still["most"])
	assert_true((still["hits"] as Array).is_empty(), "no flip")


func test_the_body_keeps_its_length_and_the_line_its_mouth() -> void:
	var flap := FishFlap.new(0.4, 1.0, 9)
	for i in 300:
		flap.step(DT, true)
		var pts := flap.spine(Vector3(1, 2, 3), Vector3.DOWN, Vector3.BACK, 0.4)
		var long := 0.0
		for j in pts.size() - 1:
			long += pts[j].distance_to(pts[j + 1])
		if absf(long - 0.4) > 0.001 or pts[0] != Vector3(1, 2, 3):
			assert_true(false, "frame %d: %.3f m long, mouth at %s" % [i, long, pts[0]])
			return
	assert_true(true, "")


func test_on_the_sand_it_hops_and_comes_down_again() -> void:
	var flap := FishFlap.new(0.35, 0.8, 2)
	var out := _bouts(flap, 2.0, true, true)
	assert_true(out["hop"] > 0.015 and out["hop"] < 0.25, "it leaves the sand (%.3f m)" % out["hop"])
	_bouts(flap, 1.0, false, true)
	assert_near(flap.hop, 0.0, "and lies on it again", 0.0001)


func test_the_same_seed_gives_the_same_thrash_at_any_frame_rate() -> void:
	var a := FishFlap.new(0.35, 0.7, 8)
	var b := FishFlap.new(0.35, 0.7, 8)
	for i in 30:
		a.step(1.0 / 30.0, true)
	for i in 60:
		b.step(1.0 / 60.0, true)
	assert_near(a.front, b.front, "front", 0.12)
	assert_near(a.turn, b.turn, "turn", 0.12)


func test_the_pull_throbs_with_the_tail_and_yanks_at_a_run() -> void:
	var beats := {}
	for long: float in [0.2, 0.8]:
		var p := LinePulse.new(long)
		p.step(DT, "rest")
		p.step(DT, "run")
		assert_true(p.load > 1.25, "a run starts with a yank (%.2f)" % p.load)
		var n := 0
		var sum := 0.0
		var low := 9.0
		for i in 600:
			p.step(DT, "run")
			n += 1 if p.beat > 0.0 else 0
			if i >= 60:
				sum += p.load
				low = minf(low, p.load)
		beats[long] = n
		assert_near(sum / 540.0, 1.0, "on average it is the sim's pull", 0.04)
		assert_true(low < 0.9, "it eases between the beats (%.2f)" % low)
	assert_true(int(beats[0.8]) < int(beats[0.2]) * 0.6, "a big fish beats slower (%s)" % str(beats))


# ------------------------------------------------------------- the pumped rod

func _fight(seed_value := 3) -> FightSim:
	var ctx := FightSetup.build(Db.database(), "istavrit", "lrf", "karakoy_east", 0.2, {"slot": "evening", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	return FightSim.new(ctx, Db.constants(), 0.9, seed_value)


func test_the_rod_lifts_one_stroke_and_no_more() -> void:
	var f := _fight()
	for i in 30 * 3:
		f.step({"reel": 0.0, "rod": 1.0, "drag_kg": 99.0})
	assert_near(f.rod_up, 1.0, "the rod is at the top")
	var there := f.distance_m
	for i in 30:
		f.step({"reel": 0.0, "rod": 1.0, "drag_kg": 99.0})
	assert_near(f.distance_m, there, "held up, it brings nothing more")


func test_wound_up_on_the_way_down_the_line_stays_tight() -> void:
	for reel: float in [1.0, 0.0]:
		var f := _fight()
		for i in 60:
			f.step({"reel": 1.0, "rod": 1.0, "drag_kg": 99.0})
		for i in 12:
			f.step({"reel": reel, "rod": 0.0, "drag_kg": 99.0})
		if reel > 0.0:
			assert_near(f.loose_m, 0.0, "the reel takes it up")
		else:
			assert_true(f.loose_m > 0.3 or f.fish_state == FightSim.FishState.RUN, "the reel still, the line hangs loose (%.2f m)" % f.loose_m)


func test_the_screen_asks_for_the_stroke() -> void:
	var hud := {"in_landing": false, "jumping": false, "diving": false, "shaking": false, "loose_m": 0.0, "flat_s": 0.0, "top_s": 0.0, "fish_state": "rest"}
	assert_eq(FishingScreen.move_hint_key(hud), "", "nothing to say")
	assert_eq(FishingScreen.move_hint_key(hud.merged({"top_s": 1.0}, true)), "FIGHT_PUMP_HINT", "held up, it asks the rod down")
	assert_eq(FishingScreen.move_hint_key(hud.merged({"top_s": 1.0, "fish_state": "run"}, true)), "", "not while the fish runs: there the rod turns it")
	assert_eq(FishingScreen.move_hint_key(hud.merged({"loose_m": 0.5}, true)), "FIGHT_LOOSE_HINT", "loose, it asks for the reel")
	assert_eq(FishingScreen.move_hint_key(hud.merged({"flat_s": 0.1, "fish_state": "run"}, true)), "FIGHT_FLAT_HINT", "pulled flat, it asks to let go")


# ------------------------------------------------------------------ a run drags the rod down

## A fish of length_cm that runs without end, the rod already up.
func _run(length_cm: float, drag_kg: float, rod: float, seconds: float, seed_value := 1) -> FightSim:
	var ctx := FightSetup.build(Db.database(), "levrek", "spin", "karakoy_east", 0.5, {"slot": "dawn", "month": 10, "wind_dir": "W", "wind_ms": 3}, {"hook_distance_m": 22.0, "cast_m": 25.0})
	ctx["play"]["fish_length_cm"] = length_cm
	var f := FightSim.new(ctx, Db.constants(), 0.75, seed_value)
	f.rod_up = 1.0
	for i in int(seconds * 30.0):
		f.fish_state = FightSim.FishState.RUN
		f.state_left_s = 9.0
		f.diving = false
		f.energy = f.e0
		f.step({"reel": 0.0, "rod": rod, "drag_kg": drag_kg})
	return f


func test_a_strong_run_drags_the_rod_down_and_takes_the_line() -> void:
	var f := _run(39.0, 2.0, 1.0, 0.8)
	assert_true(f.rod_up < 0.9 and f.rod_up > 0.2, "held, the rod gives way slowly (%.2f)" % f.rod_up)
	assert_near(f.distance_m, 22.0 + (1.0 - f.rod_up) * float(Db.constants()["PUMP_M"]), "the fish has gained that stroke")
	var let_go := _run(39.0, 2.0, 0.0, 0.8)
	assert_near(let_go.rod_up, 0.0, "let go, it is down at once")
	assert_near(let_go.loose_m, 0.0, "the run keeps the line tight")
	assert_near(_run(18.0, 2.0, 1.0, 0.8).rod_up, 1.0, "a small fish cannot")


func test_the_landing_ends_the_tug_of_war() -> void:
	# A big fish, close in, still pulls the rod flat at the energy a landing begins with.
	var f := _run(60.0, 3.0, 0.0, 0.0)
	f.rod_up = 0.0
	f.flat_s = 0.5
	f.hook_hold = 1.0
	f.fish_state = FightSim.FishState.RUN
	f.state_left_s = 9.0
	f.diving = false
	f.energy = 0.149 * f.e0
	f.distance_m = 1.0
	f.step({"reel": 0.0, "rod": 1.0, "drag_kg": 3.0})
	assert_true(f.in_landing, "the landing has begun")
	assert_near(f.flat_s, 0.0, "nothing asks for the Pull to be let go any more")


func test_hauling_on_a_rod_pulled_flat_tears_the_hook_out() -> void:
	var torn := {"held": 0, "let go": 0, "loose drag": 0}
	for s in 40:
		torn["held"] += int(_run(39.0, 2.0, 1.0, 6.0, s + 1).torn_flat)
		torn["let go"] += int(_run(39.0, 2.0, 0.0, 6.0, s + 1).torn_flat)
		torn["loose drag"] += int(_run(39.0, 1.0, 1.0, 6.0, s + 1).torn_flat)
	assert_true(torn["held"] >= 10, "held on, it often tears free (%d of 40)" % torn["held"])
	assert_eq(torn["let go"], 0, "let go, never")
	assert_eq(torn["loose drag"], 0, "nor with a drag that gives line")
	assert_eq(FightSim.outcome_key(FightSim.OUTCOME_HOOK_PULLED, {"torn_flat": true}), "FIGHT_FLAT_TORN", "and the result says why")


func test_the_arms_give_to_a_pull_and_come_back() -> void:
	var rig := AnglerRig.new()
	for i in 90:
		rig.strain(DT, 0.9, Vector2(-0.8, -0.6), 0.0)
	assert_true(rig.give.x < -20.0 and rig.give.y < -15.0, "drawn towards the fish (%s)" % rig.give)
	for i in 180:
		rig.strain(DT, 0.0, Vector2.ZERO, 0.0)
	assert_true(rig.give.length() < 1.0, "and back (%s)" % rig.give)
	assert_true(AnglerRig.tremor(0.02, 1.0).length() > 1.0 and AnglerRig.tremor(0.02, 0.2).length() == 0.0, "they shake near the limit only")


func test_pumping_beats_holding_the_rod_up() -> void:
	var won := {"hold": 0, "pump": 0}
	for way: String in won:
		for s in 40:
			var ctx := FightSetup.build(Db.database(), "sargoz", "float", "kavala_rocks", 0.5, {"slot": "dawn", "month": 10, "wind_dir": "W", "wind_ms": 3}, {"hook_distance_m": 22.0, "cast_m": 25.0})
			var f := FightSim.new(ctx, Db.constants(), 0.75, s + 1)
			while not f.is_over():
				f.step({"reel": 1.0, "rod": 1.0 if way == "hold" or fmod(f.time_s, 1.9) < 1.25 else 0.0, "drag_kg": float(ctx["play"]["drag_kg"])})
			won[way] += 1 if f.outcome == FightSim.OUTCOME_LANDED else 0
	assert_true(int(won["pump"]) >= int(won["hold"]) + 4, "%s of 40 landed" % str(won))
