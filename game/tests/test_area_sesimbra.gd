extends "res://tests/test_base.gd"
## Sesimbra's walkable shore (one area per country, owner decision
## 2026-11-25): the rocks under the Cavalo light, the fishing harbour with its
## breakwater, quay and moored boats, the town beach with the Fortress of
## Santiago on the sand, and the castle on its hill, built on the Naples
## area's frame.


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("sesimbra_port", Db.database())
	assert_true(loaded["ok"], "sesimbra_port loads: %s" % str(loaded["errors"]))
	return loaded["area"]


func _rect(area: WorldArea, kind: String, look: String = "") -> Rect2:
	for r: Dictionary in area.rects:
		if r["kind"] == kind and (look == "" or r["look"] == look):
			return r["rect"]
	return Rect2()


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
	for p: Dictionary in Db.record("spot", "sesimbra_port")["positions"]:
		assert_eq(ids.has(String(p["id"])), not BoatDrift.is_boat(p), "a marker for %s" % p["id"])


func test_the_beach_and_the_rocks_are_walked_on_but_not_off_their_edges() -> void:
	var area := _area()
	var beach := _rect(area, "beach")
	var rocks := _rect(area, "rocks")
	var fort := _rect(area, "building", "sea_fort")
	var light := _rect(area, "building", "lighthouse")
	assert_true(beach.has_area() and rocks.has_area() and fort.has_area() and light.has_area(), "the beach, the rocks, the fort and the light are there")
	# The sand is open from the promenade down to the waterline, and no further.
	var x := beach.position.x + 6.0
	var y := 20.5
	while y < beach.end.y - 0.4:
		assert_true(not area.blocked_at(Vector2(x, y), 0.35), "the sand is open at y %.1f" % y)
		y += 1.0
	assert_true(area.blocked_at(Vector2(x, beach.end.y + 0.1), 0.35), "the sea beyond the sand is not")
	# The rocky point: open on top, not off its sides; the light on it is solid.
	var c := rocks.get_center()
	assert_true(not area.blocked_at(c, 0.35), "the rocks are open")
	assert_true(area.blocked_at(Vector2(rocks.position.x - 0.2, c.y), 0.35), "not off the west side of the rocks")
	assert_true(area.blocked_at(Vector2(rocks.end.x + 0.2, c.y), 0.35), "nor off the east side")
	assert_true(area.blocked_at(light.get_center(), 0.35), "the Cavalo light is solid")
	# The fort stands on the sand: solid, and the strollers pass it by on the promenade.
	assert_true(area.blocked_at(fort.get_center(), 0.35), "the fort is solid")
	for w: Dictionary in Crowd.passers_by(area, "day", 7, Db.constants()):
		var wy := (w["from"] as Vector2).y
		assert_true(wy < fort.position.y - 0.5, "a stroller's line misses the fort (y %.1f)" % wy)


func test_the_rocks_look_like_boulders_not_paving() -> void:
	var tile := PixelArt.tile("rock")
	assert_eq(tile.get_size(), Vector2(PixelArt.ROCK_TILE, PixelArt.ROCK_TILE), "the rock tile is two metres across")
	# Its boulders do not repeat every metre: each one-metre quarter is its own.
	var img := tile.get_image()
	var corners: Array[Vector2i] = [Vector2i(0, 0), Vector2i(16, 0), Vector2i(0, 16), Vector2i(16, 16)]
	for a in corners.size():
		for b in range(a + 1, corners.size()):
			var differ := 0
			for y in 16:
				for x in 16:
					if img.get_pixelv(corners[a] + Vector2i(x, y)) != img.get_pixelv(corners[b] + Vector2i(x, y)):
						differ += 1
			assert_true(differ > 128, "quarters %d and %d differ in most pixels (%d)" % [a, b, differ])
	# The stones along its edge are round, in four sizes, built once.
	for v in PixelArt.BOULDER_SIZES.size():
		var stone := PixelArt.boulder(v).get_image()
		assert_eq(stone.get_pixel(0, 0).a, 0.0, "boulder %d has a clear corner" % v)
		assert_true(stone.get_pixel(stone.get_width() / 2, stone.get_height() / 2).a > 0.5, "and a solid middle")
	assert_true(PixelArt.boulder(1) == PixelArt.boulder(1 + PixelArt.BOULDER_SIZES.size()), "cached")


