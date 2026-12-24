class_name AlbumPanel
extends PanelContainer
## The collection album (2026-12-18): one card for every species in the game,
## the fish in its colours once caught and a shadow until then, its medal
## (Album: bronze, silver, gold by the best length in the log) and what the
## next medal needs. The second page is the named big fish (2026-12-23): what
## people told about each and the ones landed. Rules are Album's and
## Legends'; this only shows them.

signal closed

const CARD := Vector2(260, 190)
const MEDAL_COLOURS := {
	"bronze": Color("d9a27c"),
	"silver": Color("b7c4d3"),
	"gold": Color("f0c961"),
}

const LEGEND_CARD := Vector2(532, 178)

var page := "species"   ## or "legends"
var _summary: Label
var _rule: Label
var _grid: GridContainer
var _tabs := {}
var _scroll: ScrollContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(4 * CARD.x + 3 * 12, 0)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UiTheme.header(_label(30, tr("ALBUM_TITLE")), func() -> void:
		visible = false
		closed.emit()))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_summary = _label(22)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_summary)
	for id: String in ["species", "legends"]:
		var tab := Button.new()
		tab.text = tr("ALBUM_TAB_%s" % id.to_upper())
		tab.toggle_mode = true
		tab.add_theme_font_size_override("font_size", 20)
		tab.custom_minimum_size = Vector2(170, 52)
		tab.pressed.connect(show_page.bind(id))
		top.add_child(tab)
		_tabs[id] = tab
	_rule = _label(20)
	_rule.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	box.add_child(_rule)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 396)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)
	visible = false


func open() -> void:
	visible = true
	refresh()


func show_page(id: String) -> void:
	page = id
	_scroll.scroll_vertical = 0
	refresh()


