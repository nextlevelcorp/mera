extends "res://tests/test_base.gd"
## The angler's jointed hands (owner, 2026-12-20: the hands and their
## motions should look real): a skinned hand that bends at its joints, holds
## the rod and the reel's knob without passing into them, and moves with the
## cast and the fight.


func _hand(side: int) -> Hand3D:
	return Hand3D.new(side, StandardMaterial3D.new())


func _rod_points() -> PackedVector2Array:
	var rod := RodSpring.new()
	for i in 30:
		rod.step(1.0 / 60.0, Vector2(998, 634), -2.1, 500.0, Vector2(0.1, 0.2))
	return rod.points()


func test_a_hand_has_sixteen_bones_and_each_skin_point_weighs_one() -> void:
	var h := _hand(1)
	assert_eq(h.skeleton.get_bone_count(), 16, "the palm, three bones per finger and three for the thumb")
	var arrays := h.mesh_instance.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert_true(verts.size() > 500, "the hand has a shape")
	var worst := 0.0
	for i in verts.size():
		var sum := 0.0
		for k in 4:
			sum += weights[i * 4 + k]
			assert_true(bones[i * 4 + k] >= 0 and bones[i * 4 + k] < 16, "every weight names a bone")
		worst = maxf(worst, absf(sum - 1.0))
	assert_near(worst, 0.0, "every skin point's weights add up to one", 1e-4)
	h.free()


func test_at_rest_the_skin_stays_where_it_was_made() -> void:
	var h := _hand(-1)
	var verts: PackedVector3Array = h.mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var now := h.skinned_points()
	var worst := 0.0
	for i in verts.size():
		worst = maxf(worst, verts[i].distance_to(now[i]))
	assert_near(worst, 0.0, "the unbent hand is the mesh as built", 1e-2)
	h.free()


func test_a_posed_finger_keeps_its_bone_lengths_and_reaches_its_points() -> void:
	var h := _hand(1)
	for c in 5:
		var pts := h.points_for(c, Vector4(0.1, 0.6, 0.9, 0.6))
		var lengths := h.lengths_of(c)
		for k in 3:
			assert_near(pts[k].distance_to(pts[k + 1]), float(lengths[k]), "bone %d of chain %d keeps its length" % [k, c], 1e-4)
		h.pose_points(c, pts)
		var ids := Hand3D.bones_of(c)
		for k in 3:
			var at := h.skeleton.get_bone_global_pose(ids[k]).origin
			assert_true(at.distance_to(pts[k]) < 1e-3, "joint %d of chain %d is where it was asked" % [k, c])
		var tip := h.skeleton.get_bone_global_pose(ids[2]) * Vector3(0.0, float(lengths[2]), 0.0)
		assert_true(tip.distance_to(pts[3]) < 1e-3, "the tip of chain %d is where it was asked" % c)
	h.free()


func test_fingers_bend_towards_the_palm() -> void:
	var h := _hand(1)
	var straight := h.points_for(Hand3D.MIDDLE, Vector4.ZERO)
	var bent := h.points_for(Hand3D.MIDDLE, Vector4(0.0, 0.8, 1.0, 0.7))
	assert_true(bent[3].z < straight[3].z - 10.0, "a curled finger's tip goes to the palm's side (-z)")
	assert_true(bent[3].y < straight[3].y, "and back towards the wrist")
	h.free()


func test_the_rod_hand_wraps_the_seat_without_passing_into_it() -> void:
	var r3 := Rig3D.new()
	var h := r3._hand_r
	for c in 4:
		h.pose_angles(c, r3._rod_a[c])
	h.pose_points(Hand3D.THUMB_ID, r3._thumb_rod)
	var inside := 0
	var wrapped := 0
	for p in h.skinned_points():
		var s := r3._grip_r * p
		var rho := Vector2(s.y, s.z).length()
		if s.x > -20.0 and s.x < 20.0:
			if rho < Rig3D.SEAT_R - 0.5:
				inside += 1
			if rho < Rig3D.SEAT_R + 6.0:
				wrapped += 1
	assert_eq(inside, 0, "no skin point lies inside the reel seat")
	assert_true(wrapped > 200, "the fingers lie close round the seat (%d points within 6 units)" % wrapped)
	var thumb_tip := r3._grip_r * r3._thumb_rod[3]
	assert_true(thumb_tip.y < 0.0, "the thumb lies along the top of the rod (y is down)")
	assert_true(thumb_tip.x > 10.0, "and points up the rod, towards its tip")
	r3.free()


