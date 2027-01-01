class_name Beach3D
extends Stage3D
## A beach (owner, 2026-11-24: "at least one place should be a beach, not a
## breakwater"): sand sloping gently into the sea, darker where the wash
## reaches, and the wash itself, which runs up the sand in tongues with foam at
## its front and slides back (sand.gdshader). No rail and no lamps; the neighbours stand well apart along
## the water. Sand is the CC0 coast_sand_01 texture from Poly Haven. Generic:
## the slope and the wash are design fills, not a survey of a real beach.

const EDGE_Z := 0.6
const LENGTH := 100.0 + RIGHT_M
const BLACK_SAND := Color(0.20, 0.225, 0.27)   ## on the light sand of the texture (design fill)
## Rows of oak trunks down the beach (POSTS), after the "brise-lames" of the
## Sillon at Saint-Malo; where the rows stand and how high they are is a
## design fill. Clear of the angler, the fish on the line and the neighbours.
const POST_ROWS: Array[float] = [-31.0, -22.6, -15.0, -7.6, 7.3, 13.6, 21.6, 31.0, 40.0]
const POSTS_A_ROW := 22
const POST_R := 0.15
## Coconut palms on the beach (PALMS), leaning over the sand towards the sea:
## x along the edge, z out from it, how far over (radians) and the height. A
## design fill, clear of the angler's rod and of the neighbours on either side.
const PALM_AT: Array[Array] = [[8.3, -1.5, 0.40, 1.0], [14.0, 0.9, 0.42, 0.96], [15.4, -3.6, 0.10, 1.12], [21.6, 0.6, 0.30, 1.08],
	[29.8, 0.9, 0.38, 1.0], [33.6, -3.0, 0.12, 1.15], [41.0, 0.7, 0.30, 1.05], [-7.6, -3.4, 0.16, 1.0], [-13.2, -0.6, 0.34, 0.92], [-17.0, -4.2, 0.08, 1.1],
	[-22.5, 0.7, 0.36, 1.04], [-28.0, -2.6, 0.14, 1.12], [-35.0, 0.8, 0.32, 0.98]]
## The rocky islet in front of the village beach (snorkeling-report.com on Les
## Anses-d'Arlet), out past the longest cast; how it looks and the palms on it
## are a design fill.
const ISLET_AT := Vector3(61.0, -Stage3D.DECK_Y, 94.0)
const ISLET_PALMS: Array[Array] = [[-5.0, 1.0, 1.05], [-1.2, -1.5, 1.35], [2.6, 0.8, 1.15], [6.2, -0.8, 0.9]]   ## x, z, height
const SLOPE := 0.12          ## rise of the sand per metre
const WASH_S := 7.0          ## seconds for the wash to run up and back
const WASH_RUN := 1.75       ## how far up the sand the wash runs (m)
const SEABED_M := 7.0        ## how far past the water line the sand goes on, seen through the shallows

var posts: Array[Vector3] = []   ## the foot of each oak post (stage space)
var palms: Array[Vector3] = []   ## the foot of each coconut palm (stage space)
var _sand_mat: Material
var _palm_mat: ShaderMaterial


func _init(stage_look: String = "") -> void:
	kind = "beach"
	look = stage_look
	edge_z = EDGE_Z
	ready_yaw = 0.6
	length = LENGTH - RIGHT_M
	people_at = [4.5, 10.0, 17.0, 26.0]
	stand_back = 0.4
	lamp_first = 1000.0   # no lamps on a beach
	build()


## Local depth of the water line in front of the angler (z out from the edge).
func waterline_z() -> float:
	return DECK_Y / SLOPE


func _build_surface() -> void:
	_sand_mat = sand_material()
	if look == VOLCANIC and _sand_mat is ShaderMaterial:
		(_sand_mat as ShaderMaterial).set_shader_parameter("tint", BLACK_SAND)
	# The slope: one slab through the edge, going on under the shallows until
	# the sea over it is opaque. The wet sand and the wash are drawn on it
	# (sand.gdshader).
	var back := -20.0
	var front := waterline_z() + SEABED_M
	var slab := _box(Vector3(LENGTH, 0.2, front - back), Vector3(LENGTH * 0.5 - RIGHT_M, 0.0, (front + back) * 0.5), _sand_mat)
	slab.rotation.x = atan(SLOPE)
	slab.position.y = -SLOPE * slab.position.z - 0.1
	if look == POSTS:
		_build_posts()
	elif look == PALMS:
		_build_palms()


