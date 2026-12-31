class_name CastCard
extends Button
## The card beside the water while a bait waits (2026-12-24): the fish that
## is about here now, and whether the hour, the bait and the depth are right
## for it (CastCheck). The bait moves in the strip of water as it sinks and
## as the reel turns, so the player sees it come into the fish's layer. One
## line says what to do next. A tap folds it away until the next tap.

const OPEN := Vector2(236, 358)
const FOLDED := Vector2(104, 60)

static var folded := false   ## for this session; the save has no field for it

var check := {}              ## CastCheck.pick
var where := ""              ## CastCheck.fished
var _ctx := {}
var _sp := {}
var _depth_m := 0.0
var _water_m := 1.0
var _drawn_m := -1.0
var _reel := 0.0
var _layer := Vector2(INF, 0.0)   ## from where to where the bait is right (m)


func _init() -> void:
	pressed.connect(func() -> void:
		folded = not folded
		_fit())
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	anchor_left = 1.0
	anchor_right = 1.0
	offset_right = -16.0
	offset_top = 118.0
	_fit()


## A new cast: ctx is the wait's context.
func set_cast(ctx: Dictionary, save: Dictionary) -> void:
	_ctx = ctx
	check = CastCheck.pick(Db.database(), Db.constants(), ctx, save, func(o: Dictionary) -> bool: return Db.opens_at(save, o["rig"], o["item_id"]) > 0)
	_sp = Db.record("species", check["species_id"]) if not check.is_empty() else {}
	where = ""
	_drawn_m = -1.0
	queue_redraw()


## Where the bait is now and how fast the reel turns (0 to 1); draws again
## only when something has changed to be seen.
func follow(depth_m: float, water_m: float, reel := 0.0) -> void:
	if check.is_empty() or absf(depth_m - _drawn_m) < 0.012 * maxf(water_m, 4.0) and absf(water_m - _water_m) < 0.5 \
			and absf(reel - _reel) < 0.04 and (reel > WaitSim.REEL_STILL) == (_reel > WaitSim.REEL_STILL):
		return
	_reel = reel
	_depth_m = depth_m
	if _drawn_m < 0.0 or absf(water_m - _water_m) >= 0.5:
		_layer = CastCheck.layer(Db.constants(), _ctx, _sp, water_m)
	_water_m = maxf(water_m, 0.5)
	_drawn_m = depth_m
	where = CastCheck.fished(Db.constants(), _ctx, _sp, depth_m, water_m, reel, where, _layer)
	queue_redraw()


func _fit() -> void:
	var s := FOLDED if folded else OPEN
	offset_left = offset_right - s.x
	offset_bottom = offset_top + s.y
	queue_redraw()


func _draw() -> void:
	if check.is_empty():
		return
	var font := ThemeDB.fallback_font
	draw_style_box(UiTheme.chip_box(), Rect2(Vector2.ZERO, size))
	var pic := FishPicture.held_by(self, _sp["id"])
	var right: bool = check["hour"] and check["bait"] and CastCheck.is_right(where)
	if folded:
		draw_texture_rect(pic, Rect2(8, 12, 60, 30), false)
		_mark(Vector2(84, 30), right)
		return
	draw_texture_rect(pic, Rect2(size.x * 0.5 - 70.0, 4, 140, 70), false)
	var fish_name := tr(_sp["name_key"])
	draw_string(font, Vector2(8, 94), fish_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, UiTheme.fit_size(fish_name, size.x - 20.0, 22), UiTheme.INK)
	var slot: String = _ctx["conditions"]["slot"]
	_draw_water(Rect2(14, 108, 78, 164), slot)
	var sky := Rect2(104, 108, 118, 76)
	TimeBar.draw_sky(self, sky, slot)
	_mark(sky.end - Vector2(10, 10), check["hour"])
	var bait := Rect2(104, 196, 118, 76)
	draw_style_box(FishRow._fill(UiTheme.MIST, 12), bait)
	TackleArt.draw_item(self, String(_ctx["lure"]["id"]), bait.grow_individual(-8, -8, -8, -8))
	_mark(bait.end - Vector2(10, 10), check["bait"])
	var foot := Rect2(8, 284, size.x - 16.0, size.y - 292.0)
	draw_style_box(FishRow._fill(UiTheme.SEA_GLASS if right else UiTheme.BUTTER, 14), foot)
	var words := line()
	var fs := 20
	while fs > 15 and font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, foot.size.x - 16.0, fs).y > foot.size.y - 8.0:
		fs -= 1
	var tall := font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, foot.size.x - 16.0, fs).y
	draw_multiline_string(font, Vector2(foot.position.x + 8.0, foot.get_center().y - tall * 0.5 + font.get_ascent(fs)), words, HORIZONTAL_ALIGNMENT_CENTER, foot.size.x - 16.0, fs, 3, UiTheme.INK)


