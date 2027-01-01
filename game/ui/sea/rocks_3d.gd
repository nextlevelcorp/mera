class_name Rocks3D
extends Stage3D
## A rocky shore (a rock point, rock armour, the rocks under a fort or a
## cliff): the angler stands on a shelf of flat rock above a broken edge of
## boulders that go down into the sea, with more rocks awash beyond it. No
## rail and no lamps. The rocks are spheres pushed in and out by seeded
## noise, a few shapes drawn many times (MultiMesh), with the CC0 rock_face_03
## texture from Poly Haven in rocks.gdshader, which wets them and lays foam
## where the sea's waves meet them. When a bigger wave of a set breaks on the
## edge, spray bursts up (more often and higher in a rough sea). Generic: no
## real shore is modelled; the shapes, sizes and timings are design fills.
## Rock armour (a position tagged as armour, an apron or rubble) is laid
## from angular quarry blocks, tipped every way, instead of rounded boulders.
## At night a lantern stands on the rocks beside the angler: there are no
## lamps on a rocky shore, and anglers carry their own light.

const EDGE_Z := 0.8
const FOOT_Z := 1.6          ## past the broken edge's boulders
const LENGTH := 95.0
const START_X := -15.0       ## the rocks run from here along the edge to LENGTH
const RIGHT_ROCKS_M := 45.0   ## and on to the right as far as this: boulders cost more than a deck
const SHAPES := 5            ## boulder shapes, each drawn many times
const SPRAY_AT: Array[float] = [-3.5, 2.5, 7.5]   ## where along the edge spray can burst (m)
const TOP := 0.4             ## a boulder's flattened top, in its own size (boulder_mesh)
const FOOT := 0.42           ## and its flattened foot
const LANE := 2.5            ## no rock awash this close along the edge to the angler (m)
const ARMOUR := "armour"     ## the look of rock armour (Stage3D.look)
const ARMOUR_WORDS: Array[String] = ["armour", "apron", "rubble"]   ## in a position's structure_tags
const ARMOUR_TINT := Color(0.62, 0.6, 0.56)
const BASALT_TINT := Color(0.19, 0.19, 0.21)   ## black volcanic rock (design fill)
const LANTERN_AT := Vector3(1.3, 0.0, -0.5)   ## on the shelf, at the angler's left hand

var _rock_mat: Material
var _spray: Array[CPUParticles3D] = []
var _chop := 0.3
var _t := 0.0
var _next_burst := 2.0
var _rng := RandomNumberGenerator.new()


func _init(stage_look: String = "") -> void:
	kind = "rocks"
	look = stage_look
	near_at = LANTERN_AT + Vector3(0.0, 0.3, 0.0)
	edge_z = EDGE_Z
	foot = Vector2(0.05, FOOT_Z)
	ready_yaw = 0.75
	length = LENGTH
	people_at = [4.5, 6.6, 9.4, 13.5]
	stand_back = 0.3
	lamp_first = 1000.0   # no lamps on the rocks
	_rng.seed = 7
	build()
	_build_lantern()


