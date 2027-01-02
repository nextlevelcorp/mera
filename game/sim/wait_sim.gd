class_name WaitSim
extends RefCounted
## Wait, bite and strike in real time: docs/data_model.md sections 5.3 and 5.4
## (PRD F6, F7). Fixed 30 Hz step, seeded, no nodes. The scene feeds the
## player's strike and draws the signs this returns; it never sees a fish.
##
## While the lure is fished, every species at the spot produces interest
## events as a Poisson process (rate_interest). Each event is a committed take
## with probability c, otherwise a nibble. One whose mouth does not go round
## the hook only nibbles. A take opens the strike window; a
## strike inside it sets the hook with the probability of stage 4, scaled by
## how close to the centre of the window it came. After a take the species'
## rate is raised for a while (a shoal is under the lure). The lure is
## retrieved slowly; when it is back at the shore the cast is over.

const TICK_HZ := 30
const REEL_STILL := 0.05   ## a reel turned slower than this is still
const DT := 1.0 / TICK_HZ
const MAX_FRAME_S := 0.25
const RATE_REFRESH_S := 1.0

const PHASE_FISHING := "fishing"
const PHASE_TAKE := "take"
const PHASE_HOOKED := "hooked"
const PHASE_RETRIEVED := "retrieved"

var time_s := 0.0
var lure_distance_m: float
var phase := PHASE_FISHING
var events: Array[Dictionary] = []
## Filled when phase is hooked: species_id, u (size draw), timing_quality,
## hook (probability that was rolled), distance_m.
var hooked := {}
## What came up instead of a fish (2026-11-21): "" for nothing, "weed" (weed
## or rubbish on the hook), "snag_break" (stuck on the bottom, the line went).
var fouled := ""

var _ctx: Dictionary
var _k: Dictionary
var _species: Array
var _rng := RandomNumberGenerator.new()
var _accum := 0.0
var _refresh_left := 0.0
var _rates := {}          # species_id -> {rate_interest, commit, window_s, stages}
var _boost_until := {}    # species_id -> time_s
var _take := {}           # species_id, window_s, elapsed_s
var _jig := 0.0           # 0..1, the player working the lure (phone twitches)
var _reel := 0.0          # 0..1, the player's retrieve effort (controlled mode)

## Controlled retrieve (owner request 2026-11-15): the player decides when the
## lure moves. Not reeling, a sinker sinks (the count-down); reeling brings it
## in at reel effort times the reel's speed and, for a sinker, lifts it; a
## diving lure (sink rate 0) dives deeper the faster it is reeled. The
## retrieve speed and the depth feed stages 2 and 3 of the catch model. Without
## a "reel" input the lure is retrieved at a constant WAIT_RETRIEVE_M_PER_S at the
## play's fixed depth and speed (the original mode, kept for tests and for the
## neighbours' pace).
var controlled := false
## Bait shoals (ShoalField) and where the lure is sideways: x = lure_x0 +
## lure_x_per_m * distance; and out: z = lure_z0 + distance. Without a field
## nothing changes.
var shoals: ShoalField
var lure_x0 := 0.0
var lure_x_per_m := 0.0
var lure_z0 := 0.0
var depth_m := 0.0
var retrieve_ms := 0.0
## From a drifting boat (R23, BoatDrift): the drift speed and how far the
## boat has gone out along its position's depth profile.
var boat := false
var drift_ms := 0.0
var drift_m := 0.0
## A float let go with the current from the shore (FloatDrift): its speed,
## how far along the edge it has gone (to the angler's right), and whether it
## moved this tick (line given out, not reeling, not at the end of the drift).
var float_drift_ms := 0.0
var float_drift_m := 0.0
var drifting := false
var _give_line := false
## The named big fish about at this place and hour (Legends.hunted), or {},
## and how often it will still take (0 with the wrong rig: it only shows
## itself). It draws from its own random numbers, so the other fish bite as
## they would without it.
var legend := {}
var legend_takes := 0
var _sign_left := 4.0
## A fish swimming after a lure (2027-01-01): {} or {species_id, want ("faster",
## "stop" or "move"), commit, elapsed_s, reel (the effort it came to), right_s}.
## Own random numbers too.
var follow := {}
## An angler who has never landed a fish has beginner's luck: fish come
## FIRST_FISH_GAIN times as often (2027-01-01, design fill), a strike at nothing
## frightens none, and one while a fish has it is a good one; the fish holds on
## for FIRST_FISH_STRIKE_S, and no weed or snag pulls at the line (2027-01-02).
var beginner := false
var _wary_until := -1.0   ## no fish comes near until then, after a strike at nothing
var _rng_f := RandomNumberGenerator.new()
var _rng_l := RandomNumberGenerator.new()
var _rng_m := RandomNumberGenerator.new()   ## mouths, its own too


