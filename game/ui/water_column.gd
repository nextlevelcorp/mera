class_name WaterColumn
extends Control
## A place's water seen from the side (2026-12-24): the sky of the hour, the
## surface, the bottom it really has here, and every fish found now swimming
## at the depth it feeds at, larger and clearer the likelier it is. The
## picture says what the almanac used to say in lines. It is drawn on the
## loading view and in the guide. Reads Almanac's rows; holds no rules.

signal fish_picked(species_id: String)

const SURFACE := 0.24          ## where the water begins, from the top
const DEEP_CURVE := 0.72       ## the shallows get more of the picture
## Sky at the top and at the water, water at the top and at the bottom.
const LIGHT := {
	"dawn": [Color("f9d9c8"), Color("fdeedd"), Color("b9dcdc"), Color("3f7288")],
	"day": [Color("bfe0f3"), Color("eaf6fa"), Color("aadbe0"), Color("2f6d8a")],
	"evening": [Color("d9b3cf"), Color("ffd0a6"), Color("a8c4d0"), Color("35597a")],
	"night": [Color("26395a"), Color("4a608a"), Color("4f7796"), Color("14263f")],
}
const BOTTOM := {"sand": Color("dccda6"), "mud": Color("8f8d80"), "rock": Color("6b7a85"), "mixed": Color("a59f8b")}
const FISH_PX := Vector2(84.0, 230.0)   ## the smallest and largest a fish is drawn, head to tail

var slot := "day"
var depth_m := 20.0
var bottom := "sand"
var fish: Array[Dictionary] = []   ## {species_id, name, level, at (m deep), min_m, max_m, px, x (0..1)}
var picked := ""                   ## the species the guide has open
var names := true
var progress := -1.0               ## loading: how far the float has come, 0..1 (below 0: no float)
var bait := ""                     ## the item under the float
var surface := SURFACE             ## where the water begins in this picture
var right := 0.0                   ## pixels at the right edge under something else
var clear_of: Array[Rect2] = []    ## parts of the picture (0..1) kept free of fish: a card lies there
var _t := 0.0
var _gone: Array[Dictionary] = []  ## fish swimming out of the picture


## The place's water at an hour: `rows` from Almanac.today. most: how many
## fish at most, the likeliest first.
func show_place(spot: Dictionary, position_record: Dictionary, at_slot: String, rows: Array, most: int = 8) -> void:
	slot = at_slot
	bottom = String(position_record["bottom_type"])
	var prof: Array = position_record["depth_profile"]
	depth_m = clampf(float(prof[prof.size() - 1]["depth_m"]), 4.0, 40.0)
	var some: Array = []
	for r: Dictionary in rows:
		if String(r["level"]) != "out" and some.size() < most:
			some.append(r)
	var was := {}
	for f: Dictionary in fish:
		was[f["species_id"]] = f
	fish = lay_out(some, Db.database(), depth_m, size if size.x > 0.0 else Vector2(1280, 720), clear_of)
	for f: Dictionary in fish:
		f["name"] = tr(f["name_key"])
		var before: Dictionary = was.get(f["species_id"], {})
		# One that was there swims to its new place; a new one comes in.
		f["now"] = before.get("now", f["at"])
		f["there"] = before.get("there", 1.0 if was.is_empty() else 0.0)
		was.erase(f["species_id"])
	_gone.assign(was.values())
	queue_redraw()


