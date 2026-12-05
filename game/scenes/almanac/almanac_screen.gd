class_name AlmanacScreen
extends Control
## "What is biting now" (proof sprint, 2026-11-28): for a real place, its
## month and time of day now (by its own clock and sun, WorldClock), the fish
## found there with the game's estimate of how likely each is now and its best
## time, next to what is sourced: the sunrise and sunset there today, the sea
## temperature, the legal size, the closed season and the day limit. One
## place at a time, stepped with the arrows; "Fish here" goes to it. Reads
## Almanac; holds no rules. Emits spot_chosen(spot_id) or closed.

signal spot_chosen(spot_id: String)
signal closed

const LEVEL_COLOURS := {"good": Color(0.45, 0.8, 0.5), "some": Color(0.9, 0.78, 0.4), "few": Color(0.85, 0.6, 0.45), "out": Color(0.6, 0.6, 0.62)}

var spot_index := 0
var month := 1
var day := 15
var slot := "day"
var clock := {}   ## WorldClock.at for the place now (empty: a moment set by hand)
var _title: Label
var _sub: Label
var _body: RichTextLabel


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.1, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var back := _key(tr("PROTO_BACK"), func() -> void: closed.emit())
	back.position = Vector2(16, 16)
	add_child(back)
	var prev := _key("‹", func() -> void: step(-1))
	prev.position = Vector2(190, 16)
	prev.custom_minimum_size = Vector2(80, 80)
	add_child(prev)
	var next := _key("›", func() -> void: step(1))
	next.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	next.position = Vector2(-96, 16)
	next.custom_minimum_size = Vector2(80, 80)
	add_child(next)
	_title = _label(30)
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_left = 280
	_title.offset_right = -110
	_title.offset_top = 18
	_title.offset_bottom = 58
	add_child(_title)
	_sub = _label(19)
	_sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_sub.offset_left = 280
	_sub.offset_right = -110
	_sub.offset_top = 58
	_sub.offset_bottom = 96
	add_child(_sub)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 40
	scroll.offset_right = -40
	scroll.offset_top = 110
	scroll.offset_bottom = -110
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_font_size_override("normal_font_size", 22)
	_body.add_theme_font_size_override("bold_font_size", 24)
	_body.add_theme_color_override("default_color", UiTheme.ROPE)
	scroll.add_child(_body)
	var go := _key(tr("MAP_FISH_HERE"), func() -> void: spot_chosen.emit(spot_id()))
	go.theme_type_variation = UiTheme.PRIMARY
	go.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	go.grow_horizontal = Control.GROW_DIRECTION_BOTH
	go.position = Vector2(-180, -96)
	go.custom_minimum_size = Vector2(360, 80)
	add_child(go)
	read_clock()


func _ready() -> void:
	refresh()


## The place's month, day and time of day now, by its own clock and sun.
func read_clock() -> void:
	clock = WorldClock.at(Db.database(), Db.constants(), Db.database()["spot"][spot_index], Game.now_utc())
	month = int(clock["month"])
	day = int(clock["day"])
	slot = String(clock["slot"])


func spot_id() -> String:
	return String(Db.database()["spot"][spot_index]["id"])


## The next or previous place, round the list.
func step(by: int) -> void:
	spot_index = posmod(spot_index + by, (Db.database()["spot"] as Array).size())
	read_clock()
	refresh()


## The almanac of the place, month and slot as text.
func refresh() -> void:
	var spot: Dictionary = Db.database()["spot"][spot_index]
	var a := Almanac.today(Db.database(), Db.constants(), spot, month, slot)
	_title.text = tr("ALMANAC_TITLE") % tr(String(spot["name_key"]))
	var sub: Array[String] = [tr("MONTH_%d" % month), tr("SLOT_%s" % slot.to_upper())]
	if clock.has("minute"):
		sub[1] = "%02d:%02d %s" % [int(clock["hour"]), int(clock["minute"]), sub[1]]
		if not is_nan(float(clock["rise_min"])):
			sub.append(tr("ALMANAC_SUN") % [WorldClock.hhmm(float(clock["rise_min"])), WorldClock.hhmm(float(clock["set_min"]))])
	if not is_nan(float(a["temp_c"])):
		sub.append(tr("ALMANAC_TEMP") % float(a["temp_c"]))
	_sub.text = " · ".join(sub)
	var parts: Array[String] = []
	for row: Dictionary in a["species"]:
		var c: Color = LEVEL_COLOURS[row["level"]]
		var line := "[b]%s[/b]  [i]%s[/i]\n[color=#%s]%s[/color] · %s" % [
			tr(String(row["name_key"])), String(row["scientific_name"]), c.to_html(false),
			tr("ALMANAC_LEVEL_%s" % String(row["level"]).to_upper()), tr("ALMANAC_BEST") % tr("SLOT_%s" % String(row["best_slot"]).to_upper())]
		var rules: Array[String] = []
		if float(row["min_length_cm"]) > 0.0:
			rules.append(tr("ALMANAC_MIN") % float(row["min_length_cm"]))
		else:
			rules.append(tr("ALMANAC_NO_MIN"))
		if String(row["closed_season"]) != "":
			var dates := Almanac.closed_dates(String(row["closed_season"]))
			var span := String(row["closed_season"])
			if dates.size() == 4:
				span = "%d %s – %d %s" % [dates[0], tr("MONTH_%d" % dates[1]), dates[2], tr("MONTH_%d" % dates[3])]
			rules.append(tr("ALMANAC_CLOSED") % span)
			if Almanac.is_closed(dates, day, month):
				rules.append("[color=#e07a5f]%s[/color]" % tr("ALMANAC_CLOSED_NOW"))
		line += " · " + " · ".join(rules)
		parts.append(line)
	if float(a["day_limit_kg"]) > 0.0:
		parts.append(tr("ALMANAC_DAY_LIMIT") % float(a["day_limit_kg"]))
	parts.append("[color=#9aa4a8]%s[/color]" % tr("ALMANAC_NOTE" if bool(a["official"]) else "ALMANAC_NOTE_GUIDES"))
	_body.text = "\n\n".join(parts)


func _key(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = UiTheme.GLASS_KEY
	b.custom_minimum_size = Vector2(150, 80)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(on_press)
	return b


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", UiTheme.ROPE)
	return l
