extends "res://tests/test_base.gd"
## Genoa's walkable Corso Italia (2026-12-22): Punta Vagno and its lighthouse,
## the San Giuliano fort, the Lido's cabins and Boccadasse with its pebble
## beach, below a promenade on a stone wall; coaches to Naples and Trieste.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("genova_corso_italia", Db.database())
	assert_true(loaded["ok"], "genova_corso_italia loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "genova_corso_italia")["positions"]:
		if p["stage"] != "boat":
			assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_the_wall_stops_the_walk_and_five_flights_of_steps_lead_down() -> void:
	var area := _area()
	assert_true(area.blocked_at(Vector2(30.0, 27.0), 0.35), "no way down the wall itself")
	for x: float in [8.5, 45.5, 62.5, 86.5, 105.5]:
		for i in 11:
			var p := Vector2(x, 24.0 + i * 0.5)
			assert_true(not area.blocked_at(p, 0.35), "the steps at x %.1f are open at y %.1f" % [x, p.y])


func test_genoa_has_its_fort_lido_village_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["lighthouse", "coast_fort", "lido", "boccadasse", "gozzi", "sea_wall"]:
		assert_true(looks.has(look), "Genoa has its %s" % look)
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["gino", "bianca", "carla", "piero"]:
		assert_true(ids.has(id), "%s is in Genoa: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("gino_dives", "")), "gino", "Gino asks for two turned dives")
	assert_eq(String(givers.get("bianca_orata", "")), "bianca", "Bianca for a gilthead")
	assert_eq(String(givers.get("gino_girelle", "")), "gino", "then Gino for three rainbow wrasse")
	assert_eq(String(givers.get("bianca_four", "")), "bianca", "and Bianca for four kinds in one trip")


func test_coaches_join_genoa_to_naples_and_trieste_both_ways() -> void:
	var area := _area()
	for pair: Array in [["coach_napoli", "napoli_moli"], ["coach_trieste", "trieste_audace"]]:
		var there := area.way(String(pair[0]))
		assert_eq(String(there.get("kind", "")), "coach", "%s is a coach stop" % pair[0])
		assert_eq(String(there.get("to", "")), String(pair[1]), "it goes to %s" % pair[1])
		var back: WorldArea = WorldArea.load_area(String(pair[1]), Db.database())["area"]
		var way := back.way(String(there["arrive"]))
		assert_eq(String(way.get("to", "")), "genova_corso_italia", "%s has a stop back" % pair[1])
		assert_eq(String(way.get("arrive", "")), String(pair[0]), "and it arrives at the stop it left from")
		assert_eq(int(way["minutes"]), int(there["minutes"]), "the trip takes as long both ways")


func test_fishing_from_the_rocks_by_the_lighthouse() -> void:
	var world := WorldScreen.new()
	world.area_id = "genova_corso_italia"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[0]["pos"] + Vector2(0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "genova_punta_vagno", "fishing from Punta Vagno")
	world.free()
