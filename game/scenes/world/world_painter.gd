class_name WorldPainter
extends RefCounted
## Pixel-art drawing of the top-down world's objects (owner, 2026-11-18:
## Stardew Valley style, and it must be clear this is a real place). A
## three-quarter view: things are drawn upwards from the line where they meet
## the ground, so what stands further down the screen covers what is behind
## it. All sizes are in metres, snapped to whole pixels (16 px per metre),
## so the art stays crisp when the camera scales it up. Buildings and street
## furniture are design fills placed for recognition (the Galata Tower, the
## New Mosque, the Spice Bazaar, the T1 tram, the ferries), not survey data.

const PX := 16.0
const TEXT_SCALE := 3
const INK := Color(0.16, 0.11, 0.13)
const STONE := Color(0.86, 0.82, 0.72)
const LEAD := Color(0.5, 0.55, 0.6)
const GLASS := Color(0.22, 0.3, 0.4)
## A lit window: brighter than white, so it still glows under the night tint
## (the canvas modulate multiplies it down).
const LIT_WINDOW := Color(1.9, 1.5, 0.8)
const CAR_COLOURS: Array[Color] = [Color(0.85, 0.2, 0.18), Color(0.95, 0.95, 0.92), Color(0.2, 0.3, 0.55), Color(0.95, 0.78, 0.15), Color(0.3, 0.3, 0.32), Color(0.6, 0.65, 0.7)]


## A rectangle in metres, snapped to the pixel grid.
static func box(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	var a := Vector2(roundf(x * PX), roundf(y * PX))
	var b := Vector2(roundf((x + w) * PX), roundf((y + h) * PX))
	ci.draw_rect(Rect2(a, b - a), c)


## A rectangle with a one-pixel outline.
static func block(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	box(ci, x, y, w, h, INK)
	var a := Vector2(roundf(x * PX) + 1.0, roundf(y * PX) + 1.0)
	var b := Vector2(roundf((x + w) * PX) - 1.0, roundf((y + h) * PX) - 1.0)
	ci.draw_rect(Rect2(a, b - a), c)


static func px_line(ci: CanvasItem, a_m: Vector2, b_m: Vector2, c: Color) -> void:
	ci.draw_line((a_m * PX).round() + Vector2(0.5, 0.5), (b_m * PX).round() + Vector2(0.5, 0.5), c, 1.0)


## Text on a sign, size in art pixels. The glyphs are drawn at screen
## resolution (TEXT_SCALE times larger, then scaled down), so signs stay
## readable when the camera magnifies the art.
static func label(ci: CanvasItem, centre_m: Vector2, text: String, size: int, c: Color) -> void:
	var font := ThemeDB.fallback_font
	var big := size * TEXT_SCALE
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x / TEXT_SCALE
	var at := (centre_m * PX).round() + Vector2(-roundf(w * 0.5), roundf(size * 0.35))
	ci.draw_set_transform(at, 0.0, Vector2.ONE / TEXT_SCALE)
	ci.draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## How wide a board is for its words, in metres: never less than least.
static func board_width(text: String, least: float) -> float:
	return maxf(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9 * TEXT_SCALE).x / TEXT_SCALE / PX + 0.6, least)


## A soft dark oval where something stands.
static func shadow(ci: CanvasItem, foot_m: Vector2, w_m: float) -> void:
	var c := Color(0.05, 0.05, 0.12, 0.3)
	box(ci, foot_m.x - w_m * 0.5, foot_m.y - 0.12, w_m, 0.2, c)
	box(ci, foot_m.x - w_m * 0.35, foot_m.y - 0.18, w_m * 0.7, 0.32, c)


const SHADE := Color(0.05, 0.07, 0.20, 0.24)
## Looks that lie low or stand in the water: they throw no long shadow.
const LOW_LOOKS := ["armour_blocks", "moored_boats", "wind_rose", "lido", "gozzi", "sea_wall", "cliff", "lava_cliff", "ore_loader", "sea_fort", "fort_national", "oak_posts", "palm_islet"]
## Volcanic ground (2026-12-24): black sand, basalt, its boulders and the
## red-brown rock of a lava cliff. Design fills after the Canary Islands.
const BLACK_SAND := Color(0.27, 0.26, 0.29)
const BASALT := Color(0.38, 0.36, 0.37)
const BASALT_LIT := Color(0.60, 0.58, 0.61)
const LAVA := Color(0.50, 0.38, 0.32)


## The shadow of a wall w wide and h high whose foot is at (x, foot_y): sun is
## where the shadow of one metre of height falls.
static func cast_box(ci: CanvasItem, x: float, w: float, foot_y: float, h: float, sun: Vector2) -> void:
	var a := (Vector2(x, foot_y) * PX).round()
	var b := (Vector2(x + w, foot_y) * PX).round()
	var off := (sun * h * PX).round()
	ci.draw_colored_polygon(PackedVector2Array([a, b, b + off, a + off]), SHADE)


## The shadow of something round at height h: a treetop, a lamp's head.
static func cast_crown(ci: CanvasItem, foot_m: Vector2, rx: float, ry: float, h: float, sun: Vector2) -> void:
	var c := (foot_m + sun * h) * PX
	var pts := PackedVector2Array()
	for i in 14:
		pts.append((c + Vector2.from_angle(TAU * i / 14.0) * Vector2(rx, ry) * PX).round())
	ci.draw_colored_polygon(pts, SHADE)


## A person's own outline laid on the ground.
static func cast_person(ci: CanvasItem, frames: Array[ImageTexture], foot_m: Vector2, facing: Vector2, phase: float, moving: bool, sun: Vector2) -> void:
	var tex := frames[figure_frame(facing, phase, moving)]
	var size := tex.get_size()
	ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), -sun, (foot_m * PX).round()))
	ci.draw_texture(tex, Vector2(-floorf(size.x / 2.0), 1.0 - size.y), SHADE)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The stone edge where a square ends over the water: a pale coping, and the
## quay's own face below it, wet and green at the foot.
static func quay(ci: CanvasItem, area: WorldArea) -> void:
	for r: Dictionary in area.rects:
		if not r["kind"] in ["plaza", "walkway"]:
			continue
		var rect: Rect2 = r["rect"]
		var from := -1.0
		var x := rect.position.x
		while x <= rect.end.x:
			var wet := x < rect.end.x and area.ground_at(Vector2(x + 0.25, rect.end.y + 0.4)) == "water"
			if wet and from < 0.0:
				from = x
			elif not wet and from >= 0.0:
				box(ci, from, rect.end.y - 0.38, x - from, 0.38, Color(0.86, 0.83, 0.77))
				box(ci, from, rect.end.y - 0.38, x - from, 0.0625, Color(0.60, 0.57, 0.53))
				for j in range(ceili(from), ceili(x)):
					box(ci, j, rect.end.y - 0.32, 0.0625, 0.32, Color(0.68, 0.65, 0.60))
				quay_face(ci, from, x - from, rect.end.y)
				from = -1.0
			x += 0.5


static func quay_face(ci: CanvasItem, x: float, w: float, y: float) -> void:
	box(ci, x, y, w, 0.86, Color(0.47, 0.45, 0.45))
	box(ci, x, y, w, 0.0625, Color(0.97, 0.94, 0.88))
	box(ci, x, y + 0.0625, w, 0.125, Color(0.30, 0.29, 0.31))
	box(ci, x, y + 0.44, w, 0.0625, Color(0.36, 0.34, 0.35))
	for i in int(w / 0.5) + 1:
		var at := x + i * 0.5
		if at < x + w - 0.0625:
			box(ci, at, y + (0.1875 if i % 2 == 0 else 0.5), 0.0625, 0.25, Color(0.36, 0.34, 0.35))
	box(ci, x, y + 0.64, w, 0.22, Color(0.24, 0.33, 0.29))
	for i in int(w / 0.375):
		if (i * 7) % 5 < 2:
			box(ci, x + i * 0.375, y + 0.56, 0.25, 0.08, Color(0.30, 0.42, 0.30))


## A lamp's light on the water: a column of short bars that tremble.
static func lamp_on_water(ci: CanvasItem, at_m: Vector2, t: float, strength: float) -> void:
	for i in 16:
		var k := i / 16.0
		var sway := sin(t * 1.7 + i * 1.9) * (0.10 + 0.35 * k)
		var w := (0.9 - 0.45 * k) * (0.65 + 0.35 * sin(t * 2.3 + i * 2.7))
		# Brighter than white, so it glows under the slot's tint.
		box(ci, at_m.x + sway - w * 0.5, at_m.y + 1.0 + i * 0.3, w, 0.125, Color(1.9, 1.45, 0.75, strength * 0.65 * (1.0 - k)))


# --------------------------------------------------------------- road layer

## Lane lines, the tram tracks in the middle, kerbs and zebra crossings.
static func road(ci: CanvasItem, rect: Rect2, crossings: Array[Rect2], area: WorldArea) -> void:
	var kerb := Color(0.62, 0.6, 0.56)
	var along_x := area.road_axis == "x"
	if along_x:
		box(ci, rect.position.x, rect.position.y, rect.size.x, 0.25, kerb)
		box(ci, rect.position.x, rect.end.y - 0.25, rect.size.x, 0.25, kerb)
	else:
		box(ci, rect.position.x, rect.position.y, 0.25, rect.size.y, kerb)
		box(ci, rect.end.x - 0.25, rect.position.y, 0.25, rect.size.y, kerb)
	if area.trams:
		# The tram's own strip, raised and set off by kerbs.
		box(ci, 27.4, rect.position.y, 5.2, rect.size.y, Color(0.36, 0.34, 0.33))
		box(ci, 27.4, rect.position.y, 0.2, rect.size.y, kerb)
		box(ci, 32.4, rect.position.y, 0.2, rect.size.y, kerb)
		for x: float in Crowd.TRAM_TRACKS_X:
			for side in [-0.72, 0.72]:
				box(ci, x + side - 0.06, rect.position.y, 0.12, rect.size.y, Color(0.66, 0.66, 0.68))
			var y := rect.position.y
			while y < rect.end.y:
				box(ci, x - 0.95, y, 1.9, 0.18, Color(0.28, 0.25, 0.23))
				y += 0.75
	# Dashed lines between neighbouring lanes (not across the tram strip).
	for i in range(1, area.car_lanes.size()):
		var a := area.car_lanes[i - 1].x
		var b := area.car_lanes[i].x
		if absf(b - a) > 5.0:
			continue
		var mid := (a + b) * 0.5
		if along_x:
			var x := rect.position.x
			while x < rect.end.x:
				box(ci, x, mid - 0.06, 1.5, 0.12, Color(0.92, 0.92, 0.88))
				x += 3.5
		else:
			var y := rect.position.y
			while y < rect.end.y:
				box(ci, mid - 0.06, y, 0.12, 1.5, Color(0.92, 0.92, 0.88))
				y += 3.5
	for c: Rect2 in crossings:
		box(ci, c.position.x, c.position.y, c.size.x, c.size.y, Color(0.3, 0.3, 0.33))
		if c.size.x >= c.size.y:
			var x := c.position.x + 0.3
			while x < c.end.x - 0.3:
				box(ci, x, c.position.y + 0.15, 0.5, c.size.y - 0.3, Color(0.92, 0.92, 0.88))
				x += 1.0
		else:
			var y := c.position.y + 0.3
			while y < c.end.y - 0.3:
				box(ci, c.position.x + 0.15, y, c.size.x - 0.3, 0.5, Color(0.92, 0.92, 0.88))
				y += 1.0


## The stone edge of a pier or mole over the water: a coping on every side,
## its face dark and wet below it.
static func pier_edge(ci: CanvasItem, r: Rect2) -> void:
	var coping := Color(0.72, 0.7, 0.66)
	box(ci, r.position.x, r.position.y, 0.3, r.size.y, coping)
	box(ci, r.end.x - 0.3, r.position.y, 0.3, r.size.y, coping)
	box(ci, r.position.x, r.end.y - 0.3, r.size.x, 0.3, coping)
	quay_face(ci, r.position.x, r.size.x, r.end.y)


## The broken edge of a rocky point: boulders down its sides and along its
## end, straddling the line so the ground does not end square, each with a
## little foam where it meets the water. Back to front, so nearer stones
## cover those behind.
static func rock_edge(ci: CanvasItem, r: Rect2, seed_value: int, tint: Color = Color.WHITE) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var y := r.position.y + 1.5
	while y < r.end.y - 0.4:
		for side: float in [r.position.x, r.end.x]:
			_boulder(ci, Vector2(side + rng.randf_range(-0.15, 0.15), y), rng.randi(), tint)
		y += rng.randf_range(0.6, 0.9)
	var x := r.position.x + 0.2
	while x < r.end.x:
		_boulder(ci, Vector2(x, r.end.y + rng.randf_range(-0.1, 0.1)), rng.randi(), tint)
		x += rng.randf_range(0.9, 1.3)


## One boulder (PixelArt.boulder) centred on a point of the edge, foam at its foot.
static func _boulder(ci: CanvasItem, at: Vector2, variant: int, tint: Color) -> void:
	var tex := PixelArt.boulder(variant)
	var s := tex.get_size() / PX
	box(ci, at.x - s.x * 0.4, at.y + s.y * 0.5 - 0.1, s.x * 0.8, 0.14, Color(0.95, 0.97, 1.0, 0.6))
	ci.draw_texture(tex, ((at - s * 0.5) * PX).round(), tint)


## The railing along the water: posts every metre and a green handrail.
static func rail(ci: CanvasItem, from_m: Vector2, to_m: Vector2) -> void:
	var y := from_m.y
	while y <= to_m.y:
		box(ci, from_m.x - 0.08, y - 0.7, 0.16, 0.7, Color(0.12, 0.2, 0.18))
		y += 1.0
	box(ci, from_m.x - 0.12, from_m.y - 0.85, 0.24, to_m.y - from_m.y + 0.2, Color(0.2, 0.36, 0.3))
	box(ci, from_m.x - 0.12, from_m.y - 0.85, 0.08, to_m.y - from_m.y + 0.2, Color(0.36, 0.55, 0.46))


## A fishing marker: a rope ring on the deck and a bobbing float above.
static func marker(ci: CanvasItem, pos_m: Vector2, facing: String, active: bool, t: float) -> void:
	var c := Color(1.0, 0.85, 0.3, 1.0 if active else 0.7)
	var dx := 1.0 if facing == "E" else -1.0
	for i in 12:
		var a := TAU * i / 12.0
		box(ci, pos_m.x + cos(a) * 0.7 - 0.06, pos_m.y + sin(a) * 0.4 - 0.06, 0.12, 0.12, c)
	var bob := roundf(sin(t * 3.0) * 2.0) / PX
	var at := pos_m + Vector2(dx * 1.6, -0.6 + bob)
	box(ci, at.x - 0.19, at.y - 0.25, 0.38, 0.25, Color(0.9, 0.2, 0.15))
	box(ci, at.x - 0.19, at.y, 0.38, 0.19, Color(0.95, 0.95, 0.92))
	box(ci, at.x - 0.03, at.y - 0.5, 0.06, 0.25, INK)


## Over someone with a story to tell: a small speech bubble with three dots.
static func story_mark(ci: CanvasItem, foot_m: Vector2, t: float) -> void:
	var at := foot_m + Vector2(0.55, -2.75 + roundf(sin(t * 2.4) * 1.6) / PX)
	box(ci, at.x - 0.56, at.y - 0.31, 1.12, 0.62, INK)
	box(ci, at.x - 0.5, at.y - 0.37, 1.0, 0.74, INK)
	box(ci, at.x - 0.31, at.y + 0.31, 0.19, 0.19, INK)
	box(ci, at.x - 0.5, at.y - 0.31, 1.0, 0.62, Color("fbfcfd"))
	for i in 3:
		var lit := int(t * 3.0) % 4 > i
		box(ci, at.x - 0.31 + i * 0.25, at.y - 0.06, 0.125, 0.125, Color("ad3d2d") if lit else Color("b9c7d1"))


## The sign over someone with something to ask (a yellow mark), or whose
## fish the angler is carrying (green, a tick).
static func quest_mark(ci: CanvasItem, foot_m: Vector2, ready: bool, t: float) -> void:
	var at := foot_m + Vector2(0.0, -2.9 + roundf(sin(t * 2.4) * 1.6) / PX)
	var face := Color("7fcfb2") if ready else Color("ffd98a")
	box(ci, at.x - 0.38, at.y - 0.5, 0.76, 1.0, INK)
	box(ci, at.x - 0.31, at.y - 0.44, 0.62, 0.88, face)
	if ready:
		for s: Vector2 in [Vector2(-0.19, 0.0), Vector2(-0.06, 0.125), Vector2(0.06, 0.0), Vector2(0.19, -0.125)]:
			box(ci, at.x + s.x - 0.06, at.y + s.y - 0.06, 0.125, 0.19, INK)
	else:
		box(ci, at.x - 0.06, at.y - 0.31, 0.125, 0.37, INK)
		box(ci, at.x - 0.06, at.y + 0.17, 0.125, 0.125, INK)


# ------------------------------------------------------------------ actors

## Which of a figure's frames shows them facing and stepping so.
static func figure_frame(facing: Vector2, phase: float, moving: bool) -> int:
	var dir := PixelArt.Dir.DOWN
	if absf(facing.x) > absf(facing.y):
		dir = PixelArt.Dir.RIGHT if facing.x > 0.0 else PixelArt.Dir.LEFT
	elif facing.y < 0.0:
		dir = PixelArt.Dir.UP
	var frame := 0
	if moving:
		frame = 1 + int(fposmod(phase, 4.0) * 0.25 * PixelArt.FIGURE_STEPS)
	return dir * (PixelArt.FIGURE_STEPS + 1) + frame


## A person sprite standing with their feet at foot_m.
static func person(ci: CanvasItem, frames: Array[ImageTexture], foot_m: Vector2, facing: Vector2, phase: float, moving: bool) -> void:
	shadow(ci, foot_m, 0.75)
	var tex := frames[figure_frame(facing, phase, moving)]
	var size := tex.get_size()
	var at := (foot_m * PX).round() - Vector2(floorf(size.x / 2.0), size.y - 1.0)
	ci.draw_texture(tex, at)


## Leaves and scraps carried across what is seen (view, metres) by a gale:
## each one hops along at its own pace, the wind's way (dir -1 or 1 across).
static func blown_leaves(ci: CanvasItem, view: Rect2, dir: float, t: float) -> void:
	const TINTS: Array[Color] = [Color("b9853f"), Color("8f9a4b"), Color("c25b36"), Color("e8e2d2")]
	for i in 26:
		var r := fposmod(sin(i * 91.7) * 43758.5, 1.0)
		var wide := view.size.x + 4.0
		var gone := t * (6.0 + 5.0 * r) + i * 7.3
		var x := fposmod(gone * dir, wide) + view.position.x - 2.0
		var y := view.position.y + fposmod(r * 97.0 + floorf(gone / wide) * 3.7, 1.0) * view.size.y
		var hop := absf(sin(t * (3.0 + 2.0 * r) + i)) * (0.5 + 0.9 * r)
		shadow(ci, Vector2(x, y), 0.3)
		var flat := fposmod(t * 6.0 + i, 2.0) < 1.0
		var c := TINTS[i % TINTS.size()]
		box(ci, x, y - hop, 0.3125 if flat else 0.1875, 0.125 if flat else 0.25, c)
		box(ci, x + 0.0625, y - hop, 0.125, 0.0625, c.lightened(0.3))


const UMBRELLAS: Array[Color] = [Color("e8625a"), Color("f2b84b"), Color("4d8fc9"), Color("5aa67c"), Color("8a6bb8"), Color("3b4a63")]


## An open umbrella over someone whose feet are at foot_m: a dome in two tones
## with its scalloped edge and the tip on top, in art pixels.
static func umbrella(ci: CanvasItem, foot_m: Vector2, which: int, phase: float, moving: bool) -> void:
	var colour := UMBRELLAS[absi(which) % UMBRELLAS.size()]
	var at := (foot_m * PX).round() + Vector2(0, -25 - (1 if moving and fposmod(phase, 2.0) < 1.0 else 0))
	const HALF: Array[int] = [2, 5, 7, 9, 10, 11, 11]
	ci.draw_rect(Rect2(at + Vector2(0, -2), Vector2(1, 11)), Color(0.24, 0.2, 0.2))
	ci.draw_rect(Rect2(at + Vector2(0, -11), Vector2(1, 2)), INK)
	for i in HALF.size():
		var y := float(i - 9)
		var h := float(HALF[i])
		ci.draw_rect(Rect2(at + Vector2(-h - 1, y), Vector2(h * 2 + 3, 1)), INK)
		ci.draw_rect(Rect2(at + Vector2(-h, y), Vector2(h * 2 + 1, 1)), colour)
		ci.draw_rect(Rect2(at + Vector2(-h, y), Vector2(roundf(h * 0.55), 1)), colour.lightened(0.22))
		ci.draw_rect(Rect2(at + Vector2(roundf(h * 0.55), y), Vector2(h - roundf(h * 0.55) + 1, 1)), colour.darkened(0.16))
	for i in 4:
		ci.draw_rect(Rect2(at + Vector2(-11 + i * 6, -2), Vector2(5, 1)), colour.darkened(0.28))


## An angler at the rail: the rod held out over the water, the line down to
## it, and a bucket beside them.
static func rod_out(ci: CanvasItem, foot_m: Vector2, facing: String, t: float) -> void:
	var dx := 1.0 if facing == "E" else -1.0
	var hand := foot_m + Vector2(dx * 0.35, -0.75)
	var sway := sin(t * 0.9 + foot_m.y) * 0.08
	var tip := foot_m + Vector2(dx * 2.6, -2.3 + sway)
	px_line(ci, hand, tip, Color(0.1, 0.09, 0.08))
	px_line(ci, hand + Vector2(0, 1.0 / PX), hand.lerp(tip, 0.3) + Vector2(0, 1.0 / PX), Color(0.45, 0.3, 0.18))
	px_line(ci, tip, foot_m + Vector2(dx * 3.0, 0.4), Color(0.9, 0.92, 0.95, 0.55))
	block(ci, foot_m.x - dx * 0.7 - 0.22, foot_m.y - 0.4, 0.44, 0.44, Color(0.3, 0.55, 0.75))


## A shopping kiosk, back half: wall and shelves behind the vendor.
static func kiosk_back(ci: CanvasItem, pos_m: Vector2, fish: bool) -> void:
	var x := pos_m.x - 2.4
	var y := pos_m.y - 1.2
	if not fish:
		# Rods for sale leaning against the side.
		for i in 4:
			px_line(ci, Vector2(x + 4.9 + i * 0.12, y + 1.0), Vector2(x + 5.2 + i * 0.25, y - 3.2), Color(0.15, 0.13, 0.12))
	block(ci, x + 0.1, y - 2.4, 4.6, 2.5, Color(0.5, 0.38, 0.28))
	for i in 3:
		box(ci, x + 0.3, y - 2.0 + i * 0.6, 4.2, 0.1, Color(0.36, 0.26, 0.2))
		for j in 7:
			var c: Color = Color(0.75, 0.8, 0.85) if fish else [Color(0.9, 0.5, 0.1), Color(0.2, 0.6, 0.3), Color(0.8, 0.2, 0.3), Color(0.3, 0.4, 0.8)][(i + j) % 4]
			box(ci, x + 0.45 + j * 0.58, y - 2.3 + i * 0.6, 0.32, 0.28, c)


## A shopping kiosk, front half: the counter with goods, the posts, the
## striped awning and the name board.
static func kiosk_front(ci: CanvasItem, pos_m: Vector2, fish: bool, name: String) -> void:
	var x := pos_m.x - 2.4
	var front := pos_m.y + 1.2
	shadow(ci, Vector2(pos_m.x, front), 5.0)
	# Counter top and front.
	block(ci, x, front - 2.0, 4.8, 1.0, Color(0.62, 0.48, 0.34))
	block(ci, x, front - 1.05, 4.8, 1.05, Color(0.5, 0.36, 0.25))
	for i in 4:
		box(ci, x + 0.3 + i * 1.15, front - 0.85, 0.06, 0.7, Color(0.4, 0.28, 0.2))
	if fish:
		box(ci, x + 0.2, front - 1.9, 4.4, 0.75, Color(0.85, 0.92, 0.96))
		for i in 6:
			var fx := x + 0.4 + i * 0.7
			box(ci, fx, front - 1.7 + (i % 2) * 0.25, 0.5, 0.18, Color(0.55, 0.62, 0.7))
			box(ci, fx + 0.5, front - 1.72 + (i % 2) * 0.25, 0.1, 0.22, Color(0.4, 0.46, 0.52))
	else:
		for i in 5:
			box(ci, x + 0.35 + i * 0.9, front - 1.6, 0.3, 0.35, [Color(0.9, 0.5, 0.1), Color(0.2, 0.6, 0.3), Color(0.8, 0.2, 0.3)][i % 3])
	# Posts and the striped awning above the vendor.
	box(ci, x, front - 4.6, 0.18, 2.7, INK)
	box(ci, x + 4.62, front - 4.6, 0.18, 2.7, INK)
	var stripe := Color(0.78, 0.2, 0.18) if fish else Color(0.15, 0.4, 0.62)
	box(ci, x - 0.3, front - 5.3, 5.4, 0.85, INK)
	for i in 9:
		box(ci, x - 0.24 + i * 0.6, front - 5.24, 0.6, 0.73, stripe if i % 2 == 0 else Color(0.95, 0.93, 0.88))
	for i in 9:
		box(ci, x - 0.24 + i * 0.6 + 0.1, front - 4.51, 0.4, 0.14, stripe if i % 2 == 0 else Color(0.95, 0.93, 0.88))
	var board := board_width(name, 3.6)
	block(ci, pos_m.x - board * 0.5, front - 6.1, board, 0.8, Color(0.96, 0.92, 0.8))
	label(ci, Vector2(pos_m.x, front - 5.7), name, 9, INK)


