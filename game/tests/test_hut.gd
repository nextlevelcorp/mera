extends "res://tests/test_base.gd"
## The angler's hut (owner, 2026-12-23): what may go in the tank, the records
## and the finds the save keeps, how the tank's fish live, the screen and the
## door in the two home streets.

const DATE := "2026-12-23"


func _save_with(fish: Array) -> Dictionary:
	var save := SaveGame.fresh()
	for f: Array in fish:
		Inventory.add_fish(save, f[0], f[1], 0.1, DATE)
	return save


func _bag(save: Dictionary) -> Array:
	return Economy.bag_fish(save, Db.shop(), Db.database()["species"])


func test_the_tank_grows_with_the_level() -> void:
	var k := Db.constants()
	assert_eq(Hut.room(1, k), 4, "a beginner's tank")
	assert_eq(Hut.room(5, k), 5, "one more at level five")
	assert_eq(Hut.room(50, k), int(k["TANK_MAX"]), "never more than the glass holds")


func test_a_fish_moves_from_the_bag_to_the_tank_and_to_the_sea() -> void:
	var k := Db.constants()
	var save := _save_with([["istavrit", 16.0], ["levrek", 38.0]])
	var row: Dictionary = _bag(save).filter(func(r: Dictionary) -> bool: return r["species_id"] == "levrek")[0]
	assert_true(Hut.put_in(save, row, 1, k), "a legal sea bass goes in")
	assert_eq(Hut.tank(save).size(), 1, "one fish in the tank")
	assert_eq(String(Hut.tank(save)[0]["species_id"]), "levrek", "that fish")
	assert_eq(String(Hut.tank(save)[0]["date"]), DATE, "with the day it was caught")
	assert_eq(Inventory.fish_count(save), 1, "and it left the bag")
	Hut.let_go(save, 0)
	assert_true(Hut.tank(save).is_empty(), "let go, it is gone from the tank")
	assert_eq(Inventory.fish_count(save), 1, "and does not come back to the bag")


func test_what_stays_out_of_the_tank() -> void:
	var k := Db.constants()
	var save := _save_with([["istavrit", 9.0], ["lufer", 60.0], ["istavrit", 16.0]])
	var why := {}
	for row: Dictionary in _bag(save):
		why["%s %d" % [row["species_id"], int(row["length_cm"])]] = Hut.refusal(save, row, 1, k)
	assert_eq(why["istavrit 9"], "small", "an undersized fish belongs in the sea")
	assert_eq(why["lufer 60"], "big", "a long one does not suit the tank")
	assert_eq(why["istavrit 16"], "", "a legal small one may go in")
	for i in 4:
		Hut.tank(save).append({"species_id": "istavrit", "length_cm": 15.0, "date": DATE})
	var small: Dictionary = _bag(save).filter(func(r: Dictionary) -> bool: return r["length_cm"] == 16.0)[0]
	assert_eq(Hut.refusal(save, small, 1, k), "full", "no room for a fifth")
	assert_true(not Hut.put_in(save, small, 1, k), "so it is not moved")
	assert_eq(Inventory.fish_count(save), 3, "and nothing leaves the bag")


func test_records_are_ordered_by_how_near_the_species_largest() -> void:
	var save := SaveGame.fresh()
	SaveGame.record_catch(save, "lufer", 40.0, 0.8, DATE)
	SaveGame.record_catch(save, "istavrit", 38.0, 0.5, DATE)
	SaveGame.record_catch(save, "lufer", 30.0, 0.4, DATE)
	var rows := Hut.records(save, Db.database()["species"], 8, Db.constants())
	assert_eq(rows.size(), 2, "one frame a species")
	assert_eq(String(rows[0]["species_id"]), "istavrit", "the scad nearly as long as scad grow hangs first")
	assert_near(float(rows[1]["length_cm"]), 40.0, "the best bluefish, not the last", 0.01)
	assert_eq(Hut.records(save, Db.database()["species"], 1, Db.constants()).size(), 1, "no more than there are frames")


func test_an_older_save_gets_an_empty_tank_and_no_finds() -> void:
	var old := SaveGame.fresh()
	old["version"] = 5
	old.erase("hut")
	old.erase("finds")
	SaveGame.record_catch(old, "lufer", 40.0, 0.8, DATE)
	var read := SaveGame.from_data(old)
	assert_eq(read["status"], SaveGame.STATUS_MIGRATED, "kept, not reset")
	var now: Dictionary = read["save"]
	assert_eq(int(now["version"]), SaveGame.VERSION, "brought up to date")
	assert_true(Hut.tank(now).is_empty(), "with an empty tank")
	assert_eq(ShoreFinds.count(now, "coin"), 0, "and no finds counted")
	assert_true((now["log"] as Dictionary).has("lufer"), "and its log untouched")


