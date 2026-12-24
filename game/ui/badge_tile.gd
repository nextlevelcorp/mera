class_name BadgeTile
extends Control
## One badge in the bag (2026-12-24): a ring that fills as the goal comes
## nearer, closed and ticked once it is reached, with the fish it is about or
## the number it asks for inside, its name beside it and how far it has come.
## Draws what Mastery.progress says.

const RING := 25.0
const HEIGHT := 66.0

var goal: Dictionary = {}
var now: Dictionary = {}     ## Mastery.progress


func _init(a_goal: Dictionary, progress: Dictionary) -> void:
	goal = a_goal
	now = progress
	custom_minimum_size = Vector2(0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A goal's name in the player's language, with its number or its shore.
static func title(a_goal: Dictionary) -> String:
	var text := String(TranslationServer.translate(a_goal["title_key"]))
	if a_goal["kind"] == "spot_species":
		return text % TranslationServer.translate(Db.record("spot", a_goal["spot"])["name_key"])
	return text % int(a_goal["target"]) if text.contains("%d") else text


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var mid := Vector2(RING + 5.0, HEIGHT * 0.5)
	var done: bool = now["done"]
	draw_circle(mid, RING, UiTheme.SEA_GLASS if done else UiTheme.MIST)
	draw_arc(mid, RING, 0.0, TAU, 40, UiTheme.LINE, 5.0, true)
	var share := Mastery.share_of(goal, now)
	if share > 0.0:
		draw_arc(mid, RING, -PI * 0.5, -PI * 0.5 + TAU * share, 40, UiTheme.SEA_GLASS.darkened(0.12), 5.0, true)
	if goal.has("species"):
		draw_texture_rect(FishPicture.held_by(self, goal["species"]), Rect2(mid - Vector2(20, 10), Vector2(40, 20)), false)
	elif not done:
		var number := str(int(goal["target"]))
		draw_string(font, mid + Vector2(-RING, 7.0), number, HORIZONTAL_ALIGNMENT_CENTER, RING * 2.0, 20, UiTheme.INK_SOFT)
	if done:
		var at := mid if not goal.has("species") else mid + Vector2(17, 17)
		if goal.has("species"):
			draw_circle(at, 10.0, UiTheme.SEA_GLASS.darkened(0.12))
		var s := 1.0 if not goal.has("species") else 0.55
		draw_polyline(PackedVector2Array([at + Vector2(-9, 0) * s, at + Vector2(-2, 7) * s, at + Vector2(10, -7) * s]), UiTheme.INK if not goal.has("species") else UiTheme.PEARL, 4.0 * maxf(s, 0.75), true)
	var x := RING * 2.0 + 20.0
	var words := title(goal)
	var ink := UiTheme.INK if not done else UiTheme.INK_SOFT
	var wide := size.x - x - 4.0
	var far := "%d/%d" % [mini(int(now["value"]), int(now["target"])), int(now["target"])]
	if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.LEAST).x <= wide:
		draw_string(font, Vector2(x, 28.0 if not done else 40.0), words, HORIZONTAL_ALIGNMENT_LEFT, wide, UiTheme.LEAST, ink)
		if not done:
			draw_string(font, Vector2(x, 54.0), far, HORIZONTAL_ALIGNMENT_LEFT, wide, UiTheme.LEAST, UiTheme.INK_SOFT)
	else:
		if not done:
			words += "  " + far
		draw_multiline_string(font, Vector2(x, 28.0), words, HORIZONTAL_ALIGNMENT_LEFT, wide, UiTheme.LEAST, 2, ink)
