class_name Challenge
extends RefCounted
## A link challenge (owner, 2026-12-12: multiplayer starts as links, no
## server). One angler fishes a fixed place, rig and set of conditions for a
## fixed number of casts, then shares a link that carries the same setup and
## their score. A friend who opens it fishes the very same water: the
## session's seeds follow the cast count (FishingSession), so the fish are
## the same and only the angling differs. Nothing is sent anywhere: the link
## is the whole state, and the player chooses where it goes. Pure and seeded.
##
## The code is plain text with dots, short enough for a chat:
## 1.spot.position.rig.month.hour.slot.wind_dir.wind_half_ms[.score_g.best_mm]

const VERSION := "1"
const SLOTS: Array[String] = ["dawn", "day", "evening", "night"]
const MAX_SCORE_G := 10000000


## A challenge at a spot, position and rig under these conditions (slot,
## month, wind_dir, wind_ms and the hour if known). No score yet.
static func make(spot_id: String, position_id: String, rig: String, conditions: Dictionary) -> Dictionary:
	return {
		"spot_id": spot_id, "position_id": position_id, "rig": rig,
		"month": int(conditions["month"]), "hour": int(conditions.get("hour", 12)),
		"slot": String(conditions["slot"]), "wind_dir": String(conditions["wind_dir"]),
		"wind_ms": snappedf(float(conditions["wind_ms"]), 0.5),
	}


## The conditions a challenge is fished under. No minute: the clock does not
## move them during the visit (FishingScreen.setup), so both anglers fish the
## same water from the first cast to the last.
static func conditions_of(ch: Dictionary) -> Dictionary:
	return {"slot": ch["slot"], "month": ch["month"], "hour": ch["hour"], "wind_dir": ch["wind_dir"], "wind_ms": ch["wind_ms"]}


## The code for a link; with_score adds the angler's score and best fish.
static func encode(ch: Dictionary, with_score := false) -> String:
	var parts: Array[String] = [VERSION, ch["spot_id"], ch["position_id"], ch["rig"],
		str(ch["month"]), str(ch["hour"]), ch["slot"], ch["wind_dir"], str(int(round(float(ch["wind_ms"]) * 2.0)))]
	if with_score:
		parts.append(str(int(ch.get("score_g", 0))))
		parts.append(str(int(ch.get("best_mm", 0))))
	return ".".join(parts)


## The challenge in a code, or {} when the code is not one this game can
## fish: an unknown version, place, position, rig or value out of range. A
## boat is never a challenge's position: it drifts (R23).
static func decode(db: Dictionary, code: String) -> Dictionary:
	var p := code.strip_edges().split(".")
	if p.size() != 9 and p.size() != 11:
		return {}
	if p[0] != VERSION:
		return {}
	var spot := {}
	for s: Dictionary in db.get("spot", []):
		if String(s["id"]) == p[1]:
			spot = s
	if spot.is_empty():
		return {}
	var position := {}
	for pos: Dictionary in spot["positions"]:
		if String(pos["id"]) == p[2]:
			position = pos
	if position.is_empty() or BoatDrift.is_boat(position):
		return {}
	if not p[3] in FightSetup.TACKLES or not p[6] in SLOTS or not p[7] in CatchModel.WIND_DIRECTIONS:
		return {}
	for i in [4, 5, 8]:
		if not p[i].is_valid_int():
			return {}
	var month := p[4].to_int()
	var hour := p[5].to_int()
	var wind_half := p[8].to_int()
	if month < 1 or month > 12 or hour < 0 or hour > 23 or wind_half < 1 or wind_half > 24:
		return {}
	var ch := {"spot_id": p[1], "position_id": p[2], "rig": p[3], "month": month, "hour": hour,
		"slot": p[6], "wind_dir": p[7], "wind_ms": wind_half / 2.0}
	if p.size() == 11:
		if not p[9].is_valid_int() or not p[10].is_valid_int():
			return {}
		var score := p[9].to_int()
		var best := p[10].to_int()
		if score < 0 or score > MAX_SCORE_G or best < 0 or best > 100000:
			return {}
		ch["score_g"] = score
		ch["best_mm"] = best
	return ch


## Whether a challenge code carries a rival's score to beat.
static func has_rival(ch: Dictionary) -> bool:
	return ch.has("score_g")


## A trip's score: the total weight landed in grams and the longest fish in
## millimetres (the tie-break). Fish put back count: they were landed.
static func score(trip: Dictionary) -> Dictionary:
	var grams := 0.0
	var best := 0.0
	for c: Dictionary in trip.get("catches", []):
		grams += float(c["weight_kg"]) * 1000.0
		best = maxf(best, float(c["length_cm"]) * 10.0)
	return {"score_g": int(round(grams)), "best_mm": int(round(best))}


## "win", "lose" or "tie" of mine against theirs ({score_g, best_mm}).
static func verdict(mine: Dictionary, theirs: Dictionary) -> String:
	for key: String in ["score_g", "best_mm"]:
		var a := int(mine.get(key, 0))
		var b := int(theirs.get(key, 0))
		if a != b:
			return "win" if a > b else "lose"
	return "tie"


## Casts left of a challenge of this many casts after so many.
static func casts_left(limit: int, casts: int) -> int:
	return maxi(limit - casts, 0)
