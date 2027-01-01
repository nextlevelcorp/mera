extends "res://tests/test_base.gd"
## Bait shoals: where the cast lands matters.


func _k() -> Dictionary:
	return DataStore.load_constants()


## A field with every bait fish at one point and the hunters fed and far off.
func _calm_field(at: Vector2) -> ShoalField:
	var f := ShoalField.new(_k(), 4)
	for i in f.bait.size():
		f.bait[i] = at
	for i in f.hunters.size():
		f.hunters[i] = Vector2(0.0, 55.0)
		f.hunger[i] = 0.0
	return f


## The mean distance of the bait fish from their nearest neighbour.
func _spacing(f: ShoalField) -> float:
	var sum := 0.0
	for i in f.bait.size():
		var best := INF
		for j in f.bait.size():
			if i != j:
				best = minf(best, f.bait[i].distance_to(f.bait[j]))
		sum += best
	return sum / f.bait.size()


## How far the bait fish are from the middle of them all, on average.
func _spread(f: ShoalField) -> float:
	var middle := Vector2.ZERO
	for p in f.bait:
		middle += p / f.bait.size()
	var sum := 0.0
	for p in f.bait:
		sum += p.distance_to(middle) / f.bait.size()
	return sum


func test_same_seed_same_water() -> void:
	var a := ShoalField.new(_k(), 5, 0.2)
	var b := ShoalField.new(_k(), 5, 0.2)
	for i in 600:
		a.advance(0.1)
		b.advance(1.0 / 30.0)
		b.advance(1.0 / 30.0)
		b.advance(1.0 / 30.0)
	assert_near(a.bait[0].distance_to(b.bait[0]), 0.0, "the same whatever the frame rate", 0.3)
	var c := ShoalField.new(_k(), 5, 0.2)
	for i in 600:
		c.advance(0.1)
	assert_eq(a.bait, c.bait, "deterministic")
	assert_eq(a.hunters, c.hunters, "and so are the hunters")
	assert_true(ShoalField.new(_k(), 6).bait[0] != ShoalField.new(_k(), 5).bait[0], "another seed, other water")


func test_bait_fish_gather_into_shoals_by_themselves() -> void:
	var f := ShoalField.new(_k(), 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i in f.bait.size():   # strewn over the water, no shoal anywhere
		f.bait[i] = Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(16.0, 34.0))
	for i in f.hunters.size():
		f.hunger[i] = -1e6   # nobody hunts
	var strewn := _spacing(f)
	for i in 600:
		f.advance(0.1)
	assert_true(_spacing(f) < strewn * 0.75, "they close up (%.2f m apart, from %.2f)" % [_spacing(f), strewn])
	assert_true(_spacing(f) > 0.1, "but keep off each other")


func test_the_shoal_goes_with_the_current() -> void:
	var still := _calm_field(Vector2(0.0, 25.0))
	var flowing := ShoalField.new(_k(), 4, 0.3)
	flowing.bait = still.bait.duplicate()
	flowing.hunters = still.hunters.duplicate()
	flowing.hunger = still.hunger.duplicate()
	for i in 200:
		still.advance(0.1)
		flowing.advance(0.1)
	var moved := 0.0
	for i in still.bait.size():
		moved += (flowing.bait[i].x - still.bait[i].x) / still.bait.size()
	assert_near(moved, 6.0, "20 s at 0.3 m/s, to the right", 2.5)


func test_hungry_hunters_find_the_shoal_and_the_water_boils() -> void:
	var f := _calm_field(Vector2(0.0, 20.0))
	for i in f.hunters.size():
		f.hunters[i] = Vector2(4.0, 45.0)
		f.hunger[i] = 1.0
	assert_near(f.feeding_at(0.0, 20.0), 0.0, "calm before they come")
	for i in 250:
		f.advance(0.1)
	var hits := f.take_strikes()
	assert_true(hits.size() >= 3, "they reach it and strike (%d times)" % hits.size())
	assert_true(f.take_strikes().is_empty(), "each strike is told once")


