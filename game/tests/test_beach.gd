extends "res://tests/test_base.gd"
## A beach (owner, 2026-11-24): at least one place where the angler stands on
## sand, and a fish is drawn up out of the wash rather than lifted up a wall.


func _beach_fight(seed_value: int) -> FightSim:
	var ctx := FightSetup.build(Db.database(), "levrek", "spin", "patras_beach", 0.5, {"slot": "dawn", "month": 10, "wind_dir": "NE", "wind_ms": 3})
	var f := FightSim.new(ctx, Db.constants(), 0.9, seed_value)
	f.in_landing = true
	f.landing_q = 1.0
	f.weight_kg = f.b_eff * 0.75
	return f


func test_maro_and_patras_have_a_beach() -> void:
	var beaches: Array[String] = []
	for spot: Dictionary in Db.database()["spot"]:
		for pos: Dictionary in spot["positions"]:
			if String(pos.get("stage", "")) == "beach":
				beaches.append(String(pos["id"]))
	assert_true(beaches.has("maro_beach") and beaches.has("patras_beach"), "beach positions: %s" % str(beaches))


func test_a_beach_is_drawn_up_the_sand_not_lifted() -> void:
	var k := Db.constants()
	assert_eq(FightSim.lift_height(k, {"stage": "beach"}), float(k["LIFT_HEIGHT_BEACH_M"]), "metres of sand")
	var f := _beach_fight(1)
	assert_eq(f.weight_share, float(k["BEACH_WEIGHT_SHARE"]), "the wash and the sand carry most of it")
	var s := f.step({"reel": 0.0, "rod": 0.0, "drag_kg": 1.0})
	assert_true(float(s["tension_kg"]) < f.weight_kg * 0.5, "far less than its weight on the line (%.2f of %.2f kg)" % [float(s["tension_kg"]), f.weight_kg])


func test_a_fish_that_would_part_the_line_up_a_wall_comes_up_a_beach() -> void:
	for seed_value in 20:
		var f := _beach_fight(seed_value)
		while not f.is_over() and f.time_s < 60.0:
			f.step({"reel": 1.0, "rod": 0.0, "drag_kg": 1.0})
		assert_eq(f.outcome, FightSim.OUTCOME_LANDED, "75 %% of the line's strength, reeled through its kicks (seed %d)" % seed_value)


func test_a_landed_fish_is_drawn_up_the_sand() -> void:
	var w := WaterView.new()
	var v := LandingView.new()
	v.shot = w.shot
	w.set_stage("beach")
	v.open("levrek", 40.0, 3.0, "beach", 0.5)
	assert_true(v.beach, "a beach")
	w.shot.pose_landing(v)
	var low := w.shot.mouth
	assert_true(absf(w.shot.tail.y - low.y) < 0.15, "the fish lies along the sand, it does not hang (%s to %s)" % [low, w.shot.tail])
	assert_true(w.shot.tail.z < low.z, "head first, its tail to the sea")
	v.lift = 1.0
	w.shot.pose_landing(v)
	assert_true(w.shot.mouth.y > low.y + 0.2 and w.shot.mouth.z > low.z + 2.0, "and comes up the slope to the angler (%s to %s)" % [low, w.shot.mouth])
	w.set_stage("bridge")
	v.open("levrek", 40.0, 5.0, "bridge", 0.5)
	v.lift = 0.5
	w.shot.pose_landing(v)
	assert_true(not v.beach and w.shot.tail.y < w.shot.mouth.y - 0.3, "at a bridge it hangs on the line")
	v.free()
	w.free()


func test_the_sand_follows_the_sea_and_the_hour() -> void:
	var beach := Stage3D.make("beach") as Beach3D
	var mat := beach._sand_mat as ShaderMaterial
	assert_true(mat != null, "the sand and the wash are one shader on the slab")
	beach.set_sea(0.7)
	assert_true(absf(float(mat.get_shader_parameter("chop")) - 0.7) < 0.001, "the foam at the edge moves with the sea's waves")
	beach.set_light(1.0)
	assert_eq(float(mat.get_shader_parameter("night")), 0.0, "no starlight by day")
	beach.set_light(0.1)
	assert_true(float(mat.get_shader_parameter("night")) > 0.8, "the shore is made out in the dark")
	assert_eq(float(mat.get_shader_parameter("slope")), Beach3D.SLOPE, "the wash runs up the slope the slab has")
	beach.free()


