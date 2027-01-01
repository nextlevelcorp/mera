class_name UnhookView
extends Control
## The landed fish in the hand, close up (owner, 2026-12-19: "a detailed
## unhooking screen"). It lies on a wet cloth on the deck, the rocks or the
## sand and kicks; the Grip key closes the hand behind its head, then a tool
## takes the hook out of the lip or the mouth, or the line is cut on a
## swallowed hook. The rules are Unhook's (game/sim/unhook.gd): this view only
## sends the taps and says what happened. The picture is the scene itself,
## posed by CloseShot from the state here (2026-12-23).

signal finished
signal flapped               ## the kicking fish beats on the ground once

const DONE_HOLD_S := 1.2   ## the last word stays this long
const FLASH_S := 0.4
const TOOL_S := 0.7        ## a hand with a tool stays at the hook this long

var unhook: Unhook
var shot: CloseShot         ## the camera, the fish and the hands; null in tests
var flap := FishFlap.new(0.3, 0.5)   ## how it fights on the cloth
var _venomous := false
var _toothy := false
var _t := 0.0
var _flash := 0.0
var _feedback_t := 0.0
var _done_t := 0.0
var _last := ""             ## the last thing that happened
var _tool := ""             ## the tool in the right hand
var _tool_t := 0.0
var _slip_t := INF          ## seconds since a grab that slipped
var _title: Label
var _prompt: Label
var _timer: Label
var _feedback: Label
var _grip_button: Button
var _tools: HBoxContainer
var _tool_buttons := {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the fight's keys underneath stay untouched
	visible = false
	var column := UiTheme.chip_column(20.0)
	add_child(column)
	_title = _label(24)
	_prompt = _label(28)
	_feedback = _label(26)
	for l: Label in [_title, _prompt, _feedback]:
		column.add_child(l)
	_timer = _label(20)
	_timer.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_timer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_timer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_timer.offset_top = -10.0
	_timer.offset_bottom = -10.0
	add_child(_timer)
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.anchor_left = 0.5
	bottom.anchor_right = 0.5
	bottom.offset_left = -390.0
	bottom.offset_right = 390.0
	bottom.offset_top = -150.0
	bottom.offset_bottom = -50.0
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 24)
	add_child(bottom)
	_grip_button = _button("UNHOOK_GRIP_BTN", Vector2(320, 96))
	_grip_button.theme_type_variation = UiTheme.PRIMARY
	_grip_button.pressed.connect(press_grip)
	bottom.add_child(_grip_button)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 24)
	bottom.add_child(_tools)
	for tool: String in Unhook.TOOLS:
		var b := _button("UNHOOK_TOOL_%s" % tool.to_upper(), Vector2(230, 96))
		b.pressed.connect(press_tool.bind(tool))
		_tools.add_child(b)
		_tool_buttons[tool] = b


## species: the landed fish's record.
func open(rules: Unhook, species: Dictionary, length_cm: float, title: String) -> void:
	unhook = rules
	flap = FishFlap.new(length_cm / 100.0, CatchModel.n(float(species["surface_thrash"])), int(length_cm * 10.0))
	_venomous = bool(species["venomous"])
	_toothy = float(species["teeth"]) >= 10.0
	if shot != null:
		shot.set_fish(String(species["id"]), length_cm)
	_title.text = title
	_t = 0.0
	_flash = 0.0
	_feedback_t = 0.0
	_done_t = 0.0
	_last = ""
	_tool = ""
	_tool_t = 0.0
	_slip_t = INF
	_feedback.text = ""
	visible = true
	_refresh()


func is_open() -> bool:
	return visible and unhook != null


func press_grip() -> String:
	if not is_open():
		return ""
	var what := unhook.grip()
	if what in ["slipped", "stung"]:
		_slip_t = 0.0
	return _react(what)


func press_tool(tool: String) -> String:
	if not is_open():
		return ""
	var what := unhook.use(tool)
	if what != "":
		_tool = tool
		_tool_t = TOOL_S
	return _react(what)


## The tool now at the hook, "" when the right hand is away.
func tool() -> String:
	return _tool if _tool_t > 0.0 or unhook.is_done() else ""


## How far the hook has come out: 0 in the fish, 1 gone with the hand.
func hook_gone() -> float:
	return smoothstep(0.2, 1.0, _done_t) if _last == "out" else 0.0


## A grab that found a kicking fish: 1 as the hand goes out, 0 back again.
func reach() -> float:
	return maxf(1.0 - _slip_t * 2.2, 0.0)


func clock() -> float:
	return _t


