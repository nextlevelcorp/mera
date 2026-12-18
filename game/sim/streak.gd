class_name Streak
extends RefCounted
## Days fished (2026-12-19, owner: a daily streak in the save). A day counts
## when a trip with at least one cast ends on it. The save keeps
## {last, streak, best, total} under "days" (version 4, data_model.md 12):
## the streak is the days in a row up to the last one, best the longest
## streak, total every day ever fished (it never goes down, and it is what
## the angler level counts). A missed day starts the streak again at 1 and
## costs nothing else. Reaching a day of STREAK_MILESTONES pays
## STREAK_MONEY_PER_DAY and STREAK_SHRIMP_PER_DAY times that day, each time
## the streak reaches it (design fills in constants.json).


static func of(save: Dictionary) -> Dictionary:
	var d: Variant = save.get("days")
	var out := {"last": "", "streak": 0, "best": 0, "total": 0}
	if typeof(d) == TYPE_DICTIONARY:
		for key: String in out:
			if (d as Dictionary).has(key):
				out[key] = d[key]
	return out


## Days between two "YYYY-MM-DD" dates (b - a).
static func days_between(a: String, b: String) -> int:
	return _day(b) - _day(a)


## A day fished: returns {new_day, streak, best, total, milestone}, where
## milestone is the STREAK_MILESTONES day just reached, else 0. A second
## trip on the same day changes nothing.
static func record(save: Dictionary, date: String, k: Dictionary) -> Dictionary:
	var d := of(save)
	if String(d["last"]) == date:
		return {"new_day": false, "streak": int(d["streak"]), "best": int(d["best"]), "total": int(d["total"]), "milestone": 0}
	var gap := days_between(String(d["last"]), date) if String(d["last"]) != "" else 0
	var streak := int(d["streak"]) + 1 if gap == 1 else 1
	var out := {"last": date, "streak": streak, "best": maxi(int(d["best"]), streak), "total": int(d["total"]) + 1}
	save["days"] = out
	var milestone := streak if is_milestone(streak, k) else 0
	return {"new_day": true, "streak": streak, "best": int(out["best"]), "total": int(out["total"]), "milestone": milestone}


## The streak as it stands on a date: the stored streak while its last day
## is that date or the day before, else 0 (it was broken). at_risk: the last
## day was yesterday, so fishing today carries it on.
static func current(save: Dictionary, date: String) -> Dictionary:
	var d := of(save)
	if String(d["last"]) == "":
		return {"streak": 0, "at_risk": false, "best": 0, "total": 0}
	var gap := days_between(String(d["last"]), date)
	var alive := gap == 0 or gap == 1
	return {"streak": int(d["streak"]) if alive else 0, "at_risk": gap == 1, "best": int(d["best"]), "total": int(d["total"])}


## Whether a streak of n days is one of STREAK_MILESTONES (JSON numbers
## arrive as floats, so they are compared as whole days).
static func is_milestone(n: int, k: Dictionary) -> bool:
	for m: Variant in k["STREAK_MILESTONES"]:
		if int(m) == n:
			return true
	return false


## The reward of a milestone day: {money, items}.
static func reward(milestone: int, k: Dictionary) -> Dictionary:
	if milestone <= 0:
		return {"money": 0, "items": {}}
	return {"money": milestone * int(k["STREAK_MONEY_PER_DAY"]), "items": {"shrimp": milestone * int(k["STREAK_SHRIMP_PER_DAY"])}}


static func _day(date: String) -> int:
	var p := date.split("-")
	return Weekly._days(int(p[0]), int(p[1]), int(p[2]))