func _build_surface() -> void:
	_rock_mat = rock_material()
	if look == ARMOUR and _rock_mat is ShaderMaterial:
		(_rock_mat as ShaderMaterial).set_shader_parameter("tint", ARMOUR_TINT)   # weathered quarry stone, darker than sunlit boulders
	elif look == VOLCANIC and _rock_mat is ShaderMaterial:
		(_rock_mat as ShaderMaterial).set_shader_parameter("tint", BASALT_TINT)
	# A bed of rock under the shelf that fills the gaps between its rocks.
	_box(Vector3(LENGTH + RIGHT_ROCKS_M, 1.0, 14.0), Vector3((LENGTH - RIGHT_ROCKS_M) * 0.5, -0.56, -7.2), _rock_mat)
	var placed := layout(look == ARMOUR)
	for i in SHAPES:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = block_mesh(i + 1) if look == ARMOUR else boulder_mesh(i + 1)
		mm.instance_count = (placed[i] as Array).size()
		for k in mm.instance_count:
			mm.set_instance_transform(k, placed[i][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _rock_mat
		add_child(mmi)
	for sx: float in SPRAY_AT:
		_spray.append(_make_spray(Vector3(sx, -0.3, 0.45)))


## The look for a position's structure_tags: rock armour when a tag names
## armour, an apron or rubble, else the natural rocks ("").
static func look_for(tags: Array) -> String:
	for tag: String in tags:
		for word: String in ARMOUR_WORDS:
			if tag.to_lower().contains(word):
				return ARMOUR
	return ""


## Where the boulders lie, the same every time: for each of the SHAPES
## boulder shapes, the transforms of its copies. Armour blocks are tipped
## further than boulders, those on the shelf less than the rest.
static func layout(armour: bool = false) -> Array:
	var tip_shelf := 0.2 if armour else 0.12
	var tip := 0.45 if armour else 0.12
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var placed: Array = []
	for i in SHAPES:
		placed.append([])
	# Then the stretch further to the right, for when the head turns that way.
	for span: Vector2 in [Vector2(START_X, LENGTH), Vector2(-RIGHT_ROCKS_M, START_X)]:
		# The shelf underfoot: big flat rocks with their tops about level with the deck.
		var x := START_X
		while x < span.y:
			for row in 2:
				var size := Vector3(rng.randf_range(1.6, 3.0), rng.randf_range(0.5, 0.8), rng.randf_range(1.4, 2.4))
				var at := Vector3(x + rng.randf_range(-0.4, 0.4), rng.randf_range(-0.05, 0.04) - size.y * TOP, -0.9 - row * 2.0 + rng.randf_range(-0.3, 0.3))
				placed[rng.randi() % SHAPES].append(_rock_at(at, size, rng.randf() * TAU, rng.randf_range(-tip_shelf, tip_shelf)))
			x += rng.randf_range(1.6, 2.6)
		# The broken edge: boulders straddling the line, their feet in the sea.
		x = span.x
		while x < span.y:
			var size := Vector3(rng.randf_range(0.9, 1.9), rng.randf_range(0.6, 1.1), rng.randf_range(0.8, 1.4))
			var at := Vector3(x, -0.62 + rng.randf_range(-0.2, 0.12), rng.randf_range(0.0, 0.55))
			placed[rng.randi() % SHAPES].append(_rock_at(at, size, rng.randf() * TAU, rng.randf_range(-tip, tip)))
			x += rng.randf_range(0.7, 1.3)
		# Rocks awash further out: the waves break over their tops. None in the
		# angler's own lane, where the line goes out and the fish comes in.
		x = span.x
		while x < span.y:
			var size := Vector3(rng.randf_range(0.6, 1.4), rng.randf_range(0.4, 0.7), rng.randf_range(0.6, 1.2))
			var at := Vector3(x, -0.6 - size.y * 0.35 + rng.randf_range(-0.08, 0.08), rng.randf_range(1.3, 3.2))
			var rock := _rock_at(at, size, rng.randf() * TAU, rng.randf_range(-tip, tip))
			var shape := rng.randi() % SHAPES
			if absf(x) > LANE:
				placed[shape].append(rock)
			x += rng.randf_range(1.8, 4.5)
	return placed


## On the shelf's tops, which stand a little above the deck.
func landing_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.09, -0.55))


func photo_spot() -> Vector3:
	return Vector3(0.0, 0.09, -0.45)


## A boulder of unit size centred on its middle, scaled to size, turned
## about the vertical and tipped by tilt (radians).
static func _rock_at(at: Vector3, size: Vector3, turn: float, tilt: float) -> Transform3D:
	var turned := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt)
	return Transform3D(turned * Basis.from_scale(size), at)


## The rock material: rocks.gdshader with the rock_face_03 set, or a plain
## grey stand-in when the set is missing (as Stage3D.pbr_material does).
static func rock_material() -> Material:
	var dir := "%s/rock_face_03" % ASSET_DIR
	if not ResourceLoader.exists("%s/diff.webp" % dir):
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.5, 0.48, 0.45)
		fallback.roughness = 0.9
		return fallback
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/sea/rocks.gdshader")
	mat.set_shader_parameter("rock_diff", load("%s/diff.webp" % dir))
	mat.set_shader_parameter("rock_nor", load("%s/nor.webp" % dir))
	mat.set_shader_parameter("rock_rough", load("%s/rough.webp" % dir))
	return mat


