extends "res://tests/test_base.gd"
## Where the keys and the words of the fishing screen lie: on each other
## nowhere, on the smallest screen (1280 x 720).

const SCREEN := Vector2(1280, 720)


func _screen(rig: String) -> FishingScreen:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("galata_bridge", "karakoy_east", rig, {"slot": "day", "month": 7, "wind_dir": "N", "wind_ms": 2.0})
	scr.setup("")
	SaveGame.record_catch(scr.save, "istavrit", 14.0, 0.03, "2026-12-24")
	return scr


## Where a control lies, from its anchors (nothing is laid out without a tree).
func _rect(c: Control) -> Rect2:
	var from := Vector2(c.anchor_left, c.anchor_top) * SCREEN + Vector2(c.offset_left, c.offset_top)
	return Rect2(from, Vector2(c.anchor_right, c.anchor_bottom) * SCREEN + Vector2(c.offset_right, c.offset_bottom) - from)


## How wide a line of words comes out: its longest line, or the width it is
## folded to.
func _width(l: Label) -> float:
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return l.custom_minimum_size.x
	return l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + l.get_theme_stylebox("normal").get_minimum_size().x


func test_no_key_of_the_wait_lies_on_another_or_on_the_cast_card() -> void:
	var scr := _screen("float")
	var folded := CastCard.folded
	CastCard.folded = false
	scr.cast_with_power(0.7)
	scr._land_lure()
	var ui := scr._ui
	assert_true(ui.cast_card.visible and ui.drift_button.visible, "a float is out: the card and the line key are there")
	var parts: Array[Control] = [ui.cast_card, ui.drift_button, ui.reel_in_button, ui.speed_button, ui.main_button, ui.reel_pad, ui.settings_button]
	for i in parts.size():
		for j in i:
			assert_true(not _rect(parts[i]).intersects(_rect(parts[j])), "%s lies on %s" % [_rect(parts[i]), _rect(parts[j])])
	CastCard.folded = folded
	scr.free()


func test_long_words_end_before_the_cast_card_in_every_language() -> void:
	var was := TranslationServer.get_locale()
	var scr := _screen("float")
	var room := 2.0 * (_rect(scr._ui.cast_card).position.x - SCREEN.x * 0.5)
	for locale: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(locale)
		scr._toast(TranslationServer.translate("FISH_DRIFT_HINT"), 4.0)
		assert_true(_width(scr._ui.toast_label) <= room, "%s: %.0f px in %.0f" % [locale, _width(scr._ui.toast_label), room])
	TranslationServer.set_locale("tr")
	scr._ui.say(scr._ui.depth_label, tr("WAIT_HUD") % [3.0, 20.0, 0.0] + "\n" + tr("FLOAT_DRIFT_HUD") % [0.2, 0.0])
	assert_true(_width(scr._ui.depth_label) < room * 0.8, "two short lines stay a small chip")
	scr._toast("Hm", 1.0)
	assert_true(_width(scr._ui.toast_label) < 200.0, "a short word stays a short chip")
	TranslationServer.set_locale(was)
	scr.free()
