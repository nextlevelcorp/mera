class_name Baiting
extends RefCounted
## Baiting the hook by hand (roadmap R20, owner decisions D9 and 2026-11-20:
## "really put the bait on: choose it first, then put it on by hand, with
## realistic mechanics"). The angler first picks a bait or lure from the bag
## (which also picks the rig it goes on), then makes the real movements on a
## close-up of the hook: each kind has two or three strokes. A trace stroke
## is a path the hook point must follow (threading a shrimp from the tail,
## a soft plastic along its centre, a snap onto a lure's eye); a hold stroke
## asks for a steady thumb on a wriggling live fish. Each stroke scores 0..1;
## the baiting quality is their mean, which the session uses (a well-baited
## hook holds on the cast and against a nibbling fish and looks natural; a
## live fish tires more slowly). Pure: the screen draws and sends the finger
## positions in the work area's own 0..1 coordinates. Paths are design fills.

## The work area is 1 wide and ASPECT high (a landscape close-up).
const ASPECT := 0.56
## A trace counts as finished when the point got this far along its path.
const FINISH := 0.92
## A steady hand (2026-11-21): the point ignores finger tremble smaller than
## this (work units), so a shaking thumb does not shake the hook.
const STEADY := 0.006
## How well a bait must fit a species to be named as good for it.
const GOOD_FOR_FIT := 0.3

## Strokes per kind: {key, type "trace" (path, tol) or "hold" (at, hold_s, tol)}.
const STROKES := {
	"shrimp": [
		{"key": "BAIT_STEP_SHRIMP_PEEL", "type": "trace", "tol": 0.06, "path": [Vector2(0.80, 0.36), Vector2(0.88, 0.30)]},
		{"key": "BAIT_STEP_SHRIMP_THREAD", "type": "trace", "tol": 0.045, "path": [Vector2(0.78, 0.33), Vector2(0.68, 0.37), Vector2(0.56, 0.38), Vector2(0.45, 0.35), Vector2(0.37, 0.29)]},
		{"key": "BAIT_STEP_SHRIMP_HIDE", "type": "trace", "tol": 0.035, "path": [Vector2(0.37, 0.29), Vector2(0.33, 0.22)]},
	],
	"live": [
		{"key": "BAIT_STEP_LIVE_HOLD", "type": "hold", "at": Vector2(0.40, 0.33), "hold_s": 1.2, "tol": 0.08},
		{"key": "BAIT_STEP_LIVE_HOOK", "type": "trace", "tol": 0.03, "path": [Vector2(0.56, 0.17), Vector2(0.56, 0.29)]},
	],
	"soft_plastic": [
		{"key": "BAIT_STEP_SOFT_LINE_UP", "type": "trace", "tol": 0.05, "path": [Vector2(0.20, 0.16), Vector2(0.27, 0.28)]},
		{"key": "BAIT_STEP_SOFT_THREAD", "type": "trace", "tol": 0.028, "path": [Vector2(0.27, 0.28), Vector2(0.46, 0.28)]},
		{"key": "BAIT_STEP_SOFT_STRAIGHT", "type": "trace", "tol": 0.03, "path": [Vector2(0.46, 0.28), Vector2(0.50, 0.20)]},
	],
	"ragworm": [
		{"key": "BAIT_STEP_WORM_HOLD", "type": "hold", "at": Vector2(0.33, 0.30), "hold_s": 0.9, "tol": 0.08},
		{"key": "BAIT_STEP_WORM_THREAD", "type": "trace", "tol": 0.035, "path": [Vector2(0.27, 0.30), Vector2(0.36, 0.31), Vector2(0.46, 0.33), Vector2(0.56, 0.32)]},
		{"key": "BAIT_STEP_WORM_TAIL", "type": "trace", "tol": 0.035, "path": [Vector2(0.56, 0.32), Vector2(0.60, 0.23)]},
	],
	"mussel": [
		{"key": "BAIT_STEP_MUSSEL_OPEN", "type": "trace", "tol": 0.05, "path": [Vector2(0.80, 0.34), Vector2(0.72, 0.41), Vector2(0.60, 0.43), Vector2(0.48, 0.41), Vector2(0.32, 0.35)]},
		{"key": "BAIT_STEP_MUSSEL_HOOK", "type": "trace", "tol": 0.03, "path": [Vector2(0.31, 0.36), Vector2(0.39, 0.38), Vector2(0.48, 0.40), Vector2(0.55, 0.42)]},
		{"key": "BAIT_STEP_MUSSEL_TIE", "type": "trace", "tol": 0.05, "path": [Vector2(0.36, 0.20), Vector2(0.41, 0.38), Vector2(0.47, 0.20), Vector2(0.53, 0.38), Vector2(0.59, 0.20)]},
	],
	"minnow": [
		{"key": "BAIT_STEP_SNAP_OPEN", "type": "trace", "tol": 0.04, "path": [Vector2(0.30, 0.30), Vector2(0.33, 0.20)]},
		{"key": "BAIT_STEP_SNAP_CLIP", "type": "trace", "tol": 0.03, "path": [Vector2(0.33, 0.20), Vector2(0.43, 0.25), Vector2(0.49, 0.29)]},
	],
	"sabiki": [
		{"key": "BAIT_STEP_SABIKI_UNWIND", "type": "trace", "tol": 0.05, "path": [Vector2(0.62, 0.28), Vector2(0.56, 0.16), Vector2(0.44, 0.13), Vector2(0.36, 0.22), Vector2(0.38, 0.36), Vector2(0.50, 0.42), Vector2(0.62, 0.36)]},
		{"key": "BAIT_STEP_SABIKI_WEIGHT", "type": "trace", "tol": 0.035, "path": [Vector2(0.50, 0.42), Vector2(0.50, 0.52)]},
	],
}


