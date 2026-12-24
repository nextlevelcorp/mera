class_name FishRow
extends Button
## One fish in the guide's list (2026-12-24): its picture, its name, how
## likely it is now, and its year at this place in twelve small fields. In
## the catch log it says what has been caught of it instead of the year; a
## rare fish not caught yet is a shadow without a name.

var row: Dictionary = {}            ## a row of Almanac.today
var year: Array[Dictionary] = []    ## Almanac.year
var month := 1
var in_log := false       ## a row of the catch log
var caught: Dictionary = {}   ## the log's entry, empty before the first
var secret := false


func _init(a_row: Dictionary, a_year: Array[Dictionary], a_month: int) -> void:
	row = a_row
	year = a_year
	month = a_month
	custom_minimum_size = Vector2(0, 76)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_type_variation = UiTheme.QUIET
	mouse_filter = Control.MOUSE_FILTER_PASS   # a drag on it scrolls the list


## The same row for the catch log.
static func of_log(a_row: Dictionary, entry: Dictionary, rare: bool) -> FishRow:
	var line := FishRow.new(a_row, [], 1)
	line.in_log = true
	line.caught = entry
	line.secret = rare and entry.is_empty()
	return line


## What the catch log says of this fish.
func log_words() -> String:
	if secret:
		return tr("LOG_RARE_UNKNOWN")
	if caught.is_empty():
		return tr("LOG_EMPTY_ROW")
	return tr("LOG_ROW") % [int(caught["count"]), float(caught["best_length_cm"]), float(caught["best_weight_kg"])]


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var out: bool = row["level"] == "out"
	var pic := Vector2(92.0, 46.0)
	draw_texture_rect(FishPicture.held_by(self, row["species_id"]), Rect2(Vector2(2.0, 15.0), pic), false, Color(UiTheme.INK, 0.35) if in_log and caught.is_empty() else Color(1, 1, 1, 0.45 if out else 1.0))
	var title := "◊ ???" if secret else tr(row["name_key"])
	var tag := tr("ALMANAC_LEVEL_%s" % String(row["level"]).to_upper())
	var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.LEAST).x + 12.0
	var room := size.x - w - 111.0
	draw_string(font, Vector2(100.0, 31.0), title, HORIZONTAL_ALIGNMENT_LEFT, room, UiTheme.fit_size(title, room, 22), UiTheme.INK if not out else UiTheme.INK_SOFT)
	draw_style_box(_fill(TimeBar.COLOURS[row["level"]], 11), Rect2(size.x - w - 8.0, 10.0, w, 29.0))
	draw_string(font, Vector2(size.x - w - 2.0, 30.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.LEAST, UiTheme.INK)
	if in_log:
		var words := log_words()
		draw_string(font, Vector2(100.0, 58.0), words, HORIZONTAL_ALIGNMENT_LEFT, size.x - 108.0, UiTheme.fit_size(words, size.x - 108.0, 20), UiTheme.INK_SOFT)
	var from := 100.0
	var cell := (size.x - from - 8.0) / 12.0
	for i in year.size():
		var r := Rect2(from + cell * i, 46.0, cell - 3.0, 13.0)
		draw_style_box(_fill((TimeBar.COLOURS[year[i]["level"]] as Color) if year[i]["level"] != "out" else UiTheme.MIST, 3), r)
		if bool(year[i]["closed"]):
			draw_line(Vector2(r.position.x + 2.0, r.end.y - 2.0), Vector2(r.end.x - 2.0, r.position.y + 2.0), UiTheme.CORAL_INK, 2.0, true)
		if i + 1 == month:
			draw_colored_polygon([Vector2(r.get_center().x - 5.0, r.end.y + 9.0), Vector2(r.get_center().x + 5.0, r.end.y + 9.0), Vector2(r.get_center().x, r.end.y + 3.0)], UiTheme.APRICOT_EDGE)


static func _fill(c: Color, radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	return b
