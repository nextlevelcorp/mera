class_name FishingOverlay
extends Control
## The 2D layer over the 3D fishing scene: the line, lure, aim marker, water
## rings, splashes, gulls, the fish near the surface and on the line, the
## neighbours' lines and the tension bar (the cast power is on the Cast dial,
## Instrument). It reads the fishing screen's state and never changes a rule
## or a simulation; the two exceptions are view-only poses it hands to the 3D
## scene each frame (the bridge's neighbours and the angler's rig). Split from
## fishing_screen.gd on 2026-11-17 (roadmap R1) without changing what is drawn.

const WORD_S := 1.1            ## how long the big word stands, in real seconds
const DANGER := preload("res://ui/fx/danger.gdshader")
const LINE_STEPS := 4          ## curve pieces between two of the rope's points

var scr: FishingScreen
## The aim gauge, the tags and the tension bar, on their own layer so the
## night can dim them with the rest of the interface and leave the line lit.
var marks := Control.new()
var _edge := ColorRect.new()   ## the coral edge of a line near its limit
var _aim_at := Vector2.INF     ## where the target ring's tag goes this frame
var _aim_m := 0.0
## Motion blur of what moves fast across the view, one object at a time: the
## rod and the flying bait leave the trace an open shutter would.
const SHUTTER_S := 1.0 / 30.0
const SMEAR_PX := Vector2(5.0, 60.0)   ## a move of the tip that shows first, and at full strength
var _rod_was := PackedVector2Array()
var _bait_was := Vector2.INF


func _init(screen: FishingScreen) -> void:
	scr = screen
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glow := ShaderMaterial.new()
	glow.shader = DANGER
	_edge.material = glow
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge)
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	add_child(marks)


func _draw() -> void:
	_aim_at = Vector2.INF
	marks.queue_redraw()
	var danger := scr.danger()
	_edge.visible = danger > 0.0
	if danger > 0.0:
		(_edge.material as ShaderMaterial).set_shader_parameter("amount", danger * (0.55 + 0.15 * sin(scr._time * 9.0)))
	if scr._water.shot.is_on() or scr.arriving():
		# The camera is at the fish, or not here yet: nothing is where this draws it.
		if scr._water.stage != null:
			scr._water.stage.pose(scr._neighbours.people, scr._time)
		if not scr.arriving() or scr._water.rig3d.visible:   # posing shows it
			scr._water.rig3d.pose(scr._rig, scr._rod.points(), size)
		return
	draw_set_transform_matrix(scr.feel.transform(size))   # the camera's crop
	_draw_smear(get_process_delta_time())   # first: what draws the tackle resets the crop
	match scr.phase:
		FishingScreen.Phase.READY, FishingScreen.Phase.CHARGE:
			_draw_line(false)
			_draw_tackle(1.0)   # what hangs from the tip, by rig and bait (2026-11-21)
			if scr.phase == FishingScreen.Phase.CHARGE:
				_draw_aim_marker(size)
		FishingScreen.Phase.FLIGHT:
			_draw_line(false)
			_draw_tackle(lerpf(1.0, 0.15, clampf(scr._flight_s / maxf(scr._flight_total_s, 0.01) * 3.0, 0.0, 1.0)))
		FishingScreen.Phase.WAIT:
			_draw_line(false)
			if scr.is_float():
				_draw_float(scr._end_pos, scr.float_dip)
			elif CastCheck.dives(scr._ctx["lure"]) and float(scr._wait_state.get("depth_m", 0.0)) < 0.3:
				_draw_tackle(0.15)   # a lure that floats lies on the water
			else:
				# No float: the line goes into the water, and the ripple tells where (owner, 2027-01-01).
				var beat := fposmod(scr._time * 0.7, 1.0)
				draw_circle(scr._end_pos, 1.2, Color(1, 1, 1, 0.7))
				_ellipse(scr._end_pos, 3.0 + 9.0 * beat, 1.0 + 3.0 * beat, Color(1, 1, 1, 0.55 * (1.0 - beat)))
		FishingScreen.Phase.FIGHT, FishingScreen.Phase.RESULT:
			if scr._lifted() or scr._landing_now():
				_draw_line(false)
			elif not scr._hud.is_empty():
				_draw_fight(size)
		FishingScreen.Phase.LIFT:
			_draw_line(false)
	if scr._water.stage != null:
		_draw_stage(size)
	scr._water.rig3d.pose(scr._rig, scr._rod.points(), size)


