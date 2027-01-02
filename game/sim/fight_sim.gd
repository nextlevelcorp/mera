class_name FightSim
extends RefCounted
## Real-time fight, docs/data_model.md section 5.5. Fixed time step, seeded,
## no nodes: the scene feeds player input each tick and draws the returned
## state. The same seed and the same inputs always give the same fight.
##
## Player input per tick (two thumbs, PRD F8):
##   reel     0..1  left thumb: retrieve effort
##   rod      0..1  right thumb: pulling the rod against the fish
##   drag_kg  0..reel.drag_max_kg  right thumb: drag setting
##   steer    -1..1 optional: side strain, the rod pulled left or right
##
## Added 2026-11-15 (owner: complete the fight): a running fish also runs
## sideways, and side strain against its heading slows that and tires it
## faster; a thrashing fish near the surface may jump, and a hard rod pull
## during a jump can throw the hook (ease the rod, keep reeling); the landing
## is the player's: reel the fish up while it hangs calm, wait while it kicks.
##
## Added 2026-12-19 (owner: each species reacts in its own way): a fish with
## a high dive bores for the bottom or the rocks when it runs; a rod held up
## turns it, a fish left alone reaches the cover, where the line may chafe
## through (more on rough ground, less with an abrasion-proof leader). A fish
## with a high head_shake shakes its head when it stops running; a hard rod
## during the shake can throw the hook, like a jump.
##
## Changed 2027-01-01 (owner: the rod and the strain must be felt): the rod is
## pumped. A pull lifts it and brings the fish by one stroke (PUMP_M), slower
## the harder the fish pulls; at the top the arms can lift no further. Let go
## and it comes down again, to be wound up on the way: lowered with the reel
## still, it leaves loose line, and a loose line neither tires nor holds a fish.
##
## Added 2027-01-02 (owner: a running fish should drag the rod down): a run
## that pulls harder than the arms can hold takes the rod down, and the fish
## gains that line. Pulled flat the rod is no spring any more: hauling on it
## tears the hook out, letting go (or a drag that gives line) does not.

const TICK_HZ := 30
const DT := 1.0 / TICK_HZ

enum FishState { RUN, REST, THRASH }

const OUTCOME_NONE := ""
const OUTCOME_LANDED := "landed"
const OUTCOME_LINE_BREAK := "line_break"
const OUTCOME_LEADER_CUT := "leader_cut"
const OUTCOME_HOOK_PULLED := "hook_pulled"
const OUTCOME_LOST_AT_EDGE := "lost_at_edge"

# Fixed for the fight.
var weight_kg: float
var f_max: float
var e0: float
var b_eff: float
var hook_hold: float
var landing_q: float
var cut_rate: float
var run_speed: float
var angler_pull_max: float
var retrieve_m_per_s: float
var drag_max: float
var smoothness_n: float
var thrash_n: float
var stamina_n: float

# Changing state.
var time_s := 0.0
var energy: float
var distance_m: float
var line_rate := 0.0        ## m/s of line in the last tick: above 0 the fish takes it, below it comes in
var fish_state: int = FishState.RUN
var state_left_s := 0.0
var tension := 0.0
var strain_s := 0.0
var landing_s := 0.0
var in_landing := false
var outcome := OUTCOME_NONE
var cap_applied := false
var side_m := 0.0          ## sideways from the line of the cast, + is right
var heading := 1.0         ## -1 or 1: which way the fish runs sideways
var rod_up := 0.0          ## how high the rod is lifted, 0..1 of a stroke
var top_s := 0.0           ## how long it has been held at the top, where it brings nothing more
var dragged := false       ## a run is taking the rod down
var flat_s := 0.0          ## how long a run has held the rod pulled flat against the Pull
var torn_flat := false
var loose_m := 0.0         ## line left loose by a rod lowered with the reel still
var jumping := false
var jump_left_s := 0.0
var thrown_on_jump := false
var lift := 0.0            ## landing: 0 at the water, 1 over the rail
var kicking := false       ## landing: the fish is kicking on the line
var lift_height_m := 1.0   ## landing: from the water to the rail or the quay edge (up the sand on a beach)
var weight_share := 1.0    ## landing: the share of the fish's weight on the line (less when dragged up a beach)
var kick_risk_min := 0.0   ## landing: the least risk of a kick reeled through
var _kick_left_s := 0.0
var diving := false        ## this run is a dive for the bottom or the rocks
var dive_reach := 0.0      ## 0..1: how close the diving fish is to the cover
var cut_on_dive := false
var shaking := false       ## the fish is shaking its head
var shake_left_s := 0.0
var thrown_on_shake := false
var dive_n: float
var shake_n: float
var dive_cut_p: float      ## chance the line chafes through when the fish reaches the cover
var events: Array[Dictionary] = []

