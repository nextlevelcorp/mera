extends "res://tests/test_base.gd"
## The map (R17, owner decision D6): a country, then a spot; the legal size
## belongs to the place.


func test_every_spot_names_a_known_jurisdiction() -> void:
	for s: Dictionary in Db.database()["spot"]:
		assert_true(not Regulations.jurisdiction(Db.database(), String(s.get("jurisdiction", ""))).is_empty(), "%s is under known rules" % s["id"])


func test_countries_with_spots_come_first_and_the_rest_are_coming() -> void:
	var list := MapModel.countries(Db.database())
	assert_eq(list[0]["country"], "TR", "Turkey, where the spots are, first")
	assert_eq((list[0]["spots"] as Array).size(), 4, "with Galata, Sarayburnu, İzmir Kordon and Moda")
	var codes: Array[String] = []
	for c: Dictionary in list:
		codes.append(String(c["country"]))
	for code: String in ["ES", "IT", "PT", "GR"]:
		assert_true(code in codes, "%s is on the map with its rules" % code)
	for c: Dictionary in list:
		if c["country"] == "GR":
			assert_true(not c["official"], "Greece's rules are marked unofficial")


func test_the_chart_keeps_north_up_and_east_right() -> void:
	var galata := MapModel.chart_xy(41.02, 28.973056)
	var saray := MapModel.chart_xy(41.01714, 28.98605)
	assert_true(saray.x > galata.x, "Sarayburnu lies east of the bridge")
	assert_true(saray.y > galata.y, "and a little south, lower on the chart")
	assert_near(MapModel.chart_xy(MapModel.BOX[3], MapModel.BOX[0]).length(), 0.0, "the box's corner is the chart's corner", 1e-6)
	var whole := Rect2(Vector2.ZERO, MapModel.chart_size())
	for s: Dictionary in Db.database()["spot"]:
		assert_true(whole.has_point(MapScreen._xy(s)), "%s is on the chart" % s["id"])


## How far a chart point is inside the land, in degrees; negative at sea
## (chart_distance.png: 128 on the coast, 8 per pixel of 52 to a degree).
func _inland(sheet: Image, at: Vector2) -> float:
	var whole := MapModel.chart_size()
	var px := Vector2i((at / whole * Vector2(sheet.get_size())).floor())
	return (sheet.get_pixelv(px.clamp(Vector2i.ZERO, sheet.get_size() - Vector2i.ONE)).r8 - 128) / 8.0 / 52.0


func test_places_lie_on_the_coast_and_ships_keep_to_the_sea() -> void:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://assets/map/chart_distance.png"))
	for s: Dictionary in Db.database()["spot"]:
		assert_true(absf(_inland(sheet, MapScreen._xy(s))) < 0.13, "%s is by the coast (%.2f degrees)" % [s["id"], _inland(sheet, MapScreen._xy(s))])
	for i in SeaChart.LANES.size():
		var worst := -INF
		for step in 240:
			worst = maxf(worst, _inland(sheet, SeaChart.ship_at(SeaChart.LANES[i], step * 0.15)[0]))
		assert_true(worst < 0.0, "lane %d stays off the land (%.2f)" % [i, worst])


func test_a_ship_goes_its_lane_there_and_back() -> void:
	var lane := [[40.0, 0.0], [40.0, 4.0]]
	var out := SeaChart.ship_at(lane, 1.0)
	assert_near((out[0] as Vector2).x, 1.0 - MapModel.BOX[0], "a degree along", 1e-4)
	assert_true((out[1] as Vector2).x > 0.0, "heading east")
	var home := SeaChart.ship_at(lane, 5.0)
	assert_near((home[0] as Vector2).x, 3.0 - MapModel.BOX[0], "turned at the end, a degree back", 1e-4)
	assert_true((home[1] as Vector2).x < 0.0, "heading west")


