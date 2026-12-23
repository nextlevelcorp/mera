class_name BaitScreen
extends Control
## The baiting screen (roadmap R20, owner 2026-11-20: "a separate screen:
## first choose the bait, then put it on by hand, with realistic mechanics
## and graphics"). Stage one is the tackle box, one tray for each rig; picking
## a lure or bait emits chosen(option) so the fishing screen switches the rig.
## Stage two is a close-up of the hook and the bait (TackleArt's pictures):
## the hook's point follows the thumb and each stroke of Baiting is made for
## real (peel and thread a shrimp, open a mussel and tie it on, hold a worm or
## a live fish, thread a soft plastic straight, clip a snap to a lure's eye,
## unwind a sabiki and clip the weight). It emits done(quality). Baiting holds every rule; this
## draws and passes the thumb's positions in the work area's 0..1 units.

signal chosen(option: Dictionary)
signal done(quality: float)
signal cancelled
signal leader_pressed

const HOOK_OFFSET := Vector2(0, -0.05)   ## the point sits above the thumb so the thumb does not hide it
const CARD := Vector2(272, 424)            ## a compartment; a tray holds up to four
const GOOD_FOR_SHOWN := 3                 ## species named on a compartment; the rest are counted
const WOOD := preload("res://assets/3d/weathered_brown_planks/diff.webp")
const EYE_CM := {"spin_minnow": 0.62, "egi_jig": 0.12, "egi_glow": 0.12}   ## where a lure's eye sits in its picture; 0.18 for the others

var stage := ""          ## "choose" or "rig"
var kind := ""
var item := ""           ## the lure or bait in hand (lures.json or baits.json id)
var tray := ""           ## the rig whose tray is open
var here: Array = []     ## the species of this place, named first on a compartment
var stroke := 0
var scores: Array[float] = []
var options: Array[Dictionary] = []
var _current := ["", ""]         ## the rig and the item in hand
var _samples: Array = []
var _held := 0.0
var _touching := false
var _touch_index := -1           ## the one finger that bait; a second touch (a palm) is ignored
var _paused := false             ## a trace the thumb lifted from, to carry on
var _finger := Vector2(-1, -1)   ## thumb position in work units, -1 when none
var _t := 0.0
var _flash := ""                 ## the last stroke's rating, shown briefly
var _flash_s := 0.0
var _title: Label
var _hint: Label
var _tabs: HBoxContainer
var _cards: HBoxContainer
var _back: Button
var _leader: Button              ## which leader the hook hangs on; hidden when the rig takes only its own
var _wire := false               ## a steel one


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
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
	_leader.offset_right = 110.0
	_leader.offset_top = -148.0
	_leader.offset_bottom = -24.0
	_leader.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leader.focus_mode = Control.FOCUS_NONE
	_leader.add_theme_font_size_override("font_size", 17)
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
	return b


## Opens on the hook for one kind of bait; item_id says which one is drawn.
func open_rig(bait_kind: String, title_text: String, item_id: String) -> void:
	kind = bait_kind
	item = item_id
	stage = "rig"
	stroke = 0
	scores.clear()
	_samples.clear()
	_held = 0.0
	_flash_s = 0.0
	visible = true
	_cards.visible = false
	_tabs.visible = false
	_title.text = title_text
	_show_step()
	queue_redraw()


func _show_step() -> void:
	var s: Dictionary = Baiting.strokes(kind)[stroke]
	_hint.text = "%d/%d · %s" % [stroke + 1, Baiting.strokes(kind).size(), tr(s["key"])]


## The leader's key beside the board ("" hides it), and whether it is a steel one.
func show_leader(text: String, wire: bool) -> void:
	_leader.text = text
	_leader.visible = text != "" and stage == "rig"
	_wire = wire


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
	art.offset_top = 18.0
	art.offset_bottom = 138.0
	art.offset_left = 16.0
	art.offset_right = -16.0
	b.add_child(art)
	var words := RichTextLabel.new()
	words.bbcode_enabled = true
	words.scroll_active = false
	words.add_theme_font_size_override("normal_font_size", 19)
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


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_flash_s = maxf(_flash_s - delta, 0.0)
	if stage == "rig" and _touching:
		var s: Dictionary = Baiting.strokes(kind)[stroke]
		if s["type"] == "hold":
			_held += delta
			_samples.append(_finger)
			if Baiting.hold_score(s, _held, _samples)["finished"]:
				_end_stroke()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if stage != "rig":
		return
	# On a phone each touch also arrives as an emulated mouse event: take the
	# touch only, and only the finger that started (2026-11-21, stability).
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_index == -1:
			_touch_index = t.index
			press(to_work(t.position))
		elif not t.pressed and t.index == _touch_index:
			_touch_index = -1
			release()
		accept_event()
	elif event is InputEventMouseButton:
		if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			press(to_work(event.position))
		else:
			release()
		accept_event()
	elif (event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _touch_index) or (event is InputEventMouseMotion and _touching):
		move(to_work(event.position))
		accept_event()


