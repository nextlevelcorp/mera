class_name Instrument
extends Control
## The look of a fishing control (owner, 2026-11-20: "the fishing buttons are
## still not good"; pastel since 2026-12-22, docs/design/sedef.md). It only
## draws: the control it sits in keeps every input and rule. Each kind has the
## shape of the motion it asks for: the cast dial fills clockwise with power,
## the reel shows its speed scale and a turning crank, the drag lever has
## detents and a coral last fifth, the pull well has the steer arrows, and a
## glyph is the small sign on a secondary key. State is shown by
## shape and position as well as colour (PRD F8, F18).

enum Kind { DIAL, REEL, LEVER, WELL, GLYPH }

const TICKS_DIAL := 48
const BEST_RELEASE := 0.9   ## the top band of the power swing, as in FishingScreen.power_at

var kind: Kind
var caption := ""
var value := 0.0       ## dial: cast power 0..1; reel: speed 0..1; lever: drag 0..1
var spin := 0.0        ## reel: crank angle (radians)
var steer := 0.0       ## well: -1..1 while pressed
var lifted := 0.0      ## well: 0..1, how high the rod is in its stroke
var flat := false      ## well: a run has pulled the rod flat, let go
var pressed := false
var alert := false     ## dial: a take is on, strike now
var glyph := ""        ## GLYPH: the sign's name (_draw_glyph)
var tint := Color(0, 0, 0, 0)   ## GLYPH: the disc behind the sign (clear: none)
var readout := ""      ## lever: the setting in words, on the knob
var thumb_y := -1.0    ## reel: where the thumb is, in the control's pixels (-1: none)


func _init(instrument_kind: Kind, text: String = "") -> void:
	kind = instrument_kind
	caption = text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	match kind:
		Kind.DIAL:
			_draw_dial()
		Kind.REEL:
			_draw_reel()
		Kind.LEVER:
			_draw_lever()
		Kind.WELL:
			_draw_well()
		Kind.GLYPH:
			_draw_glyph(size * 0.5, minf(size.x, size.y) * 0.5)


## The radius of the dial's face inside a w x h control, leaving room for
## its outer ring and ticks. Pure, for the tests.
static func dial_radius(w: float, h: float) -> float:
	return maxf(minf(w, h) * 0.5 - 20.0, 8.0)


## How far round the dial the power arc reaches (radians from the top).
static func power_sweep(power: float) -> float:
	return TAU * clampf(power, 0.0, 1.0)


func _draw_dial() -> void:
	var c := size * 0.5
	var r := dial_radius(size.x, size.y)
	var face := UiTheme.CORAL if alert else UiTheme.APRICOT
	# A pearl plate, and on it the shell: a face that sinks when pressed.
	draw_circle(c + Vector2(0, 4), r + 19.0, Color(UiTheme.INK, 0.16))
	draw_circle(c, r + 19.0, UiTheme.LINE)
	draw_circle(c, r + 17.0, UiTheme.PEARL)
	if pressed:
		c.y += 3.0
	draw_circle(c + Vector2(0, 0 if pressed else 4), r - 2.0, face.darkened(0.16))
	draw_circle(c, r - 2.0, face)
	# The ribs of a scallop, from its hinge at the bottom.
	var hinge := c + Vector2(0, r * 0.98)
	for i in 13:
		var dir := Vector2.from_angle(-PI * 0.5 + deg_to_rad(-72.0 + 12.0 * i))
		var reach := -2.0 * (hinge - c).dot(dir) - 6.0   # to the far side of the face
		if reach > r * 0.3:
			draw_line(hinge + dir * r * 0.24, hinge + dir * reach, Color(UiTheme.PEARL, 0.42), 2.0, true)
	# The ring: ticks, a major every fourth, and the best-release band.
	c.y = size.y * 0.5
	var ring := r + 8.0
	draw_arc(c, ring, 0.0, TAU, 72, UiTheme.MIST, 11.0, true)
	draw_arc(c, ring, -PI * 0.5 + TAU * BEST_RELEASE, PI * 1.5, 24, UiTheme.SEA_GLASS, 11.0, true)
	for i in TICKS_DIAL / 4:
		var a := -PI * 0.5 + TAU * float(i) * 4.0 / TICKS_DIAL
		draw_line(c + Vector2.from_angle(a) * (ring - 5.0), c + Vector2.from_angle(a) * (ring + 5.0), UiTheme.LINE, 2.0, true)
	if value > 0.0:
		var sweep := power_sweep(value)
		var steps := maxi(int(48.0 * value), 1)
		for i in steps:
			var t := float(i) / float(steps)
			draw_arc(c, ring, -PI * 0.5 + sweep * t - 0.01, -PI * 0.5 + sweep * (t + 1.0 / steps), 4, power_colour(value * t), 9.0, true)
		var end := c + Vector2.from_angle(-PI * 0.5 + sweep) * ring
		draw_circle(end, 10.0, UiTheme.INK)
		draw_circle(end, 6.0, UiTheme.PEARL)
	_caption(c + Vector2(0, 0 if pressed else -3), caption, int(r * 0.36), UiTheme.INK)


