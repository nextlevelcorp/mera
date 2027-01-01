extends "res://tests/test_base.gd"
## Roadmap R10: the people of the world and the neighbours of the fishing view.


func _area() -> WorldArea:
	return WorldArea.load_area("galata_bridge", Db.database())["area"]


func test_the_roster_is_valid_and_labelled() -> void:
	var r := NpcRoster.load_roster(_area())
	assert_true(r["ok"], "the roster loads: %s" % str(r["errors"]))
	var anglers := 0
	for n: Dictionary in r["npcs"]:
		if n["role"] == "angler":
			anglers += 1
		assert_true(TranslationServer.translate(n["name_key"]) != "", "%s has a name" % n["id"])
	assert_true(anglers >= 3, "there are anglers on the bridge")


func test_plans_follow_the_slot_and_put_anglers_at_the_rail() -> void:
	var a := _area()
	var npcs: Array = NpcRoster.load_roster(a)["npcs"]
	for n: Dictionary in npcs:
		for slot in NpcRoster.SLOTS:
			var p := NpcRoster.plan(n, slot, a)
			assert_eq(p, NpcRoster.plan(n, slot, a), "%s %s: the same plan every time" % [n["id"], slot])
			if p["present"]:
				assert_true(not a.blocked_at(p["pos"], 0.2), "%s %s stands on open ground" % [n["id"], slot])
				if p["fishing"]:
					assert_true(p["facing"] in ["E", "W"], "an angler faces the water")
	var present_at_night := 0
	var present_by_day := 0
	for n: Dictionary in npcs:
		if n["role"] == "angler":
			present_at_night += 1 if NpcRoster.plan(n, "night", a)["present"] else 0
			present_by_day += 1 if NpcRoster.plan(n, "day", a)["present"] else 0
	assert_true(present_at_night != present_by_day or present_at_night < npcs.size(), "the bridge changes with the hour")


func test_walking_goes_round_the_road_and_arrives() -> void:
	var a := _area()
	var start := Vector2(15.0, 50.0)   # the west walkway
	var target := Vector2(45.0, 40.0)  # the east walkway, across the road
	var pos := start
	var t := 0.0
	while pos.distance_to(target) > 0.01 and t < 120.0:
		pos = NpcRoster.walk_step(pos, target, 0.1, a, 1.4)
		assert_true(not a.blocked_at(pos, 0.15), "never on the road or in the water (%.1f, %.1f)" % [pos.x, pos.y])
		t += 0.1
	assert_true(pos.distance_to(target) <= 0.01, "arrives (%.1f s)" % t)
	assert_true(t < 90.0, "by the nearer plaza, not wandering")


func test_the_fishing_request_brings_the_neighbours_on_that_side() -> void:
	var world := WorldScreen.new()
	world.profile_path = ""
	world.conditions = {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3}
	world.setup()
	world.settle_npcs()
	world.walk.teleport(world.area.markers[0]["pos"] + Vector2(0.0, 0.5))   # karakoy_east
	var req := world.fishing_request()
	var ids := []
	for nb: Dictionary in req["neighbours"]:
		ids.append(nb["id"])
		assert_true((nb["jacket"] as Color).a > 0.0, "with their jacket colour")
	assert_true("hasan" in ids and "nuri" in ids, "the anglers fishing on the east walkway come along (%s)" % str(ids))
	assert_true(not ("recep" in ids), "vendors do not fish")
	world.walk.teleport(world.area.markers[3]["pos"] + Vector2(0.0, 0.5))   # eminonu_west
	assert_eq((world.fishing_request()["neighbours"] as Array).size(), 0, "nobody fishes the west side in the evening")
	world.free()


## They stand on the left; the two on the right are always there (owner, 2027-01-01).
func test_the_fishing_view_shows_the_neighbours_it_was_given_and_two_more() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("", "", "", {}, [{"id": "hasan", "jacket": Color(0.5, 0.1, 0.1)}, {"id": "nuri", "jacket": Color(0.1, 0.5, 0.1)}])
	screen.setup("")
	assert_eq(screen._neighbours.people.size(), 4, "two neighbours and the two on the right")
	assert_eq(screen._water.stage.visible_people(), 4, "and as many figures on the bridge")
	assert_eq(screen._neighbours.people.map(func(p: Dictionary) -> float: return p["way"]), [1.0, 1.0, -1.0, -1.0], "two to each side")
	var stage: Stage3D = screen._water.stage
	for i in 2:
		var figure := stage._people[i].get_node_or_null("Figure")
		assert_true(figure != null, "neighbour %d wears a character model" % i)
		var colour: Color = screen.request["neighbours"][i]["jacket"]
		assert_eq(stage._figures[i], Stage3D.figure_for(colour), "the one their world colour names")
	screen.free()
	var alone: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	alone.request = Game.fishing_request("", "", "", {}, [])
	alone.setup("")
	assert_eq(alone._neighbours.people.size(), NeighborAnglers.RIGHT, "nobody from the street: only the two on the right")
	alone.free()
	var direct: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	direct.setup("")
	assert_eq(direct._neighbours.people.size(), NeighborAnglers.COUNT, "opened from the title, the usual ones")
	direct.free()


func test_a_world_angler_always_wears_the_same_figure() -> void:
	var c := Color(0.5, 0.1, 0.1)
	assert_eq(Stage3D.figure_for(c), Stage3D.figure_for(Color(0.5, 0.1, 0.1)), "the same colour, the same figure")
	var seen := {}
	for i in 40:
		var f := Stage3D.figure_for(Color.from_hsv(i / 40.0, 0.6, 0.5))
		assert_true(f >= 0 and f < Stage3D.FIGURES.size(), "a figure that exists")
		seen[f] = true
	assert_true(seen.size() >= 4, "different anglers look different (%d figures used)" % seen.size())


## Someone can be drawn as a figure of their own (2026-12-24), in the street
## and beside the player on the shore alike; everyone else by their jacket.
func test_a_person_can_have_a_figure_of_their_own() -> void:
	var stage := Stage3D.make("quay")
	var red := Color(0.5, 0.1, 0.1)
	stage.set_people([red, red, red], ["male-k", "", "female-i"])
	assert_eq(Stage3D.figure_name(stage._figures[0]), "male-k", "the one the roster names")
	assert_eq(stage._figures[1], Stage3D.figure_for(red), "no name: by the jacket")
	assert_eq(Stage3D.figure_name(stage._figures[2]), "female-i", "and another by name")
	stage.free()
	for a: Dictionary in AnglerLook.LOOKS:
		assert_true(not String(a["figure"]) in Stage3D.NAMED, "nobody of the roster is the player's double")
	var world := WorldScreen.new()
	world.area_id = "anses_arlet"
	world.profile_path = ""
	world.conditions = {"slot": "dawn", "month": 2, "wind_dir": "E", "wind_ms": 3}
	world.setup()
	for n: Dictionary in world._npcs:
		assert_eq(n["frames"], PixelArt.figure(String(n["figure"])), "%s walks as %s" % [n["id"], n["figure"]])
	var seen := 0
	for m: Dictionary in world.area.markers:
		for nb: Dictionary in world.neighbours_of(m):
			assert_true(String(nb["figure"]) != "", "%s stands beside you as in the street" % nb["id"])
			seen += 1
	assert_true(seen >= 1, "someone fishes at dawn")
	world.free()
