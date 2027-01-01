class_name BaitScreen
extends Control
## The baiting screen (roadmap R20, owner 2026-11-20: "a separate screen:
## first choose the bait, then put it on by hand, with realistic mechanics
## and graphics"). Stage one is the tackle box, one tray for each rig; picking
## a lure or bait emits chosen(option) so the fishing screen switches the rig.
## Stage two is the bench (BaitBench) where it is put on the hook by hand;
## it emits done(quality).

signal chosen(option: Dictionary)
signal done(quality: float)
signal cancelled
signal leader_pressed

const CARD := Vector2(272, 424)            ## a compartment; a tray holds up to four
const GOOD_FOR_SHOWN := 3                 ## species named on a compartment; the rest are counted

var stage := ""          ## "choose" or "rig"
var kind := ""
var bench := BaitBench.new()
var tray := ""           ## the rig whose tray is open
var here: Array = []     ## the species of this place, named first on a compartment
var options: Array[Dictionary] = []
var _current := ["", ""]         ## the rig and the item in hand
var _title: Label
var _hint: Label
var _tabs: HBoxContainer
var _cards: HBoxContainer
var _back: Button
var _leader: Button              ## which leader the hook hangs on; hidden when the rig takes only its own


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	bench.visible = false
	bench.finished.connect(func(quality: float) -> void:
		visible = false
		done.emit(quality))
	add_child(bench)
	_title = _text(32)
	_title.position = Vector2(0, 18)
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 22.0
	_title.offset_bottom = 66.0
	add_child(_title)
	_hint = _text(22)
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.offset_top = 66.0
	_hint.offset_bottom = 100.0
	_hint.offset_left = 180.0
	_hint.offset_right = -180.0
	add_child(_hint)
	_back = Instrument.back_key(func() -> void:
		visible = false
		cancelled.emit())
	add_child(_back)
	_leader = Button.new()
	_leader.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_leader.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_leader.offset_left = 16.0
	_leader.offset_right = 192.0
	_leader.offset_top = -148.0
	_leader.offset_bottom = -24.0
	_leader.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leader.focus_mode = Control.FOCUS_NONE
	_leader.add_theme_font_size_override("font_size", 20)
	_leader.pressed.connect(func() -> void: leader_pressed.emit())
	add_child(_leader)
	_tabs = HBoxContainer.new()
	_cards = HBoxContainer.new()
	for row: HBoxContainer in [_tabs, _cards]:
		row.set_anchors_preset(Control.PRESET_CENTER)
		row.grow_horizontal = Control.GROW_DIRECTION_BOTH
		row.grow_vertical = Control.GROW_DIRECTION_BOTH
		row.add_theme_constant_override("separation", 14)
		add_child(row)
	_tabs.offset_top = -194.0   # on the open lid
	_tabs.offset_bottom = -194.0
	_cards.offset_top = 104.0
	_cards.offset_bottom = 104.0


## Opens on the choosing step with these options (Baiting.options), on the
## tray of the rig in hand; `species_here` are the species of the place.
func open_choose(list: Array[Dictionary], current_rig: String, current_item: String, species_here: Array = []) -> void:
	options = list
	here = species_here
	_current = [current_rig, current_item]
	stage = "choose"
	_leader.visible = false
	bench.visible = false
	_title.visible = true
	_hint.visible = true
	visible = true
	_title.text = tr("BAIT_CHOOSE_TITLE")
	_hint.text = tr("BAIT_CHOOSE_HINT")
	_tabs.visible = true
	_cards.visible = true
	open_tray(current_rig)


## Shows the compartments of one rig.
func open_tray(rig: String) -> void:
	tray = rig
	for row: HBoxContainer in [_tabs, _cards]:
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
	for t: String in FightSetup.TACKLES:
		_tabs.add_child(_tab(t))
	for o: Dictionary in options:
		if o["rig"] == rig:
			_cards.add_child(_card(o, _current == [o["rig"], o["item_id"]]))
	queue_redraw()