## The power ring's colour as it fills: sea glass, butter, apricot, coral.
static func power_colour(power: float) -> Color:
	var stops: Array[Color] = [UiTheme.SEA_GLASS, UiTheme.BUTTER, UiTheme.APRICOT, UiTheme.CORAL]
	var at := clampf(power, 0.0, 1.0) * float(stops.size() - 1)
	var i := mini(int(at), stops.size() - 2)
	return stops[i].lerp(stops[i + 1], at - float(i)).darkened(0.08)


func _draw_reel() -> void:
	var body := Rect2(Vector2(10, 10), size - Vector2(20, 20))
	_card(body, 22.0)
	var c := Vector2(size.x * 0.56, size.y * 0.56)
	var r := minf(size.x * 0.34, size.y * 0.28)
	# Speed scale on the left: up is faster, as the thumb moves.
	var x := body.position.x + 20.0
	var top := body.position.y + 56.0
	var bottom := body.end.y - 24.0
	for i in 11:
		var y := lerpf(bottom, top, float(i) / 10.0)
		draw_line(Vector2(x, y), Vector2(x + (18.0 if i % 5 == 0 else 10.0), y), UiTheme.LINE.darkened(0.2), 2.5, true)
	if thumb_y >= 0.0:
		var ty := clampf(thumb_y, top, bottom)
		draw_line(Vector2(x - 4, ty), Vector2(x + 28, ty), UiTheme.INK, 6.0, true)
	# The crank: a wheel that turns at the reel's speed.
	draw_circle(c, r, UiTheme.SKY.lerp(UiTheme.PEARL, 0.35))
	draw_arc(c, r, 0.0, TAU, 48, UiTheme.SKY.darkened(0.18), 2.5, true)
	for i in 16:
		var a := spin + TAU * float(i) / 16.0
		draw_line(c + Vector2.from_angle(a) * (r - 11.0), c + Vector2.from_angle(a) * (r - 4.0), UiTheme.SKY.darkened(0.25), 2.0, true)
	var knob := c + Vector2.from_angle(spin) * (r - 26.0)
	draw_line(c, knob, UiTheme.INK, 8.0, true)
	draw_circle(c, 12.0, UiTheme.INK)
	draw_circle(c, 4.0, UiTheme.PEARL)
	draw_circle(knob + Vector2(0, 3), 18.0, Color(UiTheme.INK, 0.25))
	draw_circle(knob, 18.0, UiTheme.APRICOT_EDGE)
	draw_circle(knob, 16.0, UiTheme.APRICOT if not pressed else UiTheme.APRICOT.lightened(0.3))
	_caption(Vector2(size.x * 0.5, body.position.y + 26.0), caption, 22, UiTheme.INK)


