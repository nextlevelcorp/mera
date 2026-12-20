extends "res://tests/test_base.gd"
## The angler's own rig (owner, 2026-12-19: the hands, arms, rod and line did
## not look real): hands round the reel seat, the reel under the rod, the
## line through every guide, a smooth outer line, and a vertex budget.


func _posed() -> Rig3D:
	var rod := RodSpring.new()
	for i in 30:
		rod.step(1.0 / 60.0, Vector2(998, 634), -2.1, 500.0, Vector2(0.1, 0.2))
	var rig := AnglerRig.new()
	rig.update(0.016, 6.0, 0.0)
	var r3 := Rig3D.new()
	r3.pose(rig, rod.points(), Vector2(1280, 720))
	return r3


func _vertices(mesh: Mesh) -> int:
	var total := 0
	for s in mesh.get_surface_count():
		total += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total


func test_every_part_of_the_rig_is_built() -> void:
	var parts := {
		"reel body": RigParts.reel_body(Rig3D.SEAT_R), "rotor": RigParts.rotor(), "bail": RigParts.bail(),
		"spool": RigParts.spool(), "handle": RigParts.handle(), "guide": RigParts.guide(7.0, 13.0, 4.0),
	}
	for name: String in parts:
		assert_true(_vertices(parts[name]) > 20, "the %s has a shape" % name)


func test_the_fingers_wrap_under_the_seat_and_the_thumb_lies_on_top() -> void:
	var under := RigParts.round_rod(0.0, 180.0, 10.0)
	assert_true(under.y > 9.9, "180 degrees round the rod is underneath (y is down)")
	var top := RigParts.round_rod(0.0, 0.0, 10.0)
	assert_true(top.y < -9.9, "0 degrees is on top")
	var left := RigParts.round_rod(0.0, 270.0, 10.0)
	assert_true(left.z > 9.9, "270 degrees is on the left, the reel handle's side")
	assert_true(RigParts.HANDLE_Z > 0.0, "the handle turns on the left, for the left hand")


func test_the_reel_hangs_under_the_rod_and_the_hand_holds_the_seat() -> void:
	var r3 := _posed()
	var seat := r3._handle.transform.origin
	var reel := r3._reel.transform * Vector3(0.0, RigParts.BODY_Y, 0.0)
	var cam_down := Vector3.DOWN
	assert_true((reel - seat).dot(cam_down) > 0.0, "the reel's body is below the seat")
	assert_near(r3._reel.transform.origin.distance_to(seat), 0.0, "the reel's foot is on the seat", 1e-4)
	assert_true(r3._hand_l.transform.origin.x < seat.x, "the left hand is on the left, on the handle")
	assert_true(r3._hand_r.transform.origin.distance_to(seat) < 60.0 * r3._handle.transform.basis.x.length(), "the right hand is at the seat")
	r3.free()


func test_the_line_runs_from_the_spool_through_every_guide_to_the_tip() -> void:
	var r3 := _posed()
	var pts := r3._line_pts
	assert_eq(pts.size(), Rig3D.GUIDE_SIZES.size() + 2, "spool, each guide, tip")
	for i in Rig3D.GUIDE_SIZES.size():
		var size: Array = Rig3D.GUIDE_SIZES[i]
		var centre := r3._guides[i].transform * Vector3(0.0, float(size[1]), 0.0)
		var ring := float(size[0]) * r3._guides[i].transform.basis.x.length()
		assert_true(pts[i + 1].distance_to(centre) < ring, "the line passes inside guide %d's ring" % i)
	r3.free()


func test_the_rod_leans_in_from_the_lower_right() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "lrf", {"slot": "day", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	scr.setup("")
	scr._overlay.size = Vector2(1280, 720)
	for i in 20:
		scr._step_rod_and_line(1.0 / 60.0)
	var pts := scr._rod.points()
	assert_true(pts[0].x > pts[pts.size() - 1].x, "the butt is right of the tip: the rod points out over the water")
	assert_true(pts[0].x > 1280.0 * 0.65, "the hands sit at the lower right")
	scr.free()


func test_the_outer_line_is_drawn_as_a_smooth_curve_through_the_rope() -> void:
	var rope := PackedVector2Array([Vector2(0, 0), Vector2(10, 4), Vector2(20, 6), Vector2(30, 5)])
	var curve := FishingOverlay.smooth_rope(rope, 4)
	assert_eq(curve.size(), 13, "four pieces per span")
	for i in rope.size():
		assert_near(curve[i * 4].distance_to(rope[i]), 0.0, "it passes through rope point %d" % i, 1e-4)
	var short := PackedVector2Array([Vector2(0, 0), Vector2(1, 1)])
	assert_eq(FishingOverlay.smooth_rope(short, 4), short, "two points stay a straight line")


func test_the_rig_stays_within_its_vertex_budget() -> void:
	var r3 := _posed()
	var total := 0
	var stack: Array[Node] = [r3]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			total += _vertices((n as MeshInstance3D).mesh)
		stack.append_array(n.get_children())
	# A mid-range phone draws this every frame next to the sea; the old rig
	# was about 3,000 vertices.
	assert_true(total < 16000, "the rig has %d vertices, under 16,000" % total)
	r3.free()
