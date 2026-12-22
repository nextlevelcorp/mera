extends "res://tests/test_base.gd"
## Trieste's walkable waterfront (2026-12-22): the Canal Grande, the Molo
## Audace with its compass rose, the Piazza Unità and the castle hill; a coach
## to Naples.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("trieste_audace", Db.database())
	assert_true(loaded["ok"], "trieste_audace loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "trieste_audace")["positions"]:
		if p["stage"] != "boat":
			assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_trieste_has_its_canal_square_compass_rose_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["canal_grande", "piazza_unita", "wind_rose", "hill_fort", "moored_boats"]:
		assert_true(looks.has(look), "Trieste has its %s" % look)
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["livio", "nevia", "ondina", "dario"]:
		assert_true(ids.has(id), "%s is in Trieste: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("livio_palamita", "")), "livio", "Livio asks for a bonito off the pier head")
	assert_eq(String(givers.get("nevia_menole", "")), "nevia", "Nevia for six picarel")


func test_the_compass_rose_stands_on_the_pier_and_is_walked_round() -> void:
	var area := _area()
	assert_true(area.blocked_at(Vector2(52.5, 67.5), 0.35), "the compass rose stands in the way")
	assert_true(not area.blocked_at(Vector2(52.5, 69.8), 0.35), "the pier goes on past it to its end")


func test_the_coach_joins_trieste_and_naples_both_ways() -> void:
	var there := _area().way("coach_napoli")
	assert_eq(String(there.get("kind", "")), "coach", "Trieste has a coach stop for Naples")
	assert_eq(String(there.get("to", "")), "napoli_moli", "it goes to Naples' waterfront")
	var back: WorldArea = WorldArea.load_area("napoli_moli", Db.database())["area"]
	var way := back.way(String(there["arrive"]))
	assert_eq(String(way.get("to", "")), "trieste_audace", "and Naples has a stop back")
	assert_eq(int(way["minutes"]), int(there["minutes"]), "the trip takes as long both ways")


func test_fishing_from_the_pier_head() -> void:
	var world := WorldScreen.new()
	world.area_id = "trieste_audace"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[2]["pos"] + Vector2(0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "trieste_tip", "fishing from the pier head")
	world.free()