## The fish of a tray: those of its best bait that can be put on now.
func _tray_bites(rig: String) -> int:
	var most := 0
	for o: Dictionary in options:
		if o["rig"] == rig and not o.has("locked") and int(o["stock"]) > 0:
			most = maxi(most, int(o.get("bites", 0)))
	return most


func _tab(rig: String) -> Button:
	var b := Button.new()
	b.text = tr("RIG_SHORT_%s" % rig.to_upper())
	b.custom_minimum_size = Vector2(170, 72)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	if rig == tray:
		b.theme_type_variation = UiTheme.PRIMARY
	elif options.all(func(o: Dictionary) -> bool: return o["rig"] != rig or o.has("locked")):
		b.theme_type_variation = UiTheme.QUIET
	b.pressed.connect(open_tray.bind(rig))
	var pips := BitePips.new(_tray_bites(rig))
	pips.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	pips.offset_top = -20.0
	pips.offset_bottom = -6.0
	b.add_child(pips)
	return b


## Opens on the hook for one kind of bait; item_id says which one is drawn.
func open_rig(bait_kind: String, title_text: String, item_id: String) -> void:
	kind = bait_kind
	stage = "rig"
	visible = true
	for c: Control in [_cards, _tabs, _title, _hint]:
		c.visible = false
	bench.open(bait_kind, title_text, item_id)
	queue_redraw()


## The box is drawn behind the compartments, so it follows them while they are
## laid out and pointed at.
func _process(_delta: float) -> void:
	if visible and stage == "choose":
		queue_redraw()


## The leader's key beside the board ("" hides it), and whether it is a steel one.
func show_leader(text: String, wire: bool) -> void:
	_leader.text = text
	_leader.visible = text != "" and stage == "rig"
	bench.wire_leader = wire


## One compartment of the tackle box: the lure or bait as a picture, its
## name, what it is for, how many are in the bag or the level that opens it,
## and the fish it suits here.
func _card(o: Dictionary, current: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.disabled = int(o["stock"]) <= 0 or o.has("locked")
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.set_meta("current", current)
	var art := TacklePicture.new(String(o["item_id"]), o.has("locked"))
	art.set_anchors_preset(Control.PRESET_TOP_WIDE)
	art.offset_top = 32.0
	art.offset_bottom = 140.0
	art.offset_left = 16.0
	art.offset_right = -16.0
	b.add_child(art)
	var pips := BitePips.new(int(o.get("bites", 0)))
	pips.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	pips.offset_top = 14.0
	pips.offset_bottom = 28.0
	b.add_child(pips)
	var words := RichTextLabel.new()
	words.bbcode_enabled = true
	words.scroll_active = false
	words.add_theme_font_size_override("normal_font_size", 20)
	words.add_theme_font_size_override("bold_font_size", 22)
	var soft := UiTheme.INK_SOFT.to_html(false)
	var suited := Baiting.good_for(Db.database(), Db.constants(), o, here)
	var names: Array[String] = []
	for key: String in suited.slice(0, GOOD_FOR_SHOWN):
		names.append(tr(key))
	if suited.size() > GOOD_FOR_SHOWN:
		names.append("+%d" % (suited.size() - GOOD_FOR_SHOWN))
	var lines: Array[String] = ["[b]%s[/b]" % tr(o["name_key"]), "[color=#%s]%s[/color]" % [soft, facts(o)], tr(tip_key(o["item_id"]))]
	if o.has("locked"):
		lines.append("[color=#%s]%s[/color]" % [UiTheme.CORAL_INK.to_html(false), String(o["locked"])])
	else:
		lines.append(tr("BAIT_IN_BAG") % int(o["stock"]))
	if not names.is_empty():
		lines.append("[color=#%s]%s[/color]" % [soft, tr("BAIT_GOOD_FOR") % ", ".join(names)])
	words.text = "[center]%s[/center]" % "\n".join(lines)
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.offset_left = 12.0
	words.offset_right = -12.0
	words.offset_top = 146.0
	words.offset_bottom = -8.0
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(words)
	b.pressed.connect(func() -> void: chosen.emit(o))
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	return b


## What is written of a lure or bait: its length, and for a lure its weight
## and the depth it runs at.
static func facts(o: Dictionary) -> String:
	var lure := Db.record("lure", o["item_id"])
	if lure.is_empty():
		return TranslationServer.translate("TACKLE_FACTS_BAIT") % String.num(float(Db.record("bait", o["item_id"])["size_cm"]), 1)
	return TranslationServer.translate("TACKLE_FACTS") % [String.num(float(lure["length_cm"]), 1), String.num(float(lure["weight_g"]), 1), String.num(float(lure["run_depth_min_m"]), 1), String.num(float(lure["run_depth_max_m"]), 1)]


## One sentence on what it is for.
static func tip_key(item_id: String) -> String:
	return "TACKLE_TIP_%s" % item_id.to_upper()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MIST)
	if stage == "choose":
		_draw_tackle_box()


