class_name AlmanacScreen
extends Control
## The guide: "what is biting now" (proof sprint, 2026-11-28; in pictures
## since 2026-12-24, the owner: "parts like the guide are all text; make them
## more visual and systematic"). A real place's water from the side with the
## fish at the depth they feed at (WaterColumn); under it the times of day
## and the months (TimeBar), which move the picture through the year, so the
## fish are seen coming and going; at the side the place's fish (FishRow) or,
## after a tap on one, its page (FishSheet): size, best time, depth, bait and
## food. It opens on the place's month and time now, by its own clock and sun
## (WorldClock). Sourced: the fish found there, the sea temperature, the sun,
## the legal sizes; the game's estimate: how likely each is. Reads Almanac and
## Baiting; holds no rules. Emits spot_chosen(spot_id) or closed.

signal spot_chosen(spot_id: String)
signal closed

const SIDE_W := 440.0
const FOOT_H := 116.0

var spot_index := 0
var month := 1
var day := 15
var slot := "day"
var clock := {}       ## WorldClock.at for the place now (empty: a moment set by hand)
var picked := ""      ## the species whose page is open, "" for the list
var save := {}        ## for what is in the bag
var _water := WaterColumn.new()
var _bar := TimeBar.new()
var _title := Label.new()
var _sub := Label.new()
var _now_key: Button
var _go_key: Button
var _list_box := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _rows := VBoxContainer.new()
var _notes := Label.new()
var _page := Control.new()
var _sheet := FishSheet.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = UiTheme.MIST
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_water.set_anchors_preset(Control.PRESET_FULL_RECT)
	_water.offset_right = -SIDE_W
	_water.offset_bottom = -FOOT_H
	_water.clip_contents = true
	_water.fish_picked.connect(pick)
	_water.resized.connect(func() -> void: if is_inside_tree(): _show_water())
	add_child(_water)
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_left = 16
	_bar.offset_right = -SIDE_W - 12
	_bar.offset_top = -FOOT_H + 8
	_bar.offset_bottom = -10
	_bar.moved.connect(go_to)
	add_child(_bar)
	add_child(Instrument.back_key(func() -> void: closed.emit()))
	_title.position = Vector2(140, 14)
	_title.add_theme_font_size_override("font_size", 32)
	add_child(_title)
	_sub.position = Vector2(141, 56)
	_sub.add_theme_font_size_override("font_size", 20)
	add_child(_sub)
	for i in 2:
		var arrow := _key("‹›"[i], func() -> void: step(i * 2 - 1))
		arrow.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		arrow.position = Vector2(-SIDE_W - 184 + 88 * i, 16)
		arrow.custom_minimum_size = Vector2(80, 80)
		add_child(arrow)
	_now_key = _key(tr("GUIDE_NOW"), back_to_now)
	_now_key.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_now_key.position = Vector2(-SIDE_W - 304, 16)
	_now_key.custom_minimum_size = Vector2(112, 80)
	add_child(_now_key)
	_build_side()
	read_clock()


func _build_side() -> void:
	var side := PanelContainer.new()
	side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	side.offset_left = -SIDE_W + 4
	side.offset_right = -12
	side.offset_top = 12
	side.offset_bottom = -12
	add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	side.add_child(col)
	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_list_box)
	var hint := Label.new()
	hint.text = tr("GUIDE_HINT")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	_list_box.add_child(hint)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_box.add_child(_scroll)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(all)
	_rows.add_theme_constant_override("separation", 4)
	all.add_child(_rows)
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.add_theme_font_size_override("font_size", 20)
	_notes.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	_notes.mouse_filter = Control.MOUSE_FILTER_PASS
	all.add_child(_notes)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.visible = false
	col.add_child(_page)
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.add_child(_sheet)
	var back := Button.new()
	back.theme_type_variation = UiTheme.QUIET
	back.custom_minimum_size = Vector2(64, 60)
	back.position = Vector2(-8, -4)
	var sign_back := Instrument.new(Instrument.Kind.GLYPH)
	sign_back.glyph = "back"
	back.add_child(sign_back)
	back.pressed.connect(pick.bind(""))
	_page.add_child(back)
	_go_key = _key(tr("MAP_FISH_HERE"), func() -> void: spot_chosen.emit(spot_id()))
	_go_key.theme_type_variation = UiTheme.PRIMARY
	_go_key.custom_minimum_size = Vector2(0, 72)
	col.add_child(_go_key)


## Opened on a trip: it shows, it does not send anywhere.
func look_only() -> void:
	_go_key.visible = false


func _ready() -> void:
	refresh()


## The place's month, day and time of day now, by its own clock and sun.
func read_clock() -> void:
	clock = WorldClock.at(Db.database(), Db.constants(), spot(), Game.now_utc())
	month = int(clock["month"])
	day = int(clock["day"])
	slot = String(clock["slot"])


