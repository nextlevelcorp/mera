class_name BoatView
extends WaterColumn
## The picture of the angler's year (2026-12-24): the player's own figure in
## a rowing boat (baked by tools/boat), the water under it with the place's
## bottom and fish (BoatWater), the bait on its line, and above a fish that
## turns away the reason as a small picture. In a fight the hooked fish comes
## up on the bent rod, and into the boat. A touch on the water says how deep
## the bait should go. Draws what the rules say; holds none.

signal lowered(metres: float)

const PICTURE := "res://assets/boat/rowing_boat.webp"
const FRAME_W := 400.0                                 ## the boat's picture on a 720-high screen
const WATERLINE := 0.8156                              ## on the picture (printed by the bake)
const HAND := Vector2(0.5128, 0.4002)                  ## the front hand
const HAND_BACK := Vector2(0.4692, 0.4853)
const ROD := 164.0

var sea: BoatWater
var fight := {}              ## FightController.hud() while a fish is on, else empty
var hooked := {}             ## {species_id, depth_m, start_m} of the fish on
var landed_s := -1.0         ## since the fish came into the boat
var _bend := 0.0
var _named: Array[Dictionary] = []   ## the fish to name in this frame
var _boat := preload(PICTURE)


func _init() -> void:
	surface = 0.30
	mouse_filter = Control.MOUSE_FILTER_STOP


func show_sea(of: BoatWater) -> void:
	sea = of
	slot = sea.slot
	bottom = String(sea.position["bottom_type"])
	depth_m = sea.deep_m


## The middle of the water that is not under the panel: the line hangs there.
func middle() -> float:
	return (size.x - right) * 0.5


func at_depth(metres: float) -> float:
	return depth_y(metres, depth_m, size.y, surface)


## How deep a point of the picture is.
func depth_at(y: float) -> float:
	var share := clampf((y / size.y - surface) / (0.90 - surface), 0.0, 1.0)
	return depth_m * pow(share, 1.0 / DEEP_CURVE)


func _gui_input(event: InputEvent) -> void:
	var held: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if held or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if event.position.y > size.y * surface:
			lowered.emit(depth_at(event.position.y))


func _process(delta: float) -> void:
	_t += delta
	var pull := 0.0
	if not fight.is_empty():
		pull = clampf(0.25 + float(fight["tension_ratio"]), 0.0, 1.0)
	elif sea != null and sea.phase == BoatWater.TAKE:
		pull = 0.45 + 0.25 * sin(_t * 26.0)
	_bend = lerpf(_bend, pull, 1.0 - exp(-14.0 * delta))
	if landed_s >= 0.0:
		landed_s += delta
	queue_redraw()


func _place() -> Rect2:
	var w := FRAME_W * size.y / 720.0
	var h := w * 0.5
	var tip := HAND * Vector2(w, h) + Vector2(ROD, -ROD) * 0.7071 * size.y / 720.0
	return Rect2(middle() - tip.x, size.y * surface - h * WATERLINE + sin(_t * 0.9) * 3.0, w, h)


## The rod's end: high at rest, pulled down and in as it bends.
func tip() -> Vector2:
	var r := _place()
	var k := size.y / 720.0
	var hand := r.position + HAND * r.size
	return hand + Vector2(0.7071, -0.7071) * ROD * k + Vector2(-0.10, 0.52) * ROD * k * _bend


func _afloat() -> void:
	_far_shore()
	if sea == null:
		return
	var r := _place()
	var tint := Color.WHITE if slot == "day" else (Color(0.62, 0.68, 0.86) if slot == "night" else Color(1.0, 0.92, 0.86))
	draw_texture_rect(_boat, r, false, tint)
	var hand := r.position + HAND * r.size
	var back := r.position + HAND_BACK * r.size
	var end := tip()
	var mid := hand + (hand - back).normalized() * ROD * 0.55 * size.y / 720.0
	var last := back - (hand - back) * 0.9
	var pts := PackedVector2Array([last, back, hand])
	for i in range(1, 15):
		var u := i / 14.0
		pts.append(hand.lerp(mid, u).lerp(mid.lerp(end, u), u))
	var dark := Color("2c3440") * tint
	dark.a = 1.0
	for i in pts.size() - 1:
		draw_line(pts[i], pts[i + 1], dark, lerpf(5.0, 1.6, float(i) / pts.size()), true)
	draw_circle(back.lerp(hand, 0.55) + Vector2(5, 7), 8.0, Color("8a939c") * tint)
	draw_circle(back.lerp(hand, 0.55) + Vector2(5, 7), 4.0, dark)
	# The fists again, over the rod they hold.
	for p: Vector2 in [HAND, HAND_BACK]:
		var part := Rect2(p - Vector2(0.013, 0.030), Vector2(0.026, 0.056))
		draw_texture_rect_region(_boat, Rect2(r.position + part.position * r.size, part.size * r.size), Rect2(part.position * _boat.get_size(), part.size * _boat.get_size()), tint)


