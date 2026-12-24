class_name LimitWords
extends RefCounted
## The day's limits (DayLimits) and closed seasons in words.


## A place's limits, a line each; one line when none could be read.
static func of_place(db: Dictionary, jur_id: String) -> Array[String]:
	var out: Array[String] = []
	for l: Dictionary in DayLimits.all_of(db, jur_id):
		out.append(line(l))
	if out.is_empty():
		out.append(_t("LIMIT_NOT_READ"))
	return out


static func line(l: Dictionary) -> String:
	if l.has("count"):
		var of: Array = l["species"]
		return _t("LIMIT_COUNT" if of.size() == 1 else "LIMIT_COUNT_TOGETHER") % [names(of), int(l["count"])]
	var kg := float(l["kg"])
	if l["status"] != "read":
		return _t("LIMIT_GUIDES") % kg
	if not l.has("beside_largest_kg"):
		return _t("LIMIT_KG_HEAVIER") % kg
	var beside := float(l["beside_largest_kg"])
	return _t("LIMIT_KG_LARGEST") % kg if beside == kg else _t("LIMIT_KG_OR") % [kg, beside]


## What is kept today against the limit (DayLimits.tally).
static func today(t: Dictionary) -> String:
	if t["kind"] == "count":
		return _t("LIMIT_TODAY_COUNT") % [names(t["species"]), int(t["have"]), int(t["max"])]
	return _t("LIMIT_TODAY_REST" if t["rest"] else "LIMIT_TODAY_KG") % [float(t["have"]), float(t["max"])]


## A closed season ("1 April - 14 August") with the months in the player's language.
static func span(closed_season: String) -> String:
	var dates := Almanac.closed_dates(closed_season)
	if dates.size() != 4:
		return closed_season
	return "%d %s – %d %s" % [dates[0], _t("MONTH_%d" % dates[1]), dates[2], _t("MONTH_%d" % dates[3])]


static func names(ids: Array) -> String:
	return " + ".join(ids.map(func(id: String) -> String: return _t(Db.record("species", id)["name_key"])))


static func _t(key: String) -> String:
	return TranslationServer.translate(key)
