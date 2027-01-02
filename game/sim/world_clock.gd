class_name WorldClock
extends RefCounted
## The time of day at a real place (architecture.md 4, data_model.md 3.5).
## The game's clock is the real time (the caller passes it as UTC seconds,
## with whatever the player chose to wait) read at the place: its legal time
## from its jurisdiction (the standard offset and the EU summer-time rule, both
## from the IANA time zone database), the sun's rise and set there that day,
## and from them the slot: dawn round sunrise, evening round sunset, day
## between, night after. How long dawn and evening last are design fills
## (DAWN_* and DUSK_* in constants.json). Pure: no nodes, no randomness.

const SLOTS: Array[String] = ["dawn", "day", "evening", "night"]
const DAY_S := 86400.0
const TIDE := "tide"   ## what can be waited for besides a slot, where the sea has a tide


## The place's offset from UTC in hours at that moment: the standard offset,
## plus one in EU summer time (from 01:00 UTC on the last Sunday of March to
## 01:00 UTC on the last Sunday of October).
static func offset_h(jur: Dictionary, utc_s: float) -> float:
	var h := float(jur.get("utc_offset_h", 0.0))
	if String(jur.get("summer_time", "none")) == "eu":
		var year := int(Time.get_datetime_dict_from_unix_time(int(floor(utc_s)))["year"])
		if utc_s >= _last_sunday_1h_utc(year, 3) and utc_s < _last_sunday_1h_utc(year, 10):
			h += 1.0
	return h


## 01:00 UTC on the last Sunday of March or October (both have 31 days).
static func _last_sunday_1h_utc(year: int, month: int) -> float:
	var last := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 31, "hour": 1, "minute": 0, "second": 0})
	var weekday := int(Time.get_datetime_dict_from_unix_time(last)["weekday"])   # 0 is Sunday
	return float(last - weekday * 86400)


## The sun's rise and set on a date at a place, in minutes after the place's
## midnight: Spencer's (1971) series for the equation of time and the
## declination (the constant term as Spencer corrected it) over the year's own
## length, and the hour angle at a zenith of 90.833 degrees (refraction and the
## sun's half disc). {rise_min, set_min}, both NAN where the sun does not rise
## or does not set that day.
static func sun(lat_deg: float, lon_deg: float, year: int, month: int, day: int, offset_hours: float) -> Dictionary:
	var jan1 := Time.get_unix_time_from_datetime_dict({"year": year, "month": 1, "day": 1})
	var date := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day})
	var leap := (year % 4 == 0 and year % 100 != 0) or year % 400 == 0
	var g := TAU / (366.0 if leap else 365.0) * float(date - jan1) / DAY_S
	var eqtime := 229.18 * (0.0000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2.0 * g) - 0.040849 * sin(2.0 * g))
	var decl := 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2.0 * g) + 0.000907 * sin(2.0 * g) - 0.002697 * cos(3.0 * g) + 0.00148 * sin(3.0 * g)
	var lat := deg_to_rad(lat_deg)
	var c := cos(deg_to_rad(90.833)) / (cos(lat) * cos(decl)) - tan(lat) * tan(decl)
	if absf(c) > 1.0:
		return {"rise_min": NAN, "set_min": NAN}
	var half_day := 4.0 * rad_to_deg(acos(c))   # minutes from solar noon
	var noon := 720.0 - 4.0 * lon_deg - eqtime + offset_hours * 60.0
	return {"rise_min": noon - half_day, "set_min": noon + half_day}


## Where each slot begins, in minutes after the place's midnight: dawn
## DAWN_BEFORE_MIN before sunrise, day DAWN_AFTER_MIN after it, evening
## DUSK_BEFORE_MIN before sunset, night DUSK_AFTER_MIN after it.
static func slot_starts(k: Dictionary, sun_times: Dictionary) -> Dictionary:
	var rise := float(sun_times["rise_min"])
	var sunset := float(sun_times["set_min"])
	return {
		"dawn": rise - float(k["DAWN_BEFORE_MIN"]), "day": rise + float(k["DAWN_AFTER_MIN"]),
		"evening": sunset - float(k["DUSK_BEFORE_MIN"]), "night": sunset + float(k["DUSK_AFTER_MIN"]),
	}


## The slot at a minute of the place's day (no rise or set: day).
static func slot_at(k: Dictionary, sun_times: Dictionary, minute: float) -> String:
	var s := slot_starts(k, sun_times)
	if is_nan(float(s["dawn"])):
		return "day"
	if minute >= float(s["dawn"]) and minute < float(s["day"]):
		return "dawn"
	if minute >= float(s["day"]) and minute < float(s["evening"]):
		return "day"
	if minute >= float(s["evening"]) and minute < float(s["night"]):
		return "evening"
	return "night"