func _build_palms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1635
	_palm_mat = ShaderMaterial.new()
	_palm_mat.shader = preload("res://ui/sea/palm.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = palm_mesh()
	mm.instance_count = PALM_AT.size() + ISLET_PALMS.size()
	for i in PALM_AT.size():
		var p := PALM_AT[i]
		palms.append(Vector3(p[0], -SLOPE * float(p[1]), p[1]))
		var turn := Basis(Vector3.UP, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, p[2])
		mm.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3.ONE * float(p[3])), palms[i]))
	for i in ISLET_PALMS.size():
		var p := ISLET_PALMS[i]
		mm.set_instance_transform(PALM_AT.size() + i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * float(p[2])), ISLET_AT + Vector3(p[0], 2.0, p[1])))
	var grove := MultiMeshInstance3D.new()
	grove.multimesh = mm
	grove.material_override = _palm_mat
	add_child(grove)
	_build_islet(rng)


## A hump of dark rock with a green top.
func _build_islet(rng: RandomNumberGenerator) -> void:
	var rock := pbr_material("rock_face_03", Color(0.46, 0.42, 0.38), 3.0)
	var bush := _material(Color(0.13, 0.22, 0.06), 0.0, 0.9, 0.0)
	for k in 13:
		var u := (k + 0.5) / 13.0 * 2.0 - 1.0
		var tall := 2.3 * sqrt(1.0 - u * u) + 0.5
		var stone := MeshInstance3D.new()
		stone.mesh = Rocks3D.boulder_mesh(k % Rocks3D.SHAPES + 1)
		stone.material_override = rock
		stone.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(5.2, tall * 1.7, 4.6) * rng.randf_range(0.8, 1.15)), ISLET_AT + Vector3(u * 11.0, tall * 0.25, rng.randf_range(-1.6, 1.6)))
		add_child(stone)
	for k in 9:
		var u := (k + 0.5) / 9.0 * 2.0 - 1.0
		var tuft := SphereMesh.new()
		tuft.radius = 1.0
		tuft.height = 2.0
		tuft.radial_segments = 10
		tuft.rings = 5
		var leaves := _mesh(tuft, bush)
		leaves.position = ISLET_AT + Vector3(u * 8.4, 1.3 + 1.3 * sqrt(1.0 - u * u), rng.randf_range(-0.8, 0.8))
		leaves.scale = Vector3(rng.randf_range(1.2, 2.0), rng.randf_range(0.6, 1.0), 1.5)


## One coconut palm: a ringed trunk that leans towards +z and straightens, a
## crown of feathered fronds and a few coconuts under it. Vertex colours, the
## alpha says how far the wind moves it (palm.gdshader).
static func palm_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var bark := PackedColorArray()
	for i in 15:
		var u := i / 14.0
		centres.append(Vector3(0.12 * sin(u * 3.0), -0.3 + 6.6 * u, 2.3 * pow(u, 1.55)))
		radii.append(lerpf(0.16, 0.095, u) + (0.09 if i == 0 else 0.0) + (0.012 if i % 2 == 0 else 0.0))
		bark.append(Color(Color(0.60, 0.53, 0.44).darkened(0.16 if i % 2 == 0 else 0.0), 0.35 * u * u))
	kit.tube(centres, radii, 7, bark)
	var crown := centres[14]
	for k in 5:
		var a := TAU * k / 5.0
		kit.ellipsoid(crown + Vector3(cos(a) * 0.17, -0.16, sin(a) * 0.17), Basis.IDENTITY, Vector3(0.11, 0.135, 0.11), Color(0.50, 0.46, 0.20, 0.4), 7, 4)
	var fronds := 15
	for f in fronds:
		var turn := TAU * f / fronds + rng.randf_range(-0.14, 0.14)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var side := out.cross(Vector3.UP)
		var up: float = [0.95, 0.25, 0.62][f % 3] + rng.randf_range(-0.1, 0.1)   # some stand, some hang
		var long := rng.randf_range(2.3, 2.9)
		var green := Color(0.30, 0.47, 0.17).lerp(Color(0.46, 0.58, 0.22), rng.randf())
		if f % 3 == 1:
			green = green.lerp(Color(0.62, 0.55, 0.26), 0.35)   # the lowest turn yellow
		var last := crown
		for j in range(1, 15):
			var u := j / 14.0
			var rib := crown + out * long * sin(u * 1.35) / sin(1.35) + Vector3.UP * (up * u * 1.7 - (up + 1.05) * u * u * 1.25)
			var wide := 0.62 * sin(PI * pow(u, 0.62)) + 0.05
			for s: float in [-1.0, 1.0]:
				# A leaflet: from the rib outwards, towards the tip and down.
				var tip := rib + side * s * wide + (rib - last).normalized() * wide * 0.55 - Vector3.UP * wide * 0.42
				var base := kit.verts.size()
				var tint := Color(green.lightened(0.10 * u) if s > 0.0 else green.darkened(0.12), u)
				var n := (tip - last).cross(rib - last).normalized()
				if n.y < 0.0:
					n = -n
				kit.verts.append_array([last, rib, tip])
				kit.normals.append_array([n, n, n])
				kit.colors.append_array([tint, tint, Color(tint.lightened(0.12), minf(u + 0.12, 1.0))])
				kit.indices.append_array([base, base + 1, base + 2])
			last = rib
	return kit.commit()