## A street lamp: a dark green post with two lanterns.
static func lamp(ci: CanvasItem, base_m: Vector2, lit: bool) -> void:
	shadow(ci, base_m, 0.5)
	box(ci, base_m.x - 0.18, base_m.y - 0.3, 0.36, 0.3, Color(0.12, 0.18, 0.16))
	box(ci, base_m.x - 0.08, base_m.y - 3.6, 0.16, 3.4, Color(0.14, 0.22, 0.2))
	box(ci, base_m.x - 0.7, base_m.y - 3.65, 1.4, 0.1, Color(0.14, 0.22, 0.2))
	var glass := Color(1.0, 0.86, 0.5) if lit else Color(0.82, 0.84, 0.8)
	for side in [-0.6, 0.6]:
		block(ci, base_m.x + side - 0.2, base_m.y - 3.55, 0.4, 0.5, glass)
		box(ci, base_m.x + side - 0.25, base_m.y - 3.7, 0.5, 0.12, Color(0.14, 0.22, 0.2))


## A simit cart: red, with a glass case of sesame rings, and its seller.
static func simit_cart(ci: CanvasItem, base_m: Vector2) -> void:
	shadow(ci, base_m + Vector2(0, 0.0), 1.8)
	box(ci, base_m.x - 0.75, base_m.y - 0.35, 0.3, 0.35, INK)
	box(ci, base_m.x + 0.45, base_m.y - 0.35, 0.3, 0.35, INK)
	block(ci, base_m.x - 0.9, base_m.y - 1.2, 1.8, 0.9, Color(0.8, 0.15, 0.12))
	block(ci, base_m.x - 0.85, base_m.y - 2.1, 1.7, 0.95, Color(0.8, 0.9, 0.92))
	for i in 3:
		for j in 2:
			var at := Vector2(base_m.x - 0.6 + i * 0.5, base_m.y - 1.95 + j * 0.42)
			box(ci, at.x, at.y, 0.32, 0.28, Color(0.72, 0.45, 0.2))
			box(ci, at.x + 0.1, at.y + 0.08, 0.12, 0.12, Color(0.8, 0.9, 0.92))
	box(ci, base_m.x - 0.95, base_m.y - 2.3, 1.9, 0.22, Color(0.8, 0.15, 0.12))


## A pigeon (StreetLife.birds): pecking on the ground, or beating up with
## its shadow left below.
static func pigeon(ci: CanvasItem, b: Dictionary, t: float) -> void:
	var at: Vector2 = b["pos"]
	var f := 1.0 if b["right"] else -1.0
	var body := Color(0.56, 0.58, 0.65)
	var h: float = b["height"]
	box(ci, at.x - 0.16, at.y - 0.03, 0.32, 0.08, Color(SHADE, 0.24 / (1.0 + h * 0.5)))
	if b["air"]:
		at.y -= h
		var up := fposmod(t * 9.0 + at.x, 1.0) < 0.5
		box(ci, at.x - 0.16, at.y - 0.2, 0.32, 0.14, body)
		box(ci, at.x + f * 0.2 - 0.06, at.y - 0.26, 0.13, 0.13, Color(0.34, 0.40, 0.46))
		for side: float in [-1.0, 1.0]:
			box(ci, at.x + side * 0.24 - 0.13, at.y - (0.38 if up else 0.08), 0.26, 0.13, body.lightened(0.25))
		return
	var peck := 0.125 if fposmod(t * 1.5 + at.x * 3.7, 1.0) < 0.25 else 0.0
	box(ci, at.x - 0.16, at.y - 0.22, 0.32, 0.19, body)
	box(ci, at.x - f * 0.22 - 0.07, at.y - 0.17, 0.14, 0.07, body.darkened(0.3))
	box(ci, at.x - 0.07, at.y - 0.17, 0.14, 0.07, body.darkened(0.18))
	box(ci, at.x + f * 0.16 - 0.06, at.y - 0.31 + peck, 0.13, 0.13, Color(0.30, 0.44, 0.44))
	box(ci, at.x + f * 0.25 - 0.03, at.y - 0.26 + peck, 0.06, 0.06, Color(0.92, 0.6, 0.4))


## A cat (StreetLife.cats): sitting or walking, a heart over it when stroked.
static func cat(ci: CanvasItem, c: Dictionary, t: float) -> void:
	var pose := "sit"
	if c["walking"]:
		pose = "walk_a" if fposmod(float(c["phase"]), 2.0) < 1.0 else "walk_b"
	var tex := PixelArt.cat(int(c["coat"]), pose)
	var at := ((c["pos"] as Vector2) * PX).round()
	shadow(ci, c["pos"], 0.6)
	ci.draw_set_transform(at, 0.0, Vector2(1.0 if c["right"] else -1.0, 1.0))
	ci.draw_texture(tex, Vector2(-floorf(tex.get_width() * 0.5), 1.0 - tex.get_height()))
	ci.draw_set_transform(Vector2.ZERO)
	if c["heart_s"] > 0.0:
		var rise := 1.8 - float(c["heart_s"])
		heart(ci, (c["pos"] as Vector2) + Vector2(0.10 * sin(t * 5.0), -1.0 - rise * 0.35), minf(float(c["heart_s"]) * 2.0, 1.0))


static func heart(ci: CanvasItem, at: Vector2, alpha: float) -> void:
	var c := Color(0.96, 0.38, 0.42, alpha)
	box(ci, at.x - 0.25, at.y - 0.18, 0.19, 0.19, c)
	box(ci, at.x + 0.06, at.y - 0.18, 0.19, 0.19, c)
	box(ci, at.x - 0.25, at.y - 0.06, 0.5, 0.13, c)
	box(ci, at.x - 0.13, at.y + 0.07, 0.26, 0.07, c)
	box(ci, at.x - 0.06, at.y + 0.13, 0.12, 0.07, c)
	box(ci, at.x - 0.19, at.y - 0.12, 0.07, 0.07, Color(1.0, 0.8, 0.8, alpha))


## A fish that clears the water and falls back, with rings where it does.
static func leap(ci: CanvasItem, l: Dictionary) -> void:
	var f := 1.0 if l["right"] else -1.0
	var a: Vector2 = l["pos"]
	var u: float = l["t"]
	for end: Array in [[a - Vector2(f * 0.8, 0), u], [a + Vector2(f * 0.8, 0), u - 1.0]]:
		var age: float = end[1]
		if age > 0.0 and age < 1.0:
			var r := 0.25 + 0.75 * age
			var c := Color(0.92, 0.98, 1.0, 0.8 * (1.0 - age))
			box(ci, end[0].x - r, end[0].y, r * 0.6, 0.0625, c)
			box(ci, end[0].x + r * 0.4, end[0].y, r * 0.6, 0.0625, c)
			box(ci, end[0].x - r * 0.6, end[0].y - r * 0.35, r * 1.2, 0.0625, c)
			box(ci, end[0].x - r * 0.6, end[0].y + r * 0.35, r * 1.2, 0.0625, c)
			for i in 3:   # drops
				box(ci, end[0].x + (i - 1) * 0.3 * (0.5 + age), end[0].y - 0.9 * sin(PI * minf(age * 1.6, 1.0)) * (0.6 + 0.3 * (i % 2)), 0.0625, 0.0625, c)
	if u >= 1.0:
		return
	var at := a + Vector2(f * lerpf(-0.8, 0.8, u), -1.1 * sin(PI * u))
	var rise := cos(PI * u) * 0.16
	box(ci, at.x - 0.22, at.y - 0.02, 0.44, 0.16, Color(0.80, 0.87, 0.92))
	box(ci, at.x - 0.22, at.y - 0.08, 0.40, 0.07, Color(0.30, 0.42, 0.52))
	box(ci, at.x + f * 0.26 - 0.06, at.y - 0.03 - rise, 0.13, 0.13, Color(0.42, 0.55, 0.64))
	box(ci, at.x - f * 0.32 - 0.07, at.y - 0.10 + rise, 0.14, 0.24, Color(0.42, 0.55, 0.64))


static func foot_print(ci: CanvasItem, p: Dictionary, life_s: float) -> void:
	var at: Vector2 = p["pos"]
	var size := Vector2(0.125, 0.25) if p["along"] else Vector2(0.25, 0.125)
	box(ci, at.x - size.x * 0.5, at.y - size.y * 0.5, size.x, size.y, Color(0.45, 0.34, 0.18, 0.42 * (1.0 - float(p["t"]) / life_s)))


## Something the sea left (ShoreFinds), with a glint that catches the eye.
static func find(ci: CanvasItem, at: Vector2, kind: String, t: float) -> void:
	shadow(ci, at + Vector2(0, 0.08), 0.4)
	match kind:
		"sea_glass":
			block(ci, at.x - 0.2, at.y - 0.22, 0.4, 0.3, Color(0.42, 0.80, 0.68))
			box(ci, at.x - 0.12, at.y - 0.15, 0.13, 0.07, Color(0.85, 1.0, 0.95))
		"shell":
			block(ci, at.x - 0.22, at.y - 0.25, 0.44, 0.31, Color(0.97, 0.82, 0.74))
			for i in 3:
				box(ci, at.x - 0.13 + i * 0.125, at.y - 0.18, 0.0625, 0.19, Color(0.85, 0.60, 0.54))
		"float":
			block(ci, at.x - 0.16, at.y - 0.32, 0.32, 0.38, Color(0.97, 0.96, 0.92))
			box(ci, at.x - 0.1, at.y - 0.26, 0.2, 0.13, Color(0.90, 0.28, 0.24))
			box(ci, at.x - 0.03, at.y - 0.5, 0.0625, 0.19, INK)
		"coin":
			block(ci, at.x - 0.17, at.y - 0.26, 0.34, 0.32, Color(0.96, 0.78, 0.30))
			box(ci, at.x - 0.06, at.y - 0.18, 0.0625, 0.16, Color(1.0, 0.95, 0.7))
		"bottle":
			block(ci, at.x - 0.3, at.y - 0.22, 0.44, 0.28, Color(0.55, 0.78, 0.72))
			block(ci, at.x + 0.12, at.y - 0.16, 0.19, 0.16, Color(0.72, 0.52, 0.32))
			box(ci, at.x - 0.18, at.y - 0.14, 0.25, 0.13, Color(0.98, 0.95, 0.84))
	var s := sin(t * 2.4 + at.x)
	if s > 0.0:
		var r := roundf(s * 4.0) / PX
		var c := Color(1.6, 1.55, 1.3, 0.95)
		var g := at + Vector2(0.24, -0.42)
		box(ci, g.x - r, g.y - 0.03, r * 2.0, 0.0625, c)
		box(ci, g.x - 0.03, g.y - r, 0.0625, r * 2.0, c)


## A gull overhead, flapping, and its shadow on the ground below.
static func gull(ci: CanvasItem, at_m: Vector2, t: float, height_m: float) -> void:
	box(ci, at_m.x - 0.3, at_m.y + height_m, 0.6, 0.12, Color(0.05, 0.05, 0.12, 0.2))
	var up := fmod(t * 2.2, 1.0) < 0.5
	var w := Color(0.97, 0.97, 0.95)
	box(ci, at_m.x - 0.18, at_m.y - 0.06, 0.36, 0.18, w)
	box(ci, at_m.x - 0.62, at_m.y - (0.18 if up else -0.06), 0.45, 0.1, w)
	box(ci, at_m.x + 0.17, at_m.y - (0.18 if up else -0.06), 0.45, 0.1, w)
	box(ci, at_m.x - 0.62, at_m.y - (0.18 if up else -0.06), 0.1, 0.1, Color(0.2, 0.2, 0.22))
	box(ci, at_m.x + 0.52, at_m.y - (0.18 if up else -0.06), 0.1, 0.1, Color(0.2, 0.2, 0.22))
	box(ci, at_m.x + 0.12, at_m.y - 0.02, 0.1, 0.06, Color(0.95, 0.75, 0.2))


# ---------------------------------------------------------------- vehicles

## A T1 tram from above: two white cars with the red band, front at y.
static func tram(ci: CanvasItem, x: float, front_y: float, dir: float) -> void:
	var length := Crowd.TRAM_LENGTH_M
	var top := front_y if dir < 0.0 else front_y - length
	block(ci, x - 1.25, top, 2.5, length, Color(0.93, 0.93, 0.92))
	box(ci, x - 1.1, top + 0.3, 0.22, length - 0.6, Color(0.82, 0.12, 0.14))
	box(ci, x + 0.88, top + 0.3, 0.22, length - 0.6, Color(0.82, 0.12, 0.14))
	var y := top + 1.2
	while y < top + length - 1.5:
		box(ci, x - 0.85, y, 1.7, 0.9, Color(0.78, 0.8, 0.82))
		y += 2.4
	box(ci, x - 1.25, top + length * 0.5 - 0.1, 2.5, 0.2, INK)
	px_line(ci, Vector2(x - 0.6, top + length * 0.25), Vector2(x + 0.5, top + length * 0.25 - 0.9), INK)
	px_line(ci, Vector2(x - 0.6, top + length * 0.75), Vector2(x + 0.5, top + length * 0.75 - 0.9), INK)
	var nose := top + length - 1.0 if dir > 0.0 else top
	box(ci, x - 1.0, nose + 0.15, 2.0, 0.7, GLASS)


static func car(ci: CanvasItem, x: float, y: float, dir: float, colour: int) -> void:
	var c := CAR_COLOURS[colour % CAR_COLOURS.size()]
	var top := y - 2.1
	shadow(ci, Vector2(x + 0.2, y + 2.1), 1.9)
	block(ci, x - 0.9, top, 1.8, 4.2, c)
	box(ci, x - 0.7, top + (2.6 if dir > 0.0 else 0.6), 1.4, 0.8, GLASS)
	box(ci, x - 0.7, top + (0.5 if dir > 0.0 else 3.0), 1.4, 0.55, GLASS.lightened(0.15))
	box(ci, x - 0.7, top + 1.4, 1.4, 1.0, c.darkened(0.12))
	var lights := Color(1.0, 0.95, 0.75) if dir > 0.0 else Color(0.9, 0.2, 0.15)
	box(ci, x - 0.75, top + 3.95, 0.3, 0.15, lights)
	box(ci, x + 0.45, top + 3.95, 0.3, 0.15, lights)


## A car seen from the side, driving along x (a waterfront road): body,
## cabin with its windows, wheels, and the lights at its front or back.
static func car_side(ci: CanvasItem, x: float, y: float, dir: float, colour: int) -> void:
	var c := CAR_COLOURS[colour % CAR_COLOURS.size()]
	shadow(ci, Vector2(x, y + 0.5), 4.0)
	block(ci, x - 2.1, y - 1.1, 4.2, 1.1, c)
	block(ci, x - 1.3 + dir * 0.2, y - 1.9, 2.4, 0.85, c.darkened(0.08))
	box(ci, x - 1.1 + dir * 0.2, y - 1.75, 0.95, 0.6, GLASS)
	box(ci, x + 0.05 + dir * 0.2, y - 1.75, 0.95, 0.6, GLASS.lightened(0.15))
	for wx: float in [x - 1.3, x + 1.3]:
		box(ci, wx - 0.4, y - 0.35, 0.8, 0.5, INK)
	box(ci, x + dir * 2.0 - 0.1, y - 0.9, 0.2, 0.3, Color(1.0, 0.95, 0.75))
	box(ci, x - dir * 2.0 - 0.1, y - 0.9, 0.2, 0.3, Color(0.9, 0.2, 0.15))


## A city ferry: white hull, cream upper deck, black funnel; foam in its wake.
static func ferry(ci: CanvasItem, x: float, y: float, dir: float, t: float) -> void:
	for i in 10:
		var wx := x - dir * (8.0 + i * 1.3)
		var spread := 0.6 + i * 0.25
		var a := 0.7 - i * 0.06
		box(ci, wx, y - spread, 0.8, 0.2, Color(0.92, 0.96, 1.0, a))
		box(ci, wx, y + spread, 0.8, 0.2, Color(0.92, 0.96, 1.0, a))
	box(ci, x - 7.5, y - 2.0, 15.0, 4.6, Color(0.0, 0.05, 0.1, 0.25))
	block(ci, x - 7.0, y - 2.2, 14.0, 4.4, Color(0.96, 0.96, 0.94))
	box(ci, x + dir * 7.0 - 0.5, y - 1.4, 1.0, 2.8, Color(0.96, 0.96, 0.94))
	block(ci, x - 5.0, y - 1.7, 10.0, 3.0, Color(0.92, 0.88, 0.76))
	var wx := x - 4.6
	while wx < x + 4.4:
		box(ci, wx, y + 1.0, 0.5, 0.25, GLASS)
		box(ci, wx, y - 1.5, 0.5, 0.25, GLASS)
		wx += 0.9
	block(ci, x - dir * 1.5 - 0.6, y - 0.9, 1.2, 1.2, Color(0.12, 0.12, 0.12))
	box(ci, x - dir * 1.5 - 0.45, y - 0.75, 0.9, 0.25, Color(0.95, 0.75, 0.2))
	var puff := fmod(t * 0.7, 1.0)
	box(ci, x - dir * (1.5 + puff * 3.0) - 0.3, y - 1.4 - puff * 1.2, 0.6, 0.5, Color(0.8, 0.8, 0.82, 0.5 * (1.0 - puff)))


## The sky over a street: paler towards the roofs, with a few flat clouds
## that drift by.
static func sky(ci: CanvasItem, x0: float, x1: float, top_m: float, y_m: float, t: float, grey: float) -> void:
	var dull := Color(0.74, 0.77, 0.80)
	for band in 5:
		var y := lerpf(top_m, y_m, band / 5.0)
		box(ci, x0, y, x1 - x0, (y_m - top_m) / 5.0 + 0.1, Color(0.58, 0.78, 0.92).lerp(Color(0.80, 0.89, 0.92), band / 4.0).lerp(dull, grey))
	for i in 7:
		var w := 4.0 + float((i * 5) % 4) * 1.3
		var x := x0 + fposmod(i * 17.3 + t * (0.16 + 0.05 * (i % 3)), x1 - x0 + w) - w
		var y := top_m + 1.6 + float((i * 3) % 5) * 0.75
		for part: Array in [[0.0, 0.0, 1.0, 0.45, 0.0], [0.14, -0.45, 0.62, 0.5, 0.35], [0.34, -0.85, 0.28, 0.45, 0.5]]:
			var left := maxf(x + w * float(part[0]), x0)
			var right := minf(x + w * (float(part[0]) + float(part[2])), x1)
			if right > left:
				box(ci, left, y + float(part[1]), right - left, part[3], Color(0.90, 0.95, 0.98).lerp(Color.WHITE, part[4]).lerp(dull.darkened(0.06), grey))


# --------------------------------------------------------------- buildings

## The city beyond the end of the area: sky and the far houses on the hill,
## from the top of the drawing down to the line y_m.
static func far_city(ci: CanvasItem, x0: float, x1: float, top_m: float, y_m: float, seed_value: int, t: float, grey := 0.0) -> void:
	sky(ci, x0, x1, top_m, y_m, t, grey)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var x := x0
	while x < x1:
		var w := rng.randf_range(2.0, 4.0)
		var h := rng.randf_range(2.5, 5.5)
		var c := Color(0.62, 0.66, 0.74).lerp(Color(0.74, 0.7, 0.7), rng.randf())
		box(ci, x, y_m - h, minf(w, x1 - x), h, c)
		box(ci, x, y_m - h, minf(w, x1 - x), 0.3, c.darkened(0.12))
		var wy := y_m - h + 0.8
		while wy < y_m - 0.5:
			var wx := x + 0.4
			while wx < minf(x + w, x1) - 0.4:
				box(ci, wx, wy, 0.25, 0.3, c.darkened(0.2))
				wx += 0.7
			wy += 0.9
		x += w


## Mountains behind a village (2026-12-22): sky, two pale ranges and the green
## foothills in front of them, down to the line y_m.
static func far_mountains(ci: CanvasItem, x0: float, x1: float, top_m: float, y_m: float, seed_value: int, t: float, grey := 0.0) -> void:
	sky(ci, x0, x1, top_m, y_m, t, grey)
	var phase := float(seed_value % 100)
	for layer in 3:
		var c: Color = [Color(0.68, 0.75, 0.84), Color(0.58, 0.66, 0.72), Color(0.5, 0.58, 0.44)][layer]
		var high: float = [5.6, 4.0, 1.9][layer]
		var rough: float = [1.5, 1.1, 0.5][layer]
		var x := x0
		while x < x1:
			var k := x * (0.11 + 0.05 * layer) + phase + layer * 7.0
			var h := high + rough * (sin(k) + 0.45 * sin(k * 2.7 + 1.0) + 0.2 * sin(k * 7.1))
			box(ci, x, y_m - h, 0.25, h, c)
			box(ci, x, y_m - h, 0.25, 0.2, c.lightened(0.18))
			x += 0.25


## The green hills of a warm, wet island behind a village (2026-12-24): sky,
## a pale range and two wooded ones, rounded, down to the line y_m.
static func far_hills(ci: CanvasItem, x0: float, x1: float, top_m: float, y_m: float, seed_value: int, t: float, grey := 0.0) -> void:
	sky(ci, x0, x1, top_m, y_m, t, grey)
	var phase := float(seed_value % 100)
	for layer in 3:
		var c: Color = [Color(0.55, 0.72, 0.74), Color(0.38, 0.60, 0.46), Color(0.27, 0.50, 0.31)][layer]
		var high: float = [6.2, 4.5, 2.4][layer]
		var rough: float = [1.9, 1.3, 0.7][layer]
		var x := x0
		while x < x1:
			var k := x * (0.075 + 0.035 * layer) + phase + layer * 5.0
			var h := high + rough * (absf(sin(k)) * 1.5 - 0.6 + 0.25 * sin(k * 2.3 + 1.0))
			if layer == 2:
				h += 0.25 * absf(sin(x * 2.1 + phase)) + 0.125 * float(int(x * 4.0) % 3)   # the crowns of trees
			box(ci, x, y_m - h, 0.25, h, c)
			box(ci, x, y_m - h, 0.25, 0.25, c.lightened(0.16))
			if layer > 0 and int(x * 4.0 + layer) % 5 < 2:
				box(ci, x, y_m - h * (0.35 + 0.4 * absf(sin(k * 3.1))), 0.25, 0.25, c.darkened(0.10))
			x += 0.25


## A row of Karaköy waterfront houses on a footprint, facades facing the
## bridge, shops on the ground floor. Each house is told apart by its seed:
## tiled roofs with chimneys and a dish, shutters or flower boxes, a balcony
## on the wider ones, an air conditioner, striped awnings and a door
## (2026-12-18). lit: the windows glow at dusk and night, some of them.
static func house_row(ci: CanvasItem, footprint: Rect2, seed_value: int, sign_text: String, lit: bool = false, palette: Array[Color] = []) -> void:
	var colours: Array[Color] = [Color(0.86, 0.72, 0.5), Color(0.9, 0.78, 0.74), Color(0.93, 0.9, 0.8), Color(0.66, 0.78, 0.82), Color(0.8, 0.6, 0.45)]
	if not palette.is_empty():
		colours = palette
	var roof := Color(0.62, 0.3, 0.22)
	var front := footprint.end.y
	var x := footprint.position.x
	var i := seed_value
	while x < footprint.end.x - 0.5:
		var w := minf(4.0 + float(i % 3), footprint.end.x - x)
		var h := 4.6 + float(i % 2) * 0.8
		var c := colours[i % colours.size()]
		var top := front - h
		# Roof: rows of tiles, a chimney, now and then a satellite dish.
		block(ci, x, top - 1.2, w, 1.4, roof)
		for row in 3:
			box(ci, x + 0.06, top - 1.0 + row * 0.38, w - 0.12, 0.0625, roof.darkened(0.25))
		box(ci, x + 0.06, top - 0.4, w - 0.12, 0.2, roof.darkened(0.2))
		if i % 2 == 0:
			block(ci, x + w * 0.72, top - 1.85, 0.42, 0.8, Color(0.55, 0.32, 0.26))
			box(ci, x + w * 0.72 - 0.04, top - 1.9, 0.5, 0.12, Color(0.4, 0.4, 0.42))
		if i % 3 == 1:
			disc(ci, Vector2(x + w * 0.3, top - 1.05), 0.22, Color(0.85, 0.86, 0.88))
			box(ci, x + w * 0.3 - 0.03, top - 1.05, 0.06, 0.3, Color(0.45, 0.45, 0.48))
		# Facade, with a lighter band under the eaves and a plinth.
		block(ci, x, top, w, h, c)
		box(ci, x + 0.06, top + 0.06, w - 0.12, 0.15, c.lightened(0.15))
		box(ci, x + 0.06, front - 2.1, w - 0.12, 0.1, c.darkened(0.15))
		# Upper windows in two rows.
		var wx := x + 0.6
		var col := 0
		while wx < x + w - 0.9:
			for row in 2:
				var wy := top + 0.5 + row * 1.2
				var glow := lit and (hash(Vector3i(i, col, row)) % 5) < 3
				block(ci, wx, wy, 0.6, 0.85, LIT_WINDOW if glow else GLASS)
				if glow:
					box(ci, wx + 0.06, wy + 0.06, 0.48, 0.2, LIT_WINDOW.lightened(0.3))
				else:
					box(ci, wx + 0.06, wy + 0.06, 0.12, 0.12, GLASS.lightened(0.35))
					if (i + col) % 3 == 0:
						box(ci, wx + 0.06, wy + 0.06, 0.48, 0.12, Color(0.92, 0.9, 0.85))
				box(ci, wx - 0.08, wy + 0.83, 0.76, 0.1, c.darkened(0.25))
				if i % 3 == 0:
					# Green shutters, folded back.
					for sx: float in [-0.2, 0.62]:
						box(ci, wx + sx, wy, 0.18, 0.85, Color(0.24, 0.42, 0.32))
						box(ci, wx + sx + 0.06, wy + 0.1, 0.06, 0.65, Color(0.18, 0.32, 0.25))
				elif i % 3 == 2 and row == 0:
					# A flower box under the window.
					box(ci, wx - 0.04, wy + 0.92, 0.68, 0.16, Color(0.5, 0.32, 0.2))
					for f in 3:
						box(ci, wx + 0.04 + f * 0.2, wy + 0.84, 0.1, 0.1, Color(0.85, 0.25, 0.35) if f % 2 == 0 else Color(0.95, 0.75, 0.25))
			col += 1
			wx += 1.2
		if w >= 5.0:
			# A balcony along the lower row of windows.
			var by := top + 2.55
			box(ci, x + 0.4, by, w - 0.8, 0.12, Color(0.3, 0.3, 0.32))
			box(ci, x + 0.4, by - 0.45, w - 0.8, 0.06, INK)
			var bx := x + 0.45
			while bx < x + w - 0.45:
				box(ci, bx, by - 0.42, 0.04, 0.42, INK)
				bx += 0.2
		if i % 4 == 2:
			# An air conditioner beside a window.
			block(ci, x + w - 0.75, top + 1.85, 0.55, 0.4, Color(0.86, 0.86, 0.84))
			box(ci, x + w - 0.68, top + 1.95, 0.4, 0.04, Color(0.6, 0.6, 0.6))
			box(ci, x + w - 0.68, top + 2.05, 0.4, 0.04, Color(0.6, 0.6, 0.6))
		# Shop front with a door, and a striped awning.
		block(ci, x + 0.3, front - 1.6, w - 0.6, 1.6, Color(0.3, 0.26, 0.24))
		box(ci, x + 0.45, front - 1.45, w - 1.8, 0.9, LIT_WINDOW if lit else GLASS.lightened(0.2))
		box(ci, x + 0.5, front - 1.4, 0.3, 0.2, Color(1, 1, 1, 0.35))
		block(ci, x + w - 1.2, front - 1.45, 0.7, 1.45, Color(0.45, 0.3, 0.2))
		box(ci, x + w - 0.65, front - 0.8, 0.06, 0.12, Color(0.85, 0.75, 0.4))
		var aw := Color(0.2, 0.45, 0.35) if i % 2 == 0 else Color(0.75, 0.22, 0.2)
		box(ci, x + 0.2, front - 2.0, w - 0.4, 0.45, aw)
		var sx2 := x + 0.2
		while sx2 < x + w - 0.45:
			box(ci, sx2, front - 2.0, 0.22, 0.45, aw.lightened(0.45))
			sx2 += 0.44
		box(ci, x + 0.2, front - 1.6, w - 0.4, 0.06, aw.darkened(0.3))
		x += w
		i += 1
	if sign_text != "":
		var mid := Vector2(footprint.get_center().x, front - 2.6)
		var board := board_width(sign_text, 6.0)
		block(ci, mid.x - board * 0.5, mid.y - 0.45, board, 0.9, Color(0.1, 0.25, 0.5))
		label(ci, mid, sign_text, 9, Color(1, 1, 1))


