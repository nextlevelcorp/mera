extends "res://tests/test_base.gd"
## Roadmap R6: rings, fish and gulls in the 3D scene.


func _ring(world: Vector2, age: float, max_age: float, strength: float) -> Dictionary:
	return {"world": world, "age": age, "max_age": max_age, "speed": 1.0, "strength": strength}


func test_rings_are_packed_for_the_sea_shader() -> void:
	var rings: Array[Dictionary] = [_ring(Vector2(2.0, 12.0), 0.5, 1.0, 1.0), _ring(Vector2(-3.0, 20.0), 0.99, 1.0, 1.0)]
	var extra: Array[Vector4] = [Vector4(1.0, -9.0, 0.2, 0.3)]
	var packed := WaterView.pack_rings(rings, extra)
	assert_eq(packed.size(), 2, "a ring that has all but faded is left out")
	assert_eq(packed[0].x, 2.0, "x is kept")
	assert_eq(packed[1].y, -9.0, "an extra ring is kept as given")
	assert_eq(packed[0].y, -12.0, "z runs away as a negative number, like the sea's own coordinates")
	assert_near(packed[0].z, SplashFx.ring_radius(rings[0]), "the radius grows with age")
	assert_true(packed[0].w >= packed[1].w, "the strongest comes first")
	var many: Array[Dictionary] = []
	for i in 30:
		many.append(_ring(Vector2(float(i), 10.0), 0.1, 2.0, 0.2 + 0.02 * i))
	var capped := WaterView.pack_rings(many)
	assert_eq(capped.size(), WaterView.MAX_RINGS, "no more than the shader holds")
	assert_true(capped[0].w > capped[capped.size() - 1].w - 1e-6, "and the strongest are the ones kept")


func test_the_water_view_takes_rings_and_a_fish_shadow() -> void:
	var w := WaterView.new()
	var rings: Array[Dictionary] = [_ring(Vector2(1.0, 15.0), 0.2, 1.5, 0.9)]
	w.set_rings(rings)
	assert_eq(int(w.shader_parameter("ring_count")), 1, "one ring reaches the sea")
	w.set_rings([] as Array[Dictionary])
	assert_eq(int(w.shader_parameter("ring_count")), 0, "none clears it")
	var spine := PackedVector2Array()
	for i in 10:
		spine.append(Vector2(0.1 * i, 9.0 + 0.1 * i))
	w.set_fish_shadow(spine, 0.1, 0.8)
	assert_eq(int(w.shader_parameter("shadow_count")), WaterView.MAX_SHADOWS, "the spine becomes a chain of blobs")
	var blobs: PackedVector4Array = w.shader_parameter("fish_shadow")
	assert_eq(blobs[0].y, -spine[0].y, "head first, z negated")
	assert_true(blobs[3].z > blobs[0].z, "fatter in the middle than at the snout")
	w.set_fish_shadow(PackedVector2Array(), 0.1, 0.8)
	assert_eq(int(w.shader_parameter("shadow_count")), 0, "no spine, no shadow")
	w.set_fish_shadow(spine, 0.1, 0.0)
	assert_eq(int(w.shader_parameter("shadow_count")), 0, "a hidden fish casts none")
	w.free()


func test_a_fish_mesh_follows_its_spine() -> void:
	var fish := Fish3D.new()
	assert_true(not fish.visible, "hidden until shown")
	var spine := PackedVector3Array()
	for i in 10:
		spine.append(Vector3(0.0, 1.0, -10.0 - 0.06 * i))
	fish.show_along(spine, Vector3.UP, 0.5)
	assert_true(fish.visible, "shown along a spine")
	var mesh: ArrayMesh = fish._mesh
	assert_eq(mesh.get_surface_count(), 1, "one surface")
	var box := mesh.get_aabb()
	assert_true(box.size.z > 0.5 and box.size.z < 0.9, "about its own length with the tail fin (%.2f m)" % box.size.z)
	assert_true(box.size.y > 0.1 and box.size.y < 0.3, "and a body that is tall, not flat (%.2f m)" % box.size.y)
	assert_true(box.size.x < box.size.y, "and compressed from the sides (%.2f against %.2f)" % [box.size.x, box.size.y])
	assert_true(box.position.y > 0.7 and box.end.y < 1.4, "around the spine's height")
	fish.show_along(PackedVector3Array([Vector3.ZERO]), Vector3.UP, 0.5)
	assert_true(not fish.visible, "too short a spine hides it")
	fish.free()


