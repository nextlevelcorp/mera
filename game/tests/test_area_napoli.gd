extends "res://tests/test_base.gd"
## One walkable waterfront per country (owner decision 2026-11-25): Naples'
## Molo Beverello, and the world screen opening any area, not only Galata.


func _area(id: String) -> WorldArea:
	var loaded := WorldArea.load_area(id, Db.database())
	assert_true(loaded["ok"], "%s loads: %s" % [id, str(loaded["errors"])])
	return loaded["area"]


func test_naples_has_a_marker_for_every_position_of_its_spot() -> void:
	var area := _area("napoli_moli")
	var ids: Array[String] = []
	for m: Dictionary in area.markers:
		ids.append(String(m["position_id"]))
	for p: Dictionary in Db.record("spot", "napoli_moli")["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])
	assert_true(area.road_axis == "x" and not area.trams, "a waterfront road along x, no tram")


func test_a_pier_is_open_over_the_water_but_not_its_edges() -> void:
	var area := _area("napoli_moli")
	assert_true(not area.blocked_at(Vector2(33.0, 50.0), 0.35), "the middle of the Molo San Vincenzo")
	assert_true(area.blocked_at(Vector2(37.5, 50.0), 0.35), "the water beside it")
	assert_true(area.blocked_at(Vector2(35.9, 50.0), 0.35), "too near its edge")


func test_anglers_walk_from_the_promenade_out_along_the_piers() -> void:
	var area := _area("napoli_moli")
	for m: Dictionary in area.markers:
		var target: Vector2 = m["pos"]
		var pos := NpcRoster.entry_point(target, area)
		for i in 4000:
			pos = NpcRoster.walk_step(pos, target, 0.05, area, 1.4)
			assert_true(not area.blocked_at(pos, 0.2), "never in the water (%s at %s)" % [m["position_id"], str(pos)])
			if pos.distance_to(target) < 0.01:
				break
		assert_true(pos.distance_to(target) < 0.01, "reaches %s (stopped at %s)" % [m["position_id"], str(pos)])


func test_each_place_has_its_own_people() -> void:
	var naples := NpcRoster.load_roster(_area("napoli_moli"))
	assert_true(naples["ok"], str(naples["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in naples["npcs"]:
		ids.append(String(n["id"]))
	assert_true(ids.has("rosa") and ids.has("ciro") and ids.has("gennaro") and not ids.has("hasan"), "Naples' people only: %s" % str(ids))
	var galata := NpcRoster.load_roster(_area("galata_bridge"))
	assert_true(galata["ok"] and not galata["npcs"].any(func(n: Dictionary) -> bool: return n["id"] == "rosa"), "and Galata keeps its own")


func test_cars_drive_along_a_waterfront_road() -> void:
	var area := _area("napoli_moli")
	var cars := Crowd.cars(area, 12.0, "day", Db.constants())
	assert_true(not cars.is_empty(), "traffic by day")
	for c: Dictionary in cars:
		assert_true(is_equal_approx(float(c["y"]), 7.6) or is_equal_approx(float(c["y"]), 10.4), "in a lane of the road (y %.1f)" % float(c["y"]))
	assert_true(Crowd.trams(area, 12.0, Db.constants()).is_empty(), "no tram in Naples")
	var ferries := Crowd.ferries(area, 30.0, Db.constants())
	assert_true(ferries.size() == 1 and float(ferries[0]["y"]) == 72.0, "one ferry lane, beyond the piers")


func test_the_world_opens_naples_and_fishes_there() -> void:
	var world := WorldScreen.new()
	world.area_id = "napoli_moli"
	world.profile_path = ""
	world.conditions = {"slot": "evening", "month": 10, "wind_dir": "S", "wind_ms": 3}
	world.setup()
	assert_eq(world.area.id, "napoli_moli", "Naples is open")
	world.walk.teleport(world.area.markers[2]["pos"] + Vector2(-0.5, 0.0))
	var request := world.fishing_request()
	assert_eq(String(request.get("spot_id", "")), "napoli_moli", "fishing at the area's spot")
	assert_eq(String(request.get("position_id", "")), "napoli_beverello", "from the Molo Beverello")
	world.free()


func test_naples_people_give_their_own_quests() -> void:
	var roster := NpcRoster.load_roster(_area("napoli_moli"))
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var by_id := {}
	for quest: Dictionary in q["quests"]:
		by_id[quest["id"]] = quest
	assert_eq(String((by_id.get("gennaro_orata", {}) as Dictionary).get("giver", "")), "gennaro", "Gennaro asks for a bream for Sunday")
	assert_eq(String((by_id.get("salvatore_calamari", {}) as Dictionary).get("giver", "")), "salvatore", "Salvatore for squid under the lamps")
	var spot_species: Array[String] = []
	for e: Dictionary in Db.record("spot", "napoli_moli")["species"]:
		spot_species.append(String(e["species_id"]))
	for id: String in ["gennaro_orata", "salvatore_calamari"]:
		var quest: Dictionary = by_id[id]
		var sid := String(quest["need"]["species"])
		assert_true(spot_species.has(sid), "%s asks for a fish of the Naples moli (%s)" % [id, sid])
		var legal := float(Regulations.rule(Db.database(), "it_national", sid).get("min_length_cm", 0.0))
		assert_true(Quests.min_length(quest, Db.record("species", sid)) >= legal, "%s never asks for a fish under Italy's legal size" % id)


func test_gennaro_wants_a_good_bream_not_any_legal_one() -> void:
	var roster := NpcRoster.load_roster(_area("napoli_moli"))
	var quests: Array = Quests.load_quests(roster["all"], Db.database(), Db.shop())["quests"]
	var save := SaveGame.fresh()
	var q := Quests.current(quests, "gennaro", save)
	assert_eq(String(q.get("id", "")), "gennaro_orata", "Gennaro's first quest")
	var bream := Db.record("species", "cipura")
	Quests.accept(save, q)
	Inventory.add_fish(save, "cipura", 21.0, 0.17, "2026-12-04")
	assert_true(not Quests.can_complete(save, q, bream), "a 21 cm bream is legal but not good enough")
	Inventory.add_fish(save, "cipura", 23.5, 0.22, "2026-12-04")
	assert_true(Quests.can_complete(save, q, bream), "a 23.5 cm one is")
	var shrimp := Inventory.count(save, "shrimp")
	assert_true(Quests.complete(save, q, bream, Db.constants())["ok"], "handed over")
	assert_eq(Inventory.count(save, "shrimp"), shrimp + 12, "and the shrimp are given")
