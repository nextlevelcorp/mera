extends "res://tests/test_base.gd"
## The rocky shore in the fishing view (Rocks3D): the positions that stand on
## natural rock or rock armour show rocks, not a quay; the boulders make a
## broken edge with their feet in the sea; the rocks follow the sea's waves;
## spray bursts more often and higher in a rough sea; the landing looks down
## the rocks.


func test_a_shore_position_on_rock_stands_on_the_rocks_stage() -> void:
	var rocks := 0
	for spot: Dictionary in Db.database()["spot"]:
		for p: Dictionary in spot["positions"]:
			var stage := String(p.get("stage", ""))
			if not stage in ["quay", "rocks"]:
				continue   # a bridge, a beach or a boat
			var on_rock := false
			for tag: String in p.get("structure_tags", []):
				on_rock = on_rock or tag.to_lower().contains("rock")
			assert_eq(stage == "rocks", on_rock, "%s %s" % [p["id"], "stands on the rocks" if on_rock else "stays a quay"])
			rocks += 1 if stage == "rocks" else 0
	assert_eq(rocks, 14, "fourteen places on the rocks")
	assert_eq(String(Db.record("spot", "sesimbra_port")["positions"][2].get("stage", "")), "rocks", "Sesimbra's rocks among them")


func test_the_boulders_make_a_broken_edge_with_their_feet_in_the_sea() -> void:
	var sea_y := -Stage3D.DECK_Y   # the sea at rest, in the stage's frame
	var placed := Rocks3D.layout()
	var total := 0
	var edge := 0
	var awash := 0
	var shelf := 0
	for shape: Array in placed:
		total += shape.size()
		for t: Transform3D in shape:
			var h := t.basis.get_scale().y
			var top := t.origin.y + Rocks3D.TOP * h
			var foot := t.origin.y - Rocks3D.FOOT * h
			if t.origin.z >= 0.0 and t.origin.z <= 0.6:
				edge += 1
				assert_true(top > sea_y and top < 0.0, "an edge boulder stands out of the sea, below the shelf (top %.2f)" % top)
				assert_true(foot < sea_y, "with its foot in the sea (%.2f)" % foot)
			elif t.origin.z > 1.0:
				awash += 1
				assert_true(absf(top - sea_y) < 0.2, "a rock further out is awash (top %.2f)" % top)
				assert_true(absf(t.origin.x) > Rocks3D.LANE, "but none in the angler's lane (x %.1f)" % t.origin.x)
			else:
				shelf += 1
				assert_true(absf(top) < 0.1, "the shelf's rocks are about level with the deck (top %.2f)" % top)
	assert_true(edge > 80 and awash > 15 and shelf > 100, "an edge, rocks awash and a shelf (%d, %d, %d)" % [edge, awash, shelf])
	assert_eq(str(Rocks3D.layout()), str(placed), "laid out the same every time")
	var stage := Stage3D.make("rocks")
	assert_true(stage is Rocks3D and stage.kind == "rocks", "made by kind")
	var shapes := 0
	var drawn := 0
	for child: Node in stage.get_children():
		if child is MultiMeshInstance3D:
			shapes += 1
			drawn += (child as MultiMeshInstance3D).multimesh.instance_count
	assert_eq(shapes, Rocks3D.SHAPES, "a few boulder shapes, each drawn many times")
	assert_eq(drawn, total, "every boulder drawn")
	var b := Rocks3D.boulder_mesh(3).get_aabb()
	assert_true(b.size.x > 0.7 and b.size.x < 1.4 and b.end.y <= Rocks3D.TOP + 0.001, "a boulder is about a metre across with a flattened top")
	assert_true(Rocks3D.boulder_mesh(3).get_aabb() == b and Rocks3D.boulder_mesh(4).get_aabb() != b, "the same seed gives the same stone, another seed another")
	stage.free()


func test_the_rocks_follow_the_seas_waves() -> void:
	# rocks.gdshader repeats the sea's wave sum (sea.gdshader, vertex()) to lay
	# its wet band and foam: the same wavelengths, amplitudes, fade and wind.
	var sea := FileAccess.get_file_as_string("res://ui/sea/sea.gdshader")
	var rock := FileAccess.get_file_as_string("res://ui/sea/rocks.gdshader")
	for part: String in ["(0.04 + 0.26 * chop) * fade", "smoothstep(40.0, 220.0", "vec2(0.3, -1.0)",
			"wd, 9.0, amp", "wd + side * 0.45, 5.3, amp * 0.55", "wd - side * 0.6, 3.1, amp * 0.33", "wd + side * 1.3, 1.7, amp * 0.18"]:
		assert_true(sea.contains(part) and rock.contains(part), "both shaders have %s" % part)
	var w := WaterView.new()
	w.set_conditions("day", 0.8, 0.5, 1.0)
	w.set_stage("rocks")
	var mat := (w.stage as Rocks3D)._rock_mat as ShaderMaterial
	assert_true(mat != null, "the rocks use the rock shader")
	assert_near(float(mat.get_shader_parameter("chop")), 0.8, "with the sea's chop when they arrive", 1e-6)
	w.set_conditions("day", 0.2, 0.5, 1.0)
	assert_near(float(mat.get_shader_parameter("chop")), 0.2, "and when it changes", 1e-6)
	w.free()


