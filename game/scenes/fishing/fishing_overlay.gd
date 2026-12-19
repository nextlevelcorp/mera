class_name FishingOverlay
extends Control
## The 2D layer over the 3D fishing scene: the line, lure, aim marker, water
## rings, splashes, gulls, the fish near the surface and on the line, the
## neighbours' lines and the tension bar (the cast power is on the Cast dial, Instrument). It reads the
## fishing screen's state and never changes a rule or a simulation; the two
## exceptions are view-only poses it hands to the 3D scene each frame (the
## bridge's neighbours and the angler's rig). Split from fishing_screen.gd
## on 2026-11-17 (roadmap R1) without changing what is drawn.

const LINE_STEPS := 4          ## curve pieces between two of the rope's points

var scr: FishingScreen


func _init(screen: FishingScreen) -> void:
	scr = screen
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match scr.phase:
		FishingScreen.Phase.READY, FishingScreen.Phase.CHARGE:
			_draw_line(false)
			_draw_tackle(1.0)   # what hangs from the tip, by rig and bait (2026-11-21)
			if scr.phase == FishingScreen.Phase.CHARGE:
				_draw_aim_marker(size)
			if not scr.challenge_over():
				_draw_aim_gauge(size)   # where the cast will go, before and while charging
		FishingScreen.Phase.FLIGHT:
			_draw_line(false)
			_draw_tackle(lerpf(1.0, 0.15, clampf(scr._flight_s / maxf(scr._flight_total_s, 0.01) * 3.0, 0.0, 1.0)))
		FishingScreen.Phase.WAIT:
			_draw_line(false)
			if scr.is_float():
				_draw_float(scr._end_pos, scr.float_dip)
			else:
				draw_circle(scr._end_pos, 3.0, Color(0.95, 0.75, 0.3))
		FishingScreen.Phase.FIGHT, FishingScreen.Phase.RESULT:
			if scr._lifted() or scr._landing_now():
				_draw_line(false)
			elif not scr._hud.is_empty():
				_draw_fight(size)
		FishingScreen.Phase.LIFT:
			_draw_line(false)
	for p: Dictionary in scr._fx.particles:
		draw_circle(p["pos"], p["size"], Color(0.92, 0.96, 1.0, 0.85 * float(p["life"]) / float(p["max_life"])))
	if scr._water.stage != null:
		_draw_stage(size)
	scr._water.rig3d.pose(scr._rig, scr._rod.points(), size)
	if scr.phase == FishingScreen.Phase.FIGHT or (scr.phase == FishingScreen.Phase.RESULT and not scr._hud.is_empty()):
		_draw_tension_bar(size)


func _draw_fight(size: Vector2) -> void:
	var outcome: String = scr._hud["outcome"]
	var line_gone := outcome == FightSim.OUTCOME_LINE_BREAK or outcome == FightSim.OUTCOME_LEADER_CUT
	var pos := scr._fish_world()
	if not line_gone and scr.phase == FishingScreen.Phase.FIGHT:
		_draw_line(float(scr._hud["strain_ratio"]) > 0.0)
	# Which way it runs: a small arrow at the line's end, so side strain can be read.
	if scr.phase == FishingScreen.Phase.FIGHT and scr._hud["fish_state"] == "run" and not line_gone:
		var at := WaterView.project(pos, 0.0, size) + Vector2(0.0, -26.0)
		var hd := float(scr._hud["heading"])
		draw_colored_polygon(PackedVector2Array([at + Vector2(hd * 16.0, 0.0), at + Vector2(-hd * 6.0, -9.0), at + Vector2(-hd * 6.0, 9.0)]), Color(1, 1, 1, 0.85))


## The standing place is 3D (Stage3D); the overlay adds the neighbours' lines
## and the fish they lift.
func _draw_stage(size: Vector2) -> void:
	var bridge := scr._water.stage
	bridge.pose(scr._neighbours.people, scr._time)
	var tips := PackedVector2Array()
	var lures := PackedVector2Array()
	for i in mini(scr._neighbours.people.size(), bridge.people_at.size()):   # none on a boat (R23)
		var p: Dictionary = scr._neighbours.people[i]
		var t := bridge.tip_water(i)
		tips.append(WaterView.project(Vector2(t.x, t.z), t.y, size))
		lures.append(WaterView.project(bridge.lure_water(i, float(p["cast_m"]), float(p["side"])), 0.0, size))
	scr._neighbours.draw_lines(self, size, float(scr._env.get("light", 0.6)), tips, lures)