func _draw_lever() -> void:
	_card(Rect2(Vector2(4, 4), size - Vector2(8, 8)), 22.0)
	var track := Rect2(Vector2(size.x * 0.5 - 9.0, 52.0), Vector2(18.0, size.y - 74.0))
	var top := track.position.y + 18.0
	var bottom := track.end.y - 18.0
	# The track, its last fifth in coral, and detents beside it.
	var groove := StyleBoxFlat.new()
	groove.bg_color = UiTheme.MIST
	groove.border_color = UiTheme.LINE
	groove.set_border_width_all(2)
	groove.set_corner_radius_all(9)
	draw_style_box(groove, track)
	draw_rect(Rect2(Vector2(track.position.x + 4.0, top), Vector2(track.size.x - 8.0, (bottom - top) * 0.2)), UiTheme.CORAL)
	for i in 11:
		var y := lerpf(bottom, top, float(i) / 10.0)
		var col := UiTheme.CORAL.darkened(0.15) if i >= 8 else UiTheme.LINE.darkened(0.2)
		draw_line(Vector2(track.end.x + 6.0, y), Vector2(track.end.x + (20.0 if i % 5 == 0 else 13.0), y), col, 2.5, true)
	# The knob carries the setting, so the number is where the thumb looks.
	var ky := lerpf(bottom, top, clampf(value, 0.0, 1.0))
	var knob := StyleBoxFlat.new()
	knob.bg_color = UiTheme.APRICOT
	knob.border_color = UiTheme.APRICOT_EDGE
	knob.set_border_width_all(2)
	knob.border_width_bottom = 4
	knob.set_corner_radius_all(12)
	knob.anti_aliasing = true
	draw_style_box(knob, Rect2(Vector2(size.x * 0.5 - 42.0, ky - 19.0), Vector2(84.0, 38.0)))
	_caption(Vector2(size.x * 0.5, ky - 1.0), readout, 19, UiTheme.INK)
	_caption(Vector2(size.x * 0.5, 28.0), caption, 22, UiTheme.INK)


func _draw_well() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 6.0
	draw_circle(c + Vector2(0, 4), r, Color(UiTheme.INK, 0.16))
	draw_circle(c, r, UiTheme.LINE)
	draw_circle(c, r - 2.0, UiTheme.PEARL)
	# Rings on the water.
	for k in range(1, 5):
		var ring := r - 16.0 * k
		draw_arc(c, ring, 0.0, TAU, 48, Color(UiTheme.SKY.darkened(0.1), 0.35 + 0.15 * k), 2.5, true)
	# The stroke: the rim fills from the bottom as the rod goes up; full, it is time to lower it.
	if lifted > 0.01:
		draw_arc(c, r - 5.0, PI * (0.5 - lifted), PI * (0.5 + lifted), 48, UiTheme.APRICOT_EDGE if lifted >= 0.99 else UiTheme.SKY.darkened(0.3), 7.0, true)
	if flat:
		draw_arc(c, r - 6.0, 0.0, TAU, 48, Color(UiTheme.CORAL_INK, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.018)), 10.0, true)
	var hub := c + Vector2(steer * r * 0.45, 0.0)
	draw_circle(hub, r * 0.27, UiTheme.SKY.darkened(0.15) if pressed else UiTheme.SKY)
	# Steer arrows at the two outer thirds (FightController.steer_from_pad).
	for side: float in [-1.0, 1.0]:
		var tip := c + Vector2(side * (r - 14.0), 0.0)
		var lit := pressed and signf(steer) == side
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 20.0, -14.0), tip + Vector2(-side * 20.0, 14.0)]), UiTheme.INK if lit else UiTheme.APRICOT_EDGE)
	_caption(c + Vector2(0, r * 0.56), caption, 24, UiTheme.INK)


