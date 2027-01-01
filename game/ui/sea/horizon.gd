class_name Horizon
extends RefCounted
## The skyline each place sees (owner, 2026-11-24: "start with the skylines,
## at sea and at the new places"). game/data/map/horizons.json holds, per
## position, the land's top by compass bearing (1 degree steps), whether it is
## town and how far it is, built by tools/map/build_horizons.py from Natural
## Earth's coast and NASA's SRTM heights. The sky and sea shaders read it as a
## 360 x 1 texture (sea_sky.gdshaderinc, horizon_tex).

const FILE := "res://data/map/horizons.json"
const MAX_RAD := 0.2       ## the texture's red channel at 1 (HORIZON_MAX in the shader)
const FAR_KM := 60.0       ## the texture's blue channel at 1
const SOFT_DEG := 9        ## degrees each side the distance is evened out over
const SLOPE := 0.012        ## the steepest the drawn land falls, in radians per degree of bearing
const TOWN_SOFT_DEG := 2
const AHEAD_DEG := 30       ## in front: so far to each side of the facing
const DIRS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

static var _profiles := {}


## The profile of a position: {elev_mrad, dist_km, urban}, 360 entries each by
## bearing; empty when the position has none.
static func profile(position_id: String) -> Dictionary:
	if _profiles.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if raw is Dictionary:
			_profiles = (raw as Dictionary).get("profiles", {})
	return _profiles.get(position_id, {})


## The land's top in radians at a compass bearing in degrees.
static func elevation(prof: Dictionary, bearing_deg: float) -> float:
	var e: Array = prof["elev_mrad"]
	return float(e[posmod(roundi(bearing_deg), 360)]) / 1000.0


## The compass bearing of a facing ("N" .. "NW"), in radians.
static func bearing(facing: String) -> float:
	return deg_to_rad(DIRS.find(facing) * 45.0)


## What lies across the water in front: x how far the nearest town is, y the
## nearest land, in km; 0 where there is none.
static func ahead(prof: Dictionary, facing: String) -> Vector2:
	var out := Vector2.ZERO
	if prof.is_empty():
		return out
	for k in range(-AHEAD_DEG, AHEAD_DEG + 1):
		var b := posmod(roundi(rad_to_deg(bearing(facing))) + k, 360)
		var km := float((prof["dist_km"] as Array)[b])
		if float((prof["elev_mrad"] as Array)[b]) <= 0.0:
			continue
		if out.y <= 0.0 or km < out.y:
			out.y = km
		if float((prof["urban"] as Array)[b]) > 0.5 and (out.x <= 0.0 or km < out.x):
			out.x = km
	return out


## The land's distance at a bearing, evened out over SOFT_DEG each side: the
## profile jumps where a near hill ends in front of a far range, and drawn as
## it is that jump showed as an upright edge through the land (2026-12-22).
static func soft_dist(prof: Dictionary, bearing_deg: int) -> float:
	var e: Array = prof["elev_mrad"]
	var d: Array = prof["dist_km"]
	var sum := 0.0
	var weights := 0.0
	for k in range(-SOFT_DEG, SOFT_DEG + 1):
		var b := posmod(bearing_deg + k, 360)
		if float(e[b]) > 0.0:
			var w := 1.0 - absf(k) / (SOFT_DEG + 1.0)
			sum += w * float(d[b])
			weights += w
	return sum / weights if weights > 0.0 else 0.0


## How much of the land is town at a bearing, evened out a little: a town thins
## out into the woods, it does not end along an upright line.
static func town_share(urban: Array, bearing_deg: int) -> float:
	var sum := 0.0
	for k in range(-TOWN_SOFT_DEG, TOWN_SOFT_DEG + 1):
		sum += float(urban[posmod(bearing_deg + k, 360)])
	return sum / (2 * TOWN_SOFT_DEG + 1)


## The texture the shaders sample: one pixel per degree of bearing.
static func image(prof: Dictionary) -> Image:
	var img := Image.create(360, 1, false, Image.FORMAT_RGB8)
	var u: Array = prof["urban"]
	# A hill ends in a slope, not in an upright wall (2027-01-01): lowered
	# towards its foot from both sides, so that no land is added over the sea.
	var e: Array[float] = []
	for b in 360:
		e.append(elevation(prof, b))
	for i in 720:
		e[i % 360] = minf(e[i % 360], e[posmod(i - 1, 360)] + SLOPE)
	for i in range(719, -1, -1):
		e[i % 360] = minf(e[i % 360], e[(i + 1) % 360] + SLOPE)
	for b in 360:
		img.set_pixel(b, 0, Color(clampf(e[b] / MAX_RAD, 0.0, 1.0), town_share(u, b), clampf(soft_dist(prof, b) / FAR_KM, 0.0, 1.0)))
	return img