func test_one_strike_sets_off_the_others() -> void:
	var f := _calm_field(Vector2(0.0, 20.0))
	for i in f.hunters.size():
		f.hunters[i] = Vector2(0.5 * i, 22.0)
		f.hunger[i] = 0.6
	f.hunger[0] = 1.0
	for i in 100:
		f.advance(0.1)
	var fed := 0
	for h in f.hunger:
		if h < 0.6:
			fed += 1
	assert_true(fed >= 3, "a feeding frenzy from one hungry fish (%d of them ate)" % fed)


func test_fed_hunters_leave_the_shoal_in_peace() -> void:
	var f := ShoalField.new(_k(), 7, 0.15)
	var longest_calm := 0.0
	var calm := 0.0
	var boiling := 0
	for i in 12000:
		f.advance(0.1)
		calm += 0.1
		if not f.take_strikes().is_empty():
			longest_calm = maxf(longest_calm, calm)
			calm = 0.0
		if calm < 5.0:
			boiling += 1
	assert_true(longest_calm > 15.0, "there are pauses (%.0f s)" % longest_calm)
	assert_true(boiling < 12000 * 0.7 and boiling > 12000 * 0.1, "it boils some of the time (%.0f%%)" % (boiling / 120.0))


func test_a_boil_is_worth_more_than_a_quiet_shoal() -> void:
	var f := _calm_field(Vector2(0.0, 20.0))
	var quiet := f.boost_at(0.0, 20.0)
	assert_true(quiet > 1.3, "a quiet shoal already helps (x%.2f)" % quiet)
	assert_near(f.boost_at(200.0, 20.0), 1.0, "nothing far away", 0.01)
	for i in 2:
		f.strike(Vector2(0.0, 20.0))
	var mid := f.boost_at(0.0, 20.0)
	assert_near(mid, 1.0 + float(_k()["SHOAL_FIELD_GAIN"]), "the full gain in the middle of a boil", 0.01)
	assert_true(f.boost_at(5.0, 20.0) < mid, "weaker at the edge")


func test_a_splash_scares_the_shoal_and_it_comes_back() -> void:
	var f := _calm_field(Vector2(0.0, 20.0))
	for i in 50:
		f.advance(0.1)
	var before := _spread(f)
	f.scare(Vector2(0.0, 20.0), 6.0)
	for i in 10:
		f.advance(0.1)
	var after := _spread(f)
	assert_true(after > before * 1.4, "a lure on their heads scatters them (%.2f m, from %.2f)" % [after, before])
	for i in 300:
		f.advance(0.1)
	assert_true(_spread(f) < after, "and they close up again")


## Every place in the game: the fish stay in casting water, and the player
## never waits long for a sign, at any strength of its own current.
func test_the_food_chain_runs_at_every_place() -> void:
	var speeds := {}
	for spot: Dictionary in Db.database()["spot"]:
		var hunts := false
		for sp: Dictionary in Db.database()["species"]:
			for entry: Dictionary in spot["species"]:
				hunts = hunts or (entry["species_id"] == sp["id"] and "small_fish" in sp["diet_tags"])
		assert_true(hunts, "%s has a fish that eats fish" % spot["id"])
		for p: Dictionary in spot["positions"]:
			speeds[FloatDrift.speed_ms(_k(), p)] = true
	assert_true(speeds.size() > 3, "currents differ")
	for speed: float in speeds:
		var f := ShoalField.new(_k(), 9, speed)
		var calm := 0.0
		var inside := true
		for i in 6000:
			f.advance(0.1)
			calm = 0.0 if not f.take_strikes().is_empty() else calm + 0.1
			if calm > 120.0:
				break
			for p: Vector2 in f.bait:
				inside = inside and p.y > 7.0 and p.y < 56.0 and p.x > -3.5 - 0.6 * p.y
		assert_true(inside, "%.2f m/s: in casting water, clear of the edge" % speed)
		assert_true(calm <= 120.0, "%.2f m/s: a boil at least every two minutes" % speed)


