extends "res://tests/test_base.gd"
## Boats passing out on the water, and things too thin to draw far away.


func test_boats_keep_beyond_every_cast_and_the_shoals() -> void:
	for kind: String in SeaTraffic.KINDS:
		assert_true((SeaTraffic.KINDS[kind]["lane"] as Vector2).x > ShoalField.FAR_Z + 30.0, "%s passes beyond the shoals" % kind)
	var t := SeaTraffic.new(5, "day", "clear", 2.0, 2.0)
	for i in 4000:
		t.update(0.5)
		for b: Dictionary in t.boats:
			if float(b["z"]) < 90.0 or absf(float(b["x"])) > SeaTraffic.TURN_AT * float(b["z"]) + 10.0:
				assert_true(false, "%s left its lane: %s" % [b["kind"], b])
				return
	assert_true(t.boats.size() > 0, "there are boats")


func test_who_sails_depends_on_the_hour_the_weather_and_the_place() -> void:
	assert_true("sail" in SeaTraffic.kinds_at("day", "clear", 0.0, 0.0), "a sail by day")
	assert_true(not "sail" in SeaTraffic.kinds_at("night", "clear", 0.0, 0.0), "none at night")
	assert_true("fisher" in SeaTraffic.kinds_at("night", "clear", 0.0, 0.0), "the fishing boat works at night")
	assert_eq(SeaTraffic.kinds_at("day", "gale", 2.0, 2.0).size(), 0, "all stay in harbour in a gale")
	assert_eq(SeaTraffic.kinds_at("day", "fog", 2.0, 2.0).size(), 0, "and in fog")
	assert_true("ferry" in SeaTraffic.kinds_at("day", "clear", 2.0, 2.0), "a ferry where a town is across the water")
	assert_true(not "ferry" in SeaTraffic.kinds_at("day", "clear", 0.0, 0.0), "none to nowhere")
	assert_true("ship" in SeaTraffic.kinds_at("day", "clear", 0.0, 0.0), "a ship on the open sea")
	assert_true(not "ship" in SeaTraffic.kinds_at("day", "clear", 0.0, 2.0), "none in a narrow water")


func test_the_same_seed_gives_the_same_boats() -> void:
	assert_eq(str(SeaTraffic.new(9, "day", "clear", 2.0, 2.0).boats), str(SeaTraffic.new(9, "day", "clear", 2.0, 2.0).boats), "seeded")


func test_no_boat_starts_in_front_of_another() -> void:
	for s in 60:
		var boats := SeaTraffic.new(s, "day", "clear", 2.0, 2.0).boats
		for i in boats.size():
			for j in i:
				var apart := absf(float(boats[i]["x"]) / float(boats[i]["z"]) - float(boats[j]["x"]) / float(boats[j]["z"]))
				assert_true(apart > 0.1, "seed %d: %s and %s stand apart" % [s, boats[i]["kind"], boats[j]["kind"]])


func test_what_lies_across_the_water() -> void:
	var galata := Horizon.ahead(Horizon.profile("karakoy_east"), "E")
	assert_true(galata.x > 0.0 and galata.x < 6.0, "Üsküdar is a town a short ferry away (%.1f km)" % galata.x)
	var open := Horizon.ahead(Horizon.profile("cascais_pier"), "S")
	assert_true(open.y > 30.0, "Cascais looks at the open Atlantic, with a cape far to one side (%.1f km)" % open.y)
	assert_eq(Horizon.ahead({}, "S"), Vector2.ZERO, "and a place without a skyline too")


## The neighbours' rods were drawn as dashes: thinner than a pixel.
func test_a_far_rod_is_never_thinner_than_a_pixel() -> void:
	assert_eq(Stage3D.thick(0.008, 1.0), 1.0, "near, it has its own thickness")
	var per_px := WaterView.FOV / 720.0
	for dist: float in [3.0, 6.0, 15.0]:
		assert_true(2.0 * 0.002 * Stage3D.thick(0.002, dist) >= per_px * dist, "the tip at %d m is a pixel wide" % int(dist))


func test_every_kind_of_boat_has_a_model_of_its_length() -> void:
	for kind: String in SeaTraffic.KINDS:
		var box := Traffic3D.model(kind).get_aabb()
		assert_true(absf(box.size.x - float(SeaTraffic.KINDS[kind]["length"])) < 1.5, "%s is %.1f m long" % [kind, box.size.x])
		assert_true(box.position.y < 0.0 and box.end.y > 1.5, "%s floats in the water" % kind)
