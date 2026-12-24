extends "res://tests/test_base.gd"
## Les Anses-d'Arlet, Martinique (2026-12-24): the game's first tropical shore,
## warm all year, with reef fish no other shore has, a village whose jetty
## lines up with its church, palms on the beach and turquoise water.

const PLACE := "anses_arlet"
const NEW := ["colas", "mayol", "gorette", "marignan", "sergent", "becune", "watalibi", "sarde"]


func _area() -> WorldArea:
	var loaded := WorldArea.load_area(PLACE, Db.database())
	assert_true(loaded["ok"], "%s loads: %s" % [PLACE, str(loaded["errors"])])
	return loaded["area"]


func _spot() -> Dictionary:
	return Db.record("spot", PLACE)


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
	assert_eq(ids.size(), 3, "three places to fish from")
	for p: Dictionary in _spot().get("positions", []):
		assert_true(ids.has(String(p["id"])), "a marker for %s" % p["id"])


func test_the_reef_has_fish_no_other_shore_has() -> void:
	var here: Array = (_spot().get("species", []) as Array).map(func(e: Dictionary) -> String: return e["species_id"])
	for id: String in NEW:
		assert_true(here.has(id), "%s lives here" % id)
		var sp := Db.record("species", id)
		assert_true(not sp.is_empty(), "%s is a species" % id)
		if sp.is_empty():
			continue
		assert_true(TranslationServer.translate(sp["name_key"]) != sp["name_key"], "%s has a name" % id)
		assert_true(FishModel.looks()["species"].has(id), "%s has a look" % id)
		assert_true(ResourceLoader.exists("res://assets/fish/pic/%s.webp" % id), "%s has a picture" % id)
		for s: Dictionary in Db.database()["spot"]:
			if s["id"] != PLACE:
				assert_true(not (s["species"] as Array).any(func(e: Dictionary) -> bool: return e["species_id"] == id), "%s is met only here, not at %s" % [id, s["id"]])


func test_its_sea_is_warmer_in_february_than_any_other_in_august() -> void:
	var here := 0.0
	var others := 0.0
	for s: Dictionary in Db.database()["spot"]:
		var by_month: Array = s["water_temp_by_month_c"]
		if s["id"] == PLACE:
			here = by_month.min()
		else:
			others = maxf(others, by_month.max())
	assert_true(here >= 26.0, "%.1f C at its coldest" % here)
	assert_true(others < 29.0, "the other shores stay under it: %.1f" % others)
	for e: Dictionary in _spot().get("species", []):
		var sp := Db.record("species", e["species_id"])
		assert_true(float(sp["temp_min_c"]) >= 15.0 and float(sp["temp_max_c"]) >= 29.5, "%s is a fish of warm water" % e["species_id"])


func test_every_fish_here_has_a_rule_of_the_island() -> void:
	var jur := String(_spot().get("jurisdiction", ""))
	assert_eq(jur, "fr_martinique", "Martinique's own rules")
	for e: Dictionary in _spot().get("species", []):
		var r := Regulations.rule(Db.database(), jur, e["species_id"])
		assert_true(r.has("min_length_cm") or r.has("no_minimum"), "%s has a rule" % e["species_id"])


func test_its_clock_is_four_hours_behind_utc_all_year() -> void:
	var j := Regulations.jurisdiction(Db.database(), "fr_martinique")
	for month: int in [1, 7]:
		var at := float(Time.get_unix_time_from_datetime_dict({"year": 2026, "month": month, "day": 15, "hour": 12, "minute": 0, "second": 0}))
		assert_eq(WorldClock.offset_h(j, at), -4.0, "no summer time in month %d" % month)


func test_martinique_is_a_frame_on_the_chart_of_its_own_with_a_name() -> void:
	var codes: Array = MapModel.countries(Db.database()).map(func(c: Dictionary) -> String: return c["country"])
	assert_true(codes.has("MQ"), "an island far from its country has its own key: %s" % str(codes))
	assert_true(MapScreen.NAMES.has("MQ"), "and its name on the chart")
	for c: Dictionary in MapModel.countries(Db.database()):
		if c["country"] == "MQ":
			assert_eq(c["part_of"], "FR", "though it is France")


