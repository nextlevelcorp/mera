class_name Fish3D
extends MeshInstance3D
## A fish of its own species (2026-12-23): FishModel's body, bent along a
## spine of points in the shaders (fish_body, fish_fin, fish_eye), so one mesh
## serves a jump, the landing and lift on the line, the hand that unhooks it
## and the pictures of the album. A fish under the water is not a mesh: the
## sea shader draws it as a shadow (sea.gdshader, fish_shadow). Visual only.

const POINTS := 24                 ## of the spine, as in fish_bend.gdshaderinc
const SHADERS := ["res://ui/sea/fish_body.gdshader", "res://ui/sea/fish_fin.gdshader", "res://ui/sea/fish_eye.gdshader"]

var species_id := ""
var model: FishModel
var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	for path: String in SHADERS:
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		_mats.append(mat)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Takes the look of a species (an unknown id looks like a horse mackerel).
func set_species(id: String) -> void:
	if id == species_id:
		return
	species_id = id
	model = FishModel.of(id)
	mesh = model.mesh
	var look := model.look
	var skin_id := id if FishModel.looks()["species"].has(id) else "istavrit"
	_mats[FishModel.BODY].set_shader_parameter("skin", load(FishModel.SKIN_DIR + skin_id + ".webp"))
	_mats[FishModel.BODY].set_shader_parameter("scales", load(FishModel.SKIN_DIR + "scales.png"))
	var s: Array = look.get("scales", [1.0, 1.0, 0.0])
	_mats[FishModel.BODY].set_shader_parameter("scale_set", Vector3(s[0], s[1], s[2]))
	_mats[FishModel.BODY].set_shader_parameter("gill", model.gill)
	_mats[FishModel.BODY].set_shader_parameter("silver", float(look["silver"]))
	_mats[FishModel.FINS].set_shader_parameter("fin_colour", Color(String(look["fin"])))
	_mats[FishModel.FINS].set_shader_parameter("edge_colour", Color(String(look["fin_edge"])))
	for k in [FishModel.BODY, FishModel.FINS]:
		_mats[k].set_shader_parameter("tail_colour", Color(String(look.get("tail", look["fin"]))))
	_mats[FishModel.FINS].set_shader_parameter("white_edge", float(look.get("white_edge", 0.0)))
	_mats[FishModel.FINS].set_shader_parameter("mottled", 1.0 if "mottle" in look["marks"] else 0.0)
	_mats[FishModel.EYES].set_shader_parameter("iris", Color(String(look["eye"][3])))
	for k in 3:
		set_surface_override_material(k, _mats[k])
		_mats[k].set_shader_parameter("hinge", model.hinge)


## Shows the fish along a spine (mouth first, any number of points above 2).
## back: the direction of its back; length_m: the fish's length. The mouth
## opens by gape (radians).
func show_along(spine_in: PackedVector3Array, back: Vector3, length_m: float, gape := 0.0) -> void:
	if spine_in.size() < 3:
		visible = false
		return
	if model == null:
		set_species("istavrit")
	visible = true
	var spine := _resample(spine_in, POINTS)
	var backs := PackedVector3Array()
	var last := back
	for i in POINTS:
		var t := (spine[mini(i + 1, POINTS - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var a := back.slide(t) if t.length() > 0.5 else last
		if a.length() > 0.05:
			last = a.normalized()
		backs.append(last)
	# The shader bends the body, so its box is set here: tight, because an object
	# only takes the first few lamps its box touches.
	var box := AABB(spine[0], Vector3.ZERO)
	for at: Vector3 in spine:
		box = box.expand(at)
	custom_aabb = box.grow(length_m * 0.35)
	for mat: ShaderMaterial in _mats:
		mat.set_shader_parameter("spine", spine)
		mat.set_shader_parameter("back", backs)
		mat.set_shader_parameter("size", length_m)
		mat.set_shader_parameter("gape", gape)


func hide_fish() -> void:
	visible = false


## The spine again as count points, evenly along its own points.
static func _resample(spine: PackedVector3Array, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := spine.size()
	for j in count:
		var f := float(j) / float(count - 1) * float(n - 1)
		var i := mini(int(f), n - 2)
		out.append(spine[i].lerp(spine[i + 1], f - float(i)))
	return out