var _k: Dictionary
var _rng := RandomNumberGenerator.new()
var _rng_b := RandomNumberGenerator.new()   # sideways runs, jumps, landing kicks
var _rng_c := RandomNumberGenerator.new()   # dives and head shakes
var _run_started := false


## ctx: the same context CatchModel.resolve takes. hook_hold: the h of stage 4.
func _init(ctx: Dictionary, k: Dictionary, hook_hold_value: float, seed_value: int) -> void:
	_k = k
	_rng.seed = seed_value
	_rng_b.seed = seed_value * 31 + 17
	_rng_c.seed = seed_value * 53 + 29
	var sp: Dictionary = ctx["species"]
	var est := CatchModel.fight(k, sp, ctx["position"], ctx["reel"], ctx["line"], ctx["leader"], ctx["angler"], ctx["play"])
	var env := CatchModel.environment(k, ctx["spot"], ctx["position"], ctx["conditions"])
	weight_kg = est["W_kg"]
	f_max = est["Fmax_kgf"]
	e0 = est["E0"]
	b_eff = est["Beff"]
	cut_rate = est["cut_rate_per_s"]
	lift_height_m = lift_height(k, ctx["position"])
	weight_share = float(k["BEACH_WEIGHT_SHARE"]) if String(ctx["position"].get("stage", "")) == "beach" else 1.0
	kick_risk_min = float(k["LAND_KICK_RISK_MIN"]) if String(ctx["position"].get("stage", "")) != "beach" else 0.0
	# A named big fish comes up in the net a neighbour lowers: the line
	# carries a share of it only (Legends, 2026-12-23).
	var netted := bool(ctx["play"].get("net", false))
	if netted:
		# A heavier fish lies heavier in the net: never more than NET_LINE_SHARE
		# of the line's strength hangs on the line.
		weight_share = minf(float(k["NET_WEIGHT_SHARE"]), float(k["NET_LINE_SHARE"]) * b_eff / weight_kg)
	landing_q = CatchModel.landing(k, ctx["position"], env, weight_kg * (weight_share if netted else 1.0), b_eff)["landing_q"]
	hook_hold = hook_hold_value
	run_speed = float(k["RUN_SPEED_BASE"]) + float(k["RUN_SPEED_RANGE"]) * CatchModel.n(float(sp["speed"]))
	angler_pull_max = float(k["ANGLER_PULL_BASE"]) + float(k["ANGLER_PULL_RANGE"]) * CatchModel.n(float(ctx["rod"]["power"]))
	retrieve_m_per_s = float(ctx["reel"]["retrieve_m_per_s"])
	drag_max = float(ctx["reel"]["drag_max_kg"])
	smoothness_n = CatchModel.n(float(ctx["reel"]["smoothness"]))
	thrash_n = CatchModel.n(float(sp["surface_thrash"]))
	stamina_n = CatchModel.n(float(sp["stamina"]))
	dive_n = CatchModel.n(float(sp["dive"]))
	shake_n = CatchModel.n(float(sp["head_shake"]))
	dive_cut_p = float(k["DIVE_CUT_SHARE"]) * CatchModel.n(float(ctx["position"]["structure"])) * (1.0 - CatchModel.n(float(ctx["leader"]["abrasion_resistance"])))
	energy = e0
	distance_m = float(ctx["play"]["hook_distance_m"])
	_enter(FishState.RUN)


## An angler who has never landed a fish has luck in the fight too: what goes
## wrong by chance (the hook, teeth, the rocks, the lift) goes wrong share
## times as often. A line pulled past its strength still breaks.
func lend_luck(share: float) -> void:
	hook_hold = 1.0 - (1.0 - hook_hold) * share
	landing_q = 1.0 - (1.0 - landing_q) * share
	cut_rate *= share
	dive_cut_p *= share
	kick_risk_min *= share


