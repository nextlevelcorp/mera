extends SceneTree
## Bakes the title pictures' light layers (2026-12-23): the anglers at the
## rail, from the game's own 3D place and people, and the far shore behind
## them, built here from simple solids. Each light is rendered on its own in
## white, so the title can light the same picture for any time of day and
## weather (title.gdshader). pack_title.py turns the raw layers into the
## files the game loads.
##
## The far shores are illustrations of the places, not surveys (design fill).
##
## xvfb-run godot --path game --rendering-driver opengl3 --script <abs path> -- HOME PART OUTDIR
##   HOME istanbul|sesimbra, PART near|far
## and for the title itself (TitleWater, 2026-12-25), seen from the side at the
## water's edge, with nothing mirrored:
##   HOME all, PART jetty|bed    a wooden jetty and its piles; the sea floor
##   HOME <figure>, PART angler  the player's own figure on it (AnglerLook)

const FRAME := 2.25            ## width over height of the title's picture
const NEAR_PX := Vector2i(2700, 1200)
const FAR_PX := Vector2i(4096, 820)
const FAR_M := Vector2(1000.0, 200.2)
const HORIZON := 0.53          ## the horizon in the picture, from the top
const FOV := 40.0

var _vp: SubViewport
var _env: Environment
var _sun: DirectionalLight3D
var _out := ""


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var a := OS.get_cmdline_user_args()
	_out = "%s/%s_%s" % [a[2], a[0], a[1]]
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_8X
	_vp.positional_shadow_atlas_size = 4096
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	RenderingServer.directional_shadow_atlas_set_size(8192, false)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = 0.0
	we.environment = _env
	_vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_vp.add_child(_sun)
	match a[1]:
		"near":
			await _near(a[0])
		"far":
			await _far(a[0])
		"jetty":
			await _jetty()
		"angler":
			await _angler(a[0])
		"bed":
			await _bed()
	quit()


