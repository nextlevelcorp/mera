class_name BaitBench
extends Control
## The board on which a bait goes on the hook (owner, 2026-12-25: "more
## realistic and logical"). The left hand holds the hook by its eye, the
## right one pushes the bait onto the wire and moves with the finger,
## wherever on the board the finger is. Until it is touched the right hand
## shows the movement; one sentence says what to do and why; a mark on the
## shank says how far. Afterwards the bait lies there finished with a word on
## how it sits. Baiting holds every rule; this draws and passes the finger's
## movement on in board widths.

signal finished(quality: float)

const WOOD := preload("res://assets/3d/weathered_brown_planks/diff.webp")
const EYE_CM := {"spin_minnow": 0.62, "egi_jig": 0.12, "egi_glow": 0.12}   ## where a lure's eye sits in its picture; 0.18 for the others
const HAND := 0.0046          ## board widths per millimetre of hand
const BEHIND := 0.11         ## how far behind its head the hand holds a bait it pushes
const SHOW_S := 2.4           ## one showing of a movement by the waiting hand
const RESULT_S := 1.9         ## how long the finished bait is shown; a tap goes on
## How long each soft bait lies on the board, board widths per centimetre.
const LONG := {"shrimp_whole": 0.085, "shrimp_peeled": 0.085, "ragworm_body": 0.092, "mussel_meat": 0.08, "lrf_soft_body": 0.076, "lrf_worm_body": 0.060}
const BLANK := {"lrf_soft_body": 0.144, "lrf_worm_body": 0.096}   ## the empty share before a body in its picture, where the lead head was
const FAN := 0.12             ## the tail fan's share of a shrimp
const JIG_HEAD := {"lrf_soft": Rect2(0, 36, 69, 72), "lrf_worm": Rect2(0, 22, 46, 54)}   ## the lead head in the lure's own picture

var kind := ""
var item := ""
var stroke := 0
var state := {}               ## Baiting.begin of the stroke in hand
var scores: Array[float] = [] ## of the strokes that can go wrong
var why := ""                 ## the finished bait's word (a string key)
var touching := false
var wire_leader := false
var title := Label.new()
var hint := Label.new()
var _faults: Array[String] = []
var _bunched := 0.0           ## how the bait lies on the hook once threaded
var _torn := 0.0
var _touch_index := -1        ## the one finger that baits; a second touch (a palm) is ignored
var _last := Vector2.ZERO
var _moved := Vector2.ZERO    ## the finger's way since the last step
var _idle := 0.0
var _t := 0.0
var _said := ""               ## what just happened, for a moment
var _said_s := 0.0
var _result_s := 0.0
var _hands: PinchHand


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hint.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.PEARL))   # readable over a hand
	for row: Array in [[title, 20, 6.0, 32.0, UiTheme.INK_SOFT], [hint, 27, 34.0, 112.0, UiTheme.INK]]:
		var l: Label = row[0]
		l.set_anchors_preset(Control.PRESET_TOP_WIDE)
		l.offset_top = row[2]
		l.offset_bottom = row[3]
		l.offset_left = 140.0
		l.offset_right = -140.0
		l.add_theme_font_size_override("font_size", row[1])
		l.add_theme_color_override("font_color", row[4])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)


func open(bait_kind: String, title_text: String, item_id: String) -> void:
	kind = bait_kind
	item = item_id
	stroke = 0
	scores.clear()
	_faults.clear()
	why = ""
	_bunched = 0.0
	_torn = 0.0
	_said_s = 0.0
	title.text = title_text
	visible = true
	if _hands == null:
		_hands = PinchHand.new()
		add_child(_hands)
	_begin()


func _begin() -> void:
	state = Baiting.begin(_stroke())
	touching = false
	_moved = Vector2.ZERO
	_idle = 0.0
	hint.text = "%d/%d  %s" % [stroke + 1, Baiting.strokes(kind).size(), tr(_stroke()["key"])]
	queue_redraw()


## The stroke in hand; the last one once all are made.
func _stroke() -> Dictionary:
	return Baiting.strokes(kind)[mini(stroke, Baiting.strokes(kind).size() - 1)]


func _at_work() -> bool:
	return stroke < Baiting.strokes(kind).size()


# ------------------------------------------------------------------ the finger

func _process(delta: float) -> void:
	if not is_visible_in_tree() and is_inside_tree() or kind == "":
		return
	_t += delta
	_idle += delta
	_said_s = maxf(_said_s - delta, 0.0)
	if not _at_work():
		_result_s -= delta
		if _result_s <= 0.0:
			_leave()
	elif touching:
		_step(delta)
	queue_redraw()