## ctx: a CatchModel context (species is replaced per species); species_records:
## the database's species list; cast_m: where the lure landed.
func _init(ctx: Dictionary, k: Dictionary, species_records: Array, cast_m: float, seed_value: int) -> void:
	_ctx = ctx.duplicate()
	_ctx["play"] = (ctx["play"] as Dictionary).duplicate()
	_k = k
	_rng.seed = seed_value
	_rng_l.seed = seed_value * 61 + 11
	_rng_f.seed = seed_value * 43 + 7
	_rng_m.seed = seed_value * 97 + 3
	lure_distance_m = cast_m
	boat = BoatDrift.is_boat(ctx["position"])
	if boat:
		drift_ms = 0.0 if bool(ctx.get("anchored", false)) else BoatDrift.drift_ms(k, float(ctx["conditions"].get("wind_ms", 0.0)))
	if Presentation.is_float(ctx["lure"]):
		if not boat:
			float_drift_ms = FloatDrift.speed_ms(k, ctx["position"])
		depth_m = minf(float(ctx["lure"]["run_depth_max_m"]), CatchModel.depth_at(ctx["position"]["depth_profile"], cast_m) * 0.9)
	elif Presentation.is_bottom(ctx["lure"]):
		depth_m = water_depth() * FightSetup.BOTTOM_ON_BED
	_species = []
	for entry: Dictionary in ctx["spot"]["species"]:
		for sp: Dictionary in species_records:
			if sp["id"] == entry["species_id"]:
				_species.append(sp)
	_refresh_rates()


func is_over() -> bool:
	return phase == PHASE_HOOKED or phase == PHASE_RETRIEVED


## Frame-rate independent: input {"strike": bool, "jig": 0..1}; strike is applied on the first tick
## of this frame only. speed (1 or more) runs the wait faster (PRD F6); it is
## ignored while a take is on, so the strike window keeps its real length.
func advance(frame_s: float, input: Dictionary, speed: float = 1.0) -> Dictionary:
	var strike: bool = input.get("strike", false)
	_jig = clampf(float(input.get("jig", 0.0)), 0.0, 1.0)
	controlled = input.has("reel")
	_reel = clampf(float(input.get("reel", 0.0)), 0.0, 1.0)
	_give_line = bool(input.get("drift", false))
	var scale := speed if phase == PHASE_FISHING else 1.0
	_accum += minf(maxf(frame_s, 0.0), MAX_FRAME_S) * maxf(scale, 1.0)
	if strike:
		_strike()
	while _accum >= DT and not is_over():
		step()
		_accum -= DT
		if phase == PHASE_TAKE:
			_accum = minf(_accum, DT)
	if is_over():
		_accum = 0.0
	return snapshot()


