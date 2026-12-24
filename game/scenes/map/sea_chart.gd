class_name SeaChart
extends Control
## The map's chart (2026-12-23): one picture from Portugal to the Black Sea
## that the view flies over. The sea bed and the relief are Natural Earth's
## (tools/map/build_chart.py), the coast its 1:10m land; the waterlines, the
## clouds, the ships and the gulls are the game's own. Everything is placed in
## chart units (MapModel.chart_xy, degrees); a view is a middle and a scale in
## pixels per degree. It holds no choice: MapScreen does.

signal moved_by_hand

const DIR := "res://assets/map/"
const MOST := 460.0            ## px per degree: nearer, the relief blurs
const TEXELS := 52.0           ## tools/map/build_chart.py, PPD
const COAST_PX := 1.7
const SHIP_PX := 15.0
## Sea lanes of the little ships, [lat, lon] (design fill; a test keeps them
## off the land).
const LANES := [
	[[37.0, -0.2], [37.9, 1.6], [38.7, 3.9], [40.6, 5.6], [43.3, 7.5]],
	[[36.2, 17.5], [39.2, 18.9], [40.6, 18.9], [42.4, 16.9], [44.3, 13.4]],
	[[36.1, -9.3], [38.4, -10.3], [41.0, -10.0], [43.9, -9.9]],
	[[33.4, 30.2], [34.0, 25.5], [35.6, 20.4], [36.2, 16.0]],
	[[41.7, 29.4], [42.6, 31.5], [43.3, 34.4], [42.9, 37.4]],
	[[39.95, 11.0], [41.1, 11.9], [40.0, 13.2], [38.9, 14.0]],
	[[40.85, 28.5], [40.75, 28.0], [40.78, 27.4]],
	[[39.6, 24.75], [39.1, 24.75], [38.6, 24.95], [38.15, 25.3]],
	[[12.6, -62.9], [14.4, -62.2], [16.2, -62.9], [17.2, -63.9]],
]

var middle := Vector2(27, 12)
var scale_px := 28.0           ## pixels per degree
var _from := []                ## the flight: [middle, scale] it left from
var _to := []
var _flight := 1.0
var _flight_s := 1.0
var _sea := ColorRect.new()
var _world := Node2D.new()
var _land := MeshInstance2D.new()
var _coast := MeshInstance2D.new()
var _life := Control.new()     ## ships and gulls
var _sky := ColorRect.new()
var _t := 0.0
var _fingers := {}             ## index -> position, for two-finger zoom


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_sea.material = _shade(preload("res://scenes/map/chart_sea.gdshader"), {
		"bed": load(DIR + "chart_sea.webp"), "distance_tex": load(DIR + "chart_distance.png"), "noise_tex": SeaMaps.cloud()})
	_sky.material = _shade(preload("res://scenes/map/chart_sky.gdshader"), {"cloud_tex": SeaMaps.cloud()})
	for c: Control in [_sea, _life, _sky]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sea)
	add_child(_world)
	_land.mesh = load(DIR + "chart_land.res")
	_land.material = _shade(preload("res://scenes/map/chart_land.gdshader"), {"grain_tex": SeaMaps.cloud(), "relief": load(DIR + "chart_land.webp"), "chart_size": MapModel.chart_size()})
	_world.add_child(_land)
	_coast.mesh = load(DIR + "chart_coast.res")
	_coast.material = _shade(preload("res://scenes/map/chart_coast.gdshader"), {})
	_world.add_child(_coast)
	_life.draw.connect(_draw_life)
	add_child(_life)
	add_child(_sky)


