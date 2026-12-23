class_name Tank3D
extends Node3D
## The tank of the angler's hut (2026-12-23): glass on a wooden stand with a
## lamp in its lid, sand, stones, sea grass and rising air, and the save's
## fish swimming in it (TankShoal) as the same 3D fish the player landed. The
## water's floor, in the middle, is this node's origin. Visual only.

const SIZE := TankShoal.SIZE
const GLASS := 0.012
const BLADES := 90
const BUBBLES := 22
const LAYER := 2          ## its own light layer: the room's lamps stay out of it, and its lamp out of the room

var shoal := TankShoal.new()
var _fish: Array[Fish3D] = []
var _pellets: MultiMeshInstance3D


func _init() -> void:
	_build_water()
	_build_floor()
	_build_weed()
	_build_air()
	_build_glass()
	_pellets = _many(_ball(0.006, 6), 32)
	var brown := StandardMaterial3D.new()
	brown.albedo_color = Color(0.55, 0.30, 0.14)
	_pellets.material_override = brown
	_pellets.multimesh.visible_instance_count = 0
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.layers = LAYER


## The save's tank, in its order (a tap answers with the index).
func set_fish(tank: Array, dropped := false) -> void:
	shoal.set_fish(tank, dropped)
	while _fish.size() < shoal.fish.size():
		var f := Fish3D.new()
		f.layers = LAYER
		add_child(f)
		_fish.append(f)
	for i in _fish.size():
		if i < shoal.fish.size():
			_fish[i].set_species(String(shoal.fish[i]["species_id"]))
		else:
			_fish[i].hide_fish()
	pose()


func _process(delta: float) -> void:
	shoal.step(delta)
	pose()


func pose() -> void:
	for i in shoal.fish.size():
		var f: Dictionary = shoal.fish[i]
		_fish[i].show_along(shoal.spine(i), Vector3.UP, float(f["length"]), float(f["gape"]))
	var mm := _pellets.multimesh
	mm.visible_instance_count = mini(shoal.food.size(), mm.instance_count)
	for i in mm.visible_instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, shoal.food[i]["pos"]))


## The middle of a fish, in this node's space.
func fish_at(i: int) -> Vector3:
	var chain: PackedVector3Array = shoal.fish[i]["chain"]
	return chain[TankShoal.LINKS / 2]


func _build_water() -> void:
	var back := ShaderMaterial.new()
	back.shader = preload("res://ui/sea/tank_back.gdshader")
	back.set_shader_parameter("noise_tex", SeaMaps.cloud())
	back.set_shader_parameter("aspect", SIZE.x / SIZE.y)
	_quad(Vector2(SIZE.x, SIZE.y), Vector3(0, SIZE.y * 0.5, -SIZE.z * 0.5), 0.0, back)
	var end := back.duplicate() as ShaderMaterial
	end.set_shader_parameter("aspect", SIZE.z / SIZE.y)
	for s: float in [-1.0, 1.0]:
		_quad(Vector2(SIZE.z, SIZE.y), Vector3(s * SIZE.x * 0.5, SIZE.y * 0.5, 0), -s * PI * 0.5, end)
	# The lamp in the lid.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, SIZE.y + 0.10, 0.12)
	lamp.light_color = Color(0.86, 1.0, 0.97)
	lamp.light_energy = 2.3
	lamp.omni_range = 1.8
	lamp.omni_attenuation = 0.8
	lamp.light_cull_mask = LAYER
	add_child(lamp)