func test_a_lure_in_the_shoal_gets_more_interest() -> void:
	var db: Dictionary = DataStore.load_all("res://data")["database"]
	var k := _k()
	var pos_id: String = db["spot"][0]["positions"][0]["id"]
	var ctx := FightSetup.build(db, db["spot"][0]["species"][0]["species_id"], "lrf", pos_id, 0.5, {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3})
	var inside := 0
	var outside := 0
	for seed_value in range(1, 31):
		for near in [true, false]:
			var w := WaitSim.new(ctx, k, db["species"], 20.0, seed_value)
			var f := _calm_field(Vector2(0.0, 20.0) if near else Vector2(300.0, 20.0))
			for i in 6:
				f.strike(Vector2(0.0, 20.0) if near else Vector2(300.0, 20.0))
			w.shoals = f
			for i in 300:
				w.advance(1.0 / 30.0, {"reel": 0.0})
			var n := 0
			for e: Dictionary in w.events:
				if e["event"] in ["nibble", "take"]:
					n += 1
			if near:
				inside += n
			else:
				outside += n
	assert_true(inside > outside * 1.5, "more fish come to a lure in the shoal (%d against %d)" % [inside, outside])


## Only one gull is near enough to see the boil; the rest are out of sight of
## it and come because the others go.
func test_gulls_see_a_boil_and_the_others_follow_them() -> void:
	var f := _calm_field(Vector2(0.0, 20.0))
	var g := GullFlock.new()
	for i in g.gulls.size():
		g.gulls[i]["pos"] = Vector3(10.0, 10.0, 25.0) if i == 0 else Vector3(10.0 + 10.0 * i, 10.0, 30.0)
	var far: Vector3 = g.gulls[3]["pos"]
	assert_true(Vector2(far.x, far.z).distance_to(Vector2(0.0, 20.0)) > GullFlock.SEES_M, "the fourth cannot see it")
	var dives := 0
	for i in 900:
		if i % 60 == 0:
			f.strike(Vector2(0.0, 20.0))
		g.update(1.0 / 30.0, f)
		dives += g.take_dives().size()
	for gull: Dictionary in g.gulls:
		var pos: Vector3 = gull["pos"]
		assert_true(Vector2(pos.x, pos.z).distance_to(Vector2(0.0, 20.0)) < 25.0, "every gull works over the boil")
		assert_true(pos.y >= 0.0, "and stays above the water")
	assert_true(dives > 0, "and they dive")


func test_gulls_do_not_dive_on_quiet_water() -> void:
	var f := _calm_field(Vector2(0.0, 20.0))
	var g := GullFlock.new()
	for i in 900:
		g.update(1.0 / 30.0, f)
	assert_true(g.take_dives().is_empty(), "no boil, no dives")
	for gull: Dictionary in g.gulls:
		assert_true(Vector2(gull["pos"].x, gull["pos"].z).distance_to(Vector2(0.0, 30.0)) < 60.0, "but they stay in view")


func test_neighbours_cast_towards_the_boil_they_see() -> void:
	var stage := Stage3D.make("quay")
	var n := NeighborAnglers.new(5)
	stage.pose(n.people, 1.0)
	var at := Vector2(-6.0, 18.0)
	for i in n.people.size():
		var aim: Vector2 = stage.aim_for(i, at)
		assert_near(stage.lure_water(i, aim.x, aim.y).distance_to(at), 0.0, "the aim is the inverse of where the lure lands", 0.01)
		n.see_boil(i, aim)
		n._recast(n.people[i])
	var near := 0
	for i in n.people.size():
		var p: Dictionary = n.people[i]
		if stage.lure_water(i, float(p["cast_m"]), float(p["side"])).distance_to(at) < 5.0:
			near += 1
		assert_true(float(p["cast_m"]) <= NeighborAnglers.FAR_CAST_M and absf(float(p["side"])) <= NeighborAnglers.SIDE_MAX, "within their reach")
	assert_true(near >= 2, "they cast to it (%d of them)" % near)
	stage.free()


