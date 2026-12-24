class_name TimeBar
extends Control
## The guide's year and day (2026-12-24): the four times of day as small
## pictures and the twelve months, each with a bar for how good it is there
## for the fish that is open, or for how many kinds are about when none is.
## A tap or a drag along it moves the picture of the water to that moment.
## Draws what it is given; the rules are Almanac's.

signal moved(month: int, slot: String)

const HOURS_W := 0.36     ## the share of the width the times of day take
const GAP := 18.0
const BAR_H := 34.0
const COLOURS := {"good": UiTheme.SEA_GLASS, "some": UiTheme.BUTTER, "few": UiTheme.APRICOT, "out": UiTheme.LINE}

var month := 1
var slot := "day"
var year: Array[Dictionary] = []     ## 12 x {share 0..1, level, closed}
var hours: Dictionary = {}           ## slot -> {share, level}
var weather: Dictionary = {}         ## slot -> kind, today's forecast (empty: another month)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func hour_rect(i: int) -> Rect2:
	var w := size.x * HOURS_W / 4.0
	return Rect2(w * i, 0.0, w - 8.0, size.y)


func month_rect(i: int) -> Rect2:
	var from := size.x * HOURS_W + GAP
	var w := (size.x - from) / 12.0
	return Rect2(from + w * i, 0.0, w, size.y)


func _gui_input(event: InputEvent) -> void:
	var held: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if held or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		pick(event.position)


## Moves to the month or the time of day at a point.
func pick(at: Vector2) -> void:
	var m := month
	var s := slot
	if at.x < size.x * HOURS_W:
		s = Almanac.SLOTS[clampi(int(at.x / (size.x * HOURS_W / 4.0)), 0, 3)]
	else:
		m = clampi(int((at.x - month_rect(0).position.x) / month_rect(0).size.x), 0, 11) + 1
	if m != month or s != slot:
		moved.emit(m, s)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for i in 4:
		var s := Almanac.SLOTS[i]
		var r := hour_rect(i)
		_card(r, s == slot)
		var view := Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16.0, 30.0))
		draw_sky(self, view, s)
		if weather.has(s):
			_weather(view, weather[s])
		var h: Dictionary = hours.get(s, {})
		if not h.is_empty():
			_bar(Rect2(view.position.x, r.end.y - 34.0, view.size.x, 8.0), h, true)
		_word(font, Vector2(r.get_center().x, r.end.y - 9.0), tr("SLOT_%s" % s.to_upper()), r.size.x - 6.0, s == slot)
	if year.is_empty():
		return
	var all := Rect2(month_rect(0).position, Vector2(month_rect(0).size.x * 12.0, size.y))
	_card(all, false)
	for i in 12:
		var r := month_rect(i)
		if i + 1 == month:
			_box(r.grow_individual(-1.0, -4.0, -1.0, -4.0), UiTheme.APRICOT, 10)
		var m := year[i]
		_bar(Rect2(r.position.x + 7.0, size.y - 30.0 - BAR_H, r.size.x - 14.0, BAR_H), m, false)
		_word(font, Vector2(r.get_center().x, size.y - 11.0), tr("MONTH_%d" % (i + 1)).left(3).capitalize(), r.size.x + 4.0, i + 1 == month)


func _word(font: Font, centre: Vector2, text: String, width: float, on: bool) -> void:
	var fs := UiTheme.LEAST
	while fs > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	draw_string(font, centre - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.INK if on else UiTheme.INK_SOFT)


func _card(r: Rect2, on: bool) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = UiTheme.PEARL
	b.set_corner_radius_all(12)
	b.border_color = UiTheme.APRICOT_EDGE if on else UiTheme.LINE
	b.set_border_width_all(4 if on else 2)
	draw_style_box(b, r)


func _box(r: Rect2, c: Color, radius: int) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	draw_style_box(b, r)


