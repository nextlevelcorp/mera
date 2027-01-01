class_name FollowView
extends Control
## A close look at the lure while a fish swims after it (WaitSim.follow,
## 2027-01-01): at 30 m the fish itself is two pixels high. The player reads
## what it wants: a chaser closes in with quick beats, a stalker hangs back and
## sways. Its kind stays dark; only the catch tells.

const SIZE := Vector2(400, 132)
const LURE_X := 74.0
const SPECKS := 14

var _f := {}
var _lure := ""
var _slot := "day"
var _reel := 0.0
var _run := 0.0          ## how far the water has gone past the lure (px)
var _chase_s := 1.0


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false


## follow: WaitSim.follow; reel: 0 to 1; chase_s: how long it follows.
func show_follow(follow: Dictionary, lure_id: String, slot: String, reel: float, chase_s: float, delta: float) -> void:
	visible = not follow.is_empty()
	if not visible:
		return
	_f = follow
	_lure = lure_id
	_slot = slot
	_reel = reel
	_chase_s = chase_s
	_run += delta * (18.0 + 420.0 * reel)
	queue_redraw()


## How far behind the lure the fish's mouth is, in px: a chaser comes up to
## it, a stalker keeps away.
static func gap_px(want: String, t: float, chase_s: float) -> float:
	if want == "faster":
		return lerpf(170.0, 26.0, clampf(t / chase_s, 0.0, 1.0)) + 10.0 * sin(t * 9.0)
	return 96.0 + 9.0 * sin(t * 2.2)


func _draw() -> void:
	if _f.is_empty():
		return
	var light: Array = WaterColumn.LIGHT[_slot]
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)], [light[2], light[2], light[3], light[3]])
	# What drifts in the water streams past: the faster the reel, the longer.
	for i in SPECKS:
		var x := fposmod(float(i) * 73.0 + _run, size.x + 60.0) - 30.0
		var y := 12.0 + fposmod(float(i) * 41.0, size.y - 24.0)
		draw_line(Vector2(x, y), Vector2(x + 3.0 + 34.0 * _reel, y), Color(UiTheme.PEARL, 0.45), 2.0, true)
	var t := float(_f["elapsed_s"])
	var want := String(_f["want"])
	var chases := want == "faster"
	var mid := size.y * 0.52
	var lure_y := mid + (5.0 * sin(t * 14.0) * _reel)
	draw_line(Vector2(-4.0, lure_y - 26.0), Vector2(LURE_X - 44.0, lure_y), Color(UiTheme.PEARL, 0.8), 2.0, true)
	TackleArt.draw_item(self, _lure, Rect2(LURE_X - 52.0, lure_y - 34.0, 104.0, 68.0))
	var nose := LURE_X + 48.0 + gap_px(want, t, _chase_s)
	var length := 168.0
	var spine := PackedVector2Array()
	for i in 9:
		var s := float(i) / 8.0
		var beat := sin(t * (16.0 if chases else 5.0) - s * 4.5) * (3.0 + 10.0 * s) * (1.0 if chases else 0.6)
		spine.append(Vector2(nose + s * length, mid + 6.0 * sin(t * (4.0 if chases else 1.4)) + beat))
	FishPicture.draw_bent(self, FishPicture.held_by(self, _f["species_id"]), spine, length, false, Color(0.05, 0.13, 0.2, 0.82))
	draw_style_box(_frame(), Rect2(Vector2.ZERO, size))


static func _frame() -> StyleBoxFlat:
	var b := UiTheme.chip_box()
	b.draw_center = false
	b.set_border_width_all(4)
	b.border_color = UiTheme.PEARL
	return b