func test_a_place_tells_what_was_found_who_waits_and_what_runs() -> void:
	var errors: Array[String] = []
	var npcs: Array = (DataStore.read_json(NpcRoster.FILE, errors) as Dictionary)["npcs"]
	var save := SaveGame.fresh()
	var day := {"year": 2026, "month": 10, "day": 12}
	var st := MapModel.place_state(Db.database(), Db.constants(), save, npcs, Quests.all(), "galata_bridge", day)
	assert_eq(st["found"], 0, "a new angler has found nothing")
	assert_eq(st["total"], 9, "of Galata's nine")
	assert_true("hasan_supper" in st["quests"], "Hasan waits on the bridge")
	SaveGame.record_catch(save, "istavrit", 14.0, 0.03, "2026-10-12")
	Quests.state(save)["done"].append("hasan_supper")
	st = MapModel.place_state(Db.database(), Db.constants(), save, npcs, Quests.all(), "galata_bridge", day)
	assert_eq(st["found"], 1, "a horse mackerel in the log")
	assert_true(not "hasan_supper" in st["quests"], "a finished quest waits no more")
	var spring := MapModel.place_state(Db.database(), Db.constants(), save, npcs, Quests.all(), "galata_bridge", {"year": 2027, "month": 4, "day": 12})
	assert_true(not "nuri_bonito" in spring["quests"] and "nuri_dive" in spring["quests"], "in April Nuri does not wait for a bonito: %s" % str(spring["quests"]))
	for month in range(1, 13):
		var e: Dictionary = MapModel.place_state(Db.database(), Db.constants(), save, npcs, Quests.all(), "sarayburnu", {"year": 2026, "month": month, "day": 12})["event"]
		assert_true(e.is_empty() or e["spot_id"] == "sarayburnu" and e["kind"] != "closed", "the news is the place's own, and good")


