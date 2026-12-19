class_name UnhookView
extends Control
## The landed fish in the hand, close up (owner, 2026-12-19: "a detailed
## unhooking screen"). It lies on the deck, the rocks or the sand and kicks;
## the Grip key closes the hand behind its head, then a tool takes the hook
## out of the lip or the mouth, or the line is cut on a swallowed hook. The
## rules are Unhook's (game/sim/unhook.gd): this view only sends the taps,
## draws the state and says what happened. Drawn in code.

signal finished

const DONE_HOLD_S := 1.2   ## the last word stays this long
const FLASH_S := 0.4
const SKIN := Color(0.93, 0.74, 0.6)
const STEEL := Color(0.82, 0.84, 0.86)

var unhook: Unhook
var light := 1.0
var _look: Array = []
var _length_cm := 20.0
var _thrash := 0.5
var _venomous := false
var _toothy := false
var _ground := Color(0.46, 0.45, 0.43)
var _t := 0.0
var _flash := 0.0
var _feedback_t := 0.0
var _done_t := 0.0
var _last := ""             ## the last thing that happened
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
	_title = _label(30, 34.0)
	_prompt = _label(30, 84.0)
	_feedback = _label(28, 132.0)
	_timer = _label(22, 0.0)
	_timer.anchor_top = 1.0
	_timer.anchor_bottom = 1.0
	_timer.offset_top = -40.0
	_timer.offset_bottom = -8.0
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


## species: the landed fish's record; edge: the position's stage.
func open(rules: Unhook, species: Dictionary, length_cm: float, edge: String, title: String) -> void:
	unhook = rules
	_look = LandingView.LOOKS.get(String(species["id"]), LandingView.LOOKS["istavrit"])
	_length_cm = length_cm
	_thrash = CatchModel.n(float(species["surface_thrash"]))
	_venomous = bool(species["venomous"])
	_toothy = float(species["teeth"]) >= 10.0
	match edge:
		"beach":
			_ground = Color(0.76, 0.68, 0.52)
		"rocks":
			_ground = Color(0.42, 0.4, 0.38)
		"boat":
			_ground = Color(0.52, 0.4, 0.28)
		_:
			_ground = Color(0.46, 0.45, 0.43)
	_title.text = title
	_t = 0.0
	_flash = 0.0
	_feedback_t = 0.0
	_done_t = 0.0
	_last = ""
	_feedback.text = ""
	visible = true
	_refresh()


func is_open() -> bool:
	return visible and unhook != null


func press_grip() -> String:
	if not is_open():
		return ""
	return _react(unhook.grip())


func press_tool(tool: String) -> String:
	if not is_open():
		return ""
	return _react(unhook.use(tool))


## Moved on by the fishing screen's frame, so the tests see the same timing.
func advance(delta: float) -> void:
	if not is_open():
		return
	_t += delta
	_flash = maxf(_flash - delta / FLASH_S, 0.0)
	_feedback_t -= delta
	if unhook.is_done():
		_done_t += delta
		if _done_t >= DONE_HOLD_S:
			visible = false
			finished.emit()
			return
	else:
		unhook.step(delta)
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
	_feedback.add_theme_color_override("font_color", Color(0.65, 0.95, 0.6) if good else Color(1.0, 0.5, 0.42))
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


func _label(font_size: int, y: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.offset_top = y
	l.offset_bottom = y + float(font_size) + 12.0
	add_child(l)
	return l


func _button(key: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = tr(key)
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 28)
	return b


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if unhook == null:
		return
	var s := size
	var dusk := clampf(light, 0.25, 1.0)
	var ground := _ground.darkened(0.55 * (1.0 - dusk))
	draw_rect(Rect2(Vector2.ZERO, s), ground)
	# Grain and wet marks on the ground, still: seeded by position only.
	for i in 40:
		var p := Vector2(fposmod(float(i) * 137.1, s.x), fposmod(float(i) * 91.7, s.y))
		draw_circle(p, 6.0 + fposmod(float(i) * 7.3, 18.0), ground.darkened(0.08 + 0.04 * sin(float(i))))
	var centre := Vector2(s.x * 0.5, s.y * 0.56)
	draw_set_transform(centre + Vector2(0, 26.0), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, s.x * 0.3, Color(0, 0, 0, 0.22))   # the wet patch under the fish
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var gripped := unhook.stage != Unhook.STAGE_GRIP
	var len_px := clampf(_length_cm / 40.0 * s.x * 0.5, s.x * 0.34, s.x * 0.66)
	var depth := len_px * 0.2
	var kick := unhook.kicking and not unhook.is_done()
	var bend := ((0.3 + 0.4 * _thrash) * (0.5 if gripped else 1.0) if kick else 0.03) * sin(_t * (13.0 if kick else 2.0))
	var hop := -absf(sin(_t * 13.0)) * s.y * 0.03 if kick and not gripped else 0.0
	var head := centre + Vector2(len_px * 0.5, hop)
	var spine := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0
		var off := bend * (u * u - (0.6 * sin(PI * u) * (1.0 - u) if kick else 0.0)) * len_px * 0.35
		spine.append(head + Vector2(-u * len_px, off))
	LandingView.draw_spine_fish(self, spine, depth, len_px, _look, lerpf(0.55, 1.0, dusk), _t)
	_draw_hook(spine, depth, s)
	if gripped:
		_draw_hand(spine, depth, dusk)
	if kick:
		var tail := spine[spine.size() - 1]
		for k in 8:
			var p := fposmod(_t * 2.4 + float(k) * 0.125, 1.0)
			var a := float(k) * 2.1
			draw_circle(tail + Vector2(cos(a) * 120.0 * p, -90.0 * p + 200.0 * p * p), 3.0 * (1.0 - p) + 1.0, Color(0.88, 0.96, 1.0, 0.7 * (1.0 - p)))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.9, 0.15, 0.1, 0.25 * _flash))


