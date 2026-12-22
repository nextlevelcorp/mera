extends "res://tests/test_base.gd"
## Patras's walkable waterfront (2026-12-22): the harbour mole, the castle and
## the St Nicholas stairs over the old quay, St Andrew's opposite the Faros and
## a beach with its groyne; a coach to Thessaloniki.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("patras_port", Db.database())
	assert_true(loaded["ok"], "patras_port loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "patras_port")["positions"]:
		if p["stage"] != "boat":
			assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_patras_has_its_castle_church_lighthouse_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["castle_stairs", "st_andrew", "faros", "armour_blocks", "moored_boats"]:
		assert_true(looks.has(look), "Patras has its %s" % look)
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["fotis", "dimitra", "panos", "voula"]:
		assert_true(ids.has(id), "%s is in Patras: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("fotis_lavraki", "")), "fotis", "Fotis asks for two sea bass")
	assert_eq(String(givers.get("dimitra_night2", "")), "dimitra", "Dimitra for two fish at night")
	assert_eq(String(givers.get("fotis_kefalos", "")), "fotis", "then Fotis for a mullet")
	assert_eq(String(givers.get("dimitra_soup", "")), "dimitra", "and Dimitra for three annular seabream")


func test_the_coach_joins_patras_and_thessaloniki_both_ways() -> void:
	var there := _area().way("coach_thessaloniki")
	assert_eq(String(there.get("kind", "")), "coach", "Patras has a coach stop for Thessaloniki")
	assert_eq(String(there.get("to", "")), "thessaloniki_paralia", "it goes to Thessaloniki's waterfront")
	var back: WorldArea = WorldArea.load_area("thessaloniki_paralia", Db.database())["area"]
	var way := back.way(String(there["arrive"]))
	assert_eq(String(way.get("to", "")), "patras_port", "and Thessaloniki has a stop back")
	assert_eq(int(way["minutes"]), int(there["minutes"]), "the trip takes as long both ways")


func test_every_spot_in_the_game_has_a_street() -> void:
	var seen := 0
	for country: Dictionary in MapModel.countries(Db.database()):
		for spot: Dictionary in country["spots"]:
			seen += 1
			assert_true(FileAccess.file_exists("res://data/areas/%s.json" % spot["id"]), "%s can be walked" % spot["id"])
	assert_true(seen >= 16, "all the spots were looked at: %d" % seen)


func test_fishing_from_the_groyne() -> void:
	var world := WorldScreen.new()
	world.area_id = "patras_port"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[2]["pos"] + Vector2(-0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "patras_beach", "fishing from the beach groyne")
	world.free()
