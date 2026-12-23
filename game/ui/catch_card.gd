class_name CatchCard
extends Control
## A catch card to keep or share (proof sprint, 2026-11-28: a reason to come
## back, and a way for anglers to show a friend). One square picture: the
## fish side on in its own colours (FishPicture), its name and
## scientific name, length and weight, the real place, the date and the time
## of day, and the game's name and address. Drawn in code; the fishing screen
## renders it in a SubViewport and shares or saves it as a PNG (CardShare).

const SIZE := Vector2(1080, 1080)
const ADDRESS := "nextlevelcorp.github.io/mera"

var info := {}


## What the card says, from a landed fish: plain strings and numbers, so a
## test can read them without drawing.
static func info_of(species: Dictionary, length_cm: float, weight_kg: float, spot: Dictionary, position: Dictionary, slot: String, date: String) -> Dictionary:
	return {
		"species_id": String(species["id"]),
		"name": TranslationServer.translate(String(species["name_key"])),
		"scientific": String(species.get("scientific_name", "")),
		"size": "%.1f cm · %.2f kg" % [length_cm, weight_kg],
		"length_cm": length_cm,
		"place": "%s · %s" % [TranslationServer.translate(String(spot["name_key"])), TranslationServer.translate(String(position["name_key"]))],
		"when": "%s · %s" % [date, TranslationServer.translate("SLOT_%s" % slot.to_upper())],
		"file": "mera-%s-%s.png" % [String(species["id"]), date],
	}


## The words that go with a shared card: "Horse mackerel, 21.4 cm · 0.09 kg,
## Galata Bridge · Karaköy end, Bosphorus side. Caught in Mera:
## https://nextlevelcorp.github.io/mera/".
static func share_text(card: Dictionary) -> String:
	return TranslationServer.translate("CARD_SHARE_TEXT") % [String(card["name"]), String(card["size"]), String(card["place"]), "https://%s/" % ADDRESS]


func _init() -> void:
	size = SIZE
	custom_minimum_size = SIZE


func _draw() -> void:
	if info.is_empty():
		return
	# The title's first light behind, a pearl card where the fish lies.
	var top := TitleScene.SKY_TOP
	var bottom := TitleScene.SKY_LOW
	for i in 36:
		var t := float(i) / 35.0
		draw_rect(Rect2(0, SIZE.y * t, SIZE.x, SIZE.y / 35.0 + 1.0), top.lerp(bottom, t))
	draw_style_box(UiTheme.panel_box(), Rect2(60, 280, SIZE.x - 120, 420))
	var wide := FishPicture.FRAME * 800.0
	draw_texture_rect(FishPicture.held_by(self, String(info["species_id"])), Rect2(Vector2(SIZE.x * 0.5, 490) - wide * 0.5, wide), false)
	var font := get_theme_default_font()
	draw_string(font, Vector2(80, 150), String(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 84, UiTheme.INK)
	draw_string(font, Vector2(80, 215), String(info["scientific"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 40, UiTheme.INK)
	draw_string(font, Vector2(80, 800), String(info["size"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 64, UiTheme.INK)
	draw_string(font, Vector2(80, 870), String(info["place"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 38, UiTheme.INK)
	draw_string(font, Vector2(80, 920), String(info["when"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 34, UiTheme.INK)
	draw_line(Vector2(80, 965), Vector2(SIZE.x - 80, 965), Color(UiTheme.INK, 0.3), 2.0)
	draw_string(font, Vector2(80, 1008), "Mera · %s" % TranslationServer.translate("MAIN_TAGLINE"), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 32, UiTheme.INK)
	draw_string(font, Vector2(80, 1050), ADDRESS, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 26, UiTheme.INK)
