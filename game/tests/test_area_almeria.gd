extends "res://tests/test_base.gd"
## Almería's walkable waterfront (one area per country, owner decision
## 2026-11-25): the Alcazaba above the town, the breakwater of concrete
## blocks and the Cable Inglés, built on the Naples area's frame.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("almeria_espigon", Db.database())
	assert_true(loaded["ok"], "almeria_espigon loads: %s" % str(loaded["errors"]))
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
			assert_true(not area.blocked_at(pos, 0.2), "never in the water (%s at %s)" % [m["position_id"], str(pos)])
			if pos.distance_to(target) < 0.01:
				break
		assert_true(pos.distance_to(target) < 0.01, "an angler reaches %s (stopped at %s)" % [m["position_id"], str(pos)])
	for p: Dictionary in Db.record("spot", "almeria_espigon")["positions"]:
		# A boat is rented in the fishing view, not walked to (R23).
		assert_eq(ids.has(String(p["id"])), not BoatDrift.is_boat(p), "a marker for %s, the shore's only" % p["id"])


func test_anglers_go_round_by_the_bend_out_to_the_tip_and_back() -> void:
	var area := _area()
	var at := {}
	for m: Dictionary in area.markers:
		at[m["position_id"]] = m["pos"]
	# Manolo fishes the sea side in the evening, the tip at night and the sea
	# side again at dawn: neither way is straight, the harbour is in between.
	for leg: Array in [["almeria_sea", "almeria_tip"], ["almeria_tip", "almeria_sea"], ["almeria_tip", "almeria_inner"]]:
		var end := _walk(at[leg[0]], at[leg[1]], area)
		assert_true(end.distance_to(at[leg[1]]) < 0.01, "from %s to %s (stopped at %s)" % [leg[0], leg[1], str(end)])
	# Without its bend nobody gets out along the arm: they stop at the water.
	area.bends.clear()
	assert_true(_walk(at["almeria_sea"], at["almeria_tip"], area).distance_to(at["almeria_tip"]) > 5.0, "the bend is what takes them round")


## Where someone walking from a to b stops (at b, or where they get stuck),
## checking every step keeps out of the water.
func _walk(a: Vector2, b: Vector2, area: WorldArea) -> Vector2:
	var pos := a
	for i in 4000:
		pos = NpcRoster.walk_step(pos, b, 0.05, area, 1.4)
		assert_true(not area.blocked_at(pos, 0.2), "never in the water (at %s)" % str(pos))
		if pos.distance_to(b) < 0.01:
			break
	return pos


func test_the_breakwater_runs_out_with_the_sea_on_one_side_and_the_harbour_on_the_other() -> void:
	var area := _area()
	assert_true(not area.blocked_at(Vector2(38.0, 45.0), 0.35), "the breakwater is open to walk on")
	assert_true(area.blocked_at(Vector2(32.5, 45.0), 0.35), "its sea side is piled with blocks")
	assert_true(not area.blocked_at(Vector2(60.0, 57.0), 0.35), "it turns east towards its tip")
	var facing := {}
	for m: Dictionary in area.markers:
		facing[m["position_id"]] = m["facing"]
	assert_eq(facing, {"almeria_sea": "W", "almeria_inner": "E", "almeria_tip": "E"}, "the sea side faces the open sea, the inner side the harbour")


func test_almeria_has_its_people_and_its_landmarks() -> void:
	var area := _area()
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	assert_eq(ids.size(), 4, "four people: %s" % str(ids))
	for id: String in ["manolo", "encarna", "rocio", "juanjo"]:
		assert_true(ids.has(id), "%s is here" % id)
	var looks := area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["hill_fort", "ore_loader", "armour_blocks"]:
		assert_true(looks.has(look), "the %s is drawn" % look)
	for n: Dictionary in roster["npcs"]:
		for slot: String in ["dawn", "day", "evening", "night"]:
			var p := NpcRoster.plan(n, slot, area)
			if p["present"]:
				assert_true(not area.blocked_at(p["pos"], 0.35), "%s stands on open ground at %s" % [n["id"], slot])


func test_the_world_opens_almeria_and_fishes_from_the_blocks() -> void:
	var world := WorldScreen.new()
	world.area_id = "almeria_espigon"
	world.profile_path = ""
	world.conditions = {"slot": "dawn", "month": 10, "wind_dir": "SW", "wind_ms": 6}
	world.setup()
	assert_eq(world.area.spot_id, "almeria_espigon", "Almería's area")
	var sea: Dictionary = world.area.markers[0]
	world.walk.teleport(sea["pos"] + Vector2(0.5, 0.0))
	var request := world.fishing_request()
	assert_eq(String(request.get("position_id", "")), "almeria_sea", "fishing the open-sea side")
	assert_eq(String(request.get("spot_id", "")), "almeria_espigon", "at Almería")
	world.free()


func test_almeria_people_give_their_own_quests_never_below_the_legal_size() -> void:
	var roster := NpcRoster.load_roster(_area())
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var here: Array[String] = []
	for s: Dictionary in Db.record("spot", "almeria_espigon")["species"]:
		here.append(String(s["species_id"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
		if quest["giver"] in ["manolo", "encarna"]:
			var sid := String(quest["need"]["species"])
			assert_true(here.has(sid), "%s asks for a fish of Almería (%s)" % [quest["id"], sid])
			var legal := float(Regulations.rule(Db.database(), "es_andalusia", sid).get("min_length_cm", 0.0))
			assert_true(Quests.min_length(quest, Db.record("species", sid)) >= legal, "%s never asks for a fish under Andalusia's legal size" % quest["id"])
	assert_eq(String(givers.get("manolo_sargos", "")), "manolo", "Manolo asks for white bream off the blocks")
	assert_eq(String(givers.get("encarna_lubina", "")), "encarna", "Encarna for a sea bass from the harbour")
