class_name TitleScene
extends Control
## The title's picture (2026-12-23, over the drawn skyline of 2026-12-12):
## anglers at the home shore's edge with the far shore behind them, in the
## hour and weather it is there now. The people, the place and the far shore
## are baked once into light layers (tools/title), and title.gdshader lights
## them for any sky. What moves is drawn here: the gulls, the lines and their
## floats, and the fish the second angler has on, which jumps now and then.
## An illustration of the places, not a survey (design fill).

## The catch card's sky, in the interface's pastels (docs/design/sedef.md).
const SKY_TOP := Color("b9c4ec")
const SKY_LOW := Color("fde6bf")

const SHADER := preload("res://ui/title.gdshader")
const DIR := "res://assets/title/"
const WIDE := 2.25                  ## the picture's width over its height (title.gdshader)
const HORIZON := 0.53
const FOCUS := 0.38                 ## the first angler on the picture; kept in the screen's left third
const JUMP_S := 0.9

## Each home's picture: the rods' tips with where their lines meet the water
## (Vector4 on the picture, as printed by the bake; the second is the one
## with the fish) and the lamps' globes.
const PLACES := {
	"istanbul": {
		"lines": [Vector4(0.0882, 0.3536, -0.05, 0.80), Vector4(0.2891, 0.4205, 0.225, 0.80), Vector4(0.3752, 0.4232, 0.262, 0.685), Vector4(0.4578, 0.4552, 0.149, 0.690), Vector4(0.5204, 0.467, 0.300, 0.625), Vector4(0.5743, 0.4883, 0.217, 0.612)],
		"lamps": [Vector3(0.6967, 0.3425, 0.16), Vector3(0.718, 0.425, 0.08), Vector3(0.727, 0.46, 0.05)],
	},
	"sesimbra": {
		"lines": [Vector4(0.0885, 0.3535, -0.05, 0.80), Vector4(0.3502, 0.435, 0.235, 0.80), Vector4(0.4587, 0.4472, 0.180, 0.685), Vector4(0.5455, 0.4778, 0.291, 0.655), Vector4(0.5871, 0.4856, 0.312, 0.618), Vector4(0.6316, 0.5021, 0.215, 0.605)],
		"lamps": [],
	},
}
const FISH_ON := 1

## The light of each slot (design fill, tuned by eye on screenshots): the sky
## from the top down, the clouds, the sea, the sun or moon and the light the
## layers get. "dark": the title's words turn light.
const SLOTS := {
	"dawn": {
		"sky_top": Color("90a6de"), "sky_mid": Color("eab6cd"), "sky_low": Color("ffdba6"),
		"cloud_lit": Color("ffeeda"), "cloud_dark": Color("bf9fc4"), "cover": 0.36,
		"sea_far": Color("a3b4cc"), "sea_near": Color("35657f"),
		"sun_pos": Vector3(0.685, 0.405, 0.032), "sun_colour": Color(1.0, 0.82, 0.52), "sun_power": 1.0, "stars": 0.0,
		"ambient": Color(0.27, 0.27, 0.42), "low": Color(1.25, 0.72, 0.38), "high": Color(0, 0, 0), "lamp": Color(0.12, 0.08, 0.04),
		"windows": 0.30, "haze": Color("eec2cb"), "haze_far": 0.40, "dark": false,
	},
	"day": {
		"sky_top": Color("4a93da"), "sky_mid": Color("8fc4ec"), "sky_low": Color("dceef2"),
		"cloud_lit": Color("ffffff"), "cloud_dark": Color("b9cde2"), "cover": 0.34,
		"sea_far": Color("64a8ca"), "sea_near": Color("15597c"),
		"sun_pos": Vector3(0.62, -0.10, 0.03), "sun_colour": Color(1.0, 0.95, 0.80), "sun_power": 0.5, "stars": 0.0,
		"ambient": Color(0.26, 0.32, 0.42), "low": Color(0, 0, 0), "high": Color(0.36, 0.33, 0.27), "lamp": Color(0, 0, 0),
		"windows": 0.0, "haze": Color("c3dceb"), "haze_far": 0.30, "dark": false,
	},
	"evening": {
		"sky_top": Color("4b4d96"), "sky_mid": Color("d47a8c"), "sky_low": Color("ffb765"),
		"cloud_lit": Color("ffb98a"), "cloud_dark": Color("74558a"), "cover": 0.40,
		"sea_far": Color("ad7886"), "sea_near": Color("2a3c62"),
		"sun_pos": Vector3(0.685, 0.42, 0.038), "sun_colour": Color(1.0, 0.62, 0.28), "sun_power": 1.0, "stars": 0.10,
		"ambient": Color(0.135, 0.115, 0.215), "low": Color(1.45, 0.62, 0.22), "high": Color(0, 0, 0), "lamp": Color(0.50, 0.32, 0.15),
		"windows": 0.70, "haze": Color("d98a80"), "haze_far": 0.36, "dark": true,
	},
	"night": {
		"sky_top": Color("0a1830"), "sky_mid": Color("142848"), "sky_low": Color("294468"),
		"cloud_lit": Color("3a5278"), "cloud_dark": Color("13233b"), "cover": 0.30,
		"sea_far": Color("1d3555"), "sea_near": Color("08172b"),
		"sun_pos": Vector3(1.19, 0.13, 0.026), "sun_colour": Color(0.72, 0.80, 0.95), "sun_power": 0.62, "stars": 1.0,
		"ambient": Color(0.030, 0.045, 0.082), "low": Color(0.12, 0.16, 0.24), "high": Color(0, 0, 0), "lamp": Color(0.95, 0.60, 0.29),
		"windows": 1.0, "haze": Color("1d3454"), "haze_far": 0.36, "dark": true,
	},
}
const COLOURS: Array[String] = ["sky_top", "sky_mid", "sky_low", "cloud_lit", "cloud_dark", "sea_far", "sea_near", "haze"]
const LIGHTS := {"ambient": "ambient", "low": "low_light", "high": "high_light", "lamp": "lamp_light"}