func step() -> void:
	if is_over():
		return
	time_s += DT
	if phase == PHASE_TAKE:
		_take["elapsed_s"] = float(_take["elapsed_s"]) + DT
		if float(_take["elapsed_s"]) > float(_take["window_s"]):
			if _self_hooks():
				return
			_log("take_missed", {"species_id": _take["species_id"], "kind": _take.get("kind", "")})
			_end_take()
		return

	if boat:
		# Straight down from a drifting boat: reeling lifts the lure, and the
		# cast is over when it is back at the surface.
		drift_m += drift_ms * DT
		if controlled:
			retrieve_ms = _reel * float(_ctx["reel"]["retrieve_m_per_s"])
			_update_depth()
			if _reel > 0.3 and depth_m <= 0.05 and time_s > 1.0:
				phase = PHASE_RETRIEVED
				_log("retrieved", {})
				return
	elif controlled:
		retrieve_ms = _reel * float(_ctx["reel"]["retrieve_m_per_s"])
		var before := lure_distance_m
		lure_distance_m = maxf(lure_distance_m - retrieve_ms * DT, 0.0)
		# Reeling draws a drifted float back along the line to the angler.
		float_drift_m *= lure_distance_m / before if before > 0.0 else 0.0
		_update_depth()
	elif not Presentation.is_bait(_ctx["lure"]):
		lure_distance_m = maxf(lure_distance_m - float(_k["WAIT_RETRIEVE_M_PER_S"]) * DT, 0.0)
	drifting = float_drift_ms > 0.0 and _give_line and _reel <= 0.0 and float_drift_m < float(_k["FLOAT_DRIFT_MAX_M"])
	if drifting:
		float_drift_m = minf(float_drift_m + float_drift_ms * DT, float(_k["FLOAT_DRIFT_MAX_M"]))
	if not boat and lure_distance_m <= float(_k["WAIT_END_M"]):
		phase = PHASE_RETRIEVED
		_log("retrieved", {})
		return
	_refresh_left -= DT
	if _refresh_left <= 0.0:
		_refresh_rates()

	# Not every pull is a fish (owner, 2026-11-21): drifting weed or rubbish
	# anywhere, the bottom when the lure is near it. It looks like a take.
	# A bottom rig lying still does not snag; dragged in, its sinker can.
	var still_on_bottom := Presentation.is_bottom(_ctx["lure"]) and not (controlled and _reel > 0.0)
	var near_bottom := not Presentation.is_float(_ctx["lure"]) and not still_on_bottom and depth_m >= water_depth() - float(_k["SNAG_NEAR_BOTTOM_M"])
	if _rng.randf() < float(_k["WEED_RATE_PER_S"]) * DT and not beginner:
		_open_foul("weed")
		return
	if near_bottom and _rng.randf() < float(_k["SNAG_RATE_PER_S"]) * DT and not beginner:
		_open_foul("snag")
		return
	if is_wary():
		return
	if not legend.is_empty() and _step_legend():
		return
	if not follow.is_empty():
		_step_follow()
		return
	for sp: Dictionary in _species:
		var id: String = sp["id"]
		var r: Dictionary = _rates[id]
		var boost := 1.0 + CatchModel.n(float(sp["schooling"])) if time_s < float(_boost_until.get(id, -1.0)) else 1.0
		# Working the lure makes it move like prey: more interest (design fill).
		boost *= 1.0 + float(_k.get("JIG_GAIN", 0.0)) * _jig
		# A lure in a feeding shoal is among fish (design fill).
		boost *= shoal_boost()
		if beginner:
			boost *= float(_k["FIRST_FISH_GAIN"])
		# A drifting boat passes over more fish (R23, design fill).
		if boat:
			boost *= BoatDrift.ground_gain(_k, drift_ms)
		# So does a float travelling with the current (FloatDrift).
		if drifting:
			boost *= FloatDrift.ground_gain(_k, float_drift_ms)
		if _rng.randf() < float(r["rate_interest"]) * boost * DT:
			# A mouth the hook does not fit only pulls at the bait (2027-01-01).
			if _rng_m.randf() >= float(r["mouth"]):
				_log("nibble", {"species_id": id, "mouth": true})
				continue
			if _is_followed() and _rng_f.randf() < float(_k["FOLLOW_SHARE"]):
				_open_follow(id)
				return
			if _rng.randf() < float(r["commit"]):
				_open_take(id)
				return
			_log("nibble", {"species_id": id})


## Whether fish follow this lure: one that is wound in by hand, not a bait and
## not a sabiki's small flies, and not straight under a boat.
func _is_followed() -> bool:
	return controlled and not boat and not Presentation.is_bait(_ctx["lure"]) and String(_ctx["lure"].get("type", "")) != "sabiki"


