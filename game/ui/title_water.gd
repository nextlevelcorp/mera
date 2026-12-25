class_name TitleWater
extends Control
## The title's picture (owner, 2026-12-25: the old one looked like an
## amateur's game): the water's edge seen from the side. Above it the home
## shore under its sky of now (TitleScene, far_only), and the player's own
## angler at the end of a jetty; under it the line, the bait, and the fish
## that are found there now (Almanac), each its own size. The jetty, the
## people and the sea floor are baked into light layers (tools/title) and lit
## here for any hour and weather. An illustration, not a survey (design fill):
## the fish are the place's own, the jetty is not.

const PX_M := 120.0            ## the title's pixels in a metre at the jetty
const WATER_Y := 345.0
const HORIZON_Y := 306.0
const JETTY_X := 452.0         ## the jetty's end from the right edge
const DIR := "res://assets/title/"
## The baked parts on the picture, in metres from the jetty's end at the
## water's surface, y up (tools/title/bake_title.gd prints the points).
const JETTY := Rect2(-0.40, -3.35, 4.9, 4.9)
const ANGLER := Rect2(-0.22, 0.45, 1.6, 2.0)
const GRIP := Vector2(0.191, 1.738)
const ALONG := Vector2(-0.611, 2.121)
const LAMP := Vector2(2.02, 1.05)
const ROD_M := 1.95
const LINE_X := -1.74          ## where the line meets the water
const BAIT_M := 1.02           ## and how deep the bait hangs

## The water's light at each hour (design fill, tuned by eye on screenshots):
## its colour by depth, the light that comes in, and what falls on a fish.
const WATER := {
	"dawn": {"shallow": Color("79b4b4"), "middle": Color("2f6d82"), "deep": Color("10304a"), "beam": Color(0.86, 0.66, 0.46), "fish": Color(0.92, 0.94, 0.96)},
	"day": {"shallow": Color("5cc4c4"), "middle": Color("1c7e97"), "deep": Color("07344f"), "beam": Color(0.86, 0.98, 0.86), "fish": Color(1.02, 1.08, 1.06)},
	"evening": {"shallow": Color("a87a78"), "middle": Color("3b5474"), "deep": Color("131f3e"), "beam": Color(0.98, 0.56, 0.28), "fish": Color(0.86, 0.78, 0.80)},
	"night": {"shallow": Color("1d4c66"), "middle": Color("0e2c46"), "deep": Color("050f1f"), "beam": Color(0.20, 0.27, 0.38), "fish": Color(0.42, 0.54, 0.68)},
}
## How the fish are spread: the first two near the eye, then the ones behind
## the jetty; y and size on a picture 720 high, off: how much the water
## between hides them.
const NEAR := [{"y": 446.0, "px": 205.0, "off": 0.06, "speed": 15.0, "at": 0.20}, {"y": 514.0, "px": 178.0, "off": 0.10, "speed": -11.0, "at": 0.42}]
const MID := [{"y": 402.0, "px": 104.0, "off": 0.30, "speed": -17.0, "at": 0.74}, {"y": 484.0, "px": 126.0, "off": 0.26, "speed": 13.0, "at": 0.60}, {"y": 540.0, "px": 118.0, "off": 0.34, "speed": 9.0, "at": 0.06}]
const SCHOOL := 26

var sky := TitleScene.new()
var species: Array[String] = []     ## the fish of now, the likeliest first
var _shore := Control.new()         ## the sky and the far shore, cut off at the water
var _under := _layer("res://ui/title_under.gdshader")
var _jetty := _layer("res://ui/title_lit.gdshader")
var _angler := _layer("res://ui/title_lit.gdshader")
var _behind := Node2D.new()         ## fish beyond the jetty
var _before := Node2D.new()         ## fish on this side of it
var _pen := Control.new()           ## the rod, the line, the float, the bait
var _swimmers: Array[Dictionary] = []
var _school: MultiMeshInstance2D
var _school_at: Array[Vector3] = []
var _halo := _glow()
var _figure := ""
var _t := 0.0


