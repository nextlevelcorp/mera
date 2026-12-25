extends "res://tests/test_base.gd"
## Puerto Banús's walkable quay (2026-12-19): whitewashed houses, the marina,
## the lighthouse rocks at the harbour mouth, the Benabola
## breakwater and the T-shaped breakwater on the beach; a coach to Almería.


func _area(id: String = "puerto_banus") -> WorldArea:
	var loaded := WorldArea.load_area(id, Db.database())
	assert_true(loaded["ok"], "%s loads: %s" % [id, str(loaded["errors"])])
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
	for p: Dictionary in Db.record("spot", "puerto_banus")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_banus_has_its_white_houses_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["white_village", "lighthouse", "moored_boats"]:
		assert_true(looks.has(look), "Puerto Banús has its %s" % look)
	# Dalí's bronze stands on the real quay, but it is still in copyright and
	# not every country lets a game draw it (docs/legal/web_release_review.md).
	assert_true(not WorldArea.LOOKS.has("rhino_statue"), "no street draws an artwork still in copyright")
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["paco", "lucia", "antonio", "pepa"]:
		assert_true(ids.has(id), "%s is on the quay: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("paco_sargoz", "")), "paco", "Paco asks for white seabream from the T")
	assert_eq(String(givers.get("lucia_cipura", "")), "lucia", "Lucía for a gilthead from Benabola")


func test_the_coach_joins_banus_and_almeria_both_ways() -> void:
	var there := _area().way("coach_almeria")
	assert_eq(String(there.get("kind", "")), "coach", "the quay has a coach stop for Almería")
	assert_eq(String(there.get("to", "")), "almeria_espigon", "it comes in at Almería")
	var back := _area("almeria_espigon").way("coach_banus")
	assert_eq(String(back.get("to", "")), "puerto_banus", "Almería has a coach back to Puerto Banús")
	assert_eq(String(back.get("arrive", "")), "coach_almeria", "it stops where the other leaves")
	assert_eq(String(there.get("arrive", "")), "coach_banus", "and the other way round")
	assert_true(int(there["minutes"]) > 180, "Almería is a long way off (%d min)" % int(there["minutes"]))


func test_fishing_from_the_benabola_breakwater() -> void:
	var world := WorldScreen.new()
	world.area_id = "puerto_banus"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 6, "wind_dir": "W", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[1]["pos"] + Vector2(-0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "banus_benabola", "fishing from the Benabola breakwater")
	world.free()
