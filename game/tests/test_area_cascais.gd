extends "res://tests/test_base.gd"
## Cascais's walkable bay (2026-12-18): the rocks under the Santa Marta
## lighthouse, the marina's breakwater, the citadel, Praia da Ribeira, the
## fishing pier and Praia da Rainha; a coach to each of Portugal's other towns.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("cascais_bay", Db.database())
	assert_true(loaded["ok"], "cascais_bay loads: %s" % str(loaded["errors"]))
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
	for p: Dictionary in Db.record("spot", "cascais_bay")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_cascais_has_its_lighthouse_citadel_beaches_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	assert_true(looks.has("striped_lighthouse"), "the Santa Marta light with its blue stripes")
	assert_true(looks.has("citadel"), "the citadel behind the coast road")
	assert_eq(area.rects.filter(func(r: Dictionary) -> bool: return r["kind"] == "beach").size(), 2, "Praia da Ribeira and Praia da Rainha")
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["tiago", "beatriz", "lurdes", "paulo"]:
		assert_true(ids.has(id), "%s is at Cascais: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("tiago_dourada", "")), "tiago", "Tiago asks for a gilthead from the breakwater")
	assert_eq(String(givers.get("beatriz_carapau", "")), "beatriz", "Beatriz for horse mackerel from the pier")


func test_the_coach_goes_to_each_other_town_of_portugal() -> void:
	var to := {}
	for w: Dictionary in _area().ways:
		assert_eq(String(w["kind"]), "coach", "%s is a coach" % w["id"])
		to[w["to"]] = int(w["minutes"])
	assert_eq(to.keys().size(), 2, "two coaches")
	assert_true(to.has("sesimbra_port") and to.has("lagos_pier"), "to Sesimbra and to Lagos: %s" % str(to))
	assert_true(int(to["sesimbra_port"]) < int(to["lagos_pier"]), "Sesimbra across the river is nearer than Lagos in the Algarve")
	for town: String in ["sesimbra_port", "lagos_pier"]:
		var loaded := WorldArea.load_area(town, Db.database())
		var kinds: Array = (loaded["area"] as WorldArea).ways.map(func(w: Dictionary) -> String: return String(w["to"]))
		assert_true(kinds.has("cascais_bay"), "%s has a coach to Cascais" % town)


func test_fishing_from_the_marina_breakwater() -> void:
	var world := WorldScreen.new()
	world.area_id = "cascais_bay"
	world.profile_path = ""
	world.conditions = {"slot": "dawn", "month": 10, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	world.walk.teleport(world.area.markers[1]["pos"] + Vector2(0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "cascais_marina", "fishing from the marina's breakwater")
	world.free()