## A full-screen chart at a size, outside a tree that would lay it out.
func _sized(c: SeaChart, size: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.size = size


func test_the_view_never_leaves_the_chart_and_a_flight_lands_where_it_should() -> void:
	var c := SeaChart.new()
	_sized(c, Vector2(1560, 720))
	var whole := MapModel.chart_size()
	for wish: Array in [[Vector2.ZERO, 1.0], [whole, 60.0], [Vector2(-90, 90), 9000.0]]:
		var v := c.clamped(wish[0], wish[1])
		c.go(v, 0.0)
		assert_true(c.to_chart(Vector2.ZERO).x >= -1e-3 and c.to_chart(Vector2.ZERO).y >= -1e-3, "nothing past the top left")
		assert_true(c.to_chart(c.size).x <= whole.x + 1e-3 and c.to_chart(c.size).y <= whole.y + 1e-3, "or the bottom right")
	c.go(c.clamped(Vector2(20, 10), 40.0), 0.0)
	var to := c.clamped(MapModel.chart_xy(41.0, 29.0), 120.0)
	c.go(to, 1.0)
	for i in 25:
		c._process(0.05)
	assert_true(not c.is_flying(), "the flight is over")
	assert_near(c.scale_px, to[1], "at its scale", 1e-3)
	assert_near(c.middle.distance_to(to[0]), 0.0, "and its middle", 1e-3)
	c.free()


func test_every_country_shows_all_its_places_apart_and_clear_of_the_title() -> void:
	for size: Vector2 in [Vector2(1280, 720), Vector2(1560, 720)]:
		var m := MapScreen.new()
		m.size = size
		_sized(m.chart, size)
		m.open_countries()
		for c: Dictionary in MapModel.countries(Db.database()):
			if (c["spots"] as Array).is_empty():
				continue
			assert_true(MapScreen.NAMES.has(c["country"]), "%s has its name on the chart" % c["country"])
			m.open_country(c["country"])
			for card in [false, true]:
				m._info.visible = card
				m.chart.go(m._country_view(), 0.0)
				var shown := m.pins()
				var free := Rect2(20, 128, size.x - 40.0 - (MapScreen.CARD_W + 20.0 if card else 0.0), size.y - 128 - (20 if card else 92))
				for s: Dictionary in c["spots"]:
					assert_true(free.has_point(shown[s["id"]]), "%s is in view (%s, card %s)" % [s["id"], shown[s["id"]], card])
					for o: Dictionary in c["spots"]:
						if o["id"] != s["id"]:
							assert_true((shown[s["id"]] as Vector2).distance_to(shown[o["id"]]) > 60.0, "%s and %s are apart" % [s["id"], o["id"]])
		m.free()


func test_every_place_has_its_picture() -> void:
	for s: Dictionary in Db.database()["spot"]:
		assert_true(ResourceLoader.exists(MapScreen.PLACES + String(s["id"]) + ".webp"), "%s has a picture (tools/map/render_places.gd)" % s["id"])


func test_an_undersize_fish_is_judged_by_the_rules_of_the_place() -> void:
	var pos: String = Db.database()["spot"][0]["positions"][0]["id"]
	var s := FishingSession.new(Db.database(), Db.constants(), "lrf", pos, {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	assert_eq(s.jurisdiction(), "tr_national", "Galata is under Turkish rules")
	(s.trip["catches"] as Array).append({"species_id": "istavrit", "length_cm": 13.0, "weight_kg": 0.02, "kept": true})
	assert_eq(s.undersize_count(1), 0, "a 13 cm horse mackerel is legal in Turkey (12 cm), though not in Andalusia (15 cm)")


func test_the_map_screen_goes_from_a_country_to_a_spot() -> void:
	var m := MapScreen.new()
	m.size = Vector2(1280, 720)
	m.open_countries()
	m.open_country("TR")
	assert_eq(m.country, "TR", "Turkey's chart")
	var got := [""]
	m.spot_chosen.connect(func(id: String) -> void: got[0] = id)
	m.select("sarayburnu")
	assert_true(m._info.visible, "a pin opens the spot's card")
	m._go.pressed.emit()
	assert_eq(got[0], "sarayburnu", "and Fish here goes there")
	m.back()
	m.back()
	assert_eq(m.country, "", "back to the countries")
	m.free()


func test_a_tap_from_afar_opens_the_country_and_a_near_one_the_place() -> void:
	var m := MapScreen.new()
	m.size = Vector2(1280, 720)
	_sized(m.chart, m.size)
	m.open_countries()
	m.chart.go(m._whole_view(), 0.0)
	var tap := func(at: Vector2) -> void:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = at
			m._on_chart_input(e)
	tap.call(m.pins()["napoli_moli"])
	assert_eq(m.country, "IT", "a tap on Naples from afar goes to Italy")
	m.chart.go(m._country_view(), 0.0)
	tap.call(m.pins()["napoli_moli"])
	assert_eq(m.selected, "napoli_moli", "then the place's card opens")
	assert_true(m._info.visible and not m._tabs.visible, "with the tabs out of its way")
	tap.call(Vector2(640, 300))
	assert_eq(m.selected, "napoli_moli", "a tap on open water changes nothing")
	m.back()
	assert_true(m._tabs.visible and m.country == "IT", "back leaves the card, not the country")
	m.free()


func test_izmir_has_its_own_fish_and_its_own_water() -> void:
	var cond := {"slot": "night", "month": 11, "wind_dir": "NE", "wind_ms": 3}
	var ctx := FightSetup.build(Db.database(), "kalamar", "egi", "izmir_pasaport", 0.5, cond)
	assert_eq(ctx["spot"]["id"], "izmir_kordon", "Pasaport is on the Kordon")
	var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 20.0, 1)
	assert_true(float(w._rates["kalamar"]["rate_interest"]) > 0.0, "squid in the bay (Ulaş et al. 2019)")
	assert_true(not w._rates.has("lufer") or float(w._rates["lufer"]["rate_interest"]) == 0.0, "no bluefish: the bay's shore anglers did not report it")
	var galata := FightSetup.build(Db.database(), "istavrit", "lrf", "karakoy_east", 0.5, {"slot": "day", "month": 1, "wind_dir": "NE", "wind_ms": 3})
	var izmir := FightSetup.build(Db.database(), "istavrit", "lrf", "izmir_konak", 0.5, {"slot": "day", "month": 1, "wind_dir": "NE", "wind_ms": 3})
	assert_true(float(izmir["spot"]["water_temp_by_month_c"][0]) > float(galata["spot"]["water_temp_by_month_c"][0]), "the Aegean is warmer in January than the Marmara (MGM)")


func test_close_pins_are_spread_so_each_can_be_tapped() -> void:
	var shown := MapModel.spread([Vector2(100, 100), Vector2(104, 102), Vector2(400, 300)] as Array[Vector2], 46.0)
	assert_true(shown[0].distance_to(shown[1]) >= 46.0 * 0.9 * 1.9, "the two close pins move apart (%.0f px)" % shown[0].distance_to(shown[1]))
	assert_eq(shown[2], Vector2(400, 300), "a lone pin stays put")


func test_spread_pins_keep_their_direction() -> void:
	var shown := MapModel.spread([Vector2(100, 100), Vector2(90, 104), Vector2(112, 108)] as Array[Vector2], 46.0)
	assert_true(shown[1].x < shown[2].x, "the western pin stays west of the eastern one")
	assert_true(shown[0].y < shown[2].y, "and the northern one north")


func test_spain_has_three_spots_with_its_own_rules_and_fish() -> void:
	var spots := MapModel.spots_in(Db.database(), "ES")
	assert_eq(spots.size(), 3, "Puerto Banús, Maro and Almería")
	var cond := {"slot": "dawn", "month": 10, "wind_dir": "W", "wind_ms": 3}
	var s := FishingSession.new(Db.database(), Db.constants(), "float", "almeria_sea", cond)
	assert_eq(s.jurisdiction(), "es_andalusia", "Andalusia's rules hold on the Almería breakwater")
	(s.trip["catches"] as Array).append({"species_id": "sargoz", "length_cm": 22.0, "weight_kg": 0.17, "kept": true})
	assert_eq(s.undersize_count(1), 1, "a 22 cm white sea bream is legal in Turkey (21 cm) but goes back in Andalusia (23 cm)")
	var ctx := FightSetup.build(Db.database(), "sargoz", "float", "maro_rocks", 0.5, cond)
	var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 15.0, 1)
	assert_true(float(w._rates["sargoz"]["rate_interest"]) > 0.0, "white sea bream on the Maro rocks (Junta de Andalucía)")
	assert_true(not w._rates.has("istavrit") or float(w._rates["istavrit"]["rate_interest"]) == 0.0, "no horse mackerel listed there")


func test_italy_has_three_spots_under_italian_rules() -> void:
	var spots := MapModel.spots_in(Db.database(), "IT")
	assert_eq(spots.size(), 3, "Naples, Trieste and Genoa")
	var s := FishingSession.new(Db.database(), Db.constants(), "lrf", "trieste_tip", {"slot": "dawn", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	(s.trip["catches"] as Array).append({"species_id": "levrek", "length_cm": 22.0, "weight_kg": 0.13, "kept": true})
	assert_eq(s.undersize_count(1), 0, "a 22 cm sea bass is legal in Italy (Article 87: 20 cm), though not in Turkey (25 cm)")
	var ctx := FightSetup.build(Db.database(), "palamut", "spin", "trieste_tip", 0.5, {"slot": "dawn", "month": 9, "wind_dir": "NE", "wind_ms": 3})
	var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 15.0, 1)
	assert_true(not w._rates.has("lufer") or float(w._rates["lufer"]["rate_interest"]) == 0.0, "no bluefish at Trieste (no GBIF record)")


func test_greece_and_portugal_have_three_spots_each() -> void:
	assert_eq(MapModel.spots_in(Db.database(), "GR").size(), 3, "Thessaloniki, Kavala, Patras")
	assert_eq(MapModel.spots_in(Db.database(), "PT").size(), 3, "Sesimbra, Lagos, Cascais")
	var s := FishingSession.new(Db.database(), Db.constants(), "lrf", "cascais_pier", {"slot": "dawn", "month": 1, "wind_dir": "N", "wind_ms": 3})
	(s.trip["catches"] as Array).append({"species_id": "levrek", "length_cm": 30.0, "weight_kg": 0.3, "kept": true})
	assert_eq(s.undersize_count(1), 1, "a 30 cm sea bass goes back in Portugal (36 cm)")
	var lisbon := FightSetup.build(Db.database(), "levrek", "lrf", "cascais_pier", 0.5, {"slot": "day", "month": 8, "wind_dir": "N", "wind_ms": 3})
	var kavala := FightSetup.build(Db.database(), "levrek", "lrf", "kavala_quay", 0.5, {"slot": "day", "month": 8, "wind_dir": "N", "wind_ms": 3})
	assert_true(float(lisbon["spot"]["water_temp_by_month_c"][7]) < float(kavala["spot"]["water_temp_by_month_c"][7]) - 5.0, "the Atlantic at Cascais is far cooler in August than the Aegean (NOAA)")


func test_the_debug_spot_list_names_every_spot_under_its_country() -> void:
	var picked := [""]
	var menu: PopupMenu = load("res://debug/debug_menu.gd").spot_picker(func(id: String) -> void: picked[0] = id)
	var spots := 0
	for i in menu.item_count:
		if not menu.is_item_separator(i):
			spots += 1
	assert_eq(spots, Db.database()["spot"].size(), "every spot is in the list")
	assert_true(menu.is_item_separator(0), "under a country heading")
	menu.index_pressed.emit(menu.item_count - 1)
	assert_true(picked[0] != "", "picking one gives its id (%s)" % picked[0])


func test_the_whole_coast_has_every_place_and_country_name_on_the_screen() -> void:
	for size: Vector2 in [Vector2(1280, 720), Vector2(1560, 720)]:
		var m := MapScreen.new()
		m.size = size
		_sized(m.chart, size)
		m.open_countries()
		m.chart.go(m._whole_view(), 0.0)
		# How wide the row of keys is depends on the language and the font.
		var under := Rect2(0.0, size.y - 92.0, size.x, 92.0)
		var r := MapScreen.FAR_PIN_R
		var shown := m.pins()
		for id: String in shown:
			var at: Vector2 = shown[id]
			assert_true(Rect2(Vector2.ZERO, size).grow(-r).has_point(at), "%s is on a screen %d wide (%s)" % [id, size.x, at])
			assert_true(not under.grow(r * 0.5).has_point(at), "%s is clear of the countries' keys (%s)" % [id, at])
		for code: String in MapScreen.NAMES:
			var at := m.chart.to_screen(MapModel.chart_xy(MapScreen.NAMES[code][0], MapScreen.NAMES[code][1]))
			assert_true(at.x > 90.0 and at.x < size.x - 60.0, "%s's name is on the screen (%s)" % [code, at])
		m.free()


## The Caribbean (2026-12-24) lies far past the chart's western edge: it is
## moved, at its own scale, into a frame on the empty Atlantic.
func test_the_caribbean_is_a_frame_on_the_empty_atlantic() -> void:
	var frame := MapModel.inset_rect()
	var whole := Rect2(Vector2.ZERO, MapModel.chart_size())
	assert_true(whole.encloses(frame.grow(0.2)), "the frame is on the chart: %s" % str(frame))
	var arlet := MapModel.chart_xy(14.488, -61.085)
	assert_true(frame.grow(-1.5).has_point(arlet), "Martinique is well inside it: %s" % str(arlet))
	var pelee := MapModel.chart_xy(14.809, -61.165)
	assert_true(pelee.y < arlet.y and pelee.x < arlet.x, "north is up in it and east at the right")
	assert_near(MapModel.chart_xy(14.488, -60.085).x - arlet.x, 1.0, "a degree there is as long as a degree here", 1e-4)
	for s: Dictionary in Db.database()["spot"]:
		if float(s["lon"]) > MapModel.BOX[0]:
			assert_true(not frame.grow(0.8).has_point(MapScreen._xy(s)), "%s is not under it" % s["id"])
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://assets/map/chart_distance.png"))
	for x in 15:
		for y in 15:
			var at := frame.position + frame.size * Vector2(x, y) / 14.0
			var open := x == 0 or y == 0 or x == 14 or y == 14
			assert_true(not open or _inland(sheet, at) < 0.0, "its edge cuts no island at %s" % str(at))
	var most := 0.0
	for k in 12:
		most = maxf(most, _inland(sheet, MapModel.chart_xy(14.50 + 0.03 * k, -61.0 - 0.012 * k)))
	assert_true(most > 0.03, "Martinique's land is drawn in it: %.3f degrees from the sea at the most" % most)


func test_every_countrys_key_fits_on_the_screen() -> void:
	var before := TranslationServer.get_locale()
	for lang: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(lang)
		var m := MapScreen.new()
		m.size = Vector2(1280, 720)
		m.open_countries()
		assert_true(m._tabs.get_combined_minimum_size().x <= 1240.0, "%s: %d keys take %.0f px" % [lang, m._tabs.get_child_count(), m._tabs.get_combined_minimum_size().x])
		m.free()
	TranslationServer.set_locale(before)