## Places the fish: each at the middle of the water it feeds in, or nearer an
## edge of it when another is there already, spread from side to side.
static func lay_out(rows: Array, database: Dictionary, deep_m: float, area: Vector2, keep_clear: Array[Rect2] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var boxes: Array[Rect2] = []
	boxes.append(Rect2(area.x - 84.0, 0.0, 84.0, area.y))   # the metres down the edge
	for c: Rect2 in keep_clear:
		boxes.append(Rect2(c.position * area, c.size * area))
	for i in rows.size():
		var sp := {}
		for s: Dictionary in database["species"]:
			if s["id"] == rows[i]["species_id"]:
				sp = s
		var lo := minf(float(sp["feeding_depth_min_m"]), deep_m * 0.9)
		var hi := clampf(float(sp["feeding_depth_max_m"]), lo, deep_m)
		var share: float = {"good": 1.0, "some": 0.82, "few": 0.66}.get(String(rows[i]["level"]), 0.6)
		var px := clampf(34.0 * sqrt(float(sp["length_max_cm"])), FISH_PX.x, FISH_PX.y) * share * area.x / 1280.0
		var half := Vector2(px * 0.6, px * 0.24 + 16.0)
		var best := Vector2.ZERO
		var worst := INF
		var home := 0.14 + 0.70 * (hash(rows[i]["species_id"]) % 101) / 100.0   # the same in every month
		for down: float in [0.5, 0.35, 0.65, 0.2, 0.8, 0.05, 0.95]:
			var at := lerpf(lo, hi, down)
			var y := clampf(depth_y(at, deep_m, area.y), area.y * SURFACE + half.y + 6.0, area.y * 0.90 - half.y)
			for step in 15:
				var x := area.x * (0.09 + 0.055 * step)
				var box := Rect2(Vector2(x, y) - half, half * 2.0)
				var over := absf(down - 0.5) * 900.0 + absf(x / area.x - home) * 500.0
				for b: Rect2 in boxes:
					over += box.grow(6.0).intersection(b).get_area()
				if over < worst:
					worst = over
					best = Vector2(x, y)
		boxes.append(Rect2(best - half, half * 2.0))
		out.append({"species_id": String(rows[i]["species_id"]), "name_key": String(rows[i]["name_key"]), "level": String(rows[i]["level"]),
			"min_m": lo, "max_m": hi, "px": px, "at": best / area})
	return out


static func depth_y(d: float, deep_m: float, tall: float, from: float = SURFACE) -> float:
	return tall * (from + (0.90 - from) * pow(clampf(d / deep_m, 0.0, 1.0), DEEP_CURVE))


## The fish under a point of this control, or "".
func fish_at(point: Vector2) -> String:
	var best := ""
	var near := INF
	for f: Dictionary in fish:
		var d := (point - (f["at"] as Vector2) * size).abs()
		if d.x < maxf(float(f["px"]) * 0.6, 60.0) and d.y < maxf(float(f["px"]) * 0.3 + 14.0, 44.0) and d.length() < near:
			near = d.length()
			best = f["species_id"]
	return best


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := fish_at(event.position)
		if id != "":
			fish_picked.emit(id)


func _process(delta: float) -> void:
	_t += delta
	for f: Dictionary in fish:
		f["now"] = (f["now"] as Vector2).lerp(f["at"], 1.0 - exp(-4.0 * delta))
		f["there"] = minf(float(f["there"]) + delta * 2.5, 1.0)
	for f: Dictionary in _gone:
		f["there"] = float(f["there"]) - delta * 2.5
	_gone = _gone.filter(func(f: Dictionary) -> bool: return f["there"] > 0.0)
	queue_redraw()


func _wave(x: float) -> float:
	return size.y * surface + sin(x * 0.012 + _t * 0.9) * 4.0 + sin(x * 0.029 - _t * 1.3) * 2.0


func _draw() -> void:
	var light: Array = LIGHT[slot]
	var top := size.y * surface
	_shade(0.0, top + 8.0, light[0], light[1])
	_sun(top)
	_afloat()
	var line := PackedVector2Array()
	for i in 65:
		var x := size.x * i / 64.0
		line.append(Vector2(x, _wave(x)))
	var water := line.duplicate()
	water.append(Vector2(size.x, size.y))
	water.append(Vector2(0.0, size.y))
	var colours := PackedColorArray()
	for p: Vector2 in water:
		colours.append((light[2] as Color) if p.y < size.y - 1.0 else (light[3] as Color))
	draw_polygon(water, colours)
	_rays(light[2])
	_scale_marks()
	_floor()
	_life()
	draw_polyline(line, Color(1, 1, 1, 0.75 if progress < 0.0 else 0.5), 3.0, true)
	_front(line)


## What floats: drawn before the water, which hides what is under it.
func _afloat() -> void:
	pass


## What swims.
func _life() -> void:
	for f: Dictionary in fish:
		if f["species_id"] == picked:
			_range(f)
	for f: Dictionary in _gone + fish:
		_fish(f)


## What is drawn over the water.
func _front(line: PackedVector2Array) -> void:
	if progress >= 0.0:
		_float(line)


func _shade(y0: float, y1: float, a: Color, b: Color) -> void:
	draw_polygon([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)], [a, a, b, b])


