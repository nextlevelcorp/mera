class_name AlbumPanel
extends PanelContainer
## The collection album (2026-12-18): one card for every species in the game,
## the fish in its colours once caught and a shadow until then, its medal
## (Album: bronze, silver, gold by the best length in the log) and what the
## next medal needs. Rules are Album's; this only shows them.

signal closed

const CARD := Vector2(260, 190)
const MEDAL_COLOURS := {
	"bronze": Color("c8803f"),
	"silver": Color("c9d0d8"),
	"gold": Color("f2c14e"),
}

var _summary: Label
var _grid: GridContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(4 * CARD.x + 3 * 12, 0)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(_label(30, tr("ALBUM_TITLE")))
	_summary = _label(22)
	box.add_child(_summary)
	var rule := _label(16, tr("ALBUM_RULE"))
	rule.modulate = Color(1, 1, 1, 0.75)
	box.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	var close := Button.new()
	close.text = tr("FISH_CLOSE")
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	box.add_child(close)
	visible = false


func open() -> void:
	visible = true
	refresh()


## What each card says, for the tests and the screen alike: a list of
## {species_id, caught, medal, name, detail}, in the data's order.
static func cards(save: Dictionary) -> Array[Dictionary]:
	var k := Db.constants()
	var out: Array[Dictionary] = []
	for sp: Dictionary in Db.database()["species"]:
		var medal := Album.medal(sp, save, k)
		var caught := medal != "none"
		var rare := Almanac.is_rare(k, sp)
		var species_name := TranslationServer.translate(sp["name_key"])
		var detail := ""
		if caught:
			var best := float((save["log"] as Dictionary)[sp["id"]]["best_length_cm"])
			detail = TranslationServer.translate("ALBUM_BEST") % best
			if medal == "gold":
				detail += " · " + TranslationServer.translate("ALBUM_TOP")
			else:
				var next := "silver" if medal == "bronze" else "gold"
				detail += " · " + TranslationServer.translate("ALBUM_NEXT") % [TranslationServer.translate("ALBUM_MEDAL_%s" % next.to_upper()), Album.next_cm(sp, medal, k)]
		else:
			var home := Album.home_spot(Db.database()["spot"], sp["id"])
			if not home.is_empty():
				detail = TranslationServer.translate("ALBUM_WHERE") % TranslationServer.translate(home["name_key"])
		var shown := ("★ " if rare else "") + species_name
		if rare and not caught:
			shown = TranslationServer.translate("ALBUM_RARE_UNKNOWN")   # a secret until it is caught
		out.append({"species_id": String(sp["id"]), "caught": caught, "medal": medal, "name": shown, "detail": detail})
	return out


func refresh() -> void:
	var s := Album.summary(Db.database()["species"], Profile.save, Db.constants())
	_summary.text = tr("ALBUM_SUMMARY") % [int(s["caught"]), int(s["total"]), int(s["silver"]), int(s["gold"]), int(s["percent"])]
	for c in _grid.get_children():
		c.queue_free()
	for card: Dictionary in cards(Profile.save):
		var view := AlbumCard.new()
		view.card = card
		_grid.add_child(view)


func _label(size: int, text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## One species' card: the fish or its shadow, the medal, the name and a line.
class AlbumCard extends Control:
	var card := {}

	func _init() -> void:
		custom_minimum_size = AlbumPanel.CARD
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var medal := String(card["medal"])
		var box := StyleBoxFlat.new()
		box.bg_color = UiTheme.SEA_MID.darkened(0.25) if card["caught"] else UiTheme.SEA_DEEP
		box.set_corner_radius_all(16)
		box.set_border_width_all(3 if medal in ["silver", "gold"] else 1)
		box.border_color = AlbumPanel.MEDAL_COLOURS.get(medal, Color(1, 1, 1, 0.15))
		draw_style_box(box, Rect2(Vector2.ZERO, AlbumPanel.CARD))
		var c := Vector2(AlbumPanel.CARD.x * 0.46, 78)
		if card["caught"]:
			CatchCard.draw_fish(self, String(card["species_id"]), c, 170.0)
		else:
			CatchCard.draw_fish(self, String(card["species_id"]), c, 170.0, Color(0.03, 0.08, 0.12, 0.85))
		# The medal: a disc with a rim and a glint; an empty ring before a catch.
		var m := Vector2(AlbumPanel.CARD.x - 30, 30)
		if AlbumPanel.MEDAL_COLOURS.has(medal):
			var col: Color = AlbumPanel.MEDAL_COLOURS[medal]
			draw_circle(m, 18.0, col.darkened(0.35))
			draw_circle(m, 14.0, col)
			draw_arc(m, 9.0, PI * 1.05, PI * 1.6, 8, col.lightened(0.6), 3.0, true)
		else:
			draw_arc(m, 15.0, 0.0, TAU, 24, Color(1, 1, 1, 0.25), 2.0, true)
		var font := get_theme_default_font()
		var cream := UiTheme.ROPE
		var w := AlbumPanel.CARD.x - 28
		draw_string(font, Vector2(14, 152), String(card["name"]), HORIZONTAL_ALIGNMENT_LEFT, w, fit_size(font, String(card["name"]), w, 20, 14), cream if card["caught"] else Color(cream, 0.6))
		draw_string(font, Vector2(14, 176), String(card["detail"]), HORIZONTAL_ALIGNMENT_LEFT, w, fit_size(font, String(card["detail"]), w, 15, 11), UiTheme.BRASS if card["caught"] else Color(cream, 0.55))

	## The largest font size, down to the smallest, at which the text fits the
	## width: a long name ("Carapau-do-Mediterrâneo") shrinks instead of being cut.
	static func fit_size(font: Font, text: String, width: float, size: int, smallest: int) -> int:
		while size > smallest and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			size -= 1
		return size