func spot() -> Dictionary:
	return Db.database()["spot"][spot_index]


func spot_id() -> String:
	return String(spot()["id"])


## The next or previous place, round the list: at its own time now, or at
## the moment that is being looked at.
func step(by: int) -> void:
	spot_index = posmod(spot_index + by, (Db.database()["spot"] as Array).size())
	if at_now():
		read_clock()
	picked = ""
	refresh()


func at_now() -> bool:
	return clock.has("minute")


## Looks at another month or time of day.
func go_to(a_month: int, a_slot: String) -> void:
	month = a_month
	slot = a_slot
	day = 15
	clock = {}
	refresh()


func back_to_now() -> void:
	read_clock()
	refresh()


## Opens a fish's page, or the list again with "".
func pick(species_id: String) -> void:
	picked = species_id if species_id != picked else ""
	refresh()


func today() -> Dictionary:
	return Almanac.today(Db.database(), Db.constants(), spot(), month, slot, String(clock.get("weather", "clear")) if at_now() else "clear")


func refresh() -> void:
	var db := Db.database()
	var k := Db.constants()
	var a := today()
	_title.text = tr(String(spot()["name_key"]))
	_sub.text = _moment(a)
	# Three lines, where the sea has a tide, begin higher to stay out of the water.
	_title.position.y = 14.0 if _sub.text.count("\n") < 2 else 4.0
	_sub.position.y = _title.position.y + (42.0 if _sub.text.count("\n") < 2 else 38.0)
	for l: Label in [_title, _sub]:
		l.add_theme_color_override("font_color", UiTheme.PEARL if slot == "night" else UiTheme.INK)
	_now_key.visible = not at_now()
	_bar.month = month
	_bar.slot = slot
	_bar.year = Almanac.year(db, k, spot(), slot, picked)
	_bar.hours = Almanac.day(db, k, spot(), month, picked)
	_bar.weather = {}
	if at_now():
		for f: Dictionary in Almanac.forecast(db, k, spot(), Game.now_utc()):
			_bar.weather[f["slot"]] = f["weather"]
	_bar.queue_redraw()
	_list_box.visible = picked == ""
	_page.visible = picked != ""
	if picked == "":
		_fill_list(a)
	for row: Dictionary in a["species"]:
		if row["species_id"] == picked:
			_sheet.show_fish(row, save, day, month)
	_show_water()


func _show_water() -> void:
	_water.picked = picked
	_water.show_place(spot(), Almanac.deepest(spot()), slot, today()["species"], 9)


func _fill_list(a: Dictionary) -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for row: Dictionary in a["species"]:
		var line := FishRow.new(row, Almanac.year(Db.database(), Db.constants(), spot(), String(row["best_slot"]), row["species_id"]), month)
		line.pressed.connect(pick.bind(row["species_id"]))
		_rows.add_child(line)
	var notes: Array[String] = []
	notes.append("\n".join(LimitWords.of_place(Db.database(), String(spot()["jurisdiction"]))))
	if at_now():
		var clim := Weather.climate(Db.database(), spot())
		var sky: Array[String] = []
		for f: Dictionary in Almanac.forecast(Db.database(), Db.constants(), spot(), Game.now_utc()):
			sky.append("%s %s" % [tr("SLOT_%s" % String(f["slot"]).to_upper()), tr(Weather.name_key(String(f["weather"]), clim))])
		notes.append(tr("ALMANAC_WEATHER") % ", ".join(sky))
	if spot().has("tide"):
		notes.append(tr("TIDE_NOTE"))
	notes.append(tr("ALMANAC_NOTE" if bool(a["official"]) else "ALMANAC_NOTE_GUIDES"))
	_notes.text = "\n\n".join(notes)


## The moment looked at in words, with the sea's temperature and the sun.
func _moment(a: Dictionary) -> String:
	var when := "%s, %s" % [tr("MONTH_%d" % month), tr("SLOT_%s" % slot.to_upper())]
	if at_now():
		when = "%s, %02d:%02d %s" % [tr("MONTH_%d" % month), int(clock["hour"]), int(clock["minute"]), tr("SLOT_%s" % slot.to_upper())]
	if not is_nan(float(a["temp_c"])):
		when += ", " + tr("ALMANAC_TEMP") % float(a["temp_c"])
	if at_now() and not is_nan(float(clock["rise_min"])):
		when += "\n" + tr("ALMANAC_SUN") % [WorldClock.hhmm(float(clock["rise_min"])), WorldClock.hhmm(float(clock["set_min"]))]
	if at_now() and clock.has("tide"):
		when += "\n%s: %s" % [Tide.words(clock), Tide.times(Db.database(), spot(), Game.now_utc())]
	return when


func _key(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22 if text.length() > 1 else 38)
	b.pressed.connect(on_press)
	return b