## The terminal tackle at the line's end, at `scale` of its size in hand
## (it shrinks as it flies away).
func _draw_tackle(scale: float) -> void:
	if scr._ctx.is_empty():
		return
	var look := TerminalTackle.look_of(scr._ctx["lure"], scr._session.float_bait, not scr._session.needs_baiting(scr._ctx))
	var sway := 0.12 * sin(scr._time * 1.3) + 0.04 * sin(scr._time * 3.7)
	TerminalTackle.draw(self, scr._end_pos, look, size.y / 90.0 * scale, sway, scr._time)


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
	var base := Color(1.0, 0.86, 0.58) if strained else Color(0.84, 0.91, 1.0).lerp(Color(1.0, 0.82, 0.62), 0.5 * (1.0 - light))
	# A faint wide pass under the line near the rod: the line is close there
	# and catches the light.
	var near := mini(n, n / 3)
	if near > 1:
		var halo := pts.slice(0, near + 1)
		draw_polyline(halo, Color(base, 0.12), 3.6 * (1.4 if strained else 1.0), true)
	for i in n:
		var t := float(i) / n
		var w := lerpf(1.6, 0.6, pow(t, 0.7)) * (1.4 if strained else 1.0)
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
## on the water from the angler to a brass target ring, with the distance.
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
		draw_line(a, b, Color(UiTheme.ROPE, 0.75 - 0.35 * t0), lerpf(4.0, 2.0, t0), true)
	var aspect := size.x / maxf(size.y, 1.0)
	var rx := maxf(1.2 / (world.y * aspect * WaterView.FOV) * size.x, 22.0)
	var ry := maxf(WaterView.CAM_HEIGHT * 1.2 / (world.y * world.y * WaterView.FOV) * size.y, 7.0)
	var pulse := 1.0 + 0.08 * sin(scr._time * 6.0)
	_ellipse(centre, rx * pulse + 2.0, ry * pulse + 1.0, Color(0, 0, 0, 0.45))
	_ellipse(centre, rx * pulse, ry * pulse, UiTheme.BRASS)
	_ellipse(centre, rx * 0.45, ry * 0.45, Color(UiTheme.ROPE, 0.8))
	draw_line(centre - Vector2(rx * 0.7, 0), centre + Vector2(rx * 0.7, 0), Color(UiTheme.ROPE, 0.8), 1.5, true)
	draw_line(centre - Vector2(0, ry * 1.6), centre + Vector2(0, ry * 0.6), Color(UiTheme.ROPE, 0.8), 1.5, true)
	var font := get_theme_default_font()
	var text := tr("FISH_AIM_DIST") % roundi(d)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var at := centre + Vector2(-w * 0.5, -ry - 14.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiTheme.ROPE)


