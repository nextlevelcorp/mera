class_name CastCheck
extends RefCounted
## What is right and wrong with the bait in the water, for the card beside it
## (2026-12-24, the owner: "the game should teach which fish is caught when,
## with which bait and where; catching a fish should work by that logic").
## The three questions of the angler's year (YearLessons) asked of a real
## cast: is this the fish's hour, is this its bait, is the bait where it
## feeds. Read from the same functions the bite uses, so the card and the
## water agree. Pure.

## What the bait must reach of the depth the fish feeds at (CatchModel.attraction's G).
const REACHES := 0.5
const LAYER_STEPS := 40
const LAYER_EDGE_M := 0.5   ## the layer is sampled, so its edge is not exact


## The fish to talk about, for a CatchModel context: the likeliest one here
## now that this bait suits; else the one it would suit at a better hour,
## because the bait says what the angler is after; else the likeliest one here
## now that something open to the player suits, and the bait is wrong.
## {species_id, hour, bait (true when right), best_slot, better (Baiting.best_for's
## entry, one in the bag first; for a bait on the bed that suits, what fishes
## higher; {} when there is none)}, or {} when nothing of the place feeds this
## month. closed(option) -> bool: what a level still closes.
static func pick(db: Dictionary, k: Dictionary, ctx: Dictionary, save: Dictionary, closed := Callable()) -> Dictionary:
	var cond: Dictionary = ctx["conditions"]
	var month := int(cond["month"])
	var item: Dictionary = (ctx["lure"] as Dictionary).duplicate()
	if Presentation.is_float(item):
		item["run_depth_max_m"] = 99.0   # a float can be set to any depth
	var deep := 0.0
	for p: Dictionary in ctx["position"]["depth_profile"]:
		deep = maxf(deep, float(p["depth_m"]))
	var other := {}
	var later := {}
	var on_bed := Presentation.is_bottom(item)
	var later_chance := float(k["ALMANAC_SOME"])
	for row: Dictionary in Almanac.today(db, k, ctx["spot"], month, cond["slot"], cond.get("weather", "clear"))["species"]:
		var sp := _species(db, row["species_id"])
		if float(sp["feeding_depth_min_m"]) >= deep or Almanac.is_closed(Almanac.closed_dates(row["closed_season"]), 15, month):
			continue
		var suits := Baiting.fit_of(k, item, sp) >= Baiting.GOOD_FOR_FIT
		if float(row["chance"]) >= float(k["ALMANAC_SOME"]):
			if suits:
				return _of(db, k, sp, row, save, true, true, on_bed, closed)
			if other.is_empty():
				other = _of(db, k, sp, row, save, true, false, false, closed)
				if (other["better"] as Dictionary).is_empty():
					other = {}   # nothing the player can put on yet: another fish
		elif suits:
			for e: Dictionary in ctx["spot"]["species"]:
				if e["species_id"] == sp["id"]:
					var chance := Almanac.chance_of(k, e, sp, month, {"slot": row["best_slot"], "weather": "clear"})
					if chance >= later_chance:
						later_chance = chance
						later = _of(db, k, sp, row, save, false, true, on_bed, closed)
	return other if later.is_empty() else later


## Where the bait hangs for that fish: "right", "deeper" or "higher" (where
## the fish lies), or "farther" when the water under it is too shallow.
static func depth(k: Dictionary, ctx: Dictionary, sp: Dictionary, depth_m: float, water_m: float) -> String:
	var env := CatchModel.environment(k, ctx["spot"], ctx["position"], ctx["conditions"])
	if float(CatchModel.presence(k, sp, ctx["spot"], ctx["position"], ctx["conditions"], env, water_m)["D"]) <= 0.0:
		return "farther"
	var play: Dictionary = (ctx["play"] as Dictionary).duplicate()
	play["lure_depth_m"] = depth_m
	var at := CatchModel.attraction(k, sp, ctx["lure"], play, env, water_m)
	if float(at["G"]) >= REACHES:
		return "right"
	return "deeper" if depth_m < float(at["inputs"]["feeding_from_m"]) else "higher"


## Whether this is a lure that dives only while the reel turns: it floats up
## when the reel stops, so "wait" is never the right word for it.
static func dives(lure: Dictionary) -> bool:
	return not Presentation.is_bait(lure) and float(lure["sink_rate_m_per_s"]) <= 0.0