## The line from the rod (off the top right) to the mouth, and the hook where
## it sits: the bend showing at the lip, the eye just inside the mouth, or
## nothing of it when swallowed. Out, it rides away up the line; cut, the
## line falls slack.
func _draw_hook(spine: PackedVector2Array, depth: float, s: Vector2) -> void:
	var mouth := spine[0] + (spine[0] - spine[1]).normalized() * depth * 0.1
	var rod := Vector2(s.x * 0.92, -10.0)
	var out := _last == "out"
	var cut := _last == "cut"
	var away := clampf(_done_t / 0.5, 0.0, 1.0) if out else 0.0
	var hook_at := mouth.lerp(rod, away * 0.4)
	var line_c := Color(0.95, 0.97, 1.0, 0.8)
	if cut:
		var end := rod.lerp(mouth, 0.55) + Vector2(0, clampf(_done_t, 0.0, 0.6) * 160.0)
		draw_line(rod, end, line_c, 2.0, true)
		draw_line(mouth, mouth + Vector2(depth * 0.4, depth * 0.2), line_c, 2.0, true)   # the end left in the mouth
		return
	draw_line(rod, hook_at, line_c, 2.0, true)
	match unhook.site:
		"lip":
			draw_arc(hook_at + Vector2(0, depth * 0.18), depth * 0.2, -PI * 0.5, PI * 1.1, 14, STEEL, maxf(depth * 0.06, 2.0), true)
			draw_circle(hook_at + Vector2(-depth * 0.2, depth * 0.2), maxf(depth * 0.05, 2.0), STEEL)   # the point through the lip
		"mouth":
			if out:
				draw_arc(hook_at + Vector2(0, depth * 0.18), depth * 0.2, -PI * 0.5, PI * 1.1, 14, STEEL, maxf(depth * 0.06, 2.0), true)
			else:
				draw_circle(mouth, depth * 0.16, Color(0.25, 0.08, 0.08, 0.9))   # the open mouth
				draw_arc(mouth + Vector2(-depth * 0.05, 0), depth * 0.08, 0.0, TAU, 10, STEEL, maxf(depth * 0.05, 2.0), true)
		_:
			draw_circle(mouth, depth * 0.14, Color(0.25, 0.08, 0.08, 0.9))


## The left hand closed on the fish behind its head: the palm under the
## belly, four fingers over the back, the thumb along the gill cover.
func _draw_hand(spine: PackedVector2Array, depth: float, dusk: float) -> void:
	var skin := SKIN.darkened(0.45 * (1.0 - dusk))
	var at := spine[5]   # behind the gill cover, so the head and the hook stay in sight
	var dir := (spine[6] - spine[4]).normalized()
	var up := Vector2(dir.y, -dir.x)
	if up.y > 0.0:
		up = -up
	draw_set_transform(at - up * depth * 0.9, dir.angle(), Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, depth * 1.4, skin.darkened(0.12))   # the palm, under the fish
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for f in 4:
		var base := at + dir * (float(f) - 1.5) * depth * 0.42 - up * depth * 0.6
		var tip := base + up * depth * 1.7
		draw_line(base, tip, skin.darkened(0.3), depth * 0.42, true)
		draw_line(base, tip, skin, depth * 0.34, true)
		draw_circle(tip, depth * 0.17, skin)
		draw_circle(tip + up * depth * 0.02 - dir * depth * 0.02, depth * 0.09, skin.lightened(0.25))   # the nail
	var thumb := at - dir * depth * 1.1
	draw_line(thumb - up * depth * 0.5, thumb + up * depth * 0.35, skin.darkened(0.3), depth * 0.48, true)
	draw_line(thumb - up * depth * 0.5, thumb + up * depth * 0.35, skin, depth * 0.4, true)
