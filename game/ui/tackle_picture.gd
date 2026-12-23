class_name TacklePicture
extends Control
## A lure or bait of the bag as a picture in its box (TackleArt.draw_item);
## faint under a padlock while its level is not reached.

var item := ""
var locked := false


func _init(item_id: String, is_locked: bool = false) -> void:
	item = item_id
	locked = is_locked
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	TackleArt.draw_item(self, item, Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35) if locked else Color.WHITE)
	if locked:
		var c := size * 0.5
		draw_arc(c + Vector2(0, -8), 11.0, PI, TAU, 16, UiTheme.INK_SOFT, 4.0, true)
		var body := StyleBoxFlat.new()
		body.bg_color = UiTheme.INK_SOFT
		body.set_corner_radius_all(6)
		draw_style_box(body, Rect2(c + Vector2(-17, -8), Vector2(34, 27)))
		draw_circle(c + Vector2(0, 4), 3.5, UiTheme.PEARL)