## A boulder of unit size (about 1 m across): a sphere whose surface is
## pushed in and out by seeded noise, flatter on the top and the bottom.
## Smooth normals, so the seams of the sphere do not show.
static func boulder_mesh(seed_value: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 12   # about 190 triangles: a few hundred boulders stay cheap on a phone
	sphere.rings = 8
	var arrays := sphere.get_mesh_arrays()
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.4
	noise.fractal_octaves = 3
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		var d := verts[i].normalized()
		var r := 0.5 * (1.0 + 0.32 * noise.get_noise_3dv(d * 1.3))
		var v := d * r
		v.y = clampf(v.y, -FOOT, TOP)
		st.add_vertex(v)
	for idx: int in arrays[Mesh.ARRAY_INDEX]:
		st.add_index(idx)
	st.generate_normals()
	return st.commit()


## A quarry block of unit size, as boulder_mesh: a box cut into facets
## whose corners are pushed about by seeded noise, with flat faces and hard
## edges (about 50 triangles).
static func block_mesh(seed_value: int) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3(0.9, TOP + FOOT, 0.9)
	box.subdivide_width = 1
	box.subdivide_height = 1
	box.subdivide_depth = 1
	var arrays := box.get_mesh_arrays()
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 2.2
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx: int in arrays[Mesh.ARRAY_INDEX]:
		var v := verts[idx] + Vector3(0.0, (TOP - FOOT) * 0.5, 0.0)
		# The same corner gets the same push on every face, so the block stays closed.
		v += Vector3(noise.get_noise_3dv(v), noise.get_noise_3dv(v + Vector3(7.0, 0.0, 0.0)), noise.get_noise_3dv(v + Vector3(0.0, 0.0, 7.0))) * 0.22
		v.y = clampf(v.y, -FOOT, TOP)
		st.add_vertex(v)
	st.generate_normals()   # no shared vertices: one normal per face
	return st.commit()


## The lantern on the rocks beside the angler: dark at day, lit at night by
## the stage's lamp glow, with the near light (near_at) in its glass.
func _build_lantern() -> void:
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.12, 0.13, 0.12)
	body.roughness = 0.6
	_box(Vector3(0.16, 0.04, 0.16), LANTERN_AT + Vector3(0.0, 0.02, 0.0), body)
	_box(Vector3(0.16, 0.03, 0.16), LANTERN_AT + Vector3(0.0, 0.27, 0.0), body)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.06
	glass.bottom_radius = 0.06
	glass.height = 0.21
	glass.radial_segments = 10
	_mesh(glass, _lamp_mat).position = LANTERN_AT + Vector3(0.0, 0.145, 0.0)


## Spray for one place on the edge: drops thrown up and towards the land
## when a wave breaks there, falling back under gravity.
func _make_spray(at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.emitting = false
	p.one_shot = true
	p.local_coords = true   # the rocks do not move
	p.amount = 64
	p.lifetime = 1.1
	p.explosiveness = 0.9
	p.direction = Vector3(0.0, 1.0, -0.35)
	p.spread = 32.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.9, 0.1, 0.25)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.6))
	grow.add_point(Vector2(1.0, 1.3))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 0.9))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _drop_texture()
	quad.material = mat
	p.mesh = quad
	add_child(p)
	return p


static func _drop_texture() -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	var g := Gradient.new()   # a drop: a bright core with a soft rim
	g.set_color(0, Color(0.95, 0.97, 1.0, 1.0))
	g.set_color(1, Color(0.95, 0.97, 1.0, 0.0))
	g.add_point(0.45, Color(0.95, 0.97, 1.0, 0.8))
	tex.gradient = g
	return tex


## The sea's chop (0 to 1): the waves the rock shader follows and how hard
## they break on the edge.
func set_sea(chop: float) -> void:
	_chop = clampf(chop, 0.0, 1.0)
	if _rock_mat is ShaderMaterial:
		(_rock_mat as ShaderMaterial).set_shader_parameter("chop", _chop)


func set_wet(wet: float) -> void:
	super.set_wet(wet)
	if _rock_mat is ShaderMaterial:
		(_rock_mat as ShaderMaterial).set_shader_parameter("rained", wet)


## Seconds until the next wave of a set breaks on the edge: every 4 to 12 s
## in a calm sea, every 1.5 to 4 s in a rough one.
static func burst_gap(chop: float, roll: float) -> float:
	return lerpf(lerpf(4.0, 12.0, roll), lerpf(1.5, 4.0, roll), clampf(chop, 0.0, 1.0))


## How hard the spray is thrown up (m/s) for a breaking wave in this chop.
static func burst_speed(chop: float) -> float:
	return 1.5 + 4.0 * clampf(chop, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	if _t < _next_burst or _spray.is_empty():
		return
	_next_burst = _t + burst_gap(_chop, _rng.randf())
	var p: CPUParticles3D = _spray[_rng.randi() % _spray.size()]
	var v := burst_speed(_chop)
	p.initial_velocity_min = v * 0.6
	p.initial_velocity_max = v
	p.restart()
