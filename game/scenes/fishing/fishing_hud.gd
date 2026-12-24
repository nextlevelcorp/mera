class_name FishingHud
extends Control
## The controls of the fishing screen (PRD F4-F11): the cast and strike
## button, the reel pad, drag slider and pull button of the fight, the wait
## buttons, the status and hint texts, and the rig, catch log, result, why
## and settings panels. It builds and owns the widgets and the raw thumb
## state (reel, pull, side strain, drag); what a press means is decided by
## the fishing screen, which it calls. Split from fishing_screen.gd on
## 2026-11-17 (roadmap R1) without changing the layout or behaviour.

const TOUCH_MIN := 96.0
const RESULT_WORDS_H := 350.0   ## the result's words, before they scroll
const TILE_W := 112.0

var scr: FishingScreen
var motion_chip: Button
var mon_label: Label
var depth_label: Label
var cast_card: CastCard   ## what is right and wrong with the bait in the water
var mon_pull: ProgressBar
var mon_jig: ProgressBar
var reel_pressed := false
var reel_y := 0.0
var pull_pressed := false
var steer := 0.0
var drag_ratio := 0.33
var reel_pad: Control
var drag_slider: Control
var pull_button: Button
var main_button: Button
var reel_in_button: Button
var speed_button: Button
var rig_button: Button
var log_button: Button
var bait_button: Button
var wait_button: Button
var wait_panel: WaitPanel
var boat_button: Button
var anchor_button: Button
var drift_button: Button
var status_label: Label
var toast_label: Label
var name_card: NameCard      ## a named big fish on the hook
var hint_label: Label
var move_label: Label   ## the fish's move in a fight: a jump, a dive, a head shake (2026-12-19)
var tension_label: Label
var distance_label: Label
var rig_panel: Control
var rig_label: Label
var float_row: HBoxContainer
var float_label: Label
var bait_cycle: Button
var rig_cycle: Button
var leader_key: Button
var position_cycle: Button
var result_panel: Control
var release_button: Button
var card_button: Button
var photo_button: Button
var result_scroll: ScrollContainer
var result_label: Label
var result_detail: Label
var log_panel: Control
var why_panel: Control
var why_text: Label
var why_head: Label
var why_board: WhyBoard
var why_button: Button
var settings_panel: Control
var settings_button: Button
var vol_slider: HSlider
var sens_slider: HSlider
var flip_check: CheckButton
var log_text: Label          ## how much of the season is still missing
var log_rows: VBoxContainer   ## a FishRow for each fish of the place
var log_note: Label
## The link challenge's end (Challenge): the score, the rival's and the share key.
var challenge_panel: Control
var challenge_label: Label
var challenge_detail: Label
var challenge_share: Button
## The drawn instruments over the fight and cast controls (docs/design/sedef.md).
var cast_dial: Instrument
var reel_gauge: Instrument
var drag_lever: Instrument
var pull_well: Instrument