func _step(delta: float) -> void:
	var st := _stroke()
	var torn := float(state["tear"])
	Baiting.step(Db.constants(), kind, st, state, _moved, delta)
	_moved = Vector2.ZERO
	if float(state["tear"]) > torn + 0.002:
		_say("BAIT_TEARING")
	elif st["type"] == "thread" and Baiting.bunched(Db.constants(), st, state) > 0.05:
		_say("BAIT_BUNCHING")
	if Baiting.done(Db.constants(), kind, st, state, true):
		_end_stroke()


func _gui_input(event: InputEvent) -> void:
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
	elif (event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _touch_index) or (event is InputEventMouseMotion and touching):
		move(to_work(event.position))
		accept_event()


## The finger comes down, anywhere: from here only its movement counts.
func press(at: Vector2) -> void:
	if not _at_work():
		_leave()
		return
	touching = true
	_last = at
	_moved = Vector2.ZERO


func move(to: Vector2) -> void:
	if touching:
		_moved += to - _last
		_last = to


func release() -> void:
	if not touching:
		return
	if _moved != Vector2.ZERO:
		_step(1.0 / 60.0)   # what it did since the last frame
	if not touching:
		return   # that finished the stroke
	touching = false
	_idle = 0.0
	var st := _stroke()
	match Baiting.let_go(Db.constants(), st, state):
		"slip":
			_say("BAIT_SLIPPED")
		"short":
			_say("BAIT_SHORT")
	if Baiting.done(Db.constants(), kind, st, state, false):
		_end_stroke()


func _say(key: String) -> void:
	_said = tr(key)
	_said_s = 1.4


func _end_stroke() -> void:
	var st := _stroke()
	var k := Db.constants()
	touching = false
	if Baiting.can_go_wrong(st):
		scores.append(Baiting.score(k, st, state))
		_faults.append(Baiting.fault(k, st, state))
	if st["type"] == "thread":
		_bunched = Baiting.bunched(k, st, state)
		_torn = clampf(float(state["tear"]), 0.0, 1.0)
	stroke += 1
	if _at_work():
		_said_s = 0.0
		_begin()
		return
	# The bait is on: how it sits, and what made it so.
	var worst := scores.find(scores.min()) if not scores.is_empty() else -1
	why = {"torn": "BAIT_WHY_TORN", "over": "BAIT_WHY_OVER", "shaken": "BAIT_WHY_SHAKEN"}.get(_faults[worst] if worst >= 0 else "",
		{"minnow": "BAIT_WHY_LURE", "sabiki": "BAIT_WHY_LURE", "live": "BAIT_WHY_LIVE"}.get(kind, "BAIT_WHY_GOOD"))
	hint.text = tr(why)
	_said_s = 0.0
	_result_s = RESULT_S


func _leave() -> void:
	var q := Baiting.quality(scores)
	kind = ""
	finished.emit(q)


# ------------------------------------------------------------------ geometry

## The board on screen: 1 unit wide, Baiting.ASPECT high.
func work_rect() -> Rect2:
	var w := maxf(minf(size.x - 80.0, (size.y - 150.0) / Baiting.ASPECT), 200.0)
	return Rect2(Vector2((size.x - w) * 0.5, 126.0), Vector2(w, w * Baiting.ASPECT))


func to_work(screen: Vector2) -> Vector2:
	var r := work_rect()
	return (screen - r.position) / r.size.x


func to_px(v: Vector2) -> Vector2:
	var r := work_rect()
	return r.position + v * r.size.x


