extends "res://tests/test_base.gd"
## Moda's walkable shore (2026-11-28): the Kadıköy quay, the İnciburnu point
## and the sailing club's jetty, built on the Naples area's frame.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("moda", Db.database())
	assert_true(loaded["ok"], "moda loads: %s" % str(loaded["errors"]))
	return loaded["area"]


func test_every_position_has_a_marker_and_anglers_reach_each() -> void:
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
	for p: Dictionary in Db.record("spot", "moda")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_moda_has_its_people_and_its_lighthouse() -> void:
	var area := _area()
	var roster := NpcRoster.load_roster(area)
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	assert_true(roster["ok"] and ids.has("selim") and ids.has("derya") and ids.has("kemal") and ids.has("zeynep"), "its own people: %s" % str(ids))
	assert_true(area.rects.any(func(r: Dictionary) -> bool: return r["look"] == "lighthouse"), "the İnciburnu lighthouse stands on the point")
	var world := WorldScreen.new()
	world.area_id = "moda"
	world.profile_path = ""
	world.conditions = {"slot": "evening", "month": 11, "wind_dir": "NE", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[1]["pos"] + Vector2(-0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "moda_inciburnu", "fishing from the lighthouse point")
	world.free()


func test_moda_people_give_their_own_quests() -> void:
	var roster := NpcRoster.load_roster(_area())
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("kemal_lighthouse", "")), "kemal", "Kemal asks for bluefish off the lighthouse")
	assert_eq(String(givers.get("zeynep_picarel", "")), "zeynep", "Zeynep for picarel from the bay")
