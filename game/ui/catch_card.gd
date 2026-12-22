class_name CatchCard
extends Control
## A catch card to keep or share (proof sprint, 2026-11-28: a reason to come
## back, and a way for anglers to show a friend). One square picture: the
## fish side on in its own colours (LandingView.LOOKS), its name and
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
	_draw_fish(Vector2(SIZE.x * 0.5, 490), 760.0)
	var font := get_theme_default_font()
	draw_string(font, Vector2(80, 150), String(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 84, UiTheme.INK)
	draw_string(font, Vector2(80, 215), String(info["scientific"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 40, UiTheme.INK)
	draw_string(font, Vector2(80, 800), String(info["size"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 64, UiTheme.INK)
	draw_string(font, Vector2(80, 870), String(info["place"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 38, UiTheme.INK)
	draw_string(font, Vector2(80, 920), String(info["when"]), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 34, UiTheme.INK)
	draw_line(Vector2(80, 965), Vector2(SIZE.x - 80, 965), Color(UiTheme.INK, 0.3), 2.0)
	draw_string(font, Vector2(80, 1008), "Mera · %s" % TranslationServer.translate("MAIN_TAGLINE"), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 32, UiTheme.INK)
	draw_string(font, Vector2(80, 1050), ADDRESS, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 26, UiTheme.INK)


func _draw_fish(c: Vector2, length_px: float) -> void:
	draw_fish(self, String(info["species_id"]), c, length_px)


## The body's depth along it, tail (0) to snout (1), as a share of its
## deepest; the tail's wrist keeps some.
static func _depth(t: float) -> float:
	return maxf(sin(PI * pow(t, 0.8)), 0.18 * (1.0 - smoothstep(0.05, 0.3, t)))


## The fish side on, head to the right: body, tail, fins, eye and its mark,
## drawn on any canvas item from its _draw (the album uses it too). With a
## shadow colour the whole fish is that colour, without its mark: a species
## not caught yet.
static func draw_fish(ci: CanvasItem, species_id: String, c: Vector2, length_px: float, shadow := Color(0, 0, 0, 0)) -> void:
	var look: Array = LandingView.LOOKS.get(species_id, LandingView.LOOKS["istavrit"])
	var back: Color = look[0]
	var flank: Color = look[1]
	var belly: Color = look[2]
	var mark := String(look[3])
	var w := length_px / 760.0   # line widths were set for the card's 760 px fish
	if shadow.a > 0.0:
		back = shadow
		flank = shadow
		belly = shadow
		mark = "squid" if mark == "squid" else ""
	var h := length_px * 0.2
	var head := c + Vector2(length_px * 0.5, 0)
	var tail := c - Vector2(length_px * 0.36, 0)
	if mark == "squid":
		# A squid: the mantle with its fins to the right, the arms trailing.
		ci.draw_colored_polygon(PackedVector2Array([head, c + Vector2(length_px * 0.25, -h * 0.9), c + Vector2(length_px * 0.25, h * 0.9)]), back.darkened(0.05))
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(length_px * 0.42, 0), c + Vector2(-length_px * 0.1, -h * 0.45), c + Vector2(-length_px * 0.2, 0), c + Vector2(-length_px * 0.1, h * 0.45)]), back)
		for a in 8:
			var y := (float(a) - 3.5) * h * 0.09
			ci.draw_line(c + Vector2(-length_px * 0.2, y), c + Vector2(-length_px * 0.5, y * 2.2), back.darkened(0.15), 8.0 * w, true)
		ci.draw_circle(c + Vector2(-length_px * 0.16, -h * 0.12), h * 0.07, Color(0.05, 0.05, 0.05))
		return
	# Tail fin, then the body in three bands, back to belly.
	ci.draw_colored_polygon(PackedVector2Array([tail, tail + Vector2(-h * 0.9, -h * 0.75), tail + Vector2(-h * 0.55, 0), tail + Vector2(-h * 0.9, h * 0.75)]), back.darkened(0.1))
	var pts := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		pts.append(c + Vector2(lerpf(-length_px * 0.36, length_px * 0.5, t), -h * 0.5 * _depth(t)))
	for i in 25:
		var t := 1.0 - float(i) / 24.0
		pts.append(c + Vector2(lerpf(-length_px * 0.36, length_px * 0.5, t), h * 0.5 * _depth(t)))
	ci.draw_colored_polygon(pts, flank)
	var top_band := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		top_band.append(c + Vector2(lerpf(-length_px * 0.36, length_px * 0.5, t), -h * 0.5 * _depth(t)))
	for i in 25:
		var t := 1.0 - float(i) / 24.0
		top_band.append(c + Vector2(lerpf(-length_px * 0.36, length_px * 0.5, t), -h * 0.12 * _depth(t)))
	ci.draw_colored_polygon(top_band, back)
	# The belly, along the body's own lower edge.
	var under := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		under.append(c + Vector2(lerpf(-length_px * 0.36, length_px * 0.5, t), h * 0.2 * _depth(t)))
	for i in 25:
		var t := 1.0 - float(i) / 24.0
		under.append(c + Vector2(lerpf(-length_px * 0.36, length_px * 0.5, t), h * 0.5 * _depth(t)))
	ci.draw_colored_polygon(under, Color(belly, 0.7))
	# Dorsal fin and the gill line.
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-length_px * 0.05, -h * 0.47), c + Vector2(length_px * 0.15, -h * 0.75), c + Vector2(length_px * 0.22, -h * 0.45)]), back.darkened(0.15))
	ci.draw_arc(head - Vector2(length_px * 0.24, 0), h * 0.3, -PI * 0.3, PI * 0.3, 12, back.darkened(0.25), 4.0 * w, true)
	match mark:
		"scutes":
			ci.draw_line(c + Vector2(-length_px * 0.33, 0), c + Vector2(length_px * 0.3, -h * 0.05), flank.darkened(0.35), 6.0 * w, true)
		"stripes":
			for i in 5:
				var x := -length_px * 0.2 + float(i) * length_px * 0.1
				ci.draw_line(c + Vector2(x, -h * 0.4), c + Vector2(x + length_px * 0.08, -h * 0.12), back.darkened(0.3), 6.0 * w, true)
		"spot":
			ci.draw_circle(c + Vector2(length_px * 0.05, -h * 0.05), h * 0.1, back.darkened(0.4))
		"gold_brow":
			ci.draw_line(head - Vector2(length_px * 0.2, h * 0.21), head - Vector2(length_px * 0.12, h * 0.14), Color(0.9, 0.75, 0.3), 8.0 * w, true)
		"bands":
			for i in 4:
				var x := -length_px * 0.2 + float(i) * length_px * 0.13
				ci.draw_line(c + Vector2(x, -h * 0.45), c + Vector2(x, h * 0.4), back.darkened(0.3), 10.0 * w, true)
			ci.draw_circle(c + Vector2(-length_px * 0.32, 0), h * 0.09, Color(0.1, 0.1, 0.1))
		"two_bands":
			ci.draw_line(c + Vector2(length_px * 0.24, -h * 0.42), c + Vector2(length_px * 0.24, h * 0.12), Color(0.1, 0.1, 0.12), 26.0 * w, true)
			ci.draw_line(c + Vector2(-length_px * 0.28, -h * 0.17), c + Vector2(-length_px * 0.28, h * 0.15), Color(0.1, 0.1, 0.12), 28.0 * w, true)
		"fine_bands":
			for i in 11:
				var x := -length_px * 0.26 + float(i) * length_px * 0.047
				var top := h * 0.44 * _depth((x + length_px * 0.36) / (length_px * 0.86))
				ci.draw_line(c + Vector2(x, -top), c + Vector2(x, top * 0.55), back.darkened(0.25), (7.0 if i % 2 == 0 else 4.0) * w, true)
		"tail_spot":
			for row: Array in [[Color(0.95, 0.96, 0.97), 52.0], [Color(0.08, 0.08, 0.1), 28.0]]:
				ci.draw_line(c + Vector2(-length_px * 0.27, -h * 0.2), c + Vector2(-length_px * 0.27, h * 0.12), row[0], float(row[1]) * w, true)
		"zigzag":
			var zig := PackedVector2Array()
			for i in 15:
				zig.append(c + Vector2(lerpf(-length_px * 0.32, length_px * 0.24, float(i) / 14.0), -h * (0.17 if i % 2 == 0 else 0.03)))
			ci.draw_polyline(zig, LandingView.ORANGE, 14.0 * w, true)
			ci.draw_circle(c + Vector2(length_px * 0.18, h * 0.1), h * 0.07, Color(0.1, 0.14, 0.28))
	if shadow.a > 0.0:
		return
	ci.draw_circle(head - Vector2(length_px * 0.1, h * 0.06), h * 0.08, Color(0.95, 0.9, 0.7))
	ci.draw_circle(head - Vector2(length_px * 0.1, h * 0.06), h * 0.045, Color(0.05, 0.05, 0.05))
