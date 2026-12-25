class_name CatchModel
extends RefCounted
## Staged catch resolution, docs/data_model.md section 5. Pure functions: no
## nodes, no globals, no randomness. Every stage returns a Dictionary that holds
## the inputs it used ("inputs") next to its results, so the "why" view and the
## tests read the same record (PRD F10).
##
## The fight here is the closed-form estimate at a constant drag; the real-time
## fight is FightSim. Not ported yet: the shoal follow-up after a take (5.3).

## Attribute 1-20 -> 0..1.
static func n(attribute: float) -> float:
	return (attribute - 1.0) / 19.0


## 1 inside [lo, hi], falling linearly to 0 at distance `margin` outside.
static func band(x: float, lo: float, hi: float, margin: float) -> float:
	if x >= lo and x <= hi:
		return 1.0
	var distance: float = lo - x if x < lo else x - hi
	return clampf(1.0 - distance / margin, 0.0, 1.0)


## profile: Array of {distance_m, depth_m}, sorted by distance.
static func depth_at(profile: Array, distance_m: float) -> float:
	var first: Dictionary = profile[0]
	if distance_m <= float(first["distance_m"]):
		return float(first["depth_m"])
	for i in range(1, profile.size()):
		var a: Dictionary = profile[i - 1]
		var b: Dictionary = profile[i]
		if distance_m <= float(b["distance_m"]):
			var t := (distance_m - float(a["distance_m"])) / (float(b["distance_m"]) - float(a["distance_m"]))
			return lerpf(float(a["depth_m"]), float(b["depth_m"]), t)
	return float((profile[profile.size() - 1] as Dictionary)["depth_m"])


## ctx keys:
##   species, spot, position, rod, reel, line, leader, lure, angler (records)
##   conditions {slot, month, wind_dir, wind_ms, weather (clear if absent), tide (where there is one)}
##   play {cast_m, lure_depth_m, retrieve_speed, timing_quality, fish_length_cm, drag_kg, hook_distance_m}
## k: the constants block of data/constants.json.
static func resolve(ctx: Dictionary, k: Dictionary) -> Dictionary:
	var species: Dictionary = ctx["species"]
	var spot: Dictionary = ctx["spot"]
	var position: Dictionary = ctx["position"]
	var cond: Dictionary = ctx["conditions"]
	var play: Dictionary = ctx["play"]

	var env := environment(k, spot, position, cond)
	var water_depth := depth_at(position["depth_profile"], float(play["cast_m"]))
	var pres := presence(k, species, spot, position, cond, env, water_depth)
	var attr := attraction(k, species, ctx["lure"], play, env, water_depth)
	var com := commit(k, species, spot, ctx["rod"], ctx["leader"], env, pres["presence"], attr["attraction"])
	var hk := hook(k, species, ctx["rod"], ctx["line"], ctx["lure"], float(play["timing_quality"]))
	var fg := fight(k, species, position, ctx["reel"], ctx["line"], ctx["leader"], ctx["angler"], play)
	var land := landing(k, position, env, float(fg["W_kg"]), float(fg["Beff"]))

	# P(landed | take, strike in the window): zero if the line breaks; otherwise the
	# hook must hold, the leader must not be cut by teeth, and the landing must work.
	var p_land: float = 0.0 if fg["line_breaks"] else float(hk["hook"]) * (1.0 - float(fg["p_cut"])) * float(land["landing_q"])
	return {
		"environment": env,
		"water_depth_m": water_depth,
		"presence": pres,
		"attraction": attr,
		"commit": com,
		"hook": hk,
		"fight": fg,
		"landing": land,
		"chain": {"inputs": {"hook": hk["hook"], "p_cut": fg["p_cut"], "landing_q": land["landing_q"], "line_breaks": fg["line_breaks"]}, "p_land_given_take": p_land},
	}


## Sum of take rates (per second) over every species at the spot, with the same
## tackle and play. median wait for any take = ln(2) / total.
static func total_take_rate(ctx: Dictionary, k: Dictionary, species_records: Array) -> float:
	var total := 0.0
	var spot: Dictionary = ctx["spot"]
	for entry: Dictionary in spot["species"]:
		for sp: Dictionary in species_records:
			if sp["id"] == entry["species_id"]:
				var c := ctx.duplicate()
				c["species"] = sp
				total += float(resolve(c, k)["commit"]["rate_take"])
	return total


static func median_wait_s(rate_per_s: float) -> float:
	return log(2.0) / rate_per_s if rate_per_s > 0.0 else INF


# ------------------------------------------------------------------ stage 0

