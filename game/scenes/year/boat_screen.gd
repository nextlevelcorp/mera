class_name BoatScreen
extends Control
## One lesson of the angler's year, from the rowing boat (2026-12-24). At the
## right the three questions every catch answers: when, with what, how deep.
## The player tries an answer to each, and the fish in the water say whether
## it is right (BoatView): the month's fish comes and takes, or turns away
## under a picture of the reason, and the question gets its tick or its cross
## (BoatWater.known). One round key strikes and then pulls the fish up by the
## game's own fight. A fish of the month in the boat is the lesson learnt
## (Profile.finish_lesson) and shown as its rule (LessonCard). The fish goes
## back, so nothing enters the log or the bag. Emits closed, guide_requested
## or spot_chosen(spot_id).

signal closed
signal guide_requested
signal spot_chosen(spot_id: String)

const PANEL_W := 372.0
const GOOD := Color("4f9d7c")
const ABOARD_S := 0.9        ## a landed fish on its way into the boat

var lesson := {}
var water: BoatWater
var view := BoatView.new()
var offers: Array[Dictionary] = []
var fight: FightController
var hook := {}               ## BoatWater.strike's fish while it is on
var held := false            ## the round key is down
var pay := {}                ## Profile.finish_lesson's result once learnt
var card: LessonCard
var _skies := {}             ## slot -> Button
var _baits: Array[Button] = []
var _marks := {}             ## "hour", "bait", "depth" -> Control
var _deep := Label.new()
var _key: Button
var _hint: Label
var _hint_left_s := 0.0
var _sound: SoundDirector
var _paused := false
var _aboard := {}            ## that fish: {left_s, species_id, length_cm}; no key answers meanwhile
var _shown := {}             ## water.known as the marks were last drawn
var _last_m := 0.0
var _was := {}               ## the fight's signs a moment ago, for the splashes


func _init(a_lesson: Dictionary, a_slot: String = "day", seed_value: int = 1) -> void:
	lesson = a_lesson
	water = BoatWater.new(Db.database(), Db.constants(), lesson, a_slot, seed_value)
	offers = YearLessons.offer(Db.database(), Db.constants(), lesson)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.right = PANEL_W + 12.0
	view.show_sea(water)
	view.lowered.connect(func(metres: float) -> void: water.lower_to(metres))
	add_child(view)
	add_child(Instrument.back_key(func() -> void:
		if _aboard.is_empty():
			closed.emit()))
	var guide := Button.new()
	guide.text = tr("GUIDE_KEY")
	guide.add_theme_font_size_override("font_size", 18)
	guide.position = Vector2(16, 124)
	guide.custom_minimum_size = Vector2(104, 96)
	guide.pressed.connect(func() -> void: guide_requested.emit())
	add_child(Instrument.dress(guide, "fish", UiTheme.SEA_GLASS, true))
	_hint = UiTheme.chip(Label.new())
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var foot := CenterContainer.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_right = -PANEL_W - 12.0
	foot.offset_top = -66.0
	foot.offset_bottom = -14.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_hint)
	add_child(foot)
	_build_panel()
	_sound = SoundDirector.new()
	add_child(_sound)
	if OS.has_feature("mera_debug"):
		var answers := Button.new()
		answers.text = "Debug: answers"
		answers.add_theme_font_size_override("font_size", 16)
		answers.position = Vector2(16, 232)
		answers.custom_minimum_size = Vector2(104, 44)
		answers.pressed.connect(show_answers)
		add_child(answers)