## One render of the viewport into <out>_<name>.png.
func _shoot(name_: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	_vp.get_texture().get_image().save_png("%s_%s.png" % [_out, name_])


func _light_from(dir: Vector3) -> void:
	_sun.look_at_from_position(dir, Vector3.ZERO, Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.RIGHT)


## Lights from all over the sky, one render each: their mean is the light of
## an open sky, with its soft shade between and under things.
func _sky_light(count: int, front: Vector3) -> void:
	_sun.visible = true
	for i in count:
		var y := 0.12 + 0.86 * (float(i) + 0.5) / count
		var t := i * 2.399963
		var d := Vector3(cos(t) * sqrt(1.0 - y * y), y, sin(t) * sqrt(1.0 - y * y))
		if d.dot(front) < -0.35:
			d = d - 1.6 * front * d.dot(front)   # what is behind the picture lights little of it
		_light_from(d.normalized())
		await _shoot("sky%02d" % i)


# ------------------------------------------------------------------ near

func _near(home: String) -> void:
	_vp.size = NEAR_PX
	var stage := Stage3D.make("bridge" if home == "istanbul" else "rocks")
	stage.lights_enabled = true
	_vp.add_child(stage)
	var at: Array = [3.5, 5.3, 7.9, 9.9, 13.6, 17.4] if home == "istanbul" else [3.5, 6.4, 10.6, 15.0, 20.0, 27.0]
	var turns := [0.0, 0.12, -0.1, 0.05, 0.0, 0.1]
	for i in range(stage.people_at.size(), at.size()):
		stage.people_at.append(at[i])
		stage._build_person(i)
	var spots: Array[Dictionary] = []
	var people: Array[Dictionary] = []
	for i in at.size():
		spots.append({"x": at[i], "back": 0.02, "turn": turns[i]})
		people.append({"bend": 0.6 if i == 1 else 0.04, "kick": 0.0, "bob": float(i)})
	stage.arrange(spots)
	stage.pose(people, 2.0)
	# The lamp standard that would stand before the third angler goes.
	for mi: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		if absf(mi.position.x - stage.lamp_first) < 1.0 and mi.position.y > 2.0:
			mi.visible = false
	var cam := Camera3D.new()
	_vp.add_child(cam)
	cam.position = Vector3(-0.55, 2.25, 1.35)
	cam.rotation = Vector3(0.0, deg_to_rad(68.0), 0.0)
	cam.near = 0.1
	cam.far = 400.0
	var tall := 2.0 * 0.1 * tan(deg_to_rad(FOV * 0.5))
	cam.set_frustum(tall, Vector2(0.0, (HORIZON - 0.5) * tall), 0.1, 400.0)
	cam.current = true
	_sun.directional_shadow_max_distance = 40.0
	for l: OmniLight3D in stage._lights:
		l.visible = false
	stage._lamp_mat.emission_enabled = false
	# What the title draws itself: the lines from the tips. The picture is
	# mirrored by the packer, so x runs from the right here.
	var tips: Array = []
	for i in at.size():
		var p := stage.tip_water(i)
		var s := cam.unproject_position(Vector3(p.x, p.y, -p.z)) / Vector2(NEAR_PX)
		var reach := 9.0 + 3.0 * float(i % 3)
		var w := cam.unproject_position(Vector3(p.x - 1.0, 0.0, -p.z - reach)) / Vector2(NEAR_PX)
		tips.append([snappedf(1.0 - s.x, 0.0001), snappedf(s.y, 0.0001), snappedf(1.0 - w.x, 0.0001), snappedf(w.y, 0.0001)])
	print("TIPS ", JSON.stringify(tips))
	await _sky_light(20, Vector3(0.93, 0.0, 0.37))
	_light_from(Vector3(-0.17, 0.17, -0.97))   # ahead and to the side: it draws the faces' edges
	await _shoot("low")
	_light_from(Vector3(-0.35, 0.75, -0.45))
	await _shoot("high")
	_sun.visible = false
	for l: OmniLight3D in stage._lights:
		l.visible = true
		l.shadow_enabled = true
		l.light_color = Color.WHITE
		l.light_energy = 1.6
	var fill := OmniLight3D.new()             # the lamp whose post is hidden, from this side
	fill.omni_range = 9.0
	fill.light_energy = 1.2
	fill.position = Vector3(2.8, 4.6, -2.8)
	stage.add_child(fill)
	stage._lamp_mat.emission_enabled = true
	stage._lamp_mat.emission = Color.WHITE
	await _shoot("lamp")


# ----------------------------------------------------------------- title

## The title looks level at the water's edge from this far, so that a metre
## at the jetty's front is as big wherever it is on the picture (TitleWater).
const SIDE_M := 14.0
const EYE_Y := 0.8
const DECK_Y := 0.55
const SEA_FLOOR := -3.15
const LAMP_AT := Vector3(2.02, DECK_Y + 0.50, -0.45)

var _solids: Node3D


## The camera whose picture shows `part` of the plane of the jetty's front, in
## metres (y up, 0 the water's surface), at px a metre.
func _side_view(part: Rect2, px: float) -> void:
	_vp.size = Vector2i(part.size * px)
	var cam := Camera3D.new()
	_vp.add_child(cam)
	var near := 0.5
	var mid := part.get_center()
	cam.position = Vector3(mid.x, EYE_Y, SIDE_M)
	cam.set_frustum(part.size.y * near / SIDE_M, Vector2(0.0, (mid.y - EYE_Y) * near / SIDE_M), near, 80.0)
	cam.current = true
	_sun.directional_shadow_max_distance = 40.0
	_solids = Node3D.new()
	_vp.add_child(_solids)


func _solid(mesh: Mesh, mat: Material, at: Vector3, turn := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(turn, at)
	_solids.add_child(mi)
	return mi


func _block(size: Vector3, mat: Material, at: Vector3, turn := Basis.IDENTITY) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _solid(b, mat, at, turn)


func _log(from: Vector3, to: Vector3, r0: float, r1: float, mat: Material, sides := 18) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = from.distance_to(to)
	c.radial_segments = sides
	return _solid(c, mat, (from + to) * 0.5, Basis(Quaternion(Vector3.UP, (to - from).normalized())))


func _wood(tint: Color, tile_m: float) -> StandardMaterial3D:
	var m := _plain(tint, 0.85)
	m.albedo_texture = load("res://assets/3d/weathered_brown_planks/diff.webp")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile_m
	return m


func _plain(col: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


## The three lights a picture is relit from, then the lantern's own.
func _side_lights(lamp: bool) -> void:
	await _sky_light(20, Vector3(0, 0, 1))
	_light_from(Vector3(-0.86, 0.20, -0.30))     # low, from the far shore on the left: it draws the edges
	await _shoot("low")
	_light_from(Vector3(-0.42, 0.80, 0.42))
	await _shoot("high")
	_sun.visible = false
	if lamp:
		var l := OmniLight3D.new()
		l.position = LAMP_AT + Vector3(0.0, 0.0, 0.16)
		l.omni_range = 5.0
		l.omni_attenuation = 1.3
		l.light_energy = 2.2
		l.shadow_enabled = true
		_vp.add_child(l)
	await _shoot("lamp")


func _jetty() -> void:
	_rng.seed = 11
	_side_view(Rect2(-0.40, -3.35, 4.9, 4.9), 480.0)
	var grey := _wood(Color(1.0, 0.94, 0.86), 0.9)
	var worn := _wood(Color(0.78, 0.70, 0.62), 0.9)
	var pile := Stage3D.pbr_material("rock_face_03", Color(0.62, 0.50, 0.40), 1.0)
	pile.uv1_scale = Vector3(4.0, 0.45, 4.0)      # drawn out along the pile: old grain
	var green := Stage3D.pbr_material("rock_face_03", Color(0.42, 0.50, 0.30), 0.5)
	# The deck: planks across it with their ends to the front, a little uneven.
	var x := -0.02
	while x < 7.0:
		var w := _rng.randf_range(0.125, 0.155)
		var out := _rng.randf_range(-0.018, 0.022)
		_block(Vector3(w - 0.010, 0.05, 1.9), grey if _rng.randf() < 0.7 else worn, Vector3(x + w * 0.5, DECK_Y - 0.025 + _rng.randf_range(-0.003, 0.003), -0.95 + out), Basis(Vector3.UP, _rng.randf_range(-0.006, 0.006)))
		x += w
	for z: float in [-0.10, -1.75]:
		_block(Vector3(7.0, 0.19, 0.09), worn, Vector3(3.56, DECK_Y - 0.15, z))
	# The piles, in pairs, with braces and a belt of mussels and weed.
	for i in 4:
		var px := 0.20 + 1.72 * i
		for z: float in [-0.20, -1.62]:
			var top := DECK_Y - 0.06
			if i == 0:
				top = DECK_Y + (0.62 if z > -1.0 else 0.50)
			_log(Vector3(px, -0.12, z), Vector3(px + 0.01, top, z), 0.105, 0.098, pile, 22)
			_log(Vector3(px - 0.02, SEA_FLOOR - 0.2, z), Vector3(px, -0.12, z), 0.122, 0.106, green, 22)
			_belt(Vector3(px, 0.0, z), 0.11)
		_block(Vector3(0.10, 0.16, 1.75), worn, Vector3(px, DECK_Y - 0.33, -0.92))
	for i in 3:
		var a := Vector3(0.20 + 1.72 * i, -0.75, -0.30)
		_log(a, a + Vector3(1.72, 0.92, 0.0), 0.045, 0.045, pile, 10)
	# A rope round the first pile, and its loose end.
	var hemp := _plain(Color(0.40, 0.30, 0.18), 0.95)
	for k in 5:
		var t := TorusMesh.new()
		t.inner_radius = 0.100
		t.outer_radius = 0.130
		t.rings = 30
		t.ring_segments = 8
		_solid(t, hemp, Vector3(0.205, DECK_Y + 0.27 + 0.027 * k, -0.20), Basis(Vector3.RIGHT, _rng.randf_range(-0.07, 0.07)) * Basis(Vector3.BACK, _rng.randf_range(-0.07, 0.07)))
	var hang: Array[Vector3] = []
	for k in 9:
		var u := k / 8.0
		hang.append(Vector3(0.305 + 0.02 * u, DECK_Y + 0.30 - 0.29 * u, -0.17 + 0.03 * sin(u * 7.0)))
	for k in hang.size() - 1:
		_log(hang[k], hang[k + 1], 0.013, 0.013, hemp, 8)
	# What the angler brought: a bucket, a crate with the lantern, a net.
	var tin := _plain(Color(0.30, 0.43, 0.52), 0.42, 0.25)
	var bucket := CylinderMesh.new()
	bucket.top_radius = 0.155
	bucket.bottom_radius = 0.115
	bucket.height = 0.29
	bucket.radial_segments = 30
	_solid(bucket, tin, Vector3(1.52, DECK_Y + 0.145, -0.50))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.148
	rim.outer_radius = 0.164
	_solid(rim, _plain(Color(0.62, 0.68, 0.72), 0.35, 0.5), Vector3(1.52, DECK_Y + 0.29, -0.50))
	for k in 3:
		_block(Vector3(0.52, 0.095, 0.02), worn, Vector3(2.05, DECK_Y + 0.055 + 0.113 * k, -0.28))
		_block(Vector3(0.02, 0.095, 0.38), worn, Vector3(1.79, DECK_Y + 0.055 + 0.113 * k, -0.47))
	for e: float in [1.81, 2.29]:
		_block(Vector3(0.035, 0.335, 0.03), grey, Vector3(e, DECK_Y + 0.168, -0.265))
	_block(Vector3(0.54, 0.02, 0.40), grey, Vector3(2.05, DECK_Y + 0.345, -0.47))
	_lantern(LAMP_AT)
	_cat(Vector3(2.78, DECK_Y, -0.52))
	print("LAMP ", LAMP_AT)
	await _side_lights(true)


## A tabby that waits for its share, sitting, looking at the angler.
func _cat(at: Vector3) -> void:
	var fur := Stage3D.pbr_material("rock_face_03", Color(0.74, 0.50, 0.31), 0.30)
	fur.uv1_scale = Vector3(2.2, 14.0, 2.2)       # stripes round it
	fur.normal_scale = 0.35
	var pale := _plain(Color(0.86, 0.76, 0.64), 0.9)
	var part := func(c: Vector3, size: Vector3, mat: Material, turn := 0.0) -> void:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 28
		ball.rings = 16
		_solid(ball, mat, at + c, Basis(Vector3.BACK, turn) * Basis.from_scale(size))
	part.call(Vector3(0.055, 0.095, 0.0), Vector3(0.23, 0.20, 0.17), fur)               # haunches
	part.call(Vector3(0.010, 0.185, 0.0), Vector3(0.155, 0.27, 0.135), fur, -0.30)      # back
	part.call(Vector3(0.060, 0.150, 0.0), Vector3(0.165, 0.20, 0.150), fur, -0.45)      # the small of it
	part.call(Vector3(-0.040, 0.205, 0.0), Vector3(0.105, 0.20, 0.105), pale, -0.10)    # chest
	for z: float in [-0.032, 0.032]:
		_log(at + Vector3(-0.055, 0.19, z), at + Vector3(-0.075, 0.018, z), 0.028, 0.019, fur, 14)
		part.call(Vector3(-0.088, 0.015, z), Vector3(0.060, 0.032, 0.040), pale)
	part.call(Vector3(-0.060, 0.350, 0.0), Vector3(0.125, 0.112, 0.122), fur)           # head
	part.call(Vector3(-0.112, 0.330, 0.0), Vector3(0.052, 0.046, 0.062), pale)          # muzzle
	part.call(Vector3(-0.137, 0.338, 0.0), Vector3(0.014, 0.012, 0.018), _plain(Color(0.45, 0.20, 0.18)))
	for z: float in [-1.0, 1.0]:
		_log(at + Vector3(-0.045, 0.385, 0.038 * z), at + Vector3(-0.040, 0.442, 0.050 * z), 0.027, 0.002, fur, 12)
		part.call(Vector3(-0.111, 0.362, 0.030 * z), Vector3(0.016, 0.020, 0.018), _plain(Color(0.05, 0.08, 0.04), 0.1))
	var last := Vector3(0.15, 0.03, 0.03)
	for k in range(1, 15):
		var u := k / 14.0
		var next := Vector3(0.15 + 0.10 * sin(u * 2.4), 0.03 + 0.012 * u, 0.03 + 0.24 * u * (1.0 - 0.45 * u))
		_log(at + last, at + next, 0.021 - 0.006 * u, 0.0205 - 0.006 * u, fur, 12)
		last = next


func _lantern(at: Vector3) -> void:
	var iron := _plain(Color(0.13, 0.15, 0.15), 0.5, 0.4)
	var foot := at + Vector3(0, -0.145, 0)
	_log(foot, foot + Vector3(0, 0.045, 0), 0.070, 0.062, iron)
	_log(foot + Vector3(0, 0.205, 0), foot + Vector3(0, 0.245, 0), 0.062, 0.040, iron)
	_log(foot + Vector3(0, 0.245, 0), foot + Vector3(0, 0.275, 0), 0.026, 0.022, iron)
	for k in 4:
		var d := Vector3(cos(TAU * k / 4.0 + 0.5), 0, sin(TAU * k / 4.0 + 0.5)) * 0.060
		_log(foot + d + Vector3(0, 0.04, 0), foot + d + Vector3(0, 0.21, 0), 0.0045, 0.0045, iron, 6)
	var glass := _plain(Color(0.92, 0.88, 0.74), 0.12)
	glass.emission_enabled = true
	glass.emission = Color(0.02, 0.02, 0.02)
	_log(foot + Vector3(0, 0.045, 0), foot + Vector3(0, 0.205, 0), 0.046, 0.046, glass)
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.062
	hoop.outer_radius = 0.069
	_solid(hoop, iron, foot + Vector3(0, 0.275, 0), Basis(Vector3.RIGHT, PI * 0.5))


## Mussels and weed round a pile between low water and high.
func _belt(at: Vector3, r: float) -> void:
	var shell := SphereMesh.new()
	shell.radius = 0.5
	shell.height = 1.0
	shell.radial_segments = 10
	shell.rings = 6
	for i in 170:
		var a := _rng.randf() * TAU
		var h := _rng.randfn(-0.34, 0.20)
		if h > 0.05 or h < -1.0:
			continue
		var out := Vector3(cos(a), 0, sin(a))
		var turn := Basis(Quaternion(Vector3.UP, out)) * Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5))
		_solid(shell, _plain(Color(0.10, 0.12, 0.17).lerp(Color(0.24, 0.22, 0.24), _rng.randf()), 0.35), at + out * r + Vector3(0, h, 0), turn * Basis.from_scale(Vector3(0.026, 0.040, 0.058) * _rng.randf_range(0.7, 1.25)))
	for i in 26:
		var a := _rng.randf() * TAU
		var h := _rng.randf_range(-2.3, -0.5)
		_blade(at + Vector3(cos(a) * r, h, sin(a) * r), _rng.randf_range(0.10, 0.26), 0.028, Color(0.22, 0.32, 0.14).lerp(Color(0.40, 0.30, 0.13), _rng.randf()))


## A leaf of weed: a ribbon that narrows and leans.
func _blade(at: Vector3, tall: float, wide: float, col: Color, lean := 0.6) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
	var bend := _rng.randf_range(-lean, lean)
	var n := 7
	for k in n + 1:
		var u := float(k) / n
		var c := Vector3(bend * tall * u * u, tall * u, 0.10 * tall * sin(u * 5.0))
		var w := wide * 0.5 * (1.0 - 0.8 * u * u)
		for side: float in [-1.0, 1.0]:
			st.set_normal((yaw * Vector3(0.4 * side, 0.3, 1.0)).normalized())
			st.add_vertex(yaw * (c + Vector3(w * side, 0, 0)))
	for k in n:
		for idx: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(k * 2 + idx)
	var mat := _plain(col, 0.6)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.backlight_enabled = true
	mat.backlight = col * 0.5
	_solid(st.commit(), mat, at)


## The figure at the jetty's end, with the rod's handle in its hands; the
## title draws the rest of the rod, which bends.
func _angler(figure: String) -> void:
	var part := Rect2(-0.22, 0.45, 1.6, 2.0)
	_side_view(part, 600.0)
	var p := Person3D.make(figure)
	_solids.add_child(p)
	p.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-60.0)), Vector3(0.78, DECK_Y, -0.62))
	p.pose_body(0.05, 0.0, Vector2(0.05, 0.16), 0.0)
	var dir := Vector3(0.08, 0.34, 0.94).normalized()
	var hand := Stage3D.HANDS + Vector3(0.02, 0.05, 0.02)
	p.pose_hand("R", hand, dir)
	p.pose_hand("L", hand + dir * Stage3D.FORE_M * 0.80, dir)
	var held := Node3D.new()
	p.add_child(held)
	var keep := _solids
	_solids = held
	var cork := _plain(Color(0.70, 0.50, 0.32), 0.85)
	var dark := _plain(Color(0.08, 0.09, 0.11), 0.3)
	_log(hand - dir * Stage3D.BUTT_M, hand + dir * 0.07, 0.0145, 0.0140, cork)
	_log(hand + dir * 0.07, hand + dir * 0.20, 0.0125, 0.0125, dark)
	_log(hand + dir * 0.20, hand + dir * 0.40, 0.0140, 0.0105, cork)
	# The reel under the seat: a spool, its foot and the handle.
	var down := (Vector3.DOWN - dir * Vector3.DOWN.dot(dir)).normalized()
	var reel := hand + dir * 0.13 + down * 0.085
	_log(hand + dir * 0.13, reel, 0.007, 0.010, dark)
	_log(reel - dir * 0.035, reel + dir * 0.045, 0.030, 0.026, _plain(Color(0.72, 0.74, 0.76), 0.25, 0.7))
	_log(reel - dir * 0.060, reel - dir * 0.035, 0.034, 0.034, dark)
	_solids = keep
	var cam := _vp.get_camera_3d()
	await process_frame
	for q: Array in [["GRIP", hand + dir * 0.40], ["REEL", reel + dir * 0.05], ["ALONG", hand + dir * 1.40]]:
		var at := cam.unproject_position(p.transform * (q[1] as Vector3)) / Vector2(_vp.size)
		print("%s %.4f %.4f m" % [q[0], part.position.x + at.x * part.size.x, part.end.y - at.y * part.size.y])
	# The deck under the feet, unseen, so that they are shaded by it.
	var deck := _block(Vector3(6.0, 0.05, 1.9), _plain(Color(0.5, 0.45, 0.4)), Vector3(3.0, DECK_Y - 0.026, -0.95))
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	await _side_lights(true)