## A bar for {share, level, closed}: how full is how good; hatched is closed.
func _bar(r: Rect2, m: Dictionary, lying: bool) -> void:
	_box(r, UiTheme.MIST, 4)
	var share := clampf(float(m["share"]), 0.0, 1.0)
	if share > 0.0:
		var part := maxf(share * (r.size.x if lying else r.size.y), 5.0)
		var fill := Rect2(r.position, Vector2(part, r.size.y)) if lying else Rect2(r.position.x, r.end.y - part, r.size.x, part)
		_box(fill, (COLOURS[m["level"]] as Color).darkened(0.10), 4)
	if bool(m.get("closed", false)) and not lying:
		var x := r.position.x - 2.0
		while x < r.end.x:
			draw_line(Vector2(x, r.end.y), Vector2(minf(x + 12.0, r.end.x), r.end.y - 12.0 * (minf(x + 12.0, r.end.x) - x) / 12.0 - r.size.y * 0.3), UiTheme.CORAL_INK, 2.0, true)
			x += 9.0
		draw_line(r.position, Vector2(r.end.x, r.position.y), UiTheme.CORAL_INK, 3.0)


## The time of day as a small sky: low sun, high sun, setting sun, moon.
static func draw_sky(ci: CanvasItem, r: Rect2, s: String) -> void:
	var light: Array = WaterColumn.LIGHT[s]
	var top: Color = light[0]
	var foot: Color = light[1]
	ci.draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [top, top, foot, foot])
	var c := Vector2(r.get_center().x, r.end.y)
	match s:
		"dawn":
			ci.draw_arc(c, 7.0, PI, TAU, 16, Color("ffb869"), 14.0, true)
			for a: float in [-0.5, -0.25, -0.75]:
				ci.draw_line(c + Vector2.from_angle(PI * a) * 18.0, c + Vector2.from_angle(PI * a) * 25.0, Color("f2a24f"), 2.5, true)
		"day":
			ci.draw_circle(r.get_center(), 9.0, Color("ffd45e"))
			for i in 8:
				ci.draw_line(r.get_center() + Vector2.from_angle(TAU * i / 8.0) * 11.5, r.get_center() + Vector2.from_angle(TAU * i / 8.0) * 14.5, Color("f0b93a"), 2.0, true)
		"evening":
			ci.draw_arc(c, 7.0, PI, TAU, 16, Color("f08a63"), 14.0, true)
			for y: float in [5.0, 11.0]:
				ci.draw_line(Vector2(r.position.x + 8.0, r.position.y + y), Vector2(r.end.x - 20.0 - y, r.position.y + y), Color(UiTheme.PEARL, 0.7), 2.0, true)
		"night":
			ci.draw_circle(r.get_center(), 9.0, Color("eef2fb"))
			ci.draw_circle(r.get_center() + Vector2(4.5, -2.5), 7.6, top.lerp(foot, 0.5))
			for p: Vector2 in [Vector2(0.18, 0.3), Vector2(0.8, 0.62), Vector2(0.86, 0.2)]:
				ci.draw_circle(r.position + r.size * p, 1.3, UiTheme.PEARL)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), light[2])


func _weather(r: Rect2, kind: String) -> void:
	if kind == "clear":
		return
	var c := r.position + Vector2(16.0, 11.0)
	if kind in ["cloud", "rain"]:
		for p: Array in [[-6.0, 2.0, 5.0], [0.0, -1.0, 7.0], [7.0, 2.0, 5.0]]:
			draw_circle(c + Vector2(p[0], p[1]), p[2], UiTheme.PEARL)
		draw_line(c + Vector2(-7, 5), c + Vector2(8, 5), UiTheme.PEARL, 5.0, true)
	if kind == "rain":
		for x: float in [-6.0, 0.0, 6.0]:
			draw_line(c + Vector2(x, 9), c + Vector2(x - 3, 16), Color("4c86b8"), 2.5, true)
	elif kind == "fog":
		for y: float in [0.0, 6.0, 12.0]:
			draw_line(Vector2(r.position.x + 5.0, c.y + y - 2.0), Vector2(r.end.x - 5.0, c.y + y - 2.0), Color(UiTheme.PEARL, 0.85), 3.5, true)
	elif kind == "gale":
		for y: float in [-3.0, 4.0, 11.0]:
			draw_line(c + Vector2(-9, y), c + Vector2(9, y), UiTheme.PEARL, 2.5, true)
			draw_arc(c + Vector2(9, y - 3.0), 3.0, -PI * 0.5, PI * 0.5, 8, UiTheme.PEARL, 2.5, true)