## "istanbul" or "sesimbra" (Homes' look).
var look := "istanbul":
	set(value):
		look = value
		_dress()
		set_sky(slot, weather)
## Only the far shore, the sky and the sea, with nobody on the near one: the
## view from the hut's window (HutRoom).
var far_only := false:
	set(value):
		far_only = value
		(get_child(1) as CanvasItem).visible = not value
## How much closer the picture is than whole, and the point of it that is
## then in the middle (the opening, OpeningView).
var nearer := 1.0:
	set(value):
		nearer = value
		_reframe()
var focus := Vector2(FOCUS, 0.5):
	set(value):
		focus = value
		_reframe()
var slot := "dawn"
var weather := "clear"
var _mats: Array[ShaderMaterial] = []   # the sky, shore and sea; then the anglers, over what is drawn here
var _dressed := ""                  # the look whose layers are loaded
var _t := 0.0
var _jump_at := 2.5
var _crop := Rect2(0, 0, 1, 1)


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for front: bool in [false, true]:
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("front", front)
		_mats.append(mat)
		var view := ColorRect.new()
		view.material = mat
		view.show_behind_parent = not front
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(view)
	_mats[0].set_shader_parameter("ripple", SeaMaps.ripple())
	_mats[0].set_shader_parameter("cloud", SeaMaps.cloud())
	set_sky(slot, weather)


## The layers are big (24 MB of video memory), so they are held only while
## the picture shows: fishing needs that memory.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_ENTER_TREE:
			_dress()
		NOTIFICATION_RESIZED:
			_reframe()


func _reframe() -> void:
	_crop = crop_for(size, nearer, focus)
	_param("crop", Vector4(_crop.position.x, _crop.position.y, _crop.size.x, _crop.size.y))


func _dress() -> void:
	var want := look if is_inside_tree() and is_visible_in_tree() else ""
	if want == _dressed or _mats.is_empty():
		return
	_dressed = want
	for i in 2:
		var part: String = ["far", "near"][i]
		var held := want != "" and not (far_only and part == "near")
		_mats[i].set_shader_parameter(part + "_tex", load(DIR + "%s_%s.webp" % [part, want]) if held else null)
		_mats[i].set_shader_parameter(part + "_light", load(DIR + "%s_%s_light.webp" % [part, want]) if held else null)
	_send_lamps()


func _param(id: String, value: Variant) -> void:
	for m in _mats:
		m.set_shader_parameter(id, value)


## The part of the picture a control of this size shows: all of its height
## (or all of its width on a very wide one), with the first angler in the
## left third. Nearer than 1, that much less of it round a point.
static func crop_for(area: Vector2, closer: float = 1.0, at: Vector2 = Vector2(FOCUS, 0.5)) -> Rect2:
	var aspect := area.x / maxf(area.y, 1.0)
	var across := aspect / WIDE
	var whole := Rect2(clampf(FOCUS - 0.30 * across, 0.0, maxf(1.0 - across, 0.0)), 0.0, across, 1.0)
	if aspect >= WIDE:
		var tall := WIDE / aspect
		whole = Rect2(0.0, HORIZON * (1.0 - tall), 1.0, tall)
	if closer <= 1.0:
		return whole
	var part := whole.size / closer
	return Rect2((at - part * 0.5).clamp(Vector2.ZERO, Vector2.ONE - part), part)


