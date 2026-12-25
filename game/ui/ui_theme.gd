class_name UiTheme
extends RefCounted
## The game's controls (roadmap R21): one Theme set on the root window, so
## every button, panel and slider shares it. The look is "Sedef", the inside
## of a shell (owner, 2026-12-22: elegant and pastel, after shadcn/ui):
## pearl cards with a thin line round them, ink text, and few parts used
## everywhere. A pastel is never decoration: apricot is the one main action,
## and each place in the game keeps its own tint on its key (sky for the
## tackle, butter for the log, coral for the bait and danger, sea glass for
## the water, lilac for time). docs/design/sedef.md has the whole system.

const PEARL := Color("fbfcfd")      ## cards and keys
const MIST := Color("eaf1f5")       ## what lies under a card, tracks, a quiet fill
const LINE := Color("cfdce4")       ## borders and rules
const INK := Color("23384a")        ## text and glyphs
const INK_SOFT := Color("546a7a")   ## the second line of a text
const APRICOT := Color("ffc79f")    ## the one main action
const APRICOT_EDGE := Color("e59f6f")
const SEA_GLASS := Color("a9dccb")
const SKY := Color("bcd9f1")
const LILAC := Color("d4cbf1")
const BUTTER := Color("fae29f")
const CORAL := Color("f5a99e")
const CORAL_INK := Color("ad3d2d")  ## a warning in words

## The type variation for the one main action of a screen (Cast, Fish here, Tap).
const PRIMARY := &"PrimaryButton"
## Keys over the picture: a row with a tinted glyph and a word, and a square
## tile with the glyph above the word (Instrument.dress).
const HUD_KEY := &"HudKey"
const HUD_TILE := &"HudTile"
## A key without a box, for the least of a screen's choices (close, skip).
const QUIET := &"QuietButton"
## A key of the title's dock: its glyph on a large disc, and under it a word
## that stands on the dark water itself (Instrument.dock).
const DOCK := &"DockButton"
const DOCK_DISC := 64.0
const RADIUS := 14
## The least size of words: about 11 pixels of a phone 844 wide.
const LEAST := 20
## The least height of a key: about 33 pixels there.
const LEAST_KEY := 60.0
## The interface at night: the pearl dims to moonlight, so it does not glare
## over a dark sea.
const NIGHT_DIM := Color(0.80, 0.85, 0.93)
## Over the picture behind a sheet that must be answered first.
const SHADE := Color("23384a99")


## The size at which a word fits a width, from the wished one down to 13.
static func fit_size(text: String, width: float, wished: int) -> int:
	var s := wished
	while s > 13 and ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width:
		s -= 1
	return s