## In the cast only: the rod's trace since the last picture, or as much of it as the shutter
## sees, and the flying bait's: clear where they were, faint where they are.
func _draw_smear(dt: float) -> void:
	var rod := scr._rod.points()
	var share := clampf(SHUTTER_S / maxf(dt, 0.001), 0.0, 1.0)
	var flies := scr.phase == FishingScreen.Phase.FLIGHT
	if flies and _rod_was.size() == rod.size() and not rod.is_empty():
		var tip := rod.size() - 1
		var strong := smear_at(rod[tip].distance_to(_rod_was[tip]))
		for i in tip if strong > 0.0 else 0:
			var back: Array[Vector2] = [rod[i].lerp(_rod_was[i], share), rod[i + 1].lerp(_rod_was[i + 1], share)]
			var near := Color(0.10, 0.11, 0.13, 0.35 * strong)
			if absf((rod[i + 1] - rod[i]).cross(back[1] - rod[i])) > 1.0:   # a quad with no area cannot be drawn
				draw_primitive(PackedVector2Array([rod[i], rod[i + 1], back[1], back[0]]), PackedColorArray([near, near, Color(near, 0.0), Color(near, 0.0)]), PackedVector2Array())
	_rod_was = rod.duplicate()
	if flies and _bait_was.is_finite():
		var moved := scr._end_pos.distance_to(_bait_was)
		if smear_at(moved) > 0.0:
			draw_polyline_colors(PackedVector2Array([scr._end_pos.lerp(_bait_was, share), scr._end_pos]), PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.6 * smear_at(moved))]), 4.0, true)
	_bait_was = scr._end_pos if flies else Vector2.INF


static func smear_at(moved_px: float) -> float:
	return smoothstep(SMEAR_PX.x, SMEAR_PX.y, moved_px)


func _draw_marks() -> void:
	var p := scr.phase
	if p in [FishingScreen.Phase.READY, FishingScreen.Phase.CHARGE] and not scr.challenge_over():
		_draw_aim_gauge(size)   # where the cast will go, before and while charging
	if _aim_at.is_finite():
		_tag(scr.feel.transform(size) * _aim_at, tr("FISH_AIM_DIST") % roundi(_aim_m))
	# After the fight the bar stays while its end is told, and goes when the
	# bucket takes the screen.
	if p == FishingScreen.Phase.FIGHT or (p == FishingScreen.Phase.RESULT and not scr._hud.is_empty() and not scr._bucket_view.visible):
		_draw_tension_bar(size)
	if scr.word != "" and scr.word_t < WORD_S:
		_draw_word(size)


