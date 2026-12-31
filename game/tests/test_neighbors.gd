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
		lifts += n.take_events().size()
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
	var idle: Array[float] = [0.0, 0.0, 0.0, 0.0]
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
			named += 1 if e["species"] != "" and float(e["length_m"]) > 0.05 else 0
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
				var away := stage.fish_water(j).distance_to(stage.tip_water(j))
				assert_true(away < 6.0, "the fish hangs from its own angler's rod: %.1f m off" % away)
	assert_true(seen > 50, "fish are seen: %d" % seen)
	stage.free()