func _px(units: float) -> float:
	return units * work_rect().size.x


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MIST)
	var r := work_rect()
	draw_style_box(_board_edge(), r.grow(16.0))
	draw_texture_rect_region(WOOD, r.grow(10.0), Rect2(0, 6, 512, 290), Color(1.45, 1.38, 1.26))
	if kind == "":
		return
	match kind:
		"live":
			_draw_live()
		"minnow":
			_draw_minnow()
		"sabiki":
			_draw_sabiki()
		"mussel":
			if stroke == 0:
				_draw_mussel()
			else:
				_draw_on_hook()
		_:
			_draw_on_hook()
	if _at_work():
		_draw_way()
	if _said_s > 0.0:
		var font := get_theme_default_font()
		var w := font.get_string_size(_said, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var at := Vector2(size.x * 0.5 - w * 0.5, r.end.y - 14.0)
		draw_style_box(UiTheme.chip_box(UiTheme.PEARL), Rect2(at + Vector2(-18.0, -34.0), Vector2(w + 36.0, 46.0)))
		draw_string(font, at, _said, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UiTheme.INK)


func _board_edge() -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color("6d5240")
	b.set_corner_radius_all(20)
	b.shadow_color = Color(UiTheme.INK, 0.25)
	b.shadow_size = 14
	return b


## How far a stroke is that has been made (1), is being made or is still to come (0).
func _share(i: int) -> float:
	if i != stroke:
		return 1.0 if i < stroke else 0.0
	return clampf(float(state["at"]) / Baiting.goal(_stroke()), 0.0, 1.0)


## Where the waiting hand is in showing the movement, 0..1: a pause, then the way.
func _showing() -> float:
	return smoothstep(0.25, 0.85, fmod(_idle, SHOW_S) / SHOW_S)


func _hand(at: Vector2, angle: float, left: bool, alpha := 1.0) -> void:
	if _hands != null:
		_hands.draw_on(self, to_px(at), angle, _px(HAND), left, alpha)


## The right hand: with the finger while it is down, else showing the way in
## a pale one. at_share(0..1) -> Vector2 is where it holds on along the stroke.
func _right_hand(at_share: Callable, angle: float) -> void:
	if not _at_work():
		return
	var now := _share(stroke)
	if touching:
		_hand(at_share.call(now), angle, false)
		return
	var u := fmod(_idle, SHOW_S) / SHOW_S
	_hand(at_share.call(lerpf(now, 1.0, _showing())), angle, false, 0.62 * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.92, 1.0, u)))


## Small chevrons running ahead along the way, until the finger takes over.
func _draw_way() -> void:
	var st := _stroke()
	if st["type"] == "hold":
		var c := to_px(st["at"])
		draw_arc(c, _px(0.055), 0.0, TAU, 40, Color(UiTheme.PEARL, 0.75), 3.0, true)
		draw_arc(c, _px(0.055), -PI * 0.5, -PI * 0.5 + TAU * _share(stroke), 40, UiTheme.APRICOT, 7.0, true)
		return
	if touching or st["type"] == "wind":
		return
	var line := Baiting.rail(kind, st)
	var end := Baiting.length_of(line)
	var from := float(state["at"])
	if st["type"] == "thread":
		from += end - Baiting.length_of(Baiting.wire(kind))
		end += Baiting.goal(st) - Baiting.length_of(Baiting.wire(kind))
	var run := end - from
	var n := maxi(int(run / 0.045), 1)
	for i in n:
		var at := from + run * (float(i) + 0.5) / n
		var glow := 0.25 + 0.75 * maxf(0.0, cos((float(i) / n - fmod(_idle, SHOW_S) / SHOW_S) * TAU))
		var p := to_px(Baiting.point_at(line, at))
		var d := Baiting.tangent_at(line, at) * _px(0.011)
		draw_polyline(PackedVector2Array([p - d + d.orthogonal(), p + d * 0.4, p - d - d.orthogonal()]), Color(UiTheme.INK, 0.45 * glow), 7.0, true)
		draw_polyline(PackedVector2Array([p - d + d.orthogonal(), p + d * 0.4, p - d - d.orthogonal()]), Color(UiTheme.PEARL, glow), 4.0, true)


# ------------------------------------------------------------------ on the hook