func _life() -> void:
	if sea == null:
		return
	var hull := _place()
	for i in 3:
		_box(Rect2(hull.position.x + 40.0 + 22.0 * i, size.y * surface, hull.size.x - 80.0 - 44.0 * i, 16.0 + 9.0 * i), Color(LIGHT[slot][3], 0.13), 14.0)
	for f: Dictionary in sea.fish:
		if String(f["state"]) in ["swim", "leave"]:
			_swimmer(f)
	_tackle()
	for f: Dictionary in sea.fish:
		if not String(f["state"]) in ["swim", "leave"] and in_water(f):
			_swimmer(f)
	_words()


## False for the fish on the line: _fight draws it, until it is in the boat.
func in_water(f: Dictionary) -> bool:
	return sea.phase != BoatWater.HOOKED or f != sea.taker


func _length(species_id: String) -> float:
	return clampf(24.0 * sqrt(float(sea.species(species_id)["length_max_cm"])), 66.0, 168.0) * size.y / 720.0


## Where a fish of the rules is in the picture; its head is towards `dir`.
func _spot_of(f: Dictionary) -> Vector2:
	var i := hash(f["home"]) % 97
	var free := size.x - right
	return Vector2(middle() + float(f["x"]) * free / BoatWater.WIDE_M, at_depth(f["y"]) + sin(_t * 0.8 + i) * 3.0)


func _swimmer(f: Dictionary) -> void:
	var px := _length(f["species_id"])
	var at := _spot_of(f)
	var dir := float(f["dir"])
	var i := hash(f["home"]) % 97
	if String(f["state"]) in ["come", "look", "take"]:
		dir = -signf(float(f["x"]))
		at.x -= dir * px * (0.5 if f["state"] == "take" else 0.35)   # its mouth is what comes near
	var beat := 6.5 if f["state"] in ["come", "leave"] else 3.2
	var its: bool = f["species_id"] == sea.lesson["species_id"]
	var tint := Color(1, 1, 1, 1.0 if its or f["state"] != "swim" else 0.78)
	if slot == "night":
		tint = Color(0.78, 0.84, 0.95, tint.a)
	tint.a *= clampf((sea.time_s - float(f["at"])) * 2.5, 0.0, 1.0)
	_draw_fish(f["species_id"], at, Vector2(dir, 0.0), px, beat, i, tint)
	if its or f["state"] != "swim":
		_named.append({"at": at, "px": px, "its": its, "fish": f, "alpha": tint.a})


## Names and reasons over all the fish: the month's fish once, the one nearest
## the bait, and every fish that came to look.
func _words() -> void:
	_named.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(float(a["fish"]["x"])) < absf(float(b["fish"]["x"])))
	var said := false
	var taken: Array[Rect2] = []
	for n: Dictionary in _named:
		var f: Dictionary = n["fish"]
		var at: Vector2 = n["at"]
		if f["state"] != "swim" or (n["its"] and not said):
			var spot := at + Vector2(0.0, float(n["px"]) * 0.21 + 14.0)
			while taken.any(func(r: Rect2) -> bool: return r.has_point(spot)):
				spot.y += 27.0
			taken.append(Rect2(spot - Vector2(110, 26), Vector2(220, 52)))
			_tag(spot, tr(sea.species(f["species_id"])["name_key"]), UiTheme.APRICOT if n["its"] else UiTheme.PEARL, 0.93 * float(n["alpha"]))
			said = said or bool(n["its"])
		if String(f["reason"]) != "":
			_reason(at - Vector2(0.0, float(n["px"]) * 0.24 + 44.0), f["reason"])
	_named.clear()


