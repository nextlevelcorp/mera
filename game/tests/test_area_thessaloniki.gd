extends "res://tests/test_base.gd"
## Thessaloniki's walkable waterfront (one area per country, owner decision
## 2026-11-25): the port's sheds and cranes, the arcades of Aristotelous
## Square, the White Tower and Nea Paralia, built on the Naples area's frame.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("thessaloniki_paralia", Db.database())
	assert_true(loaded["ok"], "thessaloniki_paralia loads: %s" % str(loaded["errors"]))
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
			assert_true(not area.blocked_at(pos, 0.2), "never in the water or the tower (%s at %s)" % [m["position_id"], str(pos)])
			if pos.distance_to(target) < 0.01:
				break
		assert_true(pos.distance_to(target) < 0.01, "an angler reaches %s (stopped at %s)" % [m["position_id"], str(pos)])
	for p: Dictionary in Db.record("spot", "thessaloniki_paralia")["positions"]:
		assert_eq(ids.has(String(p["id"])), not BoatDrift.is_boat(p), "a marker for %s" % p["id"])


func test_the_white_tower_stands_on_the_waterfront_and_is_walked_round() -> void:
	var area := _area()
	var tower := Rect2()
	for r: Dictionary in area.rects:
		if r["look"] == "white_tower":
			tower = r["rect"]
	assert_true(tower.has_area(), "the White Tower is drawn")
	# It stands on a platform out over the water: a building blocks on a pier
	# too, so nobody walks through it, and the platform is open round it.
	assert_true(area.blocked_at(tower.get_center(), 0.35), "the tower is solid")
	assert_true(not area.blocked_at(Vector2(tower.position.x - 2.0, tower.get_center().y), 0.35), "open to its west")
	assert_true(not area.blocked_at(Vector2(tower.end.x + 2.0, tower.get_center().y), 0.35), "open to its east")
	assert_true(not area.blocked_at(Vector2(tower.get_center().x, tower.end.y + 1.0), 0.35), "open on its sea side")
	# The passers-by stroll along the promenade, never through the tower.
	for w: Dictionary in Crowd.passers_by(area, "day", 7, Db.constants()):
		var y := (w["from"] as Vector2).y
		assert_true(y < tower.position.y - 0.5 or y > tower.end.y + 0.5, "a stroller's line misses the tower (y %.1f)" % y)


func test_thessaloniki_has_its_people_and_its_landmarks() -> void:
	var area := _area()
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	assert_eq(ids.size(), 4, "four people: %s" % str(ids))
	for id: String in ["stavros", "eleni", "kostas", "despina"]:
		assert_true(ids.has(id), "%s is here" % id)
	var looks := area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["white_tower", "arcades", "port_cranes"]:
		assert_true(looks.has(look), "the %s is drawn" % look)
	for n: Dictionary in roster["npcs"]:
		for slot: String in ["dawn", "day", "evening", "night"]:
			var p := NpcRoster.plan(n, slot, area)
			if p["present"]:
				assert_true(not area.blocked_at(p["pos"], 0.35), "%s stands on open ground at %s" % [n["id"], slot])


func test_stavros_walks_from_the_mole_to_the_tower_at_night() -> void:
	var area := _area()
	var stavros := {}
	for n: Dictionary in NpcRoster.load_roster(area)["npcs"]:
		if n["id"] == "stavros":
			stavros = n
	var pos: Vector2 = NpcRoster.plan(stavros, "evening", area)["pos"]
	var target: Vector2 = NpcRoster.plan(stavros, "night", area)["pos"]
	for i in 6000:
		pos = NpcRoster.walk_step(pos, target, 0.05, area, 1.4)
		assert_true(not area.blocked_at(pos, 0.2), "never in the water or the tower (at %s)" % str(pos))
		if pos.distance_to(target) < 0.01:
			break
	assert_true(pos.distance_to(target) < 0.01, "from the mole to the tower (stopped at %s)" % str(pos))


func test_the_world_opens_thessaloniki_and_fishes_from_the_mole() -> void:
	var world := WorldScreen.new()
	world.area_id = "thessaloniki_paralia"
	world.profile_path = ""
	world.conditions = {"slot": "dawn", "month": 10, "wind_dir": "SW", "wind_ms": 6}
	world.setup()
	assert_eq(world.area.spot_id, "thessaloniki_paralia", "Thessaloniki's area")
	var port: Dictionary = world.area.markers[0]
	world.walk.teleport(port["pos"] + Vector2(0.5, 0.0))
	var request := world.fishing_request()
	assert_eq(String(request.get("position_id", "")), "thessaloniki_port", "fishing from the harbour mole")
	assert_eq(String(request.get("spot_id", "")), "thessaloniki_paralia", "at Thessaloniki")
	world.free()


func test_thessaloniki_people_give_their_own_quests_never_below_the_legal_size() -> void:
	var roster := NpcRoster.load_roster(_area())
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var here: Array[String] = []
	for s: Dictionary in Db.record("spot", "thessaloniki_paralia")["species"]:
		here.append(String(s["species_id"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
		if quest["giver"] in ["stavros", "eleni"]:
			var sid := String(quest["need"]["species"])
			assert_true(here.has(sid), "%s asks for a fish of Thessaloniki (%s)" % [quest["id"], sid])
			var legal := float(Regulations.rule(Db.database(), "gr_national", sid).get("min_length_cm", 0.0))
			assert_true(legal > 0.0, "Greece has a legal size for %s" % sid)
			assert_true(Quests.min_length(quest, Db.record("species", sid)) >= legal, "%s never asks for a fish under Greece's legal size" % quest["id"])
	assert_eq(String(givers.get("stavros_tsipoura", "")), "stavros", "Stavros asks for gilthead bream from the mole")
	assert_eq(String(givers.get("eleni_lavraki", "")), "eleni", "Eleni for a sea bass by the White Tower")