func test_the_reel_hand_holds_the_knob_without_passing_into_it() -> void:
	var r3 := Rig3D.new()
	var h := r3._hand_l
	for c in 4:
		h.pose_angles(c, r3._knob_a[c])
	h.pose_points(Hand3D.THUMB_ID, r3._thumb_knob)
	var inside := 0
	for p in h.skinned_points():
		var k := r3._grip_knob * p
		if k.z > 0.0 and k.z < RigParts.KNOB_LEN and Vector2(k.x, k.y).length() < Rig3D.KNOB_R - 0.5:
			inside += 1
	assert_eq(inside, 0, "no skin point lies inside the knob")
	var index_tip := r3._grip_knob * h.points_for(Hand3D.INDEX, r3._knob_a[Hand3D.INDEX])[3]
	assert_true(Vector2(index_tip.x, index_tip.y).length() < Rig3D.KNOB_R + 12.0, "the index curls round the knob")
	r3.free()


func test_the_index_finger_picks_up_the_line_for_the_cast() -> void:
	var rig := AnglerRig.new()
	rig.charging = true
	for i in 30:
		rig.update(1.0 / 60.0, 0.0, 0.0)
	assert_near(rig.index_hold, 1.0, "drawing the cast back, the index holds the line within half a second")
	var r3 := Rig3D.new()
	r3.pose(rig, _rod_points(), Vector2(1280, 720))
	var tip := r3._grip_r * r3._index_tip
	assert_true(tip.distance_to(Rig3D.LINE_HOLD) < 1.0, "the fingertip is on the line under the rod (%.1f away)" % tip.distance_to(Rig3D.LINE_HOLD))
	assert_eq(r3._line_pts.size(), Rig3D.GUIDE_SIZES.size() + 3, "the line runs from the spool over the fingertip")
	r3.free()


func test_the_index_lets_the_line_go_with_a_flick_as_the_lure_flies() -> void:
	var rig := AnglerRig.new()
	rig.charging = true
	for i in 30:
		rig.update(1.0 / 60.0, 0.0, 0.0)
	rig.charging = false
	rig.flying = true
	rig.update(1.0 / 60.0, 0.0, 0.0)
	assert_true(rig.flick > 0.9, "the release starts the flick")
	for i in 30:
		rig.update(1.0 / 60.0, 0.0, 0.0)
	assert_near(rig.index_hold, 0.0, "the line is let go within half a second")
	assert_near(rig.flick, 0.0, "the flick has faded")
	rig.update(1.0 / 60.0, 0.0, 0.0)
	assert_near(rig.flick, 0.0, "staying in the air does not flick again")


func test_the_grip_tightens_with_the_line_tension() -> void:
	assert_near(AnglerRig.grip_squeeze(0.0), 0.0, "a slack line, a light hold")
	assert_near(AnglerRig.grip_squeeze(1.0), 1.0, "near breaking, a full grip")
	assert_near(AnglerRig.grip_squeeze(2.0), 1.0, "it holds at the full grip")
	var last := -1.0
	for i in 11:
		var g := AnglerRig.grip_squeeze(i / 10.0)
		assert_true(g > last, "the grip only tightens as the tension rises")
		last = g
	var rig := AnglerRig.new()
	rig.tension = 0.8
	for i in 60:
		rig.update(1.0 / 60.0, 0.0, 0.0)
	assert_near(rig.squeeze, AnglerRig.grip_squeeze(0.8), "the hand settles on the grip for the tension", 1e-3)