## La Gomera (2026-12-24): the sand and the rock of a volcano are black.
func test_a_volcanic_shore_is_black() -> void:
	assert_eq(Stage3D.look_of("beach", ["volcanic sand", "ferry harbour"]), Stage3D.VOLCANIC, "black sand is told by the place's words")
	assert_eq(Stage3D.look_of("rocks", ["volcanic rocks"]), Stage3D.VOLCANIC, "and so is black rock")
	assert_eq(Stage3D.look_of("beach", ["gravel beach"]), "", "any other beach keeps its light sand")
	assert_eq(Stage3D.look_of("rocks", ["rock armour"]), Rocks3D.ARMOUR, "rock armour stays rock armour")
	assert_eq(Stage3D.look_of("quay", ["volcanic rocks"]), "", "a quay is the same everywhere")
	for kind: String in ["beach", "rocks"]:
		var light := Stage3D.make(kind)
		var black := Stage3D.make(kind, Stage3D.VOLCANIC)
		assert_eq(black.look, Stage3D.VOLCANIC, "make() passes the look on: " + kind)
		assert_true(_tint(black).get_luminance() < _tint(light).get_luminance() * 0.45, "far darker underfoot: " + kind)
		light.free()
		black.free()


## Saint-Malo (2026-12-24): rows of oak trunks break the waves on the Sillon.
func test_oak_posts_stand_on_the_sillon() -> void:
	assert_eq(Stage3D.look_of("beach", ["fine sand", "oak breakwater posts"]), Stage3D.POSTS, "told by the place's words")
	assert_eq(Stage3D.look_of("beach", ["beach groyne"]), "", "other beaches have none")
	assert_eq(Stage3D.look_of("rocks", ["oak breakwater posts"]), "", "nor have rocks")
	var plain := Beach3D.new()
	var posts := Stage3D.make("beach", Stage3D.POSTS) as Beach3D
	assert_eq(plain.posts.size(), 0, "a plain beach is bare")
	assert_true(posts.posts.size() >= 40, "rows of them: %d" % posts.posts.size())
	for at: Vector3 in posts.posts:
		assert_true(absf(at.x) > 3.0, "none stands where the angler casts and lands the fish: %s" % str(at))
		assert_near(at.y, -Beach3D.SLOPE * at.z, "each has its foot in the sand", 0.02)
		for x: float in posts.people_at:
			for side: float in [x, -x]:
				assert_true(Vector2(at.x - side, at.z + posts.stand_back).length() > 0.7, "none in a neighbour: %s" % str(at))
	var deepest := 0.0
	var wood: StandardMaterial3D = null
	for at: Vector3 in posts.posts:
		deepest = maxf(deepest, at.z)
	for c: Node in posts.find_children("*", "MultiMeshInstance3D", true, false):
		var mat := ((c as MultiMeshInstance3D).multimesh.mesh as PrimitiveMesh).material as StandardMaterial3D
		if mat != null and mat.albedo_texture != null and mat.albedo_texture.resource_path.contains("planks"):
			wood = mat
	assert_true(deepest > posts.waterline_z() + 1.0, "the rows go on into the sea: %.1f m" % deepest)
	assert_true(wood != null, "of oak")
	assert_true(wood == null or not wood.normal_enabled or wood.normal_texture != null, "lit: no empty bump map (they drew black)")
	plain.free()
	posts.free()


func _tint(stage: Stage3D) -> Color:
	var mat := ((stage as Beach3D)._sand_mat if stage is Beach3D else (stage as Rocks3D)._rock_mat) as ShaderMaterial
	var set_tint: Variant = mat.get_shader_parameter("tint")
	return set_tint if set_tint != null else Color(0.9, 0.88, 0.84)


func test_the_sea_clears_over_the_sand_only_at_a_beach() -> void:
	var view := WaterView.new()
	view.set_conditions("day", 0.3, 0.6, 1.0)
	view.set_stage("beach")
	var shore := view._sea.shader
	assert_true(shore != WaterView.SEA_SHADER and shore.code.contains("#define SHORE"), "a beach gets the see-through shallows")
	assert_true(absf(float(view.shader_parameter("chop")) - 0.3) < 0.001, "and keeps the sea's conditions")
	var plane: Vector3 = view.shader_parameter("shore_plane")
	# The sand meets the sea at rest where Beach3D says the water line is.
	var beach := view.stage as Beach3D
	var line := beach.transform * Vector3(0.0, 0.0, beach.waterline_z())
	assert_true(absf(Vector3(line.x, line.z, 1.0).dot(plane)) < 0.001, "the sand's plane passes through the water line")
	view.set_stage("quay")
	assert_true(view._sea.shader == WaterView.SEA_SHADER, "elsewhere the sea stays opaque, at no extra cost")
	view.free()


