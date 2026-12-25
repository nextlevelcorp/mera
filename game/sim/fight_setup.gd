class_name FightSetup
extends RefCounted
## Builds the context of a fight (the same dictionary CatchModel and FightSim
## take) from a loaded database. Used by the fight screen with the demo data.

const TACKLES := ["lrf", "spin", "capari", "float", "bottom", "egi"]
## The float rig fishes this bait under this float (R12).
const FLOAT_BAIT := "shrimp"
const FLOAT_RIG := "float_rig"
## The bottom rig lays the same baits on the bottom under this sinker.
const BOTTOM_RIG := "bottom_rig"
## A bait on the bottom lies at this share of the water's depth (the sinker
## and the hook length keep it just off the bed).
const BOTTOM_ON_BED := 0.97

## database: DataStore.load_all(...)["database"]; species_id, tackle (lrf or
## spin), position_id; u is a 0..1 draw for the fish size. play_overrides
## replaces play values (cast_m, hook_distance_m, timing_quality) with what
## happened in the cast and the strike.
static func build(database: Dictionary, species_id: String, tackle: String, position_id: String, u: float, conditions: Dictionary, play_overrides: Dictionary = {}, k: Dictionary = {}) -> Dictionary:
	var spot: Dictionary = spot_of(database, position_id)
	var position: Dictionary = {}
	for p: Dictionary in spot["positions"]:
		if p["id"] == position_id:
			position = p
	if spot.has("tide") and conditions.has("tide") and not k.is_empty():
		position = Tide.water(k, position, conditions["tide"])
	var species := _by_id(database["species"], species_id)
	var grade := int(play_overrides.get("gear", 1))
	var rod := Gear.part(database, "rod", tackle, grade)
	var reel := Gear.part(database, "reel", tackle, grade)
	var ctx := {
		"species": species, "spot": spot, "position": position,
		"rod": rod, "reel": reel,
		"line": _by_id(database["line"], "%s_line" % tackle),
		"leader": _by_id(database["leader"], String(play_overrides.get("leader_id", "%s_leader" % tackle))),
		"lure": lure_of(database, tackle, play_overrides),
		"angler": database["angler"][0],
		"conditions": conditions,
		"play": {
			"cast_m": 20.0, "lure_depth_m": 3.0, "retrieve_speed": 11.0, "timing_quality": 0.8,
			"fish_length_cm": FightController.draw_length_cm(species, u),
			"drag_kg": float(reel["drag_max_kg"]) / 3.0, "hook_distance_m": 26.0,
		},
	}
	if play_overrides.has("rig_quality"):
		ctx["lure"] = (ctx["lure"] as Dictionary).duplicate()
		ctx["lure"]["rig_quality"] = float(play_overrides["rig_quality"])
	if tackle == "float":
		# The bait waits at the float's depth and barely moves.
		ctx["play"]["lure_depth_m"] = ctx["lure"]["run_depth_max_m"]
		ctx["play"]["retrieve_speed"] = 1.0
	elif tackle == "bottom":
		ctx["play"]["retrieve_speed"] = 1.0
	(ctx["play"] as Dictionary).merge(play_overrides, true)
	if tackle == "bottom" and not play_overrides.has("lure_depth_m"):
		# The bait lies still on the bottom where the cast put it.
		ctx["play"]["lure_depth_m"] = CatchModel.depth_at(position["depth_profile"], float(ctx["play"]["cast_m"])) * BOTTOM_ON_BED
	ctx["play"].erase("float_depth_m")
	ctx["play"].erase("float_bait")
	ctx["play"].erase("float_vigor")
	ctx["play"].erase("rig_quality")
	ctx["play"].erase("lure_id")
	ctx["play"].erase("gear")
	ctx["play"].erase("leader_id")
	return ctx


## The lure-shaped record of a rig: its lure (lure_id), or the bait (float_bait)
## under its float or on the bottom.
static func lure_of(database: Dictionary, tackle: String, play_overrides: Dictionary) -> Dictionary:
	match tackle:
		"float":
			return float_lure(database, play_overrides)
		"bottom":
			var bait := _by_id(database.get("bait", []), String(play_overrides.get("float_bait", FLOAT_BAIT)))
			return Presentation.bottom_lure(bait, _by_id(database.get("sinker", []), BOTTOM_RIG), float(play_overrides.get("float_vigor", 1.0)))
	var wanted := String(play_overrides.get("lure_id", ""))
	return _by_id(database["lure"], wanted if wanted != "" else lure_id(tackle))


## The lures this rig can cast, in lures.json order; none for a bait rig.
static func lures_of(database: Dictionary, tackle: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in database.get("lure", []):
		if String(l.get("rig", "")) == tackle:
			out.append(l)
	return out


## True for a rig that fishes a natural bait (the float and the bottom rig).
static func is_bait_rig(tackle: String) -> bool:
	return tackle == "float" or tackle == "bottom"


## The float rig's lure-shaped record; play_overrides may carry float_depth_m.
static func float_lure(database: Dictionary, play_overrides: Dictionary = {}) -> Dictionary:
	var f := _by_id(database.get("float", []), FLOAT_RIG)
	var depth := float(play_overrides.get("float_depth_m", f["depth_default_m"]))
	var bait := String(play_overrides.get("float_bait", FLOAT_BAIT))
	return Presentation.float_lure(_by_id(database.get("bait", []), bait), f, depth, float(play_overrides.get("float_vigor", 1.0)))


## The spot that has this position (position ids are unique across spots);
## the first spot for an unknown id.
static func spot_of(database: Dictionary, position_id: String) -> Dictionary:
	for s: Dictionary in database["spot"]:
		for p: Dictionary in s["positions"]:
			if p["id"] == position_id:
				return s
	return database["spot"][0]


## The item a rig starts with: its first lure, or the bait of a bait rig.
static func lure_id(tackle: String) -> String:
	return {"lrf": "lrf_soft", "spin": "spin_minnow", "capari": "capari_rig", "float": FLOAT_BAIT, "bottom": FLOAT_BAIT, "egi": "egi_jig"}.get(tackle, "lrf_soft")


static func _by_id(records: Array, id: String) -> Dictionary:
	for r: Dictionary in records:
		if r["id"] == id:
			return r
	return {}