## The sea floor: sand, stones and sea grass, going off into the distance; the
## last render is how far each point is.
func _bed() -> void:
	_rng.seed = 23
	_side_view(Rect2(-7.2, -3.42, 14.4, 1.92), 284.4)
	var sand := Stage3D.pbr_material("coast_sand_01", Color(0.92, 0.88, 0.78), 1.7)
	var stone := Stage3D.pbr_material("rock_face_03", Color(0.78, 0.82, 0.74), 0.8)
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.45
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 34)
	plane.subdivide_width = 240
	plane.subdivide_depth = 140
	var st := SurfaceTool.new()
	st.create_from(plane, 0)
	var arrays := st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].y = 0.16 * noise.get_noise_2d(verts[i].x, verts[i].z * 1.4) + 0.012 * sin(verts[i].x * 9.0 + 3.0 * noise.get_noise_2d(verts[i].x * 2.0, verts[i].z * 2.0))
	arrays[Mesh.ARRAY_VERTEX] = verts
	var bumpy := ArrayMesh.new()
	bumpy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(bumpy, 0)
	st.generate_normals()
	st.generate_tangents()
	_solid(st.commit(), sand, Vector3(0, SEA_FLOOR, -15.5))
	for h: Array in [[-5.9, -1.4, 1.5], [-4.6, -3.4, 1.9], [-1.9, -5.0, 1.7], [0.9, -2.6, 0.9], [2.7, -5.6, 2.3], [5.6, -2.2, 1.4], [6.8, -4.4, 2.2], [-8.5, -6.0, 2.6], [9.5, -7.0, 2.8]]:
		for k in 7:
			var size: float = float(h[2]) * _rng.randf_range(0.25, 0.75)
			_solid(Rocks3D.boulder_mesh(40 + k), stone, Vector3(float(h[0]) + _rng.randfn(0.0, 0.5) * float(h[2]), SEA_FLOOR + size * 0.16, float(h[1]) + _rng.randfn(0.0, 0.35)),
				Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * 0.72, size * 0.9)))
	for c: Array in [[-6.6, -0.7, 0.9], [-3.6, -1.6, 1.1], [-2.6, -4.4, 1.2], [1.7, -3.2, 1.0], [3.9, -1.2, 0.8], [6.2, -1.0, 1.0], [4.8, -5.0, 1.3], [-0.4, -7.0, 1.2], [-5.4, -5.2, 1.2]]:
		for k in 46:
			var tall: float = float(c[2]) * _rng.randf_range(0.30, 0.95)
			_blade(Vector3(float(c[0]) + _rng.randfn(0.0, 0.34), SEA_FLOOR - 0.02, float(c[1]) + _rng.randfn(0.0, 0.25)), tall, 0.045, Color(0.16, 0.30, 0.13).lerp(Color(0.36, 0.42, 0.17), _rng.randf()), 0.35)
	await _side_lights(false)
	var far := Shader.new()
	far.code = "shader_type spatial; render_mode unshaded, cull_disabled; varying float d; void vertex() { d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; } void fragment() { ALBEDO = vec3(clamp((d - 12.0) / 24.0, 0.0, 1.0)); }"
	var mat := ShaderMaterial.new()
	mat.shader = far
	for mi: MeshInstance3D in _solids.get_children():
		mi.material_override = mat
	await _shoot("aux")


