class_name BiteForecast
extends RefCounted
## How often something would take a bait or lure at a standing position in
## these conditions, when it is fished at the depth and speed that suit it
## best (2027-01-01): what the tackle box shows as fish, so that nobody casts
## for an hour where nothing takes it. Read from the same rates as the bite
## (WaitSim.bite), so the box and the water agree. Shoals and the named fish
## are not in it. Pure.

const CAST_M := 20.0                                ## a middling cast
const DEPTHS: Array[float] = [0.05, 0.3, 0.6, 1.0]   ## shares of what the lure can reach
const SPEEDS: Array[float] = [5.0, 14.0]             ## a slow and a brisk retrieve


## option: an entry of Baiting.options. {level 0..3, per_min (takes a minute),
## species_id (the one that takes most, "" for none), depth_m}.
static func of(db: Dictionary, k: Dictionary, option: Dictionary, position_id: String, conditions: Dictionary) -> Dictionary:
	var spot := FightSetup.spot_of(db, position_id)
	var play := {"float_bait": option["float_bait"], "float_depth_m": 99.0} if FightSetup.is_bait_rig(option["rig"]) else {"lure_id": option["item_id"]}
	var ctx := FightSetup.build(db, spot["species"][0]["species_id"], option["rig"], position_id, 0.5, conditions, play, k)
	var lure: Dictionary = ctx["lure"]
	var water := CatchModel.depth_at(ctx["position"]["depth_profile"], 0.0 if BoatDrift.is_boat(ctx["position"]) else CAST_M)
	var deep := water * FightSetup.BOTTOM_ON_BED if Presentation.is_bottom(lure) else minf(float(lure["run_depth_max_m"]), water * 0.9)
	# Only the fish that are here now need the long sum.
	var env := CatchModel.environment(k, spot, ctx["position"], conditions)
	var fish: Array = (db["species"] as Array).filter(func(sp: Dictionary) -> bool:
		return (spot["species"] as Array).any(func(e: Dictionary) -> bool: return e["species_id"] == sp["id"]) \
				and float(CatchModel.presence(k, sp, spot, ctx["position"], conditions, env, water)["presence"]) > 0.0)
	var best := {"level": 0, "per_min": 0.0, "species_id": "", "depth_m": deep}
	for share: float in ([1.0] if Presentation.is_bottom(lure) else DEPTHS):
		for speed: float in ([1.0] if Presentation.is_bait(lure) else SPEEDS):
			ctx["play"]["lure_depth_m"] = deep * share
			ctx["play"]["retrieve_speed"] = speed
			var sum := 0.0
			var most := 0.0
			var who := ""
			for sp: Dictionary in fish:
				var b := WaitSim.bite(k, ctx, sp, water)
				var rate := 60.0 * float(b["rate_interest"]) * float(b["commit"]) * float(b["mouth"])
				sum += rate
				if rate > most:
					most = rate
					who = sp["id"]
			if sum > float(best["per_min"]):
				best = {"level": 0, "per_min": sum, "species_id": who, "depth_m": deep * share}
	for minutes: float in k["BITE_LEVELS_MIN"]:
		best["level"] += 1 if float(best["per_min"]) * minutes >= 1.0 else 0
	return best
