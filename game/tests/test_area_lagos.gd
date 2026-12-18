extends "res://tests/test_base.gd"
## Lagos's walkable waterfront (2026-12-19): Praia da Batata, the Fort of
## Ponta da Bandeira on its rocks, the two moles at the Bensafrim's mouth
## and Meia Praia.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("lagos_pier", Db.database())
	assert_true(loaded["ok"], "lagos_pier loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "lagos_pier")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_lagos_has_its_fort_beaches_people_and_quests() -> void:
	var area := _area()
	assert_true(area.rects.any(func(r: Dictionary) -> bool: return r["look"] == "sea_fort"), "the fort of Ponta da Bandeira stands on its rocks")
	assert_eq(area.rects.filter(func(r: Dictionary) -> bool: return r["kind"] == "beach").size(), 2, "Praia da Batata and Meia Praia")
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["duarte", "ines", "graca", "nuno"]:
		assert_true(ids.has(id), "%s is at Lagos: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("duarte_robalo", "")), "duarte", "Duarte asks for a sea bass from the river mouth")
	assert_eq(String(givers.get("ines_lula", "")), "ines", "Inês for squid under the fort")


func test_fishing_from_the_fort_rocks() -> void:
	var world := WorldScreen.new()
	world.area_id = "lagos_pier"
	world.profile_path = ""
	world.conditions = {"slot": "night", "month": 10, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[0]["pos"] + Vector2(0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "lagos_bandeira", "fishing below the fort")
	world.free()


func test_the_coach_joins_lagos_and_sesimbra_and_takes_hours() -> void:
	var lagos := _area()
	var coach := lagos.way("coach_sesimbra")
	assert_eq(String(coach.get("kind", "")), "coach", "Lagos has a coach stop for Sesimbra")
	assert_eq(String(coach.get("to", "")), "sesimbra_port", "it goes to Sesimbra")
	assert_true(int(coach["minutes"]) >= 60, "a coach between towns takes hours, not minutes (%d)" % int(coach["minutes"]))
	assert_true(lagos.player_blocked_at(coach["pos"], 0.35) == false, "the stop stands on open ground")
	assert_eq(WorldScreen.trip_text(180), tr("WORLD_TRIP_H") % 3, "three hours read as hours")
	assert_eq(WorldScreen.trip_text(210), tr("WORLD_TRIP_HM") % [3, 30], "and the minutes over")
	assert_eq(WorldScreen.trip_text(20), tr("WORLD_TRIP_MIN") % 20, "twenty minutes read as minutes")
	assert_eq(WorldScreen.trip_text(0), "", "no time, nothing said")