func _draw_fish(species_id: String, at: Vector2, ahead: Vector2, px: float, beat: float, i: int, tint: Color) -> void:
	var spine := PackedVector2Array()
	var side := ahead.orthogonal()
	for k in 10:
		var u := k / 9.0
		spine.append(at + ahead * (0.5 - u) * px + side * sin(_t * beat + i - u * 4.5) * px * 0.04 * u * u)
	FishPicture.draw_bent(self, FishPicture.held_by(self, species_id), spine, px, ahead.x < 0.0, tint)


## Why it turned away: the hour, the bait, or the bait's size, crossed out.
func _reason(at: Vector2, why: String) -> void:
	at.x = clampf(at.x, 60.0, size.x - right - 60.0)
	at.y = maxf(at.y, size.y * surface + 34.0)
	var r := Rect2(at - Vector2(44, 31), Vector2(88, 62))
	draw_colored_polygon([Vector2(at.x - 9, r.end.y - 1), Vector2(at.x + 9, r.end.y - 1), Vector2(at.x, r.end.y + 13)], UiTheme.PEARL)
	_box(r, UiTheme.PEARL, 16.0)
	var inner := r.grow(-9.0)
	if why == "hour":
		TimeBar.draw_sky(self, inner, slot)
	else:
		TackleArt.draw_item(self, sea.option["item_id"], inner.grow_individual(0, 0, 0, -8.0 if why == "size" else 0.0))
	if why == "size":   # too long or too short: the bait between two marks
		var y := inner.end.y - 3.0
		draw_line(Vector2(inner.position.x + 6, y), Vector2(inner.end.x - 6, y), UiTheme.CORAL_INK, 2.5, true)
		for x: float in [inner.position.x + 6, inner.end.x - 6]:
			draw_line(Vector2(x, y - 6), Vector2(x, y + 6), UiTheme.CORAL_INK, 2.5, true)
	else:
		draw_line(inner.position, inner.end, UiTheme.CORAL_INK, 4.0, true)


## The line and what is on it.
func _tackle() -> void:
	var from := tip()
	if not fight.is_empty() or landed_s >= 0.0:
		_fight(from)
		return
	if sea.option.is_empty():
		return
	var tug := 6.0 * sin(_t * 30.0) if sea.phase == BoatWater.TAKE else 0.0
	var end := Vector2(middle() + sin(_t * 0.7) * 3.0, at_depth(sea.bait_m) + tug)
	if sea.bait_m < 0.05:
		end = from + Vector2(0.0, 60.0)
	draw_line(from, end, Color(1, 1, 1, 0.85), 1.6, true)
	_bait(end)
	if absf(sea.bait_m - sea.want_m) > 0.05:
		var y := at_depth(sea.want_m)
		draw_dashed_line(Vector2(middle() - 90.0, y), Vector2(middle() + 90.0, y), Color(1, 1, 1, 0.7), 2.0, 10.0)
	# How deep it hangs now, on the scale at the edge.
	var mark := Vector2(size.x - right - 6.0, at_depth(sea.bait_m))
	draw_dashed_line(end, mark - Vector2(76.0, 0.0), Color(1, 1, 1, 0.28), 1.5, 8.0)
	_box(Rect2(mark - Vector2(76.0, 15.0), Vector2(66.0, 30.0)), UiTheme.PEARL, 9.0)
	draw_colored_polygon([mark, mark + Vector2(-11.0, -9.0), mark + Vector2(-11.0, 9.0)], UiTheme.PEARL)
	draw_string(ThemeDB.fallback_font, mark + Vector2(-76.0, 6.5), "%d m" % roundi(sea.bait_m), HORIZONTAL_ALIGNMENT_CENTER, 66.0, 18, UiTheme.INK)


## The bait hanging from the line's end: a sabiki as its flies up the line
## and the lead under them.
func _bait(end: Vector2) -> void:
	var id := String(sea.option["item_id"])
	var swing := 0.12 * sin(_t * 1.7)
	if TackleArt.FLY.has(id):
		var lead: Vector2 = TackleArt.FRAME["lead"]
		TackleArt.draw(self, end, "lead", 26.0 / lead.x, PI * 0.5)
		for i in 3:
			var at := end - Vector2(0.0, 14.0 + 30.0 * i)
			var out := at + Vector2(16.0 if i % 2 == 0 else -16.0, 8.0)
			draw_line(at, out, Color(1, 1, 1, 0.8), 1.2, true)
			TackleArt.draw(self, out, TackleArt.FLY[id], 30.0 / float((TackleArt.FRAME[TackleArt.FLY[id]] as Vector2).x), PI * (0.25 if i % 2 == 0 else 0.75) + swing, i % 2 == 1)
	elif TackleArt.FRAME.has(id):
		TackleArt.draw(self, end, id, 62.0 / float((TackleArt.FRAME[id] as Vector2).x), PI * 0.40 + swing)
	else:
		TackleArt.draw_item(self, id, Rect2(end - Vector2(38, 14), Vector2(76, 40)))


