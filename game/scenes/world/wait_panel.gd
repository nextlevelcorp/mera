class_name WaitPanel
extends PanelContainer
## Waiting at the water for a time of day (PRD F3: the player picks dawn, day,
## evening or night): one key for each slot other than the current one, with
## the time it begins at this place, and a close key. Holds no rules: the world
## and fishing screens work out the times (WorldClock.choices) and wait.

signal chosen(slot: String)

## The light of each time of day, on its key.
const SLOT_TINT := {"dawn": UiTheme.CORAL, "day": UiTheme.BUTTER, "evening": UiTheme.APRICOT, "night": UiTheme.LILAC, "tide": UiTheme.SKY}

var _title: Label
var _keys: VBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(UiTheme.header(_title, func() -> void: visible = false))
	_keys = VBoxContainer.new()
	_keys.add_theme_constant_override("separation", 10)
	box.add_child(_keys)
	visible = false


## choices: [{slot, at, weather}] in the order they come, at as "HH:MM"; now:
## the time and slot now, for the title; clim: the place's climate, for the
## name of its wind.
func open(choices: Array, now: String, clim: Dictionary = {}) -> void:
	_title.text = tr("WAIT_TITLE") % now
	for c: Node in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for choice: Dictionary in choices:
		var slot := String(choice["slot"])
		var key := _button(tr("WAIT_FOR") % [tr("SLOT_%s" % slot.to_upper()), String(choice["at"])]
			+ (" · " + tr(Weather.name_key(String(choice["weather"]), clim)) if choice.has("weather") else ""))
		Instrument.dress(key, "clock", SLOT_TINT[slot], false)
		key.pressed.connect(func() -> void:
			visible = false
			chosen.emit(slot))
		_keys.add_child(key)
	visible = true


## What the player is told after waiting: "Night has fallen (5 h 12 min later)",
## or only "Night has fallen" when it already had.
static func waited_text(slot: String, waited_s: float, weather := "clear", clim: Dictionary = {}) -> String:
	var now := String(TranslationServer.translate("CLOCK_NOW_%s" % slot.to_upper()))
	if waited_s >= 60.0:
		now = String(TranslationServer.translate("WAIT_LATER")) % [now, int(waited_s / 3600.0), int(fmod(waited_s, 3600.0) / 60.0)]
	return now if weather == "clear" else now + " · " + String(TranslationServer.translate(Weather.name_key(weather, clim)))


## What the player is told when the weather turns, with what it does to the fish.
static func weather_text(kind: String, clim: Dictionary) -> String:
	var text := String(TranslationServer.translate("WEATHER_NOW_%s" % kind.to_upper()))
	return text % String(TranslationServer.translate(Weather.name_key(kind, clim))) if kind == "gale" else text


## The keys' texts, for tests.
func choice_texts() -> Array[String]:
	var out: Array[String] = []
	for c: Node in _keys.get_children():
		out.append((c as Button).text)
	return out


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 80)
	b.add_theme_font_size_override("font_size", 24)
	return b
