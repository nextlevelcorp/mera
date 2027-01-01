class_name Quay3D
extends Stage3D
## A stone quay (roadmap R5, the second stage): a cobbled apron, a stone
## coping at the edge with no rail, iron bollards every few metres, a wet
## stone wall going down into the water and low lamp standards, with CC0
## textures from Poly Haven (cobblestone_floor_04, rough_concrete,
## stone_wall_04, rusty_metal_02). The
## neighbours stand right at the edge. The look along the quay is gentler
## than along a bridge. Generic: no real quay is modelled yet (the first
## position that uses it needs sourced data, roadmap R14).
## TIMBER is a wooden jetty instead (2026-12-24, after the pontoon of Les
## Anses-d'Arlet): a narrow deck of planks on piles, the sea on both sides, no
## stone and no lamps. Its measures are a design fill.

const EDGE_Z := 0.9
const LENGTH := 90.0 + RIGHT_M
const JETTY_LENGTH := 66.0
const JETTY_RIGHT := 20.0            ## of that, to the right of the angler
const JETTY_WIDE := 3.6
## Where its piles stand along the edge: clear of the angler and the neighbours.
const PILES: Array[float] = [-5.6, -2.4, 2.4, 7.7, 10.8, 14.6, 18.0, 21.4, 24.8, 28.2, 31.6, 35.0, 38.4, 41.8, 45.2, -9.0, -12.4, -15.8, -19.2]


func _init(stage_look: String = "") -> void:
	kind = "quay"
	look = stage_look
	edge_z = EDGE_Z
	ready_yaw = 0.72
	length = LENGTH - RIGHT_M
	people_at = [4.5, 6.4, 9.0, 12.5]
	stand_back = 0.12
	lamp_first = 9.0
	lamp_step = 18.0
	lamp_height = 4.2
	if look == TIMBER:
		length = JETTY_LENGTH - JETTY_RIGHT
		lamp_first = 1000.0
	build()


func _build_surface() -> void:
	if look == TIMBER:
		_build_jetty()
		return
	var cobbles := pbr_material("cobblestone_floor_04", Color(0.85, 0.83, 0.8), 1.5)
	var stone := pbr_material("rough_concrete", Color(0.95, 0.93, 0.9), 2.0)
	var wet := pbr_material("stone_wall_04", Color(0.4, 0.45, 0.5), 1.5)
	var iron := pbr_material("rusty_metal_02", Color(0.7, 0.7, 0.72), 0.8, 0.25)
	var back := -6.0 - RIGHT_M
	# The apron, the coping and the wall below the waterline.
	_box(Vector3(LENGTH, 0.6, 16.0), Vector3(LENGTH * 0.5 + back, -0.3, -8.0), cobbles)
	_box(Vector3(LENGTH, 0.22, 0.7), Vector3(LENGTH * 0.5 + back, 0.11, 0.2), stone)
	_box(Vector3(LENGTH, 5.2, 0.5), Vector3(LENGTH * 0.5 + back, -3.2, 0.35), wet)   # down past low water (Tide)
	# Bollards every 8 m, with a cap.
	var x := 3.0 - 88.0
	while x < LENGTH + back:
		var body := CylinderMesh.new()
		body.top_radius = 0.14
		body.bottom_radius = 0.2
		body.height = 0.5
		body.radial_segments = 12
		_mesh(body, iron).position = Vector3(x, 0.35, -0.55)
		var cap := SphereMesh.new()
		cap.radius = 0.19
		cap.height = 0.2
		cap.radial_segments = 12
		cap.rings = 4
		_mesh(cap, iron).position = Vector3(x, 0.62, -0.55)
		x += 8.0


func _build_jetty() -> void:
	var wood := StandardMaterial3D.new()   # the planks come with a colour map alone, so no pbr_material here
	wood.albedo_texture = load("%s/weathered_brown_planks/diff.webp" % ASSET_DIR)
	wood.albedo_color = Color(1.5, 1.42, 1.34)
	wood.roughness = 0.9
	wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var mid := JETTY_LENGTH * 0.5 - JETTY_RIGHT
	var back := 0.55 - JETTY_WIDE
	# The deck: planks laid across, so the picture is turned a quarter.
	var deck := PlaneMesh.new()
	deck.size = Vector2(JETTY_WIDE, JETTY_LENGTH)
	var across := wood.duplicate() as StandardMaterial3D
	across.uv1_scale = Vector3(JETTY_WIDE / 2.2, JETTY_LENGTH / 2.2, 1.0)
	var top := _mesh(deck, across)
	top.position = Vector3(mid, 0.0, 0.55 - JETTY_WIDE * 0.5)
	top.rotation.y = PI * 0.5
	# The beams under both edges and a kerb of squared timber on them.
	var beam := wood.duplicate() as StandardMaterial3D
	beam.albedo_color = Color(1.0, 0.93, 0.86)
	beam.uv1_triplanar = true
	beam.uv1_scale = Vector3.ONE * 0.45
	for z: float in [0.47, back + 0.08]:
		_box(Vector3(JETTY_LENGTH, 0.26, 0.16), Vector3(mid, -0.15, z), beam)
		_box(Vector3(JETTY_LENGTH, 0.09, 0.14), Vector3(mid, 0.045, z), beam)
	var pile := CylinderMesh.new()
	pile.top_radius = 0.105
	pile.bottom_radius = 0.12
	pile.height = 1.0
	pile.radial_segments = 10
	pile.rings = 1
	var trunk := wood.duplicate() as StandardMaterial3D
	trunk.uv1_scale = Vector3(1.0, 1.4, 1.0)
	trunk.vertex_color_use_as_albedo = true
	pile.material = trunk
	var rng := RandomNumberGenerator.new()
	rng.seed = 1671
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = pile
	mm.instance_count = PILES.size() * 2
	for i in mm.instance_count:
		var high := rng.randf_range(0.62, 0.86)
		var z := 0.68 if i % 2 == 0 else back - 0.13
		var foot := -3.4
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.03, 0.03)) * Basis.from_scale(Vector3(1.0, high - foot, 1.0)), Vector3(PILES[i / 2], (high + foot) * 0.5, z)))
		mm.set_instance_color(i, Color(1, 1, 1).darkened(rng.randf_range(0.0, 0.3)))
	var row := MultiMeshInstance3D.new()
	row.multimesh = mm
	add_child(row)
