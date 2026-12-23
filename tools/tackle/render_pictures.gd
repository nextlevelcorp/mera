extends SceneTree
## Models every lure, bait and piece of terminal tackle in code and renders
## each to a still picture, line end to the left, tail to the right (own work,
## no source asset). Needs a display (xvfb-run is enough):
##   godot --path game --rendering-driver opengl3 --script ../tools/tackle/render_pictures.gd
## The outfits (rods with their reels) are the parts of RigParts in their finish.
## Writes game/assets/tackle/ID.webp. TackleArt.FRAME says how many
## centimetres each picture shows; the line's end is at the middle of the left edge.
## ONLY=a,b renders just those; OUT=/dir writes elsewhere.

const OVER := 3          ## drawn this much larger, then reduced
const PX := 480          ## a picture's longer side
const FADE := 70         ## pixels over which a rod fades out at the left edge

const BODY := "
shader_type spatial;
render_mode cull_disabled;
uniform vec3 back : source_color; uniform vec3 side : source_color; uniform vec3 belly : source_color;
uniform float metal = 0.0; uniform float rough = 0.25; uniform float holo = 0.0; uniform float coat = 0.0;
uniform vec2 scales = vec2(0.0); uniform float bars = 0.0; uniform vec3 bar_tint : source_color = vec3(0.1);
uniform float dents = 0.0; uniform float ribs = 0.0; uniform float glitter = 0.0; uniform float glow = 0.0;
uniform float weave = 0.0; uniform vec3 face : source_color = vec3(1.0); uniform float face_to = 0.0;
uniform float back_at = 0.30; uniform float belly_at = 0.68; uniform float soft = 0.12;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 rainbow(float t) { return 0.5 + 0.5 * cos(6.2832 * (t + vec3(0.0, 0.33, 0.67))); }
void fragment() {
	float t = abs(UV.y * 2.0 - 1.0);              // 0 at the belly, 1 at the back
	t = 1.0 - t;                                   // 0 back .. 1 belly
	vec3 c = mix(back, side, smoothstep(back_at - soft, back_at + soft, t));
	c = mix(c, belly, smoothstep(belly_at - soft, belly_at + soft, t));
	float r = rough;
	vec3 n = NORMAL;
	if (bars > 0.0) {
		float b = smoothstep(0.55, 0.85, sin(UV.x * bars * 6.2832 + sin(t * 9.0) * 0.5) * 0.5 + 0.5) * smoothstep(0.75, 0.35, t);
		c = mix(c, bar_tint, b * 0.75);
	}
	if (scales.x > 0.0) {
		vec2 q = UV * scales; q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q) - 0.5;
		float d = length(f * vec2(1.0, 1.25));
		float edge = smoothstep(0.38, 0.52, d);
		c *= 1.0 - 0.38 * edge;
		c += 0.10 * (1.0 - edge) * (hash(floor(q)) - 0.3);
		n = normalize(n + (TANGENT * f.x + BINORMAL * f.y) * 0.35);
	}
	if (dents > 0.0) {
		vec2 q = UV * vec2(9.0, 11.0) * dents; q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q) - 0.5;
		n = normalize(n - (TANGENT * f.x + BINORMAL * f.y) * 0.9 * smoothstep(0.55, 0.1, length(f)));
	}
	if (ribs > 0.0) {
		float s = sin(UV.x * ribs * 6.2832);
		n = normalize(n + TANGENT * s * 0.7);
		c *= 0.86 + 0.14 * cos(UV.x * ribs * 6.2832);
	}
	if (weave > 0.0) {
		vec2 q = UV * vec2(weave, weave * 0.45);
		float w = sin(q.x * 6.2832) * sin(q.y * 6.2832);
		c *= 0.88 + 0.16 * w; n = normalize(n + (TANGENT * cos(q.x * 6.2832) + BINORMAL * cos(q.y * 6.2832)) * 0.12);
	}
	if (holo > 0.0) {
		float v = dot(n, VIEW);
		vec2 q = UV * max(scales, vec2(26.0, 18.0)); q.x += 0.5 * mod(floor(q.y), 2.0);
		c = mix(c, c * 0.55 + rainbow(v * 1.6 + UV.x * 1.3 + hash(floor(q)) * 0.35) * 0.75, holo);
	}
	if (glitter > 0.0) {
		vec2 q = UV * vec2(70.0, 34.0);
		float h = hash(floor(q));
		if (h > 1.0 - glitter) { c = mix(c, vec3(0.95, 0.9, 0.6), 0.85); r = 0.15; }
	}
	if (UV.x < face_to) { c = face; }
	ALBEDO = c; METALLIC = metal; ROUGHNESS = r; NORMAL = n; SPECULAR = 0.6;
	CLEARCOAT = coat; CLEARCOAT_ROUGHNESS = 0.08;
	EMISSION = c * glow;
	RIM = 0.15;
}"

const SKY := "
shader_type sky;
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.36, 0.38, 0.41), vec3(0.62, 0.70, 0.78), smoothstep(-0.7, 0.9, d.y));
	// Two long soft boxes above and a low warm one: metal needs something to mirror.
	c += vec3(2.6, 2.7, 2.8) * smoothstep(0.16, 0.05, abs(d.y - 0.62)) * smoothstep(0.95, 0.5, abs(d.x));
	c += vec3(1.5, 1.55, 1.6) * smoothstep(0.10, 0.03, abs(d.y - 0.15)) * smoothstep(1.0, 0.7, abs(d.x)) * step(0.0, d.z);
	c += vec3(0.55, 0.42, 0.30) * smoothstep(0.25, 0.05, abs(d.y + 0.45));
	COLOR = c;
}"

var _vp: SubViewport
var _set: Node3D
var _cam: Camera3D


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := OS.get_environment("OUT")
	if out == "":
		out = ProjectSettings.globalize_path("res://assets/tackle/")
	DirAccess.make_dir_recursive_absolute(out)
	_studio()
	var only := OS.get_environment("ONLY")
	for id: String in TackleArt.FRAME:
		if only != "" and not id in only.split(","):
			continue
		await _shoot(id, out.path_join(id + ".webp"))
	quit()


func _studio() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SKY
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 26, 0)
	sun.light_energy = 1.3
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_cam)
	_set = Node3D.new()
	_vp.add_child(_set)


func _shoot(id: String, path: String) -> void:
	for c in _set.get_children():
		c.free()
	var frame: Vector2 = TackleArt.FRAME[id]
	var px := Vector2i(PX, int(round(PX * frame.y / frame.x))) if frame.x >= frame.y else Vector2i(int(round(PX * frame.x / frame.y)), PX)
	_vp.size = px * OVER
	_cam.size = frame.y
	_cam.position = Vector3(frame.x * 0.5, 0.0, 30.0)
	if has_method("_make_" + id):
		call("_make_" + id)
	else:
		_make_outfit(id)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS)
	if not has_method("_make_" + id):
		for x in FADE:   # the rod goes on past the edge
			for y in px.y:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c, c.a * smoothstep(0.0, 1.0, float(x) / FADE)))
	img.save_webp(path, true, 0.9)
	print("%s %s" % [id, px])