func is_over() -> bool:
	return outcome != OUTCOME_NONE


## Advances one tick and returns the state to draw.
func step(input: Dictionary) -> Dictionary:
	if is_over():
		return snapshot()
	var reel: float = clampf(float(input.get("reel", 0.0)), 0.0, 1.0)
	var rod: float = clampf(float(input.get("rod", 0.0)), 0.0, 1.0)
	var drag: float = clampf(float(input.get("drag_kg", 0.0)), 0.0, drag_max)
	var steer: float = clampf(float(input.get("steer", 0.0)), -1.0, 1.0)
	time_s += DT

	line_rate = 0.0
	if in_landing:
		_step_landing(reel)
		return snapshot()

	# Fish behaviour.
	state_left_s -= DT
	if state_left_s <= 0.0:
		_next_state()
	var energy_share := clampf(energy / e0, 0.0, 1.0)
	var effort: float = float(_k["EFFORT"][_state_name()])
	var fish_pull := f_max * effort * sqrt(energy_share)
	if shaking:
		# Each shake of the head is a thump on the line.
		fish_pull *= 1.0 + float(_k["SHAKE_PULL"]) * absf(sin(TAU * float(_k["SHAKE_HZ"]) * shake_left_s))
	# Loose line carries nothing until the fish or the reel has taken it up.
	var tight := 1.0 - clampf(loose_m / float(_k["LOOSE_FULL_M"]), 0.0, 1.0)
	fish_pull *= tight

	# Tension: fish and angler pull against each other, the drag is the limit.
	var angler_pull := angler_pull_max * (0.5 * reel + 0.5 * rod) * tight
	var demand := fish_pull + angler_pull
	var slipping := demand > drag
	tension = minf(demand, drag)

	# A run that starts against a slipping drag overshoots the setting.
	if _run_started:
		_run_started = false
		if slipping:
			var spike := drag * (1.0 + float(_k["SPIKE"]) * (1.0 - smoothness_n))
			if spike > b_eff:
				tension = spike
				return _finish(OUTCOME_LINE_BREAK)

	# Line break.
	if tension > b_eff:
		return _finish(OUTCOME_LINE_BREAK)
	if tension > float(_k["STRAIN_SHARE"]) * b_eff:
		strain_s += DT
		if strain_s > float(_k["STRAIN_LIMIT_S"]):
			return _finish(OUTCOME_LINE_BREAK)
	else:
		strain_s = 0.0

	# Teeth on the leader.
	if cut_rate > 0.0 and _rng.randf() < cut_rate * DT:
		return _finish(OUTCOME_LEADER_CUT)

	# Slack line lets the hook fall out: the fish is not running and the
	# angler is not keeping pressure on it.
	if fish_state != FishState.RUN and angler_pull < float(_k["SLACK_SHARE"]) * angler_pull_max:
		if _rng.randf() < float(_k["SLACK_HAZARD"]) * (1.0 - hook_hold) * DT:
			return _finish(OUTCOME_HOOK_PULLED)

	# A jump: a tight rod on a fish in the air lets it throw the hook.
	if jumping:
		jump_left_s -= DT
		# The first JUMP_GRACE_S are the player's time to react.
		if rod > 0.5 and jump_left_s < float(_k["JUMP_S"]) - float(_k["JUMP_GRACE_S"]) and _rng_b.randf() < float(_k["JUMP_HAZARD"]) * (1.0 - hook_hold) * DT:
			thrown_on_jump = true
			return _finish(OUTCOME_HOOK_PULLED)
		if jump_left_s <= 0.0:
			jumping = false

	# A head shake: like a jump, a hard rod lets it throw the hook.
	if shaking:
		shake_left_s -= DT
		if rod > 0.5 and shake_left_s < float(_k["SHAKE_S"]) - float(_k["SHAKE_GRACE_S"]) and _rng_c.randf() < float(_k["SHAKE_HAZARD"]) * (1.0 - hook_hold) * DT:
			thrown_on_shake = true
			return _finish(OUTCOME_HOOK_PULLED)
		if shake_left_s <= 0.0:
			shaking = false

	# A dive: the rod held up turns the fish; left alone it reaches the cover
	# in DIVE_REACH_S, where the line may chafe through.
	if diving:
		if rod > 0.5:
			dive_reach = maxf(dive_reach - rod * DT / float(_k["DIVE_TURN_S"]), 0.0)
		else:
			dive_reach += DT / float(_k["DIVE_REACH_S"])
		if dive_reach >= 1.0:
			diving = false
			if _rng_c.randf() < dive_cut_p:
				cut_on_dive = true
				return _finish(OUTCOME_LINE_BREAK)
			dive_reach = 0.0

	# Sideways: a running fish goes its own way; side strain against its
	# heading (rod pulled the other way) slows it and tires it faster.
	var strain := absf(steer) * rod if steer * heading < 0.0 else 0.0
	if fish_state == FishState.RUN:
		side_m += heading * run_speed * effort * sqrt(energy_share) * float(_k["LATERAL_SHARE"]) * (1.0 - float(_k["SIDE_STRAIN_TURN"]) * strain) * DT
	else:
		side_m = move_toward(side_m, 0.0, float(_k["SIDE_RETURN_M_PER_S"]) * (0.5 * reel + 0.5 * rod) * DT)
	var side_max := float(_k["SIDE_MAX_SHARE"]) * distance_m
	side_m = clampf(side_m, -side_max, side_max)

	var was_m := distance_m
	# Line out or line in. Only the fish can take line, and only when it pulls
	# harder than the drag; the angler's own pull makes the spool slip, which
	# wastes part of the effort (drag / demand) but gives no line. Until
	# 2027-01-01 it did, and the Pull pad lost every fish on the preset drag.
	if fish_pull > drag:
		distance_m += run_speed * effort * sqrt(energy_share) * (demand - drag) / demand * DT
	# Line comes in whenever the drag holds; the harder the fish pulls against
	# the drag setting, the slower it comes.
	var held := (1.0 - fish_pull / drag) * minf(drag / maxf(demand, 0.001), 1.0) if fish_pull < drag else 0.0
	distance_m -= reel * tight * retrieve_m_per_s * held * DT
	_pump(reel, rod, held, minf(fish_pull, drag) / angler_pull_max)
	if loose_m > 0.0:
		loose_m = maxf(loose_m - (reel * float(_k["LOOSE_REEL_M_PER_S"]) + (run_speed * effort if fish_state == FishState.RUN else 0.0)) * DT, 0.0)
	distance_m = maxf(distance_m, 0.0)
	line_rate = (distance_m - was_m) / DT

	# Flat against a run: nothing springs any more. A slipping drag still gives.
	flat_s = flat_s + DT if dragged and not diving and rod > 0.5 and rod_up <= 0.02 and fish_pull <= drag else 0.0
	if flat_s > float(_k["FLAT_GRACE_S"]) and _rng_c.randf() < float(_k["FLAT_HAZARD"]) * (1.0 - hook_hold) * DT:
		torn_flat = true
		return _finish(OUTCOME_HOOK_PULLED)

	# Tiring.
	energy = maxf(energy - (tension * (1.0 + float(_k["SIDE_STRAIN_DRAIN"]) * strain) + float(_k["REST_DRAIN"]) * f_max) * DT, 0.0)

	if energy <= float(_k["LAND_ENERGY"]) * e0 and distance_m <= float(_k["LAND_DISTANCE_M"]):
		in_landing = true
		landing_s = 0.0
		flat_s = 0.0
		jumping = false
		diving = false
		shaking = false
		_kick_left_s = _rng_b.randf_range(1.0, 2.2)

	# The 90 s rule (PRD F8): a game rule, not realism. Only a tired fish that
	# is already close to the shore counts as landed (owner, 2026-11-13); a
	# fish still far out pulls the hook.
	if time_s >= float(_k["FIGHT_CAP_S"]) and not is_over():
		cap_applied = true
		var tired := energy <= float(_k["CAP_LAND_ENERGY"]) * e0
		var close := distance_m <= float(_k["CAP_LAND_DISTANCE_M"])
		return _finish(OUTCOME_LANDED if tired and close else OUTCOME_HOOK_PULLED)
	return snapshot()