## One big word for a moment (the strike), on a pearl tag: it pops in past its
## size, stands, and goes.
func _draw_word(size: Vector2) -> void:
	var font := get_theme_default_font()
	var grow := 1.0 + 0.5 * exp(-9.0 * scr.word_t) * cos(22.0 * scr.word_t)
	var alpha := smoothstep(WORD_S, WORD_S - 0.25, scr.word_t)
	var w := font.get_string_size(scr.word, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	marks.draw_set_transform(Vector2(size.x * 0.5, size.y * 0.33), 0.0, Vector2.ONE * grow)
	var tag := UiTheme.chip_box().duplicate() as StyleBoxFlat
	tag.bg_color = Color(UiTheme.PEARL, 0.94 * alpha)
	tag.set_corner_radius_all(22)
	marks.draw_style_box(tag, Rect2(-w * 0.5 - 30.0, -38.0, w + 60.0, 74.0))
	marks.draw_string(font, Vector2(-w * 0.5, 15.0), scr.word, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(UiTheme.INK, alpha))
	marks.draw_set_transform(Vector2.ZERO)


func _draw_fight(size: Vector2) -> void:
	var outcome: String = scr._hud["outcome"]
	var line_gone := outcome == FightSim.OUTCOME_LINE_BREAK or outcome == FightSim.OUTCOME_LEADER_CUT
	var pos := scr._fish_world()
	if not line_gone and scr.phase == FishingScreen.Phase.FIGHT:
		_draw_line(float(scr._hud["strain_ratio"]) > 0.0)
	# Which way it runs: a small arrow at the line's end, so side strain can be read.
	if scr.phase == FishingScreen.Phase.FIGHT and scr._hud["fish_state"] == "run" and not line_gone and not scr._hud["jumping"]:
		var at := WaterView.project(pos, 0.0, size) + Vector2(0.0, -26.0)
		var hd := float(scr._hud["heading"])
		draw_colored_polygon(PackedVector2Array([at + Vector2(hd * 16.0, 0.0), at + Vector2(-hd * 6.0, -9.0), at + Vector2(-hd * 6.0, 9.0)]), Color(1, 1, 1, 0.85))


## The standing place is 3D (Stage3D); the overlay adds the neighbours' lines.
func _draw_stage(size: Vector2) -> void:
	var bridge := scr._water.stage
	bridge.pose(scr._neighbours.people, scr._time)
	var tips := PackedVector2Array()
	var lures := PackedVector2Array()
	for i in mini(scr._neighbours.people.size(), bridge.people_count()):   # none on a boat (R23)
		var p: Dictionary = scr._neighbours.people[i]
		var t := bridge.tip_water(i)
		tips.append(WaterView.project(Vector2(t.x, t.z), t.y, size))
		var fish := bridge.fish_water(i)
		if fish != Vector3.INF:
			lures.append(WaterView.project(Vector2(fish.x, fish.z), fish.y, size))
		else:
			var line := NeighborAnglers.line_at(p)
			lures.append(WaterView.project(bridge.lure_water(i, line.x, line.y), 0.0, size))
	scr._neighbours.draw_lines(self, size, float(scr._env.get("light", 0.6)), tips, lures)


## The terminal tackle at the line's end, at `scale` of its size in hand
## (it shrinks as it flies away).
func _draw_tackle(scale: float) -> void:
	if scr._ctx.is_empty():
		return
	var look := TerminalTackle.look_of(scr._ctx["lure"], not scr._session.needs_baiting(scr._ctx))
	var sway := 0.12 * sin(scr._time * 1.3) + 0.04 * sin(scr._time * 3.7)
	TerminalTackle.draw(self, scr._end_pos, look, size.y / 90.0 * scale, sway, scr._time, TerminalTackle.tint_of(look, float(scr._env.get("light", 1.0))), scr._session.has_wire())


## The float on the water (R12): a red tip over a white body, cut off at the
## waterline, so a dip shows less of it and a take pulls it under.
func _draw_float(at: Vector2, dip: float) -> void:
	var water_y := at.y
	var top := at + Vector2(0.0, -15.0 + dip)
	draw_line(at + Vector2(-9.0, 1.0), at + Vector2(9.0, 1.0), Color(1, 1, 1, 0.35), 1.5, true)   # the meniscus
	if top.y + 5.0 < water_y:
		draw_rect(Rect2(top + Vector2(-3.5, 5.0), Vector2(7.0, minf(water_y - top.y - 5.0, 10.0))), Color(0.96, 0.95, 0.9))
	if top.y < water_y:
		draw_rect(Rect2(top + Vector2(-2.5, 0.0), Vector2(5.0, minf(water_y - top.y, 5.0))), Color(0.95, 0.25, 0.15))


## The line along the Verlet rope; warm-coloured and thicker while straining.
## The line as a thin thread: thicker and clearer near the rod, finer and
## fainter far out (distance), with the odd glint where the sun catches it.
## Warm and thicker while it strains.
func _draw_line(strained: bool) -> void:
	if scr._rope == null:
		return
	# The rope's points smoothed into a curve, so the line hangs in an even
	# arc instead of a chain of straight pieces.
	var pts := smooth_rope(scr._rope.points, LINE_STEPS)
	var n := pts.size() - 1
	var light := float(scr._env.get("light", 0.6))
	var fine := 1.0 / scr.feel.zoom   # the crop must not make a thread a rope
	var base := Color(1.0, 0.86, 0.58) if strained else Color(0.84, 0.91, 1.0).lerp(Color(1.0, 0.82, 0.62), 0.5 * (1.0 - light))
	# A faint wide pass under the line near the rod: the line is close there
	# and catches the light.
	var near := mini(n, n / 3)
	if near > 1:
		var halo := pts.slice(0, near + 1)
		draw_polyline(halo, Color(base, 0.12), 3.6 * fine * (1.4 if strained else 1.0), true)
	for i in n:
		var t := float(i) / n
		var w := lerpf(1.6, 0.6, pow(t, 0.7)) * fine * (1.4 if strained else 1.0)
		var col := base
		col.a = lerpf(0.9, 0.35, pow(t, 0.9))
		var ph := sin(scr._time * 2.7 + float(i) / LINE_STEPS * 1.9)
		if ph > 0.92:
			col = col.lerp(Color(1, 1, 1, 1), (ph - 0.92) / 0.08 * (0.35 + 0.65 * light))
		draw_line(pts[i], pts[i + 1], col, w, true)


## A Catmull-Rom curve through the points, `steps` pieces per span; the
## first and last points are kept.
static func smooth_rope(pts: PackedVector2Array, steps: int) -> PackedVector2Array:
	var n := pts.size()
	if n < 3 or steps < 2:
		return pts
	var out := PackedVector2Array()
	out.resize((n - 1) * steps + 1)
	var k := 0
	for i in n - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		for j in steps:
			var t := float(j) / steps
			var t2 := t * t
			var t3 := t2 * t
			out[k] = 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)
			k += 1
	out[k] = pts[n - 1]
	return out