## The thumb comes down at p (work units). A trace starts only near its start.
func press(p: Vector2) -> void:
	if not _rigging():
		return
	var s: Dictionary = Baiting.strokes(kind)[stroke]
	var point := p + (HOOK_OFFSET if s["type"] == "trace" else Vector2.ZERO)
	_finger = point
	if s["type"] == "trace":
		if _paused:
			if not Baiting.resumes_trace(s, _samples, point):
				_flash = tr("BAIT_RESUME")
				_flash_s = 1.2
				return
		elif not Baiting.starts_trace(s, point):
			_flash = tr("BAIT_START_HERE")
			_flash_s = 1.2
			return
	_touching = true
	if not _paused:
		_samples = [point]
	_paused = false
	_held = 0.0


func move(p: Vector2) -> void:
	if not _rigging():
		return
	var s: Dictionary = Baiting.strokes(kind)[stroke]
	var target := p + (HOOK_OFFSET if s["type"] == "trace" else Vector2.ZERO)
	_finger = Baiting.steady(_finger, target) if _touching else target
	if _touching and s["type"] == "trace":
		_samples.append(_finger)
		if Baiting.trace_score(s, _samples)["finished"]:
			_end_stroke()


func release() -> void:
	if not _rigging():
		return
	if not _touching:
		return
	_touching = false
	var s: Dictionary = Baiting.strokes(kind)[stroke]
	# Lifting the thumb pauses a trace: put it back where the point stopped
	# and carry on. A live fish slips and must be held again from the start.
	if s["type"] == "trace" and float(Baiting.trace_score(s, _samples)["progress"]) > 0.02:
		_paused = true
		_flash = tr("BAIT_RESUME")
		_flash_s = 1.2
	elif s["type"] == "hold":
		_held = 0.0
		_samples = []


## True while there is a stroke left to make.
func _rigging() -> bool:
	return visible and stage == "rig" and stroke < Baiting.strokes(kind).size()


func _end_stroke() -> void:
	var s: Dictionary = Baiting.strokes(kind)[stroke]
	var score: float = (Baiting.trace_score(s, _samples) if s["type"] == "trace" else Baiting.hold_score(s, _held, _samples))["score"]
	scores.append(score)
	_flash = tr(Baiting.rating_key(score))
	_flash_s = 1.0
	_touching = false
	_paused = false
	_samples = []
	_held = 0.0
	stroke += 1
	if stroke >= Baiting.strokes(kind).size():
		visible = false
		done.emit(Baiting.quality(scores))
	else:
		_show_step()


# ------------------------------------------------------------------ geometry

## The close-up's rectangle on screen: 1 unit wide, Baiting.ASPECT high.
func work_rect() -> Rect2:
	var w := minf(size.x - 80.0, (size.y - 150.0) / Baiting.ASPECT)
	w = maxf(w, 200.0)
	return Rect2(Vector2((size.x - w) * 0.5, 112.0), Vector2(w, w * Baiting.ASPECT))


func to_work(screen: Vector2) -> Vector2:
	var r := work_rect()
	return (screen - r.position) / r.size.x


