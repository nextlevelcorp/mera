extends "res://tests/test_base.gd"
## Seraglio Point's walkable shore (2026-12-19), and the ways that join the
## Istanbul areas: on foot from Eminönü, by ferry from Karaköy to Kadıköy.


func _load(id: String) -> WorldArea:
	var loaded := WorldArea.load_area(id, Db.database())
	assert_true(loaded["ok"], "%s loads: %s" % [id, str(loaded["errors"])])
	return loaded["area"]


func _world(id: String, arrive: String) -> WorldScreen:
	var world := WorldScreen.new()
	world.area_id = id
	world.arrive_way = arrive
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3}
	world.setup()
	return world


func test_every_position_has_a_marker_and_anglers_reach_each() -> void:
	var area := _load("sarayburnu")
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
	for p: Dictionary in Db.record("spot", "sarayburnu")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_sarayburnu_has_its_palace_walls_people_and_quests() -> void:
	var area := _load("sarayburnu")
	assert_true(area.rects.any(func(r: Dictionary) -> bool: return r["look"] == "palace"), "the walls of Topkapı stand behind the road")
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["yusuf", "necla", "bekir", "gulay"]:
		assert_true(ids.has(id), "%s is at Sarayburnu: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("yusuf_scorpion", "")), "yusuf", "Yusuf asks for scorpionfish from the point")
	assert_eq(String(givers.get("necla_istavrit", "")), "necla", "Necla for horse mackerel from the quay")


func test_every_way_leads_to_an_area_and_back() -> void:
	var count := 0
	for file: String in DirAccess.get_files_at("res://data/areas"):
		if not file.ends_with(".json"):
			continue
		var a := _load(file.get_basename())
		for w: Dictionary in a.ways:
			count += 1
			var there := _load(w["to"])
			var back := there.way(w["arrive"])
			assert_true(not back.is_empty(), "%s/%s comes out at %s/%s" % [a.id, w["id"], w["to"], w["arrive"]])
			assert_eq(String(back.get("to", "")), a.id, "%s/%s leads back to %s" % [w["to"], w["arrive"], a.id])
			assert_eq(String(back.get("arrive", "")), String(w["id"]), "and comes out at the way it started from")
			assert_eq(String(back.get("kind", "")), String(w["kind"]), "a ferry comes back by ferry, a walk on foot")
			assert_eq(int(back.get("minutes", -1)), int(w["minutes"]), "%s/%s takes as long both ways" % [a.id, w["id"]])
			var reach := float(Db.constants()["INTERACT_M"]) * 2.0
			for m: Dictionary in a.markers:
				assert_true((m["pos"] as Vector2).distance_to(w["pos"]) > reach, "%s/%s is clear of the fishing place %s" % [a.id, w["id"], m["position_id"]])
			for sh: Dictionary in a.shops:
				assert_true((sh["pos"] as Vector2).distance_to(w["pos"]) > reach, "%s/%s is clear of the %s" % [a.id, w["id"], sh["id"]])
			assert_true(tr(w["sign_key"]) != w["sign_key"], "%s/%s names where it leads" % [a.id, w["id"]])
	assert_true(count >= 6, "the Istanbul areas and Portugal's towns are joined (%d ways)" % count)


func test_istanbul_is_walked_and_ferried() -> void:
	var galata := _load("galata_bridge")
	var kinds := {}
	for w: Dictionary in galata.ways:
		kinds[w["to"]] = w["kind"]
	assert_eq(String(kinds.get("sarayburnu", "")), "walk", "from Eminönü on foot to Sarayburnu")
	assert_eq(String(kinds.get("moda", "")), "ferry", "from Karaköy by ferry to Kadıköy")


func test_taking_a_way_opens_the_next_area_at_its_far_end() -> void:
	var galata := _world("galata_bridge", "")
	var way := galata.area.way("to_sarayburnu")
	galata.walk.teleport(way["pos"])
	assert_eq(String(galata.walk.nearest_way().get("id", "")), "to_sarayburnu", "the way is in reach")
	var taken: Array = []
	galata.way_taken.connect(func(to_area: String, arrive: String) -> void: taken.append([to_area, arrive]))
	var waited := Game.waited_s
	galata.act()
	assert_eq(taken, [["sarayburnu", "to_eminonu"]], "the action button takes the way")
	assert_eq(Game.waited_s - waited, 15.0 * 60.0, "the walk takes its 15 minutes off the clock")
	Game.waited_s = waited
	galata.free()
	var there := _world("sarayburnu", "to_eminonu")
	assert_true(there.walk.pos.distance_to(there.area.way("to_eminonu")["pos"]) < 0.01, "the player comes out at Sarayburnu's way back")
	there.free()
	var start := _world("sarayburnu", "")
	assert_true(start.walk.pos.distance_to(start.area.start_m) < 0.01, "with no way the player starts at the start point")
	start.free()