## The sign of a secondary key: ink lines on a disc in the key's own tint.
func _draw_glyph(c: Vector2, r: float) -> void:
	var g := UiTheme.INK
	if tint.a > 0.0:
		draw_circle(c, r, tint.darkened(0.12))
		draw_circle(c, r - 2.0, tint)
	var s := r * 0.44
	match glyph:
		"back":
			draw_line(c + Vector2(s, 0), c - Vector2(s, 0), g, 3.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.2, -s * 0.8), c - Vector2(s, 0), c + Vector2(-s * 0.2, s * 0.8)]), g, 3.0, true)
		"close":
			s = 11.0
			draw_line(c - Vector2(s, s), c + Vector2(s, s), g, 3.0, true)
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), g, 3.0, true)
		"rig":
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), g, 3.0, true)
			draw_circle(c + Vector2(-s * 0.45, s * 0.45), s * 0.38, g)
		"log":
			draw_rect(Rect2(c - Vector2(s * 0.8, s), Vector2(s * 1.6, s * 2.0)), g, false, 2.5)
			for dy: float in [-0.45, 0.0, 0.45]:
				draw_line(c + Vector2(-s * 0.45, s * dy), c + Vector2(s * 0.45, s * dy), g, 2.0)
		"fish":
			# A fish under the surface.
			draw_arc(c + Vector2(0, s * 1.15), s * 1.05, PI * 1.2, PI * 1.8, 14, g, 3.0, true)
			draw_arc(c + Vector2(0, -s * 0.45), s * 1.05, PI * 0.2, PI * 0.8, 14, g, 3.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.7, s * 0.35), c + Vector2(s * 1.2, -s * 0.15), c + Vector2(s * 1.2, s * 0.85)]), g)
			draw_circle(c + Vector2(-s * 0.4, s * 0.25), s * 0.13, g)
			draw_line(c + Vector2(-s * 1.1, -s * 0.85), c + Vector2(s * 1.1, -s * 0.85), g, 2.5, true)
		"album":
			# Two pages open, a fish on the right one.
			draw_polyline(PackedVector2Array([c + Vector2(0, s * 0.85), c + Vector2(-s * 1.1, s * 0.6), c + Vector2(-s * 1.1, -s * 0.85), c + Vector2(0, -s * 0.6), c + Vector2(s * 1.1, -s * 0.85), c + Vector2(s * 1.1, s * 0.6), c + Vector2(0, s * 0.85), c + Vector2(0, -s * 0.6)]), g, 2.5, true)
			draw_circle(c + Vector2(s * 0.62, 0), s * 0.22, g)
			draw_line(c + Vector2(s * 0.62, 0), c + Vector2(s * 0.28, 0), g, 2.5, true)
		"bag":
			draw_rect(Rect2(c + Vector2(-s * 0.95, -s * 0.35), Vector2(s * 1.9, s * 1.3)), g, false, 2.5)
			draw_arc(c + Vector2(0, -s * 0.35), s * 0.5, PI, TAU, 14, g, 2.5, true)
			draw_line(c + Vector2(-s * 0.95, s * 0.15), c + Vector2(s * 0.95, s * 0.15), g, 2.0)
		"map":
			# A pin.
			draw_arc(c + Vector2(0, -s * 0.3), s * 0.65, PI * 0.85, PI * 2.15, 20, g, 3.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.58, 0), c + Vector2(0, s), c + Vector2(s * 0.58, 0)]), g, 3.0, true)
			draw_circle(c + Vector2(0, -s * 0.3), s * 0.2, g)
		"walk":
			# Two footprints, one ahead of the other.
			for f: Array in [[-0.45, 0.35], [0.45, -0.4]]:
				var at := c + Vector2(s * float(f[0]), s * float(f[1]))
				draw_circle(at + Vector2(0, -s * 0.2), s * 0.34, g)
				draw_circle(at + Vector2(0, s * 0.42), s * 0.22, g)
		"boat":
			draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.25), c + Vector2(-s * 0.6, s * 0.8), c + Vector2(s * 0.6, s * 0.8), c + Vector2(s, s * 0.25), c + Vector2(-s, s * 0.25)]), g, 3.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.7, s * 0.02), c + Vector2(0, s * 0.02)]), g)
		"anchor":
			draw_arc(c + Vector2(0, -s * 0.75), s * 0.22, 0.0, TAU, 14, g, 2.5, true)
			draw_line(c + Vector2(0, -s * 0.5), c + Vector2(0, s), g, 3.0, true)
			draw_arc(c + Vector2(0, s * 0.1), s * 0.85, PI * 0.1, PI * 0.9, 18, g, 3.0, true)
		"sun":
			draw_circle(c, s * 0.45, g)
			for i in 8:
				var a := TAU * float(i) / 8.0
				draw_line(c + Vector2.from_angle(a) * s * 0.7, c + Vector2.from_angle(a) * s * 1.05, g, 2.5, true)
		"reel_in":
			draw_arc(c, s, 0.0, TAU, 32, g, 3.0, true)
			draw_circle(c, s * 0.3, g)
		"speed":
			for dx: float in [-0.9, 0.1]:
				var o := c + Vector2(s * dx, 0)
				draw_colored_polygon(PackedVector2Array([o + Vector2(0, -s * 0.8), o + Vector2(s * 0.85, 0), o + Vector2(0, s * 0.8)]), g)
		"hook":
			draw_arc(c + Vector2(0, s * 0.25), s * 0.5, 0.0, PI, 16, g, 3.0, true)
			draw_line(c + Vector2(s * 0.5, s * 0.25), c + Vector2(s * 0.5, -s * 0.9), g, 3.0, true)
			draw_line(c + Vector2(-s * 0.5, s * 0.25), c + Vector2(-s * 0.5, -s * 0.15), g, 3.0, true)
		"drift":
			# Two waves and the way the current goes.
			for dy: float in [-0.35, 0.35]:
				var pts := PackedVector2Array()
				for j in 9:
					var t := float(j) / 8.0
					pts.append(c + Vector2(s * (-1.0 + 2.0 * t), s * dy + s * 0.22 * sin(t * TAU)))
				draw_polyline(pts, g, 2.5, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.75, -s * 0.95), c + Vector2(s * 1.1, -s * 0.7), c + Vector2(s * 0.75, -s * 0.45)]), g)
		"look":
			# An eye.
			for up: float in [-1.0, 1.0]:
				draw_arc(c + Vector2(0, s * 0.75 * up), s * 1.3, -PI * 0.5 * up - 0.92, -PI * 0.5 * up + 0.92, 16, g, 2.5, true)
			draw_circle(c, s * 0.32, g)
		"clock":
			draw_arc(c, s, 0.0, TAU, 32, g, 2.5, true)
			draw_line(c, c + Vector2(0, -s * 0.7), g, 3.0, true)
			draw_line(c, c + Vector2(s * 0.5, 0), g, 3.0, true)
		"hut":
			draw_polyline(PackedVector2Array([c + Vector2(-s * 1.1, -s * 0.05), c + Vector2(0, -s), c + Vector2(s * 1.1, -s * 0.05)]), g, 3.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.75, -s * 0.2), c + Vector2(-s * 0.75, s * 0.9), c + Vector2(s * 0.75, s * 0.9), c + Vector2(s * 0.75, -s * 0.2)]), g, 3.0, true)
			draw_rect(Rect2(c + Vector2(-s * 0.24, s * 0.2), Vector2(s * 0.48, s * 0.7)), g)
		"year":
			# A page of the calendar with its day marked.
			draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.7), Vector2(s * 1.8, s * 1.6)), g, false, 2.5)
			draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.7), Vector2(s * 1.8, s * 0.5)), g)
			for dx: float in [-0.45, 0.45]:
				draw_line(c + Vector2(s * dx, -s * 1.05), c + Vector2(s * dx, -s * 0.6), g, 3.0, true)
			draw_circle(c + Vector2(s * 0.35, s * 0.42), s * 0.2, g)
		"cup":
			draw_arc(c + Vector2(0, -s * 0.75), s * 0.7, 0.0, PI, 18, g, 3.0, true)
			draw_line(c + Vector2(-s * 0.8, -s * 0.8), c + Vector2(s * 0.8, -s * 0.8), g, 3.0, true)
			for side: float in [-1.0, 1.0]:
				draw_arc(c + Vector2(s * 0.75 * side, -s * 0.5), s * 0.28, -PI * 0.5 if side > 0.0 else PI * 0.5, PI * 0.5 if side > 0.0 else PI * 1.5, 10, g, 2.5, true)
			draw_line(c + Vector2(0, -s * 0.05), c + Vector2(0, s * 0.8), g, 3.0, true)
			draw_line(c + Vector2(-s * 0.55, s * 0.85), c + Vector2(s * 0.55, s * 0.85), g, 3.5, true)
		"settings":
			draw_arc(c, s * 0.55, 0.0, TAU, 24, g, 3.0, true)
			for i in 6:
				var a := TAU * float(i) / 6.0
				draw_line(c + Vector2.from_angle(a) * s * 0.7, c + Vector2.from_angle(a) * s * 1.05, g, 3.0, true)