# ------------------------------------------------------------------ far

var _st: SurfaceTool     ## the solids in their colours
var _aux: SurfaceTool    ## the same solids: red a lit window, green how far
var _rng := RandomNumberGenerator.new()
var _depth := 0.0


func _far(home: String) -> void:
	_vp.size = FAR_PX
	_rng.seed = 5
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_aux = SurfaceTool.new()
	_aux.begin(Mesh.PRIMITIVE_TRIANGLES)
	if home == "istanbul":
		_istanbul()
	else:
		_sesimbra()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var solid := MeshInstance3D.new()
	solid.mesh = _st.commit()
	solid.material_override = mat
	_vp.add_child(solid)
	var flat := mat.duplicate() as StandardMaterial3D
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cam := Camera3D.new()
	_vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = FAR_M.y
	cam.near = 1.0
	cam.far = 3000.0
	cam.position = Vector3(FAR_M.x * 0.5, FAR_M.y * 0.5, 900.0)
	cam.current = true
	_sun.directional_shadow_max_distance = 2400.0
	_sun.shadow_bias = 0.4
	await _sky_light(24, Vector3(0, 0, 1))
	_light_from(Vector3(-0.72, 0.2, -0.22))   # the picture is mirrored: from the far left there
	await _shoot("low")
	_light_from(Vector3(-0.5, 0.75, 0.55))
	await _shoot("high")
	var marks := MeshInstance3D.new()
	marks.mesh = _aux.commit()
	marks.material_override = flat
	_vp.add_child(marks)
	solid.visible = false
	_sun.visible = false
	await _shoot("aux")


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, glow := 0.0) -> void:
	var n := (b - a).cross(d - a).normalized()
	for v: Vector3 in [a, b, c, a, c, d]:
		_st.set_color(col)
		_st.set_normal(-n)
		_st.add_vertex(v)
		_aux.set_color(Color(glow, _depth, 0.0))
		_aux.add_vertex(v)