## What makes this follower take: a fast hunter wants its prey to flee, a
## stalker wants it to stop, or to start when it lies still (design fill).
static func follow_want(k: Dictionary, sp: Dictionary, reel: float) -> String:
	if float(sp["speed"]) >= float(k["FOLLOW_CHASE_SPEED"]):
		return "faster"
	return "stop" if reel > REEL_STILL else "move"


func _open_follow(id: String) -> void:
	var want := follow_want(_k, _species_by_id(id), _reel)
	follow = {"species_id": id, "want": want, "commit": float(_rates[id]["commit"]), "elapsed_s": 0.0, "reel": _reel, "right_s": 0.0}
	_log("follow", {"species_id": id, "want": want})


## Answered for FOLLOW_TAKES_S it takes with c + (1 - c) * FOLLOW_GAIN; done the
## opposite it turns away at once; left alone for FOLLOW_S it takes with
## c * FOLLOW_LEFT_K.
func _step_follow() -> void:
	follow["elapsed_s"] = float(follow["elapsed_s"]) + DT
	var step_up := _reel >= minf(float(follow["reel"]) + float(_k["FOLLOW_STEP"]), 0.9)
	var still := _reel <= REEL_STILL
	var moved := float(follow["reel"]) > REEL_STILL
	var right := false
	var wrong := false
	match String(follow["want"]):
		"faster":
			right = step_up
			wrong = still and moved
		"stop":
			right = still
			wrong = step_up
		"move":
			right = not still
	var c := float(follow["commit"])
	if wrong:
		_end_follow("wrong")
	elif right:
		follow["right_s"] = float(follow["right_s"]) + DT
		if float(follow["right_s"]) >= float(_k["FOLLOW_TAKES_S"]):
			_follower_decides(c + (1.0 - c) * float(_k["FOLLOW_GAIN"]))
	elif float(follow["elapsed_s"]) >= float(_k["FOLLOW_S"]):
		_follower_decides(c * float(_k["FOLLOW_LEFT_K"]))


func _follower_decides(chance: float) -> void:
	if _rng_f.randf() < chance:
		var id: String = follow["species_id"]
		follow = {}
		_open_take(id)
	else:
		_end_follow("left")


func _end_follow(why: String) -> void:
	_log("follow_gone", {"species_id": follow["species_id"], "want": follow["want"], "why": why})
	follow = {}


## Debug menu: this species follows the lure now.
func force_follow(species_id: String) -> void:
	if phase == PHASE_FISHING and _rates.has(species_id):
		_wary_until = -1.0
		_open_follow(species_id)


func is_wary() -> bool:
	return time_s < _wary_until


## The big fish: every LEGEND_SIGN_S it shows itself near the lure; with its
## own rig out beyond LEGEND_OUT_M it takes, LEGEND_TAKE_S apart on average.
## True when it took.
func _step_legend() -> bool:
	_sign_left -= DT
	if _sign_left <= 0.0:
		var every: Array = _k["LEGEND_SIGN_S"]
		_sign_left = _rng_l.randf_range(float(every[0]), float(every[1]))
		_log("legend_sign", {"shy": legend_takes <= 0, "beside_m": _rng_l.randf_range(-4.0, 4.0), "beyond_m": _rng_l.randf_range(1.0, 6.0)})
	if legend_takes > 0 and lure_distance_m >= float(_k["LEGEND_OUT_M"]) and _rng_l.randf() < DT / float(_k["LEGEND_TAKE_S"]):
		_take_legend()
		return true
	return false


func _take_legend() -> void:
	_open_take(legend["species"])
	_take["window_s"] = float(_take["window_s"]) * float(_k["LEGEND_WINDOW_K"])
	_take["legend"] = true
	events[-1]["legend"] = true


## Debug menu: this fish takes now, whatever the rig.
func force_legend(record: Dictionary) -> void:
	if is_over():
		return
	if phase == PHASE_TAKE:
		_end_take()
	legend = record
	legend_takes = maxi(legend_takes, 1)
	_take_legend()


## Debug menu (PRD F15): a committed take by this species, now.
func force_take(species_id: String) -> void:
	if is_over():
		return
	if phase == PHASE_TAKE:
		_end_take()
	if not _rates.has(species_id):
		return
	_open_take(species_id)