## The choosing step: an open tackle box, its tray of compartments behind
## the cards, the chosen one ringed in apricot, a closed one grey.
func _draw_tackle_box() -> void:
	if not _cards.visible or _cards.get_child_count() == 0:
		return
	var box := Rect2(_cards.position, _cards.size).grow(20.0)
	box = box.merge(Rect2(Vector2(_tabs.position.x - 20.0, box.position.y), Vector2(_tabs.size.x + 40.0, 1.0)))   # as wide as the lid
	var lid := Rect2(_tabs.position, _tabs.size).grow(18.0)
	lid.size.y = box.position.y - lid.position.y
	var plastic := StyleBoxFlat.new()
	plastic.bg_color = UiTheme.SEA_GLASS
	plastic.set_corner_radius_all(22)
	plastic.shadow_color = Color(UiTheme.INK, 0.25)
	plastic.shadow_size = 18
	plastic.shadow_offset = Vector2(0, 8)
	draw_style_box(plastic, box)
	# The lid stands open behind the tray, with its hinges.
	var lid_box := plastic.duplicate() as StyleBoxFlat
	lid_box.bg_color = UiTheme.SEA_GLASS.darkened(0.1)
	lid_box.shadow_size = 0
	lid_box.corner_radius_bottom_left = 4
	lid_box.corner_radius_bottom_right = 4
	draw_style_box(lid_box, lid)
	for hx: float in [0.2, 0.8]:
		var h := Vector2(lid.position.x + lid.size.x * hx, lid.end.y)
		draw_rect(Rect2(h + Vector2(-26, -6), Vector2(52, 12)), UiTheme.INK_SOFT)
		draw_circle(h, 5.0, UiTheme.PEARL)
	draw_line(box.position + Vector2(24, 2), Vector2(box.end.x - 24, box.position.y + 2), Color(1, 1, 1, 0.5), 2.0)   # the rim's light
	for c in _cards.get_children():
		var b := c as Button
		if b == null or b.is_queued_for_deletion():
			continue
		var cell := Rect2(b.position + _cards.position, b.size)
		var well := StyleBoxFlat.new()
		well.bg_color = UiTheme.PEARL if not b.disabled else UiTheme.MIST
		well.set_corner_radius_all(14)
		well.border_color = UiTheme.SEA_GLASS.darkened(0.25)
		well.border_width_top = 4   # the inner shadow under the rim
		well.border_width_left = 2
		if bool(b.get_meta("current", false)):
			well.border_color = UiTheme.APRICOT_EDGE
			well.set_border_width_all(5)
		elif b.is_hovered() and not b.disabled:
			well.border_color = UiTheme.APRICOT
			well.set_border_width_all(2)
		draw_style_box(well, cell)


func _text(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