func test_a_find_stays_taken_for_the_day_and_is_counted_for_ever() -> void:
	var save := SaveGame.fresh()
	ShoreFinds.take(save, "moda", DATE, 2, "coin")
	assert_eq(ShoreFinds.taken(save, "moda", DATE), [2] as Array[int], "taken today")
	assert_true(ShoreFinds.taken(save, "galata_bridge", DATE).is_empty(), "not in another street")
	var read: Dictionary = JSON.parse_string(JSON.stringify(save))
	assert_eq(ShoreFinds.taken(read, "moda", DATE), [2] as Array[int], "still after the game was closed")
	assert_true(ShoreFinds.taken(save, "moda", "2026-12-24").is_empty(), "new ones lie there tomorrow")
	ShoreFinds.take(save, "moda", "2026-12-24", 0, "coin")
	assert_eq(ShoreFinds.count(save, "coin"), 2, "the jar keeps both")


func test_every_species_has_a_place_in_the_tank() -> void:
	for sp: Dictionary in Db.database()["species"]:
		var look: Dictionary = FishModel.looks()["species"].get(sp["id"], {})
		assert_true(look.has("tank") and float(look["tank"][0]) >= 0.0 and float(look["tank"][0]) <= 1.0, "%s swims at a level" % sp["id"])


func test_the_tanks_fish_stay_in_the_water_and_eat() -> void:
	var shoal := TankShoal.new()
	shoal.set_fish([{"species_id": "istavrit", "length_cm": 16.0}, {"species_id": "istavrit", "length_cm": 17.0},
		{"species_id": "levrek", "length_cm": 45.0}, {"species_id": "iskorpit", "length_cm": 24.0}], false)
	var half := TankShoal.SIZE * 0.5
	var inside := true
	var moved := 0.0
	var before: Vector3 = shoal.fish[0]["pos"]
	for i in 1800:
		shoal.step(1.0 / 30.0)
		for f: Dictionary in shoal.fish:
			var p: Vector3 = f["pos"]
			inside = inside and absf(p.x) < half.x and absf(p.z) < half.z and p.y > 0.0 and p.y < TankShoal.SIZE.y
		moved += before.distance_to(shoal.fish[0]["pos"])
		before = shoal.fish[0]["pos"]
	assert_true(inside, "a minute in the tank, never through the glass")
	assert_true(moved > 1.0, "and the scad swims (%.1f m)" % moved)
	shoal.feed(0.0, 6)
	var most := shoal.food.size()
	for i in 900:
		shoal.step(1.0 / 30.0)
	assert_eq(most, 6, "six pellets fall")
	assert_true(shoal.food.is_empty(), "and none is left half a minute later")


func test_the_screen_shows_the_save_and_lets_a_fish_go() -> void:
	var kept := Profile.save
	Profile.save = _save_with([["istavrit", 16.0]])
	Hut.tank(Profile.save).append({"species_id": "levrek", "length_cm": 38.0, "date": DATE})
	SaveGame.record_catch(Profile.save, "lufer", 40.0, 0.8, DATE)
	var screen := HutScreen.new()
	assert_eq(screen.room.tank.shoal.fish.size(), 1, "the tank's fish swims")
	assert_eq(HutScreen.legends(Profile.save).size(), Db.legends().size(), "a board for every named fish")
	assert_true(String(HutScreen.records(Profile.save)[0]["words"]).contains("40.0"), "the record's length on its card")
	var rows := HutScreen.bag_rows(Profile.save, Db.database()["species"], 1)
	assert_eq(rows.size(), 1, "the bag's fish is offered")
	screen.put_in(rows[0]["row"])
	assert_eq(screen.room.tank.shoal.fish.size(), 2, "put in, it swims too")
	screen.picked = 0
	screen.let_go()
	assert_eq(String(Hut.tank(Profile.save)[0]["species_id"]), "istavrit", "the picked one went back to the sea")
	screen.turn_to("wall")
	assert_true(not screen._tank_keys.visible, "no feeding at the wall")
	screen.free()
	Profile.save = kept