## The aim gauge at the bottom centre: a shallow arc from full left to full
## right with a needle at the current aim and its angle, so the direction is
## readable before the cast (shape and position, not colour alone).
func _draw_aim_gauge(size: Vector2) -> void:
	var r := 220.0
	var span := asin(CastMotion.GAUGE_HALF_W / r)   # half the arc: its ends sit at the aim's limits
	var c := Vector2(CastMotion.GAUGE_CENTRE_X, size.y - 30.0)
	draw_arc(c, r, -PI * 0.5 - span, -PI * 0.5 + span, 40, Color(0, 0, 0, 0.45), 10.0, true)
	draw_arc(c, r, -PI * 0.5 - span, -PI * 0.5 + span, 40, Color(UiTheme.SEA_MID, 0.9), 6.0, true)
	for i in 9:
		var a := -PI * 0.5 - span + span * 2.0 * float(i) / 8.0
		var long := i % 4 == 0
		draw_line(c + Vector2.from_angle(a) * (r - (12.0 if long else 7.0)), c + Vector2.from_angle(a) * (r + 3.0), Color(UiTheme.ROPE, 0.8 if long else 0.5), 2.0, true)
	var share := clampf(scr._aim / CastMotion.AIM_MAX, -1.0, 1.0)
	var na := -PI * 0.5 + span * share
	var tip := c + Vector2.from_angle(na) * (r + 8.0)
	draw_line(c + Vector2.from_angle(na) * (r - 26.0), tip, Color(0, 0, 0, 0.5), 7.0, true)
	draw_line(c + Vector2.from_angle(na) * (r - 26.0), tip, UiTheme.BRASS, 4.0, true)
	draw_circle(tip, 6.0, UiTheme.BRASS)
	var font := get_theme_default_font()
	var deg := roundi(rad_to_deg(scr._aim))
	var label := tr("FISH_AIM_STRAIGHT") if deg == 0 else (tr("FISH_AIM_LEFT") if deg < 0 else tr("FISH_AIM_RIGHT")) % absi(deg)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var at := c + Vector2(-w * 0.5, -r - 18.0)
	draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.85))
	draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiTheme.ROPE)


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
	var x := (size.x - w) * 0.5
	var y := 26.0
	var ratio: float = clampf(float(scr._hud["tension_ratio"]), 0.0, 1.0)
	# A smoked-glass track like the instruments (Tide Instruments); the shapes
	# that carry the meaning are unchanged.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(UiTheme.SEA_DEEP, 0.85)
	track.border_color = Color(UiTheme.BRASS, 0.5)
	track.set_border_width_all(2)
	track.set_corner_radius_all(int(h * 0.5))
	track.shadow_color = Color(0, 0, 0, 0.35)
	track.shadow_size = 6
	track.anti_aliasing = true
	draw_style_box(track, Rect2(x - 4, y - 4, w + 8, h + 8))
	var fill := Color("6fb7a0") if ratio < 0.6 else (UiTheme.BRASS if ratio < 0.8 else UiTheme.SIGNAL)
	if ratio > 0.0:
		var bar := StyleBoxFlat.new()
		bar.bg_color = fill
		bar.set_corner_radius_all(int(h * 0.5) - 2)
		bar.anti_aliasing = true
		draw_style_box(bar, Rect2(x, y, maxf(w * ratio, h), h))
	for i in range(1, 10):
		var tx := x + w * float(i) / 10.0
		draw_line(Vector2(tx, y + h - 8.0), Vector2(tx, y + h), Color(UiTheme.ROPE, 0.35), 1.5)
	var thr := float(scr._hud["strain_threshold_ratio"])
	draw_line(Vector2(x + w * thr, y - 8), Vector2(x + w * thr, y + h + 8), UiTheme.ROPE, 3.0)
	draw_rect(Rect2(x + w - 8, y - 8, 8, h + 16), UiTheme.SIGNAL)
	var drag_ratio: float = clampf(float(scr._hud["drag_set_kg"]) / float(scr._hud["line_strength_kg"]), 0.0, 1.0)
	var nx := x + w * drag_ratio
	draw_colored_polygon(PackedVector2Array([Vector2(nx, y + h + 3), Vector2(nx - 9, y + h + 18), Vector2(nx + 9, y + h + 18)]), UiTheme.BRASS)
	# What each mark is, in words (proof sprint: the panel's realism critics
	# want to see the drag and the break point, not guess them).
	var font := get_theme_default_font()
	var fs := 18
	draw_string(font, Vector2(nx - 60, y + h + 34), tr("FIGHT_MARK_DRAG"), HORIZONTAL_ALIGNMENT_CENTER, 120, fs, UiTheme.BRASS)
	draw_string(font, Vector2(x + w - 128, y + h + 34), tr("FIGHT_MARK_BREAK"), HORIZONTAL_ALIGNMENT_RIGHT, 128, fs, UiTheme.SIGNAL)
	if absf(thr - drag_ratio) > 0.15 and thr < 0.8:   # room for its word between the others
		draw_string(font, Vector2(x + w * thr - 60, y + h + 34), tr("FIGHT_MARK_STRAIN"), HORIZONTAL_ALIGNMENT_CENTER, 120, fs, UiTheme.ROPE)
	var strain: float = clampf(float(scr._hud["strain_ratio"]), 0.0, 1.0)
	if strain > 0.0:
		draw_rect(Rect2(x, y - 14, w * strain, 6), UiTheme.SIGNAL)