## A box standing on y with its front at z, seen from +z.
func _box(x: float, y: float, z: float, w: float, h: float, d: float, col: Color) -> void:
	var p := Vector3(x, y, z)
	_quad(p, p + Vector3(0, h, 0), p + Vector3(w, h, 0), p + Vector3(w, 0, 0), col)
	_quad(p + Vector3(0, 0, -d), p + Vector3(0, h, -d), p + Vector3(0, h, 0), p, col)
	_quad(p + Vector3(w, 0, 0), p + Vector3(w, h, 0), p + Vector3(w, h, -d), p + Vector3(w, 0, -d), col)
	_quad(p + Vector3(0, h, 0), p + Vector3(0, h, -d), p + Vector3(w, h, -d), p + Vector3(w, h, 0), col)


## A tiled roof over a box: a ridge along x, with eaves.
func _roof(x: float, y: float, z: float, w: float, h: float, d: float, col: Color) -> void:
	var e := 0.5
	var a := Vector3(x - e, y, z + e)
	var b := Vector3(x + w + e, y, z + e)
	var c := Vector3(x + w + e, y, z - d - e)
	var f := Vector3(x - e, y, z - d - e)
	var hip := minf(w * 0.3, h * 1.2)
	var r0 := Vector3(x + hip, y + h, z - d * 0.5)
	var r1 := Vector3(x + w - hip, y + h, z - d * 0.5)
	_quad(a, r0, r1, b, col)
	_quad(c, r1, r0, f, col)
	_quad(f, r0, r0, a, col)
	_quad(b, r1, r1, c, col)


## A solid of revolution about the upright through (x, z): profile holds
## (radius, height) from the foot up.
func _turned(x: float, y: float, z: float, profile: Array, col: Color, sides := 24) -> void:
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		for s in sides:
			var t0 := TAU * s / sides
			var t1 := TAU * (s + 1) / sides
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var foot := Vector3(x, y, z)
			_quad(foot + d1 * p.x + Vector3(0, p.y, 0), foot + d1 * q.x + Vector3(0, q.y, 0), foot + d0 * q.x + Vector3(0, q.y, 0), foot + d0 * p.x + Vector3(0, p.y, 0), col)


func _dome(x: float, y: float, z: float, r: float, col: Color, finial := true) -> void:
	var p: Array = []
	for i in 10:
		var a := PI * 0.5 * i / 9.0
		p.append(Vector2(r * cos(a), r * 0.92 * sin(a)))
	_turned(x, y, z, p, col)
	if finial:
		_turned(x, y + r * 0.9, z, [Vector2(r * 0.03, 0), Vector2(r * 0.05, r * 0.12), Vector2(r * 0.02, r * 0.2), Vector2(0.0, r * 0.38)], Color("c9a95a"), 6)


func _windows(x: float, y: float, z: float, w: float, h: float, floor_m: float, lit: float, col := Color("3b4656")) -> void:
	var fy := y + floor_m * 0.3
	while fy + floor_m * 0.62 < y + h:
		var n := maxi(int(w / 3.1), 1)
		var step := w / n
		for i in n:
			var wx := x + step * (i + 0.5) - 0.65
			_quad(Vector3(wx, fy, z + 0.12), Vector3(wx, fy + floor_m * 0.55, z + 0.12), Vector3(wx + 1.3, fy + floor_m * 0.55, z + 0.12), Vector3(wx + 1.3, fy, z + 0.12),
				col, _rng.randf_range(0.55, 1.0) if _rng.randf() < lit else 0.0)
		fy += floor_m


## A house of 2 to 6 floors with its roof or terrace.
func _house(x: float, y: float, z: float, w: float, floors: int, col: Color, roof: Color, tiled: bool, lit: float) -> void:
	var h := floors * 3.2
	var d := _rng.randf_range(8.0, 13.0)
	_box(x, y - 14.0, z, w, h + 14.0, d, col)
	_windows(x, y, z, w, h, 3.2, lit)
	if tiled:
		_roof(x, y + h, z, w, _rng.randf_range(2.0, 3.6), d, roof)
	else:
		_box(x - 0.3, y + h, z + 0.3, w + 0.6, 0.7, d, col.darkened(0.12))
		if _rng.randf() < 0.5:
			_box(x + w * 0.3, y + h, z - 3.0, 2.6, 2.4, 3.0, col.darkened(0.2))


func _cypress(x: float, y: float, z: float, h: float) -> void:
	var g := Color("33503c").lerp(Color("4a6644"), _rng.randf())
	_turned(x, y, z, [Vector2(0.4, 0), Vector2(h * 0.13, h * 0.16), Vector2(h * 0.12, h * 0.45), Vector2(h * 0.06, h * 0.8), Vector2(0.0, h)], g, 7)


func _tree(x: float, y: float, z: float, r: float) -> void:
	var g := Color("4c6a42").lerp(Color("6d8450"), _rng.randf())
	for i in 4:
		_turned(x + _rng.randf_range(-r, r) * 0.7, y + r * _rng.randf_range(0.2, 0.7), z + i * 0.4,
			[Vector2(0.0, -r * 0.6), Vector2(r * 0.7, -r * 0.2), Vector2(r * 0.75, r * 0.25), Vector2(r * 0.4, r * 0.65), Vector2(0.0, r * 0.75)], g, 8)


## A slope of land from the shore (z_front) back to z_back, its height by h(x).
func _land(x0: float, x1: float, z_front: float, z_back: float, height: Callable, col: Color) -> void:
	var n := 60
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var b := lerpf(x0, x1, float(i + 1) / n)
		for k in 6:
			var s0 := k / 6.0
			var s1 := (k + 1) / 6.0
			var up := func(x: float, s: float) -> Vector3: return Vector3(x, float(height.call(x)) * smoothstep(0.0, 1.0, s) + 2.0, lerpf(z_front, z_back, s))
			_quad(up.call(a, s0), up.call(a, s1), up.call(b, s1), up.call(b, s0), col)
		_quad(Vector3(a, 0, z_front), Vector3(a, 2, z_front), Vector3(b, 2, z_front), Vector3(b, 0, z_front), Color("a89a80"))
		_quad(Vector3(a, 0, z_back), Vector3(a, float(height.call(a)) + 2.0, z_back), Vector3(b, float(height.call(b)) + 2.0, z_back), Vector3(b, 0, z_back), col)


