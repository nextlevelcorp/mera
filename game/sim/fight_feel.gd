## When the phone buzzes during a fight: a short pulse that comes faster and
## lasts longer as the line nears its breaking strain, so the danger is felt
## as well as read (pillar 2). Pure and frame-rate independent.
class_name FightFeel
extends RefCounted

## Pulse length in milliseconds for this frame, or 0 for no pulse. `clock`
## is the caller's countdown; the returned dictionary carries the new one.
static func step(clock: float, tension_ratio: float, dt: float, k: Dictionary) -> Dictionary:
	var start := float(k["FEEL_BUZZ_FROM"])
	if tension_ratio < start:
		return {"clock": 0.0, "ms": 0}
	clock -= dt
	if clock > 0.0:
		return {"clock": clock, "ms": 0}
	var u := clampf((tension_ratio - start) / maxf(1.0 - start, 0.001), 0.0, 1.0)
	var gap := lerpf(float(k["FEEL_BUZZ_GAP_SLOW_S"]), float(k["FEEL_BUZZ_GAP_FAST_S"]), u)
	var ms := int(round(lerpf(float(k["FEEL_BUZZ_MS_MIN"]), float(k["FEEL_BUZZ_MS_MAX"]), u)))
	return {"clock": gap, "ms": ms}


## Game speed `t` real seconds into a moment: "strike" all but stops as the
## hook goes home, "jump" slows while the fish is in the air, "land" dips at
## the catch. 1 when the moment is over. Only the clock: the fight's rules run
## on game time and come out the same.
static func moment_scale(moment: String, t: float, k: Dictionary) -> float:
	match moment:
		"strike":
			return _held(t, float(k["FEEL_STRIKE_SLOW"]), float(k["FEEL_STRIKE_HOLD_S"]), float(k["FEEL_STRIKE_S"]))
		"jump":
			return _held(t, float(k["FEEL_JUMP_SLOW"]), float(k["FEEL_JUMP_HOLD_S"]), float(k["FEEL_JUMP_S"]))
		"land":
			return landing_scale(t, k)
	return 1.0


static func _held(t: float, slow: float, hold_s: float, span_s: float) -> float:
	if t < 0.0 or t >= span_s:
		return 1.0
	return lerpf(slow, 1.0, smoothstep(hold_s, span_s, t))


## How a strike is told to the player, by its timing quality (0..1).
static func strike_word(timing_quality: float, k: Dictionary) -> String:
	if timing_quality >= float(k["FEEL_STRIKE_PERFECT"]):
		return "FEEL_STRIKE_PERFECT"
	return "FEEL_STRIKE_GOOD" if timing_quality >= float(k["FEEL_STRIKE_GOOD"]) else "FEEL_STRIKE_BARELY"


## Game speed for the landing moment: dips to FEEL_LAND_SLOW, then eases back
## to 1 over FEEL_LAND_S seconds of real time. `t` is the time since the catch.
static func landing_scale(t: float, k: Dictionary) -> float:
	var span := float(k["FEEL_LAND_S"])
	if t < 0.0 or t >= span:
		return 1.0
	var u := t / span
	return lerpf(float(k["FEEL_LAND_SLOW"]), 1.0, u * u)
