class_name StreetThing
extends Node2D
## One thing that stands in the street, in its place from the back of the
## picture to the front: its parent sorts by y, and this node's own y is the
## thing's foot. The pen under it draws in the area's own coordinates, as
## WorldPainter does. A thing is drawn once and kept; only what moves is
## drawn again, and only while it is in view (2026-12-24: the whole street
## was drawn anew every frame, which a phone paid for).

const STILL := -1.0

var kind := ""
var data: Variant
var every_s := STILL   ## how often it is drawn again: STILL, 0 every frame, else seconds
var reach_m := Vector2(3.0, 5.0)   ## how far it reaches from its foot, sideways and up
var foot := Vector2.ZERO           ## in metres
var pen := Node2D.new()
var _wait_s := 0.0
var _px := 1.0


func _init(what: String, about: Variant, foot_m: Vector2, px_per_m: float, painter: Callable, every := STILL) -> void:
	kind = what
	data = about
	every_s = every
	_px = px_per_m
	add_child(pen)
	pen.draw.connect(func() -> void: painter.call(pen, kind, data))
	stand(foot_m)


func stand(foot_m: Vector2) -> void:
	foot = foot_m
	position.y = foot_m.y * _px
	pen.position.y = -position.y


func in_view(view_m: Rect2) -> bool:
	return visible and foot.x > view_m.position.x - reach_m.x and foot.x < view_m.end.x + reach_m.x \
		and foot.y > view_m.position.y - 1.0 and foot.y < view_m.end.y + reach_m.y


## Draws it again when it is due and in view. True when it was.
func step(delta: float, view_m: Rect2) -> bool:
	if every_s < 0.0:
		return false
	_wait_s -= delta
	if _wait_s > 0.0 or not in_view(view_m):
		return false
	_wait_s = every_s
	pen.queue_redraw()
	return true