func _init(screen: FishingScreen) -> void:
	scr = screen
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_build_rig_panel()
	_build_result()
	_build_log()
	_build_why()
	_build_settings()
	_build_challenge()
	for c: Node in get_children():   # a long word widens a right-hand key inwards
		if c is Button and (c as Button).anchor_left == 1.0:
			(c as Button).grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _build_hud() -> void:
	var back := _button(tr("PROTO_BACK"), 22, func() -> void: scr.leave())
	_tile(back, 16.0, "back", UiTheme.MIST)
	add_child(back)

	status_label = UiTheme.chip(_label(20))
	add_child(status_label)
	status_label.position = Vector2(16.0 + TILE_W + 12.0, 16)

	# Motion status: in the settings sheet (2026-12-12: less on the screen),
	# shown only where the browser can send motion and it is not on yet. A
	# tap on it (like any tap) lets iPhone Safari ask for permission.
	motion_chip = _button("", 20, func() -> void:
		if scr._motion:
			scr._motion.request_permission())
	motion_chip.anchor_left = 1.0
	motion_chip.anchor_right = 1.0
	motion_chip.offset_left = -360.0
	motion_chip.offset_right = -16.0
	motion_chip.offset_top = 100.0
	motion_chip.offset_bottom = 150.0
	motion_chip.custom_minimum_size = Vector2(0, 40)
	motion_chip.clip_text = true
	motion_chip.visible = false

	# What is happening, from the top down: the numbers, then the words.
	var column := UiTheme.chip_column(108.0)
	add_child(column)
	var numbers := HBoxContainer.new()
	numbers.alignment = BoxContainer.ALIGNMENT_CENTER
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numbers.add_theme_constant_override("separation", 8)
	column.add_child(numbers)
	distance_label = UiTheme.chip(_label(28))
	numbers.add_child(distance_label)
	tension_label = UiTheme.chip(_label(22))
	tension_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numbers.add_child(tension_label)
	depth_label = UiTheme.chip(_label(20))
	column.add_child(depth_label)
	hint_label = UiTheme.chip(_label(22), UiTheme.BUTTER)
	hint_label.text = tr("FISH_OVERMATCHED")
	hint_label.visible = false
	column.add_child(hint_label)
	move_label = UiTheme.chip(_label(32), UiTheme.CORAL)
	move_label.visible = false
	column.add_child(move_label)
	toast_label = UiTheme.chip(_label(26))
	toast_label.visible = false
	column.add_child(toast_label)

	cast_card = CastCard.new()
	cast_card.visible = false
	add_child(cast_card)
	name_card = NameCard.new()
	add_child(name_card)

	# Fight controls.
	reel_pad = _pad(tr("FIGHT_REEL"))
	_place_bottom(reel_pad, false, Vector2(260, 300), 16.0)
	reel_pad.gui_input.connect(_on_reel_input)
	reel_gauge = _skin(reel_pad, Instrument.Kind.REEL, tr("FIGHT_REEL"))
	drag_slider = _pad(tr("FIGHT_DRAG"))
	# Beside the reel it belongs to, so the hands and the rod stay in sight.
	_place_bottom(drag_slider, false, Vector2(120, 300), 288.0)
	drag_slider.gui_input.connect(_on_drag_input)
	drag_lever = _skin(drag_slider, Instrument.Kind.LEVER, tr("FIGHT_DRAG"))
	pull_button = _button(tr("FIGHT_PULL"), 28, Callable())
	_place_bottom(pull_button, true, Vector2(210, 210), 16.0)
	pull_button.button_down.connect(func() -> void: pull_pressed = true)
	pull_button.button_up.connect(func() -> void: pull_pressed = false)
	# A second finger does not emulate a mouse, so listen to raw touch as well.
	pull_button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			pull_pressed = event.pressed
		# Where the thumb sits sideways on the button is the side strain.
		if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse:
			steer = FightController.steer_from_pad(event.position.x, pull_button.size.x))
	pull_well = _skin(pull_button, Instrument.Kind.WELL, tr("FIGHT_PULL"))
	add_child(pull_button)

	# Cast / strike: the same right-corner button.
	main_button = _button(tr("FISH_CAST"), 32, Callable())
	main_button.theme_type_variation = UiTheme.PRIMARY
	_place_bottom(main_button, true, Vector2(220, 220), 16.0)
	cast_dial = _skin(main_button, Instrument.Kind.DIAL, main_button.text)
	main_button.button_down.connect(scr._on_main_down)
	main_button.button_up.connect(scr._on_main_up)
	main_button.gui_input.connect(scr._on_main_input)
	add_child(main_button)

	# Wait controls on the left.
	reel_in_button = _button(tr("FISH_REEL_IN"), 24, scr.reel_in)
	_tile(reel_in_button, 128.0, "reel_in", UiTheme.SEA_GLASS)
	add_child(reel_in_button)
	speed_button = _button(tr("FISH_SPEED"), 24, func() -> void: scr._speed_on = not scr._speed_on)
	speed_button.toggle_mode = true
	_tile(speed_button, 232.0, "speed", UiTheme.LILAC)
	add_child(speed_button)

	# Ready controls on the left.
	rig_button = _button(tr("FISH_RIG"), 24, func() -> void:
		log_panel.visible = false
		wait_panel.visible = false
		rig_panel.visible = not rig_panel.visible)
	_tile(rig_button, 128.0, "rig", UiTheme.SKY)
	add_child(rig_button)
	log_button = _button(tr("FISH_LOG"), 24, func() -> void:
		rig_panel.visible = false
		wait_panel.visible = false
		log_panel.visible = not log_panel.visible
		scr._update_log())
	_tile(log_button, 232.0, "log", UiTheme.BUTTER)
	add_child(log_button)
	# Choose and put on a bait at any time while getting ready (R20).
	bait_button = _button(tr("FISH_BAIT"), 24, func() -> void:
		rig_panel.visible = false
		log_panel.visible = false
		wait_panel.visible = false
		scr.open_baiting())
	_tile(bait_button, 336.0, "hook", UiTheme.CORAL)
	add_child(bait_button)
	# Wait at the water for another time of day (PRD F3); right column, its
	# height set with the boat key's (FishingScreen._update_boat_button).
	wait_button = _button(tr("FISH_WAIT"), 24, scr.open_wait)
	wait_button.anchor_left = 1.0
	wait_button.anchor_right = 1.0
	wait_button.offset_left = -296.0
	wait_button.offset_right = -16.0
	Instrument.dress(wait_button, "clock", UiTheme.LILAC, false)
	wait_button.visible = false
	add_child(wait_button)
	wait_panel = WaitPanel.new()
	wait_panel.chosen.connect(scr.wait_for)
	add_child(wait_panel)
	# Rent the spot's boat, or go back to the shore (R23).
	boat_button = _button("", 22, func() -> void: scr.toggle_boat())
	# Top right, under the motion chip: the left side is the aim gauge's.
	boat_button.anchor_left = 1.0
	boat_button.anchor_right = 1.0
	boat_button.offset_left = -296.0
	boat_button.offset_right = -16.0
	boat_button.offset_top = 262.0   # below the hint line
	boat_button.offset_bottom = 262.0 + TOUCH_MIN
	Instrument.dress(boat_button, "boat", UiTheme.SEA_GLASS, false)
	boat_button.visible = false
	anchor_button = _button("", 22, func() -> void: scr.toggle_anchor())
	anchor_button.anchor_left = 1.0
	anchor_button.anchor_right = 1.0
	anchor_button.offset_left = -296.0
	anchor_button.offset_right = -16.0
	anchor_button.offset_top = 262.0 + TOUCH_MIN + 12.0
	anchor_button.offset_bottom = 262.0 + 2.0 * TOUCH_MIN + 12.0
	Instrument.dress(anchor_button, "anchor", UiTheme.SKY, false)
	anchor_button.visible = false
	add_child(boat_button)
	add_child(anchor_button)
	# A float's line given out to the current (FloatDrift): beside the key
	# that takes it in; the right side is the cast card's.
	drift_button = _button(tr("FISH_GIVE_LINE"), 22, func() -> void: scr.toggle_give_line())
	drift_button.toggle_mode = true
	_tile(drift_button, 128.0, "drift", UiTheme.SEA_GLASS)
	drift_button.offset_left += TILE_W + 8.0
	drift_button.offset_right += TILE_W + 8.0 + 8.0
	drift_button.add_theme_font_size_override("font_size", mini(UiTheme.fit_size(tr("FISH_GIVE_LINE"), TILE_W, 20), UiTheme.fit_size(tr("FISH_GIVE_LINE_ON"), TILE_W, 20)))
	drift_button.visible = false
	add_child(drift_button)