## The sun or the moon where the hour puts it.
func _sun(top: float) -> void:
	var at: Vector2 = {"dawn": Vector2(0.86, 0.92), "day": Vector2(0.72, 0.36), "evening": Vector2(0.90, 0.86), "night": Vector2(0.78, 0.4)}[slot]
	var c := Vector2(at.x * (size.x - right), at.y * top)
	var colour := Color("fff3d6") if slot != "night" else Color("e9eef8")
	for k in 3:
		draw_circle(c, 30.0 + 26.0 * k, Color(colour, 0.16 - 0.04 * k))
	draw_circle(c, 26.0, colour)
	if slot == "night":
		draw_circle(c + Vector2(11, -6), 22.0, (LIGHT[slot][0] as Color).lerp(LIGHT[slot][1], 0.3))


## Light falling into the water, slowly.
func _rays(tint: Color) -> void:
	for i in 5:
		var x := size.x * (0.12 + 0.2 * i) + sin(_t * 0.25 + i * 1.9) * 26.0
		var w := 34.0 + 16.0 * (i % 3)
		var foot := size.y * (0.62 + 0.09 * (i % 3))
		var c := Color(tint.lightened(0.45), 0.20 if slot != "night" else 0.09)
		draw_polygon([Vector2(x, _wave(x)), Vector2(x + w, _wave(x + w)), Vector2(x + w - 90.0, foot), Vector2(x - 130.0, foot)], [c, c, Color(c, 0.0), Color(c, 0.0)])


## How deep: a short mark and its metres down the right edge.
func _scale_marks() -> void:
	var font := ThemeDB.fallback_font
	var last := -100.0
	for d: float in [2.0, 5.0, 10.0, 15.0, 20.0, 30.0, 40.0]:
		var y := depth_y(d, depth_m, size.y, surface)
		if d > depth_m + 0.1 or y - last < 40.0:
			continue
		last = y
		draw_line(Vector2(size.x - right - 22.0, y), Vector2(size.x - right, y), Color(1, 1, 1, 0.7), 2.0)
		draw_string(font, Vector2(size.x - right - 96.0, y + 7.0), "%d m" % int(d), HORIZONTAL_ALIGNMENT_RIGHT, 66.0, 20, Color(1, 1, 1, 0.9))