## The Galata Tower: a round stone tower with a gallery and a conical cap.
static func galata_tower(ci: CanvasItem, base_m: Vector2) -> void:
	var w := 3.4
	var body := 6.0
	var x := base_m.x - w * 0.5
	var top := base_m.y - body
	block(ci, x, top, w, body, Color(0.78, 0.72, 0.6))
	# Rounded shading: light on the left, dark on the right.
	box(ci, x + 0.1, top + 0.1, 0.5, body - 0.2, Color(0.86, 0.8, 0.68))
	box(ci, x + w - 0.8, top + 0.1, 0.7, body - 0.2, Color(0.62, 0.56, 0.46))
	# Stone courses and small windows.
	for i in 5:
		box(ci, x + 0.1, top + 1.0 + i * 1.0, w - 0.2, 0.06, Color(0.66, 0.6, 0.5))
	for i in 2:
		block(ci, base_m.x - 0.2, top + 1.6 + i * 1.5, 0.4, 0.7, INK)
	# Gallery with arches.
	block(ci, x - 0.2, top - 0.9, w + 0.4, 1.0, Color(0.7, 0.64, 0.54))
	for i in 5:
		box(ci, x + 0.1 + i * 0.75, top - 0.7, 0.4, 0.6, INK)
	box(ci, x - 0.3, top + 0.05, w + 0.6, 0.15, Color(0.55, 0.5, 0.42))
	# The cone.
	var cone := 2.2
	for i in 12:
		var share := float(i) / 12.0
		var cw := (w + 0.3) * (1.0 - share)
		box(ci, base_m.x - cw * 0.5, top - 0.9 - (i + 1) * cone / 12.0, cw, cone / 12.0 + 0.02, Color(0.32, 0.36, 0.42).lerp(Color(0.42, 0.46, 0.52), 0.5 + 0.5 * sin(i)))
	box(ci, base_m.x - 0.05, top - 0.9 - cone - 0.6, 0.1, 0.6, Color(0.85, 0.7, 0.3))


