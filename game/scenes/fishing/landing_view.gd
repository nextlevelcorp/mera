class_name LandingView
extends Control
## The landing, close up (owner's play notes, 2026-11-21: "landing the fish
## is poor; make it realistic"). When the fish reaches the foot of the wall
## the camera goes to it (CloseShot, 2026-12-23): it hangs on the line over
## the real sea, swinging and kicking, as the angler reels it up the
## lift_height_m of the wall; on a beach it is drawn head first up the wet
## sand. At the top it is swung over the rail; if the line parts or the hook
## comes out it falls back. This holds the landing's state, set by the fishing
## screen each frame (no rules here), and draws what lies over the picture:
## the line, the water running off the fish and a ruler for the height. It
## lets every touch through to the controls above it.

const FALL_S := 0.9   ## a lost fish falls back into the water
const OVER_S := 0.9   ## a landed fish is swung over the rail and laid down
const DROPS := 12

var shot: CloseShot        ## the camera and the fish; null in tests
var lift := 0.0            ## 0 at the water, 1 at the rail
var height_m := 5.0
var kicking := false
var swing := 0.0           ## the pendulum angle of the fish on the line (rad)
var beach := false
var net := false           ## a net takes the weight (a named big fish)
var tension_share := 0.0   ## line tension / line strength
var flap := FishFlap.new(0.3, 0.5)   ## how the fish fights out of the water
var burst_t := INF         ## seconds since its last flip threw water off
var _t := 0.0
var _end := ""             ## "", "over" (landed) or "fall" (lost)
var _end_t := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## edge: the position's stage ("bridge", "quay", "boat", "beach" or "rocks");
## thrash: n(surface_thrash), how hard this species kicks on the line.
func open(species: String, fish_cm: float, lift_height_m: float, edge: String, thrash: float) -> void:
	flap = FishFlap.new(fish_cm / 100.0, thrash, int(fish_cm * 10.0))
	burst_t = INF
	height_m = lift_height_m
	beach = edge == "beach"
	lift = 0.0
	_t = 0.0
	_end = ""
	_end_t = 0.0
	visible = true
	if shot != null:
		shot.set_fish(species, fish_cm)


## The landing ended: "over" swings it over the rail, "fall" drops it back.
func finish(how: String) -> void:
	if not visible or _end != "":
		return
	_end = how
	_end_t = 0.0


func ended() -> bool:
	return _end != ""


func end() -> String:
	return _end


func end_t() -> float:
	return _end_t


func clock() -> float:
	return _t


func is_done() -> bool:
	return _end != "" and _end_t >= (OVER_S if _end == "over" else FALL_S)


## Moved on by the fishing screen's frame, so the tests see the same timing.
func advance(delta: float) -> void:
	if not visible:
		return
	_t += delta
	flap.step(delta, kicking or _end == "fall", beach)
	burst_t += delta
	if _end != "":
		_end_t += delta
		if is_done():
			visible = false
	queue_redraw()


func _draw() -> void:
	if shot == null or shot.water == null or shot.share < 0.2:
		return
	var cam := shot.water.camera
	var fade := smoothstep(0.2, 0.7, shot.share)
	if _end != "fall":
		draw_shot_line(self, cam, shot.mouth, shot.pull, fade, tension_share)
	if not beach:
		_draw_drops(cam, fade)
	if _end == "":
		_draw_ruler(fade)


## The line leaving the fish's mouth, out of the picture; warm when close to
## its strength.
static func draw_shot_line(ci: CanvasItem, cam: Camera3D, from: Vector3, along: Vector3, fade: float, tension: float) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var p := from + along * 0.35 * i
		if cam.is_position_behind(p):
			break
		pts.append(cam.unproject_position(p))
	if pts.size() < 2:
		return
	var tight := smoothstep(0.7, 1.0, tension)
	ci.draw_polyline(pts, Color(0.05, 0.1, 0.14, 0.25 * fade), 4.0, true)
	ci.draw_polyline(pts, Color(0.95, 0.97, 1.0).lerp(Color(1.0, 0.5, 0.38), tight) * Color(1, 1, 1, 0.9 * fade), 2.0, true)


## Water running off the tail, and thrown off as it kicks.
func _draw_drops(cam: Camera3D, fade: float) -> void:
	for i in DROPS:
		# Most of it is thrown off by the last flip, the rest runs off the tail.
		var thrown := i % 4 != 0
		var u := burst_t / 0.55 - 0.15 * fposmod(float(i) * 0.381966, 1.0) if thrown else fposmod(_t * 0.9 + float(i) * 0.381966, 1.0)
		if u < 0.0 or u >= 1.0:
			continue
		var turn := float(i) * 2.4
		var out := Vector3(cos(turn), 0.25, sin(turn)) * u * (0.55 if thrown else 0.03)
		var start := shot.mouth.lerp(shot.tail, 0.98 if not thrown else 0.5 + 0.5 * fposmod(float(i) * 0.618, 1.0))
		var at := start + out + Vector3.DOWN * u * u * 1.1
		if at.y < 0.0 or cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		var long := Vector2(0.0, 2.0 + 14.0 * u)
		draw_line(p, p + long, Color(0.93, 0.98, 1.0, 0.75 * (1.0 - u) * fade), 2.5, true)


## How far it still has to come: a ruled scale with a mark that rises.
func _draw_ruler(fade: float) -> void:
	var s := size
	var x := s.x * 0.5 - minf(s.x * 0.22, 300.0)
	var top := s.y * 0.30
	var foot := s.y * 0.80
	var body := Rect2(x - 10.0, top - 14.0, 20.0, foot - top + 28.0)
	var box := UiTheme.chip_box(Color(UiTheme.PEARL, 0.86 * fade))
	draw_style_box(box, body)
	var metres := maxi(roundi(height_m), 1)
	for i in metres + 1:
		var y := lerpf(foot, top, float(i) / metres)
		draw_line(Vector2(x - 6.0, y), Vector2(x + 6.0, y), Color(UiTheme.INK_SOFT, 0.7 * fade), 2.0)
	var at := lerpf(foot, top, lift)
	draw_line(Vector2(x, foot), Vector2(x, at), Color(UiTheme.APRICOT_EDGE, fade), 4.0)
	draw_circle(Vector2(x, at), 9.0, Color(UiTheme.PEARL, fade))
	draw_circle(Vector2(x, at), 6.5, Color(UiTheme.APRICOT_EDGE, fade))
	var font := get_theme_default_font()
	var text := tr("FISH_AIM_DIST") % ceili(height_m * (1.0 - lift))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_style_box(box, Rect2(x - 32.0 - w, at - 19.0, w + 18.0, 38.0))
	draw_string(font, Vector2(x - 23.0 - w, at + 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(UiTheme.INK, fade))
