class_name SettingsSheet
extends PanelContainer
## The player's settings (2026-12-24: one sheet for the title, the street and
## the water): how loud the game is, how much the phone's motion counts, and
## which way it goes. The water adds its live view of the motion to rows, the
## title the languages (2026-12-24).
## Holds no rules: the values and their limits are SaveGame's.

signal changed(key: String, value: Variant)   ## while a finger moves it
signal language_chosen(code: String)          ## already in the save
signal settled                                 ## let go: write it down

var rows: VBoxContainer
var volume: HSlider
var sens: HSlider
var flip: CheckButton
var languages := {}   ## code -> its key; none unless add_languages was called


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	rows = VBoxContainer.new()
	rows.custom_minimum_size = Vector2(640, 0)
	rows.add_theme_constant_override("separation", 8)   # the tallest sheet on the water: it fits a 720 px screen
	add_child(rows)
	var title := _label("SET_TITLE", 30)
	rows.add_child(UiTheme.header(title, func() -> void: visible = false))
	rows.add_child(_label("SET_VOLUME", 20))
	volume = _slider("volume", 0.0, 1.0, 0.05)
	rows.add_child(_label("SET_MOTION", 20))
	sens = _slider("motion_sens", 0.5, 2.0, 0.1)
	flip = CheckButton.new()
	flip.text = tr("SET_INVERT")
	flip.add_theme_font_size_override("font_size", 22)
	flip.custom_minimum_size = Vector2(0, 76)
	flip.toggled.connect(func(on: bool) -> void:
		changed.emit("motion_flip", on)
		settled.emit())
	rows.add_child(flip)
	visible = false


## A sheet that works on the profile's save by itself, for a screen where
## the settings have nothing else to reach than the sound.
static func of_profile() -> SettingsSheet:
	var sheet := SettingsSheet.new()
	sheet.changed.connect(func(key: String, value: Variant) -> void:
		SaveGame.set_setting(Profile.save, key, value)
		AudioBuses.set_volume(float(SaveGame.settings_of(Profile.save)["volume"])))
	sheet.settled.connect(Profile.flush)
	return sheet


## The words from here on: the language of the save, or the phone's own.
static func speak(save: Dictionary) -> void:
	var code := String(SaveGame.settings_of(save)["language"])
	TranslationServer.set_locale(code if code != "" else OS.get_locale())


## A key for every language, each by its own name so that whoever cannot
## read the others finds it, first on the sheet. Only the title has them:
## words are set when a screen is made, and the title can be made again.
func add_languages() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var group := ButtonGroup.new()
	for code: String in SaveGame.LANGUAGES:
		var key := Button.new()
		key.text = SaveGame.LANGUAGES[code]
		key.toggle_mode = true
		key.button_group = group
		key.add_theme_font_size_override("font_size", 22)
		key.custom_minimum_size = Vector2(0, 72)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.pressed.connect(func() -> void:
			changed.emit("language", code)
			settled.emit()
			language_chosen.emit(code))
		languages[code] = key
		row.add_child(key)
	rows.add_child(row)
	rows.move_child(row, 1)


func open() -> void:
	show_values(Profile.save)
	visible = true


func show_values(save: Dictionary) -> void:
	var st := SaveGame.settings_of(save)
	volume.set_value_no_signal(float(st["volume"]))
	sens.set_value_no_signal(float(st["motion_sens"]))
	flip.set_pressed_no_signal(bool(st["motion_flip"]))
	for code: String in languages:
		(languages[code] as Button).set_pressed_no_signal(TranslationServer.get_locale().begins_with(code) if st["language"] == "" else code == st["language"])


func _slider(key: String, lo: float, hi: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(0, 56)
	s.value_changed.connect(func(v: float) -> void: changed.emit(key, v))
	s.drag_ended.connect(func(_moved: bool) -> void: settled.emit())
	rows.add_child(s)
	return s


func _label(key: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = tr(key)
	l.add_theme_font_size_override("font_size", font_size)
	return l