func test_a_vertical_spine_does_not_break_the_mesh() -> void:
	# A fish hanging straight down while its back axis points up has no valid
	# perpendicular; the mesh falls back to the last good axis instead of NaN.
	var fish := Fish3D.new()
	var spine := PackedVector3Array()
	for i in 10:
		spine.append(Vector3(0.0, 2.0 - 0.05 * i, -3.0))
	fish.show_along(spine, Vector3.UP, 0.4)
	var box := (fish._mesh as ArrayMesh).get_aabb()
	assert_true(is_finite(box.size.x) and is_finite(box.size.y) and is_finite(box.size.z), "every vertex is a number")
	fish.free()


func _fish_box(id: String) -> AABB:
	var fish := Fish3D.new()
	fish.set_species(id)
	var spine := PackedVector3Array()
	for i in 10:
		spine.append(Vector3(0.0, 1.0, -10.0 - 0.06 * i))
	fish.show_along(spine, Vector3.UP, 0.5)
	var box := (fish._mesh as ArrayMesh).get_aabb()
	fish.free()
	return box


func test_each_species_has_its_own_3d_body() -> void:
	for sp: Dictionary in Db.database()["species"]:
		assert_true(Fish3D.SHAPES.has(sp["id"]), "%s has a 3D body" % sp["id"])
	var bream := _fish_box("sargoz")
	var garfish := _fish_box("zargana")
	assert_true(bream.size.y > garfish.size.y * 1.8, "a white bream is deep, a garfish slender, fins included (%.2f against %.2f m)" % [bream.size.y, garfish.size.y])
	var fish := Fish3D.new()
	fish.set_species("sargoz")
	var deep := fish.height(0.4)
	fish.set_species("zargana")
	assert_true(deep > fish.height(0.4) * 3.0, "and the bodies alone differ more (%.3f against %.3f)" % [deep, fish.height(0.4)])
	fish.free()
	assert_true(garfish.size.z > _fish_box("istavrit").size.z, "and the garfish's beak makes it longer")


func test_a_species_colours_its_fish() -> void:
	var fish := Fish3D.new()
	fish.set_species("barbunya")
	var red := fish.colour_at(0.5, 0.9, 0)
	assert_true(red.r > red.b + 0.2, "a red mullet's back is red (%s)" % red)
	fish.set_species("palamut")
	var lo := 1.0
	var hi := 0.0
	for i in 20:
		var v := fish.colour_at(0.2 + 0.03 * i, 0.6, 0).get_luminance()
		lo = minf(lo, v)
		hi = maxf(hi, v)
	assert_true(hi - lo > 0.05, "a bonito's back is striped, not plain (%.3f to %.3f)" % [lo, hi])
	fish.set_species("cipura")
	assert_true(fish.colour_at(0.11, 0.8, 0).is_equal_approx(Fish3D.GOLD), "a gilthead bream has its gold brow")
	fish.set_species("no_such_fish")
	assert_eq(fish._shape, Fish3D.DEFAULT_SHAPE, "an unknown species takes the default body")
	fish.free()


func test_a_squid_has_fins_and_arms_not_a_tail() -> void:
	var fish := Fish3D.new()
	fish.set_species("kalamar")
	assert_true(fish.is_squid(), "the squid is drawn as a squid")
	assert_true(fish.height(0.1) < fish.height(0.5), "thin arms before the mantle")
	assert_true(fish.height(0.99) < fish.height(0.5), "the mantle narrows to its tip")
	var spine := PackedVector3Array()
	for i in 10:
		spine.append(Vector3(0.0, 1.0, -10.0 - 0.06 * i))
	fish.show_along(spine, Vector3.UP, 0.5)
	var box := (fish._mesh as ArrayMesh).get_aabb()
	assert_true(box.size.x > 0.08, "its fins spread to the sides (%.2f m)" % box.size.x)
	fish.free()


func test_the_gull_flock_is_written_into_a_multimesh() -> void:
	var field := ShoalField.new(Db.constants(), 5)
	var flock := GullFlock.new(field.shoals.size())
	for i in 300:
		flock.update(1.0 / 30.0, field)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = GullFlock.gull_mesh()
	flock.pose(mm)
	assert_eq(mm.instance_count, flock.gulls.size(), "one instance per gull")
	for g: Dictionary in flock.gulls:
		var t := GullFlock.gull_transform(g)
		var pos: Vector3 = g["pos"]
		assert_near(t.origin.x, pos.x, "x", 1e-4)
		assert_near(t.origin.y, pos.y, "height", 1e-4)
		assert_near(t.origin.z, -pos.z, "z (away is negative)", 1e-4)
		var dir: Vector2 = g["dir"]
		assert_true((-t.basis.z.normalized()).dot(Vector3(dir.x, 0.0, -dir.y)) > 0.99, "flies nose first")
		assert_true(t.basis.determinant() > 0.0, "and is not mirrored")
	var mesh := GullFlock.gull_mesh()
	assert_near(mesh.get_aabb().size.x, 2.0, "the mesh is two metres across before scaling", 0.01)


