extends SceneTree
## Renders the rowing boat of the angler's year (BoatView) with the player's
## own figure sitting in it, seen from the side, without the rod: the game
## draws the rod, so it can bend. Needs a display (xvfb-run is enough):
##   godot --path game --rendering-driver opengl3 --script ../tools/boat/render_boat.gd
## Writes game/assets/boat/rowing_boat.webp and prints where on the picture
## (0..1) the waterline and the hands are. The boat is made up, no real model.

const PX := Vector2i(1024, 512)
const OVER := 3
const WIDE_M := 3.9                      ## metres across the picture
const MIDDLE := Vector2(0.0, 0.62)       ## what is in the middle of it: along, up (0 is the water)
const LENGTH := 3.4
const BEAM := 0.68                       ## half
const STRAKES := 6
const OUT := "res://assets/boat/rowing_boat.webp"
const SEAT := Vector3(-0.42, -0.44, 0.0)
const HAND_R := Vector3(-0.09, 1.10, 0.30)   ## in the person's own space
const HAND_L := Vector3(0.05, 1.25, 0.47)

var _vp: SubViewport


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	_vp = _studio()
	var boat := Node3D.new()
	_vp.add_child(boat)
	_hull(boat)
	_inside(boat)
	var person := Person3D.make(PhotoShot.FIGURE)
	person.position = SEAT
	person.rotation.y = PI * 0.5
	boat.add_child(person)
	person.pose_body(0.16, 0.0, Vector2(0.05, 0.30), 0.0)
	for side: String in ["L", "R"]:
		var open := 0.12 if side == "L" else -0.12
		person._turn("upper_leg_" + side, Quaternion(Vector3.UP, open) * Quaternion(Vector3.RIGHT, -1.42))
		person._turn("lower_leg_" + side, Quaternion(Vector3.RIGHT, 1.05))
		person._turn("foot_" + side, Quaternion(Vector3.RIGHT, 0.10))
	var rod := (HAND_L - HAND_R).normalized()
	person.pose_hand("R", HAND_R, rod)
	person.pose_hand("L", HAND_L, rod)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.resize(PX.x, PX.y, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	img.save_webp(ProjectSettings.globalize_path(OUT), true, 0.9)
	var cam := _vp.get_camera_3d()
	var size := Vector2(PX * OVER)
	print("water ", cam.unproject_position(Vector3(0, 0, 0)) / size)
	for h: Vector3 in [HAND_R, HAND_L]:
		print("hand ", cam.unproject_position(person.to_global(h)) / size)
	quit()


func _studio() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = PX * OVER
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.72, 0.82, 0.93)
	mat.sky_horizon_color = Color(0.96, 0.95, 0.92)
	mat.ground_horizon_color = Color(0.62, 0.72, 0.75)
	mat.ground_bottom_color = Color(0.36, 0.50, 0.55)
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 28, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.05
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = WIDE_M * PX.y / PX.x
	cam.rotation_degrees = Vector3(-7, 0, 0)
	cam.position = Vector3(MIDDLE.x, MIDDLE.y, 0) + cam.basis.z * 6.0
	vp.add_child(cam)
	return vp


## Half the hull at a place along it (0 stern, 1 bow) and up it (0 keel, 1 gunwale).
func _at(u: float, v: float) -> Vector3:
	var sheer := 0.44 + 0.26 * pow(maxf(u - 0.35, 0.0) / 0.65, 2.0) + 0.10 * pow(maxf(0.35 - u, 0.0) / 0.35, 2.0)
	var keel := -0.20 + 0.34 * pow(maxf(u - 0.72, 0.0) / 0.28, 2.4)
	var wide := BEAM * pow(sin(PI * clampf(lerpf(0.23, 1.0, u), 0.0, 1.0)), 0.72)
	var round_out := sin(minf(v * 1.12, 1.0) * PI * 0.5)
	var x := (u - 0.5) * LENGTH + 0.20 * v * smoothstep(0.7, 1.0, u) - 0.10 * v * smoothstep(0.2, 0.0, u)
	return Vector3(x, lerpf(keel, sheer, pow(v, 1.15)), wide * pow(round_out, 0.75))


