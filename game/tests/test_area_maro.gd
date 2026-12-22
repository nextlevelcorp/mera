extends "res://tests/test_base.gd"
## Maro's walkable shore (2026-12-22): the Águila aqueduct, the village above
## its cliffs, the watchtower on the headland, and three flights of steps down
## to the rocks, the gravel beach and the point; coaches to Puerto Banús and
## Almería.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("maro", Db.database())
	assert_true(loaded["ok"], "maro loads: %s" % str(loaded["errors"]))
	return loaded["area"]


func test_every_shore_position_has_a_marker_and_anglers_reach_each() -> void:
	var area := _area()
	var ids: Array[String] = []
	for m: Dictionary in area.markers:
		ids.append(String(m["position_id"]))
		var target: Vector2 = m["pos"]
		var pos := NpcRoster.entry_point(target, area)
		for i in 4000:
			pos = NpcRoster.walk_step(pos, target, 0.05, area, 1.4)
			if pos.distance_to(target) < 0.01:
				break
		assert_true(pos.distance_to(target) < 0.01, "an angler reaches %s (stopped at %s)" % [m["position_id"], str(pos)])
	for p: Dictionary in Db.record("spot", "maro")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_the_cliffs_stop_the_walk_and_the_steps_lead_down() -> void:
	var area := _area()
	assert_true(area.blocked_at(Vector2(50.0, 28.0), 0.35), "no way down the cliff itself")
	for x: float in [10.5, 77.5, 103.5]:
		for i in 14:
			var p := Vector2(x, 24.0 + i * 0.5)
			assert_true(not area.blocked_at(p, 0.35), "the steps at x %.1f are open at y %.1f" % [x, p.y])


func test_maro_has_its_aqueduct_village_tower_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["eagle_aqueduct", "white_village", "watchtower", "cliff"]:
		assert_true(looks.has(look), "Maro has its %s" % look)
	assert_eq(area.backdrop, "mountains", "mountains stand behind the village, not a city")
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["curro", "carmen", "loli", "rafa"]:
		assert_true(ids.has(id), "%s is in Maro: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("curro_lubina", "")), "curro", "Curro asks for the bass off the point")
	assert_eq(String(givers.get("carmen_both", "")), "carmen", "Carmen for two species in one trip")


func test_coaches_join_maro_to_the_two_other_streets_of_andalusia_both_ways() -> void:
	var area := _area()
	for pair: Array in [["coach_banus", "puerto_banus"], ["coach_almeria", "almeria_espigon"]]:
		var there := area.way(String(pair[0]))
		assert_eq(String(there.get("kind", "")), "coach", "%s is a coach stop" % pair[0])
		assert_eq(String(there.get("to", "")), String(pair[1]), "it goes to %s" % pair[1])
		var back: WorldArea = WorldArea.load_area(String(pair[1]), Db.database())["area"]
		var way := back.way(String(there["arrive"]))
		assert_eq(String(way.get("to", "")), "maro", "%s has a stop back" % pair[1])
		assert_eq(String(way.get("arrive", "")), String(pair[0]), "and it arrives at the stop it left from")
		assert_eq(int(way["minutes"]), int(there["minutes"]), "the trip takes as long both ways")


func test_fishing_from_the_point() -> void:
	var world := WorldScreen.new()
	world.area_id = "maro"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[2]["pos"] - Vector2(0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "maro_point", "fishing from the point")
	world.free()
