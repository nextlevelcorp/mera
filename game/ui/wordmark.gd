class_name Wordmark
extends ColorRect
## The game's name as its own mark (2026-12-25): four letters of one even
## stroke, the m two waves, and a float for a full stop, riding. Drawn from
## the strokes below, so it needs no font. draw_in() writes it once.

const X := 84.0                 ## the letters' height at full size
const MARGIN := Vector2(0.30, 0.42)
const WIDE := 5.36              ## the letters and the float
const WRITE_S := 1.5
const FLOAT_AT := Vector2(5.15, 0.80)

## In x-heights, y down from the letters' top: a straight stroke is from, to;
## a round one its middle, its radius and the angles it runs between.
const STROKES := [
	[Vector2(0.0, 1.0), Vector2(0.0, 0.0)],
	[Vector2(0.32, 0.32), 0.32, -PI, 0.0],
	[Vector2(0.64, 0.32), Vector2(0.64, 1.0)],
	[Vector2(0.96, 0.32), 0.32, -PI, 0.0],
	[Vector2(1.28, 0.32), Vector2(1.28, 1.0)],
	[Vector2(1.60, 0.50), Vector2(2.60, 0.50)],
	[Vector2(2.10, 0.50), 0.50, 0.0, -1.74 * PI],
	[Vector2(2.96, 1.0), Vector2(2.96, 0.0)],
	[Vector2(3.32, 0.36), 0.36, -PI, -0.33 * PI],
	[Vector2(4.16, 0.50), 0.50, 0.0, -2.0 * PI],
	[Vector2(4.66, 0.0), Vector2(4.66, 1.0)],
]

var written := 1.0:             ## how much of it is there, 0..1
	set(value):
		written = value
		_send()
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/wordmark.gdshader")
	material = mat
	set_height(X)
	_send()
	var stop := Control.new()
	stop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stop.set_anchors_preset(Control.PRESET_FULL_RECT)
	stop.draw.connect(_draw_float.bind(stop))
	add_child(stop)


## The letters this tall; the control is as large as the mark with its margin.
func set_height(px: float) -> void:
	custom_minimum_size = (Vector2(WIDE, 1.0) + MARGIN * 2.0) * px
	size = custom_minimum_size


func set_ink(ink: Color, shade: Color) -> void:
	(material as ShaderMaterial).set_shader_parameter("ink", ink)
	(material as ShaderMaterial).set_shader_parameter("shade", shade)


## Writes the name from its first stroke to its last.
func draw_in() -> void:
	written = 0.0
	create_tween().tween_property(self, "written", 1.0, WRITE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func length_of(s: Array) -> float:
	return (s[0] as Vector2).distance_to(s[1]) if s.size() == 2 else float(s[1]) * absf(float(s[3]) - float(s[2]))


func _send() -> void:
	var total := 0.0
	for s: Array in STROKES:
		total += length_of(s)
	var left := total * written
	var lines: Array[Vector4] = []
	var arcs: Array[Vector2] = []
	for s: Array in STROKES:
		if left <= 0.0:
			break
		var share := clampf(left / length_of(s), 0.0, 1.0)
		left -= length_of(s)
		var a: Vector2 = s[0]
		if s.size() == 2:
			var b := a.lerp(s[1], share)
			lines.append(Vector4(a.x, a.y, b.x, b.y))
			arcs.append(Vector2.ZERO)
		else:
			lines.append(Vector4(a.x, a.y, s[1], 0.0))
			arcs.append(Vector2(s[2], lerpf(s[2], s[3], maxf(share, 0.001))))
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("strokes", lines.size())
	lines.resize(STROKES.size())
	arcs.resize(STROKES.size())
	mat.set_shader_parameter("line_", lines)
	mat.set_shader_parameter("arc", arcs)
	mat.set_shader_parameter("area", Vector2(WIDE, 1.0) + MARGIN * 2.0)
	mat.set_shader_parameter("corner", MARGIN)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		(get_child(0) as Control).queue_redraw()


## The full stop: it comes up out of the water when the name is written.
func _draw_float(on: Control) -> void:
	var up := clampf((written - 0.86) / 0.14, 0.0, 1.0)
	if up <= 0.0:
		return
	var px := size.y / (1.0 + MARGIN.y * 2.0)
	var at := (FLOAT_AT + MARGIN + Vector2(0.0, 0.035 * sin(_t * 1.5) + 0.5 * (1.0 - up) * (1.0 - up))) * px
	var r := 0.20 * px * up
	on.draw_set_transform(at, 0.10 * sin(_t * 0.9), Vector2.ONE)
	on.draw_line(Vector2(0.0, -r), Vector2(0.0, -r * 2.6), Color("fbf4e4"), r * 0.20, true)
	on.draw_circle(Vector2(0.0, -r * 2.6), r * 0.20, Color("e4574a"), true, -1.0, true)
	on.draw_circle(Vector2.ZERO, r, Color("fbf4e4"), true, -1.0, true)
	var cap := PackedVector2Array()
	for k in 25:
		var a := PI + PI * k / 24.0
		cap.append(Vector2(cos(a), sin(a)) * r)
	on.draw_colored_polygon(cap, Color("e4574a"))
	on.draw_arc(Vector2.ZERO, r * 0.98, PI, TAU, 24, Color("e4574a"), r * 0.10, true)
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