## Houses over a slope like _land's, the far ones first. keep(x, s) says
## where one may stand.
func _town(count: int, x0: float, x1: float, z_front: float, z_back: float, height: Callable, walls: Array, roofs: Array, tiled: float, floors: Vector2i, lit: float, keep: Callable) -> void:
	var spots: Array = []
	for i in count:
		spots.append(Vector2(_rng.randf_range(x0, x1), pow(_rng.randf(), 0.9)))
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	for p: Vector2 in spots:
		if not keep.call(p.x, p.y):
			continue
		var y := float(height.call(p.x)) * smoothstep(0.0, 1.0, p.y) + 2.0
		var z := lerpf(z_front, z_back, p.y)
		if _rng.randf() < 0.13:
			_tree(p.x, y, z, _rng.randf_range(3.0, 5.5))
			continue
		_house(p.x, y, z, _rng.randf_range(8.0, 15.0), _rng.randi_range(floors.x, floors.y), (walls[_rng.randi() % walls.size()] as Color).lerp(Color("cfc4b4"), _rng.randf() * 0.35),
			(roofs[_rng.randi() % roofs.size()] as Color).darkened(_rng.randf() * 0.15), _rng.randf() < tiled, lit)


const WALLS: Array = [Color("d9cbb4"), Color("cfae90"), Color("c99b83"), Color("dfd6c8"), Color("b7a08e"), Color("c7b9a2"), Color("a9b0ab"), Color("d8b99a")]
const TILES: Array = [Color("a65b43"), Color("b46a4c"), Color("94523f"), Color("a9705a")]
const STONE := Color("cdbfa6")
const LEAD := Color("8b98a3")


## A sultan's mosque: a great dome on half domes over a square hall, corner
## turrets, a domed court before it and four minarets.
func _mosque(x: float, y: float, z: float, s: float) -> void:
	_box(x - 30 * s, y - 20, z, 60 * s, 20 + 15 * s, 60 * s, STONE)
	_windows(x - 28 * s, y, z, 56 * s, 14 * s, 6.5 * s, 0.75, Color("4a4d52"))
	_box(x - 24 * s, y + 15 * s, z - 5 * s, 48 * s, 8 * s, 50 * s, STONE.lightened(0.05))
	_windows(x - 22 * s, y + 15 * s, z - 5 * s, 44 * s, 8 * s, 7.0 * s, 0.9, Color("4a4d52"))
	for side: float in [-1.0, 1.0]:
		_dome(x + side * 15 * s, y + 22 * s, z - 14 * s, 8.5 * s, LEAD, false)
		_turned(x + side * 23 * s, y + 15 * s, z - 6 * s, [Vector2(2.6 * s, 0), Vector2(2.6 * s, 12 * s), Vector2(3.0 * s, 12 * s)], STONE, 8)
		_dome(x + side * 23 * s, y + 27 * s, z - 6 * s, 3.0 * s, LEAD)
	_dome(x, y + 21 * s, z - 12 * s, 13 * s, LEAD, false)
	_turned(x, y + 23 * s, z - 28 * s, [Vector2(15.4 * s, 0), Vector2(15.4 * s, 9 * s), Vector2(16.2 * s, 9.4 * s)], STONE, 32)
	for i in 24:
		var a := PI * (i + 0.5) / 24.0
		var at := Vector3(x + cos(a) * 15.6 * s, y + 25.5 * s, z - 28 * s + sin(a) * 15.6 * s)
		_box(at.x - 0.7 * s, at.y, at.z, 1.4 * s, 4.6 * s, 0.4, Color("4a4d52"))
	_dome(x, y + 32 * s, z - 28 * s, 15.8 * s, LEAD)
	# The court: a wall with a row of little domes.
	_box(x + 30 * s, y - 20, z - 6 * s, 34 * s, 20 + 9 * s, 34 * s, STONE.darkened(0.04))
	for i in 5:
		_dome(x + (34 + 6.6 * i) * s, y + 9 * s, z - 9 * s, 3.2 * s, LEAD, false)
	for m: Array in [[-33.0, 0.0, 1.0], [33.0, 0.0, 1.0], [-33.0, -52.0, 0.92], [65.0, -8.0, 0.80]]:
		_minaret(x + m[0] * s, y, z + m[1] * s, 76.0 * s * m[2], s)


func _minaret(x: float, y: float, z: float, h: float, s: float) -> void:
	var r := 1.9 * s
	var p: Array = [Vector2(r * 1.5, -20), Vector2(r * 1.5, h * 0.2), Vector2(r, h * 0.25)]
	for b: float in [0.52, 0.70]:
		p.append_array([Vector2(r * 0.95, h * (b - 0.02)), Vector2(r * 1.75, h * b), Vector2(r * 1.75, h * (b + 0.022)), Vector2(r * 0.88, h * (b + 0.022))])
	p.append(Vector2(r * 0.85, h * 0.84))
	_turned(x, y, z, p, STONE.lightened(0.06), 12)
	_turned(x, y + h * 0.84, z, [Vector2(r * 1.02, 0), Vector2(r * 0.6, h * 0.07), Vector2(0, h * 0.16)], LEAD, 12)


## The Galata Tower: a round shaft with rows of windows, the arcade under
## the balcony, two set-back storeys and the cone.
func _galata(x: float, y: float, z: float, s: float) -> void:
	var stone := Color("c4b195")
	_turned(x, y, z, [Vector2(8.6 * s, -24), Vector2(8.3 * s, 40 * s), Vector2(9.0 * s, 41 * s), Vector2(9.0 * s, 42.4 * s)], stone, 32)
	for ring: Array in [[7.0, 7], [15.0, 7], [23.0, 7], [31.0, 9]]:
		for i in int(ring[1]):
			var a := PI * (i + 0.5) / int(ring[1])
			_box(x + cos(a) * 8.6 * s - 0.6 * s, y + ring[0] * s, z + sin(a) * 8.6 * s, 1.2 * s, 2.8 * s, 0.3, Color("4a4038"))
	_turned(x, y + 42.4 * s, z, [Vector2(7.8 * s, 0), Vector2(7.8 * s, 6.5 * s), Vector2(8.6 * s, 6.8 * s)], stone.lightened(0.05), 32)
	for i in 11:
		var a := PI * (i + 0.5) / 11.0
		var at := Vector3(x + cos(a) * 8.0 * s, y + 43.2 * s, z + sin(a) * 8.0 * s)
		_quad(at + Vector3(-0.75 * s, 0, 0.1), at + Vector3(-0.75 * s, 4.4 * s, 0.1), at + Vector3(0.75 * s, 4.4 * s, 0.1), at + Vector3(0.75 * s, 0, 0.1), Color("4a4038"), 1.0)
	_turned(x, y + 49.2 * s, z, [Vector2(6.6 * s, 0), Vector2(6.6 * s, 3.6 * s), Vector2(7.6 * s, 3.8 * s)], stone, 32)
	_turned(x, y + 53.0 * s, z, [Vector2(7.6 * s, 0), Vector2(3.4 * s, 9.5 * s), Vector2(0.0, 17.5 * s)], Color("5c6b78"), 32)
	_turned(x, y + 70.0 * s, z, [Vector2(0.25 * s, 0), Vector2(0.4 * s, 1.2 * s), Vector2(0, 4 * s)], Color("c9a95a"), 6)


