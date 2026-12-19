class_name Unhook
extends RefCounted
## Taking the hook out of a landed fish (owner, 2026-12-19: "a detailed
## unhooking screen"), docs/data_model.md 5.7. Two steps: grip the fish while
## it lies still, then take the hook out with the tool its place needs. A
## fish kicks now and then, more often and longer the more it thrashes
## (surface_thrash); a grip or a tool used in a kick fails and costs time.
## Fingers near teeth get bitten; a venomous fish grabbed mid-kick stings.
## Seeded, no nodes: the unhook view sends the taps and draws the state.
##
## The hook's place: "lip" (fingers or pliers), "mouth" (pliers) or "deep"
## (swallowed: cut the line, the hook stays). A lure is struck at the take and
## is not swallowed; a bait may be, more often after a late strike.

const STAGE_GRIP := "grip"
const STAGE_HOOK := "hook"
const STAGE_DONE := "done"
const TOOLS: Array[String] = ["fingers", "pliers", "cut"]

var site: String
var stage := STAGE_GRIP
var time_s := 0.0          ## out of the water
var mistakes := 0
var kicking := false
var events: Array[Dictionary] = []

var _k: Dictionary
var _thrash_n: float
var _teeth: float
var _venomous: bool
var _left_s := 0.0
var _rng := RandomNumberGenerator.new()


func _init(k: Dictionary, species: Dictionary, hook_site_value: String, seed_value: int) -> void:
	_k = k
	site = hook_site_value
	_thrash_n = CatchModel.n(float(species["surface_thrash"]))
	_teeth = float(species["teeth"])
	_venomous = bool(species["venomous"])
	_rng.seed = seed_value
	_left_s = _calm_s()


## Where the hook is: u is a seeded draw in 0..1, timing the strike's
## quality (0 late .. 1 on time).
static func hook_site(k: Dictionary, bait: bool, timing: float, u: float) -> String:
	var deep := float(k["UNHOOK_DEEP_BAIT"]) * (1.0 - 0.6 * clampf(timing, 0.0, 1.0)) if bait else 0.0
	if u < deep:
		return "deep"
	if u < deep + (1.0 - deep) * float(k["UNHOOK_MOUTH_SHARE"]):
		return "mouth"
	return "lip"


## The tool that takes the hook out of its place cleanly.
static func right_tool(hook_site_value: String) -> String:
	match hook_site_value:
		"lip":
			return "fingers"
		"mouth":
			return "pliers"
	return "cut"


func is_done() -> bool:
	return stage == STAGE_DONE


## Time goes on while the fish is out of the water; it kicks and lies still.
func step(dt: float) -> void:
	if is_done():
		return
	time_s += dt
	_left_s -= dt
	if _left_s <= 0.0:
		kicking = not kicking
		_left_s = float(_k["UNHOOK_KICK_S"]) * (0.6 + 0.8 * _thrash_n) if kicking else _calm_s()


## The hand closes on the fish. Returns what happened: "gripped", "slipped"
## (it kicked out of the hand) or "stung" (a venomous fish grabbed mid-kick).
func grip() -> String:
	if stage != STAGE_GRIP:
		return ""
	if kicking:
		if _venomous:
			return _mistake("stung", float(_k["UNHOOK_STING_S"]))
		return _mistake("slipped", float(_k["UNHOOK_SLIP_S"]))
	stage = STAGE_HOOK
	return _event("gripped")


## A tool on the hook. Returns "out" (the hook is out), "cut" (the line is
## cut, the hook stays in), or a mistake: "bitten" (fingers near teeth),
## "wriggled" (it kicked), "no_reach" (fingers cannot reach it), "too_deep"
## (pliers would tear a swallowed hook out).
func use(tool: String) -> String:
	if stage != STAGE_HOOK:
		return ""
	if kicking:
		return _mistake("wriggled", float(_k["UNHOOK_FUMBLE_S"]))
	if tool == "fingers" and _teeth >= float(_k["UNHOOK_BITE_TEETH"]):
		return _mistake("bitten", float(_k["UNHOOK_BITE_S"]))
	if tool == "cut":
		if site != "deep":
			mistakes += 1   # it works, but leaves a hook that could have come out
		stage = STAGE_DONE
		return _event("cut")
	if site == "deep":
		return _mistake("too_deep" if tool == "pliers" else "no_reach", float(_k["UNHOOK_FUMBLE_S"]))
	if site == "mouth" and tool == "fingers":
		return _mistake("no_reach", float(_k["UNHOOK_FUMBLE_S"]))
	stage = STAGE_DONE
	return _event("out")


func result() -> Dictionary:
	return {"site": site, "time_s": time_s, "mistakes": mistakes, "clean": mistakes == 0,
		"cut": events.any(func(e: Dictionary) -> bool: return e["event"] == "cut")}


func _calm_s() -> float:
	var span: Array = _k["UNHOOK_CALM_S"]
	return _rng.randf_range(float(span[0]), float(span[1])) * (1.3 - 0.6 * _thrash_n)


func _mistake(what: String, cost_s: float) -> String:
	mistakes += 1
	time_s += cost_s
	return _event(what)


func _event(what: String) -> String:
	events.append({"time_s": time_s, "event": what})
	return what
