class_name Gear
extends RefCounted
## The outfit in hand (2026-12-23): each rig's rod and reel in three grades,
## and the leader between line and hook. A better outfit is an item of the
## bag under its rod's id; the best one owned is the one fished with. The
## rig's own leader costs nothing; a steel one is bought by the piece, stops
## teeth and shows more in the water. Pure functions over the save and the
## database; the values are design fills (data_model.md 5.2).

const GRADES := 3
const LEADER := "wire_leader"


## The rod of a rig in a grade: "spin_rod", "spin_rod_2", "spin_rod_3".
static func rod_id(rig: String, grade: int) -> String:
	return _id(rig, "rod", grade)


## The rod or reel of a rig in a grade, or the rig's own when there is none.
static func part(database: Dictionary, kind: String, rig: String, grade: int) -> Dictionary:
	var found := FightSetup._by_id(database[kind], _id(rig, kind, grade))
	return found if not found.is_empty() else FightSetup._by_id(database[kind], _id(rig, kind, 1))


## The best grade of this rig's outfit in the bag; 1 is the one everybody has.
static func grade_of(save: Dictionary, rig: String) -> int:
	for grade in range(GRADES, 1, -1):
		if Inventory.count(save, rod_id(rig, grade)) > 0:
			return grade
	return 1


## True when a steel leader can go on this rig.
static func takes_wire(database: Dictionary, rig: String) -> bool:
	return (FightSetup._by_id(database["leader"], LEADER).get("rigs", []) as Array).has(rig)


## What an outfit gives over the one a grade below it, for the shop:
## {cast_m, strike_s, drag_kg}. The cast is the rig's first lure's, the drag
## is what can be set before a run's jerk breaks the line on open ground.
static func gains(k: Dictionary, database: Dictionary, rig: String, grade: int) -> Dictionary:
	var now := _measure(k, database, rig, grade)
	var before := _measure(k, database, rig, grade - 1)
	return {"cast_m": now["cast_m"] - before["cast_m"], "strike_s": now["strike_s"] - before["strike_s"], "drag_kg": now["drag_kg"] - before["drag_kg"]}


static func _measure(k: Dictionary, database: Dictionary, rig: String, grade: int) -> Dictionary:
	var rod := part(database, "rod", rig, grade)
	var angler: Dictionary = database["angler"][0]
	var open := {"id": "", "structure": 1.0, "platform_height_m": 0.0, "exposure": 1.0}
	open.merge(database["spot"][0]["positions"][0])
	var cast := CatchModel.cast(k, rod, FightSetup.lure_of(database, rig, {}), angler, open, {"wind_ms": 0.0, "wind_dir": "N"}, 1.0)
	var line: Dictionary = part(database, "line", rig, 1)
	var leader: Dictionary = part(database, "leader", rig, 1)
	var knot := float(k["KNOT_BASE"]) + float(k["KNOT_SKILL"]) * CatchModel.n(float(angler["knot_strength"]))
	var jerk := 1.0 + float(k["SPIKE"]) * (1.0 - CatchModel.n(float(part(database, "reel", rig, grade)["smoothness"])))
	return {"cast_m": float(cast["cast_max_m"]), "strike_s": float(k["TW_SENS"]) * CatchModel.n(float(rod["sensitivity"])),
		"drag_kg": minf(float(line["breaking_strain_kg"]), float(leader["breaking_strain_kg"])) * knot / jerk}


static func _id(rig: String, kind: String, grade: int) -> String:
	return "%s_%s" % [rig, kind] if grade <= 1 else "%s_%s_%d" % [rig, kind, grade]