## The light round the lantern.
static func _glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = [Color(1.0, 0.80, 0.50, 0.55), Color(1.0, 0.68, 0.36, 0.16), Color(1.0, 0.60, 0.30, 0.0)]
	g.offsets = [0.0, 0.32, 1.0]
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


static func _layer(shader: String) -> ColorRect:
	var r := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	r.material = mat
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shore.clip_contents = true
	_shore.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.far_only = true
	sky.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_shore.add_child(sky)
	_pen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pen.draw.connect(_draw_tackle)
	for part: CanvasItem in [_shore, _under, _behind, _jetty, _angler, _pen, _before]:
		add_child(part)
	for r: ColorRect in [_under, _jetty, _angler]:
		_mat(r).set_shader_parameter("ripple", SeaMaps.ripple())
	_mat(_under).set_shader_parameter("cloud", SeaMaps.cloud())
	resized.connect(_place)


func _mat(r: ColorRect) -> ShaderMaterial:
	return r.material as ShaderMaterial


## The big layers are held only while the picture shows, as TitleScene's are.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_dress()


func _dress() -> void:
	var on := is_inside_tree() and is_visible_in_tree()
	var figure := String(AnglerLook.mine()["figure"]) if on else ""
	if figure == _figure:
		return
	_figure = figure
	for l: Array in [[_jetty, "jetty"], [_angler, "angler_" + figure]]:
		_mat(l[0]).set_shader_parameter("tex", load(DIR + l[1] + ".webp") if on else null)
		_mat(l[0]).set_shader_parameter("light_tex", load(DIR + l[1] + "_light.webp") if on else null)
	_mat(_under).set_shader_parameter("bed_tex", load(DIR + "bed.webp") if on else null)
	_mat(_under).set_shader_parameter("bed_light", load(DIR + "bed_light.webp") if on else null)


## A point of the baked parts (metres from the jetty's end) on this control.
func on_screen(m: Vector2) -> Vector2:
	return Vector2(size.x - JETTY_X + m.x * PX_M, WATER_Y - m.y * PX_M)


func angler_on_screen() -> Vector2:
	return on_screen(Vector2(0.6, 1.4))


## Where the bait hangs and swings.
func bait_on_screen() -> Rect2:
	return Rect2(on_screen(Vector2(LINE_X, -BAIT_M)) - Vector2(26.0, 0.0), Vector2(56.0, 50.0))