## The conditions at a place at a moment: the slot from the sun, the month and
## the wind and the weather of that local date and hour (SessionConditions), with the local
## day, hour and minute and the sun's times for the clock and the almanac.
## fair: clear weather whatever the day brings, the hour and the month the real ones.
static func at(db: Dictionary, k: Dictionary, spot: Dictionary, utc_s: float, fair: bool = false) -> Dictionary:
	var t := _local(db, spot, utc_s)
	var s := sun(float(spot["lat"]), float(spot["lon"]), int(t["year"]), int(t["month"]), int(t["day"]), float(t["offset_h"]))
	var minute := fposmod(utc_s + float(t["offset_h"]) * 3600.0, DAY_S) / 60.0
	var c := SessionConditions.from_clock(t, slot_at(k, s, minute), {} if fair else Weather.climate(db, spot), k)
	if fair:
		c["weather"] = "clear"
	c["day"] = int(t["day"])
	c["hour"] = int(t["hour"])
	c["minute"] = int(t["minute"])
	c["rise_min"] = float(s["rise_min"])
	c["set_min"] = float(s["set_min"])
	if spot.has("tide"):
		c["tide"] = Tide.at(spot["tide"], utc_s)
	return c


## Whether two moments fall on the same date at the place.
static func same_day(db: Dictionary, spot: Dictionary, a_s: float, b_s: float) -> bool:
	var a := _local(db, spot, a_s)
	var b := _local(db, spot, b_s)
	return a["year"] == b["year"] and a["month"] == b["month"] and a["day"] == b["day"]


## Seconds from utc_s until it is that slot at the place: none when it already
## is (a wait panel opened a moment before, or conditions set by hand), else
## until it next begins, later today or else tomorrow (a second into it, so it
## has begun). What the player waits when they pick a time of day. TIDE: until
## the tide runs hard, where there is one.
static func until(db: Dictionary, k: Dictionary, spot: Dictionary, utc_s: float, slot: String) -> float:
	if slot == TIDE:
		return Tide.until_runs(k, spot["tide"], utc_s)
	if String(at(db, k, spot, utc_s)["slot"]) == slot:
		return 0.0
	var jur := Regulations.jurisdiction(db, String(spot.get("jurisdiction", "")))
	for days in 3:
		var t := _local(db, spot, utc_s + float(days) * DAY_S)
		var start := float(slot_starts(k, sun(float(spot["lat"]), float(spot["lon"]), int(t["year"]), int(t["month"]), int(t["day"]), float(t["offset_h"])))[slot])
		if is_nan(start):
			continue
		var midnight := float(Time.get_unix_time_from_datetime_dict({"year": t["year"], "month": t["month"], "day": t["day"]}))
		var begins := midnight + start * 60.0 - float(t["offset_h"]) * 3600.0
		# On the night the clocks change, the offset at the start itself counts.
		begins = midnight + start * 60.0 - offset_h(jur, begins) * 3600.0
		if begins > utc_s:
			return begins - utc_s + 1.0
	return DAY_S


## The times of day to wait for at a place, all but now_slot, in the order
## they come: [{slot, at: "HH:MM" there, in_s: the seconds to wait, weather:
## the weather then}]; with TIDE where there is a tide and it does not run hard now.
static func choices(db: Dictionary, k: Dictionary, spot: Dictionary, utc_s: float, now_slot: String) -> Array:
	var out: Array = []
	var all: Array[String] = SLOTS.duplicate()
	if spot.has("tide") and not Tide.runs(k, spot["tide"], utc_s):
		all.append(TIDE)
	for slot: String in all:
		if slot != now_slot:
			var wait_s := until(db, k, spot, utc_s, slot)
			var t := _local(db, spot, utc_s + wait_s)
			out.append({"slot": slot, "at": "%02d:%02d" % [int(t["hour"]), int(t["minute"])], "in_s": wait_s,
				"weather": Weather.kind_at(k, Weather.climate(db, spot), t)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["in_s"]) < float(b["in_s"]))
	return out


## "HH:MM" for a minute of the day.
static func hhmm(minute: float) -> String:
	var m := posmod(int(round(minute)), 1440)
	return "%02d:%02d" % [int(m / 60.0), m % 60]


## The place's local date and time at a moment, with its offset.
static func _local(db: Dictionary, spot: Dictionary, utc_s: float) -> Dictionary:
	var off := offset_h(Regulations.jurisdiction(db, String(spot.get("jurisdiction", ""))), utc_s)
	var t := Time.get_datetime_dict_from_unix_time(int(floor(utc_s + off * 3600.0)))
	t["offset_h"] = off
	return t