func snapshot() -> Dictionary:
	var window := float(_take.get("window_s", 0.0))
	return {
		"time_s": time_s, "phase": phase, "lure_distance_m": lure_distance_m,
		"depth_m": depth_m, "retrieve_ms": retrieve_ms, "controlled": controlled,
		"water_depth_m": water_depth(),
		"take_progress": float(_take.get("elapsed_s", 0.0)) / window if window > 0.0 else 0.0,
		"hooked": hooked, "fouled": fouled, "follow": follow, "boat": boat, "drift_ms": drift_ms, "drift_m": drift_m,
		"float_drift_ms": float_drift_ms, "float_drift_m": float_drift_m, "drifting": drifting,
	}


## Where the lure is sideways (m, right positive): on the cast's line, plus a
## float's drift along the edge.
func lure_x() -> float:
	return lure_x0 + lure_x_per_m * lure_distance_m + float_drift_m


## Where the lure is out from the edge (m), the same point the screen draws.
func lure_z() -> float:
	return lure_z0 + lure_distance_m


func shoal_boost() -> float:
	return shoals.boost_at(lure_x(), lure_z()) if shoals else 1.0


## Median wait for any take at the current lure distance, for the "why" view.
func median_wait_s() -> float:
	var total := 0.0
	for id: String in _rates:
		total += float(_rates[id]["rate_interest"]) * float(_rates[id]["commit"]) * float(_rates[id]["mouth"])
	return CatchModel.median_wait_s(total)


func _strike() -> void:
	if is_over():
		return
	if phase != PHASE_TAKE:
		# The lure jerks away from nothing: fish near it draw back for a while.
		if not follow.is_empty():
			_end_follow("struck")
		if not beginner:
			_wary_until = time_s + float(_k["STRIKE_WARY_S"])
		_log("strike_empty", {})
		return
	if _take.get("kind", "") != "":
		_strike_foul(String(_take["kind"]))
		return
	var window := float(_take["window_s"])
	var half := window * 0.5
	var timing := clampf(1.0 - absf(float(_take["elapsed_s"]) - half) / half, 0.0, 1.0)
	var id: String = _take["species_id"]
	var sp := _species_by_id(id)
	var hk := _hook_in_mouth(sp, 1.0 if beginner else timing)
	# A drifted float's line sags in a belly: the strike reaches the hook less.
	hk["hook"] = float(hk["hook"]) * FloatDrift.hook_factor(_k, float_drift_m)
	if _take.has("legend"):   # it takes the whole bait: the strike's timing decides
		hk["hook"] = lerpf(float(_k["LEGEND_HOOK"][0]), float(_k["LEGEND_HOOK"][1]), timing)
	var roll := _rng.randf()
	if roll < float(hk["hook"]):
		hooked = {"species_id": id, "u": _rng.randf(), "timing_quality": timing, "hook": hk["hook"], "distance_m": lure_distance_m,
				"lure_depth_m": float(_ctx["play"]["lure_depth_m"]), "retrieve_speed": float(_ctx["play"]["retrieve_speed"]),
				"float_drift_m": float_drift_m}
		if _take.has("legend"):
			hooked["legend"] = legend
		_log("hooked", {"species_id": id, "timing_quality": timing, "stage_hook": hk, "roll": roll})
		phase = PHASE_HOOKED
		_take = {}
	else:
		_log("hook_failed", {"species_id": id, "timing_quality": timing, "early": float(_take["elapsed_s"]) < half, "stage_hook": hk, "roll": roll})
		_end_take()


## Stage 4 for a fish that has the hook in its mouth: whether the mouth goes
## round it was settled before it took (step), so what is left is the tackle
## and the strike. From HOOK_TIMED_FROM on a better strike makes up for the
## tackle: in the middle of the window it holds as well as a hook can.
func _hook_in_mouth(sp: Dictionary, timing: float) -> Dictionary:
	var hk := CatchModel.hook(_k, sp, _ctx["rod"], _ctx["line"], _ctx["lure"], timing)
	var from := float(_k["HOOK_TIMED_FROM"])
	hk["hook"] = lerpf(minf(float(hk["H2"]) * float(hk["H3"]), float(_k["HOOK_MAX"])), float(_k["HOOK_MAX"]), clampf((timing - from) / (1.0 - from), 0.0, 1.0))
	return hk


