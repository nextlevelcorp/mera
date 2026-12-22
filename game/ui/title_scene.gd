class_name TitleScene
extends Control
## The title's backdrop (owner, 2026-12-12: "cuter, minimal, fun but
## professional"): the Golden Horn at first light, drawn, not painted, in
## the interface's pastels (docs/design/sedef.md). A pale sky over a skyline
## of domes, minarets and the Galata Tower, the sun low on the water with its
## glitter, a float bobbing in its rings, and now and then a small fish
## jumping. Motion follows simple oscillation and
## projectile paths (pillar 3). An illustration of the place, not a survey.
## The skyline is the home shore's (Homes): Istanbul's, or Sesimbra's castle,
## white town and fishing boats.

const SKY_TOP := Color("b9c4ec")
const SKY_MID := Color("f1c5d3")
const SKY_LOW := Color("fde6bf")
const SEA_TOP := Color("b9dcdc")
const SEA_LOW := Color("6fa3b8")
const SKYLINE := Color("877ba5")
const SUN := Color("fff1c4")
const FLOAT_RED := Color("ee7f72")
const FISH := Color("dbe9ee")

## "istanbul" or "sesimbra" (Homes' look).
var look := "istanbul":
	set(value):
		look = value
		queue_redraw()
var _t := 0.0
var _jump_at := 2.5
var _jump_x := 0.62


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _t > _jump_at + JUMP_S:
		_jump_at = _t + 4.0 + fmod(_t * 7.31, 3.0)   # every four to seven seconds
		# Beside the keys, which cover the middle of the water: left or right.
		var side := fmod(_t * 0.618, 1.0)
		_jump_x = 0.07 + side * 0.12 if side < 0.5 else 0.81 + (side - 0.5) * 0.24
	queue_redraw()


const JUMP_S := 0.9


func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.6
	_gradient(Rect2(0, 0, w, horizon * 0.55), SKY_TOP, SKY_MID)
	_gradient(Rect2(0, horizon * 0.55, w, horizon * 0.45), SKY_MID, SKY_LOW)
	var sun := Vector2(w * 0.74, horizon - h * 0.035)
	draw_circle(sun, h * 0.11, Color(SUN, 0.18))
	draw_circle(sun, h * 0.075, Color(SUN, 0.35))
	draw_circle(sun, h * 0.05, SUN)
	_gulls(w, h)
	if look == "sesimbra":
		_skyline_sesimbra(w, horizon)
	else:
		_skyline(w, horizon)
	_gradient(Rect2(0, horizon, w, h - horizon), SEA_TOP, SEA_LOW)
	_glitter(sun.x, horizon, w, h)
	if look == "sesimbra":
		_boats(w, horizon)
	_float(Vector2(w * 0.12, horizon + (h - horizon) * 0.45), h)
	_jump(w, horizon, h)