## The hour (SLOTS) and the weather (Weather.KINDS) the picture shows.
func set_sky(at_slot: String, kind: String = "clear", wind: float = 0.2) -> void:
	slot = at_slot if SLOTS.has(at_slot) else "dawn"
	weather = kind if WaterView.SKIES.has(kind) else "clear"
	var s: Dictionary = SLOTS[slot]
	var w: Dictionary = WaterView.SKIES[weather]
	var grey := float(w["grey"])
	for id in COLOURS:
		_param(id, _vec(greyed(s[id], grey)))
	# Under cloud the sun's own light is gone and the sky's evens out.
	var open := pow(1.0 - grey, 1.5)
	for id: String in LIGHTS:
		var c: Color = s[id]
		if id == "ambient":
			c = greyed(c, grey * 0.8) * (1.0 + 0.25 * grey)
		elif id != "lamp":
			c = c * open
		elif (PLACES[look]["lamps"] as Array).is_empty():
			c = c * 0.45                 # only the angler's own lantern there
		_param(LIGHTS[id], _vec(c))
	_param("sun_pos", s["sun_pos"])
	_param("sun_colour", _vec(s["sun_colour"]))
	_param("sun_power", float(s["sun_power"]) * open)
	_param("stars", float(s["stars"]) * open)
	_param("cover", minf(float(s["cover"]) + float(w["cloud"]), 1.0))
	_param("windows", s["windows"])
	_param("haze_far", lerpf(float(s["haze_far"]), 0.62, float(w["rain"])))
	_param("veil", float(w["veil"]) if weather == "fog" else 0.0)
	_param("rain", w["rain"])
	_param("wind", wind)
	_send_lamps()
	queue_redraw()


## The words over the sky must be light ones.
func is_dark() -> bool:
	return bool(SLOTS[slot]["dark"])


## A colour as it is under cloud: its own brightness, a little less, with
## little of its hue.
static func greyed(c: Color, grey: float) -> Color:
	var l := c.get_luminance()
	return c.lerp(Color(l * 0.90, l * 0.94, l * 1.0), grey * 0.85).lerp(Color.BLACK, grey * 0.12)


static func _vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## The lamps' halos, once the lamps are on.
func _send_lamps() -> void:
	var on := (SLOTS[slot]["lamp"] as Color).r > 0.3
	var out: Array[Vector3] = []
	for i in 3:
		var at: Array = PLACES[look]["lamps"]
		out.append(at[i] if on and i < at.size() else Vector3.ZERO)
	_param("lamps", out)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _t > _jump_at + JUMP_S:
		_jump_at = _t + 4.0 + fmod(_t * 7.31, 3.0)   # every four to seven seconds
	_param("time", _t)
	queue_redraw()


## Where the first angler stands on this control.
func angler_on_screen() -> Vector2:
	return _at(Vector2(FOCUS, 0.55))


## A point of the picture on this control.
func _at(p: Vector2) -> Vector2:
	return (p - _crop.position) / _crop.size * size


func _draw() -> void:
	var s := size.y / _crop.size.y / 720.0       # a design pixel here
	_gulls(s)
	if far_only:
		return
	var lines: Array = PLACES[look]["lines"]
	for i in lines.size():
		if i == FISH_ON:
			_fish_line(lines[i], s)
		else:
			_float_line(lines[i], s, i)


func _ink(alpha: float) -> Color:
	return Color(0.93, 0.95, 1.0, alpha) if is_dark() else Color(0.98, 0.99, 1.0, alpha)


## A line from a rod's tip to its float, hanging a little, the float riding
## the swell in its rings.
func _float_line(l: Vector4, s: float, i: int) -> void:
	var far := clampf((l.w - HORIZON) * 5.5, 0.25, 1.2)       # nearer is bigger
	var tip := _at(Vector2(l.x, l.y))
	var foot := _at(Vector2(l.z, l.w)) + Vector2(1.5 * sin(_t * 0.7 + i), 3.0 * sin(_t * 1.5 + i * 1.7)) * s * far
	_hang(tip, foot, 14.0 * s, s)
	for k in 2:
		var age := fmod(_t * 0.45 + float(k) * 0.5 + i * 0.23, 1.0)
		_ring(foot, (5.0 + 26.0 * age) * s * far, 0.42 * (1.0 - age))
	draw_circle(foot, 4.6 * s * far, Color("e9685a").lerp(Color.BLACK, 0.45 if slot == "night" else 0.0))
	draw_rect(Rect2(foot + Vector2(-0.8, -10.0) * s * far, Vector2(1.6, 7.0) * s * far), Color("fff4e0", 0.9))


