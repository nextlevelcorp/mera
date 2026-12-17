class_name FloatDrift
extends RefCounted
## A float let go with the current (roadmap R12, the drifting float;
## 2026-12-17). From the shore, a float rig whose line is given out ("Let line
## out" held) travels with the current along the edge, to the angler's right,
## at FLOAT_DRIFT_PER_CURRENT m/s per unit of the position's `current` (1 to
## 20). It stops once it is FLOAT_DRIFT_MAX_M along. While it moves it covers
## new water and passes more fish: interest rises with its speed up to
## FLOAT_DRIFT_GAIN at FLOAT_DRIFT_REF_MS. The line it leaves behind sags in a
## belly, so a strike sets the hook less well the farther the float has gone:
## the hook chance falls by up to FLOAT_DRIFT_HOOK_LOSS at the end of the
## drift. Reeling stops the drift and draws the float back towards the angler.
## All constants are design fills. Pure.


## The current's speed in m/s at a position.
static func speed_ms(k: Dictionary, position: Dictionary) -> float:
	return maxf(float(k["FLOAT_DRIFT_PER_CURRENT"]) * float(position.get("current", 0)), 0.0)


## The interest multiplier while the float travels at speed m/s.
static func ground_gain(k: Dictionary, speed: float) -> float:
	return 1.0 + float(k["FLOAT_DRIFT_GAIN"]) * clampf(speed / float(k["FLOAT_DRIFT_REF_MS"]), 0.0, 1.0)


## The hook chance multiplier with the float drift_m along the edge.
static func hook_factor(k: Dictionary, drift_m: float) -> float:
	return 1.0 - float(k["FLOAT_DRIFT_HOOK_LOSS"]) * clampf(drift_m / float(k["FLOAT_DRIFT_MAX_M"]), 0.0, 1.0)