static func environment(k: Dictionary, spot: Dictionary, position: Dictionary, cond: Dictionary) -> Dictionary:
	var exposure: float = float(position["exposure_by_wind"][cond["wind_dir"]])
	var chop: float = exposure * minf(float(cond["wind_ms"]) / 10.0, 1.0)
	var sky := Weather.effect(k, cond)
	var clarity: float = clampf(float(spot["typical_clarity"]) - float(k["CHOP_CLARITY"]) * chop + float(sky["clarity"]), 1.0, 20.0)
	var light: float = float(k["LIGHT"][cond["slot"]]) * float(sky["light"])
	return {
		"inputs": {"weather": String(cond.get("weather", "clear")), "exposure": exposure, "wind_ms": float(cond["wind_ms"]), "typical_clarity": float(spot["typical_clarity"]), "slot": cond["slot"]},
		"chop": chop, "clarity_eff": clarity, "light": light, "visibility": n(clarity) * light,
	}


const WIND_DIRECTIONS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]


## 0..1: how much of the wind blows straight at an angler facing `facing`.
## wind_dir is where the wind comes from.
static func headwind(facing: String, wind_dir: String, wind_ms: float) -> float:
	var steps: int = WIND_DIRECTIONS.find(wind_dir) - WIND_DIRECTIONS.find(facing)
	return maxf(0.0, cos(steps * PI / 4.0)) * minf(wind_ms / 10.0, 1.0)


## Cast distance, docs/data_model.md 5.0. power_input 0..1 comes from the player.
## The aim error itself is drawn by the caller from aim_sigma_rad (seeded).
static func cast(k: Dictionary, rod: Dictionary, lure: Dictionary, angler: Dictionary, position: Dictionary, cond: Dictionary, power_input: float) -> Dictionary:
	var weight: float = float(lure["weight_g"])
	var reach_ref: float = float(k["CAST_LEN_FACTOR"]) * float(rod["length_m"]) * (1.0 + log(1.0 + weight) / log(1.0 + float(k["CAST_WEIGHT_REF_G"])))
	var weight_fit: float = maxf(float(k["CAST_FIT_MIN"]), band(weight, float(rod["cast_weight_min_g"]), float(rod["cast_weight_max_g"]), float(rod["cast_weight_max_g"])))
	var skill: float = float(k["CAST_SKILL_BASE"]) + (1.0 - float(k["CAST_SKILL_BASE"])) * n(float(angler["casting_distance"]))
	var head := headwind(position["facing"], cond["wind_dir"], float(cond["wind_ms"]))
	# A float with its bait hanging under it drags in the air and on the line (R12, design fill).
	var rig_factor: float = float(k["FLOAT_CAST_FACTOR"]) if Presentation.is_float(lure) else 1.0
	var cast_max: float = reach_ref * weight_fit * skill * (1.0 - float(k["CAST_HEADWIND"]) * head) * rig_factor
	var cast_m: float = cast_max * clampf(power_input, 0.0, 1.0)
	return {
		"inputs": {"rod_length_m": float(rod["length_m"]), "lure_weight_g": weight, "cast_weight_min_g": float(rod["cast_weight_min_g"]), "cast_weight_max_g": float(rod["cast_weight_max_g"]), "casting_distance": float(angler["casting_distance"]), "facing": position["facing"], "wind_dir": cond["wind_dir"], "wind_ms": float(cond["wind_ms"]), "power_input": power_input},
		"reach_ref_m": reach_ref, "weight_fit": weight_fit, "skill": skill, "headwind": head, "rig_factor": rig_factor,
		"cast_max_m": cast_max, "cast_m": cast_m,
		"aim_sigma_rad": float(k["AIM_SIGMA_BASE"]) - float(k["AIM_SIGMA_SKILL"]) * n(float(angler["casting_accuracy"])),
		"water_depth_m": depth_at(position["depth_profile"], cast_m),
		"lure_out_of_range": weight < float(rod["cast_weight_min_g"]) or weight > float(rod["cast_weight_max_g"]),
	}


# ------------------------------------------------------------------ stage 1

