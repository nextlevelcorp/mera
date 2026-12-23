extends "res://tests/test_base.gd"
## The streets' animals and small finds (2026-12-23): StreetLife, ShoreFinds,
## the paving of each place and how the street screen uses them.

const DAY := {"year": 2026, "month": 12, "day": 23}


func _k() -> Dictionary:
	return Db.constants()


func _areas() -> Array[WorldArea]:
	var out: Array[WorldArea] = []
	for file: String in DirAccess.get_files_at(WorldArea.DIR):
		if file.ends_with(".json"):
			out.append(_area(file.get_basename()))
	return out


func _area(id: String) -> WorldArea:
	var loaded := WorldArea.load_area(id, Db.database())
	assert_true(loaded["ok"], "%s is valid: %s" % [id, str(loaded["errors"])])
	return loaded["area"]


func test_every_place_has_a_paving() -> void:
	for a: WorldArea in _areas():
		assert_true(a.paving in WorldArea.PAVINGS and a.paving != "plain", a.id + " says how it is paved")


func test_ground_at_says_what_lies_on_top() -> void:
	var a := _area("sesimbra_port")
	assert_eq(a.ground_at(Vector2(50, 15)), "plaza", "the square")
	assert_eq(a.ground_at(Vector2(70, 28)), "beach", "sand, though water lies under it")
	assert_eq(a.ground_at(Vector2(50, 45)), "water", "the sea")
	assert_eq(a.ground_at(Vector2(-5, 5)), "", "outside")


func test_every_place_has_finds_by_the_water() -> void:
	for a: WorldArea in _areas():
		var finds := ShoreFinds.today(a, DAY, _k())
		assert_eq(finds.size(), int(_k()["FINDS_PER_DAY"]), a.id + " has the day's finds")
		for f: Dictionary in finds:
			assert_true(ShoreFinds.fits(a, f["pos"]), a.id + ": a find lies on open ground by the water")
			assert_true(f["kind"] in ShoreFinds.KINDS, "a known kind")


func test_finds_follow_the_date() -> void:
	var a := _area("moda")
	assert_eq(ShoreFinds.today(a, DAY, _k()), ShoreFinds.today(a, DAY, _k()), "the same day, the same finds")
	assert_true(ShoreFinds.today(a, DAY, _k()) != ShoreFinds.today(a, {"year": 2026, "month": 12, "day": 24}, _k()), "tomorrow others")


func test_a_find_is_picked_up_once_and_in_reach() -> void:
	var finds: Array[Dictionary] = [{"pos": Vector2(10, 10), "kind": "shell"}, {"pos": Vector2(30, 10), "kind": "float"}]
	assert_eq(ShoreFinds.in_reach(finds, [], Vector2(10.5, 10), 0.9), 0, "close by")
	assert_eq(ShoreFinds.in_reach(finds, [0], Vector2(10.5, 10), 0.9), -1, "not twice")
	assert_eq(ShoreFinds.in_reach(finds, [], Vector2(20, 10), 0.9), -1, "too far")
	assert_eq(ShoreFinds.coins("bottle", _k()), 0, "a bottle holds a note, no coins")
	assert_true(ShoreFinds.coins("float", _k()) > 0, "a float is worth something")


func test_pigeons_go_up_and_settle_elsewhere() -> void:
	var a := _area("moda")
	var life := StreetLife.new(a, _k(), "day", 5)
	assert_eq(life.birds.size(), int(_k()["PIGEONS"]), "a flock by day")
	var at: Vector2 = life.birds[0]["pos"]
	life.step(0.05, at, false)
	assert_true(not life.took_off, "somebody who stands still does not scare them")
	life.step(0.05, at, true)
	assert_true(life.took_off, "somebody who walks in does")
	life.step(0.3, at, true)
	assert_true(float(life.birds[0]["height"]) > 0.0 or float(life.birds[0]["t"]) <= 0.0, "in the air, or about to be")
	for i in 200:
		life.step(0.05, Vector2(2, 14), false)
	for b: Dictionary in life.birds:
		assert_true(not b["air"], "down again")
	assert_true(at.distance_to(life.birds[0]["pos"]) > 3.0, "somewhere else")
	assert_eq(StreetLife.new(a, _k(), "night", 5).birds.size(), 0, "asleep at night")


func test_a_stroked_cat_follows_and_stays_out_of_the_water() -> void:
	var a := _area("moda")
	var life := StreetLife.new(a, _k(), "day", 9)
	var cat: Dictionary = life.cats[0]
	var start: Vector2 = cat["pos"]
	assert_eq(life.cat_near(start + Vector2(0.5, 0), 1.4), 0, "within reach")
	life.stroke(0)
	assert_eq(life.cat_near(start, 1.4), -1, "being stroked already")
	var player := Vector2(clampf(start.x + 8.0, 5.0, 95.0), 17.0)
	for i in 400:
		life.step(0.05, player, false)
		assert_true(not a.player_blocked_at(cat["pos"], 0.1), "on open ground all the way")
	assert_true(player.distance_to(cat["pos"]) < 3.5, "it came along")
	for i in 1000:
		life.step(0.05, player, false)
	assert_near(float(cat["follow_s"]), 0.0, "and has its own plans after a while", 0.001)


func test_life_is_the_same_for_the_same_seed() -> void:
	var a := _area("lagos_pier")
	var one := StreetLife.new(a, _k(), "day", 3)
	var two := StreetLife.new(a, _k(), "day", 3)
	for i in 300:
		one.step(0.05, Vector2(50, 20), true)
		two.step(0.05, Vector2(50, 20), true)
	assert_eq(one.birds, two.birds, "birds")
	assert_eq(one.cats, two.cats, "cats")
	assert_eq(one.leaps, two.leaps, "leaps")


func test_only_sand_keeps_a_print() -> void:
	var a := _area("sesimbra_port")
	var life := StreetLife.new(a, _k(), "day", 1)
	life.foot_down(Vector2(50, 15), Vector2.RIGHT, true)
	assert_eq(life.prints.size(), 0, "stone keeps none")
	life.foot_down(Vector2(70, 28), Vector2.RIGHT, true)
	assert_eq(life.prints.size(), 1, "sand does")
	life.step(StreetLife.PRINT_S + 1.0, Vector2(70, 28), false)
	assert_eq(life.prints.size(), 0, "for a while")


func test_the_street_pays_a_find_once() -> void:
	Profile.open("")
	Profile.save["finds"] = ShoreFinds.none()
	var w := WorldScreen.new()
	w.area_id = "moda"
	w.profile_path = ""
	w.conditions = {"slot": "day", "month": 12, "wind_dir": "NE", "wind_ms": 3.0}
	w.setup()
	w.finds = [{"pos": w.walk.pos, "kind": "float"}] as Array[Dictionary]
	var before := Economy.money(Profile.save)
	w._pick_up()
	w._pick_up()
	assert_eq(Economy.money(Profile.save), before + ShoreFinds.coins("float", _k()), "paid once")
	w.finds = [{"pos": w.walk.pos, "kind": "shell"}, {"pos": w.walk.pos, "kind": "bottle"}] as Array[Dictionary]
	w._pick_up()
	assert_eq(Economy.money(Profile.save), before + ShoreFinds.coins("float", _k()), "a note pays nothing")
	assert_eq(w._taken_here(), [0, 1], "both are gone for today")
	w.life.cats[0]["pos"] = w.walk.pos + Vector2(0.5, 0)
	w.act()
	assert_true(float(w.life.cats[0]["heart_s"]) > 0.0, "the action button strokes a cat in reach")
	w.free()
	Profile.save["finds"] = ShoreFinds.none()