func _floor() -> void:
	var c: Color = (BOTTOM[bottom] as Color).lerp(LIGHT[slot][3], 0.25 if slot != "night" else 0.6)
	var pts := PackedVector2Array()
	for i in 41:
		var x := size.x * i / 40.0
		pts.append(Vector2(x, size.y * 0.915 + sin(i * 0.7) * 5.0 + sin(i * 1.9) * 3.0))
	pts.append(Vector2(size.x, size.y))
	pts.append(Vector2(0.0, size.y))
	draw_colored_polygon(pts, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(bottom)
	if bottom in ["rock", "mixed"]:
		for i in (15 if bottom == "rock" else 7):
			var at := Vector2(size.x * (i + rng.randf_range(0.1, 0.9)) / (15.0 if bottom == "rock" else 7.0), size.y * 0.935)
			var r := Vector2(rng.randf_range(30.0, 74.0), rng.randf_range(20.0, 46.0))
			var stone := PackedVector2Array()
			for k in 9:
				var a := PI + PI * k / 8.0
				stone.append(at + Vector2(cos(a) * r.x, sin(a) * r.y) * rng.randf_range(0.86, 1.08))
			var grey := (BOTTOM["rock"] as Color).lerp(LIGHT[slot][3], 0.3 if slot != "night" else 0.6)
			draw_colored_polygon(stone, grey.lightened(rng.randf_range(-0.04, 0.12)))
	if bottom != "mud":
		for i in 9:   # weed, swaying
			var x := size.x * (i + rng.randf()) / 9.0
			var tall := rng.randf_range(24.0, 58.0)
			var blade := PackedVector2Array()
			for k in 6:
				blade.append(Vector2(x + sin(_t * 0.8 + i + k * 0.5) * 2.2 * k, size.y * 0.93 - tall * k / 5.0))
			draw_polyline(blade, Color("4f8a78").lerp(LIGHT[slot][3], 0.35), 5.0, true)


## The water a fish feeds in, from top to bottom, when it is open in the guide.
func _range(f: Dictionary) -> void:
	var y0 := maxf(depth_y(f["min_m"], depth_m, size.y), size.y * SURFACE)
	var y1 := depth_y(f["max_m"], depth_m, size.y)
	_box(Rect2(0.0, y0, size.x, maxf(y1 - y0, 6.0)), Color(1, 1, 1, 0.16), 0.0)
	for y: float in [y0, y1]:
		draw_dashed_line(Vector2(0.0, y), Vector2(size.x, y), Color(1, 1, 1, 0.6), 2.0, 12.0)


func _fish(f: Dictionary) -> void:
	var px: float = f["px"]
	var i := hash(f["species_id"]) % 97   # each its own way and beat, whoever else is there
	var there: float = f["there"]
	var turned := i % 2 == 1
	var at := (f["now"] as Vector2) * size + Vector2(sin(_t * 0.35 + i * 2.1) * 16.0, sin(_t * 0.6 + i) * 3.0)
	var spine := PackedVector2Array()
	for k in 10:
		var u := k / 9.0
		spine.append(at + Vector2((0.5 - u) * px * (-1.0 if turned else 1.0), sin(_t * 3.2 + i - u * 4.5) * px * 0.035 * u * u))
	var tint := Color(1, 1, 1, 1.0 if f["level"] == "good" else (0.9 if f["level"] == "some" else 0.62))
	if f["species_id"] == picked:
		tint.a = 1.0
	tint.a *= there
	if slot == "night":
		tint = Color(0.78, 0.84, 0.95, tint.a)
	FishPicture.draw_bent(self, FishPicture.held_by(self, f["species_id"]), spine, px, turned, tint)
	if names:
		_tag(at + Vector2(0.0, px * 0.21 + 14.0), String(f["name"]), UiTheme.PEARL if f["species_id"] != picked else UiTheme.APRICOT, (0.93 if f["level"] != "few" else 0.75) * there)


## The box of a name under its fish; at the edge it stays on the screen.
static func tag_box(font: Font, text: String, centre: Vector2, width: float) -> Rect2:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.LEAST).x + 18.0
	return Rect2(clampf(centre.x - w * 0.5, 6.0, maxf(width - w - 6.0, 6.0)), centre.y - 14.0, w, 28.0)


func _tag(centre: Vector2, text: String, fill: Color, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var r := tag_box(font, text, centre, size.x)
	_box(r, Color(fill, alpha), 14.0)
	draw_string(font, r.position + Vector2(9.0, 20.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.LEAST, Color(UiTheme.INK, minf(alpha * 1.1, 1.0)))


func _box(r: Rect2, c: Color, radius: float) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(int(radius))
	draw_style_box(b, r)


## Loading: a float crosses the surface, and the way it has come is the bar.
func _float(line: PackedVector2Array) -> void:
	var x := size.x * lerpf(0.06, 0.94, clampf(progress, 0.0, 1.0))
	var come := PackedVector2Array()
	for p: Vector2 in line:
		if p.x < x:
			come.append(p)
	come.append(Vector2(x, _wave(x)))
	if come.size() > 1:
		draw_polyline(come, UiTheme.PEARL, 9.0, true)
	var at := Vector2(x, _wave(x))
	var lean := sin(_t * 2.1) * 0.10
	var hang := at + Vector2(-26.0 - sin(_t * 1.1) * 8.0, size.y * 0.20)
	draw_polyline([at, at.lerp(hang, 0.5) + Vector2(-5.0, 0.0), hang], Color(1, 1, 1, 0.85), 2.0, true)
	if bait != "":
		TackleArt.draw_item(self, bait, Rect2(hang - Vector2(44.0, 12.0), Vector2(88.0, 88.0)), Color.WHITE)
	draw_set_transform(at, lean)
	draw_line(Vector2(0, -46), Vector2(0, -20), UiTheme.INK, 4.0, true)
	draw_circle(Vector2(0, 2), 19.0, UiTheme.PEARL)
	var red := PackedVector2Array()
	for k in 15:
		red.append(Vector2(0, 2) + Vector2.from_angle(PI + PI * k / 14.0) * 19.0)
	draw_colored_polygon(red, UiTheme.CORAL)
	draw_arc(Vector2(0, 2), 19.0, 0.0, TAU, 32, UiTheme.INK, 2.0, true)
	draw_set_transform(Vector2.ZERO)
