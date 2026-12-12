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


## Game speed for the landing moment: dips to FEEL_LAND_SLOW, then eases back
## to 1 over FEEL_LAND_S seconds of real time. `t` is the time since the catch.
static func landing_scale(t: float, k: Dictionary) -> float:
	var span := float(k["FEEL_LAND_S"])
	if t < 0.0 or t >= span:
		return 1.0
	var u := t / span
	return lerpf(float(k["FEEL_LAND_SLOW"]), 1.0, u * u)
