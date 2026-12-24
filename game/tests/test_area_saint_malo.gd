extends "res://tests/test_base.gd"
## Saint-Malo (2026-12-24): the English Channel, the game's first cold sea and
## its first shore in France, with its own fish and size rules, granite walls
## and the oak posts of the Sillon beach.

const NEW := ["lieu", "vieille", "tacaud", "congre", "roussette", "griset"]


func _area() -> WorldArea:
	var loaded := WorldArea.load_area("saint_malo", Db.database())
	assert_true(loaded["ok"], "saint_malo loads: %s" % str(loaded["errors"]))
	return loaded["area"]


func _spot() -> Dictionary:
	return Db.record("spot", "saint_malo")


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


func test_the_channel_has_fish_no_other_shore_has() -> void:
	var here: Array = (_spot()["species"] as Array).map(func(e: Dictionary) -> String: return e["species_id"])
	for id: String in NEW:
		assert_true(here.has(id), "%s lives at Saint-Malo" % id)
		var sp := Db.record("species", id)
		assert_true(not sp.is_empty(), "%s is a species" % id)
		if sp.is_empty():
			continue
		assert_true(TranslationServer.translate(sp["name_key"]) != sp["name_key"], "%s has a name" % id)
		assert_true(FishModel.looks()["species"].has(id), "%s has a look" % id)
		assert_true(ResourceLoader.exists("res://assets/fish/pic/%s.webp" % id), "%s has a picture" % id)
		for s: Dictionary in Db.database()["spot"]:
			if s["id"] != "saint_malo":
				assert_true(not (s["species"] as Array).any(func(e: Dictionary) -> bool: return e["species_id"] == id), "%s is met only here, not at %s" % [id, s["id"]])


func test_it_is_the_coldest_sea_of_the_game_in_summer() -> void:
	var here := 0.0
	var others := 99.0
	for s: Dictionary in Db.database()["spot"]:
		var warmest: float = (s["water_temp_by_month_c"] as Array).max()
		if s["id"] == "saint_malo":
			here = warmest
		else:
			others = minf(others, warmest)
	assert_true(here > 0.0 and here < others, "%.1f C at its warmest, %.1f at the next" % [here, others])
	for e: Dictionary in _spot().get("species", []):
		var sp := Db.record("species", e["species_id"])
		assert_true(float(sp["temp_min_c"]) < 16.0, "%s can live in it" % e["species_id"])


func test_france_has_its_own_sizes() -> void:
	var jur := String(_spot()["jurisdiction"])
	assert_eq(jur, "fr_atlantic", "the North Sea, Channel and Atlantic table")
	var size := func(id: String) -> float: return float(Regulations.rule(Db.database(), jur, id).get("min_length_cm", 0.0))
	assert_eq(size.call("levrek"), 42.0, "arrêté of 26 October 2012, Annex I: bar commun 42 cm")
	assert_eq(size.call("congre"), 60.0, "congre 60 cm")
	assert_eq(size.call("griset"), 23.0, "dorade grise 23 cm")
	assert_eq(size.call("uskumru"), 20.0, "maquereaux 20 cm outside the North Sea")
	assert_eq(size.call("zargana"), 30.0, "orphies 30 cm")
	for e: Dictionary in _spot()["species"]:
		var r := Regulations.rule(Db.database(), jur, e["species_id"])
		assert_true(r.has("min_length_cm") or r.has("no_minimum"), "%s has a rule" % e["species_id"])


func test_france_is_on_the_chart_with_a_name() -> void:
	var codes: Array = MapModel.countries(Db.database()).map(func(c: Dictionary) -> String: return c["country"])
	assert_true(codes.has("FR"), "France has its chart: %s" % str(codes))
	assert_true(MapScreen.NAMES.has("FR"), "and its name on the sea chart")


func test_the_sillon_beach_has_its_oak_posts() -> void:
	var looks := {}
	for p: Dictionary in _spot()["positions"]:
		looks[p["stage"]] = Stage3D.look_of(p["stage"], p["structure_tags"])
	assert_eq(looks.get("beach", ""), Stage3D.POSTS, "posts on the beach you fish from")
	assert_eq(looks.get("rocks", "?"), "", "granite rocks are the plain ones")
	var street: Array = _area().rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["oak_posts", "malo_walls", "malo_castle", "malo_houses", "fort_national", "lighthouse"]:
		assert_true(street.has(look), "Saint-Malo has its %s" % look)


func test_saint_malo_has_its_people_and_quests() -> void:
	var roster := NpcRoster.load_roster(_area())
	assert_true(roster["ok"], str(roster["errors"]))
	var ids: Array[String] = []
	for n: Dictionary in roster["npcs"]:
		ids.append(String(n["id"]))
	for id: String in ["yann", "maelle", "soizic", "erwan"]:
		assert_true(ids.has(id), "%s is in Saint-Malo: %s" % [id, str(ids)])
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("yann_lieu", "")), "yann", "Yann asks for two pollack")
	assert_eq(String(givers.get("yann_congre", "")), "yann", "then for a conger")
	assert_eq(String(givers.get("maelle_vieilles", "")), "maelle", "Maëlle asks for ballan wrasse")
	assert_eq(String(givers.get("maelle_roussette", "")), "maelle", "and for the small shark")


func test_rain_falls_all_year() -> void:
	var clim := Db.record("climate", String(_spot()["climate"]))
	var days := 0.0
	for d: float in clim["rain_days_by_month"]:
		assert_true(d >= 7.0, "no dry month on the Channel: %.1f days" % d)
		days += d
	assert_near(days, 127.9, "1991-2020 normals for Dinard: 127.9 days a year", 0.2)


func test_fishing_from_the_sillon() -> void:
	var world := WorldScreen.new()
	world.area_id = "saint_malo"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	for m: Dictionary in world.area.markers:
		if m["position_id"] == "malo_sillon":
			world.walk.teleport(m["pos"] + Vector2(-0.5, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "malo_sillon", "fishing from the Sillon")
	world.free()


func test_no_shore_stands_up_out_of_the_open_sea() -> void:
	# The coarse coast line put a town on the sea beside the Pointe de la Varde:
	# a flat grey block that began in the middle of the view.
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/horizons.json"))["profiles"]
	for at: Array in [["malo_noires", 270], ["malo_varde", 0], ["malo_sillon", 315]]:
		var elev: Array = profiles[at[0]]["elev_mrad"]
		var step := 0.0
		for d in range(-60, 60):
			step = maxf(step, absf(float(elev[posmod(int(at[1]) + d + 1, 360)]) - float(elev[posmod(int(at[1]) + d, 360)])))
		assert_true(step < 15.0, "%s: the skyline's highest step in the view is %.1f mrad" % [at[0], step])
