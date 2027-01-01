extends "res://tests/test_base.gd"
## The other anglers along the bridge rail: they fish at the pace of the
## place, lift fish and recast, and behave the same for the same seed.


func _run(seed_value: int, mean_s: float, seconds: float) -> Dictionary:
	var n := NeighborAnglers.new(seed_value)
	n.set_pace(mean_s)
	var lifts := 0
	var states := {}
	for i in int(seconds * 30.0):
		n.update(1.0 / 30.0)
		lifts += n.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "lift").size()
		for p: Dictionary in n.people:
			states[int(p["state"])] = true
	return {"lifts": lifts, "states": states}


func test_neighbours_catch_fish_over_time() -> void:
	var r := _run(5, 40.0, 600.0)
	assert_true(int(r["lifts"]) >= 8, "four anglers lift fish in ten minutes at a 40 s pace: %d" % r["lifts"])
	for st: int in [NeighborAnglers.S.IDLE, NeighborAnglers.S.NIBBLE, NeighborAnglers.S.FIGHT, NeighborAnglers.S.LIFT, NeighborAnglers.S.RECAST]:
		assert_true(r["states"].has(st), "every phase of a bite shows up (%d)" % st)


func test_a_slower_place_means_fewer_neighbour_catches() -> void:
	var fast := int(_run(3, 30.0, 900.0)["lifts"])
	var slow := int(_run(3, 240.0, 900.0)["lifts"])
	assert_true(fast > slow * 1.4, "the pace follows the bite rate (%d against %d)" % [fast, slow])


func test_same_seed_same_neighbours() -> void:
	assert_eq(int(_run(9, 50.0, 300.0)["lifts"]), int(_run(9, 50.0, 300.0)["lifts"]), "deterministic for a seed")


func test_a_hitch_does_not_skip_the_whole_bite() -> void:
	var n := NeighborAnglers.new(2)
	n.set_pace(15.0)
	var before: Array[float] = []
	for p: Dictionary in n.people:
		before.append(float(p["t"]))
	n.update(30.0)   # a long freeze counts as at most one capped step
	var ticks := 0
	for i in n.people.size():
		var t := float(n.people[i]["t"])
		# Either a step of at most 0.25 s, or a new state that started from 0.
		ticks += 1 if t - before[i] <= 0.25 + 1e-6 or t <= 0.25 + 1e-6 else 0
	assert_eq(ticks, NeighborAnglers.COUNT, "one frame never advances more than 0.25 s")


## The owner, 2026-12-31: "the others should catch fish too, they do not move".
func test_they_catch_even_where_the_player_would_not() -> void:
	for bite_s: float in [425.0, INF]:
		var r := _run(4, bite_s, 180.0)
		assert_true(int(r["lifts"]) >= 4, "someone lifts a fish about every half minute (%s s): %d in 3 min" % [bite_s, r["lifts"]])


## Nobody stands like a doll: in any ten seconds every angler does something.
func test_nobody_stands_still() -> void:
	var n := NeighborAnglers.new(6)
	n.set_pace(INF)
	var idle: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var worst := 0.0
	for i in 9000:
		n.update(1.0 / 30.0)
		for j in n.people.size():
			var p: Dictionary = n.people[j]
			var works: bool = p["lift"] > 0.3 or p["wind"] > 0.3 or not int(p["state"]) in [NeighborAnglers.S.IDLE, NeighborAnglers.S.REST]
			idle[j] = 0.0 if works or int(p["state"]) == NeighborAnglers.S.REST else idle[j] + 1.0 / 30.0
			worst = maxf(worst, idle[j])
	assert_true(worst < 10.0, "the longest anyone fishing stands idle: %.1f s" % worst)


## What they lift lives here, bites now and may be kept.
func test_they_catch_the_fish_of_the_place() -> void:
	var db := Db.database()
	for spot: Dictionary in db["spot"]:
		for month: int in [1, 7, 10]:
			var fish := NeighborAnglers.catches(db, Db.constants(), spot, {"slot": "day", "month": month})
			assert_true(not fish.is_empty(), "%s in month %d has a fish for them" % [spot["id"], month])
			for f: Dictionary in fish:
				assert_true(spot["species"].any(func(e: Dictionary) -> bool: return e["species_id"] == f["id"]), "%s lives at %s" % [f["id"], spot["id"]])
				assert_true(float(f["from_cm"]) <= float(f["to_cm"]), "%s has a length" % f["id"])
	var n := NeighborAnglers.new(5)
	n.local = NeighborAnglers.catches(db, Db.constants(), db["spot"][0], {"slot": "day", "month": 10})
	n.set_pace(20.0)
	var named := 0
	for i in 9000:
		n.update(1.0 / 30.0)
		for e: Dictionary in n.take_events():
			named += 1 if e["type"] == "lift" and e["species"] != "" and float(e["length_m"]) > 0.05 else 0
	assert_true(named > 5, "their fish have a name and a size: %d" % named)