func test_the_place_is_told_by_its_jetty_church_and_palms() -> void:
	var looks := {}
	for p: Dictionary in _spot().get("positions", []):
		looks[p["stage"]] = Stage3D.look_of(p["stage"], p["structure_tags"])
	assert_eq(looks.get("quay", ""), Stage3D.TIMBER, "a wooden jetty to stand on")
	assert_eq(looks.get("beach", ""), Stage3D.PALMS, "palms on the beach")
	assert_eq(looks.get("rocks", ""), Stage3D.VOLCANIC, "the black rock of an old volcano")
	assert_eq(String(_spot().get("sea_look", "")), "tropical", "and turquoise water")
	var area := _area()
	assert_eq(area.backdrop, "hills", "green hills behind the village")
	var street: Array = area.rects.map(func(r: Dictionary) -> String: return String(r["look"]))
	for look: String in ["creole_houses", "arlet_church", "coconut_palm", "timber"]:
		assert_true(street.has(look), "the village has its %s" % look)
	var church := Rect2()
	var jetty := Rect2()
	for r: Dictionary in area.rects:
		if r["look"] == "arlet_church":
			church = r["rect"]
		elif r["look"] == "timber":
			jetty = r["rect"]
	assert_near(church.get_center().x, jetty.get_center().x, "the jetty runs straight out from the church door", 0.01)


func test_its_people_and_quests() -> void:
	var roster := NpcRoster.load_roster(_area())
	assert_true(roster["ok"], str(roster["errors"]))
	var figures := {}
	for n: Dictionary in roster["npcs"]:
		figures[String(n["id"])] = String(n.get("figure", ""))
	for id: String in ["firmin", "loriane", "lucette", "rodrigue"]:
		assert_true(figures.has(id), "%s is in the village: %s" % [id, str(figures.keys())])
		assert_true(PixelArt.FIGURES.has(figures.get(id, "")), "%s has a figure of their own" % id)
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	assert_true(q["ok"], str(q["errors"]))
	var givers := {}
	for quest: Dictionary in q["quests"]:
		givers[quest["id"]] = quest["giver"]
	assert_eq(String(givers.get("firmin_colas", "")), "firmin", "Firmin asks for yellowtail")
	assert_eq(String(givers.get("firmin_becune", "")), "firmin", "then for a barracuda")
	assert_eq(String(givers.get("loriane_sergents", "")), "loriane", "Loriane asks for sergeant majors")
	assert_eq(String(givers.get("loriane_marignan", "")), "loriane", "and for the red fish of the night")


func test_a_dry_and_a_wet_season() -> void:
	var clim := Db.record("climate", String(_spot().get("climate", "")))
	var rain: Array = clim.get("rain_days_by_month", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	var days := 0.0
	for d: float in rain:
		days += d
	assert_near(days, 198.17, "Fort-de-France, 1981-2010: 198.2 days a year", 0.1)
	assert_true(float(rain[3]) < float(rain[6]) * 0.6, "carême in April is far drier than the wet season in July")
	assert_eq(String(clim.get("gale_name_key", "")), "WIND_ALISIOS", "the trade wind blows")


func test_fishing_from_the_jetty() -> void:
	var world := WorldScreen.new()
	world.area_id = PLACE
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 2, "wind_dir": "E", "wind_ms": 4}
	world.setup()
	for m: Dictionary in world.area.markers:
		if m["position_id"] == "arlet_ponton":
			world.walk.teleport(m["pos"] + Vector2(-0.4, 0.0))
	assert_eq(String(world.fishing_request().get("position_id", "")), "arlet_ponton", "fishing from the jetty")
	world.free()


## The headlands on both sides of the bay are hills. Cut off like a town's
## quay (NEAR_ELEV) they stood on the sea as flat grey blocks (played in the
## browser, 2026-12-24).
func test_the_headlands_are_hills_and_not_blocks() -> void:
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/horizons.json"))["profiles"]
	for id: String in ["arlet_plage", "arlet_ponton", "arlet_burgos"]:
		var elev: Array = profiles[id]["elev_mrad"]
		var same := 1
		var longest := 1
		for b in range(181, 360):
			same = same + 1 if float(elev[b]) > 0.0 and elev[b] == elev[b - 1] else 1
			longest = maxi(longest, same)
		assert_true(longest <= 8, "%s: a flat top %d degrees long on the seaward side" % [id, longest])