func test_bridge_builds_with_the_neighbours_fishing_over_the_rail() -> void:
	var b := Bridge3D.new()
	var n := NeighborAnglers.new(5)
	b.pose(n.people, 1.0)
	for i in n.people.size():
		var tip := b.tip_water(i)
		assert_true(tip.y > 2.0 and tip.y < 6.0, "rod tip %d is above the rail (%.2f m)" % [i, tip.y])
		assert_true(tip.z > Bridge3D.RAIL_Z, "and out over the water")
		assert_true(tip.x < -2.0 if i < b.people_at.size() else tip.x > 2.0, "to the side of the angler")
		var lure := b.lure_water(i, 10.0, 0.0)
		assert_true(lure.y > Bridge3D.RAIL_Z + 5.0, "its lure is in the water")
	var f := ShoalField.new(_k(), 3)
	for i in 3000:
		f.advance(0.2)
		for p: Vector2 in f.bait:
			assert_true(p.y > Bridge3D.RAIL_Z + 5.0, "a shoal stays in the water")
	b.free()


func test_the_view_turns_between_the_bridge_and_the_water() -> void:
	var size := Vector2(1280, 720)
	WaterView.view_yaw = 0.0
	var ahead := WaterView.project(Vector2(0, 20), 0.0, size)
	assert_near(ahead.x, 640.0, "facing the water, straight out is the centre", 0.01)
	WaterView.view_yaw = WaterView.BRIDGE_YAW
	var along := WaterView.project(Vector2(-20.0 * sin(WaterView.BRIDGE_YAW), 20.0 * cos(WaterView.BRIDGE_YAW)), 0.0, size)
	assert_near(along.x, 640.0, "along the bridge, the centre is to the left of straight out", 0.01)
	assert_near(along.y, ahead.y, "at the same distance", 0.01)
	assert_true(WaterView.project(Vector2(0, 20), 0.0, size).x > 1280.0, "and the casting water is off to the right")
	assert_true(WaterView.view_depth(Vector2(-10, 0)) > 0.0 and WaterView.view_depth(Vector2(10, 0)) < 0.0, "left is ahead, right is behind")
	WaterView.view_yaw = 0.0


func test_every_stage_kind_builds_with_neighbours_over_its_edge() -> void:
	for kind in Stage3D.KINDS:
		var stage := Stage3D.make(kind)
		assert_true(stage != null and stage.kind == kind, "%s: made by kind" % kind)
		var n := NeighborAnglers.new(5)
		stage.pose(n.people, 1.0)
		assert_true(stage.ready_yaw > 0.3 and stage.ready_yaw < 1.3, "%s: a sensible look along the edge" % kind)
		for i in mini(n.people.size(), stage.people_at.size()):   # a boat has no neighbours (R23)
			var tip := stage.tip_water(i)
			assert_true(tip.y > 1.8 and tip.y < 6.0, "%s: rod tip %d is above the deck (%.2f m)" % [kind, i, tip.y])
			assert_true(tip.z > stage.edge_z, "%s: and out over the water" % kind)
			assert_true(tip.x < -2.0, "%s: to the angler's left" % kind)
			var lure := stage.lure_water(i, 12.0, 0.0)
			assert_true(lure.y > stage.edge_z + 6.0, "%s: its lure is in the water" % kind)
		if not stage.people_at.is_empty():
			assert_true(stage.people_at[0] >= Stage3D.NEAREST_M, "%s: the nearest neighbour stands back from the camera (%.1f m)" % [kind, stage.people_at[0]])
			for seed_value in 20:
				var spots := NeighborAnglers.layout(seed_value, stage.people_at.size(), stage.people_at[0], stage.people_at[stage.people_at.size() - 1] + 2.0)
				assert_true(float(spots[0]["x"]) >= Stage3D.NEAREST_M, "%s: and every session's layout keeps them there" % kind)
		stage.set_light(0.0)
		stage.set_light(1.0)
		stage.free()
	assert_true(Stage3D.make("") == null and Stage3D.make("marina") == null, "no stage for nothing or an unknown kind")