## The kind of baiting a natural bait (baits.json) needs.
static func bait_kind(bait: Dictionary) -> String:
	if bait.has("from_species"):
		return "live"
	return {"worm": "ragworm", "shellfish": "mussel"}.get(String(bait.get("type", "")), "shrimp")


## The kind of baiting a lure (lures.json) needs.
static func kind_of(lure: Dictionary) -> String:
	var t := String(lure.get("type", ""))
	if t == "sabiki":
		return "sabiki"
	if t == "soft_plastic":
		return "soft_plastic"
	return "minnow"   # everything else clips onto a snap by its eye


static func strokes(kind: String) -> Array:
	return STROKES[kind]


## What can go on the hook, for the choosing step: one entry per lure of a
## rig and per bait on each bait rig (under a float, on the bottom), with how
## many are in the bag. {rig, float_bait (a bait rig's bait id, else ""),
## item_id, name_key, kind, stock}.
static func options(database: Dictionary, save: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rig: String in FightSetup.TACKLES:
		if FightSetup.is_bait_rig(rig):
			for bait: Dictionary in database.get("bait", []):
				out.append({"rig": rig, "float_bait": String(bait["id"]), "item_id": String(bait["id"]), "name_key": String(bait["name_key"]),
					"kind": bait_kind(bait), "stock": Presentation.bait_stock(save, bait, database["species"])})
		else:
			for lure: Dictionary in FightSetup.lures_of(database, rig):
				out.append({"rig": rig, "float_bait": "", "item_id": String(lure["id"]), "name_key": String(lure["name_key"]), "kind": kind_of(lure), "stock": Inventory.count(save, lure["id"])})
	return out


## The species a bait or lure suits, best first, as name keys for the
## choosing step's "good for" line (2026-11-21; ranked since U7): what it
## offers against the diet, its size and its hook against the mouth, and
## whether it reaches the depth they feed at. With `here` (species ids) only
## those of the place count.
static func good_for(database: Dictionary, k: Dictionary, option: Dictionary, here: Array = []) -> Array[String]:
	var item := item_of(database, option)
	var rows: Array = []
	for sp: Dictionary in database.get("species", []):
		if not here.is_empty() and not sp["id"] in here:
			continue
		var fit := fit_of(k, item, sp)
		if fit >= GOOD_FOR_FIT:
			rows.append([fit, rows.size(), String(sp["name_key"])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var out: Array[String] = []
	for r: Array in rows:
		out.append(r[2])
	return out


## The other way round: what to put on for a species, best first, each bait
## or lure once on the rig that suits it best: [{item_id, name_key, rig, fit,
## rank}]. The rank is the fit, less for one that does not get down to the
## middle of the water the fish feeds in. leave_out(option) -> bool drops
## some (what a level still closes).
static func best_for(database: Dictionary, k: Dictionary, sp: Dictionary, leave_out := Callable()) -> Array[Dictionary]:
	var best := {}
	for o: Dictionary in options(database, SaveGame.fresh()):
		if leave_out.is_valid() and leave_out.call(o):
			continue
		var item := item_of(database, o)
		var fit := fit_of(k, item, sp)
		var shallow := float(sp["feeding_depth_min_m"])
		var half := maxf(0.5 * (float(sp["feeding_depth_max_m"]) - shallow), 0.5)
		var rank := fit * lerpf(float(k["BAIT_RANK_SHALLOW"]), 1.0, clampf((float(item["run_depth_max_m"]) + float(item.get("call_m", 0.0)) - shallow) / half, 0.0, 1.0))
		if fit >= GOOD_FOR_FIT and rank > float((best.get(o["item_id"], {}) as Dictionary).get("rank", 0.0)):
			best[o["item_id"]] = {"item_id": o["item_id"], "name_key": o["name_key"], "rig": o["rig"], "fit": fit, "rank": rank}
	var out: Array[Dictionary] = []
	out.assign(best.values())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] > b["rank"] if a["rank"] != b["rank"] else String(a["item_id"]) < String(b["item_id"]))
	return out


## The first few of best_for, one for each rig before a second for any: ways
## to fish for it, not three of the same.
static func ways_for(best: Array[Dictionary], most: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	var rigs := {}
	for b: Dictionary in best:
		(rest if rigs.has(b["rig"]) else out).append(b)
		rigs[b["rig"]] = true
	out.append_array(rest)
	return out.slice(0, most)


## An option as it hangs in the water, on as deep a float as it needs.
static func item_of(database: Dictionary, option: Dictionary) -> Dictionary:
	return FightSetup.lure_of(database, option["rig"], {"float_bait": option["float_bait"], "lure_id": option["item_id"], "float_depth_m": 99.0})


## How well a bait or lure suits a species, 0..1.
static func fit_of(k: Dictionary, item: Dictionary, sp: Dictionary) -> float:
	var squid_jig := String(item["hook_pattern"]) == "squid_jig"
	# A squid is landed on a squid jig's pins and a fish on a hook (CatchModel.hook).
	if bool(sp.get("cephalopod", false)) != squid_jig:
		return 0.0
	var food := CatchModel.diet_fit(k, sp, item["imitates"])
	if food <= float(k["DIET_MISS"]):
		return 0.0
	if float(item["run_depth_max_m"]) + float(item.get("call_m", 0.0)) < float(sp["feeding_depth_min_m"]):
		return 0.0
	var gape := float(sp["mouth_gape_mm"])
	var fit := food * CatchModel.band(float(item["length_cm"]), float(k["SIZE_LO"]) * gape / 10.0, float(k["SIZE_HI"]) * gape / 10.0, float(k["SIZE_M"]) * gape / 10.0)
	if not squid_jig:
		fit *= CatchModel.band(float(item["hook_gape_mm"]), float(k["GAPE_LO"]) * gape, float(k["GAPE_HI"]) * gape, float(k["GAPE_M"]) * gape)
	return fit


## Distance from a point to a polyline, and how far along it (0..1) the
## nearest point lies.
static func nearest_on(path: Array, p: Vector2) -> Dictionary:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i] as Vector2).distance_to(path[i - 1])
	var best := INF
	var best_s := 0.0
	var walked := 0.0
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var seg := b - a
		var t := clampf((p - a).dot(seg) / maxf(seg.length_squared(), 1e-9), 0.0, 1.0)
		var d := p.distance_to(a + seg * t)
		if d < best:
			best = d
			best_s = (walked + seg.length() * t) / maxf(total, 1e-9)
		walked += seg.length()
	return {"distance": best, "along": best_s}


