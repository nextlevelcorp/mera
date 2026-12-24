extends "res://tests/test_base.gd"
## San Sebastián de La Gomera (2026-12-24): the Canary Islands, the game's
## first shore outside the Mediterranean and the mainland, with its own fish,
## its own size rules, black sand and trade wind.

const NEW := ["vieja", "cabrilla", "pejeverde", "bicuda", "palometa", "salema"]


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("gomera_port", Db.database())
	assert_true(loaded["ok"], "gomera_port loads: %s" % str(loaded["errors"]))
	return loaded["area"]


func _spot() -> Dictionary:
	return Db.record("spot", "gomera_port")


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
	for p: Dictionary in _spot()["positions"]:
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_the_island_has_fish_no_other_shore_has() -> void:
	var here: Array = (_spot()["species"] as Array).map(func(e: Dictionary) -> String: return e["species_id"])
	for id: String in NEW:
		assert_true(here.has(id), "%s lives at La Gomera" % id)
		var sp := Db.record("species", id)
		assert_true(not sp.is_empty(), "%s is a species" % id)
		assert_true(TranslationServer.translate(sp["name_key"]) != sp["name_key"], "%s has a name" % id)
		assert_true(FishModel.looks()["species"].has(id), "%s has a look" % id)
		assert_true(ResourceLoader.exists("res://assets/fish/pic/%s.webp" % id), "%s has a picture" % id)
		for s: Dictionary in Db.database()["spot"]:
			if s["id"] != "gomera_port":
				assert_true(not (s["species"] as Array).any(func(e: Dictionary) -> bool: return e["species_id"] == id), "%s is met only here, not at %s" % [id, s["id"]])
	var top := ""
	var most := 0.0
	for e: Dictionary in _spot()["species"]:
		var sum := 0.0
		for a: float in e["abundance_by_month"]:
			sum += a
		if sum > most:
			most = sum
			top = e["species_id"]
	assert_eq(top, "vieja", "the parrotfish is the fish of the island")


func test_the_canary_islands_have_their_own_sizes() -> void:
	var jur := String(_spot()["jurisdiction"])
	assert_eq(jur, "es_canarias", "not Andalusia's rules")
	var size := func(id: String) -> float: return float(Regulations.rule(Db.database(), jur, id).get("min_length_cm", 0.0))
	assert_eq(size.call("vieja"), 22.0, "RD 560/1995 Annex III: Sparisoma cretense 22 cm")
	assert_eq(size.call("salema"), 24.0, "Sarpa salpa 24 cm")
	assert_eq(size.call("cabrilla"), 20.0, "Serranus atricauda 20 cm")
	assert_eq(size.call("sargoz"), 22.0, "Diplodus sargus 22 cm")
	for e: Dictionary in _spot()["species"]:
		var r := Regulations.rule(Db.database(), jur, e["species_id"])
		assert_true(r.has("min_length_cm") or r.has("no_minimum"), "%s has a rule" % e["species_id"])
		assert_true(float(Db.record("species", e["species_id"])["length_max_cm"]) > float(r.get("min_length_cm", 0.0)), "a legal %s exists" % e["species_id"])


func test_the_islands_stand_apart_on_the_map() -> void:
	var codes: Array = MapModel.countries(Db.database()).map(func(c: Dictionary) -> String: return c["country"])
	assert_true(codes.has("IC"), "the islands have their own chart: %s" % str(codes))
	for c: Dictionary in MapModel.countries(Db.database()):
		if c["country"] == "ES":
			assert_true(not (c["spots"] as Array).any(func(s: Dictionary) -> bool: return s["id"] == "gomera_port"), "so the mainland's stays close")
	for s: Dictionary in Db.database()["spot"]:
		var box: Array = MapModel.BOX if s["lon"] > MapModel.BOX[0] else MapModel.INSET
		assert_true(s["lon"] > box[0] and s["lon"] < box[2] and s["lat"] > box[1] and s["lat"] < box[3], "%s lies on the chart" % s["id"])


func test_the_shore_is_volcanic_in_both_views() -> void:
	var looks := {}
	for p: Dictionary in _spot()["positions"]:
		looks[p["stage"]] = Stage3D.look_of(p["stage"], p["structure_tags"])
	assert_eq(looks.get("beach", ""), Stage3D.VOLCANIC, "black sand to stand on")
	assert_eq(looks.get("rocks", ""), Stage3D.VOLCANIC, "and black rock")
	for r: Dictionary in _area().rects:
		if r["kind"] in ["beach", "rocks"]:
			assert_eq(r["look"], "volcanic", "black in the street too: %s" % r["kind"])


func test_san_sebastian_has_its_tower_people_and_quests() -> void:
	var area := _area()
	var looks: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["torre_conde", "canary_town", "moored_boats"]:
		assert_true(looks.has(look), "San Sebastián has its %s" % look)
	var roster := NpcRoster.load_roster(area)
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["nayra", "airam", "yaiza", "tano"]:
		assert_true(ids.has(id), "%s is in San Sebastián: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("nayra_viejas", "")), "nayra", "Nayra asks for two parrotfish")
	assert_eq(String(givers.get("nayra_colours", "")), "nayra", "then for the fish of all colours")
	assert_eq(String(givers.get("airam_bicuda", "")), "airam", "Airam for a barracuda")


func test_the_trade_wind_blows_from_the_north_east_in_summer() -> void:
	var clim := Db.record("climate", String(_spot()["climate"]))
	assert_eq(clim["gale_dir"], "NE", "the trade wind")
	assert_true(float(clim["gale_days_by_month"][6]) > float(clim["gale_days_by_month"][0]), "stronger in July than in January")
	var days := 0.0
	for d: float in clim["rain_days_by_month"]:
		days += d
	assert_true(days <= 18.0, "eighteen days of rain a year at most: %.1f" % days)


func test_fishing_from_the_black_sand() -> void:
	var world := WorldScreen.new()
	world.area_id = "gomera_port"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	for m: Dictionary in world.area.markers:
		if m["position_id"] == "gomera_cueva":
			world.walk.teleport(m["pos"] + Vector2(-0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "gomera_cueva", "fishing from La Cueva")
	world.free()
