class_name MapModel
extends RefCounted
## The map (roadmap R17, owner decision D6: pick a country, then a spot).
## Countries come from the jurisdictions' records, spots from spots.json
## through their `jurisdiction`; a country with rules but no spot yet is
## listed after them. The chart is a Mercator one. Pure.


## The chart's box: min lon, min lat, max lon, max lat (tools/map/build_land.py).
const BOX: Array[float] = [-30.0, 21.0, 45.0, 53.5]
## The Lesser Antilles, far past the box's western edge: they are shown in a
## frame on the empty Atlantic, moved but at the same scale (build_land.py).
const INSET: Array[float] = [-64.5, 11.4, -57.5, 18.14]
const INSET_AT: Array[float] = [-27.0, 35.85]   ## where its top left corner goes: lon, lat


## Where (lat, lon) lies on the chart, in degrees of longitude from its top
## left corner. Mercator, so shapes keep their proportions at every zoom.
static func chart_xy(lat: float, lon: float) -> Vector2:
	if lon < BOX[0]:
		return inset_rect().position + Vector2(lon - INSET[0], _mercator(INSET[3]) - _mercator(lat))
	return Vector2(lon - BOX[0], _mercator(BOX[3]) - _mercator(lat))


## The frame of the INSET on the chart.
static func inset_rect() -> Rect2:
	return Rect2(INSET_AT[0] - BOX[0], _mercator(BOX[3]) - _mercator(INSET_AT[1]), INSET[2] - INSET[0], _mercator(INSET[3]) - _mercator(INSET[1]))


static func chart_size() -> Vector2:
	return chart_xy(BOX[1], BOX[2])


static func _mercator(lat: float) -> float:
	return rad_to_deg(log(tan(PI * 0.25 + deg_to_rad(lat) * 0.5)))


## One entry per country: {country, part_of, name_key, jurisdictions, spots,
## official}; islands far from their country have an entry of their own, and
## part_of names the country (else it is the country itself).
## Countries with spots come first, then in the jurisdictions' order.
static func countries(database: Dictionary) -> Array[Dictionary]:
	var by_country := {}
	var order: Array[String] = []
	for j: Dictionary in database.get("jurisdiction", []):
		var c := String(j["country"])
		if not by_country.has(c):
			by_country[c] = {"country": c, "part_of": String(j.get("part_of", c)), "name_key": String(j["name_key"]), "jurisdictions": [], "spots": [], "official": true}
			order.append(c)
		(by_country[c]["jurisdictions"] as Array).append(String(j["id"]))
		by_country[c]["official"] = bool(by_country[c]["official"]) and bool(j.get("official", true))
	for s: Dictionary in database.get("spot", []):
		var j := Regulations.jurisdiction(database, String(s.get("jurisdiction", "")))
		if not j.is_empty():
			(by_country[String(j["country"])]["spots"] as Array).append(s)
	var out: Array[Dictionary] = []
	for c: String in order:
		if not (by_country[c]["spots"] as Array).is_empty():
			out.append(by_country[c])
	for c: String in order:
		if (by_country[c]["spots"] as Array).is_empty():
			out.append(by_country[c])
	return out


## A spot by its id, or an empty dictionary.
static func spot(database: Dictionary, spot_id: String) -> Dictionary:
	for s: Dictionary in database.get("spot", []):
		if s["id"] == spot_id:
			return s
	return {}


## What the map tells about a place, from the save and the date ({year,
## month, day}): {found, total: its species in the log and in all; quests: the
## ids its people have open for the player; event: this week's run or season
## that opened there (CalendarEvents), or {}}.
static func place_state(database: Dictionary, k: Dictionary, save: Dictionary, npcs: Array, quests: Array, spot_id: String, date: Dictionary) -> Dictionary:
	var out := {"found": 0, "total": 0, "quests": [] as Array[String], "event": {}}
	for e: Dictionary in spot(database, spot_id).get("species", []):
		out["total"] += 1
		if (save.get("log", {}) as Dictionary).has(e["species_id"]):
			out["found"] += 1
	var away := Almanac.not_to_bring(database, k, spot(database, spot_id), int(date["month"]), int(date["day"]))
	for n: Dictionary in npcs:
		if String(n.get("area", NpcRoster.DEFAULT_AREA)) == spot_id:
			var q := Quests.current(quests, String(n["id"]), save, away)
			if not q.is_empty():
				(out["quests"] as Array[String]).append(String(q["id"]))
	for e: Dictionary in CalendarEvents.current(database, k, [spot_id], date):
		if e["kind"] != "closed":
			out["event"] = e
			break
	return out


## The spots of one country.
static func spots_in(database: Dictionary, country: String) -> Array:
	for c: Dictionary in countries(database):
		if c["country"] == country:
			return c["spots"]
	return []


## Pins closer than min_px are spread on a small ring round their middle so
## each can be tapped and read; a lone pin stays where it is. Returns the
## shown positions in the same order.
static func spread(points: Array[Vector2], min_px: float) -> Array[Vector2]:
	var group: Array[int] = []
	for i in points.size():
		group.append(i)
	for i in points.size():
		for j in range(i + 1, points.size()):
			if points[i].distance_to(points[j]) < min_px:
				var from := group[j]
				for k in points.size():
					if group[k] == from:
						group[k] = group[i]
	var out: Array[Vector2] = points.duplicate()
	for g in points.size():
		var members: Array[int] = []
		for k in points.size():
			if group[k] == g:
				members.append(k)
		if members.size() < 2:
			continue
		var mid := Vector2.ZERO
		for k: int in members:
			mid += points[k]
		mid /= members.size()
		# Each pin keeps its own direction from the group's middle, so east
		# stays east (a pin at the very middle takes an even slot); pins whose
		# directions are close are then pushed apart round the ring.
		var angles: Array[float] = []
		for n in members.size():
			var away := points[members[n]] - mid
			angles.append(away.angle() if away.length() > 0.5 else -PI * 0.5 + TAU * float(n) / members.size())
		var gap := TAU / members.size() * 0.75
		for _pass in 40:
			for a in members.size():
				for b in members.size():
					if a == b:
						continue
					var d := angle_difference(angles[a], angles[b])   # from a to b
					if absf(d) < gap:
						var push := (gap - absf(d)) * 0.5 * (1.0 if d > 0.0 else -1.0)
						angles[a] -= push * 0.5
						angles[b] += push * 0.5
		for n in members.size():
			out[members[n]] = mid + Vector2.from_angle(angles[n]) * min_px * 0.9
	return out