## True when a touch at p may start this trace (close to its start).
static func starts_trace(stroke: Dictionary, p: Vector2) -> bool:
	return p.distance_to(stroke["path"][0]) <= float(stroke["tol"]) * 2.5


## Where a paused trace picks up again: the point on the path as far as the
## samples got (the thumb may lift and come back, 2026-11-21).
static func resume_point(stroke: Dictionary, samples: Array) -> Vector2:
	var progress := float(trace_score(stroke, samples)["progress"]) if not samples.is_empty() else 0.0
	return point_at(stroke["path"], progress)


## True when a touch at p may carry on a paused trace.
static func resumes_trace(stroke: Dictionary, samples: Array, p: Vector2) -> bool:
	return p.distance_to(resume_point(stroke, samples)) <= float(stroke["tol"]) * 2.5


## The point a share s (0..1) along a polyline, and its direction there.
static func point_at(path: Array, s: float) -> Vector2:
	return _walk(path, s)[0]


static func tangent_at(path: Array, s: float) -> Vector2:
	return _walk(path, s)[1]


static func _walk(path: Array, s: float) -> Array:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i] as Vector2).distance_to(path[i - 1])
	var want := clampf(s, 0.0, 1.0) * total
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var seg := a.distance_to(b)
		if want <= seg or i == path.size() - 1:
			return [a.lerp(b, clampf(want / maxf(seg, 1e-9), 0.0, 1.0)), (b - a).normalized()]
		want -= seg
	return [path[0], Vector2.RIGHT]


