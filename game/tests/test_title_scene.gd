extends "res://tests/test_base.gd"
## The title's picture (TitleScene) and the camera's way down to the water
## (Arrival), 2026-12-23.


func test_every_home_has_its_picture() -> void:
	for h: Dictionary in Homes.all(Db.constants()):
		var look := String(h["look"])
		assert_true(TitleScene.PLACES.has(look), "%s: its lines and lamps" % look)
		for file: String in ["near_%s", "near_%s_light", "far_%s", "far_%s_light"]:
			assert_true(ResourceLoader.exists(TitleScene.DIR + file % look + ".webp"), "%s: %s" % [look, file])


func test_the_picture_knows_every_hour_and_weather() -> void:
	var k := Db.constants()
	for h: Dictionary in Homes.all(k):
		var now := WorldClock.at(Db.database(), k, Db.record("spot", String(h["spot_id"])), 1766500000.0)
		assert_true(TitleScene.SLOTS.has(String(now["slot"])), "the clock's hour is one of the picture's")
	var keys: Array = (TitleScene.SLOTS["day"] as Dictionary).keys()
	var scene := TitleScene.new()
	for slot: String in TitleScene.SLOTS:
		assert_eq((TitleScene.SLOTS[slot] as Dictionary).keys(), keys, slot + " sets the same light")
		for kind: String in WaterView.SKIES:
			scene.set_sky(slot, kind)
			assert_eq([scene.slot, scene.weather], [slot, kind], "%s, %s" % [slot, kind])
	scene.set_sky("noon", "snow")
	assert_eq([scene.slot, scene.weather], ["dawn", "clear"], "an unknown sky is a clear dawn")
	scene.set_sky("night")
	assert_true(scene.is_dark(), "the words turn light at night")
	scene.set_sky("day")
	assert_true(not scene.is_dark(), "and dark by day")
	assert_eq(scene._dressed, "", "out of sight it holds none of its big layers")
	scene.free()


func test_the_picture_fills_any_screen() -> void:
	for area: Vector2 in [Vector2(1280, 720), Vector2(1558, 720), Vector2(1280, 960), Vector2(376, 150), Vector2(2400, 720)]:
		var c := TitleScene.crop_for(area)
		assert_true(c.position.x >= 0.0 and c.position.y >= 0.0 and c.end.x <= 1.0001 and c.end.y <= 1.0001, "%s stays on the picture" % area)
		assert_near(c.size.x * TitleScene.WIDE / c.size.y, area.x / area.y, "%s is not stretched" % area, 0.001)
		var angler := (TitleScene.FOCUS - c.position.x) / c.size.x
		assert_true(angler > 0.2 and angler < 0.42, "%s: the first angler stands clear of the keys (%.2f)" % [area, angler])
		var horizon := (TitleScene.HORIZON - c.position.y) / c.size.y
		assert_near(horizon, TitleScene.HORIZON, "%s: the horizon stays where it was" % area, 0.001)


func test_cloud_takes_the_colour_out() -> void:
	var c := Color("ffb765")
	var g := TitleScene.greyed(c, 0.88)
	assert_true(g.s < c.s * 0.45, "little of the hue is left")
	assert_eq(TitleScene.greyed(c, 0.0), c, "none is taken under a clear sky")


func test_the_camera_comes_down_to_the_eye() -> void:
	for yaw: float in [0.0, 0.9856]:
		var to := Arrival.path(1.0, yaw)
		assert_true(to.is_equal_approx(Arrival.eye(yaw)), "it ends at the angler's eye")
		var from := Arrival.path(0.0, yaw)
		assert_true(from.origin.y > WaterView.CAM_HEIGHT + 6.0, "it starts high")
		assert_true((from.origin - to.origin).dot(to.basis.z) > 6.0, "and behind them")
		var last := from.origin.y
		for i in range(1, 21):
			var y := Arrival.path(i / 20.0, yaw).origin.y
			assert_true(y <= last + 0.001, "it only comes down")
			last = y


func test_the_arrival_shows_the_player_and_then_the_rod() -> void:
	assert_eq(Arrival.FIGURE, WorldScreen.PLAYER_FIGURE, "the same person as in the street")
	var w := WaterView.new()
	w.set_stage("bridge")
	var a := Arrival.new(w)
	w.add_to_scene(a)
	assert_true(a._figure.visible and not w.rig3d.visible, "from above: the figure, no first-person rod")
	assert_true(not a.step(Arrival.TIME_S * 0.5), "still on the way")
	assert_true(a.step(Arrival.TIME_S), "there")
	assert_true(w.rig3d.visible and not a._figure.visible, "at the eye: the rod, not one's own back")
	assert_eq(w.rig3d.position, Vector3.ZERO, "held where it belongs")
	w.free()