## While charging: where the lure would land at the current power and aim
## (the skill error is not shown; it is added at release). A dashed course
## on the water from the angler to an apricot target ring, with the distance.
func _draw_aim_marker(size: Vector2) -> void:
	var c := CatchModel.cast(scr._k, scr._ctx["rod"], scr._ctx["lure"], scr._ctx["angler"], scr._ctx["position"], scr.conditions, maxf(FishingScreen.power_at(scr._charge_s), 0.15))
	var d := maxf(float(c["cast_m"]), float(scr._k["WAIT_END_M"]) + 2.0)
	var world := Vector2(-0.3 + tan(scr._aim) * d, FishingScreen.NEAR_DRAW_M + d)
	var centre := WaterView.project(world, 0.0, size)
	# The course: dashes from just in front of the angler out to the target.
	var start := Vector2(-0.3, FishingScreen.NEAR_DRAW_M + 2.0)
	for i in 14:
		var t0 := float(i) / 14.0
		var t1 := t0 + 0.6 / 14.0
		var a := WaterView.project(start.lerp(world, t0), 0.0, size)
		var b := WaterView.project(start.lerp(world, t1), 0.0, size)
		draw_line(a, b, Color(UiTheme.PEARL, 0.75 - 0.35 * t0), lerpf(4.0, 2.0, t0), true)
	var aspect := size.x / maxf(size.y, 1.0)
	var rx := maxf(1.2 / (world.y * aspect * WaterView.FOV) * size.x, 22.0)
	var ry := maxf(WaterView.eye_height() * 1.2 / (world.y * world.y * WaterView.FOV) * size.y, 7.0)
	var pulse := 1.0 + 0.08 * sin(scr._time * 6.0)
	_ellipse(centre, rx * pulse + 2.0, ry * pulse + 1.0, Color(UiTheme.INK, 0.55))
	_ellipse(centre, rx * pulse, ry * pulse, UiTheme.APRICOT)
	_ellipse(centre, rx * 0.45, ry * 0.45, Color(UiTheme.PEARL, 0.8))
	draw_line(centre - Vector2(rx * 0.7, 0), centre + Vector2(rx * 0.7, 0), Color(UiTheme.PEARL, 0.8), 1.5, true)
	draw_line(centre - Vector2(0, ry * 1.6), centre + Vector2(0, ry * 0.6), Color(UiTheme.PEARL, 0.8), 1.5, true)
	_aim_at = centre + Vector2(0.0, -ry - 30.0)
	_aim_m = d


## The aim gauge at the bottom centre: a shallow arc from full left to full
## right with a needle at the current aim and its angle, so the direction is
## readable before the cast (shape and position, not colour alone).
func _draw_aim_gauge(size: Vector2) -> void:
	var r := 220.0
	var span := asin(CastMotion.GAUGE_HALF_W / r)   # half the arc: its ends sit at the aim's limits
	var c := Vector2(CastMotion.GAUGE_CENTRE_X, size.y - 30.0)
	marks.draw_arc(c, r, -PI * 0.5 - span - 0.02, -PI * 0.5 + span + 0.02, 40, Color(UiTheme.INK, 0.3), 26.0, true)
	marks.draw_arc(c, r, -PI * 0.5 - span - 0.015, -PI * 0.5 + span + 0.015, 40, Color(UiTheme.PEARL, 0.95), 22.0, true)
	for i in 9:
		var a := -PI * 0.5 - span + span * 2.0 * float(i) / 8.0
		var half := 7.0 if i % 4 == 0 else 4.0
		marks.draw_line(c + Vector2.from_angle(a) * (r - half), c + Vector2.from_angle(a) * (r + half), UiTheme.INK_SOFT, 2.0, true)
	var share := clampf(scr._aim / CastMotion.AIM_MAX, -1.0, 1.0)
	var at := c + Vector2.from_angle(-PI * 0.5 + span * share) * r
	marks.draw_circle(at, 15.0, UiTheme.APRICOT_EDGE)
	marks.draw_circle(at, 13.0, UiTheme.APRICOT)
	marks.draw_circle(at, 4.0, UiTheme.INK)
	var deg := roundi(rad_to_deg(scr._aim))
	var label := tr("FISH_AIM_STRAIGHT") if deg == 0 else (tr("FISH_AIM_LEFT") if deg < 0 else tr("FISH_AIM_RIGHT")) % absi(deg)
	_tag(c + Vector2(0.0, -r - 40.0), label)