static func _shade(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m


func to_screen(at: Vector2) -> Vector2:
	return size * 0.5 + (at - middle) * scale_px


func to_chart(px: Vector2) -> Vector2:
	return middle + (px - size * 0.5) / scale_px


## The nearest view to the wished one that shows nothing past the chart.
func clamped(at: Vector2, scale_wish: float) -> Array:
	var whole := MapModel.chart_size()
	var s := clampf(scale_wish, maxf(size.x / whole.x, size.y / whole.y), MOST)
	var half := size * 0.5 / s
	return [at.clamp(half, whole - half), s]


## The view in which a box of the chart fills a rectangle of the screen.
func fitting(box: Rect2, into: Rect2) -> Array:
	var s := minf(minf(into.size.x / maxf(box.size.x, 0.001), into.size.y / maxf(box.size.y, 0.001)), MOST)
	return clamped(box.get_center() + (size * 0.5 - into.get_center()) / s, s)


func go(view: Array, seconds: float) -> void:
	_from = [middle, scale_px]
	_to = view
	_flight = 0.0
	_flight_s = seconds
	if seconds <= 0.0:
		_flight = 1.0
		middle = view[0]
		scale_px = view[1]


func is_flying() -> bool:
	return _flight < 1.0


func _process(delta: float) -> void:
	_t += delta
	if _flight < 1.0:
		_flight = minf(_flight + delta / _flight_s, 1.0)
		var k := smoothstep(0.0, 1.0, _flight)
		var a: float = _from[1]
		var b: float = _to[1]
		scale_px = a * pow(b / a, k)
		# The middle goes so that the point both views share stands still.
		var share := k if absf(b / a - 1.0) < 0.01 else (1.0 / a - 1.0 / scale_px) / (1.0 / a - 1.0 / b)
		middle = (_from[0] as Vector2).lerp(_to[0], share)
	var whole := MapModel.chart_size()
	var sea: ShaderMaterial = _sea.material
	sea.set_shader_parameter("origin", to_chart(Vector2.ZERO) / whole)
	sea.set_shader_parameter("span", size / scale_px / whole)
	sea.set_shader_parameter("size_px", size)
	sea.set_shader_parameter("texel_px", scale_px / TEXELS)
	_world.position = size * 0.5 - middle * scale_px
	_world.scale = Vector2.ONE * scale_px
	(_land.material as ShaderMaterial).set_shader_parameter("near", smoothstep(50.0, 170.0, scale_px))
	(_coast.material as ShaderMaterial).set_shader_parameter("half_width", COAST_PX / scale_px)
	var sky: ShaderMaterial = _sky.material
	sky.set_shader_parameter("size_px", size)
	sky.set_shader_parameter("shift", middle * 40.0)
	sky.set_shader_parameter("cover", 1.0 - 0.75 * smoothstep(40.0, 160.0, scale_px))
	_life.queue_redraw()


## Drag to move, the wheel or two fingers to come nearer.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			_fingers[t.index] = t.position
		else:
			_fingers.erase(t.index)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if _fingers.size() == 2 and _fingers.has(d.index):
			var other := Vector2.ZERO
			for i: int in _fingers:
				if i != d.index:
					other = _fingers[i]
			_zoom_at((d.position + other) * 0.5, d.position.distance_to(other) / maxf((_fingers[d.index] as Vector2).distance_to(other), 1.0))
		_fingers[d.index] = d.position
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and _fingers.size() < 2:
		_look(middle - (event as InputEventMouseMotion).relative / scale_px, scale_px)
	elif event is InputEventMouseButton and event.pressed:
		var b: InputEventMouseButton = event
		if b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(b.position, 1.15)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(b.position, 1.0 / 1.15)


func _zoom_at(px: Vector2, by: float) -> void:
	var held := to_chart(px)
	var s: float = clamped(middle, scale_px * by)[1]
	_look(held - (px - size * 0.5) / s, s)


func _look(at: Vector2, s: float) -> void:
	_flight = 1.0
	var view := clamped(at, s)
	middle = view[0]
	scale_px = view[1]
	moved_by_hand.emit()


## Where a ship is on its lane now, there and back: [position, heading].
static func ship_at(lane: Array, t: float) -> Array:
	var pts: Array[Vector2] = []
	var long := 0.0
	for p: Array in lane:
		pts.append(MapModel.chart_xy(p[0], p[1]))
		if pts.size() > 1:
			long += pts[-1].distance_to(pts[-2])
	var along := pingpong(t, long)
	var back := fposmod(t, 2.0 * long) > long
	for i in pts.size() - 1:
		var leg := pts[i].distance_to(pts[i + 1])
		if along <= leg or i == pts.size() - 2:
			var way := (pts[i + 1] - pts[i]) / leg
			return [pts[i] + way * minf(along, leg), -way if back else way]
		along -= leg
	return [pts[0], Vector2.RIGHT]


func _draw_life() -> void:
	var view := Rect2(Vector2.ZERO, size).grow(40.0)
	_draw_inset()
	for i in LANES.size():
		# Slower on the screen the nearer the view is, as things are from above.
		var ship := ship_at(LANES[i], _t * 0.05 / sqrt(scale_px / 28.0) + i * 3.7)
		var at := to_screen(ship[0])
		if not view.has_point(at):
			continue
		var way: Vector2 = ship[1]
		var big := 1.0 + 0.5 * smoothstep(40.0, 200.0, scale_px)
		for w in 6:   # the wake
			_life.draw_circle(at - way * (10.0 + 7.0 * w) * big + Vector2(0, 3), (2.6 - 0.35 * w) * big, Color(1, 1, 1, 0.5 - 0.075 * w))
		if i % 3 == 2:
			_sail_boat(at, way.x, big, sin(_t * 1.3 + i) * 0.09)
		else:
			_ferry(at, way.x, big, sin(_t * 1.1 + i) * 0.03)
	for i in 4:
		# Gulls in pairs, on wide circles over the sea.
		var c := size * Vector2(0.18 + 0.23 * i, 0.30 + 0.17 * (i % 3))
		var a := _t * (0.16 + 0.03 * i) + i * 2.0
		for j in 2:
			var p := c + Vector2(cos(a - j * 0.22) * 90.0, sin(a - j * 0.22) * 34.0)
			var flap := 4.5 * sin(_t * 6.0 + i + j * 1.7)
			var bird := PackedVector2Array([Vector2(-10, -flap), Vector2(-4, -2.5), Vector2.ZERO, Vector2(4, -2.5), Vector2(10, -flap)])
			_life.draw_set_transform(p + Vector2(14, 30), 0.0, Vector2(0.8, 0.8))
			_life.draw_polyline(bird, Color(UiTheme.INK, 0.16), 3.0, true)
			_life.draw_set_transform(p)
			_life.draw_polyline(bird, UiTheme.INK_SOFT, 3.6, true)
			_life.draw_polyline(bird, Color.WHITE, 2.2, true)
	_life.draw_set_transform(Vector2.ZERO)


## The frame round the islands moved in from far away (MapModel.INSET), as an
## atlas sets one: a pearl band ruled in ink, a shadow under it.
func _draw_inset() -> void:
	var frame := MapModel.inset_rect()
	var r := Rect2(to_screen(frame.position), frame.size * scale_px)
	_life.draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color(UiTheme.INK, 0.22), false, 9.0)
	_life.draw_rect(r, UiTheme.PEARL, false, 7.0)
	_life.draw_rect(r.grow(3.5), Color(UiTheme.INK, 0.55), false, 1.5)
	_life.draw_rect(r.grow(-3.5), Color(UiTheme.INK, 0.35), false, 1.0)