func _hang(from: Vector2, to: Vector2, sag: float, s: float) -> void:
	var pts := PackedVector2Array()
	for k in 13:
		var t := k / 12.0
		pts.append(from.lerp(to, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	draw_polyline(pts, _ink(0.20 if is_dark() else 0.38), maxf(1.0 * s, 0.8), true)


func _ring(at: Vector2, r: float, alpha: float) -> void:
	var pts := PackedVector2Array()
	for k in 25:
		var a := TAU * k / 24.0
		pts.append(at + Vector2(cos(a) * r, sin(a) * r * 0.32))
	draw_polyline(pts, _ink(alpha), 1.4, true)


## The second angler's tight line: it cuts about in the water, and every few
## seconds the fish on it leaps.
func _fish_line(l: Vector4, s: float) -> void:
	var tip := _at(Vector2(l.x, l.y))
	var base := _at(Vector2(l.z + 0.012 * sin(_t * 0.9) + 0.006 * sin(_t * 2.3), l.w + 0.008 * sin(_t * 0.6)))
	var k := (_t - _jump_at) / JUMP_S
	if k < 0.0 or k > 1.0:
		_hang(tip, base, 0.0, s)
		for i in 2:
			var age := fmod(_t * 1.1 + float(i) * 0.5, 1.0)
			_ring(base, (4.0 + 20.0 * age) * s, 0.55 * (1.0 - age))
		return
	var p := base + Vector2(80.0 * (k - 0.5), -96.0 * 4.0 * k * (1.0 - k)) * s
	_hang(tip, p, 0.0, s)
	_fish(p, atan2(-96.0 * 4.0 * (1.0 - 2.0 * k), 80.0) + 0.25 * sin(_t * 26.0), s)
	for e: float in [0.0, 1.0]:
		var age := absf(k - e) / 0.4
		if age < 1.0:
			var from := base + Vector2(80.0 * (e - 0.5), 0) * s
			_ring(from, (8.0 + 34.0 * age) * s, 0.8 * (1.0 - age))
			for i in 7:
				var a := -PI * (0.15 + 0.7 * i / 6.0)
				var d := from + (Vector2(cos(a), sin(a)) * 52.0 * age + Vector2(0, 46.0 * age * age)) * s
				draw_circle(d, 2.0 * s * (1.0 - age), _ink(0.8 * (1.0 - age)))


## A silver fish, dark along the back, pointing along angle.
func _fish(at: Vector2, angle: float, s: float) -> void:
	var dim := 0.45 if slot == "night" else 0.9
	var back := Color(0.36, 0.47, 0.56) * dim
	var belly := Color(0.96, 0.97, 0.98) * dim
	draw_set_transform(at, angle, Vector2(s, s) * (1.0 if cos(angle) >= 0.0 else 1.0))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 24:
		var a := TAU * i / 24.0
		var x := cos(a)
		var r := 7.4 * (1.0 - 0.28 * x * absf(x)) * (0.55 + 0.45 * (1.0 + x) * 0.5 + 0.18 * (1.0 - x * x))
		pts.append(Vector2(x * 19.0, sin(a) * r))
		cols.append(Color(back.lerp(belly, clampf(0.5 + sin(a) * 1.1, 0.0, 1.0)), 1.0))
	draw_polygon(pts, cols)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, 0), Vector2(-28, -9), Vector2(-24, 0), Vector2(-28, 9)]), Color(back, 1.0))
	draw_colored_polygon(PackedVector2Array([Vector2(5, -6.6), Vector2(-3, -11), Vector2(-7, -5.4)]), Color(back, 1.0))
	draw_circle(Vector2(13.5, -1.6), 1.5, Color("1c2733"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Gulls far off over the water: arched wings that beat a few times, then
## hold still.
func _gulls(s: float) -> void:
	if weather == "fog":
		return
	var c: Color = (Color("3f556b") if not is_dark() else Color("b4c1d8")).lerp(SLOTS[slot]["sky_mid"], 0.28)
	for i in 3:
		var u := fposmod(0.31 * i + _t * (0.012 + 0.003 * i), 1.25) - 0.1
		var at := _at(Vector2(0.98 - u, 0.20 + 0.055 * i + 0.012 * sin(_t * 0.5 + i * 2.0)))
		var lift := 0.85 + 0.75 * sin(_t * 6.5 + i * 2.0) * smoothstep(0.1, 0.5, sin(_t * 0.55 + i * 1.9))
		var k := s * (0.92 - 0.17 * i)
		for side: float in [-1.0, 1.0]:
			var over := PackedVector2Array()
			var under := PackedVector2Array()
			for j in 11:
				var w := j / 10.0
				var p := Vector2(side * 25.0 * w, -lift * 9.5 * sin(PI * minf(w * 1.12, 1.0) * 0.86) + 3.5 * w * w)
				over.append(at + p * k)
				under.append(at + (p + Vector2(0, 0.5 + 3.4 * pow(1.0 - w, 0.7))) * k)
			under.reverse()
			draw_colored_polygon(over + under, c)
		draw_set_transform(at + Vector2(0, 1.6) * k, 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 5.6 * k, c, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