func _build_panel() -> void:
	var side := PanelContainer.new()
	side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	side.offset_left = -PANEL_W
	side.offset_right = -12
	side.offset_top = 12
	side.offset_bottom = -12
	add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	side.add_child(col)
	var sp := water.species(lesson["species_id"])
	var head := Control.new()
	head.custom_minimum_size = Vector2(0, 92)
	head.draw.connect(func() -> void:
		var font := ThemeDB.fallback_font
		var w := head.size.x
		head.draw_texture_rect(FishPicture.held_by(head, sp["id"]), Rect2(w - 156.0, 8.0, 156.0, 78.0), false)
		head.draw_string(font, Vector2(0, 20), tr("MONTH_%d" % int(lesson["month"])).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, w - 150.0, 19, UiTheme.INK_SOFT)
		var fish_name := tr(sp["name_key"])
		if font.get_string_size(fish_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > w - 158.0:   # a long name takes two lines
			head.draw_multiline_string(font, Vector2(0, 41), fish_name, HORIZONTAL_ALIGNMENT_LEFT, w - 158.0, 19, 2, UiTheme.INK)
		else:
			head.draw_string(font, Vector2(0, 54), fish_name, HORIZONTAL_ALIGNMENT_LEFT, w - 156.0, UiTheme.fit_size(fish_name, w - 160.0, 30), UiTheme.INK)
		var place := tr(water.spot["name_key"])
		head.draw_string(font, Vector2(0, 88), place, HORIZONTAL_ALIGNMENT_LEFT, w - 150.0, UiTheme.fit_size(place, w - 160.0, 18), UiTheme.INK_SOFT))
	col.add_child(head)
	_question(col, "hour", "LESSON_WHEN")
	var hours := HBoxContainer.new()
	hours.add_theme_constant_override("separation", 6)
	col.add_child(hours)
	for s: String in Almanac.SLOTS:
		var b := _choice(Vector2(0, 72), func() -> void: pick_slot(s))
		b.draw.connect(func() -> void:
			TimeBar.draw_sky(b, Rect2(7, 7, b.size.x - 14.0, 34), s)
			var word := tr("SLOT_%s" % s.to_upper())
			_word(b, word, 61.0, 16)
			_ring(b, water.slot == s, "hour"))
		hours.add_child(b)
		_skies[s] = b
	_question(col, "bait", "LESSON_WITH")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for i in offers.size():
		var o := offers[i]
		var b := _choice(Vector2(0, 84), func() -> void: pick_bait(i))
		b.draw.connect(func() -> void:
			TackleArt.draw_item(b, o["item_id"], Rect2(12, 8, b.size.x - 24.0, 44))
			var word := tr(o["name_key"])
			_word(b, word, 73.0, 16)
			_ring(b, water.option == o, "bait"))
		grid.add_child(b)
		_baits.append(b)
	_question(col, "depth", "LESSON_DEEP")
	_deep.add_theme_font_size_override("font_size", 20)
	_key = Button.new()
	_key.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:   # it draws itself
		_key.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_key.button_down.connect(press)
	_key.button_up.connect(func() -> void: held = false)
	_key.draw.connect(_draw_key)
	col.add_child(_key)


## A line of the notebook: the question and what is known of its answer.
func _question(col: VBoxContainer, about: String, text_key: String) -> void:
	var row := HBoxContainer.new()
	var words := Label.new()
	words.text = tr(text_key)
	words.add_theme_font_size_override("font_size", 20)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	if about == "depth":
		row.add_child(_deep)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(34, 28)
	mark.draw.connect(func() -> void: _draw_mark(mark, String(water.known[about])))
	row.add_child(mark)
	_marks[about] = mark
	col.add_child(row)


## A word across a key, on two smaller lines when it is long.
func _word(b: Button, text: String, y: float, wished: int) -> void:
	var font := ThemeDB.fallback_font
	var w := b.size.x - 10.0
	if text.contains(" ") and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > w:
		b.draw_multiline_string(font, Vector2(5, y - 15.0), text, HORIZONTAL_ALIGNMENT_CENTER, w, 12, 2, UiTheme.INK)
		return
	var fs := wished
	while fs > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	b.draw_string(font, Vector2(5, y), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, UiTheme.INK)


func _choice(least: Vector2, on_press: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = least
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_press)
	return b


func _draw_mark(on: Control, state: String) -> void:
	var c := on.size * 0.5 + Vector2(4, 0)
	on.draw_circle(c, 13.0, {"": UiTheme.LINE, "right": GOOD, "wrong": UiTheme.CORAL_INK}[state], true, -1.0, true)
	match state:
		"":
			on.draw_string(ThemeDB.fallback_font, c + Vector2(-10, 6.5), "?", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, UiTheme.INK)
		"right":
			on.draw_polyline([c + Vector2(-6, 0), c + Vector2(-1.5, 5), c + Vector2(6.5, -5)], UiTheme.PEARL, 3.0, true)
		"wrong":
			on.draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), UiTheme.PEARL, 3.0, true)
			on.draw_line(c + Vector2(5, -5), c + Vector2(-5, 5), UiTheme.PEARL, 3.0, true)