static func presence(k: Dictionary, sp: Dictionary, spot: Dictionary, position: Dictionary, cond: Dictionary, env: Dictionary, water_depth: float) -> Dictionary:
	var abundance := 0.0
	for entry: Dictionary in spot["species"]:
		if entry["species_id"] == sp["id"]:
			abundance = float(entry["abundance_by_month"][int(cond["month"]) - 1])
	var sky := Weather.effect(k, cond)
	var activity := Weather.activity(sp, cond, float(sky["dull"]))
	var rough := Weather.rough_factor(n(float(sp["aggression"])), float(sky["rough"]))
	# The weather's share alone, for the player's "why" panel.
	var in_clear := float(sp["activity_by_slot"][cond["slot"]])
	var d_min: float = float(sp["feeding_depth_min_m"])
	var d_max: float = float(sp["feeding_depth_max_m"])
	var depth_fit: float = clampf((water_depth - d_min) / (0.5 * (d_max - d_min)), 0.0, 1.0)
	var water_temp: float = float(spot["water_temp_by_month_c"][int(cond["month"]) - 1])
	var temp_fit := band(water_temp, float(sp["temp_min_c"]), float(sp["temp_max_c"]), float(k["TEMP_M"]))
	var structure: float = float(k["STRUCT_BASE"]) + (1.0 - float(k["STRUCT_BASE"])) * n(float(position["structure"]))
	var tide := Tide.appetite(k, cond)
	return {
		"inputs": {"tide_k": tide, "abundance": abundance, "activity": activity, "water_depth_m": water_depth, "water_temp_c": water_temp, "structure": float(position["structure"]),
			"weather": String(cond.get("weather", "clear")), "weather_k": rough * activity / in_clear if in_clear > 0.0 else 1.0},
		"D": depth_fit, "Theta": temp_fit, "S": structure,
		"presence": abundance * activity * depth_fit * temp_fit * structure * rough * tide,
	}


# ------------------------------------------------------------------ stage 2

## The shallow edge of where a kind feeds in this light: in full daylight it
## moves down by K.DAY_DEEP of its range here, at dawn, in the evening and
## under a dull sky it is the species' own (U7, design fill).
static func feeding_from(k: Dictionary, sp: Dictionary, env: Dictionary, water_depth: float) -> float:
	var d_min := float(sp["feeding_depth_min_m"])
	var bright := clampf((float(env.get("light", 0.0)) - float(k["DAY_LIGHT_FROM"])) / (1.0 - float(k["DAY_LIGHT_FROM"])), 0.0, 1.0)
	return d_min + float(k["DAY_DEEP"]) * bright * maxf(minf(float(sp["feeding_depth_max_m"]), water_depth) - d_min, 0.0)


## What it offers against what the species eats: its main food (the first of
## diet_tags) draws it fully, its other foods less, anything else little.
static func diet_fit(k: Dictionary, sp: Dictionary, offered: Array) -> float:
	var eats: Array = sp["diet_tags"]
	if not eats.is_empty() and eats[0] in offered:
		return 1.0
	return float(k["DIET_SECOND"]) if _shares_tag(offered, eats) else float(k["DIET_MISS"])


static func attraction(k: Dictionary, sp: Dictionary, lure: Dictionary, play: Dictionary, env: Dictionary, water_depth: float) -> Dictionary:
	var d_min: float = float(sp["feeding_depth_min_m"])
	var d_max: float = float(sp["feeding_depth_max_m"])
	var lure_depth: float = float(play["lure_depth_m"])
	var margin: float = float(k["REACH_BASE"]) + float(k["REACH_CLAR"]) * n(float(env["clarity_eff"]))
	# A popper's noise calls up fish that feed a little deeper than it runs (call_m, U7).
	var call := float(lure.get("call_m", 0.0))
	var from := feeding_from(k, sp, env, water_depth)
	# In bright daylight most of a kind lie deeper; some still feed high (U7).
	var reach := maxf(band(lure_depth, from - call, minf(d_max, water_depth), margin), float(k["DAY_HIGH"]) * band(lure_depth, d_min - call, minf(d_max, water_depth), margin))
	var diet_match := diet_fit(k, sp, lure["imitates"])
	var gape_cm: float = float(sp["mouth_gape_mm"]) / 10.0
	var size_fit := band(float(lure["length_cm"]), float(k["SIZE_LO"]) * gape_cm, float(k["SIZE_HI"]) * gape_cm, float(k["SIZE_M"]) * gape_cm)
	var speed_fit: float = 1.0 - float(k["SPEED_PEN"]) * absf(n(float(play["retrieve_speed"])) - n(float(sp["speed"])))
	if Presentation.is_bait(lure):
		# A still bait: fast hunters pass it by more often than slow grazers;
		# a live bait swims, and the more it moves the less that holds (R12).
		speed_fit = 1.0 - float(k["SPEED_PEN"]) * float(k["BAIT_STILL_PEN"]) * (1.0 - n(float(lure["action"]))) * n(float(sp["speed"]))
	var vis: float = float(env["visibility"])
	# Fish find a lure by sight (flash, action) and a bait by smell, whichever is stronger.
	var cue := maxf(0.5 * n(float(lure["flash"])) + 0.5 * n(float(lure["action"])), n(float(lure.get("scent", 1))))
	var detect: float = float(k["DETECT_BASE"]) + (1.0 - float(k["DETECT_BASE"])) * (vis + (1.0 - vis) * cue)
	# How well the hook was baited or the lure rigged (R20): a crooked bait looks wrong.
	var rig_q: float = float(k.get("RIG_Q_MIN", 1.0)) + (1.0 - float(k.get("RIG_Q_MIN", 1.0))) * clampf(float(lure.get("rig_quality", 1.0)), 0.0, 1.0)
	# Bright metal in clear daylight puts a wary fish off; in murk or low light it does not (U7, design fill).
	var over := clampf((float(lure["flash"]) - float(k["FLASH_SHY_FROM"])) / (20.0 - float(k["FLASH_SHY_FROM"])), 0.0, 1.0)
	var glare: float = clampf(1.0 - float(k["FLASH_SHY"]) * over * n(float(sp["caution"])) * vis, 0.0, 1.0)
	return {
		"inputs": {"lure_depth_m": lure_depth, "lure_length_cm": float(lure["length_cm"]), "retrieve_speed": float(play["retrieve_speed"]), "visibility": vis, "feeding_from_m": from},
		"G": reach, "M": diet_match, "Z": size_fit, "V": speed_fit, "F": detect,
		"Q": rig_q, "B": glare,
		"attraction": reach * diet_match * size_fit * speed_fit * detect * rig_q * glare,
	}