## A fish that takes one of a sabiki's flies and is not struck often hooks
## itself on the jigging string (2026-11-28, design fill): with probability
## SABIKI_SELF_HOOK times the hook at a middling strike. True when it did.
func _self_hooks() -> bool:
	if String(_take.get("kind", "")) != "" or String(_ctx["lure"].get("type", "")) != "sabiki" or _take.has("legend"):
		return false
	var id: String = _take["species_id"]
	var hk := _hook_in_mouth(_species_by_id(id), 0.5)
	var roll := _rng.randf()
	if roll >= float(_k["SABIKI_SELF_HOOK"]) * float(hk["hook"]):
		return false
	hooked = {"species_id": id, "u": _rng.randf(), "timing_quality": 0.5, "hook": hk["hook"], "distance_m": lure_distance_m,
			"lure_depth_m": float(_ctx["play"]["lure_depth_m"]), "retrieve_speed": float(_ctx["play"]["retrieve_speed"]), "self_hooked": true}
	_log("hooked", {"species_id": id, "timing_quality": 0.5, "stage_hook": hk, "roll": roll, "self_hooked": true})
	phase = PHASE_HOOKED
	_take = {}
	return true


## A pull that is not a fish: weed (or rubbish) or the bottom.
func _open_foul(kind: String) -> void:
	follow = {}
	_take = {"species_id": "", "kind": kind, "window_s": float(_k["FOUL_WINDOW_S"]), "elapsed_s": 0.0}
	phase = PHASE_TAKE
	_log("take", {"species_id": "", "kind": kind, "window_s": _take["window_s"]})


## Striking into it: weed comes in and ends the cast; the bottom either lets
## go (fishing on) or the line parts and the lure stays down.
func _strike_foul(kind: String) -> void:
	_take = {}
	if kind == "weed":
		fouled = "weed"
		_log("weed", {})
		phase = PHASE_RETRIEVED
	elif _rng.randf() < float(_k["SNAG_BREAK"]):
		fouled = "snag_break"
		_log("snag_break", {})
		phase = PHASE_RETRIEVED
	else:
		_log("snag_freed", {})
		phase = PHASE_FISHING


## Debug menu: a pull that is not a fish, now ("weed" or "snag").
func force_foul(kind: String) -> void:
	if is_over():
		return
	if phase == PHASE_TAKE:
		_end_take()
	_open_foul(kind)


func _open_take(id: String) -> void:
	follow = {}
	var r: Dictionary = _rates[id]
	var window := float(r["window_s"])
	if beginner:
		window = maxf(window, float(_k["FIRST_FISH_STRIKE_S"]))
	_take = {"species_id": id, "window_s": window, "elapsed_s": 0.0}
	phase = PHASE_TAKE
	_log("take", {"species_id": id, "window_s": window, "stages": r["stages"]})


func _end_take() -> void:
	var id: String = _take.get("species_id", "")
	if _take.has("legend"):
		legend_takes -= 1
		if legend_takes <= 0:   # spooked: it goes
			_log("legend_gone", {"id": legend["id"]})
			legend = {}
		id = ""   # and brings no shoal with it
	if id != "":
		_boost_until[id] = time_s + float(_k["SHOAL_BOOST_S"])
	_take = {}
	phase = PHASE_FISHING


