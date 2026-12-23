class_name Weather
extends RefCounted
## The weather of a place at a local date and hour (owner, 2026-12-23): clear,
## cloud, rain, fog or a gale of the wind the place has a name for (lodos,
## bora, nortada). Pure and seeded by the place's climate and the date, so
## everyone has the same weather there and a forecast is never wrong. How
## often it rains is the real climate's (data/climates.json, sourced); fog,
## cloud, the number of gale days and what each kind does to the fish are
## design fills (constants WEATHER*, docs/data_model.md 5.1).
##
## A day has four parts of six hours. A rainy day rains in one to three of
## them, one after the other, under cloud for the rest; a foggy day is foggy
## until noon; a gale blows for two parts or more.

const KINDS: Array[String] = ["clear", "cloud", "rain", "fog", "gale"]
const PART_H := 6
const DAYS: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]


## The climate record of a spot, {} if it names none.
static func climate(db: Dictionary, spot: Dictionary) -> Dictionary:
	for c: Dictionary in db.get("climate", []):
		if String(c["id"]) == String(spot.get("climate", "")):
			return c
	return {}


## The weather at a local date and hour (year, month, day, hour): one of KINDS.
static func kind_at(k: Dictionary, clim: Dictionary, datetime: Dictionary) -> String:
	if clim.is_empty():
		return "clear"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d-%d-%d" % [clim["id"], int(datetime["year"]), int(datetime["month"]), int(datetime["day"])])
	var m := int(datetime["month"]) - 1
	var part := int(datetime["hour"]) / PART_H
	var days := float(DAYS[m])
	# Always the same draws in the same order, whatever comes of them.
	var u := rng.randf()
	var from := rng.randi_range(0, 3)
	var length := rng.randi_range(1, 3)
	var cloud := rng.randf() < float(k["WEATHER_CLOUD_P"])
	var rain_p := float(clim["rain_days_by_month"][m]) / days
	var gale_p := float(clim["gale_days_by_month"][m]) / days
	var fog_p := float(k["WEATHER_FOG_DAYS"][m]) / days
	if u < rain_p:
		return "rain" if part >= from and part < from + length else "cloud"
	if u < rain_p + gale_p:
		return "gale" if part >= mini(from, 2) else "cloud"
	if u < rain_p + gale_p + fog_p:
		return "fog" if part < 2 else "clear"
	return "cloud" if cloud else "clear"


## What a kind of weather does (constants WEATHER); clear for conditions that
## name none, as in older challenge links and in tests.
static func effect(k: Dictionary, cond: Dictionary) -> Dictionary:
	return k["WEATHER"][String(cond.get("weather", "clear"))]


## Puts the weather into conditions that already hold the hour's own wind:
## fog comes with next to none, a gale from its own quarter.
static func blow(k: Dictionary, clim: Dictionary, cond: Dictionary, kind: String, u: float) -> void:
	cond["weather"] = kind
	if kind == "fog":
		cond["wind_ms"] = minf(float(cond["wind_ms"]), float(k["WEATHER_FOG_WIND_MS"]))
	elif kind == "gale":
		var span: Array = k["WEATHER_GALE_MS"]
		cond["wind_dir"] = String(clim["gale_dir"])
		cond["wind_ms"] = snappedf(lerpf(float(span[0]), float(span[1]), u), 0.5)


## A fish's appetite now, from its appetite by slot: under a dull sky the
## dawn's and dusk's feeding goes on into the day.
static func activity(sp: Dictionary, cond: Dictionary, dull: float) -> float:
	var by_slot: Dictionary = sp["activity_by_slot"]
	var here := float(by_slot[cond["slot"]])
	if String(cond["slot"]) != "day":
		return here
	return here + dull * maxf(maxf(float(by_slot["dawn"]), float(by_slot["evening"])) - here, 0.0)


## How many of a species come close in rough water: hunters more, timid
## grazers fewer; aggression is 0..1.
static func rough_factor(aggression: float, rough: float) -> float:
	return 1.0 + rough * (2.0 * aggression - 1.0)


## The translation key of the weather's name; a gale is called by the name
## its wind has at the place.
static func name_key(kind: String, clim: Dictionary = {}) -> String:
	if kind == "gale" and clim.has("gale_name_key"):
		return String(clim["gale_name_key"])
	return "WEATHER_%s" % kind.to_upper()
