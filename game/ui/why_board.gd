class_name WhyBoard
extends Control
## "Why it went so" as five pictures side by side (2026-12-24, the owner:
## text-heavy parts should be more visual and systematic): where the bait ran
## in the water the fish feeds in, what it eats and what it was given, when
## it feeds, the bait against its mouth, and how near the line came to its
## limit. Each has a mark: good, fair or poor. A tap on one says it in words;
## the weakest is open at first, because that is what to change next time.
## Draws the lines of WhyReport; holds no rules.

signal chosen(index: int)

const KEYS: Array[String] = ["WHY_DEPTH", "WHY_FOOD", "WHY_TIME", "WHY_TACKLE", "WHY_TENSION"]
const TITLES: Array[String] = ["WHY_CARD_DEPTH", "WHY_CARD_FOOD", "WHY_CARD_TIME", "WHY_CARD_SIZE", "WHY_CARD_LINE"]
const RANK := {"WHY_POOR": 0, "WHY_FAIR": 1, "WHY_GOOD": 2}
const TINTS := {"WHY_POOR": UiTheme.CORAL, "WHY_FAIR": UiTheme.BUTTER, "WHY_GOOD": UiTheme.SEA_GLASS}
const NEAR_LIMIT := 0.85   ## of the line's strength: from here the line's mark is "fair"
const TALL := 232.0

var cards: Array[Dictionary] = []   ## {key, args, grade}
var species: Dictionary = {}
var item_id := ""
var slot := "day"
var open := 0


func _init() -> void:
	custom_minimum_size = Vector2(0, TALL)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS


## lines: WhyReport.lines; the ones without a picture are left to the words.
func show_lines(lines: Array[Dictionary], a_species: Dictionary, an_item: String, a_slot: String) -> void:
	species = a_species
	item_id = an_item
	slot = a_slot
	cards = []
	for key: String in KEYS:
		for l: Dictionary in lines:
			if l["key"] == key:
				cards.append({"key": key, "args": l["args"], "grade": grade(key, l["args"])})
	open = 0
	for i in cards.size():
		if RANK[cards[i]["grade"]] < RANK[cards[open]["grade"]]:
			open = i
	queue_redraw()


## The mark of a line: the worst fit it names; the line's by its load.
static func grade(key: String, args: Array) -> String:
	if key == "WHY_TENSION":
		var load := float(args[0]) / maxf(float(args[1]), 0.001)
		return "WHY_POOR" if load >= 1.0 else ("WHY_FAIR" if load >= NEAR_LIMIT else "WHY_GOOD")
	var worst := "WHY_GOOD"
	for a: Variant in args:
		if a is String and RANK.has(a) and RANK[a] < RANK[worst]:
			worst = a
	return worst


func card_rect(i: int) -> Rect2:
	var w := (size.x - 8.0 * 4.0) / 5.0
	return Rect2((w + 8.0) * i, 0.0, w, TALL)


func choose(i: int) -> void:
	open = i
	queue_redraw()
	chosen.emit(i)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in cards.size():
			if card_rect(i).has_point(event.position):
				choose(i)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for i in cards.size():
		var r := card_rect(i)
		var mark: String = cards[i]["grade"]
		var b := FishRow._fill(UiTheme.MIST, 12)
		b.border_color = UiTheme.APRICOT_EDGE if i == open else UiTheme.LINE
		b.set_border_width_all(4 if i == open else 2)
		draw_style_box(b, r)
		var title := tr(TITLES[KEYS.find(cards[i]["key"])])
		draw_string(font, r.position + Vector2(6.0, 27.0), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12.0, UiTheme.fit_size(title, r.size.x - 14.0, 18), UiTheme.INK)
		var pic := Rect2(r.position + Vector2(12.0, 38.0), Vector2(r.size.x - 24.0, 142.0))
		match cards[i]["key"]:
			"WHY_DEPTH":
				_depth(font, pic, cards[i]["args"])
			"WHY_FOOD":
				_food(font, pic, cards[i]["args"])
			"WHY_TIME":
				_time(pic)
			"WHY_TACKLE":
				_size(font, pic, cards[i]["args"])
			"WHY_TENSION":
				_line(font, pic, cards[i]["args"])
		var pill := Rect2(r.position.x + 12.0, r.end.y - 42.0, r.size.x - 24.0, 30.0)
		draw_style_box(FishRow._fill(TINTS[mark], 15), pill)
		_sign(pill.position + Vector2(18.0, 15.0), mark)
		draw_string(font, pill.position + Vector2(30.0, 21.0), tr(mark), HORIZONTAL_ALIGNMENT_CENTER, pill.size.x - 36.0, 17, UiTheme.INK)


