class_name LanguagePicker
extends ColorRect
## The one question of a first launch (owner, 2026-12-25): the language, each
## by its own name, the phone's own standing out. Everything else has an
## answer to start with and is changed later in the settings.

signal picked(code: String)

var panel := PanelContainer.new()
var keys := {}   ## code -> its key


func _init() -> void:
	color = Color(UiTheme.SHADE, UiTheme.SHADE.a * 0.6)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)
	var head := Label.new()
	head.text = tr("LANGUAGE_PICK")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 34)
	box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	box.add_child(grid)
	for code: String in SaveGame.LANGUAGES:
		var key := Button.new()
		key.text = SaveGame.LANGUAGES[code]
		key.custom_minimum_size = Vector2(320, 104)
		key.add_theme_font_size_override("font_size", 30)
		if TranslationServer.get_locale().begins_with(code):
			key.theme_type_variation = UiTheme.PRIMARY
		key.pressed.connect(func() -> void: picked.emit(code))
		keys[code] = key
		grid.add_child(key)
