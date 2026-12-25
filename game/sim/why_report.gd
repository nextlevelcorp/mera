class_name WhyReport
extends RefCounted
## The player's "why" view (PRD F10, pillar 2: realism you can read). Turns
## the model's stage numbers for one catch attempt into a few lines the
## player can reason about: the reason for the outcome first, then depth, food,
## feeding time, tackle match and line tension. Pure and deterministic. Returns
## translation keys with their arguments; the screen translates them, so no
## user-facing text lives here.

const GOOD := 0.75
const FAIR := 0.4
const GLARE := 0.85     ## bright metal that costs more than this is worth a line
const SEEN := 0.15      ## a steel leader that makes the fish this suspicious (0..1) is worth a line
const BRIGHT_M := 0.5   ## daylight that moves the feeding depth by this much is worth a line


## Words for how well a 0..1 fit worked: good, fair or poor (not colour alone).
static func grade_key(fit: float) -> String:
	if fit >= GOOD:
		return "WHY_GOOD"
	if fit >= FAIR:
		return "WHY_FAIR"
	return "WHY_POOR"


## resolved: CatchModel.resolve for the fight's context. species_name and
## slot_name are already translated. stats: max_tension_kg, drag_kg,
## line_strength_kg, distance_m, cap_applied. clim: the place's climate, for
## the name of its wind. Returns [{key, args}].
static func lines(resolved: Dictionary, ctx: Dictionary, species_name: String, slot_name: String, outcome: String, stats: Dictionary, clim: Dictionary = {}) -> Array[Dictionary]:
	var sp: Dictionary = ctx["species"]
	var lure: Dictionary = ctx["lure"]
	var pres: Dictionary = resolved["presence"]
	var attr: Dictionary = resolved["attraction"]
	var hk: Dictionary = resolved["hook"]
	var out: Array[Dictionary] = [_outcome_line(resolved, outcome, stats)]
	var from_m := float(attr["inputs"]["feeding_from_m"])
	var depth_fit := minf(float(pres["D"]), float(attr["G"]))
	out.append({"key": "WHY_DEPTH", "args": [
		float(pres["inputs"]["water_depth_m"]), species_name,
		from_m, float(sp["feeding_depth_max_m"]),
		float(ctx["play"]["lure_depth_m"]), grade_key(depth_fit)]})
	if from_m - float(sp["feeding_depth_min_m"]) >= BRIGHT_M:
		out.append({"key": "WHY_BRIGHT", "args": [species_name]})
	# What it eats first against what was offered (CatchModel.diet_fit).
	out.append({"key": "WHY_FOOD", "args": [species_name, food_key(sp["diet_tags"][0]), food_key(_offered(sp["diet_tags"], lure["imitates"])), grade_key(float(attr["M"]))]})
	if float(attr["B"]) < GLARE:
		out.append({"key": "WHY_GLARE", "args": [species_name]})
	if (ctx["leader"] as Dictionary)["type"] == "wire" and float(resolved["commit"]["suspicion"]) > SEEN:
		out.append({"key": "WHY_WIRE", "args": [species_name]})
	out.append({"key": "WHY_TIME", "args": [
		species_name, 100.0 * float(pres["inputs"]["activity"]), slot_name, grade_key(float(pres["inputs"]["activity"]))]})
	var weather := String(pres["inputs"]["weather"])
	var weather_pct := 100.0 * (float(pres["inputs"]["weather_k"]) - 1.0)
	if absf(weather_pct) >= 1.0:
		out.append({"key": "WHY_WEATHER", "args": [Weather.name_key(weather, clim), species_name, weather_pct]})
	var tide_pct := 100.0 * (float(pres["inputs"]["tide_k"]) - 1.0)
	if absf(tide_pct) >= 1.0:
		out.append({"key": "WHY_TIDE_RUNS" if tide_pct > 0.0 else "WHY_TIDE_SLACK", "args": [species_name, tide_pct]})
	out.append({"key": "WHY_TACKLE", "args": [
		float(lure["length_cm"]), float(sp["mouth_gape_mm"]), grade_key(float(attr["Z"])),
		float(lure["hook_gape_mm"]), grade_key(float(hk["H1"]))]})
	var strength := float(stats["line_strength_kg"])
	out.append({"key": "WHY_TENSION", "args": [
		float(stats["max_tension_kg"]), strength, 100.0 * float(stats["max_tension_kg"]) / maxf(strength, 0.001), float(stats["drag_kg"])]})
	return out


## The word for a food tag (diet_tags, imitates).
static func food_key(tag: String) -> String:
	return "FOOD_%s" % tag.to_upper()


## What the bait is to this fish: the food of its list the bait stands for,
## the most eaten first, else what the bait stands for at all.
static func _offered(eats: Array, imitates: Array) -> String:
	for tag: String in eats:
		if tag in imitates:
			return tag
	return imitates[0]


static func _outcome_line(resolved: Dictionary, outcome: String, stats: Dictionary) -> Dictionary:
	match outcome:
		FightSim.OUTCOME_LANDED:
			return {"key": "WHY_OUT_LANDED", "args": []}
		FightSim.OUTCOME_LINE_BREAK:
			if bool(stats.get("cut_on_dive", false)):
				return {"key": "WHY_OUT_DIVE", "args": [float(resolved["fight"]["inputs"]["structure"]), float(resolved["fight"]["inputs"]["leader_abrasion_resistance"])]}
			return {"key": "WHY_OUT_LINE_BREAK", "args": [float(stats["max_tension_kg"]), float(stats["line_strength_kg"]), float(stats["drag_kg"])]}
		FightSim.OUTCOME_LEADER_CUT:
			return {"key": "WHY_OUT_LEADER_CUT", "args": [float(resolved["fight"]["inputs"]["teeth"])]}
		FightSim.OUTCOME_HOOK_PULLED:
			if bool(stats.get("cap_applied", false)):
				return {"key": "WHY_OUT_HOOK_CAP", "args": [float(stats.get("distance_m", 0.0))]}
			if bool(stats.get("thrown_on_jump", false)):
				return {"key": "WHY_OUT_JUMP", "args": [100.0 * float(resolved["hook"]["hook"])]}
			if bool(stats.get("thrown_on_shake", false)):
				return {"key": "WHY_OUT_SHAKE", "args": [100.0 * float(resolved["hook"]["hook"])]}
			return {"key": "WHY_OUT_HOOK_SLACK", "args": [100.0 * float(resolved["hook"]["hook"])]}
		FightSim.OUTCOME_LOST_AT_EDGE:
			return {"key": "WHY_OUT_LOST_AT_EDGE", "args": [100.0 * float(resolved["landing"]["landing_q"])]}
	return {"key": "WHY_OUT_LANDED", "args": []}