## depth() for a bait that is being fished: was is the last answer, layer
## what layer() gives. A diving lure is judged by the depth it is heading for
## at this reel speed, and is "still" when the reel is; a sinking one that
## was called too deep is "lifting" (right, but not yet to be let go) until it
## is well back up in its layer. So following the advice never turns it round
## at once (owner, 2026-12-31).
static func fished(k: Dictionary, ctx: Dictionary, sp: Dictionary, depth_m: float, water_m: float, reel: float, was: String, layer_m: Vector2) -> String:
	var lure: Dictionary = ctx["lure"]
	if dives(lure):
		depth_m = minf(WaitSim.dive_depth(lure, maxf(reel, WaitSim.REEL_STILL + 0.01)), water_m * 0.9)
		var at := depth(k, ctx, sp, depth_m, water_m)
		return "still" if reel <= WaitSim.REEL_STILL and at != "farther" else at
	var now := depth(k, ctx, sp, depth_m, water_m)
	if now == "right" and (was == "higher" or was == "lifting") and not Presentation.is_bait(lure) and depth_m > layer_m.y - clampf((layer_m.y - layer_m.x) * 0.3, 0.5, 3.0):
		return "lifting"
	return now


## Whether an answer of fished() means the fish can take it now.
static func is_right(where: String) -> bool:
	return where == "right" or where == "lifting"


## Whether a sinking lure left alone falls out of the fish's layer.
static func falls_through(ctx: Dictionary, water_m: float, layer_m: Vector2) -> bool:
	var lure: Dictionary = ctx["lure"]
	return not Presentation.is_bait(lure) and not dives(lure) and layer_m.y + LAYER_EDGE_M < minf(float(lure["run_depth_max_m"]), water_m * 0.9)


## From where to where (m) the bait is right in this much water; INF, 0 for
## nowhere. What the card draws as the fish's layer, so it cannot disagree
## with the answer.
static func layer(k: Dictionary, ctx: Dictionary, sp: Dictionary, water_m: float) -> Vector2:
	var out := Vector2(INF, 0.0)
	for i in LAYER_STEPS + 1:
		var d := water_m * i / LAYER_STEPS
		if depth(k, ctx, sp, d, water_m) == "right":
			out = Vector2(minf(out.x, d), d)
	return out


## The one thing to do now, as a translation key: the hour first, then the
## bait, then the depth, each in the words of the tackle in hand.
## falls: the lure will sink out of the layer it is in (falls_through).
static func say(check: Dictionary, lure: Dictionary, where: String, falls := false) -> String:
	if not check["hour"]:
		return "CHECK_HOUR"
	if not check["bait"]:
		return "CHECK_BAIT"
	if where == "right":
		return "CHECK_KEEP" if dives(lure) else ("CHECK_FALLS" if falls else "CHECK_WAIT")
	if where == "lifting":
		return "CHECK_LIFT"
	if where == "still":
		return "CHECK_TURN"
	if where == "farther":
		return "CHECK_FARTHER"
	if Presentation.is_float(lure):
		return "CHECK_FLOAT_DEEPER" if where == "deeper" else "CHECK_FLOAT_HIGHER"
	if Presentation.is_bottom(lure):
		return "CHECK_OFF_BED"   # the bait stays on the bed, and the fish feeds above it
	if float(lure["sink_rate_m_per_s"]) > 0.0:
		return "CHECK_SINK" if where == "deeper" else "CHECK_REEL_UP"
	return "CHECK_FASTER" if where == "deeper" else "CHECK_SLOWER"


static func _of(db: Dictionary, k: Dictionary, sp: Dictionary, row: Dictionary, save: Dictionary, hour: bool, bait: bool, off_bed: bool, closed: Callable) -> Dictionary:
	var best := Baiting.best_for(db, k, sp, func(o: Dictionary) -> bool:
		return (off_bed and o["rig"] == Presentation.BOTTOM) or (closed.is_valid() and closed.call(o)))
	var better: Dictionary = best[0] if not best.is_empty() else {}
	var have := {}
	for o: Dictionary in Baiting.options(db, save):
		if int(o["stock"]) > 0:
			have[o["item_id"]] = true
	for b: Dictionary in best:
		if have.has(b["item_id"]):
			better = b
			break
	return {"species_id": sp["id"], "hour": hour, "bait": bait, "best_slot": row["best_slot"], "better": better}


static func _species(db: Dictionary, id: String) -> Dictionary:
	for sp: Dictionary in db["species"]:
		if sp["id"] == id:
			return sp
	return {}