func _build_posts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1689
	for x: float in POST_ROWS:
		for i in POSTS_A_ROW:
			var z := -3.4 + i * 0.62 + rng.randf_range(-0.08, 0.08)
			posts.append(Vector3(x + rng.randf_range(-0.12, 0.12), -SLOPE * z, z))
	var trunk := CylinderMesh.new()
	trunk.top_radius = POST_R * 0.86
	trunk.bottom_radius = POST_R
	trunk.height = 1.0
	trunk.radial_segments = 9
	trunk.rings = 1
	# The planks come with a colour map alone, so no pbr_material here.
	var oak := StandardMaterial3D.new()
	oak.albedo_texture = load("%s/weathered_brown_planks/diff.webp" % ASSET_DIR)
	oak.albedo_color = Color(1.05, 0.95, 0.84)
	oak.roughness = 0.95
	oak.uv1_scale = Vector3(1.0, 1.6, 1.0)
	oak.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	oak.vertex_color_use_as_albedo = true
	trunk.material = oak
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = trunk
	mm.instance_count = posts.size()
	for i in posts.size():
		var high := rng.randf_range(1.5, 2.3)
		var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06)) * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05))
		var thick := rng.randf_range(0.85, 1.2)
		mm.set_instance_transform(i, Transform3D(lean * Basis.from_scale(Vector3(thick, high + 0.6, thick)), posts[i] + Vector3(0.0, high * 0.5 - 0.3, 0.0)))
		mm.set_instance_color(i, Color(1, 1, 1).darkened(rng.randf_range(0.0, 0.45)))
	var row := MultiMeshInstance3D.new()
	row.multimesh = mm
	add_child(row)


## The sand's height in the sea's world as (x, z, 1) times this: the sea is
## clear where it is shallow over it (sea.gdshader, SHORE).
func shore_plane() -> Vector3:
	return Vector3(0.0, SLOPE, DECK_Y + SLOPE * EDGE_Z)


func landing_spot() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, atan(SLOPE)), Vector3(0.0, SLOPE * 0.55, -0.55))


func photo_spot() -> Vector3:
	return Vector3(0.0, SLOPE * 0.45, -0.45)


## The sand with the wash on it, or plain sand without the texture set.
static func sand_material() -> Material:
	var dir := "%s/coast_sand_01" % ASSET_DIR
	if not ResourceLoader.exists("%s/diff.webp" % dir):
		return pbr_material("coast_sand_01", Color(0.95, 0.9, 0.82), 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/sea/sand.gdshader")
	mat.set_shader_parameter("sand_diff", load("%s/diff.webp" % dir))
	mat.set_shader_parameter("sand_nor", load("%s/nor.webp" % dir))
	mat.set_shader_parameter("sand_rough", load("%s/rough.webp" % dir))
	mat.set_shader_parameter("noise_tex", SeaMaps.cloud())
	mat.set_shader_parameter("slope", SLOPE)
	mat.set_shader_parameter("wash_s", WASH_S)
	mat.set_shader_parameter("wash_run", WASH_RUN)
	return mat


func set_light(light: float) -> void:
	super.set_light(light)
	if _sand_mat is ShaderMaterial:
		(_sand_mat as ShaderMaterial).set_shader_parameter("night", clampf(1.0 - light, 0.0, 1.0))


func set_sea(chop: float) -> void:
	if _palm_mat:
		_palm_mat.set_shader_parameter("wind", clampf(chop, 0.0, 1.0))
	if _sand_mat is ShaderMaterial:
		(_sand_mat as ShaderMaterial).set_shader_parameter("chop", clampf(chop, 0.0, 1.0))


func set_wet(wet: float) -> void:
	super.set_wet(wet)
	if _sand_mat is ShaderMaterial:
		(_sand_mat as ShaderMaterial).set_shader_parameter("rained", wet)


## The neighbours stand on the slope, a little higher the further back.
func arrange(spots: Array[Dictionary]) -> void:
	super.arrange(spots)
	for p: Node3D in _people:
		p.position.y = -SLOPE * p.position.z