## What each named fish's card says: {id, species_id, known, caught, name,
## place, lines}. Nothing but the shore shows until its story is heard.
static func legend_cards(save: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in Db.legends():
		var e := Legends.entry(save, l["id"])
		var spot := Db.record("spot", l["spot"])
		var known := (e["heard"] as Array).has("who") or not (e["caught"] as Dictionary).is_empty()
		var lines: Array[String] = []
		if not (e["caught"] as Dictionary).is_empty():
			var c: Dictionary = e["caught"]
			lines.append(TranslationServer.translate(Db.record("species", l["species"])["name_key"]))
			lines.append(TranslationServer.translate("LEGEND_LINE_CAUGHT") % [float(c["length_cm"]), float(c["weight_kg"]), String(c["date"])])
		elif not known:
			lines.append(TranslationServer.translate("LEGEND_UNKNOWN"))
			lines.append(TranslationServer.translate("LEGEND_ASK"))
		else:
			var place := ""
			for p: Dictionary in spot["positions"]:
				if p["id"] == l["position"]:
					place = TranslationServer.translate(p["name_key"])
			var says := {"where": place, "when": TranslationServer.translate("SLOT_%s" % String(l["slot"]).to_upper()),
				"how": TranslationServer.translate(rig_key(l["rig"]))}
			for kind: String in ["where", "when", "how"]:
				lines.append(TranslationServer.translate("LEGEND_LINE_%s" % kind.to_upper()) % (says[kind] if (e["heard"] as Array).has(kind) else "?"))
			if int(e["met"]) > 0:
				lines.append(TranslationServer.translate("LEGEND_LINE_LOST") % int(e["met"]))
		out.append({"id": String(l["id"]), "species_id": String(l["species"]), "known": known, "caught": not (e["caught"] as Dictionary).is_empty(),
			"name": TranslationServer.translate(l["name_key"]) if known else "???", "place": TranslationServer.translate(spot["name_key"]), "lines": lines})
	return out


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
		var shown := ("◊ " if rare else "") + species_name
		if rare and not caught:
			shown = TranslationServer.translate("ALBUM_RARE_UNKNOWN")   # a secret until it is caught
		out.append({"species_id": String(sp["id"]), "caught": caught, "medal": medal, "name": shown, "detail": detail})
	return out


## What a rig is called: its float or lead, or the lure it casts.
static func rig_key(rig: String) -> String:
	match rig:
		"float":
			return Db.record("float", FightSetup.FLOAT_RIG)["name_key"]
		"bottom":
			return Db.record("sinker", FightSetup.BOTTOM_RIG)["name_key"]
	return Db.record("lure", FightSetup.lure_id(rig))["name_key"]


func refresh() -> void:
	for id: String in _tabs:
		(_tabs[id] as Button).button_pressed = id == page
	for c in _grid.get_children():
		c.queue_free()
	_rule.text = tr("ALBUM_RULE" if page == "species" else "LEGEND_ALBUM_RULE")
	_grid.columns = 4 if page == "species" else 2
	if page == "legends":
		_summary.text = tr("LEGEND_ALBUM_SUMMARY") % [Legends.caught_count(Db.legends(), Profile.save), Db.legends().size()]
		for card: Dictionary in legend_cards(Profile.save):
			var view := LegendCard.new()
			view.card = card
			_grid.add_child(view)
		return
	var s := Album.summary(Db.database()["species"], Profile.save, Db.constants())
	_summary.text = tr("ALBUM_SUMMARY") % [int(s["caught"]), int(s["total"]), int(s["silver"]), int(s["gold"]), int(s["percent"])]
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

	func _ready() -> void:
		var shadow := Color.TRANSPARENT if card["caught"] else Color(UiTheme.INK_SOFT, 0.45)
		add_child(FishPicture.make(String(card["species_id"]), Vector2(AlbumPanel.CARD.x * 0.46, 64), 176.0, shadow))

	func _draw() -> void:
		var medal := String(card["medal"])
		var box := StyleBoxFlat.new()
		box.bg_color = UiTheme.SKY.lerp(UiTheme.PEARL, 0.6) if card["caught"] else UiTheme.MIST
		box.set_corner_radius_all(16)
		box.set_border_width_all(4 if medal in ["silver", "gold"] else 2)
		box.border_color = AlbumPanel.MEDAL_COLOURS.get(medal, UiTheme.LINE)
		draw_style_box(box, Rect2(Vector2.ZERO, AlbumPanel.CARD))
		# The medal: a disc with a rim and a glint; an empty ring before a catch.
		var m := Vector2(AlbumPanel.CARD.x - 30, 30)
		if AlbumPanel.MEDAL_COLOURS.has(medal):
			var col: Color = AlbumPanel.MEDAL_COLOURS[medal]
			draw_circle(m, 18.0, col.darkened(0.35))
			draw_circle(m, 14.0, col)
			draw_arc(m, 9.0, PI * 1.05, PI * 1.6, 8, col.lightened(0.6), 3.0, true)
		else:
			draw_arc(m, 15.0, 0.0, TAU, 24, UiTheme.LINE.darkened(0.15), 2.0, true)
		var font := get_theme_default_font()
		var w := AlbumPanel.CARD.x - 28
		draw_string(font, Vector2(14, 130), String(card["name"]), HORIZONTAL_ALIGNMENT_LEFT, w, fit_size(font, String(card["name"]), w, 22, 14), UiTheme.INK if card["caught"] else UiTheme.INK_SOFT)
		# The best so far over the next medal, or where it lives on two lines.
		draw_multiline_string(font, Vector2(14, 152), String(card["detail"]).replace(" · ", "\n"), HORIZONTAL_ALIGNMENT_LEFT, w, 20, 2, UiTheme.INK_SOFT)

	## The largest font size, down to the smallest, at which the text fits the
	## width: a long name ("Carapau-do-Mediterrâneo") shrinks instead of being cut.
	static func fit_size(font: Font, text: String, width: float, size: int, smallest: int) -> int:
		while size > smallest and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			size -= 1
		return size


## One named fish's card, twice as wide: the fish or its shadow, its name,
## its shore and what is known of it.
class LegendCard extends Control:
	var card := {}

	func _init() -> void:
		custom_minimum_size = AlbumPanel.LEGEND_CARD
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _ready() -> void:
		var shadow := Color.TRANSPARENT if card["caught"] else Color(UiTheme.INK_SOFT, 0.5 if card["known"] else 0.22)
		add_child(FishPicture.make(String(card["species_id"]), Vector2(112, 88), 190.0, shadow))

	func _draw() -> void:
		var full := AlbumPanel.LEGEND_CARD
		var box := StyleBoxFlat.new()
		box.bg_color = UiTheme.BUTTER.lerp(UiTheme.PEARL, 0.55) if card["caught"] else (UiTheme.SKY.lerp(UiTheme.PEARL, 0.7) if card["known"] else UiTheme.MIST)
		box.set_corner_radius_all(16)
		box.set_border_width_all(4 if card["caught"] else 2)
		box.border_color = AlbumPanel.MEDAL_COLOURS["gold"] if card["caught"] else UiTheme.LINE
		draw_style_box(box, Rect2(Vector2.ZERO, full))
		var font := get_theme_default_font()
		var x := 222.0
		var w := full.x - x - 14.0
		draw_string(font, Vector2(x, 34), String(card["name"]), HORIZONTAL_ALIGNMENT_LEFT, w, AlbumCard.fit_size(font, String(card["name"]), w, 24, 15), UiTheme.INK if card["known"] else UiTheme.INK_SOFT)
		draw_string(font, Vector2(x, 59), String(card["place"]), HORIZONTAL_ALIGNMENT_LEFT, w, AlbumCard.fit_size(font, String(card["place"]), w, 20, 14), UiTheme.INK_SOFT)
		var y := 87.0
		for line: String in card["lines"]:
			draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, w, AlbumCard.fit_size(font, line, w, 20, 14), UiTheme.INK)
			y += 25.0