func _ferry(at: Vector2, way_x: float, big: float, roll: float) -> void:
	var f := -1.0 if way_x < 0.0 else 1.0
	_life.draw_set_transform(at, roll, Vector2(f, 1.0) * big * SHIP_PX / 15.0)
	_life.draw_colored_polygon(PackedVector2Array([Vector2(-14, -2), Vector2(15, -3), Vector2(10, 4), Vector2(-11, 4)]), UiTheme.INK)
	_life.draw_rect(Rect2(-11, -7, 19, 5), UiTheme.PEARL)
	_life.draw_rect(Rect2(-7, -11, 11, 4), UiTheme.PEARL)
	_life.draw_rect(Rect2(-3, -16, 4, 5), UiTheme.APRICOT_EDGE)
	for i in 5:
		_life.draw_rect(Rect2(-9.5 + i * 3.4, -5.5, 1.8, 1.8), UiTheme.INK_SOFT)
	_life.draw_set_transform(Vector2.ZERO)


func _sail_boat(at: Vector2, way_x: float, big: float, roll: float) -> void:
	var f := -1.0 if way_x < 0.0 else 1.0
	_life.draw_set_transform(at, roll, Vector2(f, 1.0) * big * SHIP_PX / 15.0)
	_life.draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(11, -1), Vector2(6, 4), Vector2(-8, 4)]), Color("9c5a3c"))
	_life.draw_colored_polygon(PackedVector2Array([Vector2(0, -19), Vector2(0, -2), Vector2(-9, -2)]), UiTheme.PEARL)
	_life.draw_colored_polygon(PackedVector2Array([Vector2(1.5, -17), Vector2(1.5, -2), Vector2(10, -2)]), Color("f3e2c4"))
	_life.draw_set_transform(Vector2.ZERO)