## The New Mosque (Yeni Cami) at Eminönü: a stone hall, the great lead dome
## with half domes, and two minarets with balconies.
static func mosque(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var cx := footprint.get_center().x
	var wall := 3.6
	# Minarets behind the hall at both corners.
	for mx: float in [footprint.position.x + 0.8, footprint.end.x - 0.8]:
		block(ci, mx - 0.4, front - 13.5, 0.8, 13.5, STONE)
		box(ci, mx + 0.1, front - 13.4, 0.2, 13.3, STONE.darkened(0.12))
		for by: float in [front - 9.0, front - 11.4]:
			block(ci, mx - 0.65, by, 1.3, 0.35, STONE.darkened(0.08))
		for i in 6:
			var cw := 0.8 * (1.0 - float(i) / 6.0)
			box(ci, mx - cw * 0.5, front - 13.5 - (i + 1) * 0.3, cw, 0.32, LEAD)
		box(ci, mx - 0.04, front - 15.6, 0.08, 0.35, Color(0.85, 0.7, 0.3))
	# Domes, stepped as pixel art: two half domes, then the main one.
	for d: Array in [[cx - 4.6, 2.2], [cx + 4.6, 2.2], [cx, 4.2]]:
		var dx: float = d[0]
		var r: float = d[1]
		var base := front - wall - (0.6 if r > 3.0 else 0.0)
		box(ci, dx - r - 0.2, base - 0.5, 2.0 * r + 0.4, 0.6, STONE.darkened(0.06))
		var steps := int(r * 4.0)
		for i in steps:
			var h := float(i + 1) / steps
			var cw := 2.0 * r * sqrt(maxf(1.0 - h * h, 0.0))
			box(ci, dx - cw * 0.5, base - 0.5 - (i + 1) * r * 0.75 / steps, cw, r * 0.75 / steps + 0.03, LEAD.lightened(0.18 * (1.0 - h) if i % 3 != 0 else 0.0))
		box(ci, dx - r * 0.5, base - 0.5 - r * 0.45, r * 0.25, 0.12, LEAD.lightened(0.35))
		box(ci, dx - 0.04, base - 0.5 - r * 0.75 - 0.5, 0.08, 0.5, Color(0.85, 0.7, 0.3))
	# The hall: stone, a row of arched windows, the portico.
	block(ci, footprint.position.x + 1.4, front - wall, footprint.size.x - 2.8, wall, STONE)
	box(ci, footprint.position.x + 1.5, front - wall + 0.1, footprint.size.x - 3.0, 0.2, STONE.lightened(0.1))
	var x := footprint.position.x + 2.2
	while x < footprint.end.x - 2.4:
		block(ci, x, front - wall + 0.7, 0.6, 1.0, GLASS)
		box(ci, x + 0.1, front - wall + 0.6, 0.4, 0.12, GLASS)
		x += 1.3
	for i in 7:
		var ax := cx - 4.2 + i * 1.4
		box(ci, ax, front - 1.5, 0.25, 1.5, STONE.darkened(0.15))
	box(ci, cx - 4.4, front - 1.7, 9.0, 0.25, STONE.darkened(0.08))
	box(ci, cx - 4.2, front - 1.45, 8.6, 1.45, Color(0.4, 0.34, 0.3, 0.55))


## The Spice Bazaar beside it: a long stone hall with small domes and a gate.
static func bazaar(ci: CanvasItem, footprint: Rect2, sign_text: String) -> void:
	var front := footprint.end.y
	var wall := 3.2
	var x := footprint.position.x + 0.8
	while x < footprint.end.x - 1.2:
		var steps := 4
		for i in steps:
			var cw := 1.6 * sqrt(1.0 - pow(float(i + 1) / steps, 2.0))
			box(ci, x + 0.8 - cw * 0.5, front - wall - 0.2 - (i + 1) * 0.25, cw, 0.27, LEAD)
		x += 2.0
	block(ci, footprint.position.x, front - wall, footprint.size.x, wall, Color(0.82, 0.68, 0.52))
	for i in int(footprint.size.x / 1.6):
		var wx := footprint.position.x + 0.6 + i * 1.6
		box(ci, wx, front - wall + 0.5, 0.15, wall - 0.5, Color(0.75, 0.55, 0.42))
	var gx := footprint.get_center().x
	block(ci, gx - 1.4, front - wall - 0.8, 2.8, wall + 0.8, Color(0.86, 0.74, 0.58))
	block(ci, gx - 0.8, front - 2.4, 1.6, 2.4, Color(0.3, 0.2, 0.15))
	box(ci, gx - 0.6, front - 2.6, 1.2, 0.25, Color(0.3, 0.2, 0.15))
	for i in 6:
		box(ci, footprint.position.x + 1.0 + i * 0.5, front - 0.9, 0.4, 0.4, [Color(0.85, 0.35, 0.1), Color(0.9, 0.7, 0.2), Color(0.55, 0.25, 0.15)][i % 3])
		box(ci, footprint.end.x - 4.0 + i * 0.5, front - 0.9, 0.4, 0.4, [Color(0.6, 0.15, 0.1), Color(0.85, 0.55, 0.2), Color(0.4, 0.5, 0.2)][i % 3])
	if sign_text != "":
		var board := board_width(sign_text, 6.0)
		block(ci, gx - board * 0.5, front - wall - 1.8, board, 0.9, Color(0.35, 0.2, 0.12))
		label(ci, Vector2(gx, front - wall - 1.35), sign_text, 9, Color(1.0, 0.92, 0.7))


## A castle with round corner towers and battlements (Naples' Castel Nuovo,
## the Maschio Angioino): grey tuff walls, a white marble gate between two
## towers, drawn on its footprint facing the viewer.
static func castle(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var tuff := Color(0.55, 0.52, 0.48)
	var wall := 5.0
	block(ci, footprint.position.x + 1.5, front - wall, footprint.size.x - 3.0, wall, tuff)
	for i in int((footprint.size.x - 3.0) / 1.2):
		box(ci, footprint.position.x + 1.7 + i * 1.2, front - wall - 0.5, 0.7, 0.5, tuff.darkened(0.05))
	var towers: Array[float] = [footprint.position.x + 2.2, footprint.get_center().x - 2.6, footprint.get_center().x + 2.6, footprint.end.x - 2.2]
	for tx: float in towers:
		var tw := 3.0
		block(ci, tx - tw * 0.5, front - wall - 2.2, tw, wall + 2.2, tuff.lightened(0.04))
		box(ci, tx - tw * 0.5 + 0.1, front - wall - 2.1, 0.5, wall + 2.0, tuff.lightened(0.14))
		box(ci, tx + tw * 0.5 - 0.6, front - wall - 2.1, 0.5, wall + 2.0, tuff.darkened(0.14))
		for k in 4:
			box(ci, tx - tw * 0.5 + 0.1 + k * 0.8, front - wall - 2.7, 0.5, 0.5, tuff.lightened(0.04))
		block(ci, tx - 0.2, front - wall, 0.4, 0.7, INK)
	# The triumphal arch between the middle towers, in white marble.
	var gx := footprint.get_center().x
	block(ci, gx - 1.3, front - wall - 1.2, 2.6, wall + 1.2, Color(0.92, 0.9, 0.85))
	block(ci, gx - 0.7, front - 2.6, 1.4, 2.6, Color(0.25, 0.2, 0.18))
	box(ci, gx - 1.1, front - wall - 0.6, 2.2, 0.15, Color(0.75, 0.72, 0.66))


## The sea walls of Topkapı Palace on Seraglio Point (2026-12-19): a long
## crenellated wall of pale stone, dark cypresses above it, and the Tower of
## Justice with its pointed lead roof standing up behind. Placed for
## recognition, not survey.
static func palace(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var front := footprint.end.y
	var x0 := footprint.position.x
	var x1 := footprint.end.x
	# The Tower of Justice, behind everything.
	var tx := footprint.get_center().x + 3.0
	block(ci, tx - 1.0, front - 9.5, 2.0, 5.5, STONE)
	box(ci, tx + 0.45, front - 9.4, 0.45, 5.3, STONE.darkened(0.12))
	for k in 2:
		block(ci, tx - 0.55 + k * 0.7, front - 8.6, 0.4, 0.8, INK)
	for k in 5:   # the pointed roof, narrowing in steps
		var half := 1.15 - k * 0.22
		box(ci, tx - half, front - 10.0 - k * 0.45, half * 2.0, 0.5, LEAD)
	box(ci, tx - 0.04, front - 12.6, 0.08, 0.6, Color(0.85, 0.7, 0.3))
	# Cypresses above the wall: tall dark flames.
	var x := x0 + 1.2
	while x < x1 - 1.0:
		var h := rng.randf_range(4.0, 6.5)
		var c := Color(0.16, 0.3, 0.2).darkened(rng.randf_range(0.0, 0.2))
		for k in int(h / 0.5):
			var half := 0.55 * sin(PI * (float(k) + 0.5) / (h / 0.5))
			box(ci, x - half, front - 4.0 - (k + 1) * 0.5, half * 2.0, 0.5, c)
		x += rng.randf_range(2.2, 4.0)
	# The wall with its battlements, and square towers along it.
	var wall := 4.0
	block(ci, x0, front - wall, x1 - x0, wall, STONE.darkened(0.06))
	for i in int((x1 - x0) / 1.0):
		box(ci, x0 + 0.2 + i * 1.0, front - wall - 0.45, 0.55, 0.45, STONE.darkened(0.06))
	var t := x0 + 4.0
	while t < x1 - 2.0:
		block(ci, t - 1.2, front - wall - 1.4, 2.4, wall + 1.4, STONE)
		box(ci, t + 0.6, front - wall - 1.3, 0.5, wall + 1.2, STONE.darkened(0.14))
		block(ci, t - 0.15, front - wall + 0.6, 0.3, 0.6, INK)
		t += 12.0


## A small lighthouse on a rock point (Moda's İnciburnu): a white tower
## with a red band, the lantern room on top, lit after dusk.
## striped (2026-12-18): Cascais's Santa Marta light, a square tower of white
## tiles with blue horizontal stripes and a red lantern.
static func lighthouse(ci: CanvasItem, footprint: Rect2, lit: bool, striped: bool = false) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	shadow(ci, base, 3.0)
	block(ci, base.x - 1.6, base.y - 1.0, 3.2, 1.0, Color(0.55, 0.55, 0.55))
	block(ci, base.x - 0.9, base.y - 6.0, 1.8, 5.0, Color(0.94, 0.94, 0.92))
	box(ci, base.x + 0.4, base.y - 5.9, 0.4, 4.8, Color(0.8, 0.8, 0.8))
	if striped:
		for k in 4:
			box(ci, base.x - 0.85, base.y - 5.6 + k * 1.15, 1.7, 0.45, Color(0.16, 0.32, 0.66))
	else:
		box(ci, base.x - 0.9, base.y - 4.0, 1.8, 0.6, Color(0.75, 0.2, 0.18))
	block(ci, base.x - 1.2, base.y - 6.4, 2.4, 0.4, INK)
	block(ci, base.x - 0.7, base.y - 7.4, 1.4, 1.0, LIT_WINDOW if lit else GLASS)
	block(ci, base.x - 0.9, base.y - 7.9, 1.8, 0.5, Color(0.75, 0.2, 0.18))


## İzmir's clock tower on Konak Square (2026-12-19): an octagonal tower of
## pale stone and marble in four floors, a fountain basin at each side of its
## foot, a clock on the second floor and the bell under columns at the top.
## Placed and drawn for recognition, not survey.
static func clock_tower(ci: CanvasItem, footprint: Rect2) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var stone := Color(0.9, 0.86, 0.76)
	shadow(ci, base, 4.0)
	block(ci, base.x - 1.8, base.y - 0.45, 3.6, 0.45, Color(0.7, 0.68, 0.64))
	# The fountains: a basin each side, a thin jet of water above it.
	for side: float in [-1.0, 1.0]:
		var fx := base.x + side * 2.4
		block(ci, fx - 0.55, base.y - 0.55, 1.1, 0.45, stone.darkened(0.1))
		box(ci, fx - 0.4, base.y - 0.52, 0.8, 0.12, Color(0.55, 0.75, 0.9))
		box(ci, fx - 0.05, base.y - 1.1, 0.1, 0.55, Color(0.75, 0.88, 0.98, 0.8))
	# Four floors, each a little narrower; the octagon's side faces in shade.
	var floors: Array = [[2.0, 2.5], [1.8, 2.1], [1.6, 1.6], [1.4, 1.4]]
	var y := base.y - 0.45
	for i in floors.size():
		var w: float = floors[i][0]
		var h: float = floors[i][1]
		block(ci, base.x - w * 0.5, y - h, w, h, stone)
		box(ci, base.x - w * 0.5 + 0.06, y - h + 0.06, w * 0.22, h - 0.12, stone.darkened(0.12))
		box(ci, base.x + w * 0.28, y - h + 0.06, w * 0.22 - 0.06, h - 0.12, stone.darkened(0.12))
		box(ci, base.x - w * 0.5 - 0.1, y - h, w + 0.2, 0.15, stone.lightened(0.06))
		match i:
			0:
				block(ci, base.x - 0.3, y - 1.4, 0.6, 1.4, INK)
			1:
				block(ci, base.x - 0.5, y - 1.6, 1.0, 1.0, Color(0.97, 0.96, 0.92))
				box(ci, base.x - 0.04, y - 1.5, 0.08, 0.45, INK)
				box(ci, base.x - 0.04, y - 1.14, 0.35, 0.08, INK)
			2:
				for k in 2:
					box(ci, base.x - 0.45 + k * 0.6, y - 1.2, 0.3, 0.7, GLASS)
			3:
				# The belfry: open between columns, the bell inside.
				box(ci, base.x - 0.55, y - 1.25, 1.1, 1.1, INK)
				for k in 4:
					box(ci, base.x - 0.62 + k * 0.38, y - 1.25, 0.12, 1.1, stone)
				box(ci, base.x - 0.2, y - 1.0, 0.4, 0.45, Color(0.78, 0.6, 0.25))
		y -= h
	block(ci, base.x - 0.8, y - 0.45, 1.6, 0.45, LEAD)
	block(ci, base.x - 0.45, y - 0.85, 0.9, 0.4, LEAD.lightened(0.1))
	box(ci, base.x - 0.05, y - 1.4, 0.1, 0.55, INK)


## The little mosque beside it, Konak's Yalı Mosque: an octagonal hall faced
## with tiles, one dome, one door and a single minaret. Drawn for recognition.
static func yali_mosque(ci: CanvasItem, footprint: Rect2) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var stone := Color(0.9, 0.86, 0.78)
	var tile := Color(0.18, 0.52, 0.62)
	shadow(ci, base, 3.4)
	block(ci, base.x - 1.6, base.y - 2.4, 3.2, 2.4, stone)
	box(ci, base.x - 1.54, base.y - 2.34, 0.7, 2.28, stone.darkened(0.12))
	box(ci, base.x + 0.84, base.y - 2.34, 0.7, 2.28, stone.darkened(0.12))
	# The tile band round the hall, light and dark tiles in turn.
	for k in 8:
		box(ci, base.x - 1.5 + k * 0.375, base.y - 1.9, 0.375, 0.5, tile if k % 2 == 0 else tile.lightened(0.35))
	block(ci, base.x - 0.3, base.y - 1.1, 0.6, 1.1, INK)
	block(ci, base.x - 1.2, base.y - 3.2, 2.4, 0.85, LEAD)
	block(ci, base.x - 0.7, base.y - 3.6, 1.4, 0.45, LEAD.lightened(0.08))
	box(ci, base.x - 0.04, base.y - 4.0, 0.08, 0.4, Color(0.85, 0.7, 0.3))
	# The minaret at the right: a slim shaft, a balcony, a pointed cap.
	var mx := base.x + 1.9
	block(ci, mx - 0.25, base.y - 6.0, 0.5, 6.0, stone)
	block(ci, mx - 0.4, base.y - 4.6, 0.8, 0.25, stone.darkened(0.1))
	block(ci, mx - 0.25, base.y - 6.9, 0.5, 0.9, LEAD)
	box(ci, mx - 0.04, base.y - 7.3, 0.08, 0.4, Color(0.85, 0.7, 0.3))


## Konak Pier: a long hall on the water, the old customs house, its pale
## walls with round-arched windows under a grey pitched roof. Drawn for
## recognition, not survey.
static func pier_hall(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var wall := Color(0.92, 0.88, 0.8)
	shadow(ci, Vector2(footprint.get_center().x, front), w)
	block(ci, x0, front - 0.6, w, 0.6, Color(0.5, 0.48, 0.46))
	block(ci, x0 + 0.3, front - 3.6, w - 0.6, 3.0, wall)
	var n := int((w - 1.2) / 1.5)
	for k in n:
		var ax := x0 + 0.9 + k * 1.5
		box(ci, ax, front - 2.9, 0.8, 1.7, GLASS)
		box(ci, ax + 0.1, front - 3.1, 0.6, 0.2, GLASS)
	block(ci, x0, front - 4.5, w, 0.9, Color(0.45, 0.48, 0.52))
	box(ci, x0 + 0.1, front - 4.45, w - 0.2, 0.15, Color(0.58, 0.62, 0.66))


## Kavala's Kamares (2026-12-20): the 16th-century Ottoman aqueduct that
## divides the old town from the new, a long arcade of pale stone in two
## tiers, tall arches below and smaller ones above under the water channel,
## with the green of the hill seen through them. Drawn for recognition, not
## survey: the number and size of the arches are not measured
## (en.wikipedia.org/wiki/Aqueduct_of_Kavala).
static func aqueduct(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var stone := Color(0.8, 0.74, 0.62)
	var through := Color(0.36, 0.42, 0.32)
	shadow(ci, Vector2(footprint.get_center().x, front), w)
	# The hill behind, seen through the arches.
	box(ci, x0, front - 6.6, w, 6.6, through)
	var span := 2.0
	var n := int(w / span)
	var pad := (w - n * span) * 0.5
	var pier := 0.8
	for k in n:
		var ax := x0 + pad + k * span
		var ox := ax + pier          # the opening between this pier and the next
		var ow := span - pier
		# Lower tier: a heavy pier, the spandrel over the opening, and the
		# arch's top rounded off in two steps.
		block(ci, ax, front - 4.2, pier, 4.2, stone)
		box(ci, ax + pier - 0.1, front - 4.2, 0.1, 4.2, stone.darkened(0.18))
		box(ci, ox, front - 4.2, ow, 0.8, stone)
		box(ci, ox, front - 3.4, 0.3, 0.25, stone)
		box(ci, ox + ow - 0.3, front - 3.4, 0.3, 0.25, stone)
		box(ci, ox, front - 3.15, 0.12, 0.2, stone)
		box(ci, ox + ow - 0.12, front - 3.15, 0.12, 0.2, stone)
		# Upper tier: two small arches over each big one.
		for h in 2:
			var ux := ax + h * span * 0.5
			box(ci, ux, front - 6.0, 0.35, 1.8, stone)
			box(ci, ux + 0.35, front - 6.0, span * 0.5 - 0.35, 0.45, stone)
			box(ci, ux + 0.35, front - 5.55, 0.12, 0.15, stone)
			box(ci, ux + span * 0.5 - 0.12, front - 5.55, 0.12, 0.15, stone)
	block(ci, x0 + pad + n * span, front - 4.2, pier, 4.2, stone)
	box(ci, x0 + pad + n * span, front - 6.0, 0.35, 1.8, stone)
	# The water channel along the top, with its coping.
	block(ci, x0, front - 6.8, w, 0.8, stone.lightened(0.05))
	box(ci, x0, front - 6.85, w, 0.12, stone.lightened(0.18))
	box(ci, x0, front - 6.1, w, 0.1, stone.darkened(0.2))


## Maro's Águila aqueduct (2026-12-22): a 19th-century aqueduct of red brick,
## four tiers of arches one on top of another across a ravine between Nerja
## and Maro, so each tier up is longer than the one below. The number of
## arches and the small turret are drawn for recognition, not survey
## (andalucia.com/nerja/eagle-aqueduct.htm).
static func eagle_aqueduct(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var brick := Color(0.72, 0.42, 0.29)
	var through := Color(0.3, 0.38, 0.26)
	var slope := Color(0.52, 0.52, 0.32)
	var tier_h := 1.4
	var span := 1.6
	var pier := 0.55
	shadow(ci, Vector2(footprint.get_center().x, front), w)
	# The ravine behind, seen through the arches.
	box(ci, x0, front - 4.0 * tier_h, w, 4.0 * tier_h, through)
	for tier in 4:
		var inset := (3 - tier) * 2.0 * span
		var y := front - (tier + 1) * tier_h
		# The ravine's two sides, stepping in towards its floor.
		for side: float in [x0, x0 + w - inset]:
			if inset > 0.0:
				box(ci, side, y, inset, tier_h, slope.darkened(0.06 * (3 - tier)))
				box(ci, side, y, inset, 0.12, slope.lightened(0.15))
				var bx := side + 0.4
				while bx < side + inset - 0.6:
					box(ci, bx, y + 0.35 + fmod(bx, 0.5), 0.5, 0.35, Color(0.3, 0.42, 0.22))
					bx += 1.7
		var from := x0 + inset
		var n := int((w - 2.0 * inset - pier) / span)
		var pad := (w - 2.0 * inset - n * span - pier) * 0.5
		box(ci, from, y, w - 2.0 * inset, 0.35, brick)
		box(ci, from, y, w - 2.0 * inset, 0.1, brick.lightened(0.2))
		box(ci, from, y + 0.35, pad, tier_h - 0.35, brick)
		box(ci, x0 + w - inset - pad, y + 0.35, pad, tier_h - 0.35, brick)
		for k in n + 1:
			var ax := from + pad + k * span
			box(ci, ax, y + 0.35, pier, tier_h - 0.35, brick)
			box(ci, ax + pier - 0.12, y + 0.35, 0.12, tier_h - 0.35, brick.darkened(0.22))
			box(ci, ax, y + 0.85, pier, 0.0625, brick.darkened(0.15))
			if k < n:
				# The arch's top, rounded off in one step at each side.
				box(ci, ax + pier, y + 0.35, 0.2, 0.2, brick)
				box(ci, ax + span - 0.2, y + 0.35, 0.2, 0.2, brick)
	# The water channel along the top, and the turret in its middle.
	var top := front - 4.0 * tier_h
	block(ci, x0, top - 0.4, w, 0.45, brick.lightened(0.08))
	var cx := footprint.get_center().x
	block(ci, cx - 0.6, top - 1.0, 1.2, 0.65, brick.lightened(0.05))
	box(ci, cx - 0.15, top - 0.85, 0.3, 0.45, through)
	block(ci, cx - 0.3, top - 1.35, 0.6, 0.4, brick)


## Maro's watchtower (2026-12-22): one of the 16th-century towers that watched
## this coast, alone on its headland east of the village. Its round, tapering
## shape is a design fill after its neighbours in the same line
## (en.wikipedia.org/wiki/Torre_de_Maro).
static func watchtower(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var front := footprint.end.y
	var rock := Color(0.64, 0.55, 0.4)
	var stone := Color(0.8, 0.68, 0.48)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# The slopes behind the headland, then the headland in four steps.
	box(ci, footprint.position.x, footprint.position.y, footprint.size.x, footprint.size.y, Color(0.5, 0.58, 0.44))
	for i in 4:
		var hw := footprint.size.x * (1.0 - i * 0.2)
		var hx := footprint.get_center().x - hw * 0.5
		var hy := front - (i + 1) * 0.65
		box(ci, hx, hy, hw, 0.67, rock.darkened(0.05 * (3 - i)))
		box(ci, hx, hy, hw, 0.12, Color(0.5, 0.54, 0.32))
		for k in int(hw / 2.0):
			box(ci, hx + rng.randf_range(0.2, hw - 0.7), hy + rng.randf_range(0.15, 0.35), 0.5, 0.3, Color(0.36, 0.46, 0.26))
	var cx := footprint.get_center().x
	var foot := front - 2.5
	# Four rings, each a little narrower, lit from the left.
	for i in 4:
		var tw := 3.2 - i * 0.2
		var y := foot - (i + 1) * 0.95
		block(ci, cx - tw * 0.5, y, tw, 1.0, stone)
		box(ci, cx - tw * 0.5 + 0.1, y + 0.06, 0.5, 0.88, stone.lightened(0.18))
		box(ci, cx + tw * 0.5 - 0.9, y + 0.06, 0.8, 0.88, stone.darkened(0.2))
		for k in 3:
			box(ci, cx - 0.6 + k * 0.5, y + 0.3 + (k % 2) * 0.3, 0.3, 0.12, stone.darkened(0.12))
	block(ci, cx - 1.5, foot - 4.1, 3.0, 0.35, stone.lightened(0.1))
	# The door stands high above the ground: it was reached by a ladder.
	box(ci, cx - 0.25, foot - 2.7, 0.5, 0.75, INK)


## A neoclassical town palace: a ground floor of arches, two rows of tall
## windows, a cornice and a low roof behind it.
static func _palazzo(ci: CanvasItem, x: float, front: float, w: float, h: float, c: Color, lit: bool) -> void:
	block(ci, x + 0.3, front - h - 0.5, w - 0.6, 0.6, Color(0.6, 0.34, 0.26))
	block(ci, x, front - h, w, h, c)
	box(ci, x - 0.1, front - h, w + 0.2, 0.25, c.lightened(0.25))
	box(ci, x + w - 0.35, front - h + 0.25, 0.3, h - 0.3, c.darkened(0.12))
	box(ci, x + 0.06, front - 1.65, w - 0.12, 0.12, c.darkened(0.18))
	var n := maxi(int((w - 0.4) / 1.15), 1)
	var step := (w - 0.4) / n
	for k in n:
		var wx := x + 0.2 + (k + 0.5) * step
		box(ci, wx - 0.3, front - 1.3, 0.6, 1.3, c.darkened(0.5))
		box(ci, wx - 0.2, front - 1.42, 0.4, 0.14, c.darkened(0.5))
		for row in 2:
			var wy := front - h + 0.6 + row * (h - 2.5) * 0.5
			var glow := lit and (k * 3 + row * 5 + int(x)) % 4 != 0
			box(ci, wx - 0.3, wy - 0.1, 0.6, 0.1, c.lightened(0.3))
			box(ci, wx - 0.22, wy, 0.44, (h - 2.5) * 0.5 - 0.35, LIT_WINDOW if glow else GLASS)


## Trieste's Canal Grande (2026-12-22): the canal that let boats unload in
## the middle of the city, small boats moored along both quays between rows of
## merchants' palaces, and at its end Sant'Antonio Nuovo with its porch of six
## Ionic columns and its dome. Drawn for recognition, not survey
## (en.wikipedia.org/wiki/Canal_Grande_(Trieste)).
static func canal_grande(ci: CanvasItem, footprint: Rect2, lit: bool) -> void:
	var front := footprint.end.y
	var cx := footprint.get_center().x
	var stone := Color(0.9, 0.87, 0.8)
	var half := 3.4
	box(ci, footprint.position.x, footprint.position.y, footprint.size.x, footprint.size.y, Color(0.7, 0.68, 0.64))
	# The church across the canal's far end.
	var foot := front - 2.5
	block(ci, cx - 3.4, foot - 3.0, 6.8, 3.0, stone.darkened(0.06))
	for i in 7:
		var r := 1.5 * sqrt(maxf(1.0 - pow(float(i) / 7.0, 2.0), 0.0))
		box(ci, cx - r, foot - 3.6 - i * 0.17, 2.0 * r, 0.2, LEAD.lightened(0.14 if i % 2 == 0 else 0.04))
	block(ci, cx - 1.6, foot - 3.5, 3.2, 0.55, stone)
	box(ci, cx - 0.05, foot - 5.1, 0.1, 0.35, INK)
	box(ci, cx - 2.4, foot - 2.2, 4.8, 2.2, stone.darkened(0.45))
	for k in 6:
		block(ci, cx - 2.45 + k * 0.92, foot - 2.2, 0.3, 2.1, stone.lightened(0.25))
	for i in 4:
		box(ci, cx - 2.6 + i * 0.6, foot - 2.45 - i * 0.16, 5.2 - i * 1.2, 0.2, stone.lightened(0.12))
	box(ci, cx - 2.7, foot - 0.18, 5.4, 0.18, stone.darkened(0.2))
	# The canal, its quays, and the boats along them.
	var water := Color(0.2, 0.42, 0.56)
	box(ci, cx - half, foot + 0.3, 2.0 * half, front - foot - 0.3, water)
	box(ci, cx - half, foot + 0.3, 2.0 * half, 0.14, water.darkened(0.35))
	for k in 6:
		box(ci, cx - 1.8 + (k % 3) * 1.4, foot + 0.6 + k * 0.32, 0.5, 0.0625, Color(0.75, 0.88, 0.95, 0.8))
	for side: float in [-1.0, 1.0]:
		box(ci, cx + side * half - 0.12, foot + 0.2, 0.24, front - foot - 0.2, stone)
		for k in 2:
			var by := foot + 0.75 + k * 0.85
			var bx := cx + side * 2.45 - 0.65
			block(ci, bx, by, 1.3, 0.45, [Color(0.86, 0.84, 0.78), Color(0.24, 0.42, 0.62)][(k + int(side > 0.0)) % 2])
			box(ci, bx + 0.25, by + 0.12, 0.7, 0.14, Color(0.5, 0.36, 0.24))
	var w := footprint.size.x * 0.5 - half - 0.3
	_palazzo(ci, footprint.position.x, front, w * 0.5, 5.4, Color(0.92, 0.82, 0.6), lit)
	_palazzo(ci, footprint.position.x + w * 0.5, front, w * 0.5, 4.9, Color(0.86, 0.7, 0.62), lit)
	_palazzo(ci, footprint.end.x - w, front, w * 0.5, 4.9, Color(0.82, 0.84, 0.78), lit)
	_palazzo(ci, footprint.end.x - w * 0.5, front, w * 0.5, 5.4, Color(0.93, 0.88, 0.74), lit)


## Trieste's Piazza Unità d'Italia (2026-12-22): the square open to the sea,
## the town hall across its far side with the clock tower rising from its
## middle, the two bronze figures that strike the hours by the bell on top,
## and a palace at each side. Drawn for recognition, not survey
## (en.wikipedia.org/wiki/Piazza_Unità_d'Italia).
static func piazza_unita(ci: CanvasItem, footprint: Rect2, lit: bool) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var cx := footprint.get_center().x
	var paving := Color(0.78, 0.76, 0.72)
	box(ci, x0, footprint.position.y, w, footprint.size.y, paving)
	for k in int(w / 2.0):
		box(ci, x0 + k * 2.0, front - 2.0, 0.0625, 2.0, paving.darkened(0.15))
	for k in 3:
		box(ci, x0, front - 0.5 - k * 0.7, w, 0.0625, paving.darkened(0.15))
	var hall := Color(0.9, 0.84, 0.72)
	var foot := front - 1.9
	var side_w := w * 0.27
	_palazzo(ci, cx - 8.0, foot, 16.0, 3.9, hall, lit)
	# The tower: the clock, then the open bell stage with the two figures.
	block(ci, cx - 1.2, foot - 5.4, 2.4, 5.4, hall.lightened(0.08))
	box(ci, cx + 0.75, foot - 5.3, 0.4, 5.2, hall.darkened(0.12))
	box(ci, cx - 0.4, foot - 1.5, 0.8, 1.5, hall.darkened(0.55))
	block(ci, cx - 0.65, foot - 4.9, 1.3, 1.3, Color(0.97, 0.96, 0.92))
	box(ci, cx - 0.04, foot - 4.75, 0.08, 0.55, INK)
	box(ci, cx - 0.04, foot - 4.28, 0.4, 0.08, INK)
	box(ci, cx - 1.35, foot - 5.5, 2.7, 0.2, hall.lightened(0.3))
	var bronze := Color(0.34, 0.46, 0.38)
	box(ci, cx - 0.22, foot - 6.0, 0.44, 0.45, Color(0.78, 0.6, 0.25))
	for side: float in [-1.0, 1.0]:
		box(ci, cx + side * 0.7 - 0.12, foot - 6.2, 0.24, 0.7, bronze)
		box(ci, cx + side * 0.7 - 0.09, foot - 6.38, 0.18, 0.18, bronze.lightened(0.15))
		box(ci, cx + side * 0.45 - 0.15, foot - 6.0, 0.3, 0.08, bronze)
	_palazzo(ci, x0, front, side_w, 5.2, Color(0.94, 0.9, 0.82), lit)
	_palazzo(ci, footprint.end.x - side_w, front, side_w, 5.2, Color(0.88, 0.86, 0.8), lit)


## The compass rose at the head of the Molo Audace (2026-12-22): a bronze disc
## on a short column of white stone, set there in 1925
## (en.wikipedia.org/wiki/Molo_Audace).
static func wind_rose(ci: CanvasItem, footprint: Rect2) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var stone := Color(0.93, 0.92, 0.88)
	var bronze := Color(0.5, 0.4, 0.24)
	shadow(ci, base, 1.8)
	block(ci, base.x - 0.75, base.y - 0.25, 1.5, 0.25, stone.darkened(0.1))
	block(ci, base.x - 0.5, base.y - 1.1, 1.0, 0.9, stone)
	box(ci, base.x + 0.2, base.y - 1.05, 0.22, 0.8, stone.darkened(0.18))
	block(ci, base.x - 0.8, base.y - 1.6, 1.6, 0.6, bronze)
	for k in 4:
		var d: Vector2 = [Vector2(-0.55, 0.0), Vector2(0.55, 0.0), Vector2(0.0, -0.18), Vector2(0.0, 0.18)][k]
		px_line(ci, Vector2(base.x, base.y - 1.3), Vector2(base.x, base.y - 1.3) + d, bronze.lightened(0.5))


## A row of town palaces (2026-12-22), widths, heights and colours by seed.
static func palazzi(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var colours: Array[Color] = [Color(0.9, 0.74, 0.46), Color(0.86, 0.6, 0.48), Color(0.93, 0.86, 0.7), Color(0.8, 0.5, 0.42), Color(0.84, 0.82, 0.68)]
	box(ci, footprint.position.x, footprint.position.y, footprint.size.x, footprint.size.y, Color(0.5, 0.54, 0.4))
	var x := footprint.position.x
	var i := seed_value
	while x < footprint.end.x - 0.5:
		var w := minf(5.0 + float(i * 2 % 3), footprint.end.x - x)
		if footprint.end.x - x - w < 3.0:
			w = footprint.end.x - x
		_palazzo(ci, x, footprint.end.y, w, 4.7 + float(i % 3) * 0.45, colours[i % colours.size()], lit)
		x += w
		i += 1


## Genoa's San Giuliano fort above the Corso Italia (2026-12-22), one of the
## forts of the city's walls, built 1826-1836: a long low wall that leans back,
## a row of gun openings and a higher block behind it. Its outline is a design
## fill (en.wikipedia.org/wiki/Corso_Italia_(Genoa)).
static func coast_fort(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var x := footprint.position.x
	var w := footprint.size.x
	var stone := Color(0.7, 0.62, 0.52)
	box(ci, x, footprint.position.y, w, footprint.size.y, Color(0.5, 0.56, 0.4))
	block(ci, x + w * 0.28, front - 5.6, w * 0.44, 2.6, stone.lightened(0.08))
	for k in 5:
		box(ci, x + w * 0.28 + 0.8 + k * (w * 0.44 - 1.6) / 4.6, front - 4.8, 0.5, 0.7, INK)
	block(ci, x + 0.6, front - 3.4, w - 1.2, 3.4, stone)
	box(ci, x + 0.7, front - 3.3, w - 1.4, 0.3, stone.lightened(0.22))
	for k in 3:
		box(ci, x + 0.7, front - 2.3 + k * 0.75, w - 1.4, 0.0625, stone.darkened(0.16))
	var gx := x + 1.8
	while gx < x + w - 2.0:
		box(ci, gx, front - 2.75, 0.9, 0.45, INK)
		box(ci, gx - 0.12, front - 2.87, 1.14, 0.12, stone.lightened(0.25))
		gx += 2.6
	# The corner bastions stand forward, in the light.
	for bx: float in [x, x + w - 3.0]:
		block(ci, bx, front - 3.8, 3.0, 3.8, stone.lightened(0.06))
		box(ci, bx + 2.55, front - 3.7, 0.36, 3.6, stone.darkened(0.16))
		box(ci, bx - 0.1, front - 3.9, 3.2, 0.25, stone.lightened(0.25))


## Boccadasse (2026-12-22), the old fishing village at the end of the Corso
## Italia: tall narrow houses in ochre, coral and sage green packed one behind
## another, green shutters, and the church's bell tower over the roofs. Drawn
## for recognition, not survey (en.wikipedia.org/wiki/Boccadasse).
static func boccadasse(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var colours: Array[Color] = [Color(0.9, 0.7, 0.36), Color(0.88, 0.5, 0.4), Color(0.66, 0.72, 0.52), Color(0.95, 0.84, 0.58), Color(0.9, 0.62, 0.58), Color(0.78, 0.4, 0.34)]
	var slate := Color(0.42, 0.44, 0.48)
	var shutter := Color(0.2, 0.42, 0.32)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	box(ci, footprint.position.x, footprint.position.y, footprint.size.x, footprint.size.y, Color(0.5, 0.52, 0.4))
	var tx := footprint.position.x + footprint.size.x * 0.62
	block(ci, tx, footprint.end.y - 8.4, 1.5, 6.0, Color(0.93, 0.88, 0.74))
	box(ci, tx + 0.5, footprint.end.y - 8.0, 0.5, 0.8, INK)
	block(ci, tx - 0.1, footprint.end.y - 8.7, 1.7, 0.4, slate)
	block(ci, tx + 0.35, footprint.end.y - 9.1, 0.8, 0.5, slate)
	for row in 2:
		var front := footprint.end.y - (1.6 if row == 0 else 0.0)
		var x := footprint.position.x
		var i := seed_value + row * 2
		while x < footprint.end.x - 0.3:
			var w := rng.randf_range(1.9, 3.0)
			if footprint.end.x - x - w < 1.4:
				w = footprint.end.x - x
			var h := rng.randf_range(3.7, 4.6) if row == 0 else rng.randf_range(3.2, 4.9)
			var c := colours[i % colours.size()]
			block(ci, x - 0.1, front - h - 0.3, w + 0.2, 0.4, slate)
			block(ci, x, front - h, w, h, c)
			box(ci, x + w - 0.3, front - h + 0.06, 0.24, h - 0.12, c.darkened(0.16))
			var cols := 2 if w > 2.3 else 1
			for col in cols:
				var wx := x + w * (col + 1.0) / (cols + 1.0)
				var wy := front - h + 0.45
				while wy < front - 1.5:
					var glow := lit and rng.randf() < 0.6
					box(ci, wx - 0.38, wy, 0.2, 0.6, shutter)
					box(ci, wx + 0.18, wy, 0.2, 0.6, shutter)
					box(ci, wx - 0.18, wy, 0.36, 0.6, LIT_WINDOW if glow else GLASS)
					wy += 1.0
			if row == 1:
				box(ci, x + 0.35, front - 1.05, 0.55, 1.05, c.darkened(0.55))
			x += w
			i += 1


## The stone wall under a promenade that stands above the shore (2026-12-22):
## courses of pale stone, blind arches along it, a coping on top.
static func sea_wall(ci: CanvasItem, footprint: Rect2) -> void:
	var x := footprint.position.x
	var y := footprint.position.y
	var w := footprint.size.x
	var h := footprint.size.y
	var stone := Color(0.74, 0.7, 0.62)
	box(ci, x, y, w, h, stone)
	for k in int(h / 0.5):
		box(ci, x, y + 0.5 + k * 0.5, w, 0.0625, stone.darkened(0.14))
	var ax := x + 0.7
	while ax < x + w - 1.6:
		box(ci, ax, y + 0.95, 1.2, h - 0.95, stone.darkened(0.42))
		box(ci, ax + 0.2, y + 0.75, 0.8, 0.22, stone.darkened(0.42))
		box(ci, ax, y + 0.95, 0.15, h - 0.95, stone.darkened(0.55))
		ax += 2.4
	box(ci, x, y, w, 0.3, stone.lightened(0.25))
	box(ci, x, y + 0.3, w, 0.1, stone.darkened(0.3))


## The Lido's bathing cabins (2026-12-22): a row of small striped huts, each
## with a pointed roof and a door.
static func lido(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var hut := 1.5
	for k in int(footprint.size.x / hut):
		var x := footprint.position.x + k * hut
		var c: Color = [Color(0.2, 0.46, 0.7), Color(0.84, 0.32, 0.28), Color(0.94, 0.72, 0.26)][k % 3]
		shadow(ci, Vector2(x + 0.7, front), 1.3)
		for i in 3:
			block(ci, x + 0.1 + i * 0.2, front - 2.2 - i * 0.2, 1.2 - i * 0.4, 0.3, c)
		block(ci, x + 0.1, front - 2.0, 1.2, 2.0, Color(0.96, 0.95, 0.92))
		for i in 3:
			box(ci, x + 0.2 + i * 0.4, front - 1.94, 0.18, 1.88, c)
		box(ci, x + 0.45, front - 1.4, 0.5, 1.4, c.darkened(0.25))
		box(ci, x + 0.82, front - 0.75, 0.0625, 0.12, Color(0.95, 0.9, 0.7))


## Gozzi, the small wooden fishing boats of Liguria, hauled up on the beach
## (2026-12-22): side by side, bows to the sea, a blue or white band along the
## planking and the thwarts showing inside.
static func gozzi(ci: CanvasItem, footprint: Rect2) -> void:
	var n := maxi(int(footprint.size.x / 2.2), 1)
	for k in n:
		var cx := footprint.position.x + (k + 0.5) * footprint.size.x / n
		var front := footprint.end.y - float(k % 2) * 0.3
		var h := footprint.size.y - 0.3
		var hull: Color = [Color(0.22, 0.46, 0.68), Color(0.93, 0.92, 0.86), Color(0.8, 0.34, 0.28), Color(0.3, 0.56, 0.42)][k % 4]
		shadow(ci, Vector2(cx, front), 1.7)
		block(ci, cx - 0.75, front - h, 1.5, h * 0.7, hull)
		block(ci, cx - 0.55, front - h * 0.36, 1.1, h * 0.2, hull)
		block(ci, cx - 0.3, front - h * 0.2, 0.6, h * 0.17, hull)
		box(ci, cx - 0.5, front - h + 0.2, 1.0, h * 0.55, Color(0.6, 0.44, 0.28))
		for i in 2:
			box(ci, cx - 0.5, front - h + 0.5 + i * 0.75, 1.0, 0.2, Color(0.78, 0.62, 0.42))


## The angler's hut (2026-12-23, a game-design fill): tarred boards on low
## posts, a tin roof with a stove pipe, a blue door, a window lit at night,
## and a net, floats and a ring buoy on the wall. home: this shore is the
## player's own, so a fish hangs over the door.
static func hut(ci: CanvasItem, footprint: Rect2, lit: bool, home: bool, t: float) -> void:
	var front := footprint.end.y
	var x := footprint.position.x
	var w := footprint.size.x
	var wood := Color(0.47, 0.34, 0.25)
	var tin := Color(0.42, 0.52, 0.52)
	var teal := Color(0.24, 0.50, 0.52)
	shadow(ci, Vector2(footprint.get_center().x, front), w)
	# The stove pipe, with a thread of smoke while the lamp is lit.
	block(ci, x + w - 1.2, front - 4.9, 0.32, 1.0, Color(0.30, 0.31, 0.34))
	box(ci, x + w - 1.28, front - 5.0, 0.48, 0.16, INK)
	if lit and home:
		for i in 5:
			var rise := fposmod(t * 0.35 + float(i) * 0.2, 1.0)
			box(ci, x + w - 1.1 + sin(rise * 5.0 + float(i)) * 0.25 * rise, front - 5.2 - rise * 1.8, 0.14 + 0.16 * rise, 0.14 + 0.12 * rise, Color(0.85, 0.87, 0.9, 0.35 * (1.0 - rise)))
	block(ci, x + 0.1, front - 2.75, w - 0.2, 2.75, wood)
	for i in 6:
		var y := front - 2.6 + 0.42 * float(i)
		box(ci, x + 0.17, y, w - 0.34, 0.07, wood.darkened(0.28))
		box(ci, x + 0.17, y + 0.07, w - 0.34, 0.06, wood.lightened(0.12))
		box(ci, x + 0.5 + fposmod(float(i) * 1.37, w - 1.2), y - 0.29, 0.07, 0.29, wood.darkened(0.28))
	box(ci, x + 0.1, front - 0.22, w - 0.2, 0.22, Color(0.34, 0.31, 0.30))
	# The roof: two pitches of tin with standing seams, light along the ridge.
	block(ci, x - 0.25, front - 4.25, w + 0.5, 1.6, tin)
	box(ci, x - 0.19, front - 4.19, w + 0.38, 0.22, tin.lightened(0.28))
	box(ci, x - 0.19, front - 2.95, w + 0.38, 0.24, tin.darkened(0.25))
	for i in int((w + 0.4) / 0.5):
		box(ci, x + 0.05 + 0.5 * float(i), front - 4.0, 0.07, 1.25, tin.darkened(0.14))
	box(ci, x + 0.9, front - 3.6, 0.7, 0.4, Color(0.60, 0.40, 0.28))   # a patch of rust
	box(ci, x - 0.1, front - 2.65, w + 0.2, 0.14, Color(0.05, 0.06, 0.14, 0.4))
	# The door and its step.
	var cx := footprint.get_center().x
	block(ci, cx - 0.55, front - 2.15, 1.1, 2.15, teal)
	for k in 3:
		box(ci, cx - 0.25 + 0.25 * float(k), front - 2.05, 0.06, 1.95, teal.darkened(0.2))
	box(ci, cx + 0.3, front - 1.1, 0.13, 0.13, Color(0.95, 0.78, 0.4))
	block(ci, cx - 0.75, front - 0.14, 1.5, 0.26, Color(0.62, 0.60, 0.56))
	# The window: curtains, and the tank's light behind them at night.
	block(ci, x + 0.4, front - 1.95, 1.05, 0.95, LIT_WINDOW if lit and home else GLASS)
	box(ci, x + 0.46, front - 1.89, 0.22, 0.83, Color(0.88, 0.55, 0.45))
	box(ci, x + 1.17, front - 1.89, 0.22, 0.83, Color(0.88, 0.55, 0.45))
	box(ci, x + 0.90, front - 1.89, 0.06, 0.83, INK)
	block(ci, x + 0.32, front - 1.02, 1.2, 0.18, Color(0.86, 0.84, 0.78))
	# A ring buoy, a net and its floats on the other side.
	var bx := x + w - 0.95
	for a in 12:
		var turn := TAU * float(a) / 12.0
		box(ci, bx + cos(turn) * 0.36 - 0.1, front - 1.75 + sin(turn) * 0.36 - 0.1, 0.2, 0.2, Color(0.85, 0.25, 0.2) if a % 3 == 0 else Color(0.95, 0.93, 0.88))
	for i in 5:
		box(ci, x + w - 1.45 + 0.24 * float(i), front - 0.95 + 0.06 * float((i * 2) % 3), 0.05, 0.6, Color(0.75, 0.68, 0.5))
		box(ci, x + w - 1.5 + 0.24 * float(i), front - 1.0 + 0.06 * float((i * 2) % 3), 0.16, 0.14, [Color(0.95, 0.6, 0.2), Color(0.9, 0.3, 0.25)][i % 2])
	if home:
		block(ci, cx - 0.62, front - 2.72, 1.24, 0.46, Color(0.93, 0.88, 0.74))
		box(ci, cx - 0.36, front - 2.56, 0.56, 0.17, Color(0.24, 0.42, 0.58))
		box(ci, cx + 0.20, front - 2.62, 0.13, 0.29, Color(0.24, 0.42, 0.58))
		box(ci, cx - 0.27, front - 2.53, 0.07, 0.07, Color.WHITE)


## Patras's castle over the upper town (2026-12-22) and the long St Nicholas
## stairs that climb to it between the houses. The number of flights, the
## houses and the walls' outline are design fills
## (en.wikipedia.org/wiki/Patras, Patras_Castle).
static func castle_stairs(ci: CanvasItem, footprint: Rect2, lit: bool) -> void:
	var front := footprint.end.y
	var x := footprint.position.x
	var w := footprint.size.x
	var cx := footprint.get_center().x
	var green := Color(0.48, 0.56, 0.36)
	var wall := Color(0.76, 0.68, 0.54)
	box(ci, x, footprint.position.y, w, footprint.size.y, green)
	# The hilltop: pines, the long wall, its towers and the keep.
	for k in int(w / 1.6):
		box(ci, x + 0.4 + k * 1.6, front - 5.6 - float(k % 3) * 0.12, 1.1, 0.7, Color(0.24, 0.4, 0.28))
	block(ci, cx - w * 0.36, front - 6.6, w * 0.72, 1.7, wall)
	var bx := cx - w * 0.36
	while bx < cx + w * 0.36 - 0.3:
		box(ci, bx, front - 7.0, 0.4, 0.42, wall)
		bx += 0.8
	for share: float in [-0.36, -0.16, 0.18]:
		_fort_tower(ci, cx + w * share, front - 4.9, 1.7, 2.7, wall)
	_fort_tower(ci, cx + w * 0.35, front - 4.9, 2.6, 3.4, wall)
	# The upper town on both slopes, row under row.
	var colours: Array[Color] = [Color(0.95, 0.92, 0.84), Color(0.93, 0.8, 0.6), Color(0.86, 0.7, 0.6), Color(0.84, 0.87, 0.86)]
	var tile := Color(0.74, 0.4, 0.28)
	var n := 0
	for row in 3:
		var foot := front - 3.4 + row * 1.7
		for side: float in [-1.0, 1.0]:
			var hx := x + 0.2 if side < 0.0 else cx + 2.7
			var limit := cx - 2.7 if side < 0.0 else footprint.end.x - 0.2
			while hx < limit - 1.8:
				var hw := minf(2.6 + float((n * 5) % 3) * 0.5, limit - hx)
				var c := colours[n % colours.size()]
				block(ci, hx - 0.1, foot - 2.0, hw + 0.1, 0.4, tile)
				block(ci, hx, foot - 1.6, hw - 0.1, 1.6, c)
				for k in 2:
					var glow := lit and (n + k) % 3 != 0
					box(ci, hx + hw * (0.28 + k * 0.4) - 0.2, foot - 1.2, 0.4, 0.55, LIT_WINDOW if glow else GLASS)
				hx += hw
				n += 1
	# The stairs: flights with a landing between, narrowing as they climb.
	var stone := Color(0.88, 0.85, 0.78)
	for i in 14:
		var y := front - 0.36 * (i + 1)
		var half := 2.2 - i * 0.07
		if i % 5 == 4:
			box(ci, cx - half - 0.25, y, 2.0 * half + 0.5, 0.36, stone.darkened(0.1))
			continue
		box(ci, cx - half, y, 2.0 * half, 0.36, stone)
		box(ci, cx - half, y + 0.24, 2.0 * half, 0.12, stone.darkened(0.28))
	for side: float in [-1.0, 1.0]:
		px_line(ci, Vector2(cx + side * 2.3, front), Vector2(cx + side * 1.35, front - 5.0), stone.darkened(0.45))


## The Cathedral of St Andrew in Patras (2026-12-22), one of the largest
## churches of Greece: a cross of pale walls with rows of arched windows, a
## large dome in the middle under a gold cross, and twelve small domes round
## it for the Apostles; the seven that face the sea are drawn. For
## recognition, not survey
## (en.wikipedia.org/wiki/Cathedral_of_Saint_Andrew,_Patras).
static func st_andrew(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var cx := footprint.get_center().x
	var w := footprint.size.x
	var stone := Color(0.93, 0.87, 0.74)
	var trim := Color(0.78, 0.52, 0.38)
	var gold := Color(0.95, 0.78, 0.3)
	box(ci, footprint.position.x, footprint.position.y, w, footprint.size.y, Color(0.74, 0.72, 0.66))
	for k in 4:
		var tx := footprint.position.x + 0.9 + (k % 2) * 1.6 + float(int(k / 2.0)) * (w - 3.4)
		box(ci, tx - 0.6, front - 2.6, 1.2, 1.7, Color(0.28, 0.46, 0.3))
		box(ci, tx - 0.1, front - 0.9, 0.2, 0.7, Color(0.4, 0.3, 0.2))
	# Domes at the back and on the arms, then the great one between them.
	for off: float in [-3.3, 3.3]:
		_small_dome(ci, cx + off, front - 4.9, gold)
	block(ci, cx - 2.3, front - 6.3, 4.6, 1.9, stone)
	for k in 6:
		box(ci, cx - 2.0 + k * 0.72, front - 6.0, 0.4, 1.0, GLASS)
	box(ci, cx - 2.45, front - 6.45, 4.9, 0.22, trim)
	for i in 10:
		var r := 2.3 * sqrt(maxf(1.0 - pow(float(i) / 10.0, 2.0), 0.0))
		box(ci, cx - r, front - 6.65 - i * 0.2, 2.0 * r, 0.22, LEAD.lightened(0.16 if i % 2 == 0 else 0.06))
	box(ci, cx - 0.07, front - 9.5, 0.14, 1.0, gold)
	box(ci, cx - 0.32, front - 9.2, 0.64, 0.14, gold)
	# The body: two side wings and the front with its three doors.
	for side: float in [-1.0, 1.0]:
		var bx := cx + side * 5.6 - 2.4
		block(ci, bx, front - 3.5, 4.8, 3.5, stone.darkened(0.05))
		box(ci, bx - 0.1, front - 3.6, 5.0, 0.2, trim)
		for k in 3:
			box(ci, bx + 0.7 + k * 1.3, front - 2.6, 0.6, 1.4, GLASS)
			box(ci, bx + 0.8 + k * 1.3, front - 2.74, 0.4, 0.16, GLASS)
		_small_dome(ci, cx + side * 6.9, front - 3.5, gold)
		_small_dome(ci, cx + side * 4.6, front - 3.5, gold)
	block(ci, cx - 3.3, front - 4.6, 6.6, 4.6, stone)
	box(ci, cx - 3.4, front - 4.7, 6.8, 0.22, trim)
	for i in 4:
		box(ci, cx - 2.0 + i * 0.5, front - 4.9 - i * 0.18, 4.0 - i, 0.2, stone.lightened(0.15))
	for k in 5:
		box(ci, cx - 2.7 + k * 1.2, front - 3.9, 0.6, 1.3, GLASS)
		box(ci, cx - 2.6 + k * 1.2, front - 4.04, 0.4, 0.16, GLASS)
	box(ci, cx - 3.2, front - 2.3, 6.4, 0.12, trim)
	for k in 3:
		box(ci, cx - 2.35 + k * 1.85, front - 1.7, 1.0, 1.7, Color(0.42, 0.26, 0.18))
		box(ci, cx - 2.15 + k * 1.85, front - 1.86, 0.6, 0.18, Color(0.42, 0.26, 0.18))


static func _small_dome(ci: CanvasItem, cx: float, foot: float, gold: Color) -> void:
	block(ci, cx - 0.6, foot - 0.9, 1.2, 0.9, Color(0.95, 0.9, 0.78))
	box(ci, cx - 0.15, foot - 0.7, 0.3, 0.55, INK)
	for i in 4:
		var r := 0.65 * sqrt(maxf(1.0 - pow(float(i) / 4.0, 2.0), 0.0))
		box(ci, cx - r, foot - 1.05 - i * 0.16, 2.0 * r, 0.18, LEAD.lightened(0.12))
	box(ci, cx - 0.05, foot - 1.95, 0.1, 0.4, gold)
	box(ci, cx - 0.15, foot - 1.85, 0.3, 0.08, gold)


## Patras's Faros (2026-12-22): the harbour's old lighthouse stood on the
## St Nicholas pier until 1972; this one was built in 1999 on the waterfront
## opposite St Andrew's and is a landmark only, so no lamp turns in it. A
## square house with a round stone tower on it; its details are design fills
## (en.wikipedia.org/wiki/Patras_Lighthouse).
static func faros(ci: CanvasItem, footprint: Rect2, lit: bool) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var stone := Color(0.86, 0.8, 0.68)
	shadow(ci, base, 4.0)
	block(ci, base.x - 1.9, base.y - 2.2, 3.8, 2.2, stone)
	box(ci, base.x - 2.0, base.y - 2.3, 4.0, 0.22, stone.lightened(0.25))
	box(ci, base.x + 1.45, base.y - 2.0, 0.36, 1.9, stone.darkened(0.16))
	box(ci, base.x - 0.35, base.y - 1.5, 0.7, 1.5, Color(0.36, 0.26, 0.2))
	for side: float in [-1.0, 1.0]:
		box(ci, base.x + side * 1.15 - 0.22, base.y - 1.5, 0.44, 0.6, LIT_WINDOW if lit else GLASS)
	block(ci, base.x - 0.85, base.y - 6.4, 1.7, 4.2, stone.lightened(0.1))
	box(ci, base.x + 0.35, base.y - 6.3, 0.4, 4.0, stone.darkened(0.12))
	for k in 3:
		box(ci, base.x - 0.12, base.y - 3.1 - k * 1.2, 0.24, 0.45, INK)
	block(ci, base.x - 1.15, base.y - 6.75, 2.3, 0.35, stone.darkened(0.2))
	block(ci, base.x - 0.6, base.y - 7.6, 1.2, 0.85, GLASS)
	block(ci, base.x - 0.8, base.y - 7.95, 1.6, 0.35, Color(0.3, 0.46, 0.44))
	box(ci, base.x - 0.05, base.y - 8.4, 0.1, 0.45, INK)


## The cliffs under Maro (2026-12-22): a face of ochre crags from the village
## down to the shore, seen from the sea, with scrub on its top edge and ledges.
static func cliff(ci: CanvasItem, footprint: Rect2, seed_value: int, rock: Color = Color(0.74, 0.62, 0.45)) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var scrub := Color(0.4, 0.5, 0.26)
	var top := footprint.position.y
	var h := footprint.size.y
	var x0 := footprint.position.x
	var x1 := footprint.end.x
	box(ci, x0, top, footprint.size.x, h, rock.darkened(0.42))
	# Rows of crags, each standing a little in front of the one above it.
	var rows := 4
	for row in rows:
		var y := top + float(row) * h / rows
		var x := x0
		while x < x1:
			var w := rng.randf_range(1.3, 3.4)
			var left := maxf(x - rng.randf_range(0.1, 0.4), x0)
			var right := minf(x + w, x1)
			var rise := rng.randf_range(-0.3, 0.35) if row > 0 else 0.0
			if right - left > 0.7:
				_crag(ci, Rect2(left, y + rise, right - left, footprint.end.y - y - rise), rock.darkened(0.05 * (rows - 1 - row)).lightened(rng.randf_range(0.0, 0.1)), rng)
				if row > 0 and rng.randf() < 0.22:
					box(ci, left + 0.4, y + rise - 0.1, 0.8, 0.35, scrub.darkened(0.15))
					box(ci, left + 0.55, y + rise - 0.22, 0.45, 0.2, scrub.lightened(0.12))
			x += w
	var gx := x0
	while gx < x1:
		var gw := minf(rng.randf_range(0.4, 1.1), x1 - gx)
		box(ci, gx, top, gw, rng.randf_range(0.2, 0.6), scrub.lightened(rng.randf_range(0.0, 0.14)))
		gx += gw


## One crag of a cliff: its upper corners worn off, the top edge in the light,
## the right side in shade, a crack or two in its face.
static func _crag(ci: CanvasItem, r: Rect2, c: Color, rng: RandomNumberGenerator) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	box(ci, x + 0.3, y, w - 0.6, 0.2, c.lightened(0.2))
	box(ci, x + 0.12, y + 0.2, w - 0.24, 0.2, c.lightened(0.08))
	box(ci, x, y + 0.4, w, r.size.y - 0.4, c)
	box(ci, x + w - 0.3, y + 0.35, 0.3, r.size.y - 0.35, c.darkened(0.26))
	box(ci, x, y + 0.5, 0.12, r.size.y - 0.5, c.lightened(0.12))
	for k in 2:
		var cx := x + rng.randf_range(0.3, maxf(w - 0.7, 0.35))
		box(ci, cx, y + 0.45 + k * 0.3, 0.0625, 0.3, c.darkened(0.3))
		box(ci, cx + 0.0625, y + 0.7 + k * 0.3, 0.25, 0.0625, c.darkened(0.3))


## Stone steps down a cliff (2026-12-22): treads across a path of kind "pier"
## whose look is "steps".
static func steps(ci: CanvasItem, r: Rect2) -> void:
	var y := r.position.y + 1.2
	while y < r.end.y - 0.4:
		box(ci, r.position.x + 0.3, y, r.size.x - 0.6, 0.12, Color(0.92, 0.89, 0.82))
		box(ci, r.position.x + 0.3, y + 0.12, r.size.x - 0.6, 0.16, Color(0.36, 0.34, 0.32, 0.7))
		y += 0.65


## Puerto Banús's quay (2026-12-19): the port was built to look like a
## traditional Andalusian village, so its row is whitewashed houses under red
## tile roofs, with bougainvillea climbing the walls. Drawn for recognition,
## not survey (en.wikipedia.org/wiki/Puerto_Banús).
static func white_village(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var whites: Array[Color] = [Color(0.95, 0.94, 0.9), Color(0.97, 0.95, 0.9), Color(0.93, 0.91, 0.86), Color(0.96, 0.92, 0.84)]
	house_row(ci, footprint, seed_value, "", lit, whites)
	# Bougainvillea: a magenta cluster climbing every other house corner.
	var x := footprint.position.x + 3.6
	var i := seed_value
	while x < footprint.end.x - 1.0:
		if i % 2 == 0:
			for k in 5:
				var fy := footprint.end.y - 2.2 - float(k) * 0.55
				box(ci, x - 0.35 + float(k % 2) * 0.2, fy, 0.5, 0.45, Color(0.82, 0.2, 0.5) if k % 3 != 1 else Color(0.62, 0.12, 0.38))
			box(ci, x - 0.05, footprint.end.y - 2.0, 0.1, 1.8, Color(0.36, 0.26, 0.18))
		x += 4.0 + float(i % 3)
		i += 1


## A Canary palm (Phoenix canariensis): a thick trunk with the scars of its
## old leaves and a round, heavy crown of arching fronds.
static func canary_palm(ci: CanvasItem, foot: Vector2, high: float, seed_value: int) -> void:
	var leaf := Color(0.30, 0.48, 0.24) if seed_value % 2 == 0 else Color(0.36, 0.53, 0.26)
	shadow(ci, foot, 1.6)
	var y := 0.0
	while y < high:
		box(ci, foot.x - 0.24, foot.y - y - 0.25, 0.48, 0.25, Color(0.50, 0.38, 0.27) if int(y * 4.0) % 2 == 0 else Color(0.42, 0.31, 0.22))
		y += 0.25
	var top := foot - Vector2(0.0, high)
	for pass_ in 2:
		for i in 22:
			# An outer ring of long fronds that hang, an inner one that stands up.
			var inner := i >= 11
			var a := PI * (-0.06 + 1.12 * (i % 11) / 10.0)
			var long := 1.35 if inner else 2.0
			for k in 10:
				var u := (k + 1) / 10.0
				var tip := top + Vector2(-cos(a) * long * u, -sin(a) * (1.7 if inner else 1.25) * u + (0.75 if inner else 1.35) * u * u)
				var r := 0.26 * (1.0 - u * 0.5)
				if pass_ == 0:
					box(ci, tip.x - r - 0.0625, tip.y - r - 0.0625, r * 2.0 + 0.125, r * 1.4 + 0.125, INK)
				else:
					box(ci, tip.x - r, tip.y - r, r * 2.0, r * 1.4, leaf.lightened(0.14) if i % 2 == 0 else leaf.darkened(0.12))
	for i in 3:
		box(ci, top.x - 0.35 + i * 0.25, top.y + 0.1, 0.2, 0.2, Color(0.86, 0.58, 0.22))


## The Torre del Conde of San Sebastián de La Gomera (2026-12-24): the tower
## Hernán Peraza the Elder had built between 1447 and 1450, stone and
## whitewash, alone in its park among the palms. The colour of its corners and
## the number of its slits are design fills
## (en.wikipedia.org/wiki/Torre_del_Conde).
static func torre_conde(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var front := footprint.end.y
	var cx := footprint.get_center().x
	var white := Color(0.94, 0.91, 0.84)
	var red := Color(0.62, 0.36, 0.27)
	# The lawns of the park, a path to the door and low hedges.
	box(ci, footprint.position.x, footprint.position.y, footprint.size.x, footprint.size.y, Color(0.44, 0.60, 0.32))
	for k in 5:
		box(ci, footprint.position.x + 0.4 + k * footprint.size.x * 0.2, footprint.position.y + 0.6 + (k % 3) * 1.4, footprint.size.x * 0.12, 0.25, Color(0.50, 0.66, 0.36))
	box(ci, cx - 0.9, front - 1.5, 1.8, 1.5, Color(0.84, 0.72, 0.56))
	for side: float in [-1.0, 1.0]:
		var hx := cx + side * (footprint.size.x * 0.25 + 0.6) - footprint.size.x * 0.25 + 0.6
		block(ci, hx, front - 0.7, footprint.size.x * 0.5 - 1.8, 0.55, Color(0.30, 0.46, 0.26))
	for k in 2:
		canary_palm(ci, Vector2(cx - 5.6 - k * 4.2, front - 1.0 - k * 0.9), 3.2 + k * 0.7, seed_value + k)
		canary_palm(ci, Vector2(cx + 5.4 + k * 4.4, front - 1.1 - (1 - k) * 0.8), 3.7 - k * 0.6, seed_value + k + 1)
	# The tower: a square block, whitewashed, with bare stone at its corners
	# and round its openings, and a low roof set back behind the parapet.
	var foot := front - 1.4
	shadow(ci, Vector2(cx, foot), 5.4)
	block(ci, cx - 1.7, foot - 8.0, 3.4, 0.7, Color(0.62, 0.34, 0.25))
	block(ci, cx - 2.3, foot - 7.4, 4.6, 7.4, white)
	box(ci, cx + 1.0, foot - 7.3, 1.2, 7.2, white.darkened(0.12))
	for side: float in [-2.3, 1.9]:
		var y := foot - 7.3
		var i := 0
		while y < foot - 0.1:
			box(ci, cx + side + (0.0 if side < 0.0 or i % 2 == 0 else -0.2), y, 0.4 + 0.2 * float(i % 2 == 1), 0.42, red.lightened(0.06 * (i % 3)))
			y += 0.46
			i += 1
	box(ci, cx - 2.4, foot - 7.55, 4.8, 0.25, red)
	for row in 3:
		for k in (2 if row != 1 else 1):
			var wx := cx - 0.95 + k * 1.5 if row != 1 else cx - 0.2
			box(ci, wx - 0.12, foot - 6.5 + row * 1.7, 0.64, 0.95, red)
			box(ci, wx, foot - 6.35 + row * 1.7, 0.4, 0.7, INK)
	box(ci, cx - 0.55, foot - 1.5, 1.1, 1.5, red)
	box(ci, cx - 0.4, foot - 1.3, 0.8, 1.3, Color(0.36, 0.22, 0.14))


## A street of a Canary town: low houses in strong colours under tiled roofs,
## with balconies of dark wood. Drawn for recognition, not survey.
static func canary_town(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var paint: Array[Color] = [Color(0.93, 0.76, 0.42), Color(0.95, 0.92, 0.85), Color(0.83, 0.50, 0.38), Color(0.55, 0.70, 0.78), Color(0.94, 0.84, 0.66), Color(0.72, 0.46, 0.50), Color(0.62, 0.74, 0.58)]
	house_row(ci, footprint, seed_value, "", lit, paint)
	var wood := Color(0.36, 0.23, 0.15)
	var x := footprint.position.x
	var i := seed_value
	while x < footprint.end.x - 0.5:
		var w := minf(4.0 + float(i % 3), footprint.end.x - x)
		if i % 2 == 0 and w > 3.5:
			var y := footprint.end.y - 3.35
			block(ci, x + 0.7, y, w - 1.4, 0.75, wood)
			var bx := x + 0.85
			while bx < x + w - 0.85:
				box(ci, bx, y + 0.12, 0.08, 0.5, wood.lightened(0.28))
				bx += 0.25
			box(ci, x + 0.6, y - 0.08, w - 1.2, 0.12, wood.lightened(0.18))
			for side: float in [x + 0.75, x + w - 0.9]:
				box(ci, side, y - 1.35, 0.12, 1.3, wood)
			box(ci, x + 0.55, y - 1.5, w - 1.1, 0.18, wood.lightened(0.1))
		x += w
		i += 1


## Saint-Malo (2026-12-24): grey-gold granite under slate. Its colours, the
## number of its houses and windows and what stands beside what are design fills
## (en.wikipedia.org/wiki/Saint-Malo).
const GRANITE := Color(0.71, 0.67, 0.60)
const SLATE := Color(0.33, 0.38, 0.46)


## A steep roof of slate that steps in from the eaves (foot_y) to its ridge.
static func slate_roof(ci: CanvasItem, x: float, w: float, foot_y: float, h: float, slope: float) -> void:
	var rows := int(h / 0.125)
	for k in rows:
		var u := float(k) / rows
		var cut := slope * u
		var y := foot_y - (k + 1) * 0.125
		box(ci, x + cut - 0.0625, y, w - 2.0 * cut + 0.125, 0.125, INK)
		box(ci, x + cut, y, w - 2.0 * cut, 0.125, SLATE.darkened(0.10) if k % 3 == 2 else SLATE.lightened(0.05 * u))
	box(ci, x + slope, foot_y - rows * 0.125 - 0.0625, w - 2.0 * slope, 0.0625, INK)


## Courses of stone on a wall: a few blocks a shade lighter or darker.
static func stone_wall(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color, seed_value: int) -> void:
	block(ci, x, y, w, h, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in int(w * h * 1.6):
		var bx := x + 0.1 + rng.randf() * maxf(w - 0.7, 0.0)
		var by := y + 0.12 + floorf(rng.randf() * maxf(h - 0.4, 0.0) / 0.25) * 0.25
		box(ci, bx, by, rng.randf_range(0.25, 0.5), 0.1875, c.lightened(0.08) if rng.randf() < 0.5 else c.darkened(0.08))


## One tall house of the walled city: granite, rows of small-paned windows in
## white frames, a string course at each floor, dormers and a chimney at each end.
static func malo_house(ci: CanvasItem, x: float, w: float, foot_y: float, floors: int, tint: Color, seed_value: int, lit: bool) -> void:
	var h := floors * 1.25 + 0.35
	var top := foot_y - h
	slate_roof(ci, x, w, top, 1.75, 0.55)
	for side: float in [x + 0.05, x + w - 0.75]:
		block(ci, side, top - 2.5, 0.7, 1.9, tint.darkened(0.06))
		box(ci, side + 0.1, top - 2.65, 0.18, 0.16, Color(0.66, 0.36, 0.26))
		box(ci, side + 0.42, top - 2.65, 0.18, 0.16, Color(0.66, 0.36, 0.26))
	stone_wall(ci, x, top, w, h, tint, seed_value)
	box(ci, x + 0.06, top + 0.06, w - 0.12, 0.14, tint.lightened(0.16))
	var across := maxi(int((w - 0.5) / 1.05), 1)
	var step := (w - 0.5) / across
	for f in floors:
		var y := top + 0.35 + f * 1.25
		if f > 0:
			box(ci, x + 0.06, y - 0.14, w - 0.12, 0.0625, tint.darkened(0.16))
		for k in across:
			var wx := x + 0.25 + (k + 0.5) * step - 0.28
			box(ci, wx - 0.0625, y - 0.0625, 0.6875, 0.9375, Color(0.95, 0.95, 0.92))
			var on := lit and (seed_value * 7 + f * 5 + k * 3) % 4 != 0
			box(ci, wx, y, 0.5625, 0.8125, LIT_WINDOW if on else GLASS)
			box(ci, wx + 0.25, y, 0.0625, 0.8125, Color(0.95, 0.95, 0.92))
			for bar in 2:
				box(ci, wx, y + 0.25 + bar * 0.25, 0.5625, 0.0625, Color(0.95, 0.95, 0.92))
	if w >= 3.0:
		for k in maxi(int(w / 2.2), 1):
			var dx := x + w * (k + 1.0) / (int(w / 2.2) + 1.0) - 0.4
			block(ci, dx, top - 1.05, 0.8, 0.85, tint.lightened(0.05))
			box(ci, dx + 0.19, top - 0.9, 0.42, 0.6, LIT_WINDOW if lit and (seed_value + k) % 2 == 0 else GLASS)
			block(ci, dx - 0.1, top - 1.25, 1.0, 0.25, SLATE.darkened(0.12))


## The villas along the Sillon: granite and cream fronts with painted
## shutters and gables, each behind a low wall and a hedge.
static func malo_houses(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var front := footprint.end.y
	var walls: Array[Color] = [GRANITE, Color(0.90, 0.87, 0.79), GRANITE.lightened(0.10), Color(0.84, 0.80, 0.74)]
	var paint: Array[Color] = [Color(0.29, 0.47, 0.62), Color(0.62, 0.24, 0.24), Color(0.30, 0.48, 0.42), Color(0.90, 0.92, 0.92)]
	var x := footprint.position.x
	var i := seed_value
	box(ci, x, front - 1.0, footprint.size.x, 1.0, Color(0.40, 0.55, 0.33))
	while x < footprint.end.x - 1.0:
		var w := 5.0 + float(i % 3) * 0.8
		if footprint.end.x - x - w < 4.0:
			w = footprint.end.x - x
		var c := walls[i % 4]
		var shutter := paint[(i * 3) % 4]
		var hx := x + 0.35
		var hw := w - 0.7
		var foot := front - 0.55
		var h := 3.6 + float(i % 2) * 0.7
		slate_roof(ci, hx - 0.15, hw + 0.3, foot - h, 1.6, 0.8)
		block(ci, hx + hw - 1.0, foot - h - 2.1, 0.6, 1.5, c.darkened(0.08))
		stone_wall(ci, hx, foot - h, hw, h, c, i * 11)
		# A gable over one half of the front.
		var gw := hw * 0.46
		for k in 14:
			var cut := gw * 0.5 * k / 14.0
			box(ci, hx + cut - 0.0625, foot - h - (k + 1) * 0.125, gw - 2.0 * cut + 0.125, 0.125, INK)
			box(ci, hx + cut + 0.0625, foot - h - (k + 1) * 0.125, maxf(gw - 2.0 * cut - 0.125, 0.0), 0.125, c)
		box(ci, hx + gw * 0.5 - 0.22, foot - h - 0.75, 0.44, 0.6, LIT_WINDOW if lit else GLASS)
		for f in 2:
			var y := foot - h + 0.4 + f * 1.65
			for k in 3:
				var wx := hx + (0.5 + k) * hw / 3.0 - 0.35
				if f == 1 and k == 2:
					block(ci, wx - 0.02, foot - 1.75, 0.8, 1.75, shutter.darkened(0.1))
					box(ci, wx + 0.12, foot - 1.6, 0.5, 0.5, GLASS)
					continue
				box(ci, wx - 0.25, y, 0.25, 1.05, shutter)
				box(ci, wx + 0.7, y, 0.25, 1.05, shutter)
				box(ci, wx - 0.02, y - 0.06, 0.74, 1.16, Color(0.95, 0.95, 0.92))
				box(ci, wx + 0.05, y, 0.6, 1.0, LIT_WINDOW if lit and (i + f + k) % 3 != 0 else GLASS)
				box(ci, wx + 0.32, y, 0.0625, 1.0, Color(0.95, 0.95, 0.92))
		# The low wall, its gate and blue hydrangeas over it.
		stone_wall(ci, x, front - 0.6, w, 0.6, GRANITE.darkened(0.06), i * 5)
		box(ci, hx + hw * 0.78, front - 0.6, 0.7, 0.6, shutter)
		for k in 5:
			var bx := x + 0.5 + k * (w * 0.6 / 5.0)
			disc(ci, Vector2(bx, front - 0.72), 0.24, Color(0.33, 0.50, 0.32))
			disc(ci, Vector2(bx + 0.06, front - 0.80), 0.14, Color(0.52, 0.58, 0.86) if (i + k) % 3 != 0 else Color(0.80, 0.56, 0.76))
		x += w
		i += 1


## A round tower of the castle or a gate: shaded stone, slits, a parapet on
## corbels and, where cone is set, a slate cap.
static func malo_tower(ci: CanvasItem, cx: float, foot_y: float, w: float, h: float, cone: float, seed_value: int) -> void:
	var x := cx - w * 0.5
	stone_wall(ci, x, foot_y - h, w, h, GRANITE, seed_value)
	box(ci, x + 0.0625, foot_y - h + 0.0625, w * 0.16, h - 0.125, GRANITE.lightened(0.13))
	box(ci, x + w * 0.74, foot_y - h + 0.0625, w * 0.26 - 0.0625, h - 0.125, Color(0.30, 0.27, 0.30, 0.30))
	block(ci, x - 0.2, foot_y - h - 0.6, w + 0.4, 0.7, GRANITE.lightened(0.05))
	var bx := x - 0.1
	while bx < x + w + 0.05:
		box(ci, bx, foot_y - h + 0.1, 0.16, 0.2, GRANITE.darkened(0.30))
		bx += 0.375
	for k in 2:
		box(ci, cx - 0.1 + (k * 2 - 1) * w * 0.12, foot_y - h * (0.72 - k * 0.32), 0.1875, 0.625, INK)
	if cone > 0.0:
		slate_roof(ci, x + 0.1, w - 0.2, foot_y - h - 0.6, cone, w * 0.5 - 0.25)
		box(ci, cx - 0.04, foot_y - h - cone - 1.1, 0.08, 0.6, INK)
	else:
		bx = x - 0.15
		while bx < x + w:
			block(ci, bx, foot_y - h - 0.95, 0.45, 0.4, GRANITE.lightened(0.05))
			bx += 0.7


## A flag on its pole, blue with a white cross and a red corner: a design fill.
static func malo_flag(ci: CanvasItem, foot: Vector2, high: float) -> void:
	box(ci, foot.x - 0.05, foot.y - high, 0.1, high, INK)
	block(ci, foot.x + 0.05, foot.y - high, 1.5, 0.9375, Color(0.30, 0.45, 0.68))
	box(ci, foot.x + 0.1125, foot.y - high + 0.0625, 0.5, 0.3125, Color(0.76, 0.26, 0.26))
	box(ci, foot.x + 0.1125, foot.y - high + 0.375, 1.375, 0.1875, Color(0.95, 0.95, 0.92))
	box(ci, foot.x + 0.6125, foot.y - high + 0.0625, 0.1875, 0.8125, Color(0.95, 0.95, 0.92))


## The castle at the gate of the walled city: a curtain wall between round
## towers, the great keep behind it.
static func malo_castle(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var cx := footprint.get_center().x
	box(ci, x0, front - 1.4, w, 1.4, Color(0.42, 0.56, 0.34))
	malo_house(ci, cx - 5.4, 4.2, front - 3.6, 2, GRANITE.lightened(0.06), seed_value + 2, lit)
	# The keep: a block with a tall roof.
	stone_wall(ci, cx - 0.4, front - 9.4, 5.6, 8.0, GRANITE.darkened(0.03), seed_value + 9)
	slate_roof(ci, cx - 0.7, 6.2, front - 9.4, 2.4, 1.5)
	for k in 6:
		var wx := cx + 0.35 + (k % 3) * 1.65
		box(ci, wx - 0.06, front - 8.56 + int(k / 3.0) * 1.8, 0.62, 1.0, GRANITE.lightened(0.18))
		box(ci, wx, front - 8.5 + int(k / 3.0) * 1.8, 0.5, 0.875, LIT_WINDOW if lit and k % 2 == 0 else INK)
	malo_flag(ci, Vector2(cx + 2.4, front - 11.6), 2.6)
	stone_wall(ci, x0 + 1.6, front - 4.2, w - 3.2, 4.2, GRANITE, seed_value + 4)
	var bx := x0 + 2.0
	while bx < x0 + w - 2.2:
		block(ci, bx, front - 4.65, 0.55, 0.5, GRANITE.lightened(0.05))
		bx += 0.95
	malo_tower(ci, x0 + 2.4, front, 3.8, 5.6, 0.0, seed_value + 1)
	malo_tower(ci, x0 + w - 2.4, front, 3.8, 6.2, 2.6, seed_value + 3)
	# The gate, between two shields of pale stone.
	block(ci, cx - 1.2, front - 2.9, 2.4, 2.9, GRANITE.lightened(0.15))
	disc(ci, Vector2(cx, front - 1.75), 0.75, INK)
	box(ci, cx - 0.75, front - 1.75, 1.5, 1.75, INK)
	box(ci, cx - 0.62, front - 1.6, 0.58, 1.6, Color(0.38, 0.26, 0.18))
	box(ci, cx + 0.04, front - 1.6, 0.58, 1.6, Color(0.38, 0.26, 0.18))


## The walled city: the ramparts along the shore, a gate between two towers,
## and above them the tall granite houses and the spire of the cathedral.
static func malo_walls(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var spire := x0 + w * 0.60
	# The cathedral of St Vincent: a tower and its openwork spire of stone.
	stone_wall(ci, spire - 1.5, front - 10.6, 3.0, 7.0, GRANITE.lightened(0.04), seed_value)
	for k in 2:
		box(ci, spire - 0.95 + k * 1.15, front - 10.1, 0.7, 1.7, INK)
	for k in 36:
		var half := 1.35 * (1.0 - k / 36.0)
		box(ci, spire - half - 0.0625, front - 10.6 - (k + 1) * 0.125, half * 2.0 + 0.125, 0.125, INK)
		box(ci, spire - half, front - 10.6 - (k + 1) * 0.125, half * 1.1, 0.125, GRANITE.lightened(0.16))
		box(ci, spire + half * 0.1, front - 10.6 - (k + 1) * 0.125, half * 0.9, 0.125, GRANITE.darkened(0.08))
	for side: float in [-1.6, 1.2]:
		block(ci, spire + side, front - 11.6, 0.4, 1.2, GRANITE)
	box(ci, spire - 0.04, front - 15.9, 0.08, 0.8, INK)
	# The houses behind the wall, four and five floors high.
	var tints: Array[Color] = [GRANITE, GRANITE.lightened(0.08), GRANITE.darkened(0.05), Color(0.76, 0.70, 0.60)]
	var x := x0
	var i := seed_value
	while x < footprint.end.x - 1.4:
		var hw := minf(3.4 + float((i * 5) % 4) * 0.5, footprint.end.x - x)
		if absf(x + hw * 0.5 - spire) > 2.6:
			malo_house(ci, x, hw, front - 2.6, 3 if i % 3 != 1 else 4, tints[i % 4], i, lit)
		x += hw
		i += 1
	# The rampart: a tall wall, a walk behind its parapet, people on it.
	for k in 7:
		var at := Vector2(x0 + 3.0 + k * w / 7.0 + float((k * 5) % 3), front - 3.35)
		box(ci, at.x, at.y - 0.55, 0.3, 0.6, [Color(0.68, 0.30, 0.28), Color(0.28, 0.40, 0.58), Color(0.86, 0.76, 0.42), Color(0.40, 0.52, 0.40)][k % 4])
		box(ci, at.x + 0.05, at.y - 0.8, 0.2, 0.25, Color(0.86, 0.68, 0.54))
	stone_wall(ci, x0, front - 3.4, w, 3.4, GRANITE.darkened(0.04), seed_value + 21)
	box(ci, x0, front - 2.95, w, 0.12, GRANITE.darkened(0.25))
	box(ci, x0, front - 3.34, w, 0.12, GRANITE.lightened(0.12))
	box(ci, x0, front - 0.35, w, 0.3, GRANITE.darkened(0.18))
	var sx := x0 + 2.0
	while sx < footprint.end.x - 1.0:
		box(ci, sx, front - 2.4, 0.2, 0.5, INK)
		sx += 4.0
	# The gate.
	var gate := x0 + w * 0.26
	malo_tower(ci, gate - 2.6, front, 2.8, 4.4, 0.0, seed_value + 31)
	malo_tower(ci, gate + 2.6, front, 2.8, 4.4, 0.0, seed_value + 32)
	block(ci, gate - 1.2, front - 3.9, 2.4, 3.9, GRANITE.lightened(0.08))
	disc(ci, Vector2(gate, front - 1.8), 0.85, INK)
	box(ci, gate - 0.85, front - 1.8, 1.7, 1.8, INK)
	box(ci, gate - 0.45, front - 3.5, 0.9, 0.7, Color(0.90, 0.86, 0.76))


## The Fort National on its rock off the walls (Vauban's plans, 1689): a low
## fort of granite, dry at low tide.
static func fort_national(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var cx := footprint.get_center().x
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rock := Color(0.86, 0.80, 0.74)
	var weed := Color(0.62, 0.68, 0.42)
	for row in 4:
		var count := 15 - absi(row - 1)
		for k in count:
			var u := (k + 0.5) / count
			var at := Vector2(x0 + w * u + rng.randf_range(-0.2, 0.2), front - 2.7 + row * 0.8 * sqrt(sin(PI * u)))
			_boulder(ci, at, rng.randi(), (weed if row == 3 or rng.randf() < 0.15 else rock).darkened(0.12 * rng.randf()))
	var foot := front - 2.3
	malo_house(ci, cx - 3.0, 6.0, foot - 1.7, 1, GRANITE.lightened(0.05), seed_value, false)
	stone_wall(ci, x0 + 1.8, foot - 2.6, w - 3.6, 2.6, GRANITE.darkened(0.05), seed_value + 3)
	box(ci, x0 + 1.86, foot - 2.2, w - 3.72, 0.1, GRANITE.darkened(0.26))
	var bx := x0 + 2.0
	while bx < x0 + w - 2.4:
		block(ci, bx, foot - 3.0, 0.7, 0.5, GRANITE)
		bx += 1.15
	for side: float in [x0 + 1.9, x0 + w - 1.9]:
		stone_wall(ci, side - 1.0, foot - 3.2, 2.0, 3.2, GRANITE, seed_value + int(side))
		block(ci, side - 0.35, foot - 4.2, 0.7, 1.0, GRANITE.lightened(0.06))
		block(ci, side - 0.45, foot - 4.5, 0.9, 0.35, SLATE)
	block(ci, cx - 0.9, foot - 2.1, 1.8, 2.1, GRANITE.lightened(0.12))
	block(ci, cx - 0.55, foot - 1.6, 1.1, 1.6, Color(0.34, 0.24, 0.18))
	malo_flag(ci, Vector2(cx + 4.0, foot - 2.6), 3.2)


## A row of oak trunks driven into the beach against the waves: the
## "brise-lames" of the Sillon (early 19th century, tourismebretagne.com).
static func oak_posts(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cx := footprint.get_center().x
	var y := footprint.position.y + 0.4
	while y <= footprint.end.y:
		var h := rng.randf_range(0.9, 1.5)
		var x := cx - 0.22 + rng.randf_range(-0.12, 0.12)
		var oak := Color(0.35, 0.27, 0.21).lightened(rng.randf_range(0.0, 0.14))
		box(ci, x + 0.3, y - 0.12, 0.7, 0.2, Color(0.1, 0.1, 0.15, 0.22))
		block(ci, x, y - h, 0.44, h, oak)
		box(ci, x + 0.0625, y - h + 0.0625, 0.125, h - 0.125, oak.lightened(0.2))
		box(ci, x + 0.0625, y - h + 0.0625, 0.3125, 0.125, oak.lightened(0.32))
		box(ci, x + 0.0625, y - 0.45, 0.3125, 0.4, Color(0.24, 0.30, 0.18))
		y += 0.62


## Les Anses-d'Arlet (2026-12-24). A coconut palm with its foot at a point: a
## thin ringed trunk that leans, long feathered fronds and nuts under them.
static func coconut_palm(ci: CanvasItem, foot: Vector2, high: float, seed_value: int) -> void:
	var lean := (1.0 if seed_value % 2 == 0 else -1.0) * (0.9 + 0.3 * (seed_value % 3))
	var leaf := Color(0.30, 0.55, 0.26) if seed_value % 3 == 0 else Color(0.38, 0.62, 0.28)
	shadow(ci, foot, 1.1)
	var steps_n := int(high / 0.125)
	for i in steps_n:
		var u := float(i) / steps_n
		var x := foot.x + lean * u * u
		var half := 0.19 - 0.06 * u
		box(ci, x - half - 0.0625, foot.y - (i + 1) * 0.125, half * 2.0 + 0.125, 0.125, INK)
		box(ci, x - half, foot.y - (i + 1) * 0.125, half * 2.0, 0.125, Color(0.66, 0.56, 0.44) if i % 3 > 0 else Color(0.50, 0.41, 0.31))
	var top := foot + Vector2(lean, -high)
	for pass_ in 2:
		for i in 11:
			var a := PI * (-0.16 + 1.32 * i / 10.0)
			var long := 2.35 + 0.3 * float((i * 7 + seed_value) % 3)
			var c := leaf.lightened(0.12) if i % 2 == 0 else leaf.darkened(0.12)
			for k in 18:
				var u := (k + 1) / 18.0
				var rib := top + Vector2(-cos(a) * long * u, -sin(a) * 1.55 * u + 1.55 * u * u)
				var wide := 0.42 * sin(PI * pow(u, 0.7)) + 0.0625
				if pass_ == 0:
					box(ci, rib.x - 0.125, rib.y - 0.125, 0.25, wide + 0.1875, INK)
				else:
					box(ci, rib.x - 0.0625, rib.y - 0.0625, 0.125, 0.125, c.lightened(0.16))
					box(ci, rib.x - 0.0625, rib.y + 0.0625, 0.125 if k % 3 else 0.0625, wide, c)
	for i in 3:
		disc(ci, top + Vector2(-0.22 + 0.22 * i, 0.2 + 0.08 * (i % 2)), 0.16, INK)
		disc(ci, top + Vector2(-0.22 + 0.22 * i, 0.2 + 0.08 * (i % 2)), 0.11, Color(0.62, 0.52, 0.24))


## The ground of a block of the village: grass, and a thick hedge at its back
## that runs into the hills.
static func green_yard(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var r := footprint
	box(ci, r.position.x, r.position.y - 0.1, r.size.x, r.size.y + 0.1, Color(0.42, 0.60, 0.32))
	box(ci, r.position.x, r.position.y - 0.1, r.size.x, 1.6, Color(0.24, 0.44, 0.27))
	var x := r.position.x
	while x < r.end.x:
		var k := hash(Vector2i(seed_value, int(x * 4.0))) % 7
		var w := minf(0.5, r.end.x - x)
		box(ci, x, r.position.y - 0.4 + 0.0625 * (k % 4), w, 0.4, Color(0.27, 0.50, 0.31))
		box(ci, x, r.position.y + 1.2 + 0.125 * (k % 3), w, 0.4, Color(0.24, 0.44, 0.27))
		if k < 4:
			box(ci, x + 0.125, r.position.y + 0.125 * (k + 1), 0.25, 0.1875, Color(0.34, 0.56, 0.32))
		if k > 4:
			box(ci, x + 0.0625, r.position.y + 2.4 + 0.5 * (k - 4), 0.1875, 0.125, Color(0.50, 0.68, 0.38))
		x += 0.5


## A row of the village's small Creole houses, painted boards under tin roofs
## with louvred shutters, some with a gallery upstairs, and gardens between
## them. Their colours, sizes and order are design fills.
static func creole_houses(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var walls: Array[Color] = [Color(0.98, 0.80, 0.42), Color(0.46, 0.78, 0.78), Color(0.97, 0.95, 0.88), Color(0.95, 0.58, 0.50), Color(0.70, 0.84, 0.56), Color(0.96, 0.74, 0.78), Color(0.56, 0.70, 0.90)]
	var trims: Array[Color] = [Color(0.24, 0.46, 0.52), Color(0.98, 0.97, 0.92), Color(0.86, 0.34, 0.30), Color(0.98, 0.97, 0.92), Color(0.30, 0.42, 0.28), Color(0.44, 0.34, 0.50), Color(0.98, 0.97, 0.92)]
	var tins: Array[Color] = [Color(0.76, 0.32, 0.26), Color(0.56, 0.64, 0.68), Color(0.66, 0.42, 0.30), Color(0.40, 0.56, 0.56)]
	var front := footprint.end.y
	green_yard(ci, footprint, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var x := footprint.position.x + 0.3
	var i := seed_value
	while x < footprint.end.x - 3.4:
		var w := minf(rng.randf_range(4.0, 5.6), footprint.end.x - x - 0.2)
		creole_house(ci, x, w, front - 0.3, 2 if i % 3 == 0 else 1, walls[i % walls.size()], trims[i % trims.size()], tins[(i * 3) % tins.size()], i, lit)
		x += w
		var gap := rng.randf_range(0.7, 1.7)
		if x + gap < footprint.end.x:
			# The garden: a bush in flower, now and then a palm behind the fence.
			if i % 4 == 1:
				coconut_palm(ci, Vector2(x + gap * 0.5, front - 1.2), 4.4, i)
			var bloom: Color = [Color(0.88, 0.30, 0.56), Color(0.96, 0.52, 0.24), Color(0.94, 0.86, 0.36)][i % 3]
			for k in 5:
				disc(ci, Vector2(x + gap * (0.15 + 0.175 * k), front - 0.75 - 0.3 * float(k % 2)), 0.42, Color(0.20, 0.38, 0.20))
			for k in 7:
				box(ci, x + gap * (0.05 + 0.13 * k), front - 1.25 + 0.25 * float((k * 3) % 4), 0.1875, 0.1875, bloom.lightened(0.12 * float(k % 2)))
		x += gap
		i += 1


static func creole_house(ci: CanvasItem, x: float, w: float, foot_y: float, floors: int, wall: Color, trim: Color, tin: Color, seed_value: int, lit: bool) -> void:
	var high := 2.5 if floors == 1 else 4.6
	var top := foot_y - high
	# The boards, one above the other, on a low plinth.
	block(ci, x, top, w, high, wall)
	var y := top + 0.375
	while y < foot_y - 0.3:
		box(ci, x + 0.0625, y, w - 0.125, 0.0625, wall.darkened(0.10))
		y += 0.3125
	box(ci, x + 0.0625, foot_y - 0.25, w - 0.125, 0.25, Color(0.66, 0.62, 0.58))
	# Doors and windows between louvred shutters.
	var bays := 3 if w > 4.7 else 2
	for storey in floors:
		var base := foot_y - 0.25 - storey * 2.2
		for b in bays:
			var cx := x + w * (b + 0.5) / bays
			var door := storey == 0 and b == (seed_value % bays) or storey == 1
			var h := 1.75 if door else 1.05
			var glow := lit and hash(Vector3i(seed_value, storey, b)) % 5 < 3
			var foot := base if door else base - 0.6
			block(ci, cx - 0.34, foot - h, 0.68, h, LIT_WINDOW if glow else (trim.darkened(0.35) if door and storey == 0 else GLASS))
			for side: float in [-0.66, 0.34]:
				block(ci, cx + side, foot - h, 0.32, h, trim)
				var ly := foot - h + 0.1875
				while ly < foot - 0.125:
					box(ci, cx + side + 0.0625, ly, 0.1875, 0.0625, trim.darkened(0.22))
					ly += 0.1875
	if floors == 2:
		# The gallery: a floor, thin posts and a rail before the upstairs doors.
		var deck := foot_y - 2.45
		box(ci, x - 0.2, deck, w + 0.4, 0.1875, INK)
		box(ci, x - 0.2, deck, w + 0.4, 0.125, trim.lightened(0.1))
		box(ci, x - 0.2, deck - 0.75, w + 0.4, 0.125, trim)
		var px := x - 0.1
		while px < x + w + 0.1:
			box(ci, px, deck - 0.7, 0.0625, 0.7, trim)
			px += 0.25
		for k in bays + 1:
			var post := x - 0.15 + (w + 0.18) * k / bays
			box(ci, post, top - 0.1, 0.125, high + 0.1, trim.darkened(0.08))
	# The tin roof, stepping in to its ridge, ribbed, with lace under the eaves.
	var rows := 11
	for k in rows:
		var u := float(k) / rows
		var cut := 1.15 * u - 0.35
		var ry := top - (k + 1) * 0.125
		box(ci, x + cut - 0.0625, ry, w - 2.0 * cut + 0.125, 0.125, INK)
		box(ci, x + cut, ry, w - 2.0 * cut, 0.125, tin.lightened(0.16 * u))
	var rib := x - 0.1
	while rib < x + w:
		var into := minf(rib - x + 0.35, x + w + 0.35 - rib)
		var up := minf(into / 1.15, 1.0) * rows * 0.125
		box(ci, rib, top - up, 0.0625, up, tin.darkened(0.16))
		rib += 0.4375
	box(ci, x + 0.8, top - rows * 0.125 - 0.0625, w - 1.6, 0.125, tin.darkened(0.28))
	var lace := x - 0.3
	while lace < x + w + 0.25:
		box(ci, lace, top, 0.125, 0.1875, Color(0.99, 0.98, 0.94))
		lace += 0.25
	box(ci, x - 0.35, top - 0.0625, w + 0.7, 0.125, Color(0.99, 0.98, 0.94))


## The church of Saint-Henri: a chapel of 1671 rebuilt after 1763, its bell
## tower brought back to its old shape in 2010 (monumentum.fr PA00135665); it
## faces the village's jetty. The colours, the number of openings and the
## clock are design fills.
static func arlet_church(ci: CanvasItem, footprint: Rect2, seed_value: int, lit: bool) -> void:
	var front := footprint.end.y
	var cx := footprint.get_center().x
	var w := footprint.size.x
	var white := Color(0.97, 0.94, 0.86)
	var stone := Color(0.72, 0.60, 0.50)
	var slate := Color(0.44, 0.42, 0.50)
	green_yard(ci, footprint, seed_value)
	for side: float in [-1.0, 1.0]:
		# Leaning towards the church, so that the next block does not cut them.
		coconut_palm(ci, Vector2(cx + side * (w * 0.5 - 1.6), front - 1.0), 4.8, seed_value + (1 if side > 0.0 else 0))
	var foot := front - 0.6
	# The nave: its front wall with a sloping shoulder on each side.
	for k in 16:
		var u := k / 16.0
		var half := 4.3 - 2.6 * u
		box(ci, cx - half - 0.1875, foot - 3.7 - (k + 1) * 0.125, half * 2.0 + 0.375, 0.125, INK)
		box(ci, cx - half - 0.125, foot - 3.7 - (k + 1) * 0.125, half * 2.0 + 0.25, 0.125, Color(0.74, 0.36, 0.28))
		if k > 1:
			box(ci, cx - half + 0.1875, foot - 3.7 - (k + 1) * 0.125, half * 2.0 - 0.375, 0.125, white.darkened(0.03))
	block(ci, cx - 4.1, foot - 3.75, 8.2, 3.75, white)
	box(ci, cx - 4.04, foot - 0.4, 8.08, 0.4, stone)
	for side: float in [-1.0, 1.0]:
		box(ci, cx + side * 3.95 - 0.1875, foot - 3.7, 0.375, 3.7, stone.lightened(0.12))
		var wx := cx + side * 2.75
		disc(ci, Vector2(wx, foot - 2.4), 0.5, INK)
		block(ci, wx - 0.5, foot - 2.4, 1.0, 1.5, LIT_WINDOW if lit else Color(0.32, 0.46, 0.56))
		disc(ci, Vector2(wx, foot - 2.4), 0.4, LIT_WINDOW if lit else Color(0.32, 0.46, 0.56))
		box(ci, wx - 0.03, foot - 2.75, 0.0625, 1.85, white)
		box(ci, wx - 0.44, foot - 1.9, 0.88, 0.0625, white)
	# The tower over the door: two storeys, the bell, the pointed roof, the cross.
	block(ci, cx - 1.55, foot - 7.6, 3.1, 7.6, white.lightened(0.02))
	for side: float in [-1.0, 1.0]:
		box(ci, cx + side * 1.4 - 0.125, foot - 7.5, 0.25, 7.1, stone.lightened(0.12))
	for band: float in [2.9, 5.0, 7.6]:
		block(ci, cx - 1.75, foot - band - 0.1, 3.5, 0.3, stone.lightened(0.2))
	disc(ci, Vector2(cx, foot - 1.7), 0.8, INK)
	block(ci, cx - 0.8, foot - 1.7, 1.6, 1.7, Color(0.45, 0.28, 0.18))
	disc(ci, Vector2(cx, foot - 1.7), 0.7, Color(0.52, 0.34, 0.22))
	box(ci, cx - 0.03, foot - 2.3, 0.0625, 2.3, INK)
	disc(ci, Vector2(cx, foot - 4.05), 0.62, INK)
	disc(ci, Vector2(cx, foot - 4.05), 0.52, Color(0.98, 0.97, 0.93))
	px_line(ci, Vector2(cx, foot - 4.05), Vector2(cx, foot - 4.42), INK)
	px_line(ci, Vector2(cx, foot - 4.05), Vector2(cx + 0.25, foot - 3.95), INK)
	disc(ci, Vector2(cx, foot - 6.5), 0.5, INK)
	block(ci, cx - 0.5, foot - 6.5, 1.0, 1.2, Color(0.24, 0.22, 0.28))
	disc(ci, Vector2(cx, foot - 6.0), 0.27, Color(0.82, 0.66, 0.30))
	box(ci, cx - 0.34, foot - 6.0, 0.6875, 0.25, Color(0.72, 0.56, 0.24))
	for k in 20:
		var half := 1.75 * (1.0 - k / 20.0)
		box(ci, cx - half - 0.0625, foot - 7.8 - (k + 1) * 0.125, half * 2.0 + 0.125, 0.125, INK)
		box(ci, cx - half, foot - 7.8 - (k + 1) * 0.125, half * 2.0, 0.125, slate if k % 4 else slate.darkened(0.14))
		box(ci, cx - half, foot - 7.8 - (k + 1) * 0.125, half * 0.7, 0.125, slate.lightened(0.14))
	box(ci, cx - 0.0625, foot - 11.2, 0.125, 1.0, INK)
	box(ci, cx - 0.3125, foot - 10.95, 0.625, 0.125, INK)


## A wooden jetty: planks laid across, a beam along each side, and piles that
## stand out over the edge and go down into the clear water.
static func jetty(ci: CanvasItem, r: Rect2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wood := Color(0.74, 0.60, 0.44)
	box(ci, r.position.x + 0.5, r.end.y, r.size.x, 0.6, Color(0.05, 0.2, 0.25, 0.35))
	box(ci, r.end.x, r.position.y + 2.0, 0.6, r.size.y - 1.6, Color(0.05, 0.2, 0.25, 0.35))
	var y := r.position.y
	while y < r.end.y - 0.05:
		var c := wood.lightened(rng.randf_range(0.0, 0.16)) if rng.randf() < 0.6 else wood.darkened(rng.randf_range(0.0, 0.12))
		box(ci, r.position.x, y, r.size.x, 0.375, c)
		box(ci, r.position.x, y + 0.3125, r.size.x, 0.0625, Color(0.42, 0.30, 0.22))
		for nail: float in [0.4375, r.size.x - 0.5]:
			box(ci, r.position.x + nail, y + 0.125, 0.0625, 0.0625, Color(0.36, 0.28, 0.24))
		if rng.randf() < 0.3:
			box(ci, r.position.x + rng.randf_range(0.6, r.size.x - 1.6), y + 0.1875, rng.randf_range(0.4, 0.9), 0.0625, c.darkened(0.14))
		y += 0.375
	for side: float in [r.position.x, r.end.x - 0.25]:
		box(ci, side, r.position.y, 0.25, r.size.y, Color(0.56, 0.42, 0.30))
		box(ci, side + 0.1875, r.position.y, 0.0625, r.size.y, Color(0.36, 0.26, 0.20))
	box(ci, r.position.x, r.end.y - 0.0625, r.size.x, 0.4375, INK)
	box(ci, r.position.x, r.end.y, r.size.x, 0.3125, Color(0.46, 0.33, 0.24))
	var py := r.position.y + 5.0
	while py <= r.end.y + 0.4:
		for side: float in [r.position.x - 0.1, r.end.x - 0.3]:
			block(ci, side, py - 0.9, 0.4, 1.3, Color(0.52, 0.38, 0.27))
			box(ci, side + 0.0625, py - 0.8375, 0.275, 0.1875, Color(0.80, 0.68, 0.52))
			box(ci, side + 0.0625, py + 0.0625, 0.275, 0.28, Color(0.28, 0.30, 0.22))
		py += 4.0


## The rocky islet off the village beach (snorkeling-report.com), with palms
## on it; its shape and the palms are design fills.
static func palm_islet(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rock := Color(0.42, 0.37, 0.36)
	box(ci, x0 - 0.6, front - 1.6, w + 1.2, 1.7, Color(0.62, 0.92, 0.88, 0.35))
	for k in 24:
		var u := (k + 0.5) / 24.0
		var half := 1.2 * sqrt(sin(PI * u)) + 0.45
		disc(ci, Vector2(x0 + w * u, front - 1.5 + 0.3 * rng.randf()), half, rock.darkened(0.2 * rng.randf()))
	for k in 20:
		var u := 0.06 + 0.88 * (k + 0.5) / 20.0
		disc(ci, Vector2(x0 + w * u, front - 2.2 + 0.3 * rng.randf()), 0.45 + 0.4 * rng.randf(), rock.lightened(0.18 * rng.randf()))
	for k in 12:
		var u := 0.14 + 0.72 * (k + 0.5) / 12.0
		disc(ci, Vector2(x0 + w * u, front - 2.9 - 0.4 * sin(PI * u)), 0.6 + 0.25 * rng.randf(), Color(0.26, 0.48, 0.26).lightened(0.12 * rng.randf()))
	for k in 3:
		coconut_palm(ci, Vector2(x0 + w * (0.3 + 0.2 * k), front - 2.9 - 0.3 * float(k % 2)), 3.4 + 0.5 * float((k * 2) % 3), seed_value + k)


## Dalí's "Rhinoceros dressed in lace" (1956), a bronze cast placed in the
## port in 2004: a rhinoceros of dark bronze, its flanks pierced like lace,
## standing on a low stone plinth. Drawn small, for recognition.
static func rhino_statue(ci: CanvasItem, footprint: Rect2) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var bronze := Color(0.45, 0.33, 0.21)
	shadow(ci, base, 3.6)
	block(ci, base.x - 1.8, base.y - 0.9, 3.6, 0.9, Color(0.8, 0.78, 0.74))
	box(ci, base.x - 1.7, base.y - 0.85, 3.4, 0.12, Color(0.9, 0.88, 0.84))
	# Four short, thick legs under a heavy barrel of a body.
	for lx: float in [-1.2, -0.7, 0.35, 0.8]:
		block(ci, base.x + lx - 0.22, base.y - 1.5, 0.44, 0.62, bronze.darkened(0.2))
	block(ci, base.x - 1.5, base.y - 2.55, 2.6, 1.15, bronze)
	box(ci, base.x - 1.4, base.y - 1.65, 2.4, 0.2, bronze.darkened(0.25))
	# The shoulder hump, catching the light.
	block(ci, base.x + 0.1, base.y - 2.8, 0.9, 0.35, bronze)
	box(ci, base.x - 1.3, base.y - 2.5, 2.3, 0.12, bronze.lightened(0.3))
	# The lace: rows of small openings along the flank.
	for k in 4:
		box(ci, base.x - 1.25 + float(k) * 0.55, base.y - 2.25, 0.2, 0.2, bronze.darkened(0.55))
		box(ci, base.x - 1.0 + float(k) * 0.55, base.y - 1.95, 0.16, 0.16, bronze.darkened(0.55))
	# The head hangs low and forward; the big horn rises off the snout, a
	# small one behind it, and the ear stands up behind the eye.
	block(ci, base.x + 0.95, base.y - 2.35, 1.25, 0.75, bronze)
	box(ci, base.x + 1.25, base.y - 2.15, 0.1, 0.1, INK)
	block(ci, base.x + 1.9, base.y - 2.85, 0.3, 0.55, bronze.lightened(0.15))
	box(ci, base.x + 2.0, base.y - 3.15, 0.14, 0.32, bronze.lightened(0.2))
	block(ci, base.x + 1.55, base.y - 2.6, 0.22, 0.3, bronze.lightened(0.15))
	block(ci, base.x + 0.98, base.y - 2.65, 0.18, 0.32, bronze.darkened(0.1))
	box(ci, base.x - 1.65, base.y - 2.4, 0.16, 0.45, bronze.darkened(0.2))


## Cascais's citadel behind the coast road (2026-12-18): a low wall of dark
## basalt with three bastions, a domed sentry box on each, and the pale
## palace with its red roof standing up behind; the name on the wall. Placed
## for recognition, not survey.
static func citadel(ci: CanvasItem, footprint: Rect2, text: String) -> void:
	var front := footprint.end.y
	var basalt := Color(0.36, 0.34, 0.33)
	var x0 := footprint.position.x
	var w := footprint.size.x
	# The palace behind the wall: pale walls, a row of windows, a red roof.
	var px := x0 + w * 0.3
	var pw := w * 0.4
	block(ci, px, front - 6.2, pw, 3.0, Color(0.93, 0.88, 0.76))
	block(ci, px - 0.3, front - 6.8, pw + 0.6, 0.7, Color(0.72, 0.33, 0.22))
	for k in int(pw / 1.6):
		box(ci, px + 0.6 + k * 1.6, front - 5.6, 0.5, 0.7, GLASS)
	box(ci, px + pw * 0.5 - 0.05, front - 8.0, 0.1, 1.2, INK)
	box(ci, px + pw * 0.5 + 0.05, front - 8.0, 0.8, 0.5, Color(0.2, 0.45, 0.25))
	# The wall, its coping and its courses.
	block(ci, x0, front - 3.4, w, 3.4, basalt)
	box(ci, x0 + 0.1, front - 3.3, w - 0.2, 0.25, basalt.lightened(0.18))
	for k in 3:
		box(ci, x0 + 0.2, front - 2.4 + k * 0.75, w - 0.4, 0.06, basalt.darkened(0.2))
	# Three bastions: a point towards the viewer, lit on the left face.
	for bx: float in [x0 + 2.6, x0 + w * 0.5, x0 + w - 2.6]:
		block(ci, bx - 2.2, front - 3.9, 4.4, 3.9, basalt)
		box(ci, bx - 2.1, front - 3.8, 2.1, 3.7, basalt.lightened(0.1))
		box(ci, bx, front - 3.8, 2.1, 3.7, basalt.darkened(0.1))
		box(ci, bx - 2.1, front - 3.8, 4.2, 0.25, basalt.lightened(0.22))
		# The sentry box on the point: a little round turret with a dome.
		block(ci, bx - 0.4, front - 4.8, 0.8, 0.9, STONE)
		block(ci, bx - 0.5, front - 5.2, 1.0, 0.4, STONE.lightened(0.08))
		box(ci, bx - 0.08, front - 4.5, 0.16, 0.35, INK)
	if text != "":
		label(ci, Vector2(x0 + w * 0.75, front - 1.6), text, 9, Color(0.95, 0.92, 0.84))


## A fortress along the ridge of a hill above a town (Almería's Alcazaba):
## a stepped hill of dry rock and scrub, ochre walls with battlements and
## square towers along its top, and a taller keep at the right end.
static func hill_fort(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var front := footprint.end.y
	var rock := Color(0.66, 0.56, 0.4)
	var wall := Color(0.84, 0.7, 0.48)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# The slopes behind the hill: no street shows round it.
	box(ci, footprint.position.x, footprint.position.y, footprint.size.x, footprint.size.y, Color(0.54, 0.57, 0.42))
	var steps := 6
	for i in steps:
		var share := float(i) / steps
		var w := footprint.size.x * (1.0 - share * 0.55)
		var x := footprint.get_center().x - w * 0.5
		var y := front - (i + 1) * 0.6
		box(ci, x, y, w, 0.62, rock.darkened(0.1 * share))
		box(ci, x, y, w, 0.1, rock.lightened(0.12))
		for k in int(w / 2.5):
			box(ci, x + rng.randf_range(0.2, w - 0.6), y + rng.randf_range(0.15, 0.4), 0.4, 0.25, Color(0.42, 0.5, 0.3))
	var ridge := front - steps * 0.6
	var x0 := footprint.position.x + footprint.size.x * 0.25
	var x1 := footprint.end.x - footprint.size.x * 0.25
	block(ci, x0, ridge - 2.0, x1 - x0, 2.0, wall)
	box(ci, x0 + 0.1, ridge - 0.5, x1 - x0 - 0.2, 0.4, wall.darkened(0.12))
	var bx := x0
	while bx < x1 - 0.3:
		box(ci, bx, ridge - 2.45, 0.4, 0.45, wall)
		bx += 0.8
	var tx := x0
	while tx < x1 - 2.0:
		_fort_tower(ci, tx, ridge, 1.6, rng.randf_range(2.6, 3.4), wall)
		tx += rng.randf_range(3.0, 4.5)
	_fort_tower(ci, x1 - 1.3, ridge, 2.6, 4.4, wall)


static func _fort_tower(ci: CanvasItem, cx: float, base_y: float, w: float, h: float, c: Color) -> void:
	block(ci, cx - w * 0.5, base_y - h, w, h, c.lightened(0.04))
	box(ci, cx + w * 0.5 - 0.4, base_y - h + 0.1, 0.3, h - 0.2, c.darkened(0.15))
	var mx := cx - w * 0.5
	while mx < cx + w * 0.5 - 0.2:
		box(ci, mx, base_y - h - 0.4, 0.4, 0.4, c.lightened(0.04))
		mx += 0.7
	box(ci, cx - 0.1, base_y - h + 0.8, 0.2, 0.45, INK)


## Almería's Cable Inglés (the El Alquife ore loader, early 1900s): a long
## iron deck on a lattice girder, on braced iron legs standing in the sea,
## seen from the side and dark with rust.
static func ore_loader(ci: CanvasItem, footprint: Rect2) -> void:
	var iron := Color(0.33, 0.2, 0.16)
	var front := footprint.end.y
	var legs := 5.0
	var top := front - legs - 1.0
	var x := footprint.position.x + 0.4
	var step := 3.2
	while x < footprint.end.x - 0.6:
		block(ci, x, top + 1.0, 0.6, legs, iron.darkened(0.1))
		box(ci, x - 0.15, front - 0.12, 0.9, 0.12, Color(0.85, 0.92, 0.95, 0.6))
		var nx := minf(x + step, footprint.end.x - 0.6)
		if nx > x + 1.0:
			px_line(ci, Vector2(x + 0.6, top + 1.1), Vector2(nx, front - 0.3), iron.lightened(0.12))
			px_line(ci, Vector2(nx, top + 1.1), Vector2(x + 0.6, front - 0.3), iron.lightened(0.12))
			box(ci, x + 0.6, top + 1.0 + legs * 0.5, nx - x - 0.6, 0.12, iron)
		x += step
	block(ci, footprint.position.x, top, footprint.size.x, 1.0, iron)
	var gx := footprint.position.x + 0.5
	while gx < footprint.end.x - 1.0:
		px_line(ci, Vector2(gx, top + 0.15), Vector2(gx + 0.5, top + 0.85), iron.lightened(0.2))
		px_line(ci, Vector2(gx + 0.5, top + 0.85), Vector2(gx + 1.0, top + 0.15), iron.lightened(0.2))
		gx += 1.0
	box(ci, footprint.position.x, top - 0.6, footprint.size.x, 0.1, iron.darkened(0.2))
	var px := footprint.position.x
	while px <= footprint.end.x - 0.1:
		box(ci, px, top - 0.6, 0.1, 0.6, iron.darkened(0.2))
		px += 1.0


## Concrete blocks piled along a breakwater's sea side (Almería's): grey
## cubes, a little askew, lit on top, drawn back to front.
static func armour_blocks(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var size := 1.2
	var y := footprint.position.y + size
	while y <= footprint.end.y + 0.01:
		var x := footprint.position.x + rng.randf_range(-0.2, 0.2)
		while x < footprint.end.x - size * 0.5:
			var s := size * rng.randf_range(0.85, 1.05)
			var c := Color(0.7, 0.69, 0.66).darkened(rng.randf_range(0.0, 0.18))
			var by := y + rng.randf_range(-0.15, 0.15)
			block(ci, x, by - s, s, s, c)
			box(ci, x + 0.06, by - s + 0.06, s - 0.12, 0.25, c.lightened(0.15))
			box(ci, x + s - 0.3, by - s + 0.3, 0.24, s - 0.36, c.darkened(0.15))
			x += size + rng.randf_range(-0.05, 0.15)
		y += size * 0.8


## The White Tower of Thessaloniki: a round tower of pale stone on the
## waterfront, battlements round its top, a narrower turret above them and
## the flag of Greece.
static func white_tower(ci: CanvasItem, footprint: Rect2) -> void:
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var w := minf(footprint.size.x - 1.0, 7.0)
	var body := 9.0
	var x := base.x - w * 0.5
	var top := base.y - body
	var stone := Color(0.9, 0.87, 0.79)
	shadow(ci, base, w + 1.2)
	block(ci, x, top, w, body, stone)
	# Rounded shading: light on the left, dark on the right.
	box(ci, x + 0.1, top + 0.1, 0.9, body - 0.2, stone.lightened(0.07))
	box(ci, x + w - 1.3, top + 0.1, 1.2, body - 0.2, stone.darkened(0.14))
	# Floor courses and small windows, set unevenly as on the tower.
	for i in 4:
		box(ci, x + 0.1, top + 1.9 + i * 1.8, w - 0.2, 0.08, stone.darkened(0.1))
	for row in 4:
		for k in 3:
			var wx := x + 1.3 + k * (w - 2.9) * 0.5 + (0.3 if row % 2 == 1 else 0.0)
			block(ci, wx, top + 0.8 + row * 1.8, 0.35, 0.6, INK)
	block(ci, base.x - 0.6, base.y - 1.8, 1.2, 1.8, Color(0.32, 0.24, 0.18))
	# The parapet and its battlements.
	box(ci, x - 0.2, top - 0.35, w + 0.4, 0.45, stone.darkened(0.06))
	var bx := x - 0.1
	while bx < x + w - 0.1:
		box(ci, bx, top - 0.85, 0.45, 0.5, stone.darkened(0.06))
		bx += 0.8
	# The turret, with battlements of its own.
	var tw := w * 0.45
	block(ci, base.x - tw * 0.5, top - 3.2, tw, 2.9, stone)
	box(ci, base.x + tw * 0.5 - 0.6, top - 3.1, 0.5, 2.7, stone.darkened(0.14))
	block(ci, base.x - 0.15, top - 2.4, 0.3, 0.5, INK)
	var tx := base.x - tw * 0.5
	while tx < base.x + tw * 0.5 - 0.1:
		box(ci, tx, top - 3.6, 0.35, 0.4, stone.darkened(0.06))
		tx += 0.7
	# The flag of Greece (Law 851/1978), one art pixel to a stripe: nine
	# stripes, blue at the top and bottom, and a blue canton with a white
	# cross (drawn five stripes square). The blue is the one given for screens.
	box(ci, base.x - 0.03, top - 5.6, 0.08, 2.0, INK)
	var blue := Color("#014488")
	var u := 1.0 / PX
	var fx := base.x + 0.05
	var fy := top - 5.5
	for s in 9:
		box(ci, fx, fy + s * u, 14.0 * u, u, blue if s % 2 == 0 else Color(1, 1, 1))
	box(ci, fx, fy, 5.0 * u, 5.0 * u, blue)
	box(ci, fx + 2.0 * u, fy, u, 5.0 * u, Color(1, 1, 1))
	box(ci, fx, fy + 2.0 * u, 5.0 * u, u, Color(1, 1, 1))


## A row of arcaded buildings of the kind that lines Aristotelous Square:
## pale stucco, a cornice, windows with small balconies, and round arches
## along the street.
static func arcades(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var colours: Array[Color] = [Color(0.94, 0.87, 0.72), Color(0.91, 0.8, 0.66), Color(0.95, 0.91, 0.8)]
	var front := footprint.end.y
	var h := 6.4
	var x := footprint.position.x
	var i := seed_value
	while x < footprint.end.x - 0.5:
		var w := minf(7.0 + float(i % 2) * 2.0, footprint.end.x - x)
		var c := colours[i % colours.size()]
		block(ci, x, front - h, w, h, c)
		box(ci, x - 0.1, front - h - 0.35, w + 0.2, 0.4, c.darkened(0.14))
		box(ci, x + 0.1, front - h + 0.05, w - 0.2, 0.12, c.lightened(0.1))
		# Upper floors: windows, each with a small iron balcony.
		var wx := x + 0.6
		while wx < x + w - 0.9:
			for row in 3:
				block(ci, wx, front - h + 0.6 + row * 1.25, 0.55, 0.85, GLASS)
				box(ci, wx - 0.12, front - h + 1.45 + row * 1.25, 0.8, 0.12, INK)
			wx += 1.25
		# The arcade: dark openings with rounded tops, pillars between.
		box(ci, x + 0.1, front - 2.3, w - 0.2, 0.18, c.darkened(0.1))
		var ax := x + 0.35
		while ax < x + w - 1.2:
			box(ci, ax, front - 2.0, 0.95, 2.0, Color(0.26, 0.22, 0.2))
			box(ci, ax, front - 2.0, 0.18, 0.18, c)
			box(ci, ax + 0.77, front - 2.0, 0.18, 0.18, c)
			ax += 1.3
		x += w
		i += 1


## The old port (Thessaloniki): long brick sheds with grey roofs and wide
## doors, and an orange quay crane in the gap after each shed, its jib
## raised back over the roof. Kept low: the camera shows little above the
## top of the area, so the whole crane fits in view from the promenade.
static func port_cranes(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var front := footprint.end.y
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bays := maxi(1, int(footprint.size.x / 13.0))
	var x := footprint.position.x + (footprint.size.x - bays * 13.0) / 2.0
	for k in bays:
		_shed(ci, x, front, 9.0)
		_quay_crane(ci, x + 11.0, front, rng)
		x += 13.0


static func _shed(ci: CanvasItem, x: float, front: float, w: float) -> void:
	block(ci, x, front - 3.0, w, 3.0, Color(0.66, 0.38, 0.3))
	block(ci, x - 0.1, front - 3.8, w + 0.2, 0.9, LEAD)
	box(ci, x + 0.1, front - 3.7, w - 0.2, 0.2, LEAD.lightened(0.15))
	var dx := x + 0.8
	while dx < x + w - 2.0:
		block(ci, dx, front - 2.2, 1.6, 2.2, Color(0.32, 0.34, 0.36))
		box(ci, dx + 0.1, front - 2.8, 1.4, 0.4, GLASS)
		dx += 2.8


## A portal crane on the quay, its jib reaching back to the left.
static func _quay_crane(ci: CanvasItem, cx: float, front: float, rng: RandomNumberGenerator) -> void:
	var steel := Color(0.85, 0.42, 0.15)
	for leg: float in [-1.3, 1.0]:
		block(ci, cx + leg, front - 3.4, 0.3, 3.4, steel.darkened(0.1))
	px_line(ci, Vector2(cx - 1.1, front - 0.3), Vector2(cx + 1.1, front - 3.2), steel.darkened(0.2))
	box(ci, cx - 1.4, front - 3.75, 2.8, 0.35, steel)
	block(ci, cx - 0.9, front - 5.0, 1.8, 1.25, steel)
	box(ci, cx - 0.7, front - 4.7, 0.6, 0.5, GLASS)
	var apex := Vector2(cx + 0.3, front - 5.8)
	px_line(ci, Vector2(cx - 0.3, front - 5.0), apex, steel.darkened(0.2))
	px_line(ci, apex, Vector2(cx + 0.8, front - 5.0), steel.darkened(0.2))
	var tip := Vector2(cx - 5.8 + rng.randf_range(-0.4, 0.4), front - 6.8 + rng.randf_range(-0.3, 0.3))
	px_line(ci, Vector2(cx - 0.9, front - 4.5), tip, steel.darkened(0.15))
	px_line(ci, Vector2(cx - 0.9, front - 4.9), tip, steel.darkened(0.15))
	px_line(ci, apex, tip, INK)
	px_line(ci, tip, Vector2(tip.x, front - 4.6), INK)
	box(ci, tip.x - 0.15, front - 4.75, 0.3, 0.3, INK)


## A low sea fort on the sand (Sesimbra's Fortress of Santiago): pale walls
## between two corner bastions, each with a domed sentry box, a parapet with
## its crenels, the gate in the middle and the tiled roof of the house
## inside showing above the wall.
static func sea_fort(ci: CanvasItem, footprint: Rect2) -> void:
	var front := footprint.end.y
	var x0 := footprint.position.x
	var w := footprint.size.x
	var stone := Color(0.93, 0.91, 0.85)
	var wall := 3.0
	shadow(ci, Vector2(footprint.get_center().x, front), w)
	block(ci, x0 + 3.0, front - wall - 1.7, w - 6.0, 1.7, Color(0.96, 0.95, 0.9))
	block(ci, x0 + 2.6, front - wall - 2.4, w - 5.2, 0.8, Color(0.72, 0.38, 0.26))
	block(ci, x0 + 1.0, front - wall, w - 2.0, wall, stone)
	box(ci, x0 + 1.1, front - wall + 0.1, w - 2.2, 0.2, stone.lightened(0.04))
	box(ci, x0 + 1.1, front - 0.5, w - 2.2, 0.4, Color(0.78, 0.7, 0.55))
	var cx := x0 + 2.0
	while cx < x0 + w - 2.4:
		box(ci, cx, front - wall - 0.45, 0.5, 0.45, stone)
		cx += 1.0
	for bx: float in [x0 + 1.2, x0 + w - 1.2]:
		block(ci, bx - 1.2, front - wall - 0.8, 2.4, wall + 0.8, stone.darkened(0.04))
		box(ci, bx - 1.1, front - 0.5, 2.2, 0.4, Color(0.78, 0.7, 0.55))
		block(ci, bx - 0.4, front - wall - 1.7, 0.8, 0.9, stone)
		box(ci, bx - 0.15, front - wall - 1.4, 0.3, 0.4, INK)
		block(ci, bx - 0.5, front - wall - 2.1, 1.0, 0.4, stone.darkened(0.08))
	var gx := footprint.get_center().x
	block(ci, gx - 0.8, front - 2.2, 1.6, 2.2, stone.darkened(0.1))
	block(ci, gx - 0.55, front - 1.9, 1.1, 1.9, Color(0.32, 0.24, 0.18))


## Small fishing boats moored in the harbour, in two rows: hulls painted in
## bright colours with a band of another, some with a wheelhouse, some with
## a mast, each tied to a buoy.
static func moored_boats(ci: CanvasItem, footprint: Rect2, seed_value: int) -> void:
	var hulls: Array[Color] = [Color(0.15, 0.35, 0.65), Color(0.75, 0.2, 0.18), Color(0.95, 0.95, 0.92), Color(0.2, 0.55, 0.35), Color(0.95, 0.75, 0.2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for row in 2:
		var y := footprint.position.y + 2.5 + row * 4.0
		var x := footprint.position.x + 0.5 + row * 1.5
		while x + 5.0 <= footprint.end.x:
			var hull := hulls[rng.randi() % hulls.size()]
			var band := hulls[rng.randi() % hulls.size()]
			if band == hull:
				band = INK
			var bow := 1.0 if rng.randf() < 0.5 else -1.0
			box(ci, x - 0.2, y + 0.2, 5.4, 0.5, Color(0.0, 0.05, 0.1, 0.25))
			block(ci, x, y - 1.0, 5.0, 1.1, hull)
			box(ci, x + 0.1, y - 0.85, 4.8, 0.25, band)
			box(ci, x + (4.6 if bow > 0.0 else 0.0), y - 1.4, 0.4, 0.5, hull)
			if rng.randf() < 0.6:
				block(ci, x + 2.5 - bow * 1.0 - 0.6, y - 2.0, 1.2, 1.0, Color(0.95, 0.95, 0.92))
				box(ci, x + 2.5 - bow * 1.0 - 0.45, y - 1.8, 0.9, 0.3, GLASS)
			else:
				box(ci, x + 2.5 - 0.05, y - 3.2, 0.1, 2.2, INK)
				box(ci, x + 2.5 + 0.05, y - 3.2, 0.5, 0.3, Color(0.85, 0.2, 0.18))
			var buoy := Vector2(x + (5.8 if bow > 0.0 else -0.8), y - 0.3)
			px_line(ci, Vector2(x + (5.0 if bow > 0.0 else 0.0), y - 0.6), buoy, INK)
			box(ci, buoy.x - 0.2, buoy.y - 0.2, 0.4, 0.4, Color(0.95, 0.4, 0.15))
			x += 6.0


## A blue place-name sign on two posts, as the city uses.
static func place_sign(ci: CanvasItem, base_m: Vector2, text: String) -> void:
	shadow(ci, base_m, 2.4)
	box(ci, base_m.x - 1.1, base_m.y - 1.6, 0.15, 1.6, Color(0.4, 0.42, 0.45))
	box(ci, base_m.x + 0.95, base_m.y - 1.6, 0.15, 1.6, Color(0.4, 0.42, 0.45))
	var w := board_width(text, 3.6)
	block(ci, base_m.x - w * 0.5, base_m.y - 2.6, w, 1.1, Color(0.1, 0.3, 0.62))
	box(ci, base_m.x - w * 0.5 + 0.15, base_m.y - 2.45, w - 0.3, 0.06, Color(1, 1, 1, 0.8))
	label(ci, base_m + Vector2(0, -2.05), text, 9, Color(1, 1, 1))


## Where a way leads on to another area (2026-12-19): a rope ring on the
## ground like a fishing place, and over it a wooden finger-post for a walk
## or a white ferry-stop board with a small ferry for the ferry, naming
## the place it leads to.
static func way_post(ci: CanvasItem, base_m: Vector2, kind: String, text: String, active: bool, t: float) -> void:
	var ring := Color(1.0, 0.85, 0.3, 1.0 if active else 0.6)
	for i in 12:
		var a := TAU * i / 12.0 + (t * 0.8 if active else 0.0)
		box(ci, base_m.x + cos(a) * 0.8 - 0.06, base_m.y + sin(a) * 0.45 - 0.06, 0.12, 0.12, ring)
	shadow(ci, base_m, 1.0)
	var font := ThemeDB.fallback_font
	var w := maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9 * TEXT_SCALE).x / TEXT_SCALE / PX + 0.7, 2.6)
	if kind == "coach":
		# A coach stop: a tall grey pole, a white plate with a green band, the
		# little coach on it (green body, a row of windows, two wheels).
		var green := Color(0.1, 0.42, 0.3)
		box(ci, base_m.x - 0.08, base_m.y - 2.8, 0.16, 2.8, Color(0.4, 0.42, 0.45))
		block(ci, base_m.x - w * 0.5, base_m.y - 4.7, w, 2.0, Color(0.96, 0.96, 0.93))
		box(ci, base_m.x - w * 0.5 + 0.06, base_m.y - 4.64, w - 0.12, 0.25, green)
		box(ci, base_m.x - 0.8, base_m.y - 4.2, 1.6, 0.55, green)
		for k in 4:
			box(ci, base_m.x - 0.66 + k * 0.36, base_m.y - 4.12, 0.24, 0.18, Color(0.82, 0.9, 0.95))
		box(ci, base_m.x - 0.55, base_m.y - 3.7, 0.22, 0.14, INK)
		box(ci, base_m.x + 0.33, base_m.y - 3.7, 0.22, 0.14, INK)
		label(ci, base_m + Vector2(0, -3.1), text, 9, green)
	elif kind == "ferry":
		box(ci, base_m.x - 0.08, base_m.y - 2.6, 0.16, 2.6, Color(0.4, 0.42, 0.45))
		block(ci, base_m.x - w * 0.5, base_m.y - 4.4, w, 1.9, Color(0.96, 0.96, 0.93))
		box(ci, base_m.x - w * 0.5 + 0.06, base_m.y - 4.34, w - 0.12, 0.25, Color(0.1, 0.3, 0.62))
		# The little ferry: a dark hull, a white deckhouse, a black-topped funnel.
		box(ci, base_m.x - 0.75, base_m.y - 3.55, 1.5, 0.3, Color(0.1, 0.3, 0.62))
		box(ci, base_m.x - 0.45, base_m.y - 3.8, 0.9, 0.25, Color(0.85, 0.85, 0.82))
		box(ci, base_m.x - 0.06, base_m.y - 4.0, 0.16, 0.2, INK)
		label(ci, base_m + Vector2(0, -2.95), text, 9, Color(0.1, 0.3, 0.62))
	else:
		var wood := Color(0.62, 0.42, 0.22)
		box(ci, base_m.x - 0.08, base_m.y - 2.4, 0.16, 2.4, wood.darkened(0.3))
		block(ci, base_m.x - w * 0.5, base_m.y - 3.3, w, 0.95, wood)
		box(ci, base_m.x - w * 0.5 + 0.06, base_m.y - 3.24, w - 0.12, 0.08, wood.lightened(0.25))
		# The pointed end of the finger.
		for k in 3:
			box(ci, base_m.x + w * 0.5 + k * 0.12, base_m.y - 3.3 + 0.16 * (k + 1), 0.12, 0.95 - 0.32 * (k + 1), wood)
		label(ci, base_m + Vector2(0, -2.85), text, 9, Color(1.0, 0.96, 0.86))


# ------------------------------------------------------- street furniture

## A filled disc of radius r_m, row by row on the pixel grid (crisp at any zoom).
static func disc(ci: CanvasItem, centre_m: Vector2, r_m: float, c: Color) -> void:
	var r := r_m * PX
	var cy := roundf(centre_m.y * PX)
	var cx := centre_m.x * PX
	for dy in range(-int(r), int(r) + 1):
		var half := floorf(sqrt(maxf(r * r - float(dy * dy), 0.0)))
		ci.draw_rect(Rect2(roundf(cx - half), cy + dy, half * 2.0, 1.0), c)


## A piece of street furniture by kind, drawn up from its foot point.
static func prop(ci: CanvasItem, kind: String, foot: Vector2, seed_value: int, paving: String, t: float) -> void:
	match kind:
		"bench":
			bench(ci, foot)
		"planter":
			planter(ci, foot, seed_value, paving, t)
		"bin":
			bin(ci, foot)
		"crates":
			crates(ci, foot, seed_value)
		"bollard":
			bollard(ci, foot)
		"tea_table":
			tea_table(ci, foot)
		"bike":
			bike(ci, foot, seed_value)


## A park bench seen from behind and above: cast-iron ends, wooden slats.
static func bench(ci: CanvasItem, foot: Vector2) -> void:
	var wood := Color(0.62, 0.42, 0.26)
	shadow(ci, foot, 1.8)
	for x: float in [-0.72, 0.6]:
		box(ci, foot.x + x, foot.y - 0.5, 0.12, 0.5, INK)
	block(ci, foot.x - 0.8, foot.y - 0.72, 1.6, 0.34, wood)
	box(ci, foot.x - 0.75, foot.y - 0.56, 1.5, 0.06, wood.darkened(0.25))
	box(ci, foot.x - 0.75, foot.y - 0.7, 1.5, 0.06, wood.lightened(0.15))
	block(ci, foot.x - 0.8, foot.y - 1.12, 1.6, 0.36, wood.darkened(0.1))
	box(ci, foot.x - 0.75, foot.y - 0.96, 1.5, 0.06, wood.darkened(0.3))
	for x: float in [-0.74, 0.62]:
		box(ci, foot.x + x, foot.y - 1.16, 0.1, 0.7, Color(0.18, 0.2, 0.2))


## A terracotta pot with a small tree: a round crown lit from the top left.
## What grows in it follows the paving's country (a design fill): a clipped
## bay in Istanbul, a palm in Spain, a lemon tree in Italy, hydrangeas in
## Portugal, bougainvillea in Greece. The crown leans with the wind.
static func planter(ci: CanvasItem, foot: Vector2, seed_value: int, paving: String = "plain", t: float = 0.0) -> void:
	var leaf := Color(0.32, 0.55, 0.3) if seed_value % 2 == 0 else Color(0.38, 0.6, 0.28)
	var sway := roundf(sin(t * 1.1 + foot.x * 0.35) * 1.4 + sin(t * 2.3 + foot.x) * 0.5) / PX
	shadow(ci, foot, 1.0)
	block(ci, foot.x - 0.45, foot.y - 0.55, 0.9, 0.55, Color(0.72, 0.38, 0.24))
	box(ci, foot.x - 0.5, foot.y - 0.62, 1.0, 0.14, Color(0.8, 0.45, 0.3))
	box(ci, foot.x - 0.4, foot.y - 0.3, 0.8, 0.06, Color(0.6, 0.3, 0.2))
	var trunk := Color(0.42, 0.28, 0.18)
	match paving:
		"clay":
			for i in 9:
				box(ci, foot.x - 0.1 + sway * i / 9.0, foot.y - 0.62 - (i + 1) * 0.25, 0.25, 0.25, Color(0.56, 0.42, 0.28) if i % 2 == 0 else Color(0.48, 0.35, 0.23))
			var top := foot + Vector2(sway, -2.95)
			for pass_ in 2:
				for i in 9:
					var a := PI * (0.06 + 0.88 * i / 8.0)
					for k in 9:
						var u := (k + 1) / 9.0
						var tip := top + Vector2(-cos(a) * 1.45 * u, -sin(a) * 0.75 * u + 1.05 * u * u + sway * u * 0.6)
						var r := 0.19 * (1.0 - u * 0.55)
						if pass_ == 0:
							box(ci, tip.x - r - 0.0625, tip.y - r - 0.0625, r * 2.0 + 0.125, r * 1.4 + 0.125, INK)
						else:
							box(ci, tip.x - r, tip.y - r, r * 2.0, r * 1.4, leaf.lightened(0.14) if i % 2 == 0 else leaf.darkened(0.1))
			return
		"limestone":
			for pass_ in 2:
				for i in 7:
					var at := foot + Vector2(-0.45 + (i % 4) * 0.3 + sway * 0.4, -0.85 - (i / 4) * 0.32)
					if pass_ == 0:
						disc(ci, at, 0.33, INK)
					else:
						disc(ci, at, 0.27, [Color(0.46, 0.60, 0.88), Color(0.60, 0.56, 0.88), Color(0.80, 0.62, 0.86)][(i + seed_value) % 3])
						box(ci, at.x - 0.13, at.y - 0.16, 0.13, 0.07, Color(0.88, 0.90, 1.0))
			for i in 5:
				box(ci, foot.x - 0.48 + i * 0.22, foot.y - 0.72, 0.19, 0.13, leaf)
			return
	box(ci, foot.x - 0.06, foot.y - 1.3, 0.12, 0.7, trunk)
	var crown := foot + Vector2(sway, -1.75)
	disc(ci, crown, 0.72, INK)
	disc(ci, crown, 0.66, leaf.darkened(0.25))
	disc(ci, crown + Vector2(-0.08, -0.08), 0.56, leaf)
	disc(ci, crown + Vector2(-0.22, -0.25), 0.26, leaf.lightened(0.2))
	for i in 4:
		box(ci, crown.x - 0.4 + fmod(float(seed_value + i) * 0.37, 0.8), crown.y - 0.45 + fmod(float(i) * 0.29, 0.8), 0.06, 0.06, leaf.lightened(0.35))
	if paving == "lava" or paving == "marble":
		for i in 9:
			var at := crown + Vector2.from_angle(i * 2.4 + seed_value) * (0.16 + 0.045 * i)
			if paving == "lava":
				box(ci, at.x - 0.09, at.y - 0.09, 0.19, 0.19, Color(0.97, 0.82, 0.26))
				box(ci, at.x - 0.09, at.y - 0.09, 0.07, 0.07, Color(1.0, 0.95, 0.65))
			else:
				box(ci, at.x - 0.16, at.y - 0.13, 0.31, 0.25, Color(0.86, 0.32, 0.56) if i % 3 else Color(0.95, 0.55, 0.70))


## A green litter bin with a lid.
static func bin(ci: CanvasItem, foot: Vector2) -> void:
	var c := Color(0.2, 0.38, 0.3)
	shadow(ci, foot, 0.6)
	block(ci, foot.x - 0.25, foot.y - 0.75, 0.5, 0.75, c)
	box(ci, foot.x - 0.2, foot.y - 0.6, 0.06, 0.5, c.lightened(0.2))
	block(ci, foot.x - 0.3, foot.y - 0.86, 0.6, 0.16, c.lightened(0.1))
	box(ci, foot.x - 0.12, foot.y - 0.78, 0.24, 0.05, INK)


## Plastic fish crates, two side by side and one on top, the top one on ice with fish.
static func crates(ci: CanvasItem, foot: Vector2, seed_value: int) -> void:
	var colours: Array[Color] = [Color(0.2, 0.45, 0.7), Color(0.78, 0.25, 0.2), Color(0.9, 0.9, 0.86)]
	shadow(ci, foot, 1.3)
	for i in 2:
		var c := colours[(seed_value + i) % colours.size()]
		block(ci, foot.x - 0.6 + i * 0.6, foot.y - 0.42, 0.6, 0.42, c)
		box(ci, foot.x - 0.52 + i * 0.6, foot.y - 0.3, 0.44, 0.06, c.darkened(0.3))
	var top := colours[(seed_value + 2) % colours.size()]
	block(ci, foot.x - 0.35, foot.y - 0.84, 0.7, 0.42, top)
	box(ci, foot.x - 0.29, foot.y - 0.8, 0.58, 0.18, Color(0.92, 0.95, 0.97))
	for j in 3:
		box(ci, foot.x - 0.26 + j * 0.18, foot.y - 0.78 + (j % 2) * 0.06, 0.16, 0.06, Color(0.62, 0.68, 0.74))


## A short cast-iron bollard with a rounded cap.
static func bollard(ci: CanvasItem, foot: Vector2) -> void:
	shadow(ci, foot, 0.4)
	block(ci, foot.x - 0.12, foot.y - 0.6, 0.24, 0.6, Color(0.16, 0.17, 0.2))
	box(ci, foot.x - 0.16, foot.y - 0.66, 0.32, 0.1, Color(0.22, 0.24, 0.27))
	box(ci, foot.x - 0.06, foot.y - 0.52, 0.05, 0.4, Color(0.34, 0.36, 0.4))


## A tea garden's low table with two stools and tea in tulip glasses.
static func tea_table(ci: CanvasItem, foot: Vector2) -> void:
	var stool := Color(0.55, 0.36, 0.22)
	shadow(ci, foot, 1.7)
	for x: float in [-0.75, 0.45]:
		block(ci, foot.x + x, foot.y - 0.38, 0.3, 0.38, stool)
		box(ci, foot.x + x + 0.04, foot.y - 0.34, 0.22, 0.06, stool.lightened(0.2))
	box(ci, foot.x - 0.04, foot.y - 0.5, 0.08, 0.5, INK)
	block(ci, foot.x - 0.36, foot.y - 0.68, 0.72, 0.26, Color(0.9, 0.88, 0.82))
	for x: float in [-0.2, 0.12]:
		box(ci, foot.x + x, foot.y - 0.8, 0.08, 0.14, Color(0.78, 0.3, 0.12))
		box(ci, foot.x + x, foot.y - 0.82, 0.08, 0.04, Color(0.95, 0.95, 0.9))


## A bicycle leaning on its stand, seen from the side.
static func bike(ci: CanvasItem, foot: Vector2, seed_value: int) -> void:
	var frame: Color = CAR_COLOURS[seed_value % CAR_COLOURS.size()]
	shadow(ci, foot, 1.7)
	for x: float in [-0.55, 0.55]:
		var hub := ((foot + Vector2(x, -0.32)) * PX).round()
		ci.draw_arc(hub, 0.3 * PX, 0.0, TAU, 20, INK, 2.0)
		disc(ci, foot + Vector2(x, -0.32), 0.06, Color(0.7, 0.7, 0.72))
	px_line(ci, foot + Vector2(-0.55, -0.32), foot + Vector2(-0.1, -0.7), frame)
	px_line(ci, foot + Vector2(-0.1, -0.7), foot + Vector2(0.4, -0.7), frame)
	px_line(ci, foot + Vector2(0.4, -0.7), foot + Vector2(0.55, -0.32), frame)
	px_line(ci, foot + Vector2(-0.1, -0.7), foot + Vector2(0.05, -0.32), frame)
	px_line(ci, foot + Vector2(0.05, -0.32), foot + Vector2(-0.55, -0.32), frame)
	box(ci, foot.x - 0.2, foot.y - 0.82, 0.24, 0.06, INK)
	box(ci, foot.x + 0.36, foot.y - 0.86, 0.06, 0.16, INK)
	box(ci, foot.x + 0.3, foot.y - 0.88, 0.2, 0.05, INK)


# ------------------------------------------------------------ ground details

## What lies on the ground, drawn once: shade at the foot of buildings,
## manhole covers and drain grates, tactile strips at the crossings, worn
## stones and stains. Seeded by the area, so every visit looks the same.
static func ground_details(ci: CanvasItem, area: WorldArea, crossings: Array[Rect2], no_tile: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(area.id + ":ground")
	for r: Dictionary in area.rects:
		var rect: Rect2 = r["rect"]
		match String(r["kind"]):
			"building":
				if not r["look"] in no_tile:
					# Shade along the foot of the front.
					box(ci, rect.position.x, rect.end.y, rect.size.x, 0.25, Color(0.05, 0.05, 0.12, 0.22))
					box(ci, rect.position.x, rect.end.y + 0.25, rect.size.x, 0.25, Color(0.05, 0.05, 0.12, 0.1))
			"beach":
				if r["look"] == "gravel":
					for i in int(rect.get_area() * 1.6):
						var grey := rng.randf_range(0.5, 0.78)
						box(ci, rng.randf_range(rect.position.x, rect.end.x - 0.3), rng.randf_range(rect.position.y, rect.end.y - 0.9),
							0.125 * (1 + i % 2), 0.125, Color(grey, grey * 0.97, grey * 0.9))
			"plaza", "walkway", "pier":
				if r["look"] == "steps":
					continue
				var n := maxi(int(rect.get_area() / 90.0), 1)
				for i in n:
					var at := Vector2(rng.randf_range(rect.position.x + 1.0, rect.end.x - 1.0), rng.randf_range(rect.position.y + 1.0, rect.end.y - 1.0))
					if i % 3 == 0:
						manhole(ci, at)
					elif i % 3 == 1:
						grate(ci, at)
					else:
						box(ci, at.x, at.y, 1.0, 1.0, Color(0.0, 0.0, 0.05, 0.06))
				for i in int(rect.get_area() / 6.0):
					box(ci, rng.randf_range(rect.position.x, rect.end.x - 0.1), rng.randf_range(rect.position.y, rect.end.y - 0.1), 0.0625 * (1 + i % 2), 0.0625, Color(0.1, 0.08, 0.08, 0.3))
			"road":
				for i in maxi(int(rect.get_area() / 160.0), 1):
					var at := Vector2(rng.randf_range(rect.position.x + 1.0, rect.end.x - 1.0), rng.randf_range(rect.position.y + 1.0, rect.end.y - 1.0))
					if area.trams and at.x > 27.0 and at.x < 33.0:
						continue
					if i % 2 == 0:
						manhole(ci, at)
					else:
						disc(ci, at, rng.randf_range(0.3, 0.6), Color(0.05, 0.05, 0.08, 0.18))
	quay(ci, area)
	for c: Rect2 in crossings:
		# Yellow tactile strips where the crossing meets the pavement.
		if c.size.x >= c.size.y:
			for x: float in [c.position.x - 0.55, c.end.x + 0.05]:
				tactile(ci, Rect2(x, c.position.y + 0.1, 0.5, c.size.y - 0.2))
		else:
			for y: float in [c.position.y - 0.55, c.end.y + 0.05]:
				tactile(ci, Rect2(c.position.x + 0.1, y, c.size.x - 0.2, 0.5))


## A round iron manhole cover with a cross-hatched face.
static func manhole(ci: CanvasItem, at: Vector2) -> void:
	disc(ci, at, 0.42, Color(0.2, 0.19, 0.2))
	disc(ci, at, 0.36, Color(0.33, 0.31, 0.3))
	for i in range(-2, 3):
		box(ci, at.x - 0.28, at.y + i * 0.12, 0.56, 0.0625, Color(0.26, 0.25, 0.25))
	box(ci, at.x - 0.15, at.y - 0.3, 0.12, 0.06, Color(0.42, 0.4, 0.38))


## A drain grate: a dark slot with bars.
static func grate(ci: CanvasItem, at: Vector2) -> void:
	box(ci, at.x - 0.45, at.y - 0.18, 0.9, 0.36, Color(0.18, 0.18, 0.2))
	var x := at.x - 0.38
	while x < at.x + 0.38:
		box(ci, x, at.y - 0.12, 0.08, 0.24, Color(0.08, 0.08, 0.1))
		x += 0.16


## A strip of yellow tactile paving, studded.
static func tactile(ci: CanvasItem, r: Rect2) -> void:
	box(ci, r.position.x, r.position.y, r.size.x, r.size.y, Color(0.86, 0.72, 0.2))
	var y := r.position.y + 0.06
	while y < r.end.y - 0.08:
		var x := r.position.x + 0.06
		while x < r.end.x - 0.08:
			box(ci, x, y, 0.0625, 0.0625, Color(0.66, 0.53, 0.12))
			x += 0.19
		y += 0.19