func test_the_screen_feeds_the_scene_effects_through_a_fight() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.setup("")
	screen._overlay.size = Vector2(1280, 720)
	var species_id: String = Db.database()["spot"][0]["species"][0]["species_id"]
	screen.cast_with_power(0.8)
	screen._land_lure()
	screen._update_scene_effects()
	assert_eq(int(screen._water.shader_parameter("ring_count")) >= 1, true, "the lure's ripple is a ring while waiting")
	screen._start_fight({"species_id": species_id, "u": 0.5, "timing_quality": 0.9, "hook": 0.9, "distance_m": 12.0})
	var saw_shadow := false
	var saw_landing_fish := false
	for i in 4000:
		if screen.phase != FishingScreen.Phase.FIGHT:
			break
		var kicking: bool = screen._hud["in_landing"] and screen._hud["kicking"]
		screen.set_fight_input(not kicking, 0.0, false, 0.4)
		screen._step_fight(1.0 / 30.0)
		screen._update_scene_effects()
		if int(screen._water.shader_parameter("shadow_count")) > 0:
			saw_shadow = true
		if screen._water.fish_hand.visible:
			saw_landing_fish = true
	assert_true(saw_shadow, "a fish near the shore is a shadow in the water")
	assert_true(saw_landing_fish, "and the landing shows the fish on the line")
	assert_eq(screen._water.fish_hand.species_id, species_id, "in its own species' look")
	screen.free()


func test_the_quality_switches_reach_the_scene() -> void:
	var w := WaterView.new()
	w.set_stage("bridge")
	w.set_conditions("day", 0.3, 0.5, 1.0)
	assert_true(w._sun.shadow_enabled and w._env.glow_enabled, "shadows and glow are on by default in daylight")
	w.set_shadows(false)
	assert_true(not w._sun.shadow_enabled, "shadows off")
	w.set_shadows(true)
	w.set_conditions("night", 0.3, 0.5, 0.1)
	assert_true(not w._sun.shadow_enabled, "no shadow pass at night even when switched on")
	w.set_glow(false)
	assert_true(not w._env.glow_enabled, "glow off")
	w.set_detail(false)
	assert_true(not w._env.glow_enabled and not w.detail, "detail off leaves glow as the glow switch says")
	w.set_glow(true)
	assert_true(w._env.glow_enabled, "glow on again")
	assert_true(w.stage._lights[0].visible, "the lamps' lights are on at night")
	w.set_lamp_lights(false)
	assert_true(not w.stage._lights[0].visible, "and off with their switch")
	w.set_lamp_lights(true)
	assert_true(w.stage._lights[0].visible, "and back")
	w.free()


func test_the_cc0_texture_sets_are_complete_and_credited() -> void:
	var dir := DirAccess.open("res://assets/3d")
	assert_true(dir != null, "the assets folder exists")
	var sets := 0
	for name_id: String in dir.get_directories():
		sets += 1
		for map in ["diff", "nor", "rough"]:
			var tex := load("res://assets/3d/%s/%s.webp" % [name_id, map]) as Texture2D
			assert_true(tex != null, "%s/%s imports as a texture" % [name_id, map])
			if tex != null:
				assert_eq(tex.get_width(), 512, "%s/%s is 512 px (phone memory)" % [name_id, map])
		var source := FileAccess.get_file_as_string("res://assets/3d/%s/source.txt" % name_id)
		assert_true(source.contains("CC0") and source.contains("polyhaven.com/a/%s" % name_id), "%s names its source and licence" % name_id)
	assert_eq(sets, 8, "the six sets of roadmap R7, the beach sand and the shore rock")


func test_the_stages_use_the_textures_and_fall_back_without_them() -> void:
	var steel := Stage3D.pbr_material("metal_plate", Color.WHITE, 1.0, 0.5)
	assert_true(steel.albedo_texture != null and steel.normal_texture != null and steel.roughness_texture != null, "a full PBR set")
	assert_true(steel.uv1_triplanar and steel.uv1_world_triplanar, "projected from three sides in world space")
	assert_near(steel.uv1_scale.x, 1.0, "one repeat per metre", 1e-6)
	assert_near(Stage3D.pbr_material("concrete_pavement", Color.WHITE, 3.0).uv1_scale.x, 1.0 / 3.0, "a larger tile, a smaller scale", 1e-6)
	var missing := Stage3D.pbr_material("no_such_asset", Color(0.5, 0.5, 0.5), 1.0)
	assert_true(missing.albedo_texture == null, "a missing set falls back to a plain material, not an error")
	var bridge := Bridge3D.new()
	assert_true(bridge._steel.albedo_texture != null, "the bridge's steel is textured")
	var quay := Quay3D.new()
	assert_true(quay._steel.albedo_texture != null, "and so are the quay's lamps")
	bridge.free()
	quay.free()
