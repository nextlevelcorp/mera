extends "res://tests/test_base.gd"
## The bodies that are not a plain fish's (2026-12-24): an eel is a long round
## rope with one fin all round its tail, a shark's tail is nearly all upper lobe.


func test_a_conger_is_long_and_round() -> void:
	var eel := FishModel.of("congre")
	assert_true(FishModel.looks()["species"].has("congre"), "the conger has a look")
	var box := eel.mesh.get_aabb()
	assert_true(box.size.x / box.size.y > 7.0, "long: %.1f times its height with the fins" % (box.size.x / box.size.y))
	var high := eel.half_height(0.4, 1.0) + eel.half_height(0.4, -1.0)
	assert_true(eel.half_width(0.4) * 2.0 > high * 0.8, "and round: %.3f wide, %.3f high" % [eel.half_width(0.4) * 2.0, high])
	assert_true(eel.half_width(0.75) > eel.half_width(0.4) * 0.6, "still thick three quarters of the way back")
	var back: Array = eel.look["dorsal"]
	assert_eq(back.size(), 1, "one fin along the back")
	assert_true(float(back[0][0]) < 0.3 and float(back[0][1]) > 0.97, "from behind the head to the tail")


func test_a_catshark_swims_with_its_upper_lobe() -> void:
	assert_true(FishModel.looks()["species"].has("roussette"), "the catshark has a look")
	var up_down := func(id: String) -> Array:
		var m := FishModel.of(id)
		var v: PackedVector3Array = m.mesh.surface_get_arrays(FishModel.FINS)[Mesh.ARRAY_VERTEX]
		var top := 0.0
		var bottom := 0.0
		for p: Vector3 in v:
			if p.x > m.body + (1.0 - m.body) * 0.6:
				top = maxf(top, p.y)
				bottom = minf(bottom, p.y)
		return [top, -bottom]
	var shark: Array = up_down.call("roussette")
	assert_true(shark[1] < shark[0] * 0.6, "the lower lobe is small: %s" % str(shark))
	var bass: Array = up_down.call("levrek")
	assert_true(bass[1] > bass[0] * 0.8, "a bass has both: %s" % str(bass))