## Merges the look into the engine's default theme, the fallback of every
## control, so it reaches controls under a CanvasLayer too (the world HUD).
static func install() -> void:
	ThemeDB.get_default_theme().merge_with(make())


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 24
	_buttons(t, &"Button", PEARL, LINE)
	_buttons(t, PRIMARY, APRICOT, APRICOT_EDGE)
	_buttons(t, HUD_KEY, Color(PEARL, 0.93), LINE)
	_buttons(t, HUD_TILE, Color(PEARL, 0.93), LINE)
	_buttons(t, QUIET, Color(MIST, 0.0), Color(LINE, 0.0))
	_buttons(t, DOCK, Color(PEARL, 0.0), Color(LINE, 0.0))
	for v: StringName in [PRIMARY, HUD_KEY, HUD_TILE, QUIET, DOCK]:
		t.set_type_variation(v, &"Button")
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:   # hover_pressed is pressed's own box
		(t.get_stylebox(state, HUD_KEY) as StyleBoxFlat).content_margin_left = 62.0   # room for the glyph
		var tile := t.get_stylebox(state, HUD_TILE) as StyleBoxFlat
		tile.content_margin_top += 44.0
		tile.content_margin_left = 4.0
		tile.content_margin_right = 4.0
		tile.content_margin_bottom = 4.0
		(t.get_stylebox(state, QUIET) as StyleBoxFlat).shadow_size = 0
		var dock := t.get_stylebox(state, DOCK) as StyleBoxFlat
		dock.shadow_size = 0
		dock.content_margin_top = DOCK_DISC + 10.0
		dock.content_margin_left = 8.0
		dock.content_margin_right = 8.0
		dock.content_margin_bottom = 4.0
	(t.get_stylebox(&"hover", QUIET) as StyleBoxFlat).bg_color = MIST
	(t.get_stylebox(&"pressed", QUIET) as StyleBoxFlat).bg_color = LINE
	for state: StringName in [&"hover", &"pressed"]:
		(t.get_stylebox(state, DOCK) as StyleBoxFlat).bg_color = Color(PEARL, 0.14)
	for id: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		t.set_color(id, DOCK, PEARL)
	t.set_color(&"font_outline_color", DOCK, Color(INK, 0.55))
	t.set_constant(&"outline_size", DOCK, 6)
	for l: StringName in [&"Label", &"RichTextLabel", &"CheckBox", &"CheckButton"]:
		t.set_color(&"default_color" if l == &"RichTextLabel" else &"font_color", l, INK)
	# The engine thickens its own bold by so much that ü and İ close up.
	var strong := FontVariation.new()
	strong.base_font = ThemeDB.fallback_font
	strong.variation_embolden = 0.4
	t.set_font(&"bold_font", &"RichTextLabel", strong)
	t.set_stylebox(&"panel", &"PanelContainer", panel_box())
	t.set_stylebox(&"panel", &"Panel", panel_box())
	_sliders(t)
	_checks(t)
	for edge: StringName in [&"HSeparator", &"VSeparator"]:
		var rule := StyleBoxLine.new()
		rule.color = LINE
		rule.vertical = edge == &"VSeparator"
		t.set_stylebox(&"separator", edge, rule)
	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", bar, _pad(_box(Color(MIST, 0.0), 4), 4.0))
		t.set_stylebox(&"grabber", bar, _pad(_box(LINE, 4), 4.0))
		t.set_stylebox(&"grabber_highlight", bar, _pad(_box(LINE.darkened(0.12), 4), 4.0))
		t.set_stylebox(&"grabber_pressed", bar, _pad(_box(LINE.darkened(0.2), 4), 4.0))
	return t


## The card behind every menu and sheet.
static func panel_box() -> StyleBoxFlat:
	var b := _box(PEARL, 22)
	b.border_color = LINE
	b.set_border_width_all(2)
	b.set_content_margin_all(24.0)
	b.shadow_color = Color(INK, 0.18)
	b.shadow_size = 20
	b.shadow_offset = Vector2(0, 8)
	return b


## A small tag round a short line: pearl over the picture, or a pastel tint.
static func chip_box(tint: Color = Color(PEARL, 0.93)) -> StyleBoxFlat:
	var b := _box(tint, RADIUS)
	b.border_color = LINE if tint.is_equal_approx(Color(PEARL, 0.93)) else tint.darkened(0.12)
	b.set_border_width_all(2)
	b.content_margin_left = 14.0
	b.content_margin_right = 14.0
	b.content_margin_top = 3.0
	b.content_margin_bottom = 4.0
	return b


## Puts a label on a chip, so it reads over any picture. An empty label
## shows no chip.
static func chip(label: Label, tint: Color = Color(PEARL, 0.93)) -> Label:
	label.add_theme_stylebox_override("normal", chip_box(tint))
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hide_empty := func() -> void: label.self_modulate.a = 0.0 if label.text == "" else 1.0
	label.minimum_size_changed.connect(hide_empty)
	hide_empty.call()
	return label