func _build_floor() -> void:
	var sand := ShaderMaterial.new()
	sand.shader = preload("res://ui/sea/tank_sand.gdshader")
	for id: String in ["diff", "nor"]:
		sand.set_shader_parameter("sand_" + id, load("%s/coast_sand_01/%s.webp" % [Stage3D.ASSET_DIR, id]))
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE.x, SIZE.z)
	plane.subdivide_width = 40
	plane.subdivide_depth = 14
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 1.6
	var st := SurfaceTool.new()
	st.create_from(plane, 0)
	var arrays := st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].y = 0.035 + 0.05 * noise.get_noise_2d(verts[i].x, verts[i].z) + 0.05 * smoothstep(0.1, -0.35, verts[i].z)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var bumpy := ArrayMesh.new()
	bumpy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(bumpy, 0)
	st.generate_normals()
	st.generate_tangents()
	_mesh(st.commit(), sand)
	var stone := Stage3D.pbr_material("rock_face_03", Color(0.80, 0.86, 0.80), 0.45)
	# Stones: a tall heap left of the middle, a low one on the right.
	for s: Array in [[-0.58, 0.08, -0.14, 0.44, 0.30, 0.32, 11], [-0.36, 0.05, -0.05, 0.26, 0.18, 0.22, 12], [-0.84, 0.04, 0.02, 0.22, 0.15, 0.20, 13],
			[-0.72, 0.21, -0.20, 0.36, 0.24, 0.24, 14], [0.66, 0.05, -0.10, 0.34, 0.22, 0.26, 15], [0.88, 0.04, 0.04, 0.20, 0.13, 0.17, 16], [0.10, 0.03, -0.22, 0.17, 0.10, 0.14, 17]]:
		var rock := _mesh(Rocks3D.boulder_mesh(int(s[6])), stone)
		rock.position = Vector3(s[0], s[1], s[2])
		rock.scale = Vector3(s[3], s[4], s[5])
		rock.rotation.y = float(s[6]) * 1.3


## Sea grass in clumps: ribbons that narrow to the tip.
func _build_weed() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 6
	for k in steps + 1:
		var u := float(k) / float(steps)
		var w := 0.032 * (1.0 - 0.75 * u * u)
		for side: float in [-1.0, 1.0]:
			st.set_normal(Vector3(0.35 * side, 0.25, 1.0).normalized())
			st.set_uv(Vector2(side * 0.5 + 0.5, u))
			st.add_vertex(Vector3(w * side, u, 0.0))
	for k in steps:
		for idx: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(k * 2 + idx)
	var weed := ShaderMaterial.new()
	weed.shader = preload("res://ui/sea/weed.gdshader")
	var mi := _many(st.commit(), BLADES, true)
	mi.material_override = weed
	mi.custom_aabb = AABB(Vector3(-SIZE.x * 0.5, 0, -SIZE.z * 0.5), SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var clumps := [Vector3(-0.95, 0.40, -0.22), Vector3(-0.28, 0.30, -0.26), Vector3(0.36, 0.42, -0.25), Vector3(0.96, 0.36, -0.20), Vector3(-0.74, 0.20, 0.20), Vector3(0.62, 0.17, 0.22)]
	for i in BLADES:
		var c: Vector3 = clumps[i % clumps.size()]
		var at := Vector3(c.x + rng.randfn(0.0, 0.055), 0.03, clampf(c.z + rng.randfn(0.0, 0.03), -0.32, 0.32))
		var tall := c.y * rng.randf_range(0.6, 1.25)
		var basis := Basis(Vector3.UP, rng.randf_range(-0.9, 0.9)) * Basis(Vector3.BACK, rng.randf_range(-0.22, 0.22))
		mi.multimesh.set_instance_transform(i, Transform3D(basis * Basis.from_scale(Vector3(0.30, tall, 1.0)), at))
		mi.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf() * rng.randf(), 0, 0))


func _build_air() -> void:
	var mi := _many(_ball(0.0055, 8), BUBBLES, true)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/sea/bubbles.gdshader")
	mat.set_shader_parameter("height", SIZE.y - 0.08)
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(0.0, 0.0, -0.4), Vector3(0.5, SIZE.y, 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in BUBBLES:
		mi.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.5, 1.3)), Vector3(0.22 + rng.randf_range(-0.02, 0.02), 0.06, -0.24)))
		mi.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))


func _build_glass() -> void:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://ui/sea/tank_glass.gdshader")
	_quad(Vector2(SIZE.x, SIZE.y), Vector3(0, SIZE.y * 0.5, SIZE.z * 0.5 + GLASS), 0.0, glass)
	var side := glass.duplicate() as ShaderMaterial
	side.set_shader_parameter("reflection", 0.0)
	for s: float in [-1.0, 1.0]:
		_quad(Vector2(SIZE.z, SIZE.y), Vector3(s * (SIZE.x * 0.5 + GLASS), SIZE.y * 0.5, 0), s * PI * 0.5, side)


func _quad(size: Vector2, at: Vector3, yaw: float, mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := _mesh(q, mat)
	mi.position = at
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _many(m: Mesh, count: int, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = m
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _ball(radius: float, segments: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segments
	s.rings = segments / 2
	return s
