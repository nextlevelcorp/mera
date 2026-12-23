class_name PhotoPrint
extends Control
## A photo of a catch as a print to keep or share (2026-12-23): the picture
## with a pearl border and, under it, the same facts as the catch card. Drawn
## in code; render() makes it an image.

const PICTURE := Vector2i(1500, 1000)      ## three by two, as the frame on the screen
const EDGE := 40.0
const FOOT := 170.0
const SIZE := Vector2(PICTURE.x + EDGE * 2.0, PICTURE.y + EDGE + FOOT)

var picture: Texture2D
var info := {}                             ## CatchCard.info_of


func _init() -> void:
	size = SIZE
	custom_minimum_size = SIZE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), UiTheme.PEARL)
	draw_texture_rect(picture, Rect2(EDGE, EDGE, PICTURE.x, PICTURE.y), false)
	var font := get_theme_default_font()
	var y := EDGE + PICTURE.y
	var half := PICTURE.x * 0.66
	var name_px := UiTheme.fit_size("%s · %s" % [info["name"], info["size"]], half, 56)
	draw_string(font, Vector2(EDGE, y + 74), "%s · %s" % [info["name"], info["size"]], HORIZONTAL_ALIGNMENT_LEFT, -1, name_px, UiTheme.INK)
	draw_string(font, Vector2(EDGE, y + 126), String(info["place"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fit_size(String(info["place"]), half, 34), UiTheme.INK_SOFT)
	var right := EDGE + half
	draw_string(font, Vector2(right, y + 74), "Mera", HORIZONTAL_ALIGNMENT_RIGHT, PICTURE.x - half, 56, UiTheme.INK)
	draw_string(font, Vector2(right, y + 126), String(info["when"]), HORIZONTAL_ALIGNMENT_RIGHT, PICTURE.x - half, 30, UiTheme.INK_SOFT)


## The print as an image; host: any node in the tree.
static func render(host: Node, shot: Image, card: Dictionary) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var print_of := PhotoPrint.new()
	print_of.picture = ImageTexture.create_from_image(shot)
	print_of.info = card
	vp.add_child(print_of)
	host.add_child(vp)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