## The mark as a shape, for whoever does not see the colours apart.
func _sign(c: Vector2, mark: String) -> void:
	match mark:
		"WHY_GOOD":
			draw_polyline([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(7, -6)], UiTheme.INK, 3.0, true)
		"WHY_FAIR":
			draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), UiTheme.INK, 3.0, true)
		"WHY_POOR":
			draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), UiTheme.INK, 3.0, true)
			draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), UiTheme.INK, 3.0, true)


## args: water depth, name, feeding from, to, the bait's depth, mark.
func _depth(font: Font, r: Rect2, args: Array) -> void:
	var light: Array = WaterColumn.LIGHT[slot]
	draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [light[2], light[2], light[3], light[3]])
	var deep := maxf(maxf(float(args[0]), float(args[4])), 2.0)
	var y := func(d: float) -> float: return r.position.y + 6.0 + (r.size.y - 16.0) * clampf(d / deep, 0.0, 1.0)
	var band := Rect2(r.position.x, y.call(float(args[2])), r.size.x, maxf(y.call(float(args[3])) - y.call(float(args[2])), 4.0))
	draw_rect(band, Color(UiTheme.SEA_GLASS, 0.55))
	draw_line(band.position, Vector2(band.end.x, band.position.y), UiTheme.PEARL, 2.0)
	var foot: float = y.call(float(args[0]))
	draw_rect(Rect2(r.position.x, foot, r.size.x, r.end.y - foot), WaterColumn.BOTTOM["sand"])
	var long := r.size.x * 0.52
	draw_texture_rect(FishPicture.held_by(self, species["id"]), Rect2(Vector2(r.position.x + 4.0, band.get_center().y - long * 0.25), FishPicture.FRAME / FishPicture.FRAME.x * long), false)
	var at := Vector2(r.end.x - 24.0, y.call(float(args[4])))
	draw_line(Vector2(at.x + 6.0, r.position.y), at, UiTheme.PEARL, 1.5, true)
	draw_circle(at, 7.0, UiTheme.INK)
	draw_circle(at, 5.0, UiTheme.APRICOT)
	draw_string(font, Vector2(r.end.x - 60.0, clampf(at.y - 10.0, r.position.y + 14.0, r.end.y - 4.0)), "%.0f m" % float(args[4]), HORIZONTAL_ALIGNMENT_LEFT, 40.0, 14, UiTheme.PEARL)


## args: name, what it eats, what the bait passes for, mark.
func _food(font: Font, r: Rect2, args: Array) -> void:
	TackleArt.draw_item(self, item_id, Rect2(r.position + Vector2(0.0, 0.0), Vector2(r.size.x, 52.0)))
	var long := r.size.x
	draw_texture_rect(FishPicture.held_by(self, species["id"]), Rect2(Vector2(r.position.x, r.position.y + 42.0), FishPicture.FRAME / FishPicture.FRAME.x * long), false)
	var want := tr(args[1])
	draw_multiline_string(font, Vector2(r.position.x - 6.0, r.end.y - 13.0), want, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 12.0, 14, 2, UiTheme.INK_SOFT)


