class_name LessonCard
extends Control
## The rule a lesson taught, as a picture (2026-12-24): the fish, its year at
## the place, and the three answers: when, with what, how deep. Two ways on:
## try it at the real place, or back to the year.

signal back_chosen
signal spot_chosen

const SIZE := Vector2(780, 584)

var lesson: Dictionary
var water: BoatWater
var length_cm := 0.0
var paid := 0
var _year: Array[Dictionary] = []
var _sheet := PanelContainer.new()
var _face := Control.new()


func _init(a_lesson: Dictionary, a_water: BoatWater, a_length: float, pay: Dictionary) -> void:
	lesson = a_lesson
	water = a_water
	length_cm = a_length
	paid = int(pay.get("paid", 0))
	var sp := water.species(lesson["species_id"])
	_year = Almanac.year(Db.database(), Db.constants(), water.spot, water.slot, sp["id"])
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(UiTheme.INK, 0.28)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.offset_left = -SIZE.x * 0.5
	_sheet.offset_right = SIZE.x * 0.5
	_sheet.offset_top = -SIZE.y * 0.5
	_sheet.offset_bottom = SIZE.y * 0.5
	add_child(_sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_sheet.add_child(col)
	_face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_face.draw.connect(_draw_face)
	col.add_child(_face)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 12)
	col.add_child(keys)
	for i in 2:
		var b := Button.new()
		b.text = tr("LESSON_TRY") % tr(water.spot["name_key"]) if i == 0 else tr("LESSON_BACK")
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		b.pressed.connect((spot_chosen if i == 0 else back_chosen).emit)
		if i == 1:
			b.theme_type_variation = UiTheme.PRIMARY
		keys.add_child(b)


func _draw_face() -> void:
	var font := ThemeDB.fallback_font
	var w := _face.size.x
	var sp := water.species(lesson["species_id"])
	var fish_name := tr(sp["name_key"])
	_face.draw_string(font, Vector2(0, 26), tr("LESSON_LEARNT"), HORIZONTAL_ALIGNMENT_LEFT, w, 22, UiTheme.INK_SOFT)
	var title := "%s: %s" % [tr("MONTH_%d" % int(lesson["month"])).capitalize(), fish_name]
	_face.draw_string(font, Vector2(0, 72), title, HORIZONTAL_ALIGNMENT_LEFT, w - 330.0, UiTheme.fit_size(title, w - 340.0, 40), UiTheme.INK)
	_face.draw_string(font, Vector2(0, 104), "%s, %.0f cm" % [tr(water.spot["name_key"]), length_cm], HORIZONTAL_ALIGNMENT_LEFT, w - 330.0, 20, UiTheme.INK_SOFT)
	if paid > 0:
		var gain := "+" + tr("MONEY_FMT") % paid
		var gw := font.get_string_size(gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26.0
		_face.draw_style_box(FishRow._fill(UiTheme.BUTTER, 16), Rect2(0, 116, gw, 34))
		_face.draw_string(font, Vector2(13, 140), gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiTheme.INK)
	_face.draw_texture_rect(FishPicture.held_by(_face, sp["id"]), Rect2(w - 320.0, 0, 320, 160), false)
	_draw_year(font, Rect2(0, 172, w, 92))
	var tile := (w - 24.0) / 3.0
	var words: Array[String] = [tr("LESSON_WHEN"), tr("LESSON_WITH"), tr("LESSON_DEEP")]
	var answers: Array[String] = [tr("SLOT_%s" % water.slot.to_upper()), tr(water.option["name_key"]),
		tr("GUIDE_DEPTH") % [int(sp["feeding_depth_min_m"]), int(minf(sp["feeding_depth_max_m"], water.deep_m))]]
	for i in 3:
		var r := Rect2((tile + 12.0) * i, 282, tile, 168)
		_face.draw_style_box(FishRow._fill(UiTheme.MIST, 16), r)
		_face.draw_string(font, r.position + Vector2(8, 26), words[i], HORIZONTAL_ALIGNMENT_CENTER, tile - 16.0, UiTheme.fit_size(words[i], tile - 20.0, 18), UiTheme.INK_SOFT)
		var view := Rect2(r.position + Vector2(24, 40), Vector2(tile - 48.0, 76))
		match i:
			0:
				TimeBar.draw_sky(_face, view, water.slot)
			1:
				TackleArt.draw_item(_face, water.option["item_id"], view)
			2:
				_draw_depth(view, sp)
		_face.draw_string(font, r.position + Vector2(8, 146), answers[i], HORIZONTAL_ALIGNMENT_CENTER, tile - 16.0, UiTheme.fit_size(answers[i], tile - 20.0, 21), UiTheme.INK)


## The fish's twelve months at the place, the lesson's month marked.
func _draw_year(font: Font, r: Rect2) -> void:
	var cell := r.size.x / 12.0
	for i in 12:
		var on := i + 1 == int(lesson["month"])
		var x := r.position.x + cell * i
		if on:
			_face.draw_style_box(FishRow._fill(UiTheme.APRICOT, 12), Rect2(x, r.position.y, cell, r.size.y))
		var tall := maxf(48.0 * clampf(float(_year[i]["share"]), 0.0, 1.0), 4.0)
		_face.draw_style_box(FishRow._fill((TimeBar.COLOURS[_year[i]["level"]] as Color).darkened(0.10), 5), Rect2(x + 10.0, r.position.y + 58.0 - tall, cell - 20.0, tall))
		_face.draw_string(font, Vector2(x, r.end.y - 10.0), tr("MONTH_%d" % (i + 1)).left(3).capitalize(), HORIZONTAL_ALIGNMENT_CENTER, cell, 16, UiTheme.INK if on else UiTheme.INK_SOFT)


## The water from top to bottom, and the part of it the fish feeds in.
func _draw_depth(r: Rect2, sp: Dictionary) -> void:
	var light: Array = WaterColumn.LIGHT[water.slot]
	_face.draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [light[2], light[2], light[3], light[3]])
	var y0 := r.position.y + r.size.y * clampf(float(sp["feeding_depth_min_m"]) / water.deep_m, 0.0, 0.9)
	var y1 := r.position.y + r.size.y * clampf(float(sp["feeding_depth_max_m"]) / water.deep_m, 0.1, 1.0)
	_face.draw_rect(Rect2(r.position.x, y0, r.size.x, maxf(y1 - y0, 8.0)), Color(1, 1, 1, 0.35))
	var tall := 34.0
	_face.draw_texture_rect(FishPicture.held_by(_face, sp["id"]), Rect2(Vector2(r.get_center().x - tall, clampf((y0 + y1) * 0.5, r.position.y + 14.0, r.end.y - 14.0) - tall * 0.5), Vector2(tall * 2.0, tall)), false)
