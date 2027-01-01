class_name SeaTraffic
extends RefCounted
## Boats that pass out on the water (pillar 3: a living shore): a fishing boat,
## a sailing boat, a ferry where there is a town to go to, a ship far out on an
## open sea. Each keeps to its own lane beyond the longest cast and comes back
## the other way when it has left the view. Visual only, seeded. Generic craft:
## no real vessel or timetable is shown (design fill). Water metres: x right,
## z out. Traffic3D draws them.

## Each kind: its lane (nearest and furthest, metres out), its speed (m/s),
## its length (m).
const KINDS := {
	"fisher": {"lane": Vector2(95.0, 190.0), "speed": 3.2, "length": 9.0},
	"sail": {"lane": Vector2(120.0, 330.0), "speed": 2.4, "length": 11.0},
	"ferry": {"lane": Vector2(230.0, 420.0), "speed": 6.0, "length": 42.0},
	"ship": {"lane": Vector2(900.0, 1500.0), "speed": 6.5, "length": 130.0},
}
const TURN_AT := 2.2        ## a lane's end, as a share of its distance: past the edge of the view
const FERRY_KM := 9.0       ## a ferry crosses to a town no further than this
const SHIP_KM := 6.0        ## a ship needs this much open water ahead

var boats: Array[Dictionary] = []   ## {kind, x, z, way, rock}


## What sails here now. town_km: how far the town across the water is (0:
## none); land_km: how far the nearest land ahead is (0: open sea).
func _init(seed_value: int, slot: String, weather: String, town_km: float, land_km: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds := kinds_at(slot, weather, town_km, land_km)
	var first := rng.randi()
	for i in kinds.size():
		var kind := kinds[i]
		var k: Dictionary = KINDS[kind]
		var lane: Vector2 = k["lane"]
		var z := rng.randf_range(lane.x, lane.y)
		if land_km > 0.0:
			z = clampf(z, lane.x, maxf(lane.x, land_km * 700.0))   # on the water, not in the town
		# The first look out finds them in view, each in its own part of it.
		var part := (float(posmod(first + i, kinds.size())) + rng.randf_range(0.2, 0.8)) / kinds.size()
		boats.append({"kind": kind, "x": lerpf(-0.6, 0.6, part) * z, "z": z, "way": -1.0 if rng.randf() < 0.5 else 1.0, "rock": rng.randf() * TAU})


static func kinds_at(slot: String, weather: String, town_km: float, land_km: float) -> Array[String]:
	var out: Array[String] = []
	if weather in ["fog", "gale"]:
		return out   # the small ones stay in harbour, and nothing could be seen in fog
	out.append("fisher")
	if slot != "night" and weather != "rain":
		out.append("sail")
	if town_km > 0.0 and town_km <= FERRY_KM:
		out.append("ferry")
	elif land_km <= 0.0 or land_km >= SHIP_KM:
		out.append("ship")
	return out


func update(dt: float) -> void:
	for b: Dictionary in boats:
		b["x"] = float(b["x"]) + float(b["way"]) * float(KINDS[b["kind"]]["speed"]) * dt
		b["rock"] = float(b["rock"]) + dt
		if absf(float(b["x"])) > TURN_AT * float(b["z"]):
			b["way"] = -signf(float(b["x"]))
