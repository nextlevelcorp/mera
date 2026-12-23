class_name SessionConditions
extends RefCounted
## The conditions of a play session at a place's local date and hour (pillar
## 1: real places at real times; docs/data_model.md section 7: wind comes from
## a date seed and a design-fill distribution per spot). Pure and
## deterministic: the same date and hour give the same wind for everyone. The
## time of day comes from the sun at the place (WorldClock); the wind
## distribution is a design fill (Istanbul: NE "poyraz" and SW "lodos" prevail).

const WIND_WEIGHTS := {"N": 0.12, "NE": 0.26, "E": 0.05, "SE": 0.06, "S": 0.12, "SW": 0.25, "W": 0.06, "NW": 0.08}


## datetime: a local date and hour (year, month, day, hour); slot: the time
## of day then (WorldClock.slot_at).
## With a climate (Weather.climate) and the constants the weather comes too.
static func from_clock(datetime: Dictionary, slot: String, clim: Dictionary = {}, k: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(datetime["year"]) * 1000000 + int(datetime["month"]) * 10000 + int(datetime["day"]) * 100 + int(datetime["hour"])
	var dir := _pick_direction(rng.randf())
	var speed := clampf(rng.randfn(3.5, 2.2), 0.5, 12.0)
	var out := {"slot": slot, "month": int(datetime["month"]), "wind_dir": dir, "wind_ms": snappedf(speed, 0.5)}
	if not clim.is_empty():
		Weather.blow(k, clim, out, Weather.kind_at(k, clim, datetime), rng.randf())
	return out


static func _pick_direction(u: float) -> String:
	var acc := 0.0
	for d: String in CatchModel.WIND_DIRECTIONS:
		acc += float(WIND_WEIGHTS[d])
		if u <= acc:
			return d
	return "NE"