## One tick of the rod's stroke. held: how much of an effort brings line in;
## load: the fish's pull over what the arms can lift.
func _pump(reel: float, rod: float, held: float, load: float) -> void:
	var was := rod_up
	var hold := float(_k["RUN_HOLD_SHARE"])
	dragged = fish_state == FishState.RUN and load > hold
	if dragged:
		# The run takes the rod down, at once if it is let go, and the line with it.
		top_s = 0.0
		var down_s := lerpf(float(_k["RUN_DOWN_S"]) * (1.0 - hold) / (load - hold), float(_k["PUMP_DOWN_S"]), 1.0 - minf(rod / maxf(rod_up, 0.01), 1.0))
		rod_up = maxf(rod_up - DT / down_s, 0.0)
		distance_m += (was - rod_up) * float(_k["PUMP_M"])
		return
	top_s = top_s + DT if rod_up >= 0.99 and rod >= 0.99 else 0.0
	if rod > rod_up:
		rod_up = minf(rod_up + (0.35 + 0.65 * held) * DT / float(_k["PUMP_UP_S"]), rod)
		distance_m -= (rod_up - was) * float(_k["PUMP_M"]) * held
	else:
		rod_up = maxf(rod_up - DT / float(_k["PUMP_DOWN_S"]), rod)
		# Wound up on the way down, the line stays tight.
		if reel < 0.2:
			loose_m += (was - rod_up) * float(_k["PUMP_M"])