## The edge of what is chosen, in the colour of what is known of it.
func _ring(b: Button, on: bool, about: String) -> void:
	if not on:
		return
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_corner_radius_all(14)
	box.set_border_width_all(4)
	box.border_color = {"": UiTheme.APRICOT_EDGE, "right": GOOD, "wrong": UiTheme.CORAL_INK}[String(water.known[about])]
	b.draw_style_box(box, Rect2(Vector2.ZERO, b.size))


## The round key: it calls when a fish is on the bait, and in the fight its
## ring fills with the line's tension.
func _draw_key() -> void:
	var font := ThemeDB.fallback_font
	var c := _key.size * 0.5
	var r := minf(_key.size.x, _key.size.y) * 0.5 - 10.0
	var called := water.phase == BoatWater.TAKE
	var fill := UiTheme.APRICOT if called or fight != null else UiTheme.PEARL
	if called:
		r += 5.0 * sin(Time.get_ticks_msec() * 0.02)
	_key.draw_circle(c + Vector2(0, 4), r, Color(UiTheme.INK, 0.10), true, -1.0, true)
	_key.draw_circle(c, r, fill.darkened(0.08) if held else fill, true, -1.0, true)
	_key.draw_arc(c, r, 0.0, TAU, 64, UiTheme.LINE if fill == UiTheme.PEARL else UiTheme.APRICOT_EDGE, 3.0, true)
	if fight != null:
		var share := clampf(float(view.fight.get("tension_ratio", 0.0)), 0.0, 1.0)
		var hot := GOOD if share < 0.55 else (UiTheme.APRICOT_EDGE if share < 0.8 else UiTheme.CORAL_INK)
		_key.draw_arc(c, r - 12.0, 0.0, TAU, 64, Color(UiTheme.INK, 0.10), 12.0, true)
		_key.draw_arc(c, r - 12.0, -PI * 0.5, -PI * 0.5 + TAU * share, 64, hot, 12.0, true)
	var word := tr("FIGHT_PULL" if fight != null else "FISH_STRIKE")
	var fs := UiTheme.fit_size(word, r * 1.45, 30)
	_key.draw_string(font, c + Vector2(-r, fs * 0.36), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, UiTheme.INK if called or fight != null else UiTheme.INK_SOFT)


func _ready() -> void:
	_sound.set_conditions(2.0, 0.15)
	_sound.set_shore({"slot": water.slot, "month": int(lesson["month"])}, "boat")
	_say("LESSON_PICK_BAIT", 0.0)
	refresh()


## While the guide lies over it nothing moves.
func pause(on: bool) -> void:
	_paused = on
	visible = not on
	view.set_process(not on)


func pick_slot(s: String) -> void:
	if _busy() or s == water.slot:
		return
	water.set_slot(s)
	view.show_sea(water)
	_sound.set_shore({"slot": s, "month": int(lesson["month"])}, "boat")
	refresh()


func pick_bait(i: int) -> void:
	if _busy():
		return
	water.set_option(offers[i])
	if water.want_m == 0.0:
		water.lower_to(water.deep_m * 0.12)
		_say("LESSON_LOWER", 6.0)
	_sound.play("lure_drop", -8.0)
	refresh()


## Debug: the hour, the bait and the depth that catch the month's fish.
func show_answers() -> void:
	var sp := water.species(lesson["species_id"])
	var by_slot: Dictionary = sp["activity_by_slot"]
	pick_slot(Almanac.SLOTS.reduce(func(a: String, b: String) -> String: return b if float(by_slot[b]) > float(by_slot[a]) else a))
	for i in offers.size():
		if BoatWater.dislikes(Db.constants(), Baiting.item_of(Db.database(), offers[i]), sp) == "":
			pick_bait(i)
			break
	for f: Dictionary in water.fish:
		if f["species_id"] == sp["id"]:
			water.lower_to(float(f["home"]))
			break


## A fish is on the line or on its way into the boat.
func _busy() -> bool:
	return fight != null or not _aboard.is_empty()


## The round key goes down: a strike, or in a fight the pull.
func press() -> void:
	held = true
	if _busy() or card != null or water.option.is_empty():
		return
	hook = water.strike()
	if hook.is_empty():
		_say("LESSON_EARLY", 3.0)
		return
	fight = FightController.new(water.fight_context(hook), Db.constants(), hash([lesson["month"], water.time_s]))
	view.fight = fight.hud()
	_last_m = fight.sim.distance_m
	view.hooked = {"species_id": hook["species_id"], "depth_m": hook["depth_m"], "start_m": _last_m}
	Input.vibrate_handheld(45)
	_sound.play("splash", -6.0)
	_say("LESSON_FIGHT", 0.0)
	refresh()