## Depth follows the lure's kind and how it is reeled; never below the
## surface, never deeper than the lure runs or the water allows.
func _update_depth() -> void:
	var lure: Dictionary = _ctx["lure"]
	var water := water_depth()
	var ceiling := minf(float(lure["run_depth_max_m"]), water * 0.9)
	var sink := float(lure["sink_rate_m_per_s"])
	if boat:
		# The drift drags the line aslant: the lure cannot get as deep (R23).
		ceiling = minf(float(lure["run_depth_max_m"]), water * 0.95) * BoatDrift.line_cos(drift_ms, sink)
	if Presentation.is_float(lure):
		# Under a float the bait hangs at the set depth (or just off the bottom).
		depth_m = float(lure["run_depth_max_m"])
	elif Presentation.is_bottom(lure) and not boat:
		# From the shore a bottom rig follows the bed as it is dragged in;
		# from a boat it is a sinker like any other.
		depth_m = water * FightSetup.BOTTOM_ON_BED
		return
	elif sink > 0.0:
		# A sinker: falls while slack, rises as it is reeled in.
		depth_m += (sink * (1.0 - _reel) - float(_k["RISE_PER_M"]) * retrieve_ms) * DT
	else:
		# A diving lure: heads for a depth that grows with reel speed.
		depth_m = move_toward(depth_m, dive_depth(lure, _reel), float(_k["DIVE_M_PER_S"]) * DT)
	depth_m = clampf(depth_m, 0.0, maxf(ceiling, 0.0))


## Where a diving lure runs while the reel turns at this share of its speed;
## with the reel still it floats up to the surface.
static func dive_depth(lure: Dictionary, reel: float) -> float:
	var lo := float(lure["run_depth_min_m"])
	return lo + (float(lure["run_depth_max_m"]) - lo) * reel if reel > REEL_STILL else 0.0


func _refresh_rates() -> void:
	_refresh_left = RATE_REFRESH_S
	_ctx["play"]["cast_m"] = lure_distance_m
	if Presentation.is_float(_ctx["lure"]):
		_ctx["play"]["lure_depth_m"] = minf(float(_ctx["lure"]["run_depth_max_m"]), water_depth() * 0.9)
	elif Presentation.is_bottom(_ctx["lure"]):
		_ctx["play"]["lure_depth_m"] = depth_m
		_ctx["play"]["retrieve_speed"] = 1.0
	elif controlled:
		# What the player does is what the model sees (data_model 5.2, 5.3).
		_ctx["play"]["lure_depth_m"] = depth_m
		_ctx["play"]["retrieve_speed"] = 1.0 + 19.0 * _reel
	for sp: Dictionary in _species:
		_rates[sp["id"]] = bite(_k, _ctx, sp, water_depth())


## How a species answers what hangs in the water as ctx["play"] says: how
## often it comes, how often it then takes, how often its mouth goes round the
## hook (stage 4's fit) and how long the strike has.
static func bite(k: Dictionary, ctx: Dictionary, sp: Dictionary, depth: float) -> Dictionary:
	var env := CatchModel.environment(k, ctx["spot"], ctx["position"], ctx["conditions"])
	var pres := CatchModel.presence(k, sp, ctx["spot"], ctx["position"], ctx["conditions"], env, depth)
	var attr := CatchModel.attraction(k, sp, ctx["lure"], ctx["play"], env, depth)
	var com := CatchModel.commit(k, sp, ctx["spot"], ctx["rod"], ctx["leader"], env, pres["presence"], attr["attraction"])
	return {
		"rate_interest": com["rate_interest"], "commit": com["commit"], "window_s": float(com["strike_window_s"]) * Progress.strike_window_factor(k, ctx["angler"]),
		"mouth": CatchModel.hook(k, sp, ctx["rod"], ctx["line"], ctx["lure"], 1.0)["H1"],
		"stages": {"water_depth_m": depth, "presence": pres, "attraction": attr, "commit": com},
	}


## The water under the lure: from the shore, at the lure's distance; from a
## boat, under the boat where the drift has taken it (R23).
func water_depth() -> float:
	var x := lure_distance_m + drift_m if boat else lure_distance_m
	return CatchModel.depth_at(_ctx["position"]["depth_profile"], x)


func _species_by_id(id: String) -> Dictionary:
	for sp: Dictionary in _species:
		if sp["id"] == id:
			return sp
	return {}


func _log(event: String, data: Dictionary) -> void:
	var entry := {"time_s": time_s, "event": event, "lure_distance_m": lure_distance_m, "float_drift_m": float_drift_m}
	entry.merge(data)
	events.append(entry)