## In the baked picture x runs from the right: 0 is the picture's right edge.
func _istanbul() -> void:
	# Far hills with the city on them, pale with distance.
	_depth = 0.85
	var far := func(x: float) -> float: return 34.0 + 9.0 * sin(x * 0.011 + 1.0) + 6.0 * sin(x * 0.027) + 3.0 * sin(x * 0.06)
	_land(-20, 1020, -900, -1300, far, Color("7b8a74"))
	_town(420, -10, 1010, -900, -1300, far, WALLS, TILES, 0.4, Vector2i(2, 5), 0.2, func(_x: float, _s: float) -> bool: return true)
	# The old city's hills with the mosques.
	_depth = 0.45
	var old := func(x: float) -> float: return 46.0 * exp(-pow((x - 745.0) / 110.0, 2.0)) + 26.0 * exp(-pow((x - 300.0) / 110.0, 2.0)) + 24.0 * exp(-pow((x - 80.0) / 110.0, 2.0)) + 20.0 * exp(-pow((x - 960.0) / 70.0, 2.0)) + 6.0
	_land(-20, 1020, -200, -520, old, Color("74825f"))
	var mosques: Array = [[745.0, 47.0, -470.0, 1.0], [300.0, 27.0, -420.0, 0.62], [75.0, 25.0, -430.0, 0.74]]
	for m: Array in mosques:
		_mosque(m[0], m[1], m[2], m[3])
	_town(620, -10, 1010, -200, -520, old, WALLS, TILES, 0.65, Vector2i(2, 4), 0.32, func(x: float, s: float) -> bool:
		for m: Array in mosques:
			if absf(x - float(m[0]) - 12.0 * float(m[3])) < 62.0 * float(m[3]) and s > 0.56:
				return false
		return true)
	for i in 34:
		var x := 675.0 + _rng.randf() * 160.0
		_cypress(x, float(old.call(x)) * 0.72 + 2.0, -395.0, _rng.randf_range(9.0, 17.0))
	# Galata's hill and its tower.
	_depth = 0.30
	var gal := func(x: float) -> float: return 40.0 * exp(-pow((x - 535.0) / 85.0, 2.0)) + 3.0
	_land(360, 690, -80, -330, gal, Color("74825f"))
	_galata(542, 36, -260, 1.12)
	_town(300, 372, 680, -80, -330, gal, WALLS, TILES, 0.55, Vector2i(3, 6), 0.4,
		func(x: float, s: float) -> bool: return not (absf(x - 535.0) < 17.0 and s > 0.30))
	# The waterfront: tall houses shoulder to shoulder, a quay before them.
	_depth = 0.16
	var x := -12.0
	while x < 1012.0:
		var w := _rng.randf_range(9.0, 17.0)
		if _rng.randf() < 0.10:
			_tree(x + 5.0, 5.0, -22.0, 5.0)
			_tree(x + 11.0, 4.5, -20.0, 4.2)
			x += 15.0
			continue
		var low: bool = absf(x - 760.0) < 130.0
		_house(x, 3.0, -30.0, w - 0.4, _rng.randi_range(2, 3) if low else _rng.randi_range(3, 5), (WALLS[_rng.randi() % WALLS.size()] as Color).lightened(_rng.randf() * 0.12),
			TILES[_rng.randi() % TILES.size()], _rng.randf() < 0.6, 0.55)
		x += w
	_box(-20, 0, 0, 1040, 3.2, 40, Color("a89f90"))
	for i in 26:
		_box(-10 + i * 40.0 + _rng.randf() * 10.0, 3.2, -4.0, 0.5, 7.0, 0.5, Color("3d454c"))
		_quad(Vector3(-10.5 + i * 40.0, 10.0, -3.0), Vector3(-10.5 + i * 40.0, 11.4, -3.0), Vector3(-9.0 + i * 40.0, 11.4, -3.0), Vector3(-9.0 + i * 40.0, 10.0, -3.0), Color("e8e2d0"), 1.0)
	_ferry(835, 0.0, 14.0, 1.0)
	_ferry(610, 0.0, 10.0, -1.0)


## A city ferry side on: a white hull with a dark waterline, two decks of
## windows, the bridge and a buff funnel with a black top.
func _ferry(x: float, y: float, z: float, dir: float) -> void:
	var white := Color("ece8df")
	var l := 56.0
	var pts: Array = [Vector2(-l * 0.5, 5.4), Vector2(-l * 0.44, 0.0), Vector2(l * 0.42, 0.0), Vector2(l * 0.5, 6.0)]
	for i in 3:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		_quad(Vector3(x + dir * a.x, y + a.y, z), Vector3(x + dir * a.x, y + 6.0, z), Vector3(x + dir * b.x, y + 6.0, z), Vector3(x + dir * b.x, y + b.y, z), white)
	_box(x - l * 0.44, y, z + 0.1, l * 0.86, 1.4, 1.0, Color("7a2f2c"))
	_box(x - l * 0.40, y + 6.0, z - 1.0, l * 0.80, 3.4, 9.0, white)
	_windows(x - l * 0.39, y + 6.0, z - 1.0, l * 0.78, 3.4, 3.2, 1.0)
	_box(x - l * 0.33, y + 9.4, z - 1.6, l * 0.62, 3.2, 8.0, white)
	_windows(x - l * 0.32, y + 9.4, z - 1.6, l * 0.60, 3.2, 3.1, 0.9)
	_box(x + dir * l * 0.18 - 3.0, y + 12.6, z - 2.0, 6.0, 3.0, 5.0, white)
	_windows(x + dir * l * 0.18 - 2.8, y + 12.6, z - 2.0, 5.6, 3.0, 2.9, 0.4)
	_turned(x - dir * 3.0, y + 12.6, z - 4.0, [Vector2(1.7, 0), Vector2(1.5, 6.0)], Color("d8a24a"), 12)
	_turned(x - dir * 3.0, y + 18.6, z - 4.0, [Vector2(1.55, 0), Vector2(1.5, 1.6), Vector2(0, 1.6)], Color("24282d"), 12)


const WHITEWASH: Array = [Color("eee9df"), Color("f1ece2"), Color("e7dfd2"), Color("efe4cf"), Color("e3d7c8")]