func _process(delta: float) -> void:
	if _paused:
		return
	if _hint_left_s > 0.0:
		_hint_left_s -= delta
		if _hint_left_s <= 0.0:
			_say("LESSON_WAIT" if not water.option.is_empty() else "LESSON_PICK_BAIT", 0.0)
	if fight != null:
		_step_fight(delta)
	elif not _aboard.is_empty():
		_aboard["left_s"] = float(_aboard["left_s"]) - delta
		if float(_aboard["left_s"]) <= 0.0:
			_take_aboard()
	elif card == null:
		water.advance(delta)
		_hear()
	if water.known != _shown:
		refresh()
	_deep.text = "%d m" % roundi(water.want_m) if water.want_m > 0.0 else ""
	_key.queue_redraw()


## What the fish did: words, sounds and the marks.
func _hear() -> void:
	var its := tr(water.species(lesson["species_id"])["name_key"])
	for e: Dictionary in water.events:
		match String(e["type"]):
			"take":
				Input.vibrate_handheld(60)
				_sound.play("line_zip", -10.0)
				_say("LESSON_TAKE", 0.0)
			"missed":
				_say("LESSON_MISSED", 3.0)
			"turned":
				if e["species_id"] == lesson["species_id"]:
					_hint_with(tr("LESSON_%s" % String(e["reason"]).to_upper()) % its, 5.0)
	water.events.clear()
	if water.phase == BoatWater.FISHING and water.known["depth"] == "wrong" and _hint_left_s <= 0.0:
		_hint_with(tr("LESSON_DEEPER" if water.depth_way > 0 else "LESSON_HIGHER") % its, 4.0)


func _step_fight(delta: float) -> void:
	view.fight = fight.advance(delta, BoatWater.pull_input(Db.constants(), fight, held))
	var hud := view.fight
	var rate := (fight.sim.distance_m - _last_m) / maxf(delta, 0.001)
	_last_m = fight.sim.distance_m
	_sound.set_reel(rate, true)
	_sound.set_tension(hud["tension_ratio"])
	if bool(hud["jumping"]) and not bool(_was.get("jumping", false)):
		_sound.play("splash", -2.0)
		Input.vibrate_handheld(40)
	_was = hud
	if not fight.sim.is_over():
		return
	_sound.set_reel(0.0, false)
	_sound.set_tension(0.0)
	var landed := fight.sim.outcome == FightSim.OUTCOME_LANDED
	fight = null
	view.fight = {}
	held = false
	if landed:
		_aboard = {"left_s": ABOARD_S, "species_id": hook["species_id"], "length_cm": float((water.fight_context(hook)["play"] as Dictionary)["fish_length_cm"])}
		view.landed_s = 0.0
		_sound.play("splash_heavy", -8.0)
		return
	_hint_with(tr(FightSim.outcome_key(String(hud["outcome"]), hud)), 4.0)
	water.go_on()


## The landed fish is in the boat: the lesson's end, or back in the water.
func _take_aboard() -> void:
	var got := _aboard
	_aboard = {}
	view.landed_s = -1.0
	if got["species_id"] == lesson["species_id"]:
		learn(got["length_cm"])
		return
	_hint_with(tr("LESSON_OTHER") % [tr(water.species(got["species_id"])["name_key"]), tr(water.species(lesson["species_id"])["name_key"])], 5.0)
	water.go_on()


## The month's fish is in the boat: the lesson is learnt, and paid once.
func learn(length_cm: float) -> void:
	pay = Profile.finish_lesson(int(lesson["month"]))
	card = LessonCard.new(lesson, water, length_cm, pay)
	card.back_chosen.connect(func() -> void: closed.emit())
	card.spot_chosen.connect(func() -> void: spot_chosen.emit(String(lesson["spot_id"])))
	add_child(card)
	_hint.get_parent().visible = false


func refresh() -> void:
	_shown = water.known.duplicate()
	for b: Button in _skies.values() + _baits:
		b.queue_redraw()
	for about: String in _marks:
		(_marks[about] as Control).queue_redraw()


func _say(key: String, seconds: float) -> void:
	_hint_with(tr(key), seconds)


## seconds: how long, 0 for until something else is said.
func _hint_with(text: String, seconds: float) -> void:
	_hint.text = text
	_hint_left_s = seconds
