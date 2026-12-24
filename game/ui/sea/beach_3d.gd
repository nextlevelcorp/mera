class_name Beach3D
extends Stage3D
## A beach (owner, 2026-11-24: "at least one place should be a beach, not a
## breakwater"): sand sloping gently into the sea, darker where the wash
## reaches, and the wash itself, which runs up the sand in tongues with foam at
## its front and slides back (sand.gdshader). No rail and no lamps; the neighbours stand well apart along
## the water. Sand is the CC0 coast_sand_01 texture from Poly Haven. Generic:
## the slope and the wash are design fills, not a survey of a real beach.

const EDGE_Z := 0.6
const LENGTH := 120.0
const BLACK_SAND := Color(0.20, 0.225, 0.27)   ## on the light sand of the texture (design fill)
## Rows of oak trunks down the beach (POSTS), after the "brise-lames" of the
## Sillon at Saint-Malo; where the rows stand and how high they are is a
## design fill. Clear of the angler, the fish on the line and the neighbours.
const POST_ROWS: Array[float] = [-15.0, -7.6, 7.3, 13.6, 21.6, 31.0, 40.0]
const POSTS_A_ROW := 22
const POST_R := 0.15
const SLOPE := 0.12          ## rise of the sand per metre
const WASH_S := 7.0          ## seconds for the wash to run up and back
const WASH_RUN := 1.75       ## how far up the sand the wash runs (m)
const SEABED_M := 7.0        ## how far past the water line the sand goes on, seen through the shallows

var posts: Array[Vector3] = []   ## the foot of each oak post (stage space)
var _sand_mat: Material


func _init(stage_look: String = "") -> void:
	kind = "beach"
	look = stage_look
	edge_z = EDGE_Z
	ready_yaw = 0.6
	length = LENGTH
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
	var slab := _box(Vector3(LENGTH, 0.2, front - back), Vector3(LENGTH * 0.5 - 20.0, 0.0, (front + back) * 0.5), _sand_mat)
	slab.rotation.x = atan(SLOPE)
	slab.position.y = -SLOPE * slab.position.z - 0.1
	if look == POSTS:
		_build_posts()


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