func _gradient(r: Rect2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
	draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


## Domes, minarets and the Galata Tower against the sky, low and soft.
func _skyline(w: float, base: float) -> void:
	var u := w / 1280.0
	var far := Color(SKYLINE, 0.55)
	# The far hills of the old city.
	var hill := PackedVector2Array([Vector2(0, base)])
	for i in 33:
		var x := w * float(i) / 32.0
		hill.append(Vector2(x, base - u * (18.0 + 10.0 * sin(float(i) * 0.9) + 6.0 * sin(float(i) * 2.3))))
	hill.append(Vector2(w, base))
	draw_colored_polygon(hill, far)
	# A mosque: a great dome on its drum, half domes and four minarets.
	var m := Vector2(w * 0.3, base)
	_dome(m + Vector2(0, -u * 46), u * 38, SKYLINE)
	draw_rect(Rect2(m.x - u * 40, m.y - u * 46, u * 80, u * 46), SKYLINE)
	_dome(m + Vector2(-u * 52, -u * 26), u * 20, SKYLINE)
	_dome(m + Vector2(u * 52, -u * 26), u * 20, SKYLINE)
	draw_rect(Rect2(m.x - u * 74, m.y - u * 26, u * 148, u * 26), SKYLINE)
	for dx: float in [-92.0, -62.0, 62.0, 92.0]:
		_minaret(Vector2(m.x + u * dx, base), u * (96.0 if absf(dx) > 80.0 else 82.0), u)
	# The Galata Tower on its hill across the water: a round shaft and a cone.
	var g := Vector2(w * 0.58, base - u * 22)
	var hill2 := PackedVector2Array([Vector2(w * 0.5, base), Vector2(w * 0.56, base - u * 24), Vector2(w * 0.62, base - u * 22), Vector2(w * 0.68, base)])
	draw_colored_polygon(hill2, SKYLINE)
	draw_rect(Rect2(g.x - u * 10, g.y - u * 66, u * 20, u * 66), SKYLINE)
	draw_rect(Rect2(g.x - u * 13, g.y - u * 72, u * 26, u * 7), SKYLINE)
	draw_colored_polygon(PackedVector2Array([Vector2(g.x - u * 12, g.y - u * 72), Vector2(g.x, g.y - u * 100), Vector2(g.x + u * 12, g.y - u * 72)]), SKYLINE)
	# Roofs along the shore.
	for i in 26:
		var x := w * (0.02 + float(i) * 0.038)
		var rh := u * (8.0 + fmod(float(i) * 5.7, 9.0))
		draw_rect(Rect2(x, base - rh, u * 34, rh), Color(SKYLINE, 0.85))


const TOWN := Color("fff3e6")   # whitewash in the first light
const ROOF := Color("d99583")


## Sesimbra: the castle's walls and towers on the hill, the town's white
## houses stepping down to the bay, the fort on the front and fishing boats
## at their moorings.
func _skyline_sesimbra(w: float, base: float) -> void:
	var u := w / 1280.0
	# The hills behind the bay, higher than the Golden Horn's.
	var hill := PackedVector2Array([Vector2(0, base)])
	for i in 33:
		var t := float(i) / 32.0
		hill.append(Vector2(w * t, base - u * (30.0 + 74.0 * exp(-pow((t - 0.2) / 0.18, 2.0)) + 8.0 * sin(t * 11.0))))
	hill.append(Vector2(w, base))
	draw_colored_polygon(hill, Color(SKYLINE, 0.55))
	# The castle hill, and the castle on it: a wall with merlons between
	# square towers.
	var c := Vector2(w * 0.2, base - u * 104.0)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.02, base), Vector2(c.x - u * 96, c.y + u * 8), Vector2(c.x + u * 96, c.y + u * 8), Vector2(w * 0.44, base)]), SKYLINE)
	draw_rect(Rect2(c.x - u * 80, c.y - u * 22, u * 160, u * 30), SKYLINE)
	for i in 16:
		draw_rect(Rect2(c.x - u * 80 + float(i) * u * 10.0, c.y - u * 28, u * 5, u * 6), SKYLINE)
	for dx: float in [-80.0, -24.0, 36.0, 76.0]:
		var top := c.y - u * (40.0 if dx != -24.0 else 52.0)
		draw_rect(Rect2(c.x + u * dx - u * 9, top, u * 18, c.y - top + u * 8), SKYLINE)
		for m in 3:
			draw_rect(Rect2(c.x + u * dx - u * 9 + float(m) * u * 7.0, top - u * 5, u * 4, u * 5), SKYLINE)
	# White houses over the hillside below the castle, the far ones first,
	# and a row along the front.
	var houses: Array[Vector3] = []
	for i in 110:
		var x := w * (0.03 + _hash(float(i)) * 0.42)
		var t := clampf(absf(x - c.x) / (w * 0.24), 0.0, 1.0)
		var slope := lerpf(c.y + u * 16.0, base, t * t * (3.0 - 2.0 * t))
		houses.append(Vector3(x, lerpf(slope + u * 6.0, base, sqrt(_hash(float(i) + 0.5))), float(i)))
	for i in 18:
		houses.append(Vector3(w * (0.44 + float(i) * 0.012), base, 200.0 + float(i)))
	houses.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	for hp: Vector3 in houses:
		var hw := u * (8.0 + _hash(hp.z + 0.25) * 8.0)
		var hh := u * (6.0 + _hash(hp.z + 0.75) * 7.0)
		draw_rect(Rect2(hp.x - hw * 0.5, hp.y - hh, hw, hh + u), Color(TOWN, 0.95))
		draw_rect(Rect2(hp.x - hw * 0.5 - u, hp.y - hh - u * 2.0, hw + u * 2.0, u * 2.5), ROOF)
	# The fort on the front: low walls and a bastion at the water.
	var f := Vector2(w * 0.5, base)
	draw_rect(Rect2(f.x - u * 46, f.y - u * 16, u * 92, u * 16), Color(TOWN, 0.85))
	draw_colored_polygon(PackedVector2Array([Vector2(f.x + u * 46, f.y), Vector2(f.x + u * 46, f.y - u * 16), Vector2(f.x + u * 64, f.y - u * 8), Vector2(f.x + u * 64, f.y)]), Color(TOWN, 0.85))
	for i in 9:
		draw_rect(Rect2(f.x - u * 46 + float(i) * u * 11.0, f.y - u * 20, u * 6, u * 4), Color(TOWN, 0.85))