## A short line on a chip (UiTheme.chip), its middle at the given place.
func _tag(middle: Vector2, text: String) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	marks.draw_style_box(UiTheme.chip_box(), Rect2(middle - Vector2(w * 0.5 + 14.0, 17.0), Vector2(w + 28.0, 34.0)))
	marks.draw_string(font, middle + Vector2(-w * 0.5, 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiTheme.INK)


func _ellipse(centre: Vector2, rx: float, ry: float, color: Color) -> void:
	if rx < 0.5 or color.a <= 0.01:
		return
	var points := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		points.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(points, color, 1.2, true)


## Tension against the line's strength. Shape, not colour, tells the danger:
## a tick at the strain threshold, a thick block at the break point, and the
## numbers in kilograms (PRD F8, F18).
func _draw_tension_bar(size: Vector2) -> void:
	var w := minf(size.x * 0.46, 600.0)
	var h := 40.0
	var danger: float = scr.danger()
	var x := (size.x - w) * 0.5 + sin(scr._time * 61.0) * 3.0 * danger   # it trembles near the limit
	var y := 26.0 + cos(scr._time * 53.0) * 2.0 * danger
	var ratio: float = clampf(float(scr._hud["tension_ratio"]), 0.0, 1.0)
	# The card, and on it the track; the shapes carry the meaning.
	var card := UiTheme.panel_box()
	card.bg_color = Color(UiTheme.PEARL, 0.95)
	card.shadow_size = 6
	card.shadow_offset = Vector2(0, 3)
	marks.draw_style_box(card, Rect2(x - 22, y - 22, w + 44, h + 62))
	marks.draw_style_box(_bar(UiTheme.MIST, h, UiTheme.LINE), Rect2(x - 3, y - 3, w + 6, h + 6))
	var fill := UiTheme.SEA_GLASS if ratio < 0.6 else (UiTheme.BUTTER if ratio < 0.8 else UiTheme.CORAL)
	if ratio > 0.0:
		marks.draw_style_box(_bar(fill, h - 4.0, fill.darkened(0.15)), Rect2(x, y, maxf(w * ratio, h), h))
	for i in range(1, 10):
		var tx := x + w * float(i) / 10.0
		marks.draw_line(Vector2(tx, y + h - 8.0), Vector2(tx, y + h), Color(UiTheme.INK, 0.3), 1.5)
	var thr := float(scr._hud["strain_threshold_ratio"])
	marks.draw_line(Vector2(x + w * thr, y - 7), Vector2(x + w * thr, y + h + 7), UiTheme.INK, 3.0)
	marks.draw_rect(Rect2(x + w - 8, y - 8, 8, h + 16), UiTheme.CORAL_INK)
	var drag_ratio: float = clampf(float(scr._hud["drag_set_kg"]) / float(scr._hud["line_strength_kg"]), 0.0, 1.0)
	var nx := x + w * drag_ratio
	marks.draw_colored_polygon(PackedVector2Array([Vector2(nx, y + h + 3), Vector2(nx - 9, y + h + 17), Vector2(nx + 9, y + h + 17)]), UiTheme.APRICOT_EDGE)
	# What each mark is, in words (proof sprint: the panel's realism critics
	# want to see the drag and the break point, not guess them).
	var font := get_theme_default_font()
	var fs := 20
	marks.draw_string(font, Vector2(nx - 60, y + h + 33), tr("FIGHT_MARK_DRAG"), HORIZONTAL_ALIGNMENT_CENTER, 120, fs, UiTheme.INK)
	marks.draw_string(font, Vector2(x + w - 128, y + h + 33), tr("FIGHT_MARK_BREAK"), HORIZONTAL_ALIGNMENT_RIGHT, 128, fs, UiTheme.CORAL_INK)
	if absf(thr - drag_ratio) > 0.15 and thr < 0.8:   # room for its word between the others
		marks.draw_string(font, Vector2(x + w * thr - 60, y + h + 33), tr("FIGHT_MARK_STRAIN"), HORIZONTAL_ALIGNMENT_CENTER, 120, fs, UiTheme.INK_SOFT)
	var strain: float = clampf(float(scr._hud["strain_ratio"]), 0.0, 1.0)
	if strain > 0.0:
		marks.draw_rect(Rect2(x, y - 14, w * strain, 6), UiTheme.CORAL_INK)


static func _bar(fill: Color, h: float, edge: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(2)
	b.set_corner_radius_all(int(h * 0.5))
	b.anti_aliasing = true
	return b
