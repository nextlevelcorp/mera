extends "res://tests/test_base.gd"
## Kavala's walkable harbour (2026-12-20): the mole, the fishing harbour and
## its quay, the Kamares aqueduct, Panagia's fortress and the rocks under the
## old town; a coach to Thessaloniki.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("kavala_port", Db.database())
	assert_true(loaded["ok"], "kavala_port loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "kavala_port")["positions"]:
		if p["stage"] != "boat":
			assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_kavala_has_its_aqueduct_fortress_boats_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["aqueduct", "hill_fort", "moored_boats", "armour_blocks"]:
		assert_true(looks.has(look), "Kavala has its %s" % look)
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["giorgos", "anna", "thanasis", "katerina"]:
		assert_true(ids.has(id), "%s is at the harbour: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("giorgos_sargos", "")), "giorgos", "Giorgos asks for white seabream to grill")
	assert_eq(String(givers.get("anna_cipura", "")), "anna", "Anna for a gilthead from the rocks")


func test_the_coach_joins_kavala_and_thessaloniki_both_ways() -> void:
	var there := _area().way("coach_thessaloniki")
	assert_eq(String(there.get("kind", "")), "coach", "Kavala has a coach stop for Thessaloniki")
	assert_eq(String(there.get("to", "")), "thessaloniki_paralia", "it goes to Thessaloniki's waterfront")
	var back: WorldArea = WorldArea.load_area("thessaloniki_paralia", Db.database())["area"]
	var way := back.way(String(there["arrive"]))
	assert_eq(String(way.get("to", "")), "kavala_port", "and Thessaloniki has a stop back")
	assert_eq(int(way["minutes"]), int(there["minutes"]), "the trip takes as long both ways")


func test_fishing_from_the_rocks_under_the_old_town() -> void:
	var world := WorldScreen.new()
	world.area_id = "kavala_port"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[2]["pos"] + Vector2(0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "kavala_rocks", "fishing from the rocks")
	world.free()