func to_px(v: Vector2) -> Vector2:
	var r := work_rect()
	return r.position + v * r.size.x


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MIST)
	var r := work_rect()
	if stage == "choose":
		_draw_tackle_box()
		return
	draw_style_box(_board_edge(), r.grow(18.0))
	draw_texture_rect_region(WOOD, r.grow(12.0), Rect2(0, 6, 512, 290), Color(1.45, 1.38, 1.26))
	var s := r.size.x
	match kind:
		"shrimp":
			_draw_shrimp(s)
		"live":
			_draw_fish(s)
		"soft_plastic":
			_draw_soft(s)
		"ragworm":
			_draw_worm(s)
		"mussel":
			_draw_mussel(s)
		"minnow":
			_draw_lure(s)
		"sabiki":
			_draw_sabiki(s)
	_draw_guide(s)
	match kind:
		"minnow", "sabiki":
			pass   # their snap is drawn with them
		"mussel":
			if stroke == 0:
				_draw_knife(s)
			elif stroke == 1:
				_draw_hook(s)
		_:
			_draw_hook(s)
	if _flash_s > 0.0:
		var font := get_theme_default_font()
		var w := font.get_string_size(_flash, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var at := Vector2(size.x * 0.5 - w * 0.5, r.end.y - 18.0)
		draw_style_box(UiTheme.chip_box(UiTheme.PEARL), Rect2(at + Vector2(-18.0, -34.0), Vector2(w + 36.0, 46.0)))
		draw_string(font, at, _flash, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiTheme.INK)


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


## The current stroke's path as a faint dotted guide, with its start ringed.
func _draw_guide(s: float) -> void:
	if stroke >= Baiting.strokes(kind).size():
		return
	var st: Dictionary = Baiting.strokes(kind)[stroke]
	if st["type"] == "hold":
		var c := to_px(st["at"])
		var grow := clampf(_held / float(st["hold_s"]), 0.0, 1.0)
		draw_arc(c, float(st["tol"]) * s, 0.0, TAU, 40, Color(UiTheme.PEARL, 0.7), 2.0, true)
		if grow > 0.0:
			draw_arc(c, float(st["tol"]) * s, -PI * 0.5, -PI * 0.5 + TAU * grow, 40, UiTheme.APRICOT, 5.0, true)
		return
	var path: Array = st["path"]
	for i in range(1, path.size()):
		var a := to_px(path[i - 1])
		var b := to_px(path[i])
		var n := int(a.distance_to(b) / 12.0) + 1
		for k in n:
			draw_circle(a.lerp(b, (float(k) + 0.5) / n), 2.5, Color(UiTheme.PEARL, 0.7))
	if not _touching:
		var pulse := 1.0 + 0.15 * sin(_t * 5.0)
		var ring: Vector2 = Baiting.resume_point(st, _samples) if _paused else path[0]
		draw_arc(to_px(ring), float(st["tol"]) * s * 1.4 * pulse, 0.0, TAU, 32, UiTheme.APRICOT, 3.5, true)


## A forged J hook with its point at the thumb (or resting by the bait), the
## leader running up out of the frame. In local units the point leads along
## +x: a short arm back from the point, the round bend, and the long shank
## running forward past the point to the eye. Steel: dark rim, grey body,
## a bright edge where the sky catches it.
func _draw_hook(s: float) -> void:
	var st: Dictionary = Baiting.strokes(kind)[mini(stroke, Baiting.strokes(kind).size() - 1)]
	if st["type"] == "hold":
		return
	var path: Array = st["path"]
	var rest: Vector2 = Baiting.resume_point(st, _samples) if _paused else (path[0] as Vector2) + Vector2(-0.03, -0.04)
	var tip: Vector2 = _finger if _touching else rest
	# The point leads along the path where it is, as a hook is pushed through a bait.
	var dir := Baiting.tangent_at(path, float(Baiting.nearest_on(path, tip)["along"]))
	_draw_hook_at(to_px(tip), dir.angle(), s)


func _draw_hook_at(point: Vector2, angle: float, s: float) -> void:
	var pts := hook_points(point, angle, s * 0.0026)
	var eye: Vector2 = pts[pts.size() - 1]
	_draw_leader(Vector2(eye.x + 0.02 * s, 100.0), eye, s)
	var w := maxf(s * 0.006, 3.0)
	draw_polyline(pts, Color(0.08, 0.09, 0.1), w + 2.5, true)
	draw_polyline(pts, Color(0.55, 0.59, 0.64), w, true)
	draw_polyline(pts, Color(0.9, 0.94, 1.0, 0.75), maxf(w * 0.3, 1.0), true)
	draw_arc(eye, w * 1.6, 0.0, TAU, 18, Color(0.08, 0.09, 0.1), 2.5, true)
	draw_arc(eye, w * 1.6, 0.0, TAU, 18, Color(0.62, 0.66, 0.72), 1.5, true)


## The leader down to the hook: clear line, or steel with its crimp.
func _draw_leader(from: Vector2, to: Vector2, s: float) -> void:
	if not _wire:
		draw_line(from, to, Color(0.85, 0.9, 0.95, 0.6), 1.5, true)
		return
	draw_line(from, to, Color(0.10, 0.11, 0.13), 0.0062 * s, true)
	draw_line(from, to, Color(0.62, 0.66, 0.71), 0.0040 * s, true)
	draw_dashed_line(from, to, Color(0.92, 0.95, 1.0, 0.8), 0.0016 * s, 0.006 * s, true, true)
	var up := (from - to).normalized() * s
	draw_line(to + up * 0.016, to + up * 0.040, Color(0.12, 0.10, 0.08), 0.0135 * s, true)
	draw_line(to + up * 0.0175, to + up * 0.0385, Color("a8936a"), 0.0105 * s, true)


## The hook's centreline in screen pixels, from the point to the eye.
static func hook_points(point: Vector2, angle: float, k: float) -> PackedVector2Array:
	var local := PackedVector2Array()
	local.append(Vector2(0, 0))
	local.append(Vector2(-5, 1.5))          # the barb's spine
	local.append(Vector2(-3, -4))           # the barb
	local.append(Vector2(-6, 1.5))
	for i in range(0, 11):                  # the short arm, then the round bend
		local.append(Vector2(-6 - 2.2 * i, 2.0 + 0.1 * i))
	var bend_c := Vector2(-30, 11)
	for i in range(0, 13):
		var a := -PI * 0.5 - PI * float(i) / 12.0
		local.append(bend_c + Vector2(cos(a), -sin(a)) * 9.0 * Vector2(1, -1))
	for i in range(1, 7):                   # the shank, forward past the point
		local.append(Vector2(-30 + 7.5 * i, 20))
	var out := PackedVector2Array()
	for v: Vector2 in local:
		out.append(point + (v * k).rotated(angle))
	return out


## A picture lying on the board with its shadow: the line's end at `at` (work
## units), k work units per centimetre.
func _lay(id: String, at: Vector2, k: float, angle := 0.0, flip := false) -> void:
	var s := work_rect().size.x
	TackleArt.draw(self, to_px(at) + Vector2(0.004, 0.012) * s, id, k * s, angle, flip, Color(0, 0, 0, 0.28))
	TackleArt.draw(self, to_px(at), id, k * s, angle, flip)


## A soft bait lying along a stroke's path, from before_cm of its picture
## ahead of the path's start to after_cm past its end, k work units per
## centimetre; sway bends it (a share of a wave along it, in work units).
func _lay_along(id: String, path: Array, before_cm: float, after_cm: float, k: float, sway := 0.0, flip := false) -> void:
	var line: Array = path.duplicate()
	line.push_front((path[0] as Vector2) - Baiting.tangent_at(path, 0.0) * before_cm * k)
	line.append((path[-1] as Vector2) + Baiting.tangent_at(path, 1.0) * after_cm * k)
	var pts := PackedVector2Array()
	for i in 41:
		pts.append(Baiting.point_at(line, float(i) / 40.0))
	for pass_i in 4:   # no corner where the path turns
		for i in range(1, 40):
			pts[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
	var s := work_rect().size.x
	var shade := PackedVector2Array()
	for i in 41:
		pts[i] = to_px(pts[i] + Vector2(0.0, sway * (float(i) / 40.0) * sin(i * 0.42 - _t * 7.0)))
		shade.append(pts[i] + Vector2(0.004, 0.012) * s)
	TackleArt.draw_along(self, shade, id, k * s, flip, Color(0, 0, 0, 0.28))
	TackleArt.draw_along(self, pts, id, k * s, flip)


## The hook's wire showing through a bait it was pushed into.
func _through(path: Array, s: float) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in path:
		pts.append(to_px(p))
	draw_polyline(pts, Color(0.35, 0.39, 0.44, 0.45), 0.006 * s, true)


func _draw_shrimp(s: float) -> void:
	var path: Array = Baiting.strokes("shrimp")[1]["path"]
	_lay_along("shrimp_peeled" if _stroke_done(0) else "shrimp_whole", path, 0.85, 2.4, 0.112, 0.0, true)
	if _stroke_done(1):
		_through(path, s)


func _draw_fish(s: float) -> void:
	var calm := clampf(_held / 1.2, 0.0, 1.0) if stroke == 0 else 1.0
	var wr := sin(_t * 11.0) * 0.012 * (1.0 - calm)
	var c := Vector2(0.45, 0.33 + wr)
	# A small horse mackerel, its head to the left.
	var spine := PackedVector2Array()
	for i in 9:
		var u := float(i) / 8.0
		spine.append(to_px(c + Vector2(-0.25 + 0.55 * u, sin(u * 5.0 - _t * 9.0) * 0.03 * u * u * (1.0 - calm))))
	FishPicture.draw_bent(self, FishPicture.held_by(self, TackleArt.LIVE), spine, 0.55 * s, true)
	if stroke == 0:
		_thumb(s)
	if _stroke_done(1):
		draw_line(to_px(Vector2(0.56, 0.25)), to_px(Vector2(0.56, 0.29)), Color(0.6, 0.65, 0.7), 3.0, true)


## The thumb that holds a live bait down.
func _thumb(s: float) -> void:
	if _touching:
		var at := to_px(Baiting.strokes(kind)[0]["at"])
		draw_circle(at, 0.045 * s, Color(0.86, 0.66, 0.53, 0.9))
		draw_arc(at + Vector2(0, -0.012) * s, 0.026 * s, PI * 1.1, PI * 1.9, 16, Color(0.97, 0.86, 0.80, 0.9), 0.012 * s, true)


func _draw_soft(s: float) -> void:
	if item == "lrf_worm":
		_lay("lrf_worm_body", Vector2(0.209, 0.285), 0.087)
	else:
		_lay("lrf_soft_body", Vector2(0.188, 0.28), 0.097)
	if _stroke_done(1):
		_through(Baiting.strokes(kind)[1]["path"], s)


## A ragworm that never lies quite still; held, it calms down.
func _draw_worm(s: float) -> void:
	var calm := clampf(_held / float(Baiting.strokes(kind)[0]["hold_s"]), 0.0, 1.0) if stroke == 0 else 0.6
	var path: Array = Baiting.strokes(kind)[1]["path"]
	_lay_along("ragworm_body", path, 0.15, 4.6, 0.092, 0.03 * (1.0 - calm) + 0.004)
	if stroke == 0:
		_thumb(s)
	if _stroke_done(1):
		_through(path, s)


## A mussel: shut, then open like a book, then its meat on the hook while the
## thread goes round it.
func _draw_mussel(s: float) -> void:
	if stroke == 0:
		_lay("mussel_shut", Vector2(0.17, 0.28), 0.13)
	elif stroke == 1:
		_lay("mussel_open", Vector2(0.22, 0.28), 0.1)
	else:
		_draw_hook_at(to_px(Vector2(0.70, 0.33)), 0.0, s)
		_lay("mussel_meat", Vector2(0.27, 0.29), 0.1)
		var thread := PackedVector2Array()
		for p: Vector2 in _samples:
			thread.append(to_px(p))
		if thread.size() > 1:
			draw_polyline(thread, Color("fff6dc"), 0.004 * s, true)
		var end: Vector2 = _finger if _touching else Baiting.resume_point(Baiting.strokes(kind)[2], _samples)
		draw_line(to_px(end), Vector2(to_px(end).x + 0.03 * s, 100.0), Color("fff6dc"), 0.003 * s, true)


## The blunt knife that opens a mussel, its tip at the thumb.
func _draw_knife(s: float) -> void:
	var st: Dictionary = Baiting.strokes(kind)[0]
	var tip := to_px(_finger if _touching else Baiting.resume_point(st, _samples))
	var u := Vector2(0.80, 0.60).normalized()
	var v := Vector2(-u.y, u.x)
	draw_colored_polygon(PackedVector2Array([tip, tip + (u * 0.03 + v * 0.012) * s, tip + (u * 0.13 + v * 0.013) * s, tip + (u * 0.13 - v * 0.008) * s, tip + (u * 0.03 - v * 0.008) * s]), Color("c3ccd4"))
	draw_line(tip + (u * 0.03 - v * 0.006) * s, tip + (u * 0.13 - v * 0.006) * s, Color(1, 1, 1, 0.7), 2.0, true)
	draw_line(tip + u * 0.13 * s, tip + u * 0.25 * s, Color("5b3f2c"), 0.032 * s, true)
	draw_line(tip + (u * 0.135 - v * 0.007) * s, tip + (u * 0.245 - v * 0.007) * s, Color("8d6647"), 0.008 * s, true)


## A hard lure on the board, its eye where the snap must go.
func _draw_lure(s: float) -> void:
	var k := 0.46 / float((TackleArt.FRAME[item] as Vector2).x)
	_lay(item, Vector2(0.49 - float(EYE_CM.get(item, 0.18)) * k, 0.29), k)
	var st: Dictionary = Baiting.strokes(kind)[mini(stroke, 1)]
	var tip: Vector2 = _finger if _touching else Baiting.resume_point(st, _samples)
	if stroke == 0:
		_draw_snap(Vector2(0.27, 0.31), tip, s)
	else:
		_draw_snap(tip - Vector2(0.045, 0.0), tip + Vector2(0.0, -0.02), s)


## A snap on the line's end: a swivel, a wire loop whose lower side holds the
## lure, and the arm that opens, its end at `arm`.
func _draw_snap(at: Vector2, arm: Vector2, s: float) -> void:
	var p := to_px(at)
	_draw_leader(Vector2(p.x - 0.02 * s, 100.0), p, s)
	var loop := PackedVector2Array([p, p + Vector2(0.012, 0.010) * s, p + Vector2(0.034, 0.012) * s, p + Vector2(0.045, 0.004) * s, p + Vector2(0.043, -0.004) * s])
	var free := PackedVector2Array([p, p.lerp(to_px(arm), 0.35) + Vector2(0, -0.006) * s, to_px(arm)])
	for w: Array in [[0.0075, Color(0.12, 0.13, 0.15)], [0.0045, Color(0.70, 0.74, 0.79)], [0.0014, Color(1, 1, 1, 0.8)]]:
		draw_polyline(loop, w[1], float(w[0]) * s, true)
		draw_polyline(free, w[1], float(w[0]) * s, true)
	draw_circle(p, 0.009 * s, Color(0.12, 0.13, 0.15))
	draw_circle(p, 0.007 * s, Color("c9a24e"))
	draw_circle(p + Vector2(-0.002, -0.002) * s, 0.0025 * s, Color(1, 1, 1, 0.7))


func _draw_sabiki(s: float) -> void:
	var fly: String = TackleArt.FLY[item]
	var k := 0.115 / float((TackleArt.FRAME[fly] as Vector2).x)
	var st: Dictionary = Baiting.strokes(kind)[mini(stroke, 1)]
	var tip: Vector2 = _finger if _touching else Baiting.resume_point(st, _samples)
	var line_end := Vector2(0.5, 0.42)
	if stroke == 0:
		var tangle := PackedVector2Array()
		for i in 60:
			var a := float(i) * 0.53
			tangle.append(to_px(Vector2(0.5, 0.28) + Vector2(cos(a), sin(a * 1.3)) * (0.08 + 0.05 * sin(float(i)))))
		draw_polyline(tangle, Color(0.85, 0.9, 0.95, 0.55), 1.2, true)
		for i in 5:
			_lay(fly, Vector2(0.5, 0.28) + Vector2.from_angle(float(i) * 1.3) * 0.09, k, float(i) * 1.3)
		_lay("lead", Vector2(0.80, 0.42), 0.045, PI * 0.5)
		draw_line(to_px(Vector2(0.5, 0.28)), to_px(tip), Color(0.85, 0.9, 0.95, 0.6), 1.5, true)
		draw_arc(to_px(tip), 0.009 * s, 0.0, TAU, 18, Color(0.75, 0.78, 0.82), 0.004 * s, true)
		return
	draw_line(Vector2(to_px(line_end).x, 100.0), to_px(line_end), Color(0.85, 0.9, 0.95, 0.6), 1.5, true)
	for i in 5:
		var at := Vector2(0.5, lerpf(0.03, 0.36, float(i) / 4.0))
		draw_line(to_px(at), to_px(at + Vector2(0.04, 0.02)), Color(0.85, 0.9, 0.95, 0.5), 1.0, true)
		_lay(fly, at + Vector2(0.04, 0.02), k, 0.15)
	draw_line(to_px(line_end), to_px(tip), Color(0.85, 0.9, 0.95, 0.6), 1.5, true)
	_lay("lead", tip, 0.045, PI * 0.5)


func _board_edge() -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color("6d5240")
	b.set_corner_radius_all(20)
	b.shadow_color = Color(UiTheme.INK, 0.25)
	b.shadow_size = 14
	return b


func _stroke_done(i: int) -> bool:
	return stroke > i


func _text(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