## The hook's point after a new finger sample: still for a tremble, on the
## finger for a real move (no lag, so the point never trails the thumb).
static func steady(point: Vector2, finger: Vector2) -> Vector2:
	return point if point.distance_to(finger) < STEADY else finger


## A trace's score from the finger's samples: accuracy (1 on the path, 0 at
## the tolerance and beyond, averaged) times how far along it got (full
## marks at FINISH). {score, accuracy, progress, finished}.
static func trace_score(stroke: Dictionary, samples: Array) -> Dictionary:
	if samples.is_empty():
		return {"score": 0.0, "accuracy": 0.0, "progress": 0.0, "finished": false}
	var tol := float(stroke["tol"])
	var acc := 0.0
	var progress := 0.0
	for p: Vector2 in samples:
		var n := nearest_on(stroke["path"], p)
		acc += clampf(1.0 - float(n["distance"]) / tol, 0.0, 1.0)
		# Progress only counts while the point is on the path.
		if float(n["distance"]) <= tol * 1.5:
			progress = maxf(progress, float(n["along"]))
	acc /= samples.size()
	return {"score": acc * clampf(progress / FINISH, 0.0, 1.0), "accuracy": acc, "progress": progress, "finished": progress >= FINISH}


## A hold's score: how long the thumb stayed on the fish (full at hold_s)
## times how steady it was (the mean distance from where it should hold).
static func hold_score(stroke: Dictionary, held_s: float, samples: Array) -> Dictionary:
	var tol := float(stroke["tol"])
	var steady := 0.0
	for p: Vector2 in samples:
		steady += clampf(1.0 - p.distance_to(stroke["at"]) / tol, 0.0, 1.0)
	steady = steady / samples.size() if not samples.is_empty() else 0.0
	var time := clampf(held_s / float(stroke["hold_s"]), 0.0, 1.0)
	return {"score": time * steady, "finished": time >= 1.0}


## The baiting quality from the strokes' scores.
static func quality(scores: Array) -> float:
	if scores.is_empty():
		return 0.0
	var total := 0.0
	for s: float in scores:
		total += s
	return total / scores.size()


## The word the result shows: good, fair or poor.
static func rating_key(q: float) -> String:
	if q >= 0.75:
		return "BAIT_RESULT_GOOD"
	if q >= 0.4:
		return "BAIT_RESULT_FAIR"
	return "BAIT_RESULT_POOR"

