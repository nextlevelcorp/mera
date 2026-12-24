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
const SLOPE := 0.12          ## rise of the sand per metre
const WASH_S := 7.0          ## seconds for the wash to run up and back
const WASH_RUN := 1.75       ## how far up the sand the wash runs (m)
const SEABED_M := 7.0        ## how far past the water line the sand goes on, seen through the shallows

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
