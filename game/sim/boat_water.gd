class_name BoatWater
extends RefCounted
## The water under the rowing boat of the angler's year (YearLessons,
## 2026-12-24): the place's fish of that month swim at the depth they feed
## at, and the bait hangs on a line straight down from the boat. A fish that
## sees the bait comes and looks at it. If it is hungry at this hour and the
## bait is food that fits its mouth, it takes; if not it turns away and the
## picture says why ("hour", "food", "size"). So the reasons the catch model
## weighs (CatchModel) can be seen one at a time. What has been found out
## about the month's fish is kept in `known`. The fight after the strike is
## the game's own (FightController). Fixed step, seeded, no nodes; the
## YEAR_ constants are design fills.

const DT := 1.0 / 30.0
const MAX_FRAME_S := 0.25
const WIDE_M := 18.0       ## the water seen, from side to side; the line hangs at 0
const FISHING := "fishing"
const TAKE := "take"
const HOOKED := "hooked"
const KINDS := 6           ## as many kinds in the picture, the likeliest
const HOW_MANY := {"good": 4, "some": 3, "few": 2, "out": 0}

var lesson: Dictionary
var spot: Dictionary
var position: Dictionary
var deep_m := 10.0
var slot := "day"
var option := {}                    ## what is on the hook (Baiting.options), {} for nothing
var fish: Array[Dictionary] = []    ## {species_id, x, y (m deep), home, dir, speed, state, left_s, shy_s, reason}
var bait_m := 0.0
var want_m := 0.0                   ## the depth the player asked for
var phase := FISHING
var taker := {}                     ## the fish on the bait
var take_left_s := 0.0
var time_s := 0.0
var known := {"hour": "", "bait": "", "depth": ""}   ## of the month's fish: "" not known, "right", "wrong"
var why_bait := ""                  ## "food" or "size" when the bait is wrong
var depth_way := 0                  ## 1: it is deeper than the bait, -1: it is higher
var events: Array[Dictionary] = []  ## for sounds and signs; the screen empties it

var _db: Dictionary
var _k: Dictionary
var _rng := RandomNumberGenerator.new()
var _accum := 0.0
var _still_s := 0.0
var _asked_m := 0.0                 ## the depth known["depth"] is about
var _item := {}


func _init(database: Dictionary, k: Dictionary, a_lesson: Dictionary, a_slot: String, seed_value: int) -> void:
	_db = database
	_k = k
	lesson = a_lesson
	_rng.seed = seed_value
	for s: Dictionary in database["spot"]:
		if s["id"] == lesson["spot_id"]:
			spot = s
	position = Almanac.deepest(spot)
	var prof: Array = position["depth_profile"]
	deep_m = clampf(float(prof[prof.size() - 1]["depth_m"]), 4.0, 40.0)
	set_slot(a_slot)


## Why a fish would not take this bait at any hour: "food", "size", or "".
static func dislikes(k: Dictionary, item: Dictionary, sp: Dictionary) -> String:
	if bool(sp.get("cephalopod", false)) != (String(item["hook_pattern"]) == "squid_jig") or CatchModel.diet_fit(k, sp, item["imitates"]) <= float(k["DIET_MISS"]):
		return "food"
	var gape := float(sp["mouth_gape_mm"])
	var fits := CatchModel.band(float(item["length_cm"]), float(k["SIZE_LO"]) * gape / 10.0, float(k["SIZE_HI"]) * gape / 10.0, float(k["SIZE_M"]) * gape / 10.0)
	if not bool(sp.get("cephalopod", false)):
		fits = minf(fits, CatchModel.band(float(item["hook_gape_mm"]), float(k["GAPE_LO"]) * gape, float(k["GAPE_HI"]) * gape, float(k["GAPE_M"]) * gape))
	return "size" if fits < float(k["YEAR_FITS"]) else ""


func hungry(sp: Dictionary) -> bool:
	return float(sp["activity_by_slot"][slot]) >= float(_k["YEAR_HUNGRY"])


## Another time of day: other fish are about, and some lie at another depth.
func set_slot(s: String) -> void:
	slot = s
	known["hour"] = ""
	_forget_depth()
	var was := fish
	fish = []
	if phase == TAKE:
		_let_go()
	var env := CatchModel.environment(_k, spot, position, {"slot": slot, "month": int(lesson["month"]), "wind_dir": "N", "wind_ms": 0})
	var kinds := 0
	for row: Dictionary in Almanac.today(_db, _k, spot, int(lesson["month"]), slot)["species"]:
		var its: bool = row["species_id"] == lesson["species_id"]
		var n := int(HOW_MANY[row["level"]])
		if its:
			n = maxi(n, 2)   # there, if not feeding
		elif kinds >= KINDS - 1:
			continue
		kinds += int(n > 0 and not its)
		var sp := species(row["species_id"])
		var hi := maxf(minf(float(sp["feeding_depth_max_m"]), deep_m * 0.92), 0.5)
		var lo := minf(CatchModel.feeding_from(_k, sp, env, deep_m), hi)
		var middle := lerpf(lo, hi, _rng.randf_range(0.25, 0.75))
		for i in n:
			var f := {"species_id": row["species_id"], "x": ((i + _rng.randf()) / n - 0.5) * WIDE_M, "home": clampf(middle + (hi - lo) * _rng.randf_range(-0.16, 0.16), 0.4, hi),
				"dir": 1.0 if _rng.randf() < 0.5 else -1.0, "speed": lerpf(0.5, 1.3, float(sp["speed"]) / 20.0) * _rng.randf_range(0.8, 1.2),
				"state": "swim", "left_s": 0.0, "shy_s": 0.0, "reason": "", "at": time_s}
			f["y"] = f["home"]
			for old: Dictionary in was:
				if old["species_id"] == f["species_id"]:   # one that was here swims to its new depth
					for key: String in ["x", "y", "dir"]:
						f[key] = old[key]
					was.erase(old)
					break
			fish.append(f)


