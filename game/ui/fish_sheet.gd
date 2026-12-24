class_name FishSheet
extends Control
## A fish's page in the guide (2026-12-24), in pictures: the fish on a ruler
## with the mark it has to reach to be kept, how likely it is now, the best
## time of day and the depth it feeds at, what to put on for it with how many
## are in the bag, and what it eats. Draws Almanac's row and Baiting's list.

const PX := 20                 ## the small words
const BAITS := 3
const BAIT_H := 58.0

var row: Dictionary = {}
var species: Dictionary = {}
var baits: Array[Dictionary] = []   ## Baiting.best_for
var bag: Dictionary = {}            ## item_id -> how many
var closed_now := false


func show_fish(a_row: Dictionary, save: Dictionary, day: int, month: int) -> void:
	row = a_row
	species = Db.record("species", row["species_id"])
	baits = Baiting.ways_for(Baiting.best_for(Db.database(), Db.constants(), species), BAITS)
	bag = {}
	for b: Dictionary in baits:
		bag[b["item_id"]] = Inventory.count(save, b["item_id"]) if not save.is_empty() else 0
	closed_now = Almanac.is_closed(Almanac.closed_dates(row["closed_season"]), day, month)
	queue_redraw()


## How many centimetres the ruler shows: a little more than the fish, and
## more for a deep-bodied one, which would not fit between its edges else.
static func ruler_cm(length_max: float, body_depth: float) -> float:
	return ceilf(length_max * maxf(1.12, body_depth * 4.8) / 5.0) * 5.0


## The legal size and how many a day, the fish counted with it, and the
## closed season, in words.
func rules() -> String:
	var out: Array[String] = [tr("ALMANAC_MIN") % float(row["min_length_cm"]) if float(row["min_length_cm"]) > 0.0 else tr("ALMANAC_NO_MIN")]
	if String(row["closed_season"]) != "":
		out.append(tr("ALMANAC_CLOSED") % LimitWords.span(row["closed_season"]))
	for l: Dictionary in row["day_limits"]:
		out[0] += ", " + tr("LIMIT_A_DAY") % int(l["count"])
		var others: Array = (l["species"] as Array).filter(func(id: String) -> bool: return id != row["species_id"])
		if not others.is_empty():
			out.append(tr("LIMIT_WITH") % LimitWords.names(others))
	return "\n".join(out)


func eats() -> String:
	var food: Array[String] = []
	for t: String in species["diet_tags"]:
		food.append(tr("FOOD_%s" % t.to_upper()))
	return tr("GUIDE_EATS") % ", ".join(food)