## A column of chips from the top of the screen, y px down; the hidden ones
## take no room, so the lines never lie on each other.
static func chip_column(y: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_preset(Control.PRESET_CENTER_TOP)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.offset_top = y
	col.add_theme_constant_override("separation", 6)
	return col


## A sheet's first row: its title on the left and the key that closes it.
static func header(title: Label, on_close: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var close := Button.new()
	close.name = "Close"
	close.theme_type_variation = QUIET
	close.custom_minimum_size = Vector2(88, 80)
	close.tooltip_text = TranslationServer.translate("FISH_CLOSE")
	close.pressed.connect(on_close)
	var cross := Instrument.new(Instrument.Kind.GLYPH)
	cross.glyph = "close"
	close.add_child(cross)
	row.add_child(close)
	return row


## How far apart two colours are in lightness (WCAG 2.x contrast ratio, 1 to 21).
static func contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _buttons(t: Theme, type: StringName, fill: Color, edge: Color) -> void:
	var normal := _key(fill, edge, 4)
	var hover := _key(fill.lerp(Color(MIST, fill.a), 0.6) if fill.s < 0.1 else fill.lightened(0.15), edge.darkened(0.08), 4)
	var pressed := _key(Color(SKY, fill.a) if fill.s < 0.1 else fill.darkened(0.06), edge.darkened(0.12), 2)
	pressed.content_margin_top += 2.0   # the face sinks onto its lower lip
	var disabled := _key(Color(MIST, fill.a * 0.8), Color(LINE, edge.a * 0.6), 2)
	disabled.shadow_size = 0
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = SKY.darkened(0.25)
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(RADIUS + 3)
	focus.set_expand_margin_all(4.0)
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"pressed", type, pressed)
	t.set_stylebox(&"hover_pressed", type, pressed)
	t.set_stylebox(&"disabled", type, disabled)
	t.set_stylebox(&"focus", type, focus)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(c, type, INK)
	t.set_color(&"font_disabled_color", type, Color(INK_SOFT, 0.75))


## A key: a face with a thin line round it, a little thicker below.
static func _key(fill: Color, edge: Color, lip_px: int) -> StyleBoxFlat:
	var b := _box(fill, RADIUS)
	b.border_color = edge
	b.set_border_width_all(2)
	b.border_width_bottom = lip_px
	b.content_margin_left = 18.0
	b.content_margin_right = 18.0
	b.content_margin_top = 8.0
	b.content_margin_bottom = 8.0
	b.shadow_color = Color(INK, 0.12)
	b.shadow_size = 3
	b.shadow_offset = Vector2(0, 2)
	return b


static func _sliders(t: Theme) -> void:
	t.set_stylebox(&"slider", &"HSlider", _pad(_box(LINE, 6), 5.0))
	for part: StringName in [&"grabber_area", &"grabber_area_highlight"]:
		t.set_stylebox(part, &"HSlider", _pad(_box(SEA_GLASS.darkened(0.12), 6), 5.0))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		t.set_icon(state, &"HSlider", _pill(34, 34, PEARL, SEA_GLASS.darkened(0.3), -1.0))
	t.set_stylebox(&"background", &"ProgressBar", _box(LINE, 6))
	t.set_stylebox(&"fill", &"ProgressBar", _box(SEA_GLASS.darkened(0.12), 6))


static func _checks(t: Theme) -> void:
	for on: String in ["checked", "unchecked"]:
		var fill := SEA_GLASS.darkened(0.12) if on == "checked" else LINE
		var icon := _pill(68, 38, fill, fill.darkened(0.15), 1.0 if on == "checked" else 0.0)
		for state: String in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
			t.set_icon(on + state, &"CheckButton", icon)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		t.set_stylebox(state, &"CheckButton", StyleBoxEmpty.new())
	for c: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(c, &"CheckButton", INK)


## A pill w x h with a thin edge and, for knob 0..1, a white disc in it from
## its left to its right end: a switch. Below 0: the pill alone (a grabber).
static func _pill(w: int, h: int, fill: Color, edge: Color, knob: float) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := h * 0.5
	var disc := Vector2(lerpf(r, w - r, maxf(knob, 0.0)), r)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var out := p.distance_to(Vector2(clampf(p.x, r, w - r), r))
			var c := edge.lerp(fill, clampf(r - 2.5 - out, 0.0, 1.0))
			if knob >= 0.0:
				c = c.lerp(PEARL, clampf(r - 4.5 - p.distance_to(disc), 0.0, 1.0))
			img.set_pixel(x, y, Color(c, clampf(r - out, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func _pad(b: StyleBoxFlat, px: float) -> StyleBoxFlat:
	b.set_content_margin_all(px)
	return b


static func _box(fill: Color, radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.anti_aliasing = true
	return b