## Shrimp, worm, mussel meat and soft plastics: the hook in the left hand,
## the bait on its way round it, the mark for its head, the right hand.
func _draw_on_hook() -> void:
	var at_thread := 0
	while Baiting.strokes(kind)[at_thread]["type"] != "thread":
		at_thread += 1
	var st: Dictionary = Baiting.strokes(kind)[at_thread]
	var mark := float(st["mark"])
	var on := stroke == at_thread
	var at: float = float(state["at"]) if on else (mark if stroke > at_thread else -Baiting.GAP)
	var over := Baiting.bunched(Db.constants(), st, state) if on else _bunched
	var torn := clampf(float(state["tear"]), 0.0, 1.0) if on else _torn
	var out := _share(at_thread + 1) if stroke > at_thread and kind != "mussel" else 0.0
	if kind == "mussel":
		_empty_shells()
	_draw_leader(Vector2(_eye().x - 0.05, -0.03), _eye())
	_draw_hook()
	if on:
		_draw_mark(st, at)
	match kind:
		"shrimp":
			var peeled := _share(0)
			_soft("shrimp_peeled" if stroke > 0 else "shrimp_whole", at, over, 0.55 * out, torn, 0.0, true, FAN if stroke == 0 else 0.0)
			if stroke == 0:
				var slid := Baiting.point_at(st0_path(), peeled * Baiting.length_of(st0_path()))
				_fan(slid, lerpf(-1.2, -2.2, peeled))
		"ragworm":
			var calm := _share(0) if stroke == 0 else 0.75
			_soft("ragworm_body", at, over, out, torn, 1.0 - calm)
		"mussel":
			_soft("mussel_meat", at, over, 0.0, torn, 0.0)
			_draw_winding(_share(2), mark)
		"soft_plastic":
			_soft("%s_body" % item, at, over, out, torn, 0.0)
			_jig_head(mark)
	_hand(_eye() + (Vector2(-0.04, 0.03) if kind == "soft_plastic" else Vector2(0.0, 0.012)), PI - 0.45, true)
	match kind + str(stroke):
		"shrimp0":
			_right_hand(func(u: float) -> Vector2: return Baiting.point_at(st0_path(), u * Baiting.length_of(st0_path())), 1.0)
		"ragworm0":
			if touching:
				_hand(st0_at(), 0.15, false)
			else:
				_hand(st0_at() + Vector2(0.05, 0.02) * (1.0 - _showing()), 0.15, false, 0.62)
		"mussel2":
			var mid: Vector2 = _stroke()["at"]
			_right_hand(func(u: float) -> Vector2: return mid + Vector2.from_angle(u * TAU * float(_stroke()["turns"])) * Vector2(0.11, 0.07) + Vector2(0.06, 0.02), 0.2)
		_:
			if on:
				_right_hand(func(u: float) -> Vector2: return Baiting.body_at(kind, (at if touching else lerpf(at, mark, inverse_lerp(_share(stroke), 1.0, u))) - BEHIND, 0.0), 0.12)
			elif _at_work():
				var way: Array = _stroke()["path"]
				_right_hand(func(u: float) -> Vector2: return Baiting.point_at(way, u * Baiting.length_of(way)), 0.35)


func st0_path() -> Array:
	return Baiting.strokes(kind)[0]["path"]


func st0_at() -> Vector2:
	return Baiting.strokes(kind)[0]["at"]


func _eye() -> Vector2:
	return Baiting.wire(kind)[-1]


## The forged hook: a shadow on the board, a dark rim, grey steel, the light
## along one edge; a point ground to a needle, the barb behind it, the eye.
func _draw_hook() -> void:
	var line := Baiting.wire(kind)
	var pts := PackedVector2Array()
	var total := Baiting.length_of(line)
	for i in 61:
		pts.append(to_px(Baiting.point_at(line, lerpf(0.035, total - 0.012, float(i) / 60.0))))
	var w := _px(0.0125)
	var tip := to_px(line[0])
	var dir := (pts[0] - tip).normalized()
	var side := dir.orthogonal()
	var barb := tip + dir * _px(0.028)
	var inner := -1.0 if side.x > 0.0 else 1.0   # towards the shank
	var needle := PackedVector2Array([tip, pts[0] + side * w * 0.5 + dir, pts[0] - side * w * 0.5 + dir])
	var spur := PackedVector2Array([barb + dir * _px(0.016), barb - dir * _px(0.002) + side * inner * _px(0.013), barb - dir * _px(0.004)])
	var fall := Vector2(0.004, 0.011) * _px(1.0)
	var shade := PackedVector2Array()
	for p in pts:
		shade.append(p + fall)
	draw_polyline(shade, Color(0, 0, 0, 0.28), w, true)
	for part: Array in [[needle, Color("23282e")], [spur, Color("23282e")]]:
		draw_colored_polygon(part[0], part[1])
		draw_polyline(part[0] + PackedVector2Array([part[0][0]]), Color("23282e"), 2.0, true)
	draw_polyline(pts, Color("14171b"), w + 3.0, true)
	draw_polyline(pts, Color("59626c"), w, true)
	var light := PackedVector2Array()
	for p in pts:
		light.append(p + Vector2(-0.22, -0.18) * w)
	draw_polyline(light, Color(0.86, 0.91, 0.97, 0.85), w * 0.28, true)
	draw_line(tip + dir * _px(0.004), pts[0] + Vector2(-0.22, -0.18) * w, Color(0.86, 0.91, 0.97, 0.7), w * 0.2, true)
	var eye := to_px(line[-1])
	draw_arc(eye, w * 1.25, 0.0, TAU, 28, Color("14171b"), w * 0.95, true)
	draw_arc(eye, w * 1.25, 0.0, TAU, 28, Color("7b8590"), w * 0.6, true)