# ------------------------------------------------------------------ stage 3

static func commit(k: Dictionary, sp: Dictionary, spot: Dictionary, rod: Dictionary, leader: Dictionary, env: Dictionary, presence_value: float, attraction_value: float) -> Dictionary:
	var caution := n(float(sp["caution"]))
	var suspicion: float = caution * n(float(leader["visibility"])) * float(env["visibility"])
	var pressure: float = caution * n(float(spot["pressure"]))
	var c: float = clampf(
		float(k["COMMIT_BASE"]) + float(k["COMMIT_AGG"]) * n(float(sp["aggression"])) - float(k["COMMIT_LINE"]) * suspicion - float(k["COMMIT_PRESS"]) * pressure,
		float(k["COMMIT_MIN"]), float(k["COMMIT_MAX"]))
	var rate_interest: float = float(k["R0"]) * presence_value * attraction_value
	var rate_take: float = rate_interest * c
	var window: float = float(k["TW_BASE"]) + float(k["TW_SENS"]) * n(float(rod["sensitivity"])) + float(k["TW_AGG"]) * n(float(sp["aggression"]))
	return {
		"inputs": {"presence": presence_value, "attraction": attraction_value, "leader_visibility": float(leader["visibility"]), "caution": float(sp["caution"]), "aggression": float(sp["aggression"])},
		"suspicion": suspicion, "pressure": pressure, "commit": c,
		"rate_interest": rate_interest, "rate_take": rate_take,
		"median_wait_s": median_wait_s(rate_take), "strike_window_s": window,
	}


# ------------------------------------------------------------------ stage 4

static func hook(k: Dictionary, sp: Dictionary, rod: Dictionary, line: Dictionary, lure: Dictionary, timing_quality: float) -> Dictionary:
	var mouth: float = float(sp["mouth_gape_mm"])
	var gape_fit := band(float(lure["hook_gape_mm"]), float(k["GAPE_LO"]) * mouth, float(k["GAPE_HI"]) * mouth, float(k["GAPE_M"]) * mouth)
	# A squid wraps its arms round its prey and holds on; it is caught on a
	# squid jig's crown of pins, which a fish's mouth rarely meets, and slips
	# off an ordinary hook (2026-11-21, design fill).
	var squid_jig := String(lure.get("hook_pattern", "")) == "squid_jig"
	if sp.get("cephalopod", false):
		gape_fit = 1.0 if squid_jig else float(k["SQUID_ON_HOOK"])
	elif squid_jig:
		gape_fit *= float(k["FISH_ON_SQUID_JIG"])
	var penetration: float = float(k["PEN_BASE"]) + (1.0 - float(k["PEN_BASE"])) * (0.5 * n(float(rod["power"])) + 0.5 * (1.0 - n(float(line["stretch"]))))
	var timing: float = float(k["TIMING_BASE"]) + (1.0 - float(k["TIMING_BASE"])) * timing_quality
	return {
		"inputs": {"hook_gape_mm": float(lure["hook_gape_mm"]), "mouth_gape_mm": mouth, "rod_power": float(rod["power"]), "line_stretch": float(line["stretch"]), "timing_quality": timing_quality},
		"H1": gape_fit, "H2": penetration, "H3": timing,
		"hook": clampf(gape_fit * penetration * timing, 0.0, float(k["HOOK_MAX"])),
	}


