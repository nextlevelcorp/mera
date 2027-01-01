extends "res://tests/test_base.gd"
## Each place's own skyline (owner, 2026-11-24), from tools/map/build_horizons.py.


func test_every_position_has_a_skyline() -> void:
	for spot: Dictionary in Db.database()["spot"]:
		for pos: Dictionary in spot["positions"]:
			var prof := Horizon.profile(String(pos["id"]))
			assert_true(not prof.is_empty(), "%s has a skyline" % pos["id"])
			if not prof.is_empty():
				assert_eq((prof["elev_mrad"] as Array).size(), 360, "%s: one value per degree" % pos["id"])


func test_vesuvius_stands_east_of_the_naples_piers() -> void:
	var prof := Horizon.profile("napoli_san_vincenzo")
	assert_true(Horizon.elevation(prof, 95.0) > 0.06, "the volcano, 14 km east, stands high (%.3f rad)" % Horizon.elevation(prof, 95.0))
	assert_true(Horizon.elevation(prof, 95.0) > Horizon.elevation(prof, 125.0), "and falls away to its south")


func test_open_sea_has_no_land_on_the_horizon() -> void:
	var prof := Horizon.profile("cascais_pier")
	assert_eq(Horizon.elevation(prof, 180.0), 0.0, "Cascais looks south over the open Atlantic")


func test_the_asian_shore_faces_the_bridge() -> void:
	var prof := Horizon.profile("karakoy_east")
	assert_true(Horizon.elevation(prof, 90.0) > 0.01, "Üsküdar across the Bosphorus")
	assert_eq(int((prof["urban"] as Array)[90]), 1, "and it is town")


func test_the_texture_encodes_the_profile_by_bearing() -> void:
	var prof := Horizon.profile("napoli_san_vincenzo")
	var img := Horizon.image(prof)
	assert_eq(img.get_width(), 360, "a pixel per degree")
	assert_true(absf(img.get_pixel(95, 0).r - Horizon.elevation(prof, 95.0) / Horizon.MAX_RAD) < 0.01, "red is the height")
	assert_eq(Horizon.bearing("E"), deg_to_rad(90.0), "east is 90 degrees")


func test_a_town_thins_out_into_the_woods() -> void:
	var img := Horizon.image(Horizon.profile("karakoy_east"))
	for b in 360:
		assert_true(absf(img.get_pixel(b, 0).g - img.get_pixel((b + 1) % 360, 0).g) < 0.25, "no upright edge at %d" % b)


func test_moda_looks_across_at_the_old_city() -> void:
	var prof := Horizon.profile("moda_inciburnu")
	assert_true(Horizon.elevation(prof, 300.0) > 0.005, "the historic peninsula across the water (%.3f rad)" % Horizon.elevation(prof, 300.0))
	assert_eq(int((prof["urban"] as Array)[300]), 1, "and it is town")


func test_a_near_hill_meets_a_far_range_without_an_upright_edge() -> void:
	# The Gulf of Patras: the profile's distance jumps by tens of km between
	# neighbouring degrees; the texture's haze must not (2026-12-22).
	for id: String in ["patras_beach", "kavala_mole", "trieste_tip"]:
		var prof := Horizon.profile(id)
		var worst := 0.0
		for b in 360:
			if Horizon.elevation(prof, b) > 0.0 and Horizon.elevation(prof, b + 1) > 0.0:
				worst = maxf(worst, absf(Horizon.soft_dist(prof, b) - Horizon.soft_dist(prof, posmod(b + 1, 360))))
		assert_true(worst < 9.0, "%s: at most a slow change per degree (%.1f km)" % [id, worst])


func test_teide_stands_across_the_water_from_la_gomera() -> void:
	var elev: Array = Horizon.profile("gomera_cueva")["elev_mrad"]
	var top := 60
	for b in range(40, 100):
		if float(elev[b]) > float(elev[top]):
			top = b
	assert_true(absi(top - 66) <= 3, "Teide's peak bears 66 degrees from San Sebastián: %d" % top)
	assert_true(float(elev[top]) > 60.0 and float(elev[top]) < 76.0, "3,715 m at 50 km, less the curve of the earth: %.1f mrad" % float(elev[top]))


## Since the player can look round (2027-01-01) the sides of the hills show:
## Sesimbra's fell 73 mrad within one degree, drawn as the side of a box.
func test_no_hill_ends_in_an_upright_wall() -> void:
	for spot: Dictionary in Db.database()["spot"]:
		for pos: Dictionary in spot["positions"]:
			var prof := Horizon.profile(String(pos["id"]))
			if prof.is_empty():
				continue
			var img := Horizon.image(prof)
			var worst := 0.0
			var added := 0.0
			for b in 360:
				var h := img.get_pixel(b, 0).r * Horizon.MAX_RAD
				worst = maxf(worst, absf(h - img.get_pixel(posmod(b + 1, 360), 0).r * Horizon.MAX_RAD))
				added = maxf(added, h - Horizon.elevation(prof, b))
			assert_true(worst < Horizon.SLOPE + 0.001, "%s: the land slopes down (%.3f rad in a degree)" % [pos["id"], worst])
			assert_true(added < 0.001, "%s: and no land is added" % pos["id"])