## Puts something else on the hook: the line comes up and goes down again.
## A fish still swimming off from the last one has nothing to say of this one.
func set_option(o: Dictionary) -> void:
	option = o
	_item = Baiting.item_of(_db, o)
	bait_m = 0.0
	known["bait"] = ""
	why_bait = ""
	if phase == TAKE:
		_let_go()
	for f: Dictionary in fish:
		f["shy_s"] = 0.0   # a new thing to look at
		if f["reason"] != "hour":
			f["reason"] = ""
		if f["state"] in ["come", "look"]:
			f["state"] = "swim"


func lower_to(metres: float) -> void:
	want_m = clampf(metres, 0.5, deep_m * 0.96)
	if absf(want_m - _asked_m) > 0.4:   # from where it was asked, so a slow drag counts too
		_asked_m = want_m
		_forget_depth()


func species(id: String) -> Dictionary:
	for s: Dictionary in _db["species"]:
		if s["id"] == id:
			return s
	return {}


func advance(frame_s: float) -> void:
	_accum += minf(maxf(frame_s, 0.0), MAX_FRAME_S)
	while _accum >= DT:
		step()
		_accum -= DT


func step() -> void:
	time_s += DT
	if phase == HOOKED:
		return
	if option.is_empty():
		bait_m = 0.0
	else:
		bait_m = move_toward(bait_m, want_m, float(_k["YEAR_LINE_MS"]) * DT)
	if phase == TAKE:
		take_left_s -= DT
		if take_left_s <= 0.0:
			events.append({"type": "missed", "species_id": taker["species_id"]})
			_let_go()
	for f: Dictionary in fish:
		_move(f)
	_watch_depth()


## Up on the rod. {species_id, u, timing_quality, depth_m} when a fish was
## on the bait, {} when it was too early: then the fish near it scatter.
func strike() -> Dictionary:
	if phase != TAKE:
		for f: Dictionary in fish:
			if f["state"] in ["come", "look"]:
				_send_off(f, "")
		events.append({"type": "early"})
		return {}
	phase = HOOKED
	var share := take_left_s / float(_k["YEAR_WINDOW_S"])
	return {"species_id": taker["species_id"], "u": _rng.randf(), "timing_quality": lerpf(0.6, 1.0, share), "depth_m": bait_m}


## The fight of a hooked fish, by the game's own rules.
func fight_context(h: Dictionary) -> Dictionary:
	var far := maxf(float(h["depth_m"]), float(_k["YEAR_FIGHT_FROM_M"]))
	return FightSetup.build(_db, h["species_id"], option["rig"], position["id"], float(h["u"]), {"slot": slot, "month": int(lesson["month"]), "wind_dir": "N", "wind_ms": 0},
		{"lure_id": option["item_id"], "float_bait": option["float_bait"], "cast_m": far, "hook_distance_m": far, "lure_depth_m": float(h["depth_m"]), "timing_quality": float(h["timing_quality"])})


## One key in the boat: held, the angler pumps the rod and winds as hard as
## the drag holds; let go, the fish takes line. The drag is set for the
## player at YEAR_DRAG of what the line bears.
static func pull_input(k: Dictionary, fight: FightController, held: bool) -> Dictionary:
	var drag := minf(fight.sim.b_eff * float(k["YEAR_DRAG"]), fight.drag_max_kg)
	var pull := minf(float(k["YEAR_PULL"]) * drag / fight.sim.angler_pull_max, 1.0) if held else 0.0
	var up := float(k["PUMP_UP_S"])
	var lifting := fmod(fight.sim.time_s, up + float(k["PUMP_DOWN_S"])) < up
	return {"reel": pull, "rod": pull if lifting and fight.sim.flat_s <= 0.0 else 0.0, "drag_kg": drag, "steer": 0.0}


## After a fight: the fish swims off, lost or put back, and the line goes
## down again.
func go_on() -> void:
	taker["at"] = time_s   # it comes into sight again
	_let_go()
	bait_m = 0.0