## Gives a key its glyph on a disc in the key's own tint: before the word in
## a row, or above it in a square tile.
static func dress(key: Button, glyph_name: String, own_tint: Color, tile: bool) -> Button:
	key.theme_type_variation = UiTheme.HUD_TILE if tile else UiTheme.HUD_KEY
	if not tile:
		key.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var g := Instrument.new(Kind.GLYPH)
	g.glyph = glyph_name
	g.tint = own_tint
	g.set_anchors_preset(Control.PRESET_CENTER_TOP if tile else Control.PRESET_CENTER_LEFT)
	g.offset_left = -21.0 if tile else 11.0
	g.offset_right = 21.0 if tile else 51.0
	g.offset_top = 10.0 if tile else -21.0
	g.offset_bottom = 52.0 if tile else 19.0
	key.add_child(g)
	return key


## A key of the title's dock (UiTheme.DOCK): the glyph on a large disc over
## its word.
static func dock(key: Button, glyph_name: String, own_tint: Color) -> Button:
	key.theme_type_variation = UiTheme.DOCK
	key.custom_minimum_size = Vector2(112, UiTheme.DOCK_DISC + 42.0)
	key.add_theme_font_size_override("font_size", 20)
	var g := Instrument.new(Kind.GLYPH)
	g.glyph = glyph_name
	g.tint = own_tint
	g.set_anchors_preset(Control.PRESET_CENTER_TOP)
	g.offset_left = -UiTheme.DOCK_DISC * 0.5
	g.offset_right = UiTheme.DOCK_DISC * 0.5
	g.offset_top = 6.0
	g.offset_bottom = 6.0 + UiTheme.DOCK_DISC
	key.add_child(g)
	return key


## The key that leaves a full screen, top left.
static func back_key(on_press: Callable) -> Button:
	var b := Button.new()
	b.text = TranslationServer.translate("PROTO_BACK")
	b.add_theme_font_size_override("font_size", 20)
	b.position = Vector2(16, 16)
	b.custom_minimum_size = Vector2(104, 96)
	b.pressed.connect(on_press)
	return dress(b, "back", UiTheme.MIST, true)


## The card an instrument is set in.
func _card(rect: Rect2, radius: float) -> void:
	var b := UiTheme.panel_box()
	b.set_corner_radius_all(int(radius))
	b.bg_color = Color(UiTheme.PEARL, 0.95)
	b.shadow_size = 6
	b.shadow_offset = Vector2(0, 3)
	if pressed:
		b.border_color = UiTheme.SKY.darkened(0.2)
	draw_style_box(b, rect)


func _caption(centre: Vector2, text: String, font_size: int, color: Color) -> void:
	if text == "":
		return
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, centre + Vector2(-w * 0.5, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
