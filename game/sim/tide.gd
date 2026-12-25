class_name Tide
extends RefCounted
## The tide at a place that has one (2026-12-25, data_model.md 3.6). Two
## waves, the moon's (12 h 25 min) and the sun's (12 h), make the sea's level:
## together at the great spring tides, against each other at the neaps. Their
## heights and the moment they fall together are fitted to published figures
## (the spot's provenance), so the times are the game's estimate and never a
## tide table. The depth, the current, the fish's appetite and the height of
## a wall over the sea follow it (TIDE_* in constants.json, design fills).
## Pure: no nodes, no randomness.

const MOON_S := 44714.1643   ## half a lunar day: 12.4206012 h
const SUN_S := 43200.0       ## half a solar day
const STEP_S := 300.0
const SLACK := 0.2           ## below this share of the strongest flow the water stands still, in words


## The sea's level in metres over (+) or under (-) its middle. t: the spot's "tide".
static func level(t: Dictionary, utc_s: float) -> float:
	var s := utc_s - _together(t)
	return float(t["moon_m"]) * cos(TAU * s / MOON_S) + float(t["sun_m"]) * cos(TAU * s / SUN_S)


## How fast the level moves: 1 the fastest it can rise, -1 fall, 0 still.
static func flow(t: Dictionary, utc_s: float) -> float:
	var s := utc_s - _together(t)
	var moon := float(t["moon_m"]) / MOON_S
	var sun := float(t["sun_m"]) / SUN_S
	return -(moon * sin(TAU * s / MOON_S) + sun * sin(TAU * s / SUN_S)) / (moon + sun)


## The next high water (or low water) after a moment.
static func turn(t: Dictionary, utc_s: float, high: bool) -> float:
	var side := 1.0 if high else -1.0
	var s := utc_s
	while not (side * flow(t, s) > 0.0 and side * flow(t, s + STEP_S) <= 0.0):
		s += STEP_S
	var end := s + STEP_S
	while end - s > 1.0:
		var mid := (s + end) * 0.5
		if side * flow(t, mid) > 0.0:
			s = mid
		else:
			end = mid
	return end


## Whether the water runs hard: at TIDE_RUNS or more of this tide's own
## strongest flow, halfway between high and low water.
static func runs(k: Dictionary, t: Dictionary, utc_s: float) -> bool:
	var now := flow(t, utc_s)
	var next := turn(t, utc_s, now > 0.0)
	var last := turn(t, next - MOON_S * 0.75, now <= 0.0)
	return absf(now) >= float(k["TIDE_RUNS"]) * absf(flow(t, (last + next) * 0.5))


## Seconds until the water runs hard: none when it does.
static func until_runs(k: Dictionary, t: Dictionary, utc_s: float) -> float:
	var wait := 0.0
	while not runs(k, t, utc_s + wait):
		wait += STEP_S
	return wait


## The share of the conditions of a place at a moment (WorldClock.at).
static func at(t: Dictionary, utc_s: float) -> Dictionary:
	return {"level_m": level(t, utc_s), "flow": flow(t, utc_s)}


## The position as the tide leaves it: deeper or shallower by the level (by
## tide_share of it where the angler moves with the water's edge, and never
## under TIDE_DEPTH_MIN of the usual depth), its current from TIDE_SLACK of
## its own at still water to all of it, and a wall drop_m higher over the sea.
static func water(k: Dictionary, position: Dictionary, tide: Dictionary) -> Dictionary:
	var out := position.duplicate()
	var rise := float(tide["level_m"]) * float(position.get("tide_share", 1.0))
	out["depth_profile"] = (position["depth_profile"] as Array).map(func(p: Dictionary) -> Dictionary:
		var usual := float(p["depth_m"])
		return {"distance_m": p["distance_m"], "depth_m": maxf(usual + rise, usual * float(k["TIDE_DEPTH_MIN"]))})
	out["current"] = float(position["current"]) * lerpf(float(k["TIDE_SLACK"]), 1.0, minf(absf(float(tide["flow"])), 1.0))
	if String(position.get("stage", "")) == "quay":
		out["drop_m"] = clampf(-rise * float(k["TIDE_WALL"]), float(k["TIDE_WALL_M"][0]), float(k["TIDE_WALL_M"][1]))
	return out


## How the flow changes what the fish eat: TIDE_FEED from still water to the
## strongest flow; 1.0 where there is no tide.
static func appetite(k: Dictionary, cond: Dictionary) -> float:
	if not cond.has("tide"):
		return 1.0
	return lerpf(float(k["TIDE_FEED"][0]), float(k["TIDE_FEED"][1]), minf(absf(float(cond["tide"]["flow"])), 1.0))


## Whether the level has moved by TIDE_STEP_M between two moments' conditions.
static func moved(k: Dictionary, before: Dictionary, now: Dictionary) -> bool:
	return before.has("tide") and now.has("tide") and absf(float(now["tide"]["level_m"]) - float(before["tide"]["level_m"])) >= float(k["TIDE_STEP_M"])


## The tide in a word or two for the player, "" where there is none.
static func words(cond: Dictionary) -> String:
	if not cond.has("tide"):
		return ""
	var f := float(cond["tide"]["flow"])
	if absf(f) < SLACK:
		return String(TranslationServer.translate("TIDE_HIGH" if float(cond["tide"]["level_m"]) > 0.0 else "TIDE_LOW"))
	return String(TranslationServer.translate("TIDE_RISING" if f > 0.0 else "TIDE_FALLING"))


## The next high and low water by the place's clock, the first to come first.
static func times(db: Dictionary, spot: Dictionary, utc_s: float) -> String:
	var t: Dictionary = spot["tide"]
	var jur := Regulations.jurisdiction(db, String(spot.get("jurisdiction", "")))
	var both: Array = [true, false].map(func(high: bool) -> Array: return [turn(t, utc_s, high), "TIDE_HIGH_AT" if high else "TIDE_LOW_AT"])
	both.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return ", ".join(both.map(func(e: Array) -> String:
		var there := fposmod(float(e[0]) + WorldClock.offset_h(jur, e[0]) * 3600.0, WorldClock.DAY_S)
		return String(TranslationServer.translate(e[1])) % WorldClock.hhmm(there / 60.0)))


## The moment the two waves are high together, in UTC seconds.
static func _together(t: Dictionary) -> float:
	return float(Time.get_unix_time_from_datetime_string(String(t["spring_high_utc"])))