func test_both_home_streets_have_the_hut_and_no_other() -> void:
	var doors: Array[String] = []
	for file in DirAccess.get_files_at(WorldArea.DIR):
		if file.get_extension() == "json":
			var area: WorldArea = WorldArea.load_area(file.get_basename(), Db.database())["area"]
			if area.hut != Vector2.INF:
				doors.append(file.get_basename())
				var walls := area.rects.filter(func(r: Dictionary) -> bool: return r["look"] == "hut")
				assert_eq(walls.size(), 1, "%s: one hut" % area.id)
				assert_true((walls[0]["rect"] as Rect2).grow(1.5).has_point(area.hut), "%s: its door before it" % area.id)
	doors.sort()
	var homes: Array = Homes.all(Db.constants()).map(func(h: Dictionary) -> String: return String(h["area_id"]))
	homes.sort()
	assert_eq(doors, homes, "a hut on every home shore")


func test_only_the_home_shores_hut_opens() -> void:
	var kept := Profile.save
	for area_id: String in ["galata_bridge", "sesimbra_port"]:
		var world := WorldScreen.new()
		world.area_id = area_id
		world.profile_path = ""
		world.conditions = {"slot": "day", "month": 12, "wind_dir": "NE", "wind_ms": 3.0}
		world.setup()
		SaveGame.set_setting(Profile.save, "home", "sesimbra")
		var opened := [0]
		world.hut_requested.connect(func() -> void: opened[0] += 1)
		world.walk.teleport(world.area.hut)
		assert_true(world.walk.at_hut(), "%s: at the door" % area_id)
		if world.is_home():
			world.act()
		assert_eq(opened[0], 1 if area_id == "sesimbra_port" else 0, "%s: opens only at home" % area_id)
		world.free()
	Profile.save = kept


func test_every_named_fish_has_its_board_on_the_wall() -> void:
	var room := HutRoom.new()
	assert_eq(room._legends.size(), Db.legends().size(), "a board for each named big fish")
	var at: Array[Vector3] = []
	for f in room._legends:
		at.append((f.get_parent() as Node3D).position)
	for i in at.size():
		assert_true(absf(at[i].z) + HutRoom.BOARD.x * 0.5 < HutRoom.SIZE.z * 0.5, "board %d is on the wall" % i)
		for j in i:
			assert_true(absf(at[i].z - at[j].z) >= HutRoom.BOARD.x + 0.03 or absf(at[i].y - at[j].y) >= HutRoom.BOARD.y + 0.03, "boards %d and %d are apart" % [j, i])
	room.free()


## The hut froze the picture while it was made (owner, 2026-12-25): it is made
## a step a frame behind the loading view, like the fishing view.
func test_the_hut_is_made_in_steps() -> void:
	Profile.open("")
	var whole := HutScreen.new()
	var made := HutScreen.new(true)
	assert_eq(made.get_child_count(), 0, "nothing before the first step")
	var steps := made.build_steps()
	assert_true(steps.size() >= 12, "many small ones: %d" % steps.size())
	var in_view := func(c: Node) -> bool: return c is GeometryInstance3D and (c as Node3D).visible
	for step: Callable in steps:
		step.call()
		if made.room.get_parent() != null:
			assert_eq(made.room.get_children().filter(in_view).size(), 0, "nothing is drawn at once when the room comes in")
	assert_eq(made.get_child_count(), whole.get_child_count(), "the same screen")
	assert_eq(made.room.get_child_count(), whole.room.get_child_count(), "and the same room")
	var show := made.unveil_steps()
	assert_true(show.size() >= 8 and show.size() <= 30, "drawn a few things a frame: %d" % show.size())
	var hidden := made.room.get_children().filter(func(c: Node) -> bool: return c is GeometryInstance3D and not (c as Node3D).visible).size()
	assert_true(hidden > 10, "hidden first: %d" % hidden)
	for step: Callable in show:
		step.call()
	for c: Node in made.room.get_children():
		assert_true(not c is Node3D or (c as Node3D).visible, "%s is back" % c.name)
	whole.free()
	made.free()


func test_the_loading_view_speaks_of_the_hut() -> void:
	Profile.open("")
	var v := PassageView.new()
	var now := {"slot": "evening", "month": 10}
	v.show_place(Db.record("spot", "galata_bridge"), "", now)
	var fishing := v._wait.text
	v.show_hut(Profile.save, 1)
	assert_eq(v._place.text, v.tr("MAIN_HUT"), "where you are going")
	assert_eq(v._tip.text, v.tr("HUT_EMPTY"), "an empty tank tells what it is for")
	assert_true(v._wait.text != fishing and v._wait.text != "PASSAGE_WAIT_HUT", "its own words: %s" % v._wait.text)
	Hut.tank(Profile.save).append({"species_id": "istavrit", "length_cm": 18.0, "weight_kg": 0.05, "date": "2026-12-25"})
	v.show_hut(Profile.save, 1)
	assert_eq(v._tip.text, HutScreen.room_text(Profile.save, 1), "else how many live in it")
	v.free()
	Profile.open("")