## Sesimbra's fishing boats at their moorings, on the water: a hull, a
## wheelhouse and a mast each, bobbing.
func _boats(w: float, base: float) -> void:
	var u := w / 1280.0
	for i in 5:
		var b := Vector2(w * (0.6 + float(i) * 0.075), base + u * (10.0 + fmod(float(i) * 7.0, 9.0)))
		var bob := sin(_t * 1.3 + float(i)) * u * 1.5
		var hull := PackedVector2Array([b + Vector2(-u * 22, bob), b + Vector2(u * 22, bob), b + Vector2(u * 15, u * 8 + bob), b + Vector2(-u * 16, u * 8 + bob)])
		draw_colored_polygon(hull, SKYLINE)
		draw_rect(Rect2(b.x - u * 6, b.y - u * 8 + bob, u * 12, u * 8), SKYLINE)
		draw_line(b + Vector2(u * 2, -u * 8 + bob), b + Vector2(u * 2, -u * 34 + bob), SKYLINE, maxf(u * 2.0, 1.0))


## A steady pseudo-random number in [0, 1) for a drawing's details.
static func _hash(v: float) -> float:
	var x := sin(v * 12.9898) * 43758.5453
	return x - floorf(x)


func _dome(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)
	draw_line(c + Vector2(0, -r), c + Vector2(0, -r - r * 0.35), col, maxf(r * 0.08, 1.5))


func _minaret(foot: Vector2, height: float, u: float) -> void:
	draw_rect(Rect2(foot.x - u * 3, foot.y - height, u * 6, height), SKYLINE)
	draw_rect(Rect2(foot.x - u * 5, foot.y - height * 0.72, u * 10, u * 3), SKYLINE)
	draw_colored_polygon(PackedVector2Array([Vector2(foot.x - u * 3.5, foot.y - height), Vector2(foot.x, foot.y - height - u * 18), Vector2(foot.x + u * 3.5, foot.y - height)]), SKYLINE)


## The sun's path on the water: short strokes that shimmer.
func _glitter(x: float, horizon: float, w: float, h: float) -> void:
	for i in 26:
		var k := float(i) / 25.0
		var y := horizon + 4.0 + (h - horizon) * k * k * 0.9
		var spread := 12.0 + 140.0 * k
		var r := fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0) * 2.0 - 1.0
		var dx := spread * r + 6.0 * sin(_t * 0.7 + float(i))
		var len := (10.0 + 40.0 * k) * (0.6 + 0.4 * sin(_t * 2.1 + float(i)))
		draw_line(Vector2(x + dx - len * 0.5, y), Vector2(x + dx + len * 0.5, y), Color(SUN, 0.4 * (1.0 - k * 0.6)), 1.5 + 1.5 * k, true)
	# Soft swells across the bay.
	for j in 6:
		var y := horizon + (h - horizon) * (0.18 + 0.15 * float(j))
		var pts := PackedVector2Array()
		for i in 41:
			var px := w * float(i) / 40.0
			pts.append(Vector2(px, y + 3.0 * sin(px * 0.012 + _t * 0.8 + float(j))))
		draw_polyline(pts, Color(1, 1, 1, 0.05 + 0.015 * float(j)), 2.0, true)


