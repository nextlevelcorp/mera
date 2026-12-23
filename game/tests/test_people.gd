extends "res://tests/test_base.gd"
## The shore's people (Person3D, tools/people/build_people.py).


func test_every_rail_figure_is_a_whole_person() -> void:
	for f: String in Stage3D.FIGURES:
		var person := Person3D.make(f)
		assert_eq(person.skeleton.get_bone_count(), 21, "%s has a skeleton with two grips" % f)
		var mesh: MeshInstance3D = person.find_children("*", "MeshInstance3D", true, false)[0]
		assert_eq(mesh.mesh.get_surface_count(), 2, "%s: skin and cloth, then hair" % f)
		var tall := mesh.get_aabb().size.y
		assert_true(tall > 1.55 and tall < 1.90, "%s is %.2f m tall" % [f, tall])
		assert_true(mesh.get_surface_override_material(1).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "the hair is cut out")
		person.free()


func test_a_hand_goes_where_the_rod_is() -> void:
	# A skeleton outside the scene tree is posed once, so each point has its own person.
	for at: Vector3 in [Vector3(-0.04, 1.02, 0.30), Vector3(-0.20, 1.44, 0.14), Vector3(0.05, 1.10, 0.34)]:
		var person := Person3D.make("male-a")
		person.pose_body(0.05, 0.1, Vector2.ZERO, 0.0)
		person.pose_hand("R", at, Vector3(0.1, 0.4, 0.9))
		var hand := person.hand_at("R")
		assert_true(hand.distance_to(at) < 0.03, "the right hand holds %s (%s)" % [at, hand])
		person.free()
	# Out of reach: the arm stretches towards it and stays whole.
	var far := Person3D.make("male-a")
	far.pose_hand("L", Vector3(3.0, 1.2, 0.0), Vector3.FORWARD)
	assert_true(far.hand_at("L").x < 1.1, "an arm does not grow")
	far.free()


func test_neighbours_hold_their_rods_in_every_state() -> void:
	for kind: String in ["bridge", "quay"]:
		var stage := Stage3D.make(kind)
		stage.build()
		stage.set_light(0.0)
		var people: Array[Dictionary] = []
		for q: Dictionary in [{}, {"bend": 0.9}, {"raise": 1.0}, {"swing": 1.0}]:
			var p := {"bend": 0.05, "kick": 0.0, "bob": 0.0, "raise": 0.0, "lay": 0.0, "swing": 0.0}
			p.merge(q, true)
			people.append(p)
		stage.pose(people, 1.0)
		for i in 4:
			var handle: MeshInstance3D = stage._rods[i][Stage3D.BLANK]
			var hand: Vector3 = (stage._people[i].get_node("Figure") as Person3D).hand_at("R")
			var local := handle.transform.affine_inverse() * hand
			assert_true(absf(local.y) < 0.52 and Vector2(local.x, local.z).length() < 0.05, "%s: neighbour %d holds the handle (%s)" % [kind, i, local])
		stage.free()


func test_a_cast_goes_back_then_forward_and_ends_fishing() -> void:
	assert_eq(NeighborAnglers.swing_at(0.0), 0.0, "a cast starts from fishing")
	assert_true(NeighborAnglers.swing_at(0.42) > 0.98, "over the shoulder")
	assert_true(NeighborAnglers.swing_at(NeighborAnglers.CAST_AT) < -0.55, "thrown forward")
	assert_true(absf(NeighborAnglers.swing_at(1.0)) < 0.001, "and back to fishing")