## What to do now, in words.
func line() -> String:
	var key := CastCheck.say(check, _ctx["lure"], where if where != "" else "right", CastCheck.falls_through(_ctx, _water_m, _layer))
	match key:
		"CHECK_HOUR":
			return tr(key) % tr("SLOT_%s" % String(check["best_slot"]).to_upper())
		"CHECK_BAIT":
			return tr(key) % short_name((check["better"] as Dictionary).get("name_key", "FISH_BAIT"))
		"CHECK_OFF_BED":
			var better: Dictionary = check["better"]
			var name_key: String = better.get("name_key", "RIG_SHORT_FLOAT")
			return tr(key) % (short_name(name_key) + (" (%s)" % tr("RIG_SHORT_FLOAT") if better.get("rig", "") == "float" else ""))   # the same bait, on another rig
	return tr(key)


## A bait's name without what stands in brackets or after a comma: the foot
## has three short lines.
static func short_name(name_key: String) -> String:
	return TranslationServer.translate(name_key).get_slice(",", 0).get_slice(" (", 0)


## The water from the surface to the bed, the layer the fish feeds in, and
## the bait on its line.
func _draw_water(r: Rect2, slot: String) -> void:
	var light: Array = WaterColumn.LIGHT[slot]
	draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [light[2], light[2], light[3], light[3]])
	var bed := r.size.y - 10.0
	if _layer.x != INF:
		var y0 := r.position.y + bed * _layer.x / _water_m
		var tall := maxf(bed * (_layer.y - _layer.x) / _water_m, 4.0)
		var off := Color(UiTheme.INK, 0.34)   # the water it does not feed in is darker
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, y0 - r.position.y), off)
		draw_rect(Rect2(r.position.x, y0 + tall, r.size.x, maxf(r.position.y + bed - y0 - tall, 0.0)), off)
		draw_rect(Rect2(r.position.x, y0, r.size.x, tall), Color(UiTheme.SEA_GLASS, 0.62))
	draw_rect(Rect2(r.position.x, r.end.y - 10.0, r.size.x, 10.0), Color("8a8074"))
	var at := Vector2(r.get_center().x, r.position.y + bed * clampf(_depth_m / _water_m, 0.0, 1.0))
	draw_line(Vector2(at.x, r.position.y - 4.0), at, UiTheme.PEARL, 2.0, true)
	draw_circle(at, 8.0, UiTheme.PEARL, true, -1.0, true)
	draw_circle(at, 5.5, UiTheme.APRICOT_EDGE, true, -1.0, true)
	if check["bait"] and check["hour"]:
		_mark(r.end - Vector2(10, 10), CastCheck.is_right(where))


func _mark(c: Vector2, good: bool) -> void:
	draw_circle(c, 15.0, UiTheme.PEARL, true, -1.0, true)
	draw_circle(c, 13.0, BoatScreen.GOOD if good else UiTheme.CORAL_INK, true, -1.0, true)
	if good:
		draw_polyline([c + Vector2(-6, 0), c + Vector2(-1.5, 5), c + Vector2(6.5, -5)], UiTheme.PEARL, 3.0, true)
	else:
		draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), UiTheme.PEARL, 3.0, true)
		draw_line(c + Vector2(5, -5), c + Vector2(-5, 5), UiTheme.PEARL, 3.0, true)