func _sesimbra() -> void:
	# The Arrabida hills behind the bay.
	_depth = 0.8
	var far := func(x: float) -> float: return 50.0 + 20.0 * sin(x * 0.0085 + 0.4) + 8.0 * sin(x * 0.021) + 4.0 * sin(x * 0.055) + 2.0 * sin(x * 0.13)
	_land(-20, 1020, -900, -1300, far, Color("7d8b69"))
	for i in 420:
		var tx := _rng.randf_range(-10, 1010)
		var s := _rng.randf_range(0.3, 1.0)
		_tree(tx, float(far.call(tx)) * smoothstep(0.0, 1.0, s) + 1.0, lerpf(-900.0, -1300.0, s) + 6.0, _rng.randf_range(2.0, 5.0))
	# The castle hill.
	_depth = 0.42
	var hill := func(x: float) -> float: return 100.0 * exp(-pow((x - 680.0) / 105.0, 2.0)) + 40.0 * exp(-pow((x - 470.0) / 130.0, 2.0)) + 36.0 * exp(-pow((x - 940.0) / 130.0, 2.0)) + 10.0 * exp(-pow((x - 200.0) / 160.0, 2.0)) + 4.0
	_land(-20, 1020, -120, -620, hill, Color("7f8a5c"))
	for i in 420:
		var s := _rng.randf_range(0.35, 0.97)
		var tx := _rng.randf_range(-10, 1010)
		_tree(tx, float(hill.call(tx)) * smoothstep(0.0, 1.0, s) + 1.0, lerpf(-120.0, -620.0, s) + 6.0, _rng.randf_range(1.6, 4.4))
	_castle(680, 99, -604)
	# The white town, stepping down to the bay.
	_depth = 0.24
	_town(900, 420, 1012, -120, -620, hill, WHITEWASH, TILES, 0.85, Vector2i(1, 3), 0.4,
		func(x: float, s: float) -> bool: return s < 0.62 - 0.30 * absf(x - 720.0) / 300.0 and _rng.randf() > s * 0.6)
	_depth = 0.12
	var x := 430.0
	while x < 1012.0:
		var w := _rng.randf_range(9.0, 16.0)
		if absf(x - 830.0) > 40.0:
			_house(x, 5.0, -30.0, w - 0.4, _rng.randi_range(2, 4), WHITEWASH[_rng.randi() % WHITEWASH.size()], TILES[_rng.randi() % TILES.size()], _rng.randf() < 0.7, 0.55)
		x += w
	for i in 16:
		_palm(440.0 + i * 37.0 + _rng.randf() * 8.0, 4.0, -8.0)
	_box(410, 0, 0, 610, 4.2, 30, Color("cfc3ad"))
	# The beach either side of the fort.
	_quad(Vector3(410, 0, 34), Vector3(410, 3.4, 2), Vector3(1020, 3.4, 2), Vector3(1020, 0, 34), Color("e6cfa2"))
	_fort(830, 2.0, 12.0)
	for i in 8:
		_boat(330.0 + i * 88.0 + _rng.randf_range(-12, 12), 50.0 + 4.0 * (i % 3), 1.0 if i % 2 else -1.0, [Color("3f77a8"), Color("c9503f"), Color("e9e2d0"), Color("3b8a72")][i % 4])


## A Moorish castle on its top: a curtain wall with merlons that follows the
## ground, square towers and the keep.
func _castle(x: float, y: float, z: float) -> void:
	var c := Color("c2a97f")
	_box(x - 52, y - 16, z, 104, 24, 26, c)
	for i in 26:
		_box(x - 52 + i * 4.0, y + 8, z, 2.3, 2.2, 1.4, c)
	for t: Array in [[-55.0, 14.0, 10.0], [-22.0, 13.0, 9.0], [20.0, 22.0, 13.0], [45.0, 15.0, 10.0]]:
		_box(x + t[0], y - 16, z + 3.0, t[2], 16 + t[1], 11, c.lightened(0.05))
		for i in int(t[2] / 3.0):
			_box(x + t[0] + i * 3.1, y + t[1], z + 3.0, 1.8, 2.0, 1.2, c.lightened(0.05))
	_quad(Vector3(x - 2, y - 8, z + 0.2), Vector3(x - 2, y - 1, z + 0.2), Vector3(x + 3, y - 1, z + 0.2), Vector3(x + 3, y - 8, z + 0.2), Color("4a4038"))
	_turned(x + 26.5, y + 24, z, [Vector2(0.2, 0), Vector2(0.2, 10)], Color("3d454c"), 5)


## The Santiago fort on the beach: a low battered wall, bastions at the ends,
## the governor's house on it.
func _fort(x: float, y: float, z: float) -> void:
	var c := Color("dcc79c")
	_quad(Vector3(x - 42, y, z + 6), Vector3(x - 38, y + 11, z), Vector3(x + 38, y + 11, z), Vector3(x + 42, y, z + 6), c)
	_box(x - 38, y + 11, z, 76, 1.3, 1.2, c.lightened(0.08))
	for side: float in [-1.0, 1.0]:
		_turned(x + side * 37, y, z + 2, [Vector2(9, 0), Vector2(7, 11.5), Vector2(7.5, 12.6), Vector2(0, 12.6)], c, 8)
		_turned(x + side * 42, y + 11, z + 6, [Vector2(1.7, 0), Vector2(1.7, 4), Vector2(2.1, 4.2), Vector2(0, 6.6)], Color("eee4cc"), 8)
	_house(x - 17, y + 10, z - 10, 34, 2, Color("f1ece2"), TILES[0], true, 0.7)


func _palm(x: float, y: float, z: float) -> void:
	var h := _rng.randf_range(8.0, 11.0)
	_turned(x, y, z, [Vector2(0.45, 0), Vector2(0.32, h)], Color("8a7355"), 6)
	for i in 9:
		var a := TAU * i / 9.0
		var tip := Vector3(cos(a) * 4.0, -1.2, sin(a) * 1.5)
		var top := Vector3(x, y + h, z)
		_quad(top, top + tip * 0.5 + Vector3(0, 1.9, 0), top + tip, top + tip * 0.5 + Vector3(0, 0.9, 0), Color("5b7a45"))


## A small fishing boat at its mooring: a sheered hull with a stripe, the
## wheelhouse and a mast.
func _boat(x: float, z: float, dir: float, col: Color) -> void:
	var n := 8
	for i in n:
		var a := float(i) / n
		var b := float(i + 1) / n
		var up := func(t: float) -> float: return 2.6 + 2.6 * pow(t, 3.0) + 0.5 * pow(1.0 - t, 3.0)
		var px := func(t: float, low: float) -> float: return x + dir * (lerpf(-9.0, 9.0, t) - low * 2.2 * pow(t, 4.0))
		_quad(Vector3(px.call(a, 1.0), 0, z), Vector3(px.call(a, 0.0), up.call(a), z), Vector3(px.call(b, 0.0), up.call(b), z), Vector3(px.call(b, 1.0), 0, z), col)
		_quad(Vector3(px.call(a, 0.1), float(up.call(a)) - 0.6, z + 0.1), Vector3(px.call(a, 0.0), up.call(a), z + 0.1), Vector3(px.call(b, 0.0), up.call(b), z + 0.1), Vector3(px.call(b, 0.1), float(up.call(b)) - 0.6, z + 0.1), Color("f3efe4"))
	_box(x - dir * 3.5 - 2.0, 2.4, z - 0.4, 4.0, 4.0, 2.0, Color("f1ece2"))
	_quad(Vector3(x - dir * 3.5 - 1.5, 4.4, z - 0.2), Vector3(x - dir * 3.5 - 1.5, 5.8, z - 0.2), Vector3(x - dir * 3.5 + 1.5, 5.8, z - 0.2), Vector3(x - dir * 3.5 + 1.5, 4.4, z - 0.2), Color("3b4656"), 0.7)
	_turned(x + dir * 1.0, 2.6, z - 1.0, [Vector2(0.14, 0), Vector2(0.09, 11.0)], Color("6d5a42"), 5)