## Where the bait's head belongs: a flag beside the wire, green once it is there.
func _draw_mark(st: Dictionary, at: float) -> void:
	var line := Baiting.wire(kind)
	var mark := float(st["mark"])
	var tol := float(Db.constants()["BAIT_MARK_TOL"])
	var there := at >= mark - tol and at <= mark + tol
	var tint := Color("8fd6a8") if there else UiTheme.APRICOT
	var p := Baiting.point_at(line, mark)
	var side := Baiting.tangent_at(line, mark).orthogonal()
	var pulse := 0.004 * sin(_t * 5.0)
	var from := to_px(p + side * 0.095)
	var tip := to_px(p + side * (0.018 + pulse))
	var across := side.orthogonal() * _px(0.017)
	var neck := tip.lerp(from, 0.42)
	var arrow := PackedVector2Array([tip, neck + across, neck + across * 0.42, from + across * 0.42, from - across * 0.42, neck - across * 0.42, neck - across])
	draw_colored_polygon(arrow, tint)
	draw_polyline(arrow + PackedVector2Array([tip]), Color(UiTheme.INK, 0.7), 2.5, true)
	draw_line(to_px(p - side * 0.012), to_px(p + side * 0.014), tint, _px(0.008), true)


## A soft bait along its way, its head `at` board widths up the wire. `over`
## bunches it up, `out` takes its tail off the point, `wild` lets it writhe,
## `skip` leaves that share of its front end out.
func _soft(id: String, at: float, over: float, out: float, torn: float, wild: float, flip := false, skip := 0.0) -> void:
	var cm: float = LONG[id]
	var full := float((TackleArt.FRAME[id] as Vector2).x) * cm
	var long := full * (1.0 - 0.30 * over)
	var blank := float(BLANK.get(id, 0.0))
	skip = maxf(skip, blank)
	var pts := PackedVector2Array()
	for i in 49:
		var u := float(i) / 48.0
		var back := long * (lerpf(skip, 1.0, u) - blank)
		var p := Baiting.body_at(kind, at - back, out if kind != "soft_plastic" else 0.0)
		if kind == "soft_plastic" and out > 0.0:
			# Its body comes straight down the shank; the bend and point stand out of its back.
			p = p.lerp(Baiting.point_at(Baiting.wire(kind), at) + Vector2(0.0, back), out)
		pts.append(p)
	for turn in 3:
		for i in range(1, 48):
			pts[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
	var px := PackedVector2Array()
	var shade := PackedVector2Array()
	for i in 49:
		var u := float(i) / 48.0
		var side := (pts[mini(i + 1, 48)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
		var free := smoothstep(0.0, 0.12, long * u - at)   # what is on the wire lies still
		var q := to_px(pts[i] + side * (0.004 + 0.022 * wild) * free * sin(u * 17.0 - _t * (3.0 + 6.0 * wild)) * (1.0 if id == "ragworm_body" else 0.0))
		px.append(q)
		shade.append(q + Vector2(0.004, 0.011) * _px(1.0))
	var k := _px(cm) * (1.0 + 0.18 * over)
	TackleArt.draw_along(self, shade, id, k, flip, Color(0, 0, 0, 0.26), skip)
	TackleArt.draw_along(self, px, id, k, flip, Color.WHITE.lerp(Color(0.86, 0.72, 0.68), torn), skip)
	# Tears: ragged slits across it, more the more it was shoved.
	for i in int(ceil(torn * 7.0)) if torn > 0.03 else 0:
		var j := 4 + i * 5
		var d := (px[j + 1] - px[j]).normalized()
		var half := float((TackleArt.FRAME[id] as Vector2).y) * k * 0.30
		var a := px[j] + d.orthogonal() * half * (1.0 if i % 2 == 0 else -1.0)
		draw_colored_polygon(PackedVector2Array([a - d * _px(0.006), a + d * _px(0.007), px[j] + d * _px(0.002)]), Color(0.36, 0.10, 0.09, 0.85))


## The shrimp's tail fan, coming off with its shell.
func _fan(at: Vector2, angle: float) -> void:
	var cm: float = LONG["shrimp_whole"]
	var long := float((TackleArt.FRAME["shrimp_whole"] as Vector2).x) * cm * FAN
	var pts := PackedVector2Array()
	for i in 5:
		pts.append(to_px(at + Vector2.from_angle(angle) * long * float(i) / 4.0))
	TackleArt.draw_along(self, pts, "shrimp_whole", _px(cm), true, Color.WHITE, 0.0, FAN)


## The lead head on a jig hook, out of the lure's own picture, over the shank.
func _jig_head(mark: float) -> void:
	var part: Rect2 = JIG_HEAD[item]
	var nose := to_px(Baiting.point_at(Baiting.wire(kind), mark))
	var k := _px(0.088) / part.size.y
	draw_set_transform(nose, PI * 0.5, Vector2(k, k))   # its ring up, its flat side on the body
	draw_texture_rect_region(TackleArt.held_by(self, item), Rect2(Vector2(-part.size.x, -part.size.y * 0.5), part.size), part)
	draw_set_transform(Vector2.ZERO)


## The mussel's two halves, their meat taken out.
func _empty_shells() -> void:
	var half := Vector2(0.17, 0.082) * _px(1.0)
	var picture := TackleArt.held_by(self, "mussel_open")
	var part := Rect2(Vector2.ZERO, picture.get_size() * Vector2(1.0, 0.5))
	for at: Vector2 in [Vector2(0.075, 0.33), Vector2(0.09, 0.415)]:
		draw_texture_rect_region(picture, Rect2(to_px(at) + Vector2(0.004, 0.011) * _px(1.0), half), part, Color(0, 0, 0, 0.26))
		draw_texture_rect_region(picture, Rect2(to_px(at), half), part)


## The thread round the mussel's meat, as many turns as were wound, and its
## end in the hand.
func _draw_winding(share: float, mark: float) -> void:
	if stroke < 2:
		return
	var turns := share * float(Baiting.strokes(kind)[2]["turns"]) * 3.0
	for i in int(turns) + 1:
		if float(i) > turns:
			break
		var s := lerpf(0.06, mark - 0.04, float(i) / 9.0)
		var p := Baiting.body_at(kind, s, 0.0)
		var side := (Baiting.body_at(kind, s + 0.01, 0.0) - p).normalized().rotated(1.25) * 0.058
		draw_line(to_px(p - side), to_px(p + side), Color(0.30, 0.22, 0.12, 0.5), _px(0.0055), true)
		draw_line(to_px(p - side), to_px(p + side), Color("fff6dc"), _px(0.0035), true)


# ------------------------------------------------------------------ the others

## A mussel in the left hand; the blunt knife goes along its edge.
func _draw_mussel() -> void:
	var u := _share(0)
	_lay("mussel_shut", Vector2(0.22, 0.29), 0.125)
	_hand(Vector2(0.27, 0.30), PI + 0.15, true)
	var way := st0_path()
	var at := u if touching else lerpf(u, 1.0, _showing())
	var tip := Baiting.point_at(way, at * Baiting.length_of(way))
	_knife(tip)
	_hand(tip + Vector2(0.115, 0.055), 0.45, false, 1.0 if touching else 0.62)


func _knife(at: Vector2) -> void:
	var tip := to_px(at)
	var u := Vector2(0.90, 0.43).normalized() * _px(1.0)
	var v := u.orthogonal() * -1.0
	draw_colored_polygon(PackedVector2Array([tip, tip + u * 0.03 + v * 0.012, tip + u * 0.13 + v * 0.013, tip + u * 0.13 - v * 0.008, tip + u * 0.03 - v * 0.008]), Color("c3ccd4"))
	draw_line(tip + u * 0.03 - v * 0.006, tip + u * 0.13 - v * 0.006, Color(1, 1, 1, 0.7), 2.0, true)
	draw_line(tip + u * 0.13, tip + u * 0.27, Color("5b3f2c"), _px(0.032), true)
	draw_line(tip + u * 0.135 - v * 0.007, tip + u * 0.265 - v * 0.007, Color("8d6647"), _px(0.008), true)


## A live fish: the left hand holds it down until it is calm, then the right
## one takes the hook through its back.
func _draw_live() -> void:
	var calm := _share(0)
	var mid := Vector2(0.47, 0.34 + sin(_t * 11.0) * 0.012 * (1.0 - calm))
	var spine := PackedVector2Array()
	for i in 9:
		var u := float(i) / 8.0
		spine.append(to_px(mid + Vector2(-0.26 + 0.57 * u, sin(u * 5.0 - _t * 9.0) * 0.03 * u * u * (1.0 - calm))))
	FishPicture.draw_bent(self, FishPicture.held_by(self, TackleArt.LIVE), spine, _px(0.57), true)
	if stroke == 0:
		var down := touching or stroke > 0
		_hand(st0_at() + (Vector2.ZERO if down else Vector2(-0.05, -0.02) * (1.0 - _showing())), PI + 0.1, true, 1.0 if down else 0.62)
		return
	_hand(st0_at(), PI + 0.1, true)
	var way: Array = Baiting.strokes(kind)[1]["path"]
	var u := _share(1)
	var tip := Baiting.point_at(way, (u if touching or not _at_work() else lerpf(u, 1.0, _showing())) * Baiting.length_of(way))
	_small_hook(tip, (way[-1] as Vector2).y - 0.035)
	if _at_work():
		_hand(tip + Vector2(0.085, -0.075), -0.25, false, 1.0 if touching else 0.62)


## A hook held by its shank, point down at `tip`; what is deeper than `skin`
## is in the fish.
func _small_hook(tip: Vector2, skin: float) -> void:
	var pts := PackedVector2Array()
	for v: Vector2 in [Vector2.ZERO, Vector2(0.0, -0.03), Vector2(0.0, -0.055), Vector2(0.008, -0.078), Vector2(0.026, -0.092), Vector2(0.046, -0.090), Vector2(0.060, -0.076), Vector2(0.066, -0.055), Vector2(0.080, 0.02)]:
		pts.append(tip + v)
	var out := PackedVector2Array()
	for p in pts:
		if p.y <= skin:
			out.append(to_px(p))
	if out.size() > 1:
		draw_polyline(out, Color("14171b"), _px(0.011), true)
		draw_polyline(out, Color("7b8590"), _px(0.007), true)
		draw_polyline(out, Color(0.9, 0.95, 1.0, 0.7), _px(0.002), true)
	_draw_leader(Vector2(tip.x + 0.20, -0.03), pts[-1] if pts[-1].y <= skin else tip + Vector2(0.066, -0.055))


## A hard lure: the snap at the line's end is opened, the lure's eye goes on
## it, and it is shut again.
func _draw_minnow() -> void:
	var k := 0.46 / float((TackleArt.FRAME[item] as Vector2).x)
	var way: Array = Baiting.strokes(kind)[1]["path"]
	var eye := Baiting.point_at(way, _share(1) * Baiting.length_of(way))
	_lay(item, eye - Vector2(float(EYE_CM.get(item, 0.18)) * k, 0.0), k, 0.12 * (1.0 - _share(2)))
	_draw_snap(_share(0) - _share(2))
	_hand(Vector2(0.285, 0.262), PI - 0.1, true)
	match stroke:
		0, 2:
			var arm := st0_path() if stroke == 0 else _stroke()["path"] as Array
			_right_hand(func(u: float) -> Vector2: return Baiting.point_at(arm, u * Baiting.length_of(arm)), 0.55)
		1:
			_right_hand(func(u: float) -> Vector2: return Baiting.point_at(way, u * Baiting.length_of(way)) + Vector2(0.17, 0.01), 0.35)


## The snap: a brass swivel, a wire loop and the arm that hooks onto its end;
## `open` 0..1.
func _draw_snap(open_by: float) -> void:
	var p := Vector2(0.30, 0.262)
	_draw_leader(Vector2(-0.03, 0.18), p - Vector2(0.03, 0.0))
	var top := PackedVector2Array()
	for v: Vector2 in [Vector2.ZERO, Vector2(0.03, -0.018), Vector2(0.08, -0.020), Vector2(0.112, -0.012), Vector2(0.122, 0.004), Vector2(0.114, 0.014)]:
		top.append(to_px(p + v))
	var arm := PackedVector2Array()
	for v: Vector2 in [Vector2.ZERO, Vector2(0.03, 0.016), Vector2(0.08, 0.020), Vector2(0.118, 0.012)]:
		arm.append(to_px(p + v.rotated(0.75 * open_by)))
	for w: Array in [[0.0105, Color("14171b")], [0.0065, Color("a9b2bc")], [0.002, Color(1, 1, 1, 0.8)]]:
		draw_polyline(top, w[1], _px(w[0]), true)
		draw_polyline(arm, w[1], _px(w[0]), true)
	for bead: Array in [[Vector2(-0.03, 0.0), 0.009], [Vector2(-0.012, 0.0), 0.0135], [Vector2(0.002, 0.0), 0.009]]:
		draw_circle(to_px(p + bead[0]), _px(bead[1]) + 1.5, Color("14171b"))
		draw_circle(to_px(p + bead[0]), _px(bead[1]), Color("c9a24e"))
		draw_circle(to_px(p + bead[0]) - Vector2(0.3, 0.3) * _px(bead[1]), _px(bead[1]) * 0.35, Color(1, 1, 1, 0.65))


## A sabiki: the string of flies comes off its card as its end is pulled, then
## the lead goes on that end.
func _draw_sabiki() -> void:
	var fly: String = TackleArt.FLY[item]
	var k := 0.085 / float((TackleArt.FRAME[fly] as Vector2).x)
	var off := _share(0)
	var card := Rect2(to_px(Vector2(0.14, 0.12)), Vector2(0.24, 0.34) * _px(1.0))
	var foam := StyleBoxFlat.new()
	foam.bg_color = Color("f1ead8")
	foam.set_corner_radius_all(int(_px(0.012)))
	foam.shadow_color = Color(0, 0, 0, 0.25)
	foam.shadow_size = 8
	foam.shadow_offset = Vector2(3, 8)
	draw_style_box(foam, card)
	var line := Color(0.55, 0.63, 0.70, 0.9)
	for i in 5:
		if float(i) / 5.0 < off - 0.001:
			continue   # that turn is off the card
		var y := lerpf(0.42, 0.16, float(i) / 4.0)
		draw_line(to_px(Vector2(0.14, y)), to_px(Vector2(0.38, y - 0.02)), line, 2.0, true)
		_lay(fly, Vector2(0.20, y - 0.005), k)
	var end := Vector2(lerpf(0.42, 0.88, off), 0.42)
	draw_line(to_px(Vector2(0.38, 0.42)), to_px(end), line, 2.0, true)
	for i in int(off * 5.0 + 0.001):
		var at := Vector2(end.x - 0.07 - 0.09 * i, 0.42)
		if at.x < 0.36:
			break
		draw_line(to_px(at), to_px(at + Vector2(0.012, 0.04)), line, 1.5, true)
		_lay(fly, at + Vector2(0.012, 0.04), k, 0.25)
	draw_arc(to_px(end), _px(0.010), 0.0, TAU, 20, Color("14171b"), _px(0.006), true)
	draw_arc(to_px(end), _px(0.010), 0.0, TAU, 20, Color("a9b2bc"), _px(0.0035), true)
	_hand(Vector2(0.17, 0.30), PI + 0.05, true)
	var way: Array = Baiting.strokes(kind)[1]["path"]
	if stroke == 0:
		_right_hand(func(u: float) -> Vector2: return Vector2(lerpf(0.42, 0.88, u), 0.42), 0.25)
		_lay("lead", Vector2(0.72, 0.16), 0.045, PI * 0.5)
		return
	var at := Baiting.point_at(way, _share(1) * Baiting.length_of(way))
	_lay("lead", at, 0.045, PI * 0.5 - 0.3 * (1.0 - _share(1)))
	_right_hand(func(u: float) -> Vector2: return Baiting.point_at(way, u * Baiting.length_of(way)) + Vector2(0.03, 0.055), 0.2)


## A picture lying on the board with its shadow: the line's end at `at` (board
## widths), k board widths per centimetre.
func _lay(id: String, at: Vector2, k: float, angle := 0.0, flip := false) -> void:
	TackleArt.draw(self, to_px(at) + Vector2(0.004, 0.011) * _px(1.0), id, _px(k), angle, flip, Color(0, 0, 0, 0.26))
	TackleArt.draw(self, to_px(at), id, _px(k), angle, flip)


## The leader to the hook or snap: clear line, or steel with its crimp.
func _draw_leader(from_at: Vector2, to_at: Vector2) -> void:
	var from := to_px(from_at)
	var to := to_px(to_at)
	var s := _px(1.0)
	if not wire_leader:
		draw_line(from, to, Color(0.10, 0.12, 0.14, 0.35), 3.5, true)
		draw_line(from, to, Color(0.88, 0.93, 0.97, 0.85), 2.0, true)
		return
	draw_line(from, to, Color(0.10, 0.11, 0.13), 0.0062 * s, true)
	draw_line(from, to, Color(0.62, 0.66, 0.71), 0.0040 * s, true)
	draw_dashed_line(from, to, Color(0.92, 0.95, 1.0, 0.8), 0.0016 * s, 0.006 * s, true, true)
	var up := (from - to).normalized() * s
	draw_line(to + up * 0.016, to + up * 0.040, Color(0.12, 0.10, 0.08), 0.0135 * s, true)
	draw_line(to + up * 0.0175, to + up * 0.0385, Color("a8936a"), 0.0105 * s, true)
