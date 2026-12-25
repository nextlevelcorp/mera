class_name Baiting
extends RefCounted
## Baiting the hook by hand (roadmap R20; made again 2026-12-25, owner: "the
## logic of it is hard to see; more realistic and logical"). One idea for
## every bait: the hook lies still in one hand and the other pushes the bait
## onto its wire. The rules are the real ones and can be seen:
##   thread  the bait slips off again until it is past the barb, tears when it
##           is shoved, and sits right with its head at the mark; pushed past
##           it, it bunches up
##   hold    a live thing calms down in a still hand
##   slide   a movement that only has to be made: a shell off, a snap shut
##   wind    a thread goes round as often as the finger does
## Only a thread and a hold can go wrong and are scored, 0..1; the baiting
## quality is their mean, which the session uses (a well-baited hook holds on
## the cast and against a nibbling fish and looks natural; a live fish tires
## more slowly). Pure: the bench draws and sends how far the finger moved, in
## board widths. Shapes are design fills; the numbers are in constants.json.

## The board is 1 wide and ASPECT high (a landscape close-up).
const ASPECT := 0.56
## How far before the hook's point a bait lies at first.
const GAP := 0.08
## How well a bait must fit a species to be named as good for it.
const GOOD_FOR_FIT := 0.3

## The hook on the board, its eye up and its point to the right of the shank:
## the shank's x, the bend's radius and where it starts, the arm from the bend
## up to the point, and how high the eye is.
const HOOK := {"x": 0.39, "r": 0.09, "y": 0.43, "arm": 0.12, "eye": 0.12}
const JIG_HOOK := {"x": 0.42, "r": 0.06, "y": 0.38, "arm": 0.08, "eye": 0.12}
## How a bait trails from the point it is pushed onto, as steps from there:
## behind the hand along the board, and hanging free once the point is out.
const TRAIL := [Vector2(0.0, -0.05), Vector2(0.015, -0.10), Vector2(0.06, -0.135), Vector2(0.13, -0.14), Vector2(0.21, -0.12), Vector2(0.29, -0.08),
	Vector2(0.35, -0.02), Vector2(0.38, 0.06), Vector2(0.38, 0.14), Vector2(0.33, 0.20), Vector2(0.23, 0.205)]
const TRAIL_OUT := [Vector2(0.03, 0.012), Vector2(0.08, 0.025), Vector2(0.13, 0.015), Vector2(0.18, 0.03), Vector2(0.23, 0.06), Vector2(0.30, 0.07), Vector2(0.38, 0.05)]
const TAIL_OUT_AT := 0.07   ## where on the wire the tail leaves it, behind the barb