func snapshot() -> Dictionary:
	return {
		"time_s": time_s, "tension_kg": tension, "line_strength_kg": b_eff,
		"energy_share": energy / e0, "distance_m": distance_m, "line_rate_m_s": line_rate,
		"fish_state": _state_name(), "in_landing": in_landing,
		"strain_s": strain_s, "outcome": outcome, "cap_applied": cap_applied,
		"rod_up": rod_up, "top_s": top_s, "loose_m": loose_m, "dragged": dragged, "flat_s": flat_s, "torn_flat": torn_flat, "spent": energy <= float(_k["SPENT_ENERGY"]) * e0,
		"side_m": side_m, "heading": heading, "jumping": jumping, "jump_left_s": jump_left_s,
		"thrown_on_jump": thrown_on_jump, "lift": lift, "kicking": kicking,
		"lift_height_m": lift_height_m,
		"diving": diving, "dive_reach": dive_reach, "cut_on_dive": cut_on_dive,
		"shaking": shaking, "thrown_on_shake": thrown_on_shake,
	}


## The result's title key: a fish lost to its own move is named for it.
static func outcome_key(result: String, state: Dictionary) -> String:
	if result == OUTCOME_LINE_BREAK and bool(state.get("cut_on_dive", false)):
		return "FIGHT_DIVE_CUT"
	if result == OUTCOME_HOOK_PULLED and bool(state.get("thrown_on_shake", false)):
		return "FIGHT_SHAKE_THROWN"
	if result == OUTCOME_HOOK_PULLED and bool(state.get("torn_flat", false)):
		return "FIGHT_FLAT_TORN"
	if result == OUTCOME_HOOK_PULLED and bool(state.get("thrown_on_jump", false)):
		return "FIGHT_JUMP_THROWN"
	return "FIGHT_%s" % result.to_upper()


## Runs a whole fight with a policy: Callable(state: Dictionary) -> input Dictionary.
func run(policy: Callable) -> Dictionary:
	var state := snapshot()
	while not is_over():
		state = step(policy.call(state))
	return state