func test_spray_bursts_more_often_and_higher_in_a_rough_sea() -> void:
	for roll: float in [0.0, 0.5, 1.0]:
		assert_true(Rocks3D.burst_gap(1.0, roll) < Rocks3D.burst_gap(0.0, roll), "rough seas break on the rocks more often (roll %.1f)" % roll)
		assert_true(Rocks3D.burst_gap(0.0, roll) >= 4.0 and Rocks3D.burst_gap(1.0, roll) >= 1.5, "but not every moment")
	assert_true(Rocks3D.burst_speed(1.0) > Rocks3D.burst_speed(0.0), "and throw the spray higher")
	var stage := Rocks3D.new()
	stage.set_sea(1.0)
	var burst := false
	for i in 300:
		stage._process(0.05)
		for p: CPUParticles3D in stage._spray:
			burst = burst or p.emitting
	assert_true(burst, "within 15 s of a rough sea, a wave throws spray")
	stage.free()


func test_a_fish_is_lifted_up_the_rocks_as_high_as_a_quay() -> void:
	var k := Db.constants()
	assert_eq(FightSim.lift_height(k, {"stage": "rocks"}), FightSim.lift_height(k, {"stage": "quay"}), "up the rocks as up a quay's edge")
	var view := LandingView.new()
	view.open("sargoz", 30.0, 1.5, "rocks")
	assert_true(view.rocks and view.quay and not view.beach, "the landing looks down a low rocky edge")
	view.open("sargoz", 30.0, 1.5, "quay")
	assert_true(not view.rocks, "and a quay is not rocks")
	view.free()


func test_rock_armour_is_laid_from_angular_blocks() -> void:
	var armour: Array[String] = []
	for spot: Dictionary in Db.database()["spot"]:
		for p: Dictionary in spot["positions"]:
			if String(p.get("stage", "")) == "rocks" and Rocks3D.look_for(p.get("structure_tags", [])) == Rocks3D.ARMOUR:
				armour.append(String(p["id"]))
	armour.sort()
	assert_eq(armour, ["genova_scogliera", "sarayburnu_marmara", "sarayburnu_tip"] as Array[String], "the armour, the apron and the rubble")
	assert_eq(Rocks3D.look_for(["rocks", "cliffs"]), "", "natural rock keeps its boulders")
	var stage := Stage3D.make("rocks", Rocks3D.ARMOUR)
	assert_eq(stage.look, Rocks3D.ARMOUR, "make() passes the look on")
	assert_eq(Stage3D.make("rocks").look, "", "no look, natural rock")
	var block := Rocks3D.block_mesh(1)
	var tris := block.surface_get_array_len(0) / 3
	assert_true(tris >= 40 and tris <= 60, "a block of flat facets (%d triangles)" % tris)
	assert_true(block.surface_get_array_index_len(0) <= 0, "no shared corners: hard edges")
	var box := block.get_aabb()
	assert_true(box.position.y >= -Rocks3D.FOOT - 0.001 and box.end.y <= Rocks3D.TOP + 0.001, "fits the boulder's height")
	var tipped := 0.0
	for t: Transform3D in Rocks3D.layout(true)[0]:
		tipped = maxf(tipped, t.basis.y.normalized().angle_to(Vector3.UP))
	assert_true(tipped > 0.2, "armour blocks lie tipped every way (%.2f rad)" % tipped)
	var water := WaterView.new()
	water.set_stage("rocks", Rocks3D.ARMOUR)
	var first := water.stage
	water.set_stage("rocks", "")
	assert_true(water.stage != first and water.stage.look == "", "a new look rebuilds the stage")
	water.free()
	stage.free()


func test_a_lantern_lights_the_rocks_at_night() -> void:
	var stage := Rocks3D.new()
	var near: OmniLight3D = null
	for child: Node in stage.get_children():
		if child is OmniLight3D and child.position.distance_to(stage.near_at) < 0.01:
			near = child
	assert_true(near != null, "a light in the lantern")
	if near != null:
		assert_true(near.position.distance_to(Rocks3D.LANTERN_AT) < 0.5, "the light sits in the lantern on the rocks")
		assert_true(absf(near.position.x) < 2.0, "beside the angler")
		stage.set_light(0.1)
		assert_true(near.light_energy > 3.0, "lit at night (%.1f)" % near.light_energy)
		stage.set_light(1.0)
		assert_true(near.light_energy < 0.1, "dark by day")
	stage.free()