func _hull(boat: Node3D) -> void:
	var cream := _paint(Color(0.60, 0.56, 0.48), 0.6)
	var stripe := _paint(Color(0.09, 0.27, 0.31), 0.45)
	var below := _paint(Color(0.46, 0.17, 0.14), 0.7)
	for s in STRAKES:
		var mat := stripe if s == STRAKES - 1 else (below if s < 2 else cream)
		for side: float in [-1.0, 1.0]:
			_strip(boat, side, float(s) / STRAKES, float(s + 1) / STRAKES, 0.026, mat)
	var wood := _wood(Color(0.56, 0.36, 0.20))
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for i in 33:
			var p := _at(i / 32.0, 1.0)
			pts.append(Vector3(p.x, p.y + 0.012, p.z * side))
		_tube(boat, pts, 0.026, wood)
	# The flat stern.
	var stern := SurfaceTool.new()
	stern.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := _at(0.0, i / 12.0)
		var b := _at(0.0, (i + 1) / 12.0)
		for v: Vector3 in [a, Vector3(a.x, a.y, -a.z), b, b, Vector3(a.x, a.y, -a.z), Vector3(b.x, b.y, -b.z)]:
			stern.add_vertex(v)
	stern.generate_normals()
	_show(boat, stern.commit(), cream)


## One plank of the hull, its lower edge standing a little proud (clinker),
## with a dark line where it laps the plank below.
func _strip(boat: Node3D, side: float, v0: float, v1: float, proud: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		for c: Vector2 in [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v0), Vector2(1, v1), Vector2(0, v1)]:
			var u := (i + c.x) / 48.0
			var p := _at(u, c.y)
			var along := _at(minf(u + 0.01, 1.0), c.y) - _at(maxf(u - 0.01, 0.0), c.y)
			var up := _at(u, minf(c.y + 0.02, 1.0)) - _at(u, maxf(c.y - 0.02, 0.0))
			up.z -= proud * 0.04 / (v1 - v0)   # the plank leans out at its foot
			var n := along.cross(up).normalized()
			if c.y == v0:
				p.z += proud
			# Both sides show the back of their triangles to the camera, which
			# turns the normal round: outwards here, inwards on the far side.
			st.set_normal(Vector3(n.x, n.y, n.z * side) * -side)
			st.add_vertex(Vector3(p.x, p.y, p.z * side))
	_show(boat, st.commit(), mat)
	var lap := PackedVector3Array()
	for i in 33:
		var p := _at(i / 32.0, v0)
		lap.append(Vector3(p.x, p.y - 0.004, (p.z + proud * 0.7) * side))
	_tube(boat, lap, 0.005, _paint(Color(0.16, 0.14, 0.13), 0.9))


func _inside(boat: Node3D) -> void:
	var wood := _wood(Color(0.66, 0.46, 0.28))
	var dark := _wood(Color(0.42, 0.28, 0.17))
	_box(boat, Vector3(2.0, 0.03, 0.6), Vector3(-0.15, 0.03, 0.0), dark)
	for x: float in [-0.46, 0.55, -1.35]:
		var half := _at(x / LENGTH + 0.5, 0.72).z - 0.05
		_box(boat, Vector3(0.26, 0.04, half * 2.0), Vector3(x, 0.34, 0.0), wood)
	# Oars, shipped along the far side with their blades to the bow.
	for k in 2:
		var from := Vector3(-0.95 + 0.12 * k, 0.50, -0.40 + 0.10 * k)
		var to := Vector3(1.02 + 0.10 * k, 0.62, -0.34 + 0.10 * k)
		_tube(boat, PackedVector3Array([from, to]), 0.018, wood)
		_box(boat, Vector3(0.40, 0.10, 0.018), to + Vector3(0.18, 0.012, 0.0), wood)
	# A bucket for the catch.
	var pail := CylinderMesh.new()
	pail.top_radius = 0.15
	pail.bottom_radius = 0.115
	pail.height = 0.30
	_show(boat, pail, _paint(Color(0.70, 0.36, 0.16), 0.45)).position = Vector3(-1.12, 0.46, 0.08)


func _tube(boat: Node3D, pts: PackedVector3Array, r: float, mat: Material) -> void:
	for i in pts.size() - 1:
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = pts[i].distance_to(pts[i + 1]) + r * 2.0
		var mi := _show(boat, c, mat)
		var along := (pts[i + 1] - pts[i]).normalized()
		mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, along)), (pts[i] + pts[i + 1]) * 0.5)


func _box(boat: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	_show(boat, b, mat).position = at


func _show(boat: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	boat.add_child(mi)
	return mi


func _paint(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _wood(c: Color) -> StandardMaterial3D:
	var m := _paint(c, 0.6)
	var grain := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	grain.noise = n
	grain.seamless = true
	grain.width = 256
	grain.height = 256
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.72, 0.72, 0.72))
	ramp.set_color(1, Color(1.1, 1.1, 1.1))
	grain.color_ramp = ramp
	m.albedo_texture = grain
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 7.0, 7.0)
	return m
