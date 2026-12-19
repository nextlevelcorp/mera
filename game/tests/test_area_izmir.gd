extends "res://tests/test_base.gd"
## İzmir's walkable Kordon (2026-12-19): Konak Square with its clock tower
## and the Yalı Mosque, the pier at Konak beside the old customs hall, the
## Pasaport and Alsancak ferry piers; a coach to Istanbul.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("izmir_kordon", Db.database())
	assert_true(loaded["ok"], "izmir_kordon loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "izmir_kordon")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_konak_has_its_tower_mosque_pier_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["clock_tower", "yali_mosque", "pier_hall"]:
		assert_true(looks.has(look), "Konak has its %s" % look)
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["erol", "sevgi", "osman", "filiz"]:
		assert_true(ids.has(id), "%s is on the Kordon: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("erol_izmarit", "")), "erol", "Erol asks for picarel to fry")
	assert_eq(String(givers.get("sevgi_cipura", "")), "sevgi", "Sevgi for a gilthead from Konak")


func test_the_coach_joins_izmir_and_istanbul() -> void:
	var coach := _area().way("coach_istanbul")
	assert_eq(String(coach.get("kind", "")), "coach", "the Kordon has a coach stop for Istanbul")
	assert_eq(String(coach.get("to", "")), "sarayburnu", "it comes in at Sarayburnu")
	assert_true(int(coach["minutes"]) > 180, "Istanbul is a long way off (%d min)" % int(coach["minutes"]))


func test_fishing_from_the_pasaport_pier() -> void:
	var world := WorldScreen.new()
	world.area_id = "izmir_kordon"
	world.profile_path = ""
	world.conditions = {"slot": "evening", "month": 10, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[1]["pos"] + Vector2(-0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "izmir_pasaport", "fishing from the Pasaport pier")
	world.free()