## Strokes per kind. "mark" is where a bait's head belongs, in board widths of
## wire from the point; "soft" is how easily it tears.
const STROKES := {
	"shrimp": [
		{"key": "BAIT_STEP_SHRIMP_PEEL", "type": "slide", "path": [Vector2(0.565, 0.23), Vector2(0.51, 0.25), Vector2(0.47, 0.32)]},
		{"key": "BAIT_STEP_SHRIMP_THREAD", "type": "thread", "mark": 0.50, "soft": 0.7},
		{"key": "BAIT_STEP_SHRIMP_HIDE", "type": "slide", "path": [Vector2(0.57, 0.29), Vector2(0.65, 0.38)]},
	],
	"live": [
		{"key": "BAIT_STEP_LIVE_HOLD", "type": "hold", "at": Vector2(0.33, 0.30), "hold_s": 1.2},
		{"key": "BAIT_STEP_LIVE_HOOK", "type": "slide", "path": [Vector2(0.60, 0.13), Vector2(0.565, 0.30)]},
	],
	"soft_plastic": [
		{"key": "BAIT_STEP_SOFT_THREAD", "type": "thread", "mark": 0.448, "soft": 0.3},
		{"key": "BAIT_STEP_SOFT_STRAIGHT", "type": "slide", "path": [Vector2(0.60, 0.20), Vector2(0.56, 0.40), Vector2(0.44, 0.50)]},
	],
	"ragworm": [
		{"key": "BAIT_STEP_WORM_HOLD", "type": "hold", "at": Vector2(0.60, 0.18), "hold_s": 0.9},
		{"key": "BAIT_STEP_WORM_THREAD", "type": "thread", "mark": 0.57, "soft": 1.0},
		{"key": "BAIT_STEP_WORM_TAIL", "type": "slide", "path": [Vector2(0.57, 0.28), Vector2(0.66, 0.38)]},
	],
	"mussel": [
		{"key": "BAIT_STEP_MUSSEL_OPEN", "type": "slide", "path": [Vector2(0.84, 0.35), Vector2(0.76, 0.41), Vector2(0.62, 0.43), Vector2(0.48, 0.41), Vector2(0.36, 0.36)]},
		{"key": "BAIT_STEP_MUSSEL_HOOK", "type": "thread", "mark": 0.37, "soft": 0.8},
		{"key": "BAIT_STEP_MUSSEL_TIE", "type": "wind", "at": Vector2(0.48, 0.44), "turns": 3},
	],
	"minnow": [
		{"key": "BAIT_STEP_SNAP_OPEN", "type": "slide", "path": [Vector2(0.42, 0.27), Vector2(0.39, 0.36)]},
		{"key": "BAIT_STEP_SNAP_CLIP", "type": "slide", "path": [Vector2(0.56, 0.37), Vector2(0.47, 0.32), Vector2(0.395, 0.262)]},
		{"key": "BAIT_STEP_SNAP_SHUT", "type": "slide", "path": [Vector2(0.39, 0.36), Vector2(0.42, 0.27)]},
	],
	"sabiki": [
		{"key": "BAIT_STEP_SABIKI_UNWIND", "type": "slide", "path": [Vector2(0.42, 0.42), Vector2(0.88, 0.42)]},
		{"key": "BAIT_STEP_SABIKI_WEIGHT", "type": "slide", "path": [Vector2(0.70, 0.20), Vector2(0.88, 0.42)]},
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


# ------------------------------------------------------------------ the shapes

## The hook's wire from its point round the bend and up the shank to the eye.
static func wire(kind: String) -> Array:
	var h: Dictionary = JIG_HOOK if kind == "soft_plastic" else HOOK
	var r := float(h["r"])
	var mid := Vector2(float(h["x"]) + r, h["y"])
	var out: Array = [mid + Vector2(r - 0.012, -float(h["arm"]))]
	for i in 17:
		out.append(mid + Vector2.from_angle(PI * float(i) / 16.0) * r)
	out.append(Vector2(h["x"], h["eye"]))
	return out


## The way of a stroke: a slide's path; for a thread the bait's trail up to the
## point and then the wire; the place of a hold or a winding.
static func rail(kind: String, stroke: Dictionary) -> Array:
	match String(stroke["type"]):
		"slide":
			return stroke["path"]
		"thread":
			var on := wire(kind)
			var out: Array = []
			for i in range(TRAIL.size() - 1, -1, -1):
				out.append((on[0] as Vector2) + TRAIL[i])
			out.append_array(on)
			return out
	return [stroke["at"]]


static func length_of(path: Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i] as Vector2).distance_to(path[i - 1])
	return total


## The point `at` board widths along a line, and its direction there.
static func point_at(path: Array, at: float) -> Vector2:
	return _walk(path, at)[0]


static func tangent_at(path: Array, at: float) -> Vector2:
	return _walk(path, at)[1]


static func _walk(path: Array, at: float) -> Array:
	var want := maxf(at, 0.0)
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var seg := a.distance_to(b)
		if want <= seg or i == path.size() - 1:
			return [a.lerp(b, clampf(want / maxf(seg, 1e-9), 0.0, 1.0)), (b - a).normalized()]
		want -= seg
	return [path[0], Vector2.ZERO]


## Where a bait's body lies `s` board widths of wire from the point (negative:
## not on it yet), the tail trailing along the board or, by `out` 0..1,
## hanging free behind the barb with the point out.
static func body_at(kind: String, s: float, out: float) -> Vector2:
	var on := wire(kind)
	var lying := point_at(on, s) if s >= 0.0 else _off(on[0], TRAIL, -s)
	if out <= 0.0:
		return lying
	var free := point_at(on, s) if s >= TAIL_OUT_AT else _off(point_at(on, TAIL_OUT_AT), TRAIL_OUT, TAIL_OUT_AT - s)
	return lying.lerp(free, out)


static func _off(from: Vector2, steps: Array, at: float) -> Vector2:
	var line: Array = [from]
	for v: Vector2 in steps:
		line.append(from + v)
	return point_at(line, at)


# ------------------------------------------------------------------ the rules

## A stroke before the hand has done anything: how far it is, how torn the
## bait, how long it was held and how much it was shaken.
static func begin(stroke: Dictionary) -> Dictionary:
	return {"at": -GAP if stroke["type"] == "thread" else 0.0, "tear": 0.0, "shake": 0.0, "gone": Vector2.ZERO, "last": Vector2.ZERO}


## Where a stroke ends: a mark on the wire, a path's end, seconds, turns.
static func goal(stroke: Dictionary) -> float:
	match String(stroke["type"]):
		"thread":
			return float(stroke["mark"])
		"hold":
			return float(stroke["hold_s"])
		"wind":
			return float(stroke["turns"])
	return length_of(stroke["path"])


## The direction the hand has to move in now.
static func way(kind: String, stroke: Dictionary, state: Dictionary) -> Vector2:
	return tangent_at(rail(kind, stroke), _from_start(kind, stroke, float(state["at"])))


static func _from_start(kind: String, stroke: Dictionary, at: float) -> float:
	return at + length_of(rail(kind, stroke)) - length_of(wire(kind)) if stroke["type"] == "thread" else at


## The finger is down and moved `by` (board widths) in dt seconds.
static func step(k: Dictionary, kind: String, stroke: Dictionary, state: Dictionary, by: Vector2, dt: float) -> void:
	match String(stroke["type"]):
		"hold":
			state["at"] += dt
			state["shake"] += maxf(by.length() - float(k["BAIT_STEADY"]), 0.0)
		"wind":
			state["gone"] += by
			if (state["gone"] as Vector2).length() > float(k["BAIT_STEADY"]):
				if state["last"] != Vector2.ZERO:
					state["at"] += absf((state["last"] as Vector2).angle_to(state["gone"])) / TAU
				state["last"] = state["gone"]
				state["gone"] = Vector2.ZERO
		_:
			_push(k, kind, stroke, state, by, dt)


## The bait or part goes along its way as far as the finger does; short steps,
## so it follows the bend.
static func _push(k: Dictionary, kind: String, stroke: Dictionary, state: Dictionary, by: Vector2, dt: float) -> void:
	var thread: bool = stroke["type"] == "thread"
	var line := rail(kind, stroke)
	var from := _from_start(kind, stroke, 0.0)
	var was := float(state["at"])
	var at := was
	var least := -GAP if thread else 0.0
	var most := goal(stroke) + (float(k["BAIT_MARK_TOL"]) + float(k["BAIT_BUNCH"]) if thread else 0.0)
	var n := ceili(by.length() / 0.02)
	for i in n:
		# It also follows a finger that turns a little before the bait does.
		var go := -INF
		for ahead in 5:
			go = maxf(go, (by / n).dot(tangent_at(line, from + at + float(k["BAIT_LEAD"]) * ahead / 4.0)))
		if thread and go < 0.0 and at >= float(k["BAIT_BARB"]):
			go = 0.0   # the barb holds it
		at = clampf(at + go, least, most)
	state["at"] = at
	if thread and at > 0.0:
		state["tear"] += maxf((at - was) / maxf(dt, 1e-4) - float(k["BAIT_TEAR_SPEED"]), 0.0) * dt * float(k["BAIT_TEAR"]) * float(stroke["soft"])


## The finger lifts. A bait not yet past the barb slips off ("slip"), one
## short of its mark waits there ("short"), a held one must be held again.
static func let_go(k: Dictionary, stroke: Dictionary, state: Dictionary) -> String:
	if stroke["type"] == "hold":
		state.merge(begin(stroke), true)
	elif stroke["type"] == "thread":
		var at := float(state["at"])
		if at < float(k["BAIT_BARB"]):
			state["at"] = -GAP
			return "slip" if at > 0.0 else ""
		if at < goal(stroke) - float(k["BAIT_MARK_TOL"]):
			return "short"
	return ""


## Whether the stroke is over. A bait is on when the finger lets go of it at
## its mark or past it, or when it cannot go on; a slide is made at its end, or
## when the finger lets go near it.
static func done(k: Dictionary, _kind: String, stroke: Dictionary, state: Dictionary, touching: bool) -> bool:
	var at := float(state["at"])
	if stroke["type"] == "thread":
		return at >= goal(stroke) - float(k["BAIT_MARK_TOL"]) and not touching or at >= goal(stroke) + float(k["BAIT_MARK_TOL"]) + float(k["BAIT_BUNCH"]) - 1e-4
	return at >= goal(stroke) - 0.002 or not touching and stroke["type"] == "slide" and at >= goal(stroke) * float(k["BAIT_NEAR"])


## Whether a stroke can go wrong; the others only have to be made.
static func can_go_wrong(stroke: Dictionary) -> bool:
	return stroke["type"] in ["thread", "hold"]


## How well it went, 0..1.
static func score(k: Dictionary, stroke: Dictionary, state: Dictionary) -> float:
	match String(stroke["type"]):
		"thread":
			return (1.0 - bunched(k, stroke, state)) * (1.0 - clampf(float(state["tear"]), 0.0, 1.0))
		"hold":
			return 1.0 - clampf(float(state["shake"]) / float(k["BAIT_SHAKE"]), 0.0, 1.0)
	return 1.0


## How far a bait was pushed past its mark, 0..1.
static func bunched(k: Dictionary, stroke: Dictionary, state: Dictionary) -> float:
	return clampf((float(state["at"]) - goal(stroke) - float(k["BAIT_MARK_TOL"])) / float(k["BAIT_BUNCH"]), 0.0, 1.0)


## What went wrong with a stroke: "torn", "over", "shaken", or "" for nothing.
static func fault(k: Dictionary, stroke: Dictionary, state: Dictionary) -> String:
	if score(k, stroke, state) >= 0.75:
		return ""
	if stroke["type"] == "hold":
		return "shaken"
	return "torn" if float(state["tear"]) > bunched(k, stroke, state) else "over"


## The baiting quality from the scores of the strokes that can go wrong; a
## lure that only had to be clipped on is on.
static func quality(scores: Array) -> float:
	if scores.is_empty():
		return 1.0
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