## Words in the middle column: a line too long for the room between the keys
## and the cast card takes two.
func say(label: Label, text: String) -> void:
	if label.text == text:
		return
	label.text = text
	var room := maxf(size.x, 1280.0) - 2.0 * (CastCard.OPEN.x + 32.0)
	var wide := label.get_theme_font("font").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x + label.get_theme_stylebox("normal").get_minimum_size().x
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide > room else TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = room if wide > room else 0.0


func _build_rig_panel() -> void:
	var box := _panel(Vector2(560, 0))
	rig_panel = box.get_parent()
	rig_panel.visible = false
	box.add_child(UiTheme.header(_plain_label(tr("FISH_RIG"), 30), func() -> void: rig_panel.visible = false))
	rig_cycle = _button("", 24, func() -> void: scr.next_open_rig())
	box.add_child(rig_cycle)
	position_cycle = _button("", 24, func() -> void:
		var positions: Array = scr.spot()["positions"]
		scr.set_rig(scr.rig, positions[(scr._position_index(scr.position_id) + 1) % positions.size()]["id"]))
	box.add_child(position_cycle)
	# Float rig: where the float stop sits, so the bait hangs at that depth (R12).
	float_row = HBoxContainer.new()
	float_row.add_theme_constant_override("separation", 8)
	float_row.add_child(_button(tr("RIG_SHALLOWER"), 22, func() -> void: scr.change_float_depth(-0.5)))
	float_label = _plain_label("", 20)
	float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	float_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	float_row.add_child(float_label)
	float_row.add_child(_button(tr("RIG_DEEPER"), 22, func() -> void: scr.change_float_depth(0.5)))
	box.add_child(float_row)
	bait_cycle = _button("", 22, func() -> void:
		rig_panel.visible = false
		scr.open_baiting())
	box.add_child(bait_cycle)
	leader_key = _button("", 22, func() -> void: scr.switch_leader())
	box.add_child(leader_key)
	rig_label = _plain_label("", 20)
	rig_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rig_label.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	box.add_child(rig_label)


