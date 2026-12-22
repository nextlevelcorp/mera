extends "res://tests/test_base.gd"
## The night harbour's light (owner, 2026-12-22): navy instead of black, a cool
## moon, a hemisphere fill, and exposure and bloom of its own.


func _view(slot: String, light: float) -> WaterView:
	var view := WaterView.new()
	view.set_conditions(slot, 0.3, 0.6, light)
	return view


func test_every_slot_has_its_own_exposure_and_bloom() -> void:
	for slot: String in WorldClock.SLOTS:
		var view := _view(slot, 0.5)
		assert_true(absf(view._env.tonemap_exposure - float(WaterView.EXPOSURE[slot])) < 0.001, "%s: exposure" % slot)
		assert_true(absf(view._env.glow_hdr_threshold - float(WaterView.BLOOM[slot][0])) < 0.001, "%s: bloom starts at its own brightness" % slot)
		assert_true(absf(view._env.glow_intensity - float(WaterView.BLOOM[slot][1])) < 0.001, "%s: bloom strength" % slot)
		view.free()


func test_the_night_sky_is_navy_not_black() -> void:
	for c: Color in WaterView.PALETTES["night"]:
		assert_true(c.b > c.r and c.b > 0.15, "blue and above black (%s)" % c)


func test_the_moon_is_cool_and_low() -> void:
	var night := _view("night", 0.05)
	var day := _view("day", 1.0)
	assert_true(night._sun.light_color.b > night._sun.light_color.r, "silver blue")
	assert_true(night._sun.light_energy < 0.5 * day._sun.light_energy, "and far weaker than the sun")
	night.free()
	day.free()


func test_the_hemisphere_fill_is_only_at_night() -> void:
	var view := _view("night", 0.05)
	assert_eq(view._sky.get_shader_parameter("fill"), 0.55, "the night has its fill")
	assert_true((view._sky.get_shader_parameter("fill_sky") as Color).is_equal_approx(Color.html("284066")), "cool from above")
	assert_true((view._sky.get_shader_parameter("fill_ground") as Color).is_equal_approx(Color.html("0b1018")), "dark from below")
	view.set_conditions("day", 0.3, 0.6, 1.0)
	assert_eq(view._sky.get_shader_parameter("fill"), 0.0, "the day needs none")
	assert_eq(view.shader_parameter("moon_sheen"), 0.0, "nor the moon's path")
	view.free()