func _draw() -> void:
	if row.is_empty():
		return
	var font := ThemeDB.fallback_font
	var w := size.x
	draw_string(font, Vector2(72.0, 30.0), tr(row["name_key"]), HORIZONTAL_ALIGNMENT_LEFT, w - 74.0, UiTheme.fit_size(tr(row["name_key"]), w - 74.0, 27), UiTheme.INK)
	draw_string(font, Vector2(72.0, 54.0), row["scientific_name"], HORIZONTAL_ALIGNMENT_LEFT, w - 74.0, PX, UiTheme.INK_SOFT)
	_ruler(font, Rect2(0.0, 64.0, w, 126.0))
	var y := 215.0
	for line: String in rules().split("\n"):
		draw_string(font, Vector2(0.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, w, UiTheme.fit_size(line, w, 20), UiTheme.CORAL_INK if closed_now and y > 230.0 else UiTheme.INK)
		y += 26.0
	if closed_now:
		draw_string(font, Vector2(0.0, y), tr("ALMANAC_CLOSED_NOW"), HORIZONTAL_ALIGNMENT_LEFT, w, 20, UiTheme.CORAL_INK)
		y += 26.0
	_tiles(font, y - 8.0)
	y += 68.0
	draw_string(font, Vector2(0.0, y), tr("GUIDE_PUT_ON"), HORIZONTAL_ALIGNMENT_LEFT, w, 20, UiTheme.INK)
	y += 10.0
	for b: Dictionary in baits:
		_bait(font, y, b)
		y += BAIT_H
	draw_multiline_string(font, Vector2(0.0, y + 14.0), eats(), HORIZONTAL_ALIGNMENT_LEFT, w, PX, 2, UiTheme.INK_SOFT)


## The fish at its usual greatest length on a ruler, and the legal mark.
func _ruler(font: Font, r: Rect2) -> void:
	draw_style_box(FishRow._fill(UiTheme.MIST, 12), r)
	var most := float(species["length_max_cm"])
	var whole := ruler_cm(most, float((FishModel.looks()["species"][row["species_id"]] as Dictionary).get("depth", 0.2)))
	var k := (r.size.x - 24.0) / whole
	var x0 := r.position.x + 12.0
	var foot := r.end.y - 8.0
	var long := most * k
	var pic := FishPicture.FRAME * long
	# The picture's fish begins and ends a margin inside its frame.
	draw_set_transform(Vector2(x0 + long * 0.5, r.position.y + 53.0), 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect(FishPicture.held_by(self, row["species_id"]), Rect2(-pic * 0.5, pic), false)
	draw_set_transform(Vector2.ZERO)
	var least := float(row["min_length_cm"])
	if least > 0.0:
		var x := x0 + least * k
		draw_style_box(FishRow._fill(Color(UiTheme.CORAL, 0.25), 0), Rect2(x0, foot - 12.0, x - x0, 12.0))
		draw_style_box(FishRow._fill(Color(UiTheme.SEA_GLASS, 0.9), 0), Rect2(x, foot - 12.0, r.end.x - 12.0 - x, 12.0))
		draw_dashed_line(Vector2(x, r.position.y + 6.0), Vector2(x, foot), UiTheme.CORAL_INK, 2.0, 6.0)
	var step := 1 if most < 25.0 else 5
	for cm in range(0, int(whole) + 1, step):
		var x := x0 + cm * k
		var big := cm % (5 if step == 1 else 10) == 0
		draw_line(Vector2(x, foot), Vector2(x, foot - (14.0 if big else 8.0)), UiTheme.INK_SOFT, 2.0 if big else 1.0)
		if big and cm > 0 and x < r.end.x - 26.0 and absf(x - (x0 + least * k)) > 4.0:
			draw_string(font, Vector2(x - 20.0, foot - 17.0), str(cm), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 20, UiTheme.INK_SOFT)
	draw_line(Vector2(x0, foot), Vector2(r.end.x - 12.0, foot), UiTheme.INK_SOFT, 2.0)


## Now, the best time of day, the depth.
func _tiles(font: Font, y: float) -> void:
	var deep := tr("GUIDE_DEPTH") % [int(species["feeding_depth_min_m"]), int(species["feeding_depth_max_m"])]
	var words: Array[String] = [tr("ALMANAC_LEVEL_%s" % String(row["level"]).to_upper()), tr("ALMANAC_BEST") % tr("SLOT_%s" % String(row["best_slot"]).to_upper()), deep]
	var tints: Array[Color] = [TimeBar.COLOURS[row["level"]], UiTheme.LILAC, UiTheme.SKY]
	# One size for the three; each tile as wide as its words ask.
	var fs := UiTheme.fit_size("".join(words), size.x - 2.0 * 8.0 - 3.0 * 14.0, 20)
	var wide: Array[float] = []
	for word: String in words:
		wide.append(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var spare := (size.x - 16.0 - wide[0] - wide[1] - wide[2]) / 3.0
	var x := 0.0
	for i in 3:
		var r := Rect2(x, y, wide[i] + spare, 46.0)
		draw_style_box(FishRow._fill(tints[i], 12), r)
		draw_string(font, Vector2(r.position.x, r.get_center().y + fs * 0.36), words[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UiTheme.INK)
		x = r.end.x + 8.0


func _bait(font: Font, y: float, b: Dictionary) -> void:
	var have := int(bag.get(b["item_id"], 0))
	draw_style_box(FishRow._fill(UiTheme.MIST, 10), Rect2(0.0, y, 100.0, BAIT_H - 8.0))
	TackleArt.draw_item(self, b["item_id"], Rect2(8.0, y + 5.0, 84.0, BAIT_H - 18.0))
	var name := tr(b["name_key"])
	draw_multiline_string(font, Vector2(112.0, y + 20.0), name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 112.0, PX, 1 if have > 0 else 2, UiTheme.INK)
	var under := "%s%s" % [tr("RIG_SHORT_%s" % String(b["rig"]).to_upper()), (". " + tr("RIG_STOCK") % have) if have > 0 else ""]
	if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x < size.x - 112.0 or have > 0:
		draw_string(font, Vector2(112.0, y + 45.0), under, HORIZONTAL_ALIGNMENT_LEFT, size.x - 112.0, 20, UiTheme.INK_SOFT)