func test_sesimbra_has_its_people_and_its_landmarks() -> void:
	var area := _area()
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	assert_eq(ids.size(), 4, "four people: %s" % str(ids))
	for id: String in ["joao", "teresa", "fernanda", "rui"]:
		assert_true(ids.has(id), "%s is here" % id)
	var looks := area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["hill_fort", "sea_fort", "moored_boats", "lighthouse"]:
		assert_true(looks.has(look), "the %s is drawn" % look)
	for n: Dictionary in roster["npcs"]:
		for slot: String in ["dawn", "day", "evening", "night"]:
			var p := NpcRoster.plan(n, slot, area)
			if p["present"]:
				assert_true(not area.blocked_at(p["pos"], 0.35), "%s stands on open ground at %s" % [n["id"], slot])


func test_joao_walks_from_the_rocks_to_the_breakwater() -> void:
	var area := _area()
	var joao := {}
	for n: Dictionary in NpcRoster.load_roster(area)["npcs"]:
		if n["id"] == "joao":
			joao = n
	var pos: Vector2 = NpcRoster.plan(joao, "dawn", area)["pos"]
	var target: Vector2 = NpcRoster.plan(joao, "evening", area)["pos"]
	for i in 6000:
		pos = NpcRoster.walk_step(pos, target, 0.05, area, 1.4)
		assert_true(not area.blocked_at(pos, 0.2), "never in the water (at %s)" % str(pos))
		if pos.distance_to(target) < 0.01:
			break
	assert_true(pos.distance_to(target) < 0.01, "from the rocks to the breakwater (stopped at %s)" % str(pos))


func test_the_world_opens_sesimbra_and_fishes_from_the_rocks() -> void:
	var world := WorldScreen.new()
	world.area_id = "sesimbra_port"
	world.profile_path = ""
	world.conditions = {"slot": "dawn", "month": 12, "wind_dir": "N", "wind_ms": 4}
	world.setup()
	assert_eq(world.area.spot_id, "sesimbra_port", "Sesimbra's area")
	assert_true(world._tiles.has("beach") and world._tiles.has("rocks"), "the sand and the rocks are tiled")
	var rocks: Dictionary = world.area.markers[0]
	world.walk.teleport(rocks["pos"] + Vector2(0.5, 0.0))
	var request := world.fishing_request()
	assert_eq(String(request.get("position_id", "")), "sesimbra_rocks", "fishing from the rocks")
	assert_eq(String(request.get("spot_id", "")), "sesimbra_port", "at Sesimbra")
	world.free()


func test_sesimbra_people_give_their_own_quests_never_below_the_legal_size() -> void:
	var roster := NpcRoster.load_roster(_area())
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var here: Array[String] = []
	for s: Dictionary in Db.record("spot", "sesimbra_port")["species"]:
		here.append(String(s["species_id"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
		if quest["giver"] in ["joao", "teresa"] and not Quests.is_event(quest):
			var sid := String(quest["need"]["species"])
			assert_true(here.has(sid), "%s asks for a fish of Sesimbra (%s)" % [quest["id"], sid])
			var legal := float(Regulations.rule(Db.database(), "pt_national", sid).get("min_length_cm", 0.0))
			assert_true(legal > 0.0, "Portugal has a legal size for %s" % sid)
			assert_true(Quests.min_length(quest, Db.record("species", sid)) >= legal, "%s never asks for a fish under Portugal's legal size" % quest["id"])
			var species := Db.record("species", sid)
			assert_true(Quests.min_length(quest, species) < float(species["length_max_cm"]), "%s asks for a fish that can be caught" % quest["id"])
	assert_eq(String(givers.get("joao_sargo", "")), "joao", "João asks for a sargo from the rocks")
	assert_eq(String(givers.get("teresa_carapau", "")), "teresa", "Teresa for horse mackerel from the harbour")