func _build_result() -> void:
	var box := _panel(Vector2(600, 0))
	result_panel = box.get_parent()
	result_panel.visible = false
	result_label = _plain_label("", 40)
	box.add_child(result_label)
	result_detail = _plain_label("", 20)
	result_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A first fish tells a lot: past this height its words scroll, so the keys
	# below never leave the screen.
	result_scroll = ScrollContainer.new()
	result_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result_scroll.add_child(result_detail)
	box.add_child(result_scroll)
	release_button = _button("", 24, scr.release_small)
	release_button.visible = false
	box.add_child(release_button)
	photo_button = _button(tr("PHOTO_OPEN"), 24, scr.open_photo)
	photo_button.visible = false
	box.add_child(photo_button)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 12)
	card_button = _button(tr("CARD_SAVE"), 22, scr.save_card)
	card_button.visible = false
	pair.add_child(card_button)
	why_button = _button(tr("WHY_BUTTON"), 22, scr._show_why)
	pair.add_child(why_button)
	for b: Button in [card_button, why_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(pair)
	result_detail.resized.connect(_fit_result)
	release_button.visibility_changed.connect(_fit_result)
	photo_button.visibility_changed.connect(_fit_result)
	var again := _button(tr("FISH_CAST_AGAIN"), 28, func() -> void:
		scr._hud = {}
		scr._set_phase(FishingScreen.Phase.READY))
	again.custom_minimum_size = Vector2(0, 100)
	again.theme_type_variation = UiTheme.PRIMARY
	box.add_child(again)


func _fit_result() -> void:
	var room := RESULT_WORDS_H - (90.0 if release_button.visible else 0.0) - (80.0 if photo_button.visible else 0.0)
	result_scroll.custom_minimum_size.y = minf(result_detail.size.y, room)


func _build_challenge() -> void:
	var box := _panel(Vector2(620, 0))
	challenge_panel = box.get_parent()
	challenge_panel.visible = false
	challenge_label = _plain_label("", 40)
	box.add_child(challenge_label)
	challenge_detail = _plain_label("", 22)
	challenge_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(challenge_detail)
	challenge_share = _button(tr("CHALLENGE_SHARE"), 28, scr.share_challenge)
	challenge_share.custom_minimum_size = Vector2(0, 110)
	challenge_share.theme_type_variation = UiTheme.PRIMARY
	box.add_child(challenge_share)
	box.add_child(_button(tr("CHALLENGE_LEAVE"), 24, func() -> void: scr.leave()))


func _build_log() -> void:
	var box := _panel(Vector2(700, 0))
	log_panel = box.get_parent()
	log_panel.visible = false
	var head := UiTheme.header(_plain_label(tr("LOG_TITLE"), 30), func() -> void: log_panel.visible = false)
	var guide := Instrument.dress(_button(tr("GUIDE_KEY"), 20, func() -> void: scr.open_guide("")), "fish", UiTheme.SKY, false)
	head.add_child(guide)
	head.move_child(guide, 1)
	box.add_child(head)
	log_text = _plain_label("", 20)
	log_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(log_text)
	# A place has up to a dozen fish: the list scrolls inside the sheet.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(all)
	log_rows = VBoxContainer.new()
	log_rows.add_theme_constant_override("separation", 4)
	all.add_child(log_rows)
	log_note = _plain_label("", 20)
	log_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_note.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	log_note.mouse_filter = Control.MOUSE_FILTER_PASS
	all.add_child(log_note)


func _build_why() -> void:
	var box := _panel(Vector2(780, 0))
	why_panel = box.get_parent()
	why_panel.visible = false
	box.add_child(UiTheme.header(_plain_label(tr("WHY_TITLE"), 30), func() -> void:
		why_panel.visible = false
		result_panel.visible = true))
	why_head = _plain_label("", 20)
	why_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(why_head)
	why_board = WhyBoard.new()
	why_board.chosen.connect(func(_i: int) -> void: scr._write_why())
	box.add_child(why_board)
	why_text = _plain_label("", 20)
	why_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The words can be more than the screen holds: they scroll inside the sheet.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(why_text)
	box.add_child(scroll)


func _build_settings() -> void:
	settings_button = _button(tr("SET_BUTTON"), 20, func() -> void:
		rig_panel.visible = false
		log_panel.visible = false
		wait_panel.visible = false
		settings_panel.visible = not settings_panel.visible)
	_tile(settings_button, 16.0, "settings", UiTheme.MIST)
	settings_button.anchor_left = 1.0
	settings_button.anchor_right = 1.0
	settings_button.offset_left = -16.0 - TILE_W
	settings_button.offset_right = -16.0
	add_child(settings_button)
	var box := _panel(Vector2(640, 0))
	box.add_theme_constant_override("separation", 8)   # the tallest sheet: it fits a 720 px screen
	settings_panel = box.get_parent()
	settings_panel.visible = false
	box.add_child(UiTheme.header(_plain_label(tr("SET_TITLE"), 30), func() -> void: settings_panel.visible = false))
	box.add_child(_plain_label(tr("SET_VOLUME"), 20))
	vol_slider = _slider(0.0, 1.0, 0.05, func(v: float) -> void: scr._change_setting("volume", v))
	box.add_child(vol_slider)
	box.add_child(_plain_label(tr("SET_MOTION"), 20))
	sens_slider = _slider(0.5, 2.0, 0.1, func(v: float) -> void: scr._change_setting("motion_sens", v))
	box.add_child(sens_slider)
	# Live view of what the phone reports, so a wrong reading can be seen.
	mon_label = _plain_label("", 20)
	mon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mon_label.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	box.add_child(mon_label)
	box.add_child(motion_chip)
	mon_pull = ProgressBar.new()
	mon_pull.max_value = 1.0
	mon_pull.show_percentage = false
	mon_pull.custom_minimum_size = Vector2(0, 12)
	box.add_child(mon_pull)
	mon_jig = ProgressBar.new()
	mon_jig.max_value = 1.0
	mon_jig.show_percentage = false
	mon_jig.custom_minimum_size = Vector2(0, 12)
	box.add_child(mon_jig)
	box.add_child(_button(tr("SET_RECENTER"), 20, func() -> void: scr._gesture.calibrated = false))
	var help := _plain_label(tr("SET_MOTION_HELP"), 20)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	box.add_child(help)
	flip_check = CheckButton.new()
	flip_check.text = tr("SET_INVERT")
	flip_check.add_theme_font_size_override("font_size", 22)
	flip_check.custom_minimum_size = Vector2(0, TOUCH_MIN * 0.8)
	flip_check.toggled.connect(func(on: bool) -> void:
		scr._change_setting("motion_flip", on)
		scr._store())
	box.add_child(flip_check)


## The tackle, log and bait keys stand under Back without gaps, whichever of
## them the moment shows.
func stack_ready_keys() -> void:
	var y := 128.0
	for b: Button in [rig_button, log_button, bait_button]:
		if b.visible:
			b.position.y = y
			y += 104.0


func _slider(lo: float, hi: float, step: float, on_change: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(0, 56)
	slider.value_changed.connect(on_change)
	slider.drag_ended.connect(func(_changed: bool) -> void: scr._store())
	return slider


func _on_reel_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		reel_pressed = event.pressed
		reel_y = event.position.y
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if reel_pressed:
			reel_y = event.position.y


func _on_drag_input(event: InputEvent) -> void:
	var down: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	var moving: bool = (event is InputEventScreenDrag) or (event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if down or moving:
		drag_ratio = clampf(1.0 - event.position.y / maxf(drag_slider.size.y, 1.0), 0.0, 1.0)


## Puts the drawn instrument over a control and hides the control's own look;
## the control keeps its input.
func _skin(control: Control, instrument_kind: Instrument.Kind, caption: String) -> Instrument:
	var empty := StyleBoxEmpty.new()
	if control is Button:
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			control.add_theme_stylebox_override(state, empty)
		for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color", &"font_disabled_color"]:
			control.add_theme_color_override(c, Color(0, 0, 0, 0))
	else:
		control.add_theme_stylebox_override("panel", empty)
		control.self_modulate = Color(1, 1, 1, 1)
		for child: Node in control.get_children():
			if child is Label:
				(child as Label).visible = false   # the instrument draws its caption
	var inst := Instrument.new(instrument_kind, caption)
	control.add_child(inst)
	return inst


## Feeds the instruments from the screen's state each frame.
func refresh_instruments(delta: float, power: float, striking: bool) -> void:
	cast_dial.caption = main_button.text
	cast_dial.value = power
	cast_dial.alert = striking
	cast_dial.pressed = main_button.button_pressed
	var speed := FightController.reel_from_pad(reel_pressed, reel_y, reel_pad.size.y)
	reel_gauge.value = speed
	reel_gauge.pressed = reel_pressed
	reel_gauge.thumb_y = reel_y if reel_pressed else -1.0
	reel_gauge.spin = fmod(reel_gauge.spin + delta * speed * 12.0, TAU)
	drag_lever.value = drag_ratio
	pull_well.pressed = pull_pressed
	pull_well.steer = steer if pull_pressed else 0.0
	for inst: Instrument in [cast_dial, reel_gauge, drag_lever, pull_well]:
		if inst.is_visible_in_tree():
			inst.queue_redraw()


func _place_bottom(control: Control, right_side: bool, control_size: Vector2, dx: float) -> void:
	var edge := 1.0 if right_side else 0.0
	control.anchor_left = edge
	control.anchor_right = edge
	control.anchor_top = 1.0
	control.anchor_bottom = 1.0
	if right_side:
		control.offset_right = -dx
		control.offset_left = -dx - control_size.x
	else:
		control.offset_left = dx
		control.offset_right = dx + control_size.x
	control.offset_bottom = -16.0
	control.offset_top = -16.0 - control_size.y


## A square key in the left column, y px down: its sign over its word.
func _tile(button: Button, y: float, glyph: String, tint: Color) -> void:
	Instrument.dress(button, glyph, tint, true)
	button.add_theme_font_size_override("font_size", UiTheme.fit_size(button.text, TILE_W - 10.0, 20))
	button.offset_left = 16.0
	button.offset_right = 16.0 + TILE_W
	button.offset_top = y
	button.offset_bottom = y + TOUCH_MIN


func _pad(caption: String) -> Control:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var label := _label(24)
	label.text = caption
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 8.0
	label.offset_bottom = 38.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	panel.self_modulate = Color(1, 1, 1, 0.45)
	add_child(panel)
	return panel


## A centred panel; returns its VBox (the panel is the VBox's parent).
func _panel(min_size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = min_size
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	return box


func _button(text: String, font_size: int, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size = Vector2(0, TOUCH_MIN * 0.8)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


func _plain_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func show_name(title: String, line: String) -> void:
	name_card.show_name(title, line)


## Who is on the hook, across the picture for a moment: a dark band with the
## name large and the species under it. It opens from the middle, holds and
## fades, and lets every touch through.
class NameCard extends Control:
	const HOLD_S := 2.6
	const TALL := 132.0
	var _title := ""
	var _line := ""
	var _t := 99.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func show_name(title: String, line: String) -> void:
		_title = title
		_line = line
		_t = 0.0
		visible = true

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		visible = _t < HOLD_S
		queue_redraw()

	func _draw() -> void:
		var open := 1.0 - pow(1.0 - clampf(_t / 0.28, 0.0, 1.0), 3.0)
		var alpha := smoothstep(HOLD_S, HOLD_S - 0.45, _t)
		var mid := Vector2(size.x * 0.5, size.y * 0.47)   # under the words of the fight
		var tall := TALL * open
		var band := Color(UiTheme.INK, 0.86 * alpha)
		var clear := Color(UiTheme.INK, 0.0)
		# The band fades out towards both sides of the screen.
		for side: float in [-1.0, 1.0]:
			var near := mid.x + side * size.x * 0.22
			var far := mid.x + side * size.x * 0.46
			draw_polygon(PackedVector2Array([Vector2(near, mid.y - tall * 0.5), Vector2(far, mid.y - tall * 0.5), Vector2(far, mid.y + tall * 0.5), Vector2(near, mid.y + tall * 0.5)]), PackedColorArray([band, clear, clear, band]))
		draw_rect(Rect2(mid.x - size.x * 0.22, mid.y - tall * 0.5, size.x * 0.44, tall), band)
		if open < 0.6:
			return
		var font := get_theme_default_font()
		var ink := smoothstep(0.15, 0.45, _t) * alpha
		var big := UiTheme.fit_size(_title, size.x * 0.5, 54)
		draw_string(font, Vector2(mid.x - size.x * 0.4, mid.y + 10.0), _title, HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.8, big, Color(UiTheme.PEARL, ink))
		draw_string(font, Vector2(mid.x - size.x * 0.4, mid.y + 46.0), _line, HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.8, 24, Color(UiTheme.BUTTER, ink))
