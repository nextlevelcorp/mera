class_name FishPicture
extends TextureRect
## A still picture of a species, rendered from its 3D model by
## tools/fish/render_pictures.gd: side on with the head to the right, or from
## above. As a node it can be a shadow (a species not caught yet); draw_bent
## lays the picture along a moving spine on any canvas item.

const FRAME := Vector2(1.2, 0.6)   ## what a picture shows, in fish lengths
const DIR := "res://assets/fish/pic/"
const SHADOW := "shader_type canvas_item;
uniform vec4 tint : source_color;
void fragment() { COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a); }"

static var _shadow_shader: Shader


static func texture_of(species_id: String, from_above: bool = false) -> Texture2D:
	var path := DIR + species_id + ("_top" if from_above else "") + ".webp"
	return load(path if ResourceLoader.exists(path) else DIR + "istavrit.webp")


## The same picture for a canvas item that draws it itself. A draw command
## keeps only the texture's number, so the item must keep the texture: without
## it the picture is freed before the frame is drawn and shows as white.
static func held_by(ci: CanvasItem, species_id: String, from_above: bool = false) -> Texture2D:
	var texture := texture_of(species_id, from_above)
	ci.set_meta("fish_%s_%s" % [species_id, "top" if from_above else "side"], texture)
	return texture


## A picture whose fish is length_px long, its middle at `centre`; with a
## shadow colour the whole fish is that colour.
static func make(species_id: String, centre: Vector2, length_px: float, shadow := Color.TRANSPARENT) -> FishPicture:
	var p := FishPicture.new()
	p.texture = texture_of(species_id)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = FRAME * length_px
	p.position = centre - p.size * 0.5
	if shadow.a > 0.0:
		if _shadow_shader == null:
			_shadow_shader = Shader.new()
			_shadow_shader.code = SHADOW
		var mat := ShaderMaterial.new()
		mat.shader = _shadow_shader
		mat.set_shader_parameter("tint", shadow)
		p.material = mat
	return p


## The picture along `spine` (head first, in pixels), so a drawn fish can
## swim. `flip` turns its back to the other side.
static func draw_bent(ci: CanvasItem, picture: Texture2D, spine: PackedVector2Array, length_px: float, flip: bool = false, tint := Color.WHITE) -> void:
	var n := spine.size()
	var margin := (FRAME.x - 1.0) * 0.5
	var half := FRAME.y * 0.5 * length_px * (-1.0 if flip else 1.0)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tris := PackedInt32Array()
	for i in range(-1, n + 1):
		var j := clampi(i, 0, n - 1)
		var along := (spine[mini(j + 1, n - 1)] - spine[maxi(j - 1, 0)]).normalized()
		var at := spine[j] + along * margin * length_px * (i - j)
		var side := Vector2(-along.y, along.x) * half
		var u := (FRAME.x - margin * (1.0 + (i - j)) - float(j) / (n - 1)) / FRAME.x
		pts.append_array([at + side, at - side])
		uvs.append_array([Vector2(u, 0.0), Vector2(u, 1.0)])
		if i < n:
			var k := pts.size() - 2
			tris.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), tris, pts, PackedColorArray([tint]), uvs, PackedInt32Array(), PackedFloat32Array(), picture.get_rid())
