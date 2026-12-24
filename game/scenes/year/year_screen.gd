class_name YearScreen
extends Control
## The angler's year (2026-12-24, YearLessons): twelve months in four
## seasons, a fish for each. A month not learnt yet shows its fish as a
## shadow; a tap goes to its lesson in the boat. Emits lesson_chosen(month)
## or closed.

signal lesson_chosen(month: int)
signal closed

const SEASONS := {"winter": [12, 1, 2], "spring": [3, 4, 5], "summer": [6, 7, 8], "autumn": [9, 10, 11]}
const TINTS := {"winter": UiTheme.SKY, "spring": UiTheme.SEA_GLASS, "summer": UiTheme.BUTTER, "autumn": UiTheme.APRICOT}

var month_now := 1
var cards := {}          ## month -> Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = UiTheme.MIST
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	month_now = int(Time.get_datetime_dict_from_unix_time(int(Game.now_utc()))["month"])
	add_child(Instrument.back_key(func() -> void: closed.emit()))
	var title := Label.new()
	title.text = tr("YEAR_TITLE")
	title.position = Vector2(140, 14)
	title.add_theme_font_size_override("font_size", 36)
	add_child(title)
	var note := Label.new()
	note.text = tr("YEAR_NOTE")
	note.position = Vector2(141, 62)
	note.add_theme_font_size_override("font_size", 20)
	note.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	add_child(note)
	var count := UiTheme.chip(Label.new(), UiTheme.BUTTER)
	count.text = tr("YEAR_COUNT") % YearLessons.done_count(Profile.save)
	count.add_theme_font_size_override("font_size", 22)
	count.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(count)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	row.offset_top = 122
	row.offset_bottom = -14
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	for season: String in SEASONS:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		row.add_child(col)
		var head := UiTheme.chip(Label.new(), TINTS[season])
		head.text = tr("SEASON_%s" % season.to_upper())
		head.add_theme_font_size_override("font_size", 20)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(head)
		for m: int in SEASONS[season]:
			var b := Button.new()
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: lesson_chosen.emit(m))
			b.draw.connect(_draw_card.bind(b, m, TINTS[season]))
			col.add_child(b)
			cards[m] = b


func _draw_card(b: Button, m: int, tint: Color) -> void:
	var font := ThemeDB.fallback_font
	var l := YearLessons.of_month(Db.year(), m)
	var done := YearLessons.is_done(Profile.save, m)
	var w := b.size.x
	var h := b.size.y
	# A strip of the water it lives in, the fish in it.
	var pond := Rect2(10, 10, w - 20.0, h - 72.0)
	b.draw_style_box(FishRow._fill(tint.lerp(UiTheme.PEARL, 0.35), 12), pond)
	var long := minf(pond.size.x * 0.78, pond.size.y * 1.9)
	var pic := Vector2(long, long * 0.5)
	b.draw_texture_rect(FishPicture.held_by(b, l["species_id"]), Rect2(pond.get_center() - pic * 0.5, pic), false, Color.WHITE if done else Color(UiTheme.INK, 0.42))
	var word := "%s: %s" % [tr("MONTH_%d" % m).capitalize(), tr(Db.record("species", l["species_id"])["name_key"])]
	b.draw_string(font, Vector2(12, h - 38.0), word, HORIZONTAL_ALIGNMENT_LEFT, w - 24.0, UiTheme.fit_size(word, w - 26.0, 21), UiTheme.INK)
	var place := tr(Db.record("spot", l["spot_id"])["name_key"])
	b.draw_string(font, Vector2(12, h - 14.0), place, HORIZONTAL_ALIGNMENT_LEFT, w - 24.0, UiTheme.fit_size(place, w - 26.0, 20), UiTheme.INK_SOFT)
	if done:
		var c := Vector2(pond.end.x - 20.0, pond.position.y + 20.0)
		b.draw_circle(c, 15.0, BoatScreen.GOOD, true, -1.0, true)
		b.draw_polyline([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(7.5, -6)], UiTheme.PEARL, 3.5, true)
	if m == month_now:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.set_corner_radius_all(16)
		box.set_border_width_all(4)
		box.border_color = UiTheme.APRICOT_EDGE
		b.draw_style_box(box, Rect2(Vector2.ZERO, b.size))
