extends "res://tests/test_base.gd"
## The water of 2027-01-01: its depth and colour by the place's data, what it
## mirrors, and the motion blur of the cast.


func test_clear_water_shows_deeper_than_murky() -> void:
	var clear := WaterView.fade_of(15.0)
	var murky := WaterView.fade_of(3.0)
	assert_true(clear.y < murky.y, "light goes farther in clear water")
	assert_true(clear.x > clear.y and clear.x > clear.z, "red goes first")
	assert_true(WaterView.fade_of(0.0).is_finite(), "no clarity at all is still a number")


func test_the_bed_follows_the_place() -> void:
	var w := WaterView.new()
	w.set_water([{"distance_m": 5, "depth_m": 2.0}, {"distance_m": 20, "depth_m": 6.0}, {"distance_m": 60, "depth_m": 15.0}], 8.0)
	assert_eq(w.shader_parameter("bed_depth"), Vector3(2.0, 6.0, 15.0), "three depths of the profile")
	assert_eq(w.shader_parameter("bed_at"), Vector2(20.0, 60.0), "and where the last two are")
	w.set_water([{"distance_m": 5, "depth_m": 2.0}], 8.0)
	assert_eq(w.shader_parameter("bed_depth"), Vector3(2.0, 2.0, 2.0), "one depth is a flat bed")
	w.free()


func test_every_place_gives_the_sea_its_water() -> void:
	var w := WaterView.new()
	for spot: Dictionary in Db.database()["spot"]:
		for pos: Dictionary in spot["positions"]:
			w.set_water(pos["depth_profile"], float(spot["typical_clarity"]))
			var d: Vector3 = w.shader_parameter("bed_depth")
			assert_true(d.x > 0.0 and d.y > 0.0 and d.z > 0.0, "%s / %s has water" % [spot["id"], pos["id"]])
	w.free()


func test_the_mirror_camera_stands_under_the_water() -> void:
	var xf := Transform3D(Basis.from_euler(Vector3(-0.2, 0.7, 0.0)), Vector3(0.5, 3.0, 1.0))
	var m := WaterView.mirrored(xf)
	assert_true(m.origin.is_equal_approx(Vector3(0.5, -3.0, 1.0)), "as far below as the eye is above")
	assert_near(m.basis.determinant(), 1.0, "a camera, not an inside-out one")
	# A thing and its mirror image are seen on the same column, upside down.
	var at := Vector3(4.0, 1.5, -9.0)
	var seen := m.affine_inverse() * at
	var image := xf.affine_inverse() * Vector3(at.x, -at.y, at.z)
	assert_true(seen.is_equal_approx(Vector3(image.x, -image.y, image.z)), "the mirror picture is the image upside down")


func test_the_mirror_sees_only_what_is_over_the_water() -> void:
	var w := WaterView.new()
	w.set_stage("quay")
	assert_true(w.fish_world.layers & WaterView.MIRROR_LAYER != 0, "the leaping fish is mirrored")
	assert_true(w.rig3d._blank.layers & WaterView.MIRROR_LAYER == 0, "the player's own rod is not")
	assert_true(w.camera.cull_mask & WaterView.MIRROR_LAYER == 0, "the mirror's sun does not light the view")
	assert_true(not w._mirror_sun.shadow_enabled, "and costs no shadows")
	w.free()


func test_the_mirror_rests_when_there_is_only_sky() -> void:
	var w := WaterView.new()
	w.set_stage("quay")
	assert_true(not w.has_mirror(), "nothing over the water straight out")
	w.set_view_yaw(0.8)
	assert_true(w.has_mirror(), "the neighbours' rods beside")
	w.set_view_yaw(0.0)
	w.splash.burst(Vector3(0.0, 0.0, -6.0), 1.0)
	assert_true(w.has_mirror(), "a splash")
	w.mirrors = false
	assert_true(not w.has_mirror(), "and its switch")
	w.free()


func test_the_wave_picture_is_packed_small() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://assets/water/waves.webp.import"), OK, "it has import settings")
	assert_eq(int(cfg.get_value("params", "compress/mode")), 1, "lossy, a small download")
	assert_true(bool(cfg.get_value("params", "mipmaps/generate")), "mipmaps, or the far water sparkles")


func test_only_fast_moves_blur() -> void:
	assert_near(FishingOverlay.smear_at(2.0), 0.0, "a rod at rest is sharp")
	assert_near(FishingOverlay.smear_at(200.0), 1.0, "a cast leaves its trace")