func test_the_lifted_fish_is_seen_and_then_put_away() -> void:
	var stage := Stage3D.make("quay")
	stage.build()
	var n := NeighborAnglers.new(5)
	n.local = [{"id": "istavrit", "from_cm": 14.0, "to_cm": 18.0}]
	n.set_pace(20.0)
	var seen := 0
	for i in 3000:
		n.update(1.0 / 15.0)
		stage.pose(n.people, i / 15.0)
		for j in n.people.size():
			var p: Dictionary = n.people[j]
			var up: bool = stage.fish_water(j) != Vector3.INF
			if int(p["state"]) in [NeighborAnglers.S.IDLE, NeighborAnglers.S.RECAST, NeighborAnglers.S.REST]:
				assert_true(not up, "no fish while fishing")
			if up:
				seen += 1
				if int(p["state"]) == NeighborAnglers.S.FIGHT:
					continue   # it leaps, out where the line is
				var away := stage.fish_water(j).distance_to(stage.tip_water(j))
				assert_true(away < 6.5, "the fish hangs from its own angler's rod: %.1f m off" % away)
	assert_true(seen > 50, "fish are seen: %d" % seen)
	stage.free()


## The owner, 2027-01-01: "always to the same place and from the same place".
func test_they_cast_elsewhere_each_time_and_move_along_the_edge() -> void:
	for seed_value in 6:
		var n := NeighborAnglers.new(seed_value)
		n.set_pace(60.0)
		n.stand(NeighborAnglers.places(seed_value, 6, Vector2(5.0, 14.4), Vector2(5.0, 9.4)), Vector2(5.0, 17.4), Vector2(5.0, 14.4))
		var last: Array[float] = [9.0, 9.0, 9.0, 9.0, 9.0, 9.0]
		var was: Array[int] = [0, 0, 0, 0, 0, 0]
		var casts := 0
		var walks := 0
		for i in 30 * 300:
			n.update(1.0 / 30.0)
			for j in 6:
				var p: Dictionary = n.people[j]
				var st := int(p["state"])
				if st == NeighborAnglers.S.RECAST and was[j] != st:
					casts += 1
					assert_true(absf(float(p["side"]) - last[j]) >= NeighborAnglers.OTHER_WAY - 1e-4, "the next cast goes another way")
					assert_true(float(p["at"]) + float(p["side"]) * float(p["cast_m"]) >= NeighborAnglers.CLEAR_M - 1e-3, "and not across the player's water")
					last[j] = float(p["side"])
				walks += 1 if st == NeighborAnglers.S.WALK and was[j] != st else 0
				was[j] = st
				if j > 0 and n.people[j - 1]["way"] == p["way"]:
					assert_true(float(p["at"]) - float(n.people[j - 1]["at"]) >= NeighborAnglers.MIN_GAP_M - 1e-3, "nobody walks through another")
				assert_true(float(p["at"]) >= 5.0 - 1e-3 and float(p["at"]) <= (17.4 if j < 4 else 14.4) + 1e-3, "they stay on their stretch")
		assert_true(casts >= 12, "many casts in five minutes: %d" % casts)
		assert_true(walks >= 2, "and some walk to another place: %d" % walks)


## The owner, 2027-01-01: "put anglers on the right side too".
func test_anglers_stand_on_the_right_too() -> void:
	for kind: String in ["bridge", "quay", "beach", "rocks"]:
		var stage := Stage3D.make(kind)
		var n := NeighborAnglers.new(3)
		var near: float = stage.people_at[0]
		var spots := NeighborAnglers.places(3, NeighborAnglers.COUNT, Vector2(near, 14.0), Vector2(near, 9.0))
		stage.arrange(spots)
		n.stand(spots, Vector2(near, 14.0), Vector2(near, 9.0))
		for i in 30 * 120:
			n.update(1.0 / 30.0)
			if i % 30 != 0:
				continue
			stage.pose(n.people, i / 30.0)
			for j in range(NeighborAnglers.COUNT - NeighborAnglers.RIGHT, NeighborAnglers.COUNT):
				assert_true(stage._people[j].position.x < -4.0, "%s: to the right, clear of the player" % kind)   # the edge runs to the left
				var line := NeighborAnglers.line_at(n.people[j])
				var lure := stage.lure_water(j, line.x, line.y)
				assert_true(int(n.people[j]["state"]) != NeighborAnglers.S.IDLE or (lure.x > 0.0 and lure.y > stage.edge_z), "%s: fishing the water before them (%s)" % [kind, lure])
				if int(n.people[j]["state"]) == NeighborAnglers.S.WALK and float(n.people[j]["walk"]) > 0.95 and float(n.people[j]["t"]) > 2.0:
					var heads := signf(float(n.people[j]["post"]) - float(n.people[j]["at"]))
					assert_true(float(n.people[j]["face"]) * heads < 0.0, "%s: and faces the way they walk" % kind)
		var aim := stage.aim_for(5, stage.lure_water(5, 10.0, -0.4))
		n.see_boil(5, aim)
		assert_near(float(n.people[5]["boil"].y), 0.4, "a boil further to the right is further from the player", 1e-3)
		stage.free()