func _move(f: Dictionary) -> void:
	f["shy_s"] = maxf(float(f["shy_s"]) - DT, 0.0)
	f["left_s"] = maxf(float(f["left_s"]) - DT, 0.0)
	var swim_ms := float(f["speed"])
	match String(f["state"]):
		"swim":
			f["x"] = float(f["x"]) + float(f["dir"]) * swim_ms * DT
			f["y"] = move_toward(float(f["y"]), float(f["home"]), 0.8 * DT * maxf(1.0, absf(float(f["y"]) - float(f["home"]))))
			if absf(float(f["x"])) > WIDE_M * 0.5 and signf(float(f["x"])) == float(f["dir"]):
				f["dir"] = -float(f["dir"])
			if _sees(f):
				f["state"] = "come"
		"come":
			var to := Vector2(signf(float(f["x"])) * 0.9, bait_m)
			var at := Vector2(float(f["x"]), float(f["y"]))
			if not _in_reach(f):
				f["state"] = "swim"   # the bait went elsewhere
				return
			f["dir"] = -signf(float(f["x"]))
			at = at.move_toward(to, swim_ms * 2.2 * DT)
			f["x"] = at.x
			f["y"] = at.y
			if at.distance_to(to) < 0.05:
				f["state"] = "look"
				f["left_s"] = float(_k["YEAR_LOOK_S"])
				events.append({"type": "look", "species_id": f["species_id"]})
		"look":
			if not _in_reach(f):
				f["state"] = "swim"   # it does not leave its water for a bait
				return
			f["y"] = bait_m
			if float(f["left_s"]) <= 0.0 and phase == FISHING:
				_decide(f)
		"take":
			f["x"] = signf(float(f["x"])) * 0.05
			f["y"] = bait_m
		"leave":
			f["x"] = float(f["x"]) + float(f["dir"]) * swim_ms * 1.8 * DT
			if float(f["left_s"]) <= 0.0:
				f["state"] = "swim"
				f["reason"] = ""


func notice_m() -> float:
	return maxf(float(_k["YEAR_NOTICE_M"]), float(_k["YEAR_NOTICE_SHARE"]) * deep_m)


## Whether the bait hangs in the water this fish keeps to.
func _in_reach(f: Dictionary) -> bool:
	return absf(float(f["home"]) - bait_m) <= notice_m()


## A fish sees the bait hanging near its own depth; two at a time come, and
## the month's fish before the others.
func _sees(f: Dictionary) -> bool:
	if phase != FISHING or option.is_empty() or bait_m < 0.4 or float(f["shy_s"]) > 0.0:
		return false
	if absf(float(f["x"])) > float(_k["YEAR_NOTICE_SIDE_M"]) or absf(float(f["y"]) - bait_m) > notice_m() or not _in_reach(f):
		return false
	var near := fish.filter(func(o: Dictionary) -> bool: return o["state"] in ["come", "look"])
	if near.any(func(o: Dictionary) -> bool: return signf(float(o["x"])) == signf(float(f["x"]))):
		return false   # one on each side of the bait
	return f["species_id"] == lesson["species_id"] or near.is_empty()


func _decide(f: Dictionary) -> void:
	var sp := species(f["species_id"])
	var its: bool = f["species_id"] == lesson["species_id"]
	var dislike := dislikes(_k, _item, sp)
	var reason := dislike if hungry(sp) else "hour"
	if its:
		known["depth"] = "right"
		depth_way = 0
		_asked_m = bait_m
		known["hour"] = "wrong" if reason == "hour" else "right"
		if reason != "hour":
			known["bait"] = "right" if dislike == "" else "wrong"
			why_bait = dislike
	if reason == "" and (its or _rng.randf() < float(_k["YEAR_OTHERS"])):
		f["state"] = "take"
		taker = f
		phase = TAKE
		take_left_s = float(_k["YEAR_WINDOW_S"])
		events.append({"type": "take", "species_id": f["species_id"]})
		return
	_send_off(f, reason)
	events.append({"type": "turned", "species_id": f["species_id"], "reason": reason})


func _send_off(f: Dictionary, reason: String) -> void:
	f["state"] = "leave"
	f["reason"] = reason
	f["left_s"] = float(_k["YEAR_LEAVE_S"])
	f["shy_s"] = float(_k["YEAR_SHY_S"])
	f["dir"] = signf(float(f["x"])) if float(f["x"]) != 0.0 else 1.0


func _let_go() -> void:
	phase = FISHING
	if not taker.is_empty():
		_send_off(taker, "")
	taker = {}


func _forget_depth() -> void:
	known["depth"] = ""
	depth_way = 0
	_still_s = 0.0


## The bait has hung still for a while and the month's fish lies elsewhere:
## say which way.
func _watch_depth() -> void:
	if phase != FISHING or option.is_empty() or bait_m != want_m or known["depth"] == "right":
		return
	_still_s += DT
	if _still_s < float(_k["YEAR_STILL_S"]):
		return
	var near := INF
	for f: Dictionary in fish:
		if f["species_id"] == lesson["species_id"] and absf(float(f["home"]) - bait_m) < absf(near):
			near = float(f["home"]) - bait_m
	if near != INF and absf(near) > notice_m():
		known["depth"] = "wrong"
		depth_way = int(signf(near))
		_asked_m = bait_m