# ------------------------------------------------------------------ stage 5

## Closed-form estimate at a constant drag. t_fight_capped applies the 90 s rule
## (PRD F8); cap_applied says whether the uncapped estimate would exceed it.
static func fight(k: Dictionary, sp: Dictionary, position: Dictionary, reel: Dictionary, line: Dictionary, leader: Dictionary, angler: Dictionary, play: Dictionary) -> Dictionary:
	var length_cm: float = float(play["fish_length_cm"])
	var weight_kg: float = float(sp["lw_a"]) * pow(length_cm, float(sp["lw_b"])) / 1000.0
	var f_max: float = weight_kg * (float(k["PULL_BASE"]) + float(k["PULL_STR"]) * n(float(sp["strength"])))
	var energy: float = f_max * (float(k["STA_BASE"]) + float(k["STA_RANGE"]) * n(float(sp["stamina"])))
	var weakest: float = minf(float(line["breaking_strain_kg"]), float(leader["breaking_strain_kg"]))
	var knot: float = float(k["KNOT_BASE"]) + float(k["KNOT_SKILL"]) * n(float(angler["knot_strength"]))
	var abrasion: float = 1.0 - float(k["ABRASION"]) * n(float(position["structure"])) * (1.0 - n(float(leader["abrasion_resistance"])))
	var b_eff: float = weakest * knot * abrasion
	var drag: float = float(play["drag_kg"])
	var spike: float = drag * (1.0 + float(k["SPIKE"]) * (1.0 - n(float(reel["smoothness"]))))
	var t_bar: float = minf(drag, f_max)
	var t_tire: float = (1.0 - float(k["LAND_ENERGY"])) * energy / (t_bar + float(k["REST_DRAIN"]) * f_max)
	var t_reel: float = float(play["hook_distance_m"]) / float(reel["retrieve_m_per_s"])
	# A fish that can slip the drag takes line while it tires, so the line is
	# recovered afterwards; a fish that cannot is reeled in while it tires.
	var t_fight: float = (t_tire + t_reel if f_max > drag else maxf(t_tire, t_reel)) + float(k["LAND_PHASE"])
	var cap: float = float(k["FIGHT_CAP_S"])
	var t_capped: float = minf(t_fight, cap)
	# Teeth cut the leader at a constant hazard over the (capped) fight; wire is immune.
	var cut_factor: float = float(k["WIRE_CUT_FACTOR"]) if leader["type"] == "wire" else 1.0
	var cut_rate: float = float(k["TEETH_RATE"]) * n(float(sp["teeth"])) * (1.0 - n(float(leader["abrasion_resistance"]))) * cut_factor
	var p_cut: float = 1.0 - exp(-cut_rate * t_capped)
	return {
		"inputs": {"fish_length_cm": length_cm, "drag_kg": drag, "line_breaking_kg": float(line["breaking_strain_kg"]), "leader_breaking_kg": float(leader["breaking_strain_kg"]), "knot_strength": float(angler["knot_strength"]), "structure": float(position["structure"]), "hook_distance_m": float(play["hook_distance_m"]), "teeth": float(sp["teeth"]), "leader_type": leader["type"], "leader_abrasion_resistance": float(leader["abrasion_resistance"])},
		"W_kg": weight_kg, "Fmax_kgf": f_max, "E0": energy, "Beff": b_eff, "spike": spike, "line_breaks": spike > b_eff,
		"Tbar": t_bar, "t_tire": t_tire, "t_reel": t_reel, "t_fight": t_fight,
		"t_fight_capped": t_capped, "cap_applied": t_fight > cap, "cut_rate_per_s": cut_rate, "p_cut": p_cut,
	}


# ------------------------------------------------------------------ stage 6

static func landing(k: Dictionary, position: Dictionary, env: Dictionary, weight_kg: float, b_eff: float) -> Dictionary:
	var difficulty: float = float(position["landing_difficulty"])
	var q: float = 1.0 - clampf(weight_kg / b_eff - float(k["LAND_FREE"]), 0.0, 1.0) * difficulty
	return {
		"inputs": {"weight_kg": weight_kg, "line_strength_kg": b_eff, "landing_difficulty": difficulty, "visibility": float(env["visibility"])},
		"landing_q": q,
		"visible_at_m": float(k["VIS_BASE"]) + float(k["VIS_RANGE"]) * float(env["visibility"]),
	}


static func _shares_tag(a: Array, b: Array) -> bool:
	for tag: Variant in a:
		if b.has(tag):
			return true
	return false