## Moved on by the fishing screen's frame, so the tests see the same timing.
func advance(delta: float) -> void:
	if not is_open():
		return
	_t += delta
	_flash = maxf(_flash - delta / FLASH_S, 0.0)
	_feedback_t -= delta
	_tool_t -= delta
	_slip_t += delta
	flap.step(delta, unhook.kicking and not unhook.is_done(), true, 0.0 if unhook.stage == Unhook.STAGE_GRIP else 1.0)
	if unhook.is_done():
		_done_t += delta
		if _done_t >= DONE_HOLD_S:
			visible = false
			finished.emit()
			return
	else:
		unhook.step(delta)
		if not flap.take_hits().is_empty():
			flapped.emit()
	if _feedback_t <= 0.0 and not unhook.is_done():
		_feedback.text = ""
	_refresh()
	queue_redraw()


func _react(what: String) -> String:
	if what == "":
		return what
	_last = what
	# Cutting is right only for a swallowed hook; within reach it is a mistake.
	var needless := what == "cut" and unhook.site != "deep"
	_feedback.text = tr("UNHOOK_EV_CUT_NEEDLESS") if needless else tr("UNHOOK_EV_%s" % what.to_upper())
	_feedback_t = 2.2
	var good := what in ["gripped", "out"] or (what == "cut" and not needless)
	_feedback.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.SEA_GLASS if good else UiTheme.CORAL))
	if not good:
		_flash = 1.0
		Input.vibrate_handheld(60 if what in ["stung", "bitten"] else 30)
	else:
		Input.vibrate_handheld(20)
	_refresh()
	return what


func _refresh() -> void:
	var stage := unhook.stage
	_grip_button.visible = stage == Unhook.STAGE_GRIP
	_tools.visible = stage == Unhook.STAGE_HOOK
	match stage:
		Unhook.STAGE_GRIP:
			_prompt.text = tr("UNHOOK_PROMPT_GRIP_VENOM") if _venomous else tr("UNHOOK_PROMPT_GRIP")
		Unhook.STAGE_HOOK:
			_prompt.text = tr("UNHOOK_SITE_%s" % unhook.site.to_upper()) + (" · " + tr("UNHOOK_TEETH") if _toothy else "")
		_:
			var r := unhook.result()
			if bool(r["cut"]):
				_prompt.text = tr("UNHOOK_DONE_CUT") % float(r["time_s"])
			elif bool(r["clean"]):
				_prompt.text = tr("UNHOOK_DONE_CLEAN") % float(r["time_s"])
			else:
				_prompt.text = tr("UNHOOK_DONE") % [float(r["time_s"]), int(r["mistakes"])]
	_timer.text = tr("UNHOOK_TIME") % unhook.time_s


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	return UiTheme.chip(l)


func _button(key: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = tr(key)
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 28)
	return b


# ------------------------------------------------------------------ drawing

## What lies over the picture: the line, the water a kick throws, and a red
## flash for a mistake. The fish, the hands and the hook are CloseShot's.
func _draw() -> void:
	if unhook == null:
		return
	if shot != null and shot.water != null and shot.share > 0.5:
		var cam := shot.water.camera
		_draw_line(cam)
		if unhook.kicking and not unhook.is_done():
			_draw_drops(cam)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.15, 0.1, 0.22 * _flash))


## The line from the hook to the rod, out of the picture; cut, both ends
## fall slack.
func _draw_line(cam: Camera3D) -> void:
	if _last != "cut" or _done_t < 0.25:
		LandingView.draw_shot_line(self, cam, shot.hook_eye, shot.pull, 1.0, 0.0)
		return
	var fall := clampf(_done_t - 0.25, 0.0, 0.5)
	for end: float in [0.0, 0.10]:
		var pts := PackedVector2Array()
		for i in 8:
			var u := float(i) / 7.0
			var reach := 0.05 * u if end == 0.0 else end + 0.7 * u
			pts.append(cam.unproject_position(shot.hook_eye + shot.pull * reach + Vector3.DOWN * fall * 0.12 * (u if end == 0.0 else 1.0 - u)))
		draw_polyline(pts, Color(0.95, 0.97, 1.0, 0.85), 2.0, true)


func _draw_drops(cam: Camera3D) -> void:
	for k in 10:
		var u := fposmod(_t * 2.2 + float(k) * 0.381966, 1.0)
		var turn := float(k) * 2.4
		var at := shot.tail + Vector3(cos(turn) * 0.16 * u, 0.34 * u * (1.0 - u), sin(turn) * 0.16 * u)
		draw_circle(cam.unproject_position(at), 3.5 * (1.0 - u) + 1.0, Color(0.9, 0.97, 1.0, 0.75 * (1.0 - u)))