func test_positions_name_a_known_stage_and_galata_is_a_bridge() -> void:
	for spot: Dictionary in Db.database()["spot"]:
		for p: Dictionary in spot["positions"]:
			assert_true(not p.has("stage") or String(p["stage"]) in Stage3D.KINDS, "%s: a known stage" % p["id"])
			if spot["id"] == "galata_bridge" and p.get("stage", "") != "boat":
				assert_eq(p.get("stage", ""), "bridge", "%s is on the bridge" % p["id"])


func test_the_fishing_screen_takes_its_stage_from_the_position_and_the_debug_override() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.setup("")
	assert_eq(screen.stage_kind(), "bridge", "the position's stage")
	assert_true(screen._has_stage() and screen._water.stage.kind == "bridge", "the bridge is in the scene")
	assert_near(screen._ready_yaw(), Bridge3D.new().ready_yaw, "and the view looks along it")
	screen.stage_override = "quay"
	screen.apply_stage()
	assert_true(screen._water.stage.kind == "quay", "the debug override swaps in the quay")
	assert_true(screen._ready_yaw() != Bridge3D.new().ready_yaw, "with its own look along the edge")
	screen.stage_override = ""
	screen.apply_stage()
	assert_eq(screen._water.stage.kind, "bridge", "and back to the position's")
	screen.free()


## What the player sees is what counts: the lure drawn in the boil has its gain.
func test_the_lure_counts_where_it_is_drawn() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.setup("")
	screen.cast_with_power(0.8)
	screen._land_lure()
	assert_near(Vector2(screen._wait.lure_x(), screen._wait.lure_z()).distance_to(screen._wait_lure_world()), 0.0, "one place for the eye and the rule", 0.01)
	assert_true(screen._shoals.flow_ms > 0.0, "and the shoals drift with the position's own current")
	screen.free()


func test_the_debug_view_shows_the_fish() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.setup("")
	var menu: Control = load("res://debug/debug_menu.gd").new(screen)
	menu._ready()
	assert_true(not menu._food_view.visible, "off until asked for")
	menu._buttons["food"].pressed.emit()
	assert_true(menu._food_view.visible, "the key shows it")
	menu.free()
	screen.free()


## The sign must last long enough to be seen and cast to, by night as by day.
func test_the_water_goes_on_boiling_after_a_strike() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.setup("")
	screen.conditions["slot"] = "night"
	for i in screen._shoals.hunger.size():
		screen._shoals.hunger[i] = -1e6
	screen._shoals.strike(Vector2(0.0, 20.0))
	var seen := 0
	for i in 40:   # four seconds, looked at every tenth
		screen._step_shoals(0.1)
		screen._water.splash.step(0.1)
		seen += 1 if screen._water.splash.live() > 0 else 0
	assert_true(seen > 28, "splashes show for most of four seconds (%d of 40)" % seen)
	screen.free()


func test_the_gull_hint_waits_for_a_boil() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.save_enabled = false
	screen.setup("")
	screen.conditions["slot"] = "day"
	screen._aim_hint_shown = true
	screen._toast_s = 0.0
	screen._time = 10.0
	assert_true(screen.first_trip(), "a first trip")
	screen._step_shoals(0.01)
	assert_true(not screen._shoal_hint_shown, "nothing to point at yet")
	screen._shoals.strike(Vector2(0.0, 20.0))
	screen._step_shoals(0.01)
	assert_true(screen._shoal_hint_shown, "now there is")
	screen.free()