## A far shore in the haze and two clouds, so the sky is not empty. Made up:
## it is no view of the place.
func _far_shore() -> void:
	var light: Array = LIGHT[slot]
	var foot := size.y * surface
	var rng := FastNoiseLite.new()
	rng.seed = hash(sea.lesson["spot_id"]) if sea != null else 1
	rng.frequency = 0.004
	for layer in 2:
		var pts := PackedVector2Array([Vector2(0.0, foot + 10.0)])
		for i in 41:
			var x := size.x * i / 40.0
			pts.append(Vector2(x, foot - 14.0 - 30.0 * (1 - layer) - 34.0 * absf(rng.get_noise_2d(x * (1.0 + layer * 0.8), layer * 500.0))))
		pts.append(Vector2(size.x, foot + 10.0))
		draw_colored_polygon(pts, (light[1] as Color).lerp(light[3], 0.14 + 0.12 * layer))
	for i in 2:
		var at := Vector2(fposmod(size.x * (0.18 + 0.5 * i) + _t * 3.0, size.x + 260.0) - 130.0, foot * (0.24 + 0.2 * i))
		var c := Color((light[1] as Color).lightened(0.35), 0.6 if slot != "night" else 0.16)
		_box(Rect2(at - Vector2(80, 10), Vector2(160, 20)), c, 10.0)
		_box(Rect2(at - Vector2(44, 24), Vector2(84, 24)), c, 12.0)


## The fish on the line: as deep as the line is out, running sideways,
## jumping, and at the end up into the boat.
func _fight(from: Vector2) -> void:
	var id := String(hooked["species_id"])
	var px := _length(id) * 1.15
	var out := 0.0 if fight.is_empty() else clampf(float(fight["distance_m"]) / float(hooked["start_m"]), 0.0, 1.15)
	var at := Vector2(from.x, lerpf(size.y * surface + 14.0, at_depth(hooked["depth_m"]), out))
	var ahead := Vector2(0.0, -1.0)
	var beat := 9.0
	if landed_s >= 0.0:
		var u := smoothstep(0.0, 0.7, landed_s)
		var bucket := _place().position + Vector2(0.21, 0.56) * _place().size
		at = (from + Vector2(0.0, 60.0)).lerp(bucket, u) - Vector2(0.0, sin(PI * u) * 50.0)
		px *= lerpf(1.0, 0.55, u)
		if landed_s > 0.75:
			return
	elif bool(fight["in_landing"]):
		at = Vector2(from.x, lerpf(size.y * surface + px * 0.4, from.y + 44.0 + px * 0.5, float(fight["lift"])))
		ahead = Vector2(0.0, -1.0).rotated(0.28 * sin(_t * (24.0 if fight["kicking"] else 5.0)))
		beat = 24.0 if fight["kicking"] else 4.0
	else:
		at.x += float(fight["side_m"]) * 60.0 + sin(_t * 1.3) * 12.0
		at.x = clampf(at.x, px, size.x - right - px)
		if fight["fish_state"] == "run":
			ahead = Vector2(float(fight["heading"]), 0.55 if fight["diving"] else 0.2).normalized()
		else:
			ahead = (Vector2(from.x - at.x, -80.0)).normalized()
		if fight["shaking"]:
			ahead = ahead.rotated(0.45 * sin(_t * 28.0))
		if fight["jumping"]:
			var u := 1.0 - float(fight["jump_left_s"]) / float(Db.constants()["JUMP_S"])
			at.y = size.y * surface - sin(PI * u) * 70.0
			ahead = Vector2(float(fight["heading"]), -0.9 + 1.8 * u).normalized()
	var mouth := at + ahead * px * 0.47
	draw_line(from, mouth, Color(1, 1, 1, 0.9), 1.8, true)
	_draw_fish(id, at, ahead, px, beat, 0, Color.WHITE if slot != "night" else Color(0.82, 0.88, 0.98))