## A red and white float riding the swell, with rings spreading from it.
func _float(at: Vector2, h: float) -> void:
	var s := h / 720.0
	var bob := 4.0 * s * sin(_t * 1.6)
	for i in 3:
		var age := fmod(_t * 0.5 + float(i) / 3.0, 1.0)
		var r := (14.0 + 70.0 * age) * s
		draw_arc(at + Vector2(0, 6.0 * s), r, 0, TAU, 40, Color(1, 1, 1, 0.35 * (1.0 - age)), 2.0, true)
	var p := at + Vector2(0, bob)
	draw_line(p + Vector2(0, -44 * s), p + Vector2(0, -20 * s), Color("fff4e0"), 3.0 * s, true)
	# The float's top above the water: a red cap over a cream band, and the
	# dark line where it meets the sea.
	var top := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		top.append(p + Vector2(cos(a), sin(a)) * 12.0 * s)
	draw_colored_polygon(top, FLOAT_RED)
	draw_rect(Rect2(p.x - 12 * s, p.y - 1 * s, 24 * s, 6 * s), Color("fff4e0"))
	draw_colored_polygon(_ellipse(p + Vector2(0, 6 * s), 17.0 * s, 4.0 * s), Color(SEA_LOW, 0.45))


## Now and then a small fish leaps out of the water and back.
func _jump(w: float, horizon: float, h: float) -> void:
	var k := (_t - _jump_at) / JUMP_S
	if k < 0.0 or k > 1.0:
		return
	var s := h / 720.0
	var base := Vector2(w * _jump_x, horizon + (h - horizon) * 0.35)
	var p := base + Vector2(90.0 * s * (k - 0.5), -110.0 * s * 4.0 * k * (1.0 - k))
	var angle := atan2(-110.0 * 4.0 * (1.0 - 2.0 * k), 90.0)
	draw_set_transform(p, angle, Vector2.ONE)
	draw_colored_polygon(_ellipse(Vector2.ZERO, 18.0 * s, 8.0 * s), FISH)
	draw_colored_polygon(PackedVector2Array([Vector2(-15 * s, 0), Vector2(-28 * s, -9 * s), Vector2(-28 * s, 9 * s)]), FISH)
	draw_circle(Vector2(9 * s, -2 * s), 2.2 * s, SEA_LOW)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for e: float in [0.0, 1.0]:
		var age := absf(k - e)
		if age < 0.35:
			draw_arc(base + Vector2(90.0 * s * (e - 0.5), 0), (8.0 + 60.0 * age) * s, PI, TAU, 20, Color(1, 1, 1, 0.6 * (1.0 - age / 0.35)), 2.0, true)


func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _gulls(w: float, h: float) -> void:
	for i in 2:
		# Over the sun's side of the sky, clear of the name.
		var x := w * 0.66 + fposmod(w * 0.1 * float(i) + _t * (14.0 + 5.0 * float(i)), w * 0.38)
		var y := h * (0.1 + 0.08 * float(i)) + 6.0 * sin(_t * 0.9 + float(i))
		var flap := 5.0 * sin(_t * 5.0 + float(i) * 2.0)
		var c := Color(SKY_TOP.darkened(0.3), 0.7)
		draw_polyline(PackedVector2Array([Vector2(x - 12, y - flap), Vector2(x, y), Vector2(x + 12, y - flap)]), c, 2.5, true)
