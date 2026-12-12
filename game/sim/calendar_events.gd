class_name CalendarEvents
extends RefCounted
## What is happening on the water this week (2026-12-12, step 5 of six): a
## reason to open the game today. From data the game already holds:
## - "open": a closed season ended in the last EVENT_OPEN_DAYS days (the
##   closed season is sourced: Tebliğ 6/2, Çizelge 7);
## - "closed": a fish of the place is in its closed season now;
## - "run": a fish is at its yearly high at a place this month (the monthly
##   abundances are design fills, shaped by the sources; see data_model).
## Pure: no nodes, no randomness; the date is the phone's.


## Events for a date ({year, month, day}) over the given spots, the most
## notable first: [{kind, species_id, name_key, spot_id, best_slot, score}].
static func current(db: Dictionary, k: Dictionary, spot_ids: Array, date: Dictionary) -> Array[Dictionary]:
	var month := int(date["month"])
	var day := int(date["day"])
	var out: Array[Dictionary] = []
	var seen_rule := {}
	for spot_id: String in spot_ids:
		var spot := MapModel.spot(db, spot_id)
		if spot.is_empty():
			continue
		var jur := String(spot.get("jurisdiction", ""))
		for entry: Dictionary in spot.get("species", []):
			var id := String(entry["species_id"])
			var sp := Almanac._species(db, id)
			if sp.is_empty():
				continue
			var best := _best_slot(sp)
			var rule := Regulations.rule(db, jur, id)
			var dates := Almanac.closed_dates(String(rule.get("closed_season", "")))
			if dates.size() == 4 and not seen_rule.has(jur + id):
				seen_rule[jur + id] = true
				var since := _days_after(dates[2], dates[3], day, month)
				if since >= 1 and since <= int(k["EVENT_OPEN_DAYS"]):
					out.append(_event("open", sp, spot_id, best, 3.0))
				elif Almanac.is_closed(dates, day, month):
					out.append(_event("closed", sp, spot_id, best, 0.5))
			var months: Array = entry["abundance_by_month"]
			var mean := 0.0
			for v: Variant in months:
				mean += float(v) / 12.0
			var now := float(months[month - 1])
			if mean > 0.0 and now >= float(k["EVENT_RUN_MIN"]) and now >= float(k["EVENT_RUN_RATIO"]) * mean and not Almanac.is_closed(dates, day, month):
				out.append(_event("run", sp, spot_id, best, 1.0 + now / mean + now))   # the fuller place wins a tie
	# One event per fish: the highest-scoring place for a run.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var kept: Array[Dictionary] = []
	var fish := {}
	for e: Dictionary in out:
		var key := String(e["kind"]) + String(e["species_id"])
		if not fish.has(key):
			fish[key] = true
			kept.append(e)
	return kept


## Days from the end of a closed season (to_day, to_month) to (day, month),
## within the same year's run; 0 on the last closed day, negative before.
static func _days_after(to_day: int, to_month: int, day: int, month: int) -> int:
	var end := Time.get_unix_time_from_datetime_dict({"year": 2001, "month": to_month, "day": to_day})
	var at := Time.get_unix_time_from_datetime_dict({"year": 2001, "month": month, "day": day})
	return int((at - end) / 86400)


static func _best_slot(sp: Dictionary) -> String:
	var activity: Dictionary = sp["activity_by_slot"]
	var best := "day"
	for s: String in Almanac.SLOTS:
		if float(activity.get(s, 0.0)) > float(activity.get(best, 0.0)):
			best = s
	return best


static func _event(kind: String, sp: Dictionary, spot_id: String, best: String, score: float) -> Dictionary:
	return {"kind": kind, "species_id": String(sp["id"]), "name_key": String(sp["name_key"]), "spot_id": spot_id, "best_slot": best, "score": score}
