class_name TerminalTackle
extends RefCounted
## What hangs from the rod tip before the cast (owner's play notes,
## 2026-11-21: "the tackle at the end of the line should look different by
## float, sinker, bait and their kinds"), from the pictures of TackleArt
## (U7): the lure tied on, a sabiki's string of hooks over its lead, or a
## float or bottom rig with the bait on its hook; a bare hook when nothing is
## on. Presentation only; `sway` is a small pendulum angle in the wind.

const LINE := Color(1, 1, 1, 0.55)
const SABIKI_SHOWN := 6      ## hooks drawn on the string
const WIRE_CM := 3.0         ## the steel leader shown above a lure (shortened)
const STEEL := Color(0.72, 0.76, 0.80)
const NIGHT := Color(0.42, 0.48, 0.60)   ## the tackle's colour when the light is gone


## The look for the rig in hand: the lure's id, "float/BAIT" or "bottom/BAIT"
## for a natural bait, or "bare" (needs baiting).
static func look_of(lure: Dictionary, baited: bool) -> String:
	if not baited:
		return "bare"
	return "%s/%s" % [lure["presentation"], lure["id"]] if Presentation.is_bait(lure) else String(lure["id"])


## The colour of the tackle in this light (0..1); a glowing lure keeps its own.
static func tint_of(look: String, light: float) -> Color:
	return Color.WHITE if look == "egi_glow" else NIGHT.lerp(Color.WHITE, smoothstep(0.0, 0.6, light))


## Draws it hanging from `top` (the line's end), k pixels per centimetre;
## `wire`: on a steel leader.
static func draw(c: CanvasItem, top: Vector2, look: String, k: float, sway: float, t: float, tint := Color.WHITE, wire := false) -> void:
	var down := Vector2(sin(sway), cos(sway))
	var turn := down.angle()
	if wire and not "/" in look:
		var end := top + down * WIRE_CM * k
		draw_wire(c, top, end, k, tint)
		top = end
	if look == "bare":
		TackleArt.draw(c, top, "hook", k, turn, false, tint)
	elif TackleArt.FLY.has(look):
		_sabiki(c, top, down, k, t, TackleArt.FLY[look], tint)
	elif "/" in look:
		var hook_at := _float_rig(c, top, down, k, tint, wire) if look.begins_with(Presentation.FLOAT) else _bottom_rig(c, top, down, k, tint, wire)
		var bait := look.get_slice("/", 1)
		if TackleArt.FRAME.has(bait):
			TackleArt.draw(c, hook_at, bait, k, turn, false, tint)
		else:
			TackleArt.draw(c, hook_at, "hook", k, turn, false, tint)
			_live(c, hook_at + down * 1.4 * k, down, k, t, tint)
	else:
		TackleArt.draw(c, top, look, k, turn + sin(t * 2.3) * 0.05, false, tint)


## A steel leader: a grey strand from a swivel to the crimp above the hook.
static func draw_wire(c: CanvasItem, from: Vector2, to: Vector2, k: float, tint: Color) -> void:
	c.draw_line(from, to, STEEL.darkened(0.45) * tint, maxf(0.14 * k, 1.8), true)
	c.draw_line(from, to, STEEL * tint, maxf(0.06 * k, 0.9), true)
	c.draw_circle(from, maxf(0.2 * k, 1.6), Color("c9a24e") * tint)
	c.draw_line(from.lerp(to, 0.86), from.lerp(to, 0.97), Color("8f8168") * tint, maxf(0.26 * k, 2.4), true)


## A string of feathered hooks on droppers that glint in turn, the lead below.
static func _sabiki(c: CanvasItem, top: Vector2, down: Vector2, k: float, t: float, fly: String, tint: Color) -> void:
	var side := Vector2(-down.y, down.x)
	var step := 0.6 + 0.75 * float((TackleArt.FRAME[fly] as Vector2).x)
	var end := top + down * (0.8 + step * SABIKI_SHOWN) * k
	c.draw_line(top, end, LINE, 1.2, true)
	for i in SABIKI_SHOWN:
		var at := top + down * (0.6 + step * float(i)) * k
		var away := side * (1.0 if i % 2 == 0 else -1.0)
		var tip := at + (away * 0.6 + down * 0.3) * k
		c.draw_line(at, tip, LINE, 1.0, true)
		var glint := 0.85 + 0.35 * maxf(sin(t * 4.0 + float(i) * 1.3), 0.0)
		TackleArt.draw(c, tip, fly, k, (down + away * 0.35).angle(), i % 2 == 1, Color(tint.r * glint, tint.g * glint, tint.b * glint))
	TackleArt.draw(c, end, "lead", k, down.angle(), false, tint)


## A float with two split shot under it; returns where the hook hangs.
static func _float_rig(c: CanvasItem, top: Vector2, down: Vector2, k: float, tint: Color, wire: bool) -> Vector2:
	var foot := top + down * float((TackleArt.FRAME["float"] as Vector2).x) * k
	var hook_at := foot + down * 4.0 * k
	c.draw_line(foot, hook_at, LINE, 1.0, true)
	if wire:
		draw_wire(c, foot + down * 2.6 * k, hook_at, k, tint)
	TackleArt.draw(c, top, "float", k, down.angle(), false, tint)
	for d: float in [1.6, 2.3]:
		TackleArt.draw(c, foot + down * d * k, "shot", k, down.angle(), false, tint)
	return hook_at


## A bottom rig: the line down to a pear lead, and a hook length off to the
## side from a swivel above it; returns where the hook hangs.
static func _bottom_rig(c: CanvasItem, top: Vector2, down: Vector2, k: float, tint: Color, wire: bool) -> Vector2:
	var side := Vector2(-down.y, down.x)
	var swivel := top + down * 1.2 * k
	var lead := swivel + down * 4.4 * k
	var hook_at := swivel + (side * 1.8 + down * 1.6) * k
	c.draw_line(top, lead, LINE, 1.0, true)
	if wire:
		draw_wire(c, swivel, hook_at, k, tint)
	else:
		c.draw_line(swivel, hook_at, LINE, 1.0, true)
	c.draw_circle(swivel, maxf(0.2 * k, 1.2), Color(0.7, 0.7, 0.72) * tint)
	TackleArt.draw(c, lead, "lead", k * 1.2, down.angle(), false, tint)
	return hook_at


## A live fish hooked behind the back fin, kicking across the line.
static func _live(c: CanvasItem, at: Vector2, down: Vector2, k: float, t: float, tint: Color) -> void:
	var side := Vector2(-down.y, down.x)
	var spine := PackedVector2Array()
	for i in 9:
		var u := float(i) / 8.0
		spine.append(at + side * (u - 0.42) * 8.0 * k + down * sin(t * 9.0 - u * 4.0) * 0.5 * u * u * k)
	FishPicture.draw_bent(c, FishPicture.held_by(c, TackleArt.LIVE), spine, 8.0 * k, true, tint)