# ------------------------------------------------------------------ building

func _add(mesh: Mesh, mat: Material, at := Transform3D.IDENTITY, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.transform = at
	(parent if parent else _set).add_child(m)
	return m


## A body through cross sections [x, y, half height, half depth] along x,
## smoothed between them; UV.x runs along it, UV.y round it from the back.
func _loft(sections: Array, around := 40, steps := 96, power := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps + 1:
		var u := float(i) / steps
		var s := _section(sections, u)
		for j in around + 1:
			var v := float(j) / around
			var a := v * TAU
			var y := cos(a)
			var z := sin(a)
			y = signf(y) * pow(absf(y), power)
			z = signf(z) * pow(absf(z), power)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(s[0], s[1] + y * s[2], z * s[3]))
	for i in steps:
		for j in around:
			var a := i * (around + 1) + j
			for k: int in [a, a + around + 1, a + 1, a + 1, a + around + 1, a + around + 2]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _section(sections: Array, u: float) -> Array:
	var f := u * (sections.size() - 1)
	var i := mini(int(f), sections.size() - 2)
	var t := f - i
	var out := []
	for k in 4:
		var p0: float = sections[maxi(i - 1, 0)][k]
		var p1: float = sections[i][k]
		var p2: float = sections[i + 1][k]
		var p3: float = sections[mini(i + 2, sections.size() - 1)][k]
		out.append(cubic_interpolate(p1, p2, p0, p3, t))
	out[2] = maxf(out[2], 0.004)
	out[3] = maxf(out[3], 0.004)
	return out


## A round wire or strand along points, thinning from r0 to r1.
func _tube(points: Array, r0: float, r1 := -1.0, around := 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	var last := r0 if r1 < 0.0 else r1
	var side := Vector3.BACK
	for i in n:
		var p: Vector3 = points[i]
		var d: Vector3 = ((points[mini(i + 1, n - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		side = (side - d * side.dot(d))
		side = side.normalized() if side.length() > 0.01 else d.cross(Vector3.UP).normalized()
		var up := d.cross(side)
		var r := lerpf(r0, last, float(i) / (n - 1))
		for j in around + 1:
			var a := TAU * j / around
			var dir := side * cos(a) + up * sin(a)
			st.set_normal(dir)
			st.set_uv(Vector2(float(i) / (n - 1), float(j) / around))
			st.add_vertex(p + dir * r)
	for i in n - 1:
		for j in around:
			var a := i * (around + 1) + j
			for k: int in [a, a + 1, a + around + 1, a + 1, a + around + 2, a + around + 1]:
				st.add_index(k)
	return st.commit()


## Points bent smoothly through a few corners.
func _curve(corners: Array, steps := 40) -> Array:
	var out := []
	for i in steps + 1:
		var f := float(i) / steps * (corners.size() - 1)
		var k := mini(int(f), corners.size() - 2)
		var p0: Vector3 = corners[maxi(k - 1, 0)]
		var p3: Vector3 = corners[mini(k + 2, corners.size() - 1)]
		out.append((corners[k] as Vector3).cubic_interpolate(corners[k + 1], p0, p3, f - k))
	return out


func _body(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = BODY
	for key: String in params:
		var v: Variant = params[key]
		m.set_shader_parameter(key, Color(v) if v is String else v)
	return m


func _plain(colour: String, metal := 0.0, rough := 0.35, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(colour, alpha)
	m.metallic = metal
	m.roughness = rough
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _steel() -> StandardMaterial3D:
	return _plain("b9c0c8", 1.0, 0.22)


func _black_nickel() -> StandardMaterial3D:
	return _plain("8b929b", 0.95, 0.28)


func _ball(at: Vector3, r: float, mat: Material, squash := Vector3.ONE) -> void:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 40
	s.rings = 20
	_add(s, mat, Transform3D(Basis.from_scale(squash), at))


## A bought lure's eye: a coloured iris behind a clear dome, a black pupil.
func _eye(at: Vector3, r: float, iris := "f0c83a") -> void:
	_ball(at, r * 1.18, _plain("20242a", 0.4, 0.3), Vector3(1, 1, 0.35))
	_ball(at + Vector3(0, 0, r * 0.16), r, _plain(iris, 0.7, 0.2), Vector3(1, 1, 0.4))
	_ball(at + Vector3(0, 0, r * 0.38), r * 0.55, _plain("08090b", 0.0, 0.05), Vector3(1, 1, 0.45))
	_ball(at + Vector3(-r * 0.3, r * 0.32, r * 0.62), r * 0.16, _plain("ffffff", 0.0, 0.1))


func _ring(at: Vector3, r: float, wire := 0.03, edge_on := false) -> void:
	var t := TorusMesh.new()
	t.inner_radius = r - wire
	t.outer_radius = r + wire
	t.rings = 32
	t.ring_segments = 10
	var b := Basis(Vector3.RIGHT, PI * 0.5) if not edge_on else Basis(Vector3.RIGHT, 0.35)
	_add(t, _steel(), Transform3D(b, at))


## One hook as a wire: the eye at the origin, the shank along +x, the bend
## going towards -y and the point coming back; `gape` wide.
func _hook_points(shank: float, gape: float) -> Array:
	var r := gape * 0.5
	var pts := [Vector3.ZERO, Vector3(shank * 0.5, 0, 0), Vector3(shank, 0, 0)]
	for i in range(1, 9):
		var a := PI * i / 8.0
		pts.append(Vector3(shank + sin(a) * r * 1.05, -r + cos(a) * r, 0))
	pts.append(Vector3(shank - gape * 0.62, -gape * 0.94, 0))
	return pts


func _hook(at: Vector3, shank: float, gape: float, wire: float, turn := Basis.IDENTITY, mat: Material = null) -> void:
	var steel: Material = mat if mat else _black_nickel()
	var n := Node3D.new()
	n.transform = Transform3D(turn, at)
	_set.add_child(n)
	var pts := _curve(_hook_points(shank, gape), 70)
	_add(_tube(pts.slice(0, 62), wire), steel, Transform3D.IDENTITY, n)
	_add(_tube(pts.slice(61), wire, wire * 0.12), steel, Transform3D.IDENTITY, n)
	var tip: Vector3 = pts[-1]
	_add(_tube([tip + Vector3(gape * 0.24, gape * 0.0, 0), tip + Vector3(gape * 0.40, gape * 0.16, 0)], wire * 0.75, wire * 0.1), steel, Transform3D.IDENTITY, n)   # the barb


func _treble(at: Vector3, shank: float, gape: float, wire: float, aim := Basis.IDENTITY) -> void:
	for i in 3:
		_hook(at, shank, gape, wire, aim * Basis(Vector3.RIGHT, 0.35 + TAU * i / 3.0))


## A tuft of fine fibres from `at` along +x.
func _tuft(at: Vector3, length: float, spread: float, colours: Array, count := 60, wire := 0.012, seed_value := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var a := rng.randf() * TAU
		var s := sqrt(rng.randf()) * spread
		var l := length * rng.randf_range(0.65, 1.0)
		var end := at + Vector3(l, cos(a) * s, sin(a) * s)
		var mid := at + Vector3(l * 0.45, cos(a) * s * 0.7, sin(a) * s * 0.7)
		_add(_tube(_curve([at, mid, end], 8), wire, wire * 0.2, 5), _plain(colours[i % colours.size()], 0.1, 0.45))


# ------------------------------------------------------------------ lures

func _jig_head(r: float, paint: String, shank: float, gape: float) -> void:
	_hook(Vector3(r * 1.2, 0.0, 0), shank, gape, 0.035, Basis(Vector3.RIGHT, PI))   # the point rides up
	_ball(Vector3(r * 1.35, -r * 0.05, 0), r, _body({"back": paint, "side": paint, "belly": "f4f0e6", "rough": 0.18, "coat": 1.0, "belly_at": 0.72}), Vector3(1.08, 1, 0.95))
	_ring(Vector3(r * 0.42, r * 0.55, 0), 0.10, 0.025)
	_eye(Vector3(r * 1.3, r * 0.12, r * 0.86), r * 0.32)


func _make_lrf_soft() -> void:
	_jig_head(0.42, "e0523a", 2.0, 0.85)
	_make_lrf_soft_body()


## The grub alone, as it lies on the bait board before the hook goes in.
func _make_lrf_soft_body() -> void:
	var mat := _body({"back": "5e8a2a", "side": "a7c83e", "belly": "e6efb4", "rough": 0.2, "ribs": 15.0, "glitter": 0.05, "coat": 0.8})
	_add(_loft([[0.85, 0, 0.30, 0.28], [1.4, 0, 0.40, 0.36], [2.2, 0, 0.38, 0.33], [3.0, 0.0, 0.27, 0.24], [3.7, 0.03, 0.14, 0.12], [4.0, 0.04, 0.10, 0.07]]), mat)
	# The curly tail: a flat ribbon that swings round.
	var tail := _body({"back": "7fa432", "side": "b6d548", "belly": "d8e88a", "rough": 0.18, "coat": 0.8, "glitter": 0.03})
	_add(_loft([[3.9, 0.04, 0.10, 0.05], [4.4, 0.18, 0.18, 0.03], [4.9, 0.30, 0.22, 0.03], [5.35, 0.16, 0.24, 0.03], [5.6, -0.14, 0.20, 0.03], [5.5, -0.42, 0.10, 0.02], [5.2, -0.52, 0.02, 0.01]], 24, 80), tail)


func _make_lrf_worm() -> void:
	_jig_head(0.36, "3c3a3e", 1.7, 0.7)
	_make_lrf_worm_body()


func _make_lrf_worm_body() -> void:
	var mat := _body({"back": "7d3b33", "side": "b0594a", "belly": "e0a08a", "rough": 0.22, "ribs": 34.0, "coat": 0.9, "glitter": 0.02})
	_add(_loft([[0.7, 0, 0.20, 0.20], [1.4, 0.02, 0.27, 0.26], [2.6, 0.10, 0.25, 0.24], [3.8, 0.02, 0.23, 0.22], [4.9, -0.18, 0.19, 0.18], [5.8, -0.12, 0.13, 0.12], [6.5, 0.14, 0.06, 0.05], [6.8, 0.30, 0.01, 0.01]], 32, 130), mat)


func _metal_jig(length: float, h: float, skin: Dictionary, assist: float, tuft: Array) -> void:
	_ring(Vector3(0.18, 0, 0), 0.15, 0.03)
	var x0 := 0.38
	var l := length
	_add(_loft([[x0, 0, 0.05, 0.05], [x0 + l * 0.10, 0.0, h * 0.62, h * 0.34], [x0 + l * 0.34, -h * 0.08, h, h * 0.44], [x0 + l * 0.58, -h * 0.05, h * 0.96, h * 0.42], [x0 + l * 0.82, 0.02, h * 0.62, h * 0.32], [x0 + l * 0.95, 0.03, h * 0.28, h * 0.18], [x0 + l, 0.03, 0.05, 0.05]], 6, 120, 0.8), _body(skin))
	_eye(Vector3(x0 + l * 0.13, h * 0.10, h * 0.40), h * 0.24, "ff5a3a")
	_ring(Vector3(x0 + l + 0.12, 0.03, 0), 0.12, 0.028)
	# The assist hook hangs from the line end on a short braided loop, over the body.
	var knot := Vector3(0.42, -h * 0.35, h * 0.55)
	_add(_tube(_curve([Vector3(0.22, -0.1, 0.05), Vector3(0.30, -h * 0.3, h * 0.45), knot], 14), 0.035), _plain("e8ddb0", 0.0, 0.7))
	_hook(knot, assist * 1.5, assist, 0.038, Basis(Vector3.BACK, -0.16))
	_add(_tube([knot, knot + Vector3(assist * 0.6, -assist * 0.1, 0)], 0.058), _plain("c33a3a", 0.0, 0.45))
	_tuft(knot + Vector3(assist * 0.35, -assist * 0.05, 0.04), assist * 1.9, assist * 0.42, tuft, 40, 0.012)


func _make_lrf_metal() -> void:
	_metal_jig(3.4, 0.42, {"back": "2a5f9e", "side": "c9d6e2", "belly": "f3f6f8", "metal": 0.92, "rough": 0.16, "holo": 0.32, "scales": Vector2(58, 34), "coat": 1.0}, 0.55, ["f4f6f8", "d5e6f4", "ffffff"])


func _make_spin_jig() -> void:
	_metal_jig(7.4, 0.68, {"back": "e2568e", "side": "dfe5ea", "belly": "f7f2ea", "metal": 0.92, "rough": 0.15, "holo": 0.38, "scales": Vector2(84, 36), "coat": 1.0, "bars": 0.0}, 1.0, ["ffffff", "f6c6da", "e8f1f8"])


func _make_spin_spoon() -> void:
	_ring(Vector3(0.2, 0, 0), 0.17, 0.035)
	# A leaf of hammered metal, dished: a thin loft bowed towards the camera.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 90
	var nv := 40
	for i in nu + 1:
		var u := float(i) / nu
		var w := 1.02 * pow(sin(PI * pow(u, 0.72) * 0.985 + 0.03), 0.72) * (0.72 + 0.42 * u)
		for j in nv + 1:
			var v := float(j) / nv
			var y := (v * 2.0 - 1.0) * w
			var z := 0.55 * (1.0 - pow((v * 2.0 - 1.0), 2.0)) * sin(PI * u) + 0.28 * sin(TAU * u)
			st.set_uv(Vector2(u, 0.5 - v * 0.5))
			st.add_vertex(Vector3(0.42 + u * 6.2, y, z))
	for i in nu:
		for j in nv:
			var a := i * (nv + 1) + j
			for k: int in [a, a + 1, a + nv + 1, a + 1, a + nv + 2, a + nv + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	_add(st.commit(), _body({"back": "c8382f", "side": "d9dde2", "belly": "e6e9ec", "metal": 0.95, "rough": 0.14, "dents": 1.0, "back_at": 0.16, "soft": 0.02, "belly_at": 0.9}))
	_ring(Vector3(6.72, 0, 0.0), 0.17, 0.035)
	_treble(Vector3(6.9, 0, 0), 1.0, 0.85, 0.042)
	_tuft(Vector3(6.95, 0, 0), 1.25, 0.30, ["c8382f", "e05a4a", "b02a26"], 60, 0.014, 5)


func _make_spin_minnow() -> void:
	_ring(Vector3(0.62, 0.02, 0), 0.14, 0.03)
	var mat := _body({"back": "17475c", "side": "b9cdd4", "belly": "f6f3ea", "metal": 0.55, "rough": 0.16, "holo": 0.22, "scales": Vector2(46, 26), "coat": 1.0, "back_at": 0.30, "belly_at": 0.72, "bars": 9.0, "bar_tint": "0e2f40"})
	_add(_loft([[0.72, 0.0, 0.03, 0.03], [1.15, 0.03, 0.42, 0.34], [2.1, 0.02, 0.74, 0.52], [3.6, 0.0, 0.80, 0.54], [5.6, 0.0, 0.70, 0.46], [7.6, 0.02, 0.48, 0.32], [9.4, 0.06, 0.27, 0.18], [10.4, 0.08, 0.16, 0.10], [10.6, 0.08, 0.02, 0.02]], 48, 150), mat)
	# The clear lip that makes it dive.
	var lip := _loft([[1.15, -0.30, 0.05, 0.30], [0.75, -0.62, 0.05, 0.42], [0.35, -0.98, 0.05, 0.44], [0.10, -1.22, 0.03, 0.26], [0.05, -1.27, 0.01, 0.05]], 24, 40)
	_add(lip, _plain("cfe6ee", 0.0, 0.04, 0.42))
	_eye(Vector3(1.55, 0.14, 0.46), 0.24)
	_add(_tube(_curve([Vector3(2.15, 0.42, 0.50), Vector3(2.35, 0.05, 0.60), Vector3(2.15, -0.38, 0.52)], 16), 0.035, 0.02), _plain("a8342e", 0.0, 0.3))   # the gill
	for hx: float in [3.7, 7.4]:
		var y := -0.80 if hx < 5.0 else -0.50
		_ring(Vector3(hx, y - 0.12, 0), 0.13, 0.03)
		_treble(Vector3(hx + 0.02, y - 0.26, 0), 0.85, 0.72, 0.04, Basis(Vector3.BACK, -1.15))
	_ring(Vector3(10.72, 0.08, 0), 0.12, 0.03)


func _make_spin_popper() -> void:
	_ring(Vector3(0.18, -0.02, 0), 0.14, 0.03)
	var mat := _body({"back": "2c6fa6", "side": "e9eef0", "belly": "ffffff", "metal": 0.15, "rough": 0.12, "coat": 1.0, "scales": Vector2(34, 22), "holo": 0.12, "back_at": 0.34, "belly_at": 0.75})
	_add(_loft([[0.42, 0.02, 0.62, 0.56], [0.75, 0.0, 0.70, 0.62], [1.7, 0.0, 0.72, 0.62], [3.2, 0.0, 0.66, 0.56], [5.0, 0.02, 0.56, 0.48], [6.6, 0.05, 0.40, 0.34], [7.6, 0.06, 0.20, 0.18], [7.85, 0.06, 0.03, 0.03]], 48, 130), mat)
	# The cupped mouth, red inside: it spits water when it is jerked.
	_add(_loft([[0.40, 0.02, 0.64, 0.58], [0.36, 0.02, 0.56, 0.50], [0.62, 0.0, 0.34, 0.30], [0.80, 0.0, 0.03, 0.03]], 48, 40), _body({"back": "d63a30", "side": "d63a30", "belly": "d63a30", "rough": 0.2, "coat": 1.0}))
	_eye(Vector3(1.35, 0.16, 0.58), 0.26, "f4d44a")
	_add(_tube(_curve([Vector3(2.0, 0.40, 0.54), Vector3(2.2, 0.0, 0.62), Vector3(2.0, -0.40, 0.54)], 16), 0.045, 0.02), _plain("d63a30", 0.0, 0.25))
	_ring(Vector3(3.4, -0.80, 0), 0.13, 0.03)
	_treble(Vector3(3.42, -0.94, 0), 0.85, 0.75, 0.042, Basis(Vector3.BACK, -1.15))
	_ring(Vector3(7.98, 0.06, 0), 0.13, 0.03)
	_treble(Vector3(8.1, 0.06, 0), 0.9, 0.75, 0.042)
	_tuft(Vector3(8.15, 0.06, 0), 1.7, 0.34, ["ffffff", "e8eef2", "f6d9d6"], 80, 0.016, 9)


func _egi(skin: Dictionary, fin: String) -> void:
	_ring(Vector3(0.12, 0.0, 0), 0.10, 0.028)
	var lift := 0.18
	_add(_loft([[0.18, 0.0, 0.05, 0.05], [0.7, 0.04, 0.26, 0.24], [1.6, 0.10, 0.52, 0.44], [2.8, lift, 0.66, 0.52], [4.4, lift + 0.05, 0.60, 0.46], [6.2, lift + 0.12, 0.42, 0.32], [7.6, lift + 0.22, 0.24, 0.19], [8.3, lift + 0.28, 0.12, 0.10], [8.5, lift + 0.30, 0.02, 0.02]], 44, 140), _body(skin))
	# The lead keel under the nose sinks it head first.
	_add(_loft([[1.05, -0.20, 0.04, 0.05], [1.35, -0.62, 0.34, 0.07], [1.75, -0.86, 0.34, 0.08], [2.15, -0.66, 0.24, 0.07], [2.4, -0.42, 0.04, 0.05]], 24, 50), _plain("8b9197", 0.85, 0.42))
	_eye(Vector3(0.98, 0.10, 0.33), 0.17)
	for z: float in [0.46]:
		for i in 7:   # the side feather
			var a := 0.10 + 0.09 * i
			_add(_tube(_curve([Vector3(2.1, 0.0, z), Vector3(3.0, -0.05 - a * 0.3, z + 0.16), Vector3(4.2, -0.02 - a * 0.9, z + 0.10)], 12), 0.035, 0.006, 6), _plain(fin, 0.0, 0.5))
	# The crown: two rings of upturned pins without a barb.
	var steel := _steel()
	for ring in 2:
		var x := 8.55 + 0.42 * ring
		_add(_tube([Vector3(x - 0.18, lift + 0.30, 0), Vector3(x + 0.12, lift + 0.30, 0)], 0.11), steel)
		for i in 11:
			var a := TAU * i / 11.0
			var out_dir := Vector3(0, cos(a), sin(a))
			var c := Vector3(x, lift + 0.30, 0)
			_add(_tube(_curve([c + out_dir * 0.05, c + Vector3(0.28, 0, 0) + out_dir * 0.30, c + Vector3(0.10, 0, 0) + out_dir * 0.62, c + Vector3(-0.22, 0, 0) + out_dir * 0.70], 14), 0.026, 0.004, 7), steel)


func _make_egi_jig() -> void:
	_egi({"back": "b9432a", "side": "f08a3c", "belly": "f8d9a4", "rough": 0.7, "weave": 60.0, "bars": 5.0, "bar_tint": "7c2a30", "holo": 0.10}, "f6b25a")


func _make_egi_glow() -> void:
	_egi({"back": "8fd8b4", "side": "d3f7dc", "belly": "f4fff2", "rough": 0.6, "weave": 60.0, "glow": 0.32, "bars": 5.0, "bar_tint": "5fb79c"}, "bff3d2")


# ------------------------------------------------------------------ sabiki pieces

func _fly(shank: float, gape: float, wire: float, skin: String, feather: Array, bead: String, flash: float) -> void:
	_hook(Vector3(wire * 3.0, 0, 0), shank, gape, wire)
	_add(_tube([Vector3(0.04, 0, 0), Vector3(shank * 0.42, 0, 0)], wire * 2.1), _plain("b23434", 0.0, 0.4))
	_ball(Vector3(wire * 3.4, 0.0, 0), wire * 3.0, _plain(bead, 0.1, 0.12))
	# A strip of fish skin along the shank, thin and glinting.
	_add(_loft([[0.06, 0.02, wire * 1.2, wire * 2.0], [shank * 0.5, 0.05, gape * 0.20, wire * 1.4], [shank * 1.15, 0.06, gape * 0.24, wire], [shank * 1.75, 0.03, gape * 0.10, wire * 0.6], [shank * 1.95, 0.0, 0.006, 0.004]], 20, 50), _body({"back": skin, "side": "eef3f5", "belly": "ffffff", "metal": 0.7, "rough": 0.18, "holo": flash, "scales": Vector2(18, 10)}))
	_tuft(Vector3(0.10, 0.02, 0.02), shank * 1.7, gape * 0.36, feather, 46, wire * 0.42, 3)


func _make_fly() -> void:
	_fly(0.62, 0.42, 0.024, "7fb8a8", ["f2a0b8", "ffffff", "f7c7d5"], "d8f06a", 0.6)


func _make_fly_fine() -> void:
	_fly(0.42, 0.26, 0.017, "c9d7a0", ["f3efda", "e6e2b8", "ffffff"], "f6e27a", 0.35)


func _make_fly_big() -> void:
	_fly(1.35, 0.95, 0.045, "4f86b4", ["ffffff", "dcebf6", "9cc4e2"], "f05a48", 0.7)


func _make_lead() -> void:
	_ring(Vector3(0.12, 0, 0), 0.11, 0.028)
	_add(_loft([[0.22, 0, 0.06, 0.06], [0.5, 0, 0.16, 0.16], [1.0, 0, 0.36, 0.36], [1.55, 0, 0.52, 0.52], [1.95, 0, 0.48, 0.48], [2.2, 0, 0.26, 0.26], [2.28, 0, 0.02, 0.02]]), _plain("9aa0a6", 0.8, 0.5))


func _make_float() -> void:
	# A slim cork-and-lacquer float: the antenna towards the line's end.
	_add(_tube([Vector3(0.0, 0, 0), Vector3(1.6, 0, 0)], 0.05), _plain("f2542d", 0.0, 0.25))
	_add(_loft([[1.5, 0, 0.05, 0.05], [1.75, 0, 0.26, 0.26], [2.3, 0, 0.42, 0.42]], 40, 40), _body({"back": "ee3f2a", "side": "ee3f2a", "belly": "ee3f2a", "rough": 0.12, "coat": 1.0}))
	_add(_loft([[2.3, 0, 0.42, 0.42], [2.9, 0, 0.46, 0.46], [3.9, 0, 0.36, 0.36], [4.9, 0, 0.18, 0.18], [5.3, 0, 0.05, 0.05]], 40, 80), _body({"back": "f7f3e8", "side": "f7f3e8", "belly": "e9e0cb", "rough": 0.14, "coat": 1.0}))
	_add(_loft([[2.24, 0, 0.425, 0.425], [2.36, 0, 0.445, 0.445]], 40, 6), _plain("1d2430", 0.0, 0.2))
	_add(_tube([Vector3(5.2, 0, 0), Vector3(6.2, 0, 0)], 0.035), _plain("2b2f36", 0.2, 0.4))


func _make_shot() -> void:
	_ball(Vector3(0.35, 0, 0), 0.30, _plain("878d93", 0.75, 0.5))
	_add(_tube([Vector3(0.06, 0.0, 0.16), Vector3(0.64, 0.0, 0.16)], 0.05), _plain("3c4045", 0.6, 0.6))


func _make_hook() -> void:
	_ring(Vector3(0.10, 0, 0), 0.09, 0.028)
	_hook(Vector3(0.18, 0, 0), 1.25, 0.95, 0.045)


# ------------------------------------------------------------------ baits on the hook

func _make_shrimp() -> void:
	_make_hook()
	# Peeled, curled round the bend.
	var mat := _body({"back": "e0846a", "side": "f0b098", "belly": "f8d8c6", "rough": 0.2, "coat": 0.7, "ribs": 6.0, "bars": 6.0, "bar_tint": "d97e66"})
	var path := _curve([Vector3(0.45, 0.10, 0.0), Vector3(1.0, 0.16, 0.0), Vector3(1.6, 0.02, 0.0), Vector3(1.92, -0.45, 0.0), Vector3(1.65, -0.92, 0.0), Vector3(1.15, -1.02, 0.0)], 60)
	_add(_worm_mesh(path, [0.10, 0.27, 0.36, 0.37, 0.30, 0.16]), mat)
	for a: float in [-0.5, 0.0, 0.5]:
		var d := Vector3(-0.42, -0.05, 0).rotated(Vector3.BACK, a)
		_add(_tube([Vector3(1.18, -1.02, 0.02), Vector3(1.18, -1.02, 0.05) + d], 0.09, 0.03), _plain("e98468", 0.0, 0.25))


func _make_ragworm() -> void:
	_make_hook()
	var mat := _body({"back": "7a2f2a", "side": "b5574a", "belly": "e2a292", "rough": 0.16, "coat": 1.0, "ribs": 46.0})
	var path := _curve([Vector3(0.40, 0.06, 0.02), Vector3(0.95, 0.05, 0.03), Vector3(1.55, -0.05, 0.03), Vector3(1.78, -0.50, 0.03), Vector3(1.55, -1.00, 0.03), Vector3(2.05, -1.42, 0.1), Vector3(2.75, -1.18, 0.1), Vector3(3.30, -1.45, 0.05), Vector3(3.85, -1.25, 0.0)], 150)
	_add(_worm_mesh(path, [0.12, 0.18, 0.19, 0.19, 0.18, 0.17, 0.15, 0.11, 0.03]), mat)
	# Its legs, a fine fringe on both sides.
	for i in range(4, path.size() - 6, 2):
		var d: Vector3 = ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		var side := d.cross(Vector3.BACK).normalized()
		for s: float in [-1.0, 1.0]:
			var p: Vector3 = path[i]
			_add(_tube([p + side * s * 0.13, p + side * s * 0.27 + d * 0.04], 0.020, 0.005, 5), _plain("d58474", 0.0, 0.4))


func _make_mussel() -> void:
	_make_hook()
	# The shell behind, blue-black with a pearly lip, and the orange meat on the hook.
	_add(_loft([[0.42, 0.62, 0.03, 0.05], [0.62, 0.66, 0.24, 0.16], [1.1, 0.64, 0.46, 0.24], [1.8, 0.54, 0.68, 0.26], [2.55, 0.44, 0.78, 0.24], [3.1, 0.40, 0.62, 0.18], [3.32, 0.38, 0.08, 0.06]], 48, 90), _body({"back": "141b2b", "side": "2b3a58", "belly": "5a6c92", "rough": 0.24, "coat": 1.0, "back_at": 0.45, "soft": 0.3, "belly_at": 0.92}), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.7)))
	_add(_loft([[0.62, 0.64, 0.03, 0.04], [0.85, 0.65, 0.22, 0.08], [1.3, 0.62, 0.40, 0.10], [1.9, 0.52, 0.56, 0.10], [2.5, 0.44, 0.63, 0.09], [2.95, 0.41, 0.46, 0.06], [3.08, 0.40, 0.05, 0.03]], 48, 60), _body({"back": "8f9dbb", "side": "cfd8e4", "belly": "e9e4ea", "metal": 0.25, "rough": 0.2, "holo": 0.16, "back_at": 0.2, "soft": 0.25}), Transform3D(Basis.IDENTITY, Vector3(0, 0.02, -0.45)))
	var meat := _body({"back": "d9772c", "side": "f0a24a", "belly": "f9d7a0", "rough": 0.12, "coat": 1.0})
	_add(_loft([[0.75, 0.0, 0.08, 0.10], [1.0, 0.02, 0.30, 0.26], [1.45, -0.05, 0.42, 0.34], [1.85, -0.18, 0.40, 0.30], [2.15, -0.30, 0.20, 0.18], [2.25, -0.34, 0.03, 0.03]], 40, 60), meat)
	for i in 5:   # the frill
		var x := 0.95 + 0.26 * i
		_ball(Vector3(x, -0.36 - 0.05 * sin(i * 2.1), 0.10), 0.15, _plain("7a4a2c", 0.0, 0.25), Vector3(1.2, 0.7, 0.7))


# ------------------------------------------------------------------ baits on the board, laid straight

func _prawn(peeled: bool) -> void:
	var shell := {"back": "a08c80", "side": "cbb7a6", "belly": "e8dccd", "rough": 0.16, "coat": 1.0, "ribs": 6.0, "bars": 6.0, "bar_tint": "8a6c62"}
	var flesh := {"back": "dfa796", "side": "f0cabb", "belly": "fae9df", "rough": 0.2, "coat": 0.7, "ribs": 6.0, "bars": 6.0, "bar_tint": "d98f7c"}
	var tail := _body(flesh if peeled else shell)
	_add(_loft([[0.75, 0.0, 0.12, 0.10], [1.2, 0.02, 0.24, 0.20], [2.0, 0.04, 0.36, 0.29], [2.8, 0.05, 0.42, 0.33], [3.5, 0.03, 0.42, 0.34], [3.9, 0.0, 0.36, 0.30]], 40, 110), tail)
	# The fan: four leaves and the spike between them.
	for a: float in [-0.62, -0.30, 0.0, 0.30, 0.62]:
		var leaf := SphereMesh.new()
		leaf.radius = 0.5
		leaf.height = 1.0
		var long := 0.62 if a != 0.0 else 0.52
		_add(leaf, _body({"back": "a77968", "side": "c58f7a", "belly": "a77968", "rough": 0.2, "coat": 1.0}), Transform3D(Basis(Vector3.BACK, a) * Basis.from_scale(Vector3(long, 0.20 if a != 0.0 else 0.12, 0.05)), Vector3(0.80, 0.0, 0.0) - Vector3(long * 0.5, 0, 0).rotated(Vector3.BACK, a)))
	var head := _body({"back": "8d7a70", "side": "bfa998", "belly": "e2d4c4", "rough": 0.14, "coat": 1.0, "glitter": 0.03})
	_add(_loft([[3.6, 0.0, 0.40, 0.33], [4.1, 0.02, 0.47, 0.38], [4.7, 0.04, 0.42, 0.33], [5.15, 0.06, 0.26, 0.20], [5.4, 0.08, 0.10, 0.08]], 40, 60), head)
	_add(_tube(_curve([Vector3(4.6, 0.40, 0), Vector3(5.3, 0.36, 0), Vector3(6.0, 0.52, 0)], 20), 0.055, 0.008), _plain("a8836f", 0.0, 0.25))   # the rostrum
	_ball(Vector3(5.22, 0.20, 0.20), 0.105, _plain("0c0d10", 0.0, 0.05))
	for i in 2:   # the long feelers
		var s := 1.0 - 0.55 * i
		_add(_tube(_curve([Vector3(5.25, 0.0, 0.1), Vector3(5.8, 0.22 * s, 0.15), Vector3(6.4, -0.10 + 0.35 * s, 0.1), Vector3(7.0, 0.40 * s - 0.25, 0.0)], 40), 0.026, 0.005, 6), _plain("b06f5c", 0.0, 0.3))
	for i in 5:   # walking legs under the shell
		var x := 4.1 + 0.20 * i
		_add(_tube(_curve([Vector3(x, -0.36, 0.12), Vector3(x + 0.12, -0.62, 0.2), Vector3(x + 0.42 + 0.03 * i, -0.80, 0.12)], 14), 0.034, 0.010, 7), _plain("c29482", 0.0, 0.3))
	if not peeled:
		for i in 5:   # swimmerets under the tail
			var x := 1.7 + 0.42 * i
			_add(_tube(_curve([Vector3(x, -0.27 - 0.03 * i, 0.08), Vector3(x - 0.10, -0.52 - 0.02 * i, 0.12), Vector3(x - 0.28, -0.66, 0.08)], 12), 0.060, 0.018, 8), _plain("cda793", 0.0, 0.35))


func _make_shrimp_whole() -> void:
	_prawn(false)


func _make_shrimp_peeled() -> void:
	_prawn(true)


func _make_ragworm_body() -> void:
	var mat := _body({"back": "7a2f2a", "side": "b5574a", "belly": "e2a292", "rough": 0.16, "coat": 1.0, "ribs": 52.0})
	var path := []
	for i in 151:
		path.append(Vector3(0.15 + 7.6 * i / 150.0, 0.0, 0.0))
	_add(_worm_mesh(path, [0.13, 0.21, 0.23, 0.23, 0.22, 0.21, 0.19, 0.15, 0.09, 0.03]), mat)
	for i in range(3, 146, 2):
		for s: float in [-1.0, 1.0]:
			var w := 0.17 * (1.0 - 0.45 * float(i) / 150.0)
			var p: Vector3 = path[i]
			_add(_tube([p + Vector3(0, s * w * 0.85, 0.02), p + Vector3(0.07, s * (w + 0.17), 0.02)], 0.024, 0.006, 5), _plain("d58474", 0.0, 0.4))
	for s: float in [-1.0, 1.0]:   # the head's feelers
		_add(_tube(_curve([Vector3(0.18, s * 0.05, 0), Vector3(0.05, s * 0.14, 0), Vector3(0.0, s * 0.26, 0)], 8), 0.02, 0.005, 5), _plain("a8493e", 0.0, 0.3))


const SHELL := [[0.10, 0.10, 0.03, 0.04], [0.45, 0.12, 0.34, 0.20], [1.3, 0.06, 0.72, 0.36], [2.5, -0.04, 1.06, 0.42], [3.7, -0.10, 1.20, 0.38], [4.6, -0.12, 0.96, 0.26], [4.95, -0.12, 0.12, 0.08]]


func _shell(at: Vector3, turn := 0.0, flip := 1.0) -> void:
	_add(_loft(SHELL, 48, 110), _body({"back": "141b2b", "side": "2a3958", "belly": "5a6c92", "rough": 0.22, "coat": 1.0, "back_at": 0.45, "soft": 0.34, "belly_at": 0.95}), Transform3D(Basis(Vector3.BACK, turn) * Basis.from_scale(Vector3(1, flip, 1)), at))


func _make_mussel_shut() -> void:
	_shell(Vector3(0.1, 0, 0))
	_add(_tube(_curve([Vector3(0.7, -0.38, 0.30), Vector3(2.4, -0.98, 0.32), Vector3(4.2, -1.02, 0.28), Vector3(4.95, -0.35, 0.18)], 40), 0.028), _plain("0c1019", 0.0, 0.4))   # where it opens
	for i in 9:   # the byssus, the beard it holds the rock with
		_add(_tube(_curve([Vector3(1.0, -0.55, 0.2), Vector3(0.75 + 0.07 * i, -0.95, 0.2), Vector3(0.45 + 0.15 * i, -1.28 - 0.05 * (i % 3), 0.15)], 12), 0.014, 0.005, 5), _plain("5b4a34", 0.0, 0.7))


func _make_mussel_open() -> void:
	# The two halves lie open like a book, pearl side up, the meat in the lower one.
	for half in 2:
		var flip := 1.0 if half == 0 else -1.0
		var at := Vector3(0.1, 1.05 * flip, 0)
		_shell(at, 0.10 * flip, flip)
		var inner := []
		for s: Array in SHELL:
			inner.append([s[0] * 0.93 + 0.17, s[1], maxf(s[2] - 0.13, 0.02), maxf(s[3] * 0.5, 0.02)])
		_add(_loft(inner, 48, 90), _body({"back": "8796b8", "side": "d3dbe6", "belly": "eeeaf0", "metal": 0.25, "rough": 0.2, "holo": 0.14, "back_at": 0.18, "soft": 0.22}), Transform3D(Basis(Vector3.BACK, 0.10 * flip) * Basis.from_scale(Vector3(1, flip, 1)), at + Vector3(0, 0, 0.35)))
	_make_mussel_meat(Vector3(0.75, -1.12, 1.0), 0.78)


func _make_mussel_meat(at := Vector3(0.1, 0, 0), size := 1.0) -> void:
	var b := Transform3D(Basis.from_scale(Vector3.ONE * size), at)
	_add(_loft([[0.05, 0.0, 0.05, 0.08], [0.5, 0.03, 0.40, 0.32], [1.4, 0.0, 0.66, 0.46], [2.6, -0.05, 0.74, 0.44], [3.5, -0.08, 0.52, 0.30], [3.95, -0.08, 0.06, 0.05]], 44, 90), _body({"back": "d9742a", "side": "f0a04a", "belly": "f8d29a", "rough": 0.12, "coat": 1.0}), b)
	for i in 26:   # the dark frill round it
		var u := i / 25.0
		var x := 0.55 + 3.1 * u
		var y := -0.62 * sin(PI * (0.10 + 0.84 * u)) - 0.08 + 0.05 * sin(i * 1.9)
		_ball(b * Vector3(x, y, 0.26), 0.13 * size, _plain("6b4028" if i % 2 else "8a5534", 0.0, 0.25), Vector3(1.1, 0.75, 0.7))
	_ball(b * Vector3(1.15, 0.12, 0.42), 0.24 * size, _plain("7c4a3a", 0.0, 0.2), Vector3(1.5, 0.7, 0.6))   # the foot, the firm part


## A soft body along a path, with radii at even steps along it.
func _worm_mesh(path: Array, radii: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := path.size()
	var around := 24
	for i in n:
		var f := float(i) / (n - 1) * (radii.size() - 1)
		var k := mini(int(f), radii.size() - 2)
		var r := lerpf(radii[k], radii[k + 1], smoothstep(0.0, 1.0, f - k))
		if i == 0 or i == n - 1:
			r *= 0.15
		var d: Vector3 = ((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := Vector3.BACK
		var up := side.cross(d).normalized()
		for j in around + 1:
			var a := TAU * j / around
			st.set_uv(Vector2(float(i) / (n - 1), float(j) / around))
			st.add_vertex((path[i] as Vector3) + up * cos(a) * r + side * sin(a) * r)
	for i in n - 1:
		for j in around:
			var a := i * (around + 1) + j
			for k: int in [a, a + around + 1, a + 1, a + 1, a + around + 1, a + around + 2]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## A steel leader as it is sold: coiled, a brass swivel at one end and a snap
## at the other.
func _make_wire_leader() -> void:
	var wire := _plain("ccd2d9", 0.55, 0.34)
	var pts := []
	for i in 121:
		var a := PI - TAU * 2.6 * i / 120.0
		var r := 1.18 + 0.10 * sin(i * 0.21) + 0.0012 * i
		pts.append(Vector3(2.15 + cos(a) * r, sin(a) * r * 0.98, 0.16 * sin(i * 0.13)))
	_add(_tube(pts, 0.021), wire)
	for band: Vector3 in [Vector3(2.35, 1.24, 0.1), Vector3(2.0, -1.24, 0.1)]:   # the paper ties
		_add(_tube([band + Vector3(-0.09, -0.16, 0), band + Vector3(0.09, 0.16, 0)], 0.10), _plain("f3efe4", 0.0, 0.9))
	var start: Vector3 = pts[0]
	_crimp(start + Vector3(-0.02, 0.24, 0), PI * 0.5)
	_swivel(Vector3(0.93, 0.86, 0.05), 1.75)
	var end: Vector3 = pts[-1]
	_crimp(end + Vector3(0.10, 0.10, 0.2), 0.8)
	_snap(end + Vector3(0.22, 0.20, 0.2), 0.75)


func _crimp(at: Vector3, turn: float) -> void:
	var d := Vector3(cos(turn), sin(turn), 0) * 0.15
	_add(_tube([at - d, at + d], 0.062), _plain("9a8d72", 0.4, 0.4))


func _swivel(at: Vector3, turn: float) -> void:
	var d := Vector3(cos(turn), sin(turn), 0)
	_add(_tube([at - d * 0.10, at + d * 0.10], 0.085), _plain("d9b257", 0.5, 0.3))
	for s: float in [-1.0, 1.0]:
		_ball(at + d * s * 0.12, 0.055, _plain("d9b257", 0.5, 0.3))
		_ring(at + d * s * 0.22, 0.075, 0.018)


func _snap(at: Vector3, turn: float) -> void:
	var d := Vector3(cos(turn), sin(turn), 0)
	var n := Vector3(-d.y, d.x, 0)
	_ring(at, 0.07, 0.018)
	_add(_tube(_curve([at + d * 0.07, at + d * 0.2 + n * 0.10, at + d * 0.48 + n * 0.10, at + d * 0.56, at + d * 0.48 - n * 0.09, at + d * 0.2 - n * 0.09, at + d * 0.08], 40), 0.02), _plain("ccd2d9", 0.55, 0.34))


## A rod's handle with its reel, from the angler's left, the tip to the left:
## the very parts the player holds (RigParts), in the outfit's finish.
func _make_outfit(id: String) -> void:
	var rod := Db.record("rod", id)
	var reel := Db.record("reel", id.replace("_rod_", "_reel_"))
	var grade := int(rod["grade"])
	var n := Node3D.new()
	# The largest reels need a slightly smaller scale to stay in the frame.
	var k := 0.1 * minf(1.0, 1.12 / Rig3D.look_reel_scale(int(reel["size"])))
	n.transform = Transform3D(Basis(Vector3.BACK, PI).scaled(Vector3.ONE * k), Vector3(14.0 - 67.0 * k, 3.3, 0))
	_set.add_child(n)
	var grip := Rig3D._mat(Color.WHITE, 0.15, 0.62)
	grip.vertex_color_use_as_albedo = true
	Rig3D._relief(grip, SeaMaps.grain_normal(), 0.6, Vector3.ONE * Rig3D.HANDLE_TILE)
	_add(Rig3D._handle_mesh(grade), grip, Transform3D.IDENTITY, n)
	var blank := Rig3D._mat(Color.html(String(rod["blank_colour"])), 0.3, 0.22)
	blank.clearcoat_enabled = true
	blank.clearcoat = 0.85
	var thick := Rig3D.look_thickness(int(rod["power"]))
	var kit := MeshKit.new()
	kit.tube(PackedVector3Array([Vector3(28, 0, 0), Vector3(50, 0, 0), Vector3(110, 0, 0)]), PackedFloat32Array([3.7 * thick, 3.5 * thick, 3.3 * thick]), 20, PackedColorArray([Color.WHITE]), Vector3.UP)
	for x: float in [31.0, 45.0]:
		kit.lathe(Vector3(x, 0, 0), Vector3(1, 0, 0), PackedVector2Array([Vector2(-1.6, 3.7 * thick), Vector2(-1.2, 3.95 * thick), Vector2(1.2, 3.95 * thick), Vector2(1.6, 3.7 * thick)]), 20, RigParts.FINISH[grade]["thread"], false)
	_add(kit.commit(), blank, Transform3D.IDENTITY, n)
	var metal := Rig3D._mat(Color.WHITE, 0.55, 0.32)
	metal.vertex_color_use_as_albedo = true
	var size := Rig3D.look_reel_scale(int(reel["size"]))
	var at := Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(0, Rig3D.SEAT_R * (1.0 - size), 0))
	_add(RigParts.reel_body(Rig3D.SEAT_R, grade), metal, at, n)
	_add(RigParts.rotor(grade), metal, at * Transform3D(Basis.IDENTITY, Vector3(10, RigParts.BODY_Y, 0)), n)
	_add(RigParts.bail(), metal, at * Transform3D(Basis.IDENTITY, Vector3(10, RigParts.BODY_Y, 0)), n)
	_add(RigParts.spool(grade), metal, at * Transform3D(Basis.IDENTITY, Vector3(0, RigParts.BODY_Y, 0)), n)
	_add(RigParts.handle(grade), metal, at * Transform3D(Basis(Vector3.BACK, 2.2), Vector3(0, RigParts.BODY_Y, RigParts.HANDLE_Z)), n)