## When it feeds: the four times of day, the higher the hungrier.
func _time(r: Rect2) -> void:
	var w := (r.size.x + 4.0) / 4.0
	for i in 4:
		var s := Almanac.SLOTS[i]
		var x := r.position.x + w * i
		TimeBar.draw_sky(self, Rect2(x, r.end.y - 26.0, w - 4.0, 26.0), s)
		var tall := (r.size.y - 36.0) * clampf(float(species["activity_by_slot"][s]), 0.04, 1.0)
		draw_style_box(FishRow._fill(UiTheme.APRICOT if s == slot else UiTheme.LINE, 5), Rect2(x, r.end.y - 32.0 - tall, w - 4.0, tall))
		if s == slot:
			draw_rect(Rect2(x - 1.0, r.end.y - 27.0, w - 2.0, 28.0), UiTheme.APRICOT_EDGE, false, 3.0)


## args: bait cm, mouth mm, mark, hook mm, mark. The bait, the open mouth and
## the hook's gap to one scale.
func _size(font: Font, r: Rect2, args: Array) -> void:
	var k := minf(r.size.x / maxf(float(args[0]), 0.5), 66.0 / maxf(float(args[1]) / 10.0, 0.3))   # pixels to a centimetre
	var c := Vector2(r.get_center().x, r.position.y + 100.0)
	var mouth := float(args[1]) / 10.0 * k * 0.5
	draw_circle(c, mouth + 6.0, Color("d9a39a"))
	draw_circle(c, mouth, Color("7c4a4a"))
	var gap := float(args[3]) / 10.0 * k
	draw_arc(c, gap * 0.5, 0.0, PI, 14, UiTheme.PEARL, 3.0, true)
	draw_line(c + Vector2(gap * 0.5, 0.0), c + Vector2(gap * 0.5, -gap), UiTheme.PEARL, 3.0, true)
	draw_line(c - Vector2(gap * 0.5, 0.0), c - Vector2(gap * 0.5, gap * 0.35), UiTheme.PEARL, 3.0, true)
	var long := float(args[0]) * k
	TackleArt.draw_item(self, item_id, Rect2(r.get_center().x - long * 0.5, r.position.y, long, 50.0))
	draw_string(font, Vector2(r.position.x, r.position.y + 62.0), "%.0f cm" % float(args[0]), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, 14, UiTheme.INK_SOFT)


## args: greatest load, the line's strength, per cent, the drag.
func _line(font: Font, r: Rect2, args: Array) -> void:
	var most := maxf(float(args[1]), 0.1) * 1.1
	var tube := Rect2(r.position.x + 8.0, r.position.y, 34.0, r.size.y)
	draw_style_box(FishRow._fill(UiTheme.PEARL, 10), tube)
	var y := func(kg: float) -> float: return tube.end.y - tube.size.y * clampf(kg / most, 0.0, 1.0)
	var load: float = y.call(float(args[0]))
	draw_style_box(FishRow._fill(Instrument.power_colour(float(args[0]) / maxf(float(args[1]), 0.1)), 8), Rect2(tube.position.x + 5.0, minf(load, tube.end.y - 12.0), 24.0, maxf(tube.end.y - load, 12.0) - 4.0))
	var last := INF
	for m: Array in [[float(args[1]), UiTheme.CORAL_INK], [float(args[3]), UiTheme.APRICOT_EDGE.darkened(0.25)], [float(args[0]), UiTheme.INK]]:
		var at: float = y.call(m[0])
		draw_line(Vector2(tube.position.x - 2.0, at), Vector2(tube.end.x + 6.0, at), m[1], 3.0)
		if absf(at - last) > 16.0:
			draw_string(font, Vector2(tube.end.x + 9.0, clampf(at + 5.0, r.position.y + 12.0, r.end.y)), "%.1f kg" % m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, m[1])
			last = at