## The landing is the player's (owner, 2026-11-15 and 2026-11-21): the fish
## hangs on the line and is reeled straight up the bridge or quay wall,
## lift_height_m of it (LIFT_HEIGHT_*_M), at LAND_LIFT_M_PER_S at full reel.
## Its whole weight is on the line now, and a kick adds a surge: up to
## LAND_KICK_SURGE of its weight while reeling through it, 40 % of that when
## the reel is still or within LAND_KICK_GRACE_S of the kick. More than the line holds parts it, so a heavy fish on a
## light line must be lifted between kicks. A kick reeled through can also
## shake the hook, more easily the worse the landing chance (landing_q) of
## this fish at this place; a fish left hanging may work the hook loose.
func _step_landing(reel: float) -> void:
	landing_s += DT
	_kick_left_s -= DT
	if _kick_left_s <= 0.0:
		kicking = not kicking
		_kick_left_s = float(_k["LAND_KICK_S"]) if kicking else _rng_b.randf_range(1.0, 2.2)
	var reeling := reel > 0.3
	var surge := 0.0
	# The angler gets LAND_KICK_GRACE_S to feel the kick and stop the reel.
	if kicking:
		var into_kick := float(_k["LAND_KICK_S"]) - _kick_left_s
		surge = float(_k["LAND_KICK_SURGE"]) * (1.0 if reeling and into_kick > float(_k["LAND_KICK_GRACE_S"]) else 0.4)
	tension = weight_kg * weight_share * (1.0 + surge)
	if tension > b_eff:
		_finish(OUTCOME_LINE_BREAK)
		return
	var risk := 1.0 - landing_q
	var hazard := float(_k["LAND_HANG_HAZARD"])
	hazard *= risk
	# Even a small fish flaps off the hook if it is lifted through a kick; on a
	# beach it lies on the sand.
	if kicking and reeling:
		hazard += float(_k["LAND_KICK_HAZARD"]) * maxf(risk, kick_risk_min)
	if _rng_b.randf() < hazard * DT:
		_finish(OUTCOME_LOST_AT_EDGE)
		return
	lift = minf(lift + reel * float(_k["LAND_LIFT_M_PER_S"]) * DT / lift_height_m, 1.0)
	if lift >= 1.0:
		_finish(OUTCOME_LOST_AT_EDGE if _rng.randf() < risk * float(_k["LAND_BASE_SHARE"]) else OUTCOME_LANDED)


## How far the fish is lifted at the end: up a bridge's side, a quay's edge
## or the rocks (as high as a quay's); on a beach, how far it is drawn up the
## sand out of the wash.
static func lift_height(k: Dictionary, position: Dictionary) -> float:
	match String(position.get("stage", "bridge")):
		"beach":
			return float(k["LIFT_HEIGHT_BEACH_M"])
		"quay", "rocks":
			return float(k["LIFT_HEIGHT_QUAY_M"]) + float(position.get("drop_m", 0.0))   # higher over low water (Tide)
		"boat":
			return float(k["LIFT_HEIGHT_BOAT_M"])   # over the gunwale (R23)
	return float(k["LIFT_HEIGHT_BRIDGE_M"])


func _finish(result: String) -> Dictionary:
	outcome = result
	events.append({"time_s": time_s, "event": result, "tension_kg": tension, "energy_share": energy / e0, "distance_m": distance_m})
	return snapshot()


func _next_state() -> void:
	match fish_state:
		FishState.RUN:
			_enter(FishState.REST)
		_:
			var near_surface := distance_m <= float(_k["THRASH_DISTANCE_M"])
			if fish_state == FishState.REST and near_surface and _rng.randf() < thrash_n:
				_enter(FishState.THRASH)
				if _rng_b.randf() < thrash_n * float(_k["JUMP_SHARE"]):
					jumping = true
					jump_left_s = float(_k["JUMP_S"])
					events.append({"time_s": time_s, "event": "jump", "distance_m": distance_m})
			else:
				_enter(FishState.RUN)
	# A fish that stops running may shake its head (not while in the air).
	if fish_state != FishState.RUN and not jumping and _rng_c.randf() < shake_n * float(_k["SHAKE_SHARE"]):
		shaking = true
		shake_left_s = float(_k["SHAKE_S"])
		events.append({"time_s": time_s, "event": "shake", "distance_m": distance_m})


func _enter(state: int) -> void:
	fish_state = state
	var span: Array = _k["STATE_SECONDS"][_state_name()]
	var base := _rng.randf_range(float(span[0]), float(span[1]))
	# Fish with more stamina run longer and rest less.
	if state == FishState.RUN:
		base *= 0.75 + 0.5 * stamina_n
	elif state == FishState.REST:
		base *= 1.25 - 0.5 * stamina_n
	state_left_s = base
	_run_started = state == FishState.RUN
	if state == FishState.RUN:
		heading = 1.0 if _rng_b.randf() < 0.5 else -1.0
		shaking = false
		diving = _rng_c.randf() < dive_n * float(_k["DIVE_SHARE"])
		if diving:
			events.append({"time_s": time_s, "event": "dive", "distance_m": distance_m})
	else:
		diving = false
	dive_reach = 0.0
	events.append({"time_s": time_s, "event": "state:%s" % _state_name(), "energy_share": energy / e0 if e0 > 0.0 else 0.0, "distance_m": distance_m})


func _state_name() -> String:
	match fish_state:
		FishState.RUN:
			return "run"
		FishState.REST:
			return "rest"
		_:
			return "thrash"