func test_the_sand_goes_on_until_the_sea_hides_it() -> void:
	# Deepest trough of the sea at full chop, then the depth it clears at.
	var trough := 0.3 * 2.06
	assert_true(Beach3D.SEABED_M * Beach3D.SLOPE - 0.55 > 0.25, "the slab's end lies under opaque water")
	assert_true(Beach3D.SEABED_M * Beach3D.SLOPE > trough, "and never comes out of the sea")


func test_the_evening_light_is_softer_than_the_suns_disc() -> void:
	var view := WaterView.new()
	view.set_conditions("evening", 0.3, 0.6, 0.5)
	var disc: Color = WaterView.SUNS["evening"][1]
	assert_true(view._sun.light_color.s < disc.s, "the light on the shore is less orange than the disc")
	view.set_conditions("day", 0.3, 0.6, 1.0)
	assert_eq(view._sun.light_color, WaterView.SUNS["day"][1], "by day it is the sun's own")
	view.free()


## Les Anses-d'Arlet (2026-12-24): coconut palms lean over the sand.
func test_palms_stand_up_the_beach_clear_of_the_cast() -> void:
	assert_eq(Stage3D.look_of("beach", ["golden sand", "coconut palms"]), Stage3D.PALMS, "told by the place's words")
	assert_eq(Stage3D.look_of("quay", ["coconut palms"]), "", "a stone quay has none")
	var palms := Stage3D.make("beach", Stage3D.PALMS) as Beach3D
	assert_true(palms.palms.size() >= 6, "a row of them: %d" % palms.palms.size())
	for at: Vector3 in palms.palms:
		assert_true(absf(at.x) > 5.0, "none where the angler swings the rod: %s" % str(at))
		assert_true(at.z < palms.waterline_z() - Beach3D.WASH_RUN - 1.5, "none stands in the wash: %s" % str(at))
		assert_near(at.y, -Beach3D.SLOPE * at.z, "each has its foot in the sand", 0.02)
		for x: float in palms.people_at:
			for side: float in [x, -x]:
				assert_true(Vector2(at.x - side, at.z + palms.stand_back).length() > 1.0, "none in a neighbour: %s" % str(at))
	var tris := 0
	for c: Node in palms.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (c as MultiMeshInstance3D).multimesh
		if mm.mesh is ArrayMesh:
			for s in mm.mesh.get_surface_count():
				tris += (mm.mesh as ArrayMesh).surface_get_array_index_len(s) / 3 * mm.instance_count
	assert_true(tris > 1500 and tris < 20000, "light enough for a phone: %d triangles" % tris)
	palms.free()


## The village's wooden jetty: planks over the water, no stone.
func test_a_timber_jetty_is_wood_over_the_water() -> void:
	assert_eq(Stage3D.look_of("quay", ["timber jetty", "clear shallows"]), Stage3D.TIMBER, "told by the place's words")
	assert_eq(Stage3D.look_of("quay", ["harbour breakwater"]), "", "other quays are stone")
	assert_eq(Stage3D.look_of("rocks", ["timber jetty"]), "", "rocks are never wood")
	var jetty := Stage3D.make("quay", Stage3D.TIMBER)
	assert_eq(jetty.look, Stage3D.TIMBER, "make() passes the look on")
	var wood := 0
	for m: Node in jetty.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = (m as MeshInstance3D).material_override
		if mat == null and (m as MeshInstance3D).mesh is PrimitiveMesh:
			mat = ((m as MeshInstance3D).mesh as PrimitiveMesh).material
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
			var path := (mat as StandardMaterial3D).albedo_texture.resource_path
			assert_true(not path.contains("cobblestone") and not path.contains("stone_wall"), "no stone in it: %s" % path)
			wood += 1 if path.contains("planks") else 0
	assert_true(wood >= 1, "planks")
	jetty.free()