func test_the_index_taps_only_while_the_angler_waits_calmly() -> void:
	assert_near(AnglerRig.idle_tap(AnglerRig.TAP_S * 0.5), 1.0, "mid-tap the finger is fully up", 1e-3)
	assert_near(AnglerRig.idle_tap(AnglerRig.TAP_S + 0.1), 0.0, "between taps it rests")
	assert_near(AnglerRig.idle_tap(AnglerRig.TAP_EVERY + AnglerRig.TAP_S * 0.5), 1.0, "it taps again a while later", 1e-3)
	var calm := AnglerRig.new()
	var tense := AnglerRig.new()
	tense.tension = 0.4
	var calm_peak := 0.0
	var tense_peak := 0.0
	for i in 60:
		calm.update(1.0 / 60.0, 0.0, 0.0)
		tense.update(1.0 / 60.0, 0.0, 0.0)
		calm_peak = maxf(calm_peak, calm.fidget)
		tense_peak = maxf(tense_peak, tense.fidget)
	assert_true(calm_peak > 0.5, "waiting, the index taps the rod")
	assert_near(tense_peak, 0.0, "with a fish on, it does not")


func test_the_reel_hand_goes_knob_bail_butt_for_the_cast() -> void:
	assert_near(AnglerRig.knob_to_bail(0.0), 0.0, "at rest the hand is on the knob")
	assert_near(AnglerRig.knob_to_bail(0.5), 1.0, "half way it has reached the bail")
	assert_near(AnglerRig.bail_to_butt(0.5), 0.0, "and not yet gone down to the butt")
	assert_near(AnglerRig.bail_to_butt(1.0), 1.0, "for the cast it holds the butt")
	assert_true(not AnglerRig.bail_shown(0.4), "the bail stays shut until the hand reaches it")
	assert_true(AnglerRig.bail_shown(0.5), "and is open once it has")


func test_the_skin_carries_its_rest_shape_for_the_relief() -> void:
	for side: int in [1, -1]:
		var h := _hand(side)
		var arrays := h.mesh_instance.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var off := 0
		for i in verts.size():
			if Vector3(uv[i].x, uv[i].y, uv2[i].x).distance_to(verts[i]) > 0.01 or uv2[i].y < 0.0 or uv2[i].y > 1.001:
				off += 1
		assert_eq(off, 0, "every skin point knows where it lies on the open hand")
		h.free()


func test_the_rig_wears_skin_cloth_and_lacquer() -> void:
	var r3 := Rig3D.new()
	var skin := r3._hand_r.mesh_instance.material_override as ShaderMaterial
	assert_true(skin != null and skin.get_shader_parameter("skin_map") == SeaMaps.skin(), "the hands wear the skin shader and its map")
	assert_true(r3._hand_l.mesh_instance.material_override == skin, "both hands share it")
	var sleeve := r3._arm_r.material_override as StandardMaterial3D
	assert_true(sleeve.roughness >= 0.85 and sleeve.normal_texture == SeaMaps.weave(), "the sleeve is matt woven cloth")
	assert_true(not sleeve.uv1_world_triplanar, "the weave stays on the sleeve as the arm moves")
	assert_true(r3._blank_mat.clearcoat_enabled, "the rod is lacquered")
	var lacquer := Vector3(r3._blank_mat.roughness, r3._blank_mat.clearcoat, r3._blank_mat.clearcoat_roughness)
	assert_true(lacquer.is_equal_approx(Vector3(0.22, 0.85, 0.15)), "with the owner's values %s" % lacquer)
	r3.set_look(Color(0.4, 0.1, 0.1), 10, 3000)
	assert_true(r3._blank_mat.clearcoat_enabled, "and stays so in another colour")
	r3.free()


func test_the_wrist_sways_a_little_at_two_paces() -> void:
	var most := Vector3.ZERO
	for i in 2000:
		most = most.max(AnglerRig.wrist_sway(i * 0.02).abs())
	assert_true(most.x <= 0.6 and most.y <= 0.6, "under a pixel at the hand")
	assert_true(most.z > 0.003 and most.z < 0.006, "a third of a degree at the rod at most (%.4f rad)" % most.z)
	# One breath later the slow part is back where it was; the wrist's is not.
	var breath := 1.0 / AnglerRig.BREATH_HZ
	var apart := 0.0
	for i in 50:
		apart = maxf(apart, absf(AnglerRig.wrist_sway(i * 0.05).z - AnglerRig.wrist_sway(i * 0.05 + breath).z))
	assert_true(apart > 0.001 and apart <= 2.0 * AnglerRig.WRIST_TILT + 0.0001, "the wrist keeps its own pace over the breath")