func _place() -> void:
	_shore.size = Vector2(size.x, WATER_Y + 16.0)
	sky.size = Vector2(size.x, HORIZON_Y / TitleScene.HORIZON)
	_under.position = Vector2(0.0, WATER_Y - 16.0)
	_under.size = Vector2(size.x, size.y - _under.position.y)
	_mat(_under).set_shader_parameter("area", size)
	_mat(_under).set_shader_parameter("top", _under.position.y)
	_mat(_under).set_shader_parameter("water_y", WATER_Y)
	for l: Array in [[_jetty, JETTY], [_angler, ANGLER]]:
		var part: Rect2 = l[1]
		var r: ColorRect = l[0]
		r.position = on_screen(Vector2(part.position.x, part.end.y))
		r.size = part.size * PX_M
		_mat(r).set_shader_parameter("place", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		_mat(r).set_shader_parameter("water_y", WATER_Y)
		_mat(r).set_shader_parameter("floor_y", size.y)
	_pen.size = size
	_send_lamp()


## "istanbul" or "sesimbra": the far shore (Homes' look).
var look := "istanbul":
	set(value):
		look = value
		sky.look = value


var slot: String:
	get: return sky.slot
var weather: String:
	get: return sky.weather


func set_sky(at_slot: String, kind: String = "clear", wind: float = 0.2) -> void:
	sky.set_sky(at_slot, kind, wind)
	var s: Dictionary = TitleScene.SLOTS[slot]
	var w: Dictionary = WATER[slot]
	var over: Dictionary = WaterView.SKIES[weather]
	var grey := float(over["grey"])
	var open := pow(1.0 - grey, 1.5)
	for r: ColorRect in [_under, _jetty, _angler]:
		for id: String in ["shallow", "middle", "deep"]:
			_mat(r).set_shader_parameter(id, TitleScene._vec(TitleScene.greyed(w[id], grey * 0.55)))
		_mat(r).set_shader_parameter("beam", TitleScene._vec((w["beam"] as Color) * lerpf(0.18, 1.0, open)))
		_mat(r).set_shader_parameter("wind", wind)
	for r: ColorRect in [_jetty, _angler]:
		_mat(r).set_shader_parameter("ambient", TitleScene._vec(TitleScene.greyed(s["ambient"], grey * 0.8) * (1.0 + 0.25 * grey)))
		_mat(r).set_shader_parameter("low_light", TitleScene._vec((s["low"] as Color) * open))
		_mat(r).set_shader_parameter("high_light", TitleScene._vec((s["high"] as Color) * open))
		_mat(r).set_shader_parameter("lamp_light", TitleScene._vec((s["lamp"] as Color) * 1.25))
		_mat(r).set_shader_parameter("haze", TitleScene._vec(TitleScene.greyed(s["haze"], grey)))
		_mat(r).set_shader_parameter("veil", float(over["veil"]) if weather == "fog" else 0.0)
		_mat(r).set_shader_parameter("rain", over["rain"])
	for f: Dictionary in _swimmers:
		_tint(f["node"])
	if _school != null:
		_tint(_school)
	_send_lamp()


func is_dark() -> bool:
	return sky.is_dark()


func _send_lamp() -> void:
	var lit := (TitleScene.SLOTS[slot]["lamp"] as Color).r
	var at := on_screen(LAMP)
	_mat(_under).set_shader_parameter("lamp_at", Vector3(at.x, WATER_Y, 0.34 * lit))
	_mat(_under).set_shader_parameter("sun_x", size.x * 0.46)


func _tint(node: MultiMeshInstance2D) -> void:
	var w: Dictionary = WATER[slot]
	var mat := node.material as ShaderMaterial
	mat.set_shader_parameter("water", TitleScene._vec((w["middle"] as Color).lerp(w["shallow"], 0.35)))
	mat.set_shader_parameter("light", TitleScene._vec(w["fish"]))


## The fish of a place now: `rows` from Almanac.today, the likeliest first.
func set_life(rows: Array) -> void:
	species.clear()
	for r: Dictionary in rows:
		if String(r["level"]) != "out" and not species.has(String(r["species_id"])):
			species.append(String(r["species_id"]))
	for f: Dictionary in _swimmers:
		(f["node"] as Node).queue_free()
	_swimmers.clear()
	if _school != null:
		_school.queue_free()
		_school = null
	if species.is_empty():
		return
	var small := species[0]
	for id in species:
		if _length_cm(id) < _length_cm(small):
			small = id
	var one := 0
	for set_: Array in [[NEAR, _before], [MID, _behind]]:
		for how: Dictionary in set_[0]:
			if one >= species.size():
				break
			var id := species[one]
			one += 1
			# Its own size among the others, drawn together a little so that
			# the smallest is still seen.
			var px := float(how["px"]) * clampf(sqrt(_length_cm(id) / 45.0), 0.62, 1.30)
			var node := _shoal(id, 1)
			(set_[1] as Node).add_child(node)
			_swimmers.append({"node": node, "id": id, "how": how, "px": px})
	_school = _shoal(small, SCHOOL)
	_behind.add_child(_school)
	_behind.move_child(_school, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	_school_at.clear()
	for i in SCHOOL:
		_school_at.append(Vector3(rng.randfn(0.0, 78.0), rng.randfn(0.0, 24.0), rng.randf()))
	_swim(0.0)


static func _length_cm(species_id: String) -> float:
	return float(Db.record("species", species_id)["length_max_cm"])


## Fish of one species that swim together, on a mesh fine enough for the
## tail to beat.
func _shoal(species_id: String, count: int) -> MultiMeshInstance2D:
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = FishPicture.FRAME * Vector2(1.0, -1.0)
	plane.subdivide_width = 12
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.mesh = plane
	mm.instance_count = count
	var node := MultiMeshInstance2D.new()
	node.multimesh = mm
	node.texture = FishPicture.texture_of(species_id)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/title_fish.gdshader")
	node.material = mat
	_tint(node)
	return node


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	for r: ColorRect in [_under, _jetty, _angler]:
		_mat(r).set_shader_parameter("time", _t)
	_swim(delta)
	_pen.queue_redraw()


func _swim(_delta: float) -> void:
	for i in _swimmers.size():
		var f: Dictionary = _swimmers[i]
		var how: Dictionary = f["how"]
		var px := float(f["px"])
		var wide := size.x + px * 2.4
		var speed := float(how["speed"])
		var x := fposmod(float(how["at"]) * size.x + px * 1.2 + speed * (_t + 14.0 * sin(_t * 0.06 + i)), wide) - px * 1.2
		var y := float(how["y"]) + 9.0 * sin(_t * 0.23 + i * 2.1) + 4.0 * sin(_t * 0.51 + i)
		var tilt := 0.05 * sin(_t * 0.31 + i * 1.7)
		_set_fish(f["node"], 0, Vector2(x, y), px, signf(speed), tilt, float(i) * 0.31, 0.55 + 0.012 * absf(speed), float(how["off"]))
	if _school == null:
		return
	# The school keeps together and turns as one, each with its own little way.
	var mid := Vector2(fposmod(size.x * 0.52 - _t * 21.0, size.x + 640.0) - 320.0, 446.0 + 34.0 * sin(_t * 0.17))
	for i in SCHOOL:
		var o := _school_at[i]
		var own := Vector2(10.0 * sin(_t * 0.7 + o.z * 40.0), 6.0 * sin(_t * 0.9 + o.z * 23.0))
		var slant := 0.16 * o.x * sin(_t * 0.17 + 1.2) * 0.3
		_set_fish(_school, i, mid + Vector2(o.x, o.y + slant) + own, 29.0 + 9.0 * o.z, -1.0, 0.10 * cos(_t * 0.9 + o.z * 23.0), o.z, 1.7, 0.60 + 0.16 * o.z)


func _set_fish(node: MultiMeshInstance2D, i: int, at: Vector2, px: float, way: float, tilt: float, phase: float, beats: float, off: float) -> void:
	node.multimesh.set_instance_transform_2d(i, Transform2D(Vector2(px * way, px * tilt), Vector2(-px * tilt * way, px), at))
	node.multimesh.set_instance_custom_data(i, Color(phase, beats, off, 0.0))


## The surface over x, as the shaders have it.
func surface(x: float) -> float:
	return WATER_Y + 0.97 * (3.2 * sin(x * 0.0105 + _t * 0.8) + 2.0 * sin(x * 0.023 - _t * 1.25 + 1.3) + sin(x * 0.051 + _t * 2.1))


## Rain over the water, slanting, and where it strikes.
func _rain() -> void:
	var how := float(WaterView.SKIES[weather]["rain"])
	for i in int(110.0 * how):
		var r := fposmod(sin(i * 12.9898) * 43758.547, 1.0)
		var y := fposmod(r * 971.0 + _t * (640.0 + 260.0 * r), WATER_Y + 30.0) - 30.0
		var x := fposmod(sin(i * 78.233) * 24634.63, 1.0) * (size.x + 60.0) - y * 0.12
		if y < WATER_Y - 24.0:
			_pen.draw_line(Vector2(x, y), Vector2(x - 2.6, y + 21.0), Color(0.92, 0.95, 1.0, 0.16 + 0.16 * r), 1.1, true)
	for i in int(26.0 * how):
		var age := fposmod(_t * 1.7 + i * 0.377, 1.0)
		var x := fposmod(sin(i * 31.7 + floorf(_t * 1.7 + i * 0.377) * 3.1) * 9341.3, 1.0) * size.x
		var y := surface(x)
		for side: float in [-1.0, 1.0]:
			_pen.draw_line(Vector2(x, y), Vector2(x + side * 5.0 * age, y - 11.0 * age * (1.4 - age)), Color(1, 1, 1, 0.5 * (1.0 - age)), 1.1, true)


## The rod from the angler's hands, bending when something touches the bait,
## the line to its float and on down to the bait.
func _draw_tackle() -> void:
	var dark := is_dark()
	if (TitleScene.SLOTS[slot]["lamp"] as Color).r > 0.3:
		var r := 118.0 + 3.0 * sin(_t * 7.3) * sin(_t * 1.9)
		_pen.draw_texture_rect(_halo, Rect2(on_screen(LAMP) - Vector2.ONE * r, Vector2.ONE * r * 2.0), false)
	_rain()
	var touch := maxf(sin(_t * 0.9), 0.0) ** 14.0 * (0.6 + 0.4 * sin(_t * 23.0))
	var from := on_screen(GRIP)
	var way := (on_screen(ALONG) - from).normalized()
	var drop := Vector2(0.0, 26.0 + 16.0 * touch)
	var pts := PackedVector2Array()
	for k in 17:
		var u := k / 16.0
		pts.append(from + way * ROD_M * PX_M * u + drop * u * u * u)
	var tip := pts[16]
	for k in 16:
		var w := lerpf(3.6, 1.0, k / 15.0)
		_pen.draw_line(pts[k], pts[k + 1], Color("1b1d24"), w, true)
	var edge: Color = {"dawn": Color("ffd9ae"), "day": Color("cfe2ee"), "evening": Color("ffb070"), "night": Color("6d84a8")}[slot]
	for k in 15:
		_pen.draw_line(pts[k] + Vector2(-0.3, -0.9), pts[k + 1] + Vector2(-0.3, -0.8), Color(edge, 0.55), 0.9, true)
	for u: int in [3, 6, 9, 12, 14, 16]:
		_pen.draw_arc(pts[u] + Vector2(0.0, 3.2), 2.2 - 0.06 * u, 0.0, TAU, 10, Color(edge, 0.9), 0.9, true)
	var foot := Vector2(on_screen(Vector2(LINE_X, 0.0)).x + 2.0 * sin(_t * 0.7), 0.0)
	foot.y = surface(foot.x) + 2.0 + 7.0 * touch
	var line := Color(1.0, 1.0, 1.0, 0.42 if dark else 0.62)
	_pen.draw_polyline(_hang(tip, foot + Vector2(0, -8), 10.0), line, 1.0, true)
	var bait := Vector2(foot.x + 9.0 * sin(_t * 0.42) + 3.0, WATER_Y + BAIT_M * PX_M + 6.0 * touch)
	_pen.draw_polyline(_hang(foot + Vector2(0, 8), bait, 0.0), Color(1.0, 1.0, 1.0, 0.36), 1.0, true)
	TackleArt.draw(_pen, bait, "shrimp", 15.0, PI * 0.5 + 0.10 * sin(_t * 0.6), false, WATER[slot]["fish"])
	var dim := 0.62 if slot == "night" else 1.0
	_pen.draw_circle(foot, 7.4, Color(0.95 * dim, 0.96 * dim, 0.94 * dim), true, -1.0, true)
	_pen.draw_colored_polygon(_cap(foot, 7.4), Color(0.91 * dim, 0.36 * dim, 0.29 * dim))
	_pen.draw_line(foot + Vector2(0, -7), foot + Vector2(0.8, -17), Color(0.95 * dim, 0.96 * dim, 0.94 * dim), 1.8, true)


static func _hang(a: Vector2, b: Vector2, sag: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 13:
		var u := k / 12.0
		pts.append(a.lerp(b, u) + Vector2(-sag * 4.0 * u * (1.0 - u), sag * u * (1.0 - u)))
	return pts


## The upper half of a float.
static func _cap(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 17:
		var a := PI + PI * k / 16.0
		pts.append(at + Vector2(cos(a), sin(a)) * r)
	return pts