## A fight has runs that drag the angler, pumps that win line back, and ends.
func test_a_fight_goes_to_and_fro() -> void:
	var long := {}
	for strong: float in [0.15, 1.0]:
		var total := 0.0
		var lost := 0
		for seed_value in 30:
			var n := NeighborAnglers.new(seed_value)
			n.local = [{"id": "istavrit", "from_cm": 15.0, "to_cm": 15.0}]
			var p: Dictionary = n.people[1]
			n.hook(1)
			p["strong"] = strong
			p["dur"] = lerpf(NeighborAnglers.FIGHT_S.x, NeighborAnglers.FIGHT_S.y, strong)
			var yank := 0.0
			var heave := 0.0
			var t := 0.0
			while int(p["state"]) == NeighborAnglers.S.FIGHT and t < 90.0:
				n.update(1.0 / 30.0)
				t += 1.0 / 30.0
				yank = maxf(yank, float(p["yank"]))
				heave = maxf(heave, float(p["lift"]))
			assert_true(t < 60.0, "it ends (%.0f s)" % t)
			assert_true(yank > 0.8, "the fish drags the angler")
			if int(p["state"]) == NeighborAnglers.S.LIFT:
				assert_true(heave > 0.8, "and the rod heaves it back")
				total += t
			else:
				lost += 1
		assert_true(lost < 20, "most fish come up (%d of 30 lost)" % lost)
		long[strong] = total / (30 - lost)
	assert_true(long[1.0] > long[0.15] * 1.5, "a strong fish fights longer (%.1f against %.1f s)" % [long[1.0], long[0.15]])


## Looking around: a drag turns the head, a tap does not, and a bite turns it back.
func test_the_player_can_look_around() -> void:
	var scr: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	scr.save_enabled = false
	scr.in_steps = true
	scr.setup("")
	var send := func(x: float, y: float, kind: String) -> void:
		var e: InputEvent
		if kind == "drag":
			e = InputEventScreenDrag.new()
		else:
			e = InputEventScreenTouch.new()
			e.pressed = kind == "down"
		e.position = Vector2(x, y)
		scr._gui_input(e)
	scr.phase = FishingScreen.Phase.WAIT
	scr._view_yaw = 0.0
	send.call(700.0, 300.0, "down")
	send.call(705.0, 300.0, "drag")
	send.call(705.0, 300.0, "up")
	assert_true(is_nan(scr._look), "a tap does not turn the view")
	assert_true(scr._tap_jig > 0.0, "it twitches the bait")
	scr._tap_jig = 0.0
	send.call(400.0, 300.0, "down")
	send.call(900.0, 300.0, "drag")
	send.call(900.0, 300.0, "up")
	assert_true(scr._look > 0.4, "a drag to the right looks left (%.2f)" % scr._look)
	assert_eq(scr._tap_jig, 0.0, "and leaves the bait alone")
	scr._on_wait_event({"event": "nibble", "lure_distance_m": 20.0})
	assert_true(is_nan(scr._look), "a bite turns the eyes back to the water")
	scr.phase = FishingScreen.Phase.WAIT
	send.call(900.0, 300.0, "down")
	send.call(100.0, 300.0, "drag")
	send.call(100.0, 300.0, "up")
	assert_near(scr._look, -FishingScreen.LOOK.y, "and as far to the right as to the left", 1e-4)
	scr._look = NAN
	for p: Dictionary in scr._neighbours.people:
		p["state"] = NeighborAnglers.S.IDLE
	scr._neighbours.hook(5)
	scr.look_beside()
	assert_true(scr._look < -0.8, "to the right when the one there has a fish (%.2f)" % scr._look)
	scr._neighbours.people[5]["state"] = NeighborAnglers.S.IDLE
	scr._look = NAN
	scr._neighbours.hook(0)
	scr.look_beside()
	assert_true(scr._look > 0.8, "the key looks at the neighbour with the fish")
	scr.look_beside()
	assert_true(is_nan(scr._look), "and back")
	WaterView.view_yaw = 0.0
	scr.free()
