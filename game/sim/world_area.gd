class_name WorldArea
extends RefCounted
## One place of the top-down world (architecture.md 4): its size, the ground
## rectangles (some of them blocked: water, a road, buildings; a crossing
## opens the road under it), rails and lamps for
## drawing, and the fishing markers that link to the positions of its spot.
## Loaded from game/data/areas/<id>.json, validated against the spot
## database. Pure data: no nodes. The layout is a design fill; the file says so.

const DIR := "res://data/areas"
const KINDS := ["plaza", "walkway", "road", "water", "crossing", "building", "pier", "beach", "rocks"]
## Open ground that wins over blocked ground under it (a zebra crossing on the road).
const OPENS := ["crossing"]
## Ground that runs out over the water (a pier or mole, a beach, a rocky point):
## open, keeping off its edges.
const OVER_WATER := ["pier", "beach", "rocks"]
const SHOPS := ["fishmonger", "tackle"]
## How a building is drawn (WorldPainter): a row of houses, or a landmark.
const PAVINGS: Array[String] = ["plain", "granite", "limestone", "clay", "lava", "marble"]   ## in world_ground.gdshader's order
const LOOKS := ["houses", "galata_tower", "mosque", "bazaar", "castle", "lighthouse", "hill_fort", "ore_loader", "armour_blocks", "white_tower", "arcades", "port_cranes", "sea_fort", "moored_boats", "palace", "striped_lighthouse", "citadel", "clock_tower", "yali_mosque", "pier_hall", "white_village", "rhino_statue", "aqueduct", "eagle_aqueduct", "watchtower", "cliff", "canal_grande", "piazza_unita", "wind_rose", "palazzi", "coast_fort", "boccadasse", "sea_wall", "lido", "gozzi", "castle_stairs", "st_andrew", "faros", "hut", "torre_conde", "canary_town", "lava_cliff", "malo_houses", "malo_castle", "malo_walls", "fort_national", "oak_posts", "creole_houses", "arlet_church", "coconut_palm", "palm_islet"]
const ROAD_AXES := ["x", "y"]
## What stands on the skyline behind an area (2026-12-22).
const BACKDROPS := ["city", "mountains", "hills"]
## How a way leads to another area (2026-12-19): on foot along the shore, on
## the city ferry across the water, or by coach to another town of the country
## (2026-12-18).
const WAY_KINDS := ["walk", "ferry", "coach"]
## Street furniture (2026-12-18): what stands where, by kind, and the ground
## it covers (width, depth in metres) from its foot point, the middle of its
## front. It blocks the player's walk only: the people of the world keep to
## their own lines, which the props are placed clear of.
const PROPS := {"bench": Vector2(1.6, 0.45), "planter": Vector2(0.9, 0.6), "bin": Vector2(0.5, 0.4),
	"crates": Vector2(1.2, 0.6), "bollard": Vector2(0.3, 0.3), "tea_table": Vector2(1.6, 0.7), "bike": Vector2(1.7, 0.35)}

var id := ""
var spot_id := ""
var note := ""
var size_m := Vector2.ZERO
var px_per_m := 24.0
var start_m := Vector2.ZERO
var rects: Array[Dictionary] = []   ## {kind, rect: Rect2, blocked}
var rails: Array[Dictionary] = []   ## {from: Vector2, to: Vector2}
var lamps: Array[Vector2] = []
var markers: Array[Dictionary] = [] ## {position_id, pos: Vector2, facing}
var shops: Array[Dictionary] = []   ## {id, pos}: id is fishmonger or tackle
## What makes one area look like its place (all optional in the file):
var road_axis := "y"                ## the road runs along y (a bridge) or x (a waterfront)
var trams := false                  ## a tram line in the middle of the road (Crowd.TRAM_TRACKS_X)
var car_lanes: Array[Vector2] = []  ## (across-road coordinate, direction +1/-1)
var ferry_lanes: Array[Vector2] = []  ## (y, direction); empty: one ferry per water rect
var carts: Array[Vector2] = []      ## street carts
var signs: Array[Dictionary] = []   ## {pos, key}: place-name signs
var pigeons := Rect2()              ## where pigeons peck (zero: none)
var gulls: Array[Vector2] = []      ## centres the gulls circle over
var props: Array[Dictionary] = []   ## {kind, pos (foot point), rect (the ground it covers)}
var entries: Array[Vector2] = []    ## where anglers walk in; empty: the end plazas
var lanes_y: Array[float] = []      ## open lines anglers walk along to get round blocked ground
var bends: Array[Vector2] = []      ## where a breakwater turns: anglers bound beyond it go by it
var top_open_y := 0.0               ## the top of the walkable ground: the camera looks above it
var backdrop := "city"              ## the skyline: far houses, or mountains or green hills behind a village
var paving := "plain"               ## how the squares are paved (PAVINGS), as is usual in the country
var look_ahead_m := 4.0             ## how far above it the camera looks near the top
## Where the walk leads on to another area (all optional): {id, to (the area),
## arrive (the way in that area the player comes out at), pos, kind, sign_key}.
var ways: Array[Dictionary] = []
var hut := Vector2.INF             ## before the door of the angler's hut, on a home shore (2026-12-23)


## Loads and validates an area. Returns {"ok", "errors", "area"}.
static func load_area(area_id: String, database: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json("%s/%s.json" % [DIR, area_id], errors)
	var area := WorldArea.new()
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "errors": errors, "area": area}
	var d: Dictionary = raw
	for key: String in ["id", "spot_id", "design_fill", "size_m", "px_per_m", "start_m", "rects", "rails", "lamps_m", "markers"]:
		if not d.has(key):
			errors.append("area:%s: missing %s" % [area_id, key])
	if not errors.is_empty():
		return {"ok": false, "errors": errors, "area": area}
	if d["id"] != area_id:
		errors.append("area:%s: id %s does not match the file name" % [area_id, d["id"]])
	if d["design_fill"] != true and not d.has("source"):
		errors.append("area:%s: needs a source or design_fill true" % area_id)
	area.id = String(d["id"])
	area.spot_id = String(d["spot_id"])
	area.note = String(d.get("note", ""))
	area.size_m = _v(d["size_m"])
	area.px_per_m = float(d["px_per_m"])
	area.start_m = _v(d["start_m"])
	area.paving = String(d.get("paving", "plain"))
	if not area.paving in PAVINGS:
		errors.append("area:%s: unknown paving %s" % [area_id, area.paving])
	for r: Dictionary in d["rects"]:
		if not String(r.get("kind", "")) in KINDS:
			errors.append("area:%s: unknown ground kind %s" % [area_id, str(r.get("kind"))])
		var a: Array = r["rect"]
		var look := String(r.get("look", "houses"))
		if r["kind"] == "building" and not look in LOOKS:
			errors.append("area:%s: unknown building look %s" % [area_id, look])
		area.rects.append({"kind": r["kind"], "rect": Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3])), "blocked": bool(r["blocked"]),
			"look": look, "sign_key": String(r.get("sign_key", "")), "seed": int(r.get("seed", 1))})
	for r: Dictionary in d["rails"]:
		area.rails.append({"from": _v(r["from_m"]), "to": _v(r["to_m"])})
	for l: Variant in d["lamps_m"]:
		area.lamps.append(_v(l))
	var spot := {}
	for s: Dictionary in database.get("spot", []):
		if s["id"] == area.spot_id:
			spot = s
	if spot.is_empty():
		errors.append("area:%s: unknown spot %s" % [area_id, area.spot_id])
	var position_ids := {}
	for p: Dictionary in spot.get("positions", []):
		position_ids[p["id"]] = true
	for m: Dictionary in d["markers"]:
		if not position_ids.has(m["position_id"]):
			errors.append("area:%s: marker for unknown position %s" % [area_id, m["position_id"]])
		area.markers.append({"position_id": m["position_id"], "pos": _v(m["pos_m"]), "facing": String(m["facing"])})
	for sh: Dictionary in d.get("shops", []):
		if not String(sh.get("id", "")) in SHOPS:
			errors.append("area:%s: unknown shop %s" % [area_id, str(sh.get("id"))])
		area.shops.append({"id": String(sh.get("id", "")), "pos": _v(sh["pos_m"])})
	var traffic: Dictionary = d.get("traffic", {})
	area.road_axis = String(traffic.get("axis", "y"))
	if not area.road_axis in ROAD_AXES:
		errors.append("area:%s: road axis must be x or y" % area_id)
	area.trams = bool(traffic.get("trams", false))
	for l: Variant in traffic.get("car_lanes", []):
		area.car_lanes.append(_v(l))
	for l: Variant in d.get("ferry_lanes", []):
		area.ferry_lanes.append(_v(l))
	for c: Variant in d.get("carts_m", []):
		area.carts.append(_v(c))
	for sg: Dictionary in d.get("signs", []):
		area.signs.append({"pos": _v(sg["pos_m"]), "key": String(sg["key"])})
	if d.has("pigeons_m"):
		var pr: Array = d["pigeons_m"]
		area.pigeons = Rect2(float(pr[0]), float(pr[1]), float(pr[2]), float(pr[3]))
	for g: Variant in d.get("gulls_m", []):
		area.gulls.append(_v(g))
	for pr: Dictionary in d.get("props", []):
		var kind := String(pr.get("kind", ""))
		if not PROPS.has(kind):
			errors.append("area:%s: unknown prop %s" % [area_id, kind])
			continue
		var at := _v(pr["pos_m"])
		var size: Vector2 = PROPS[kind]
		area.props.append({"kind": kind, "pos": at, "rect": Rect2(at.x - size.x * 0.5, at.y - size.y, size.x, size.y)})
	for e: Variant in d.get("entries_m", []):
		area.entries.append(_v(e))
	for w: Dictionary in d.get("ways", []):
		var kind := String(w.get("kind", ""))
		if not kind in WAY_KINDS:
			errors.append("area:%s: unknown way kind %s" % [area_id, kind])
		var to := String(w.get("to", ""))
		if not FileAccess.file_exists("%s/%s.json" % [DIR, to]):
			errors.append("area:%s: way %s leads to unknown area %s" % [area_id, str(w.get("id")), to])
		var minutes := int(w.get("minutes", 0))
		if minutes < 0:
			errors.append("area:%s: way %s takes negative time" % [area_id, str(w.get("id"))])
		area.ways.append({"id": String(w.get("id", "")), "to": to, "arrive": String(w.get("arrive", "")),
			"pos": _v(w["pos_m"]), "kind": kind, "sign_key": String(w.get("sign_key", "")), "minutes": maxi(minutes, 0)})
	if d.has("hut_m"):
		area.hut = _v(d["hut_m"])
	for y: Variant in d.get("lanes_y", [10.0, area.size_m.y - 10.0]):
		area.lanes_y.append(float(y))
	for b: Variant in d.get("bends_m", []):
		area.bends.append(_v(b))
	area.look_ahead_m = float(d.get("look_ahead_m", 4.0))
	area.backdrop = String(d.get("backdrop", "city"))
	if not area.backdrop in BACKDROPS:
		errors.append("area:%s: unknown backdrop %s" % [area_id, area.backdrop])
	area.top_open_y = area.size_m.y
	for r: Dictionary in area.rects:
		if not r["blocked"]:
			area.top_open_y = minf(area.top_open_y, (r["rect"] as Rect2).position.y)
	for e: Vector2 in area.entries:
		if area.blocked_at(e, 0.35):
			errors.append("area:%s: an entry stands on blocked ground" % area_id)
	for b: Vector2 in area.bends:
		if area.blocked_at(b, 0.35):
			errors.append("area:%s: a bend stands on blocked ground" % area_id)
	if area.size_m.x <= 0.0 or area.size_m.y <= 0.0 or area.px_per_m <= 0.0:
		errors.append("area:%s: size and scale must be positive" % area_id)
	if area.player_blocked_at(area.start_m, 0.35):
		errors.append("area:%s: the start point is blocked" % area_id)
	for sh: Dictionary in area.shops:
		if area.player_blocked_at(sh["pos"], 0.35):
			errors.append("area:%s: shop %s stands on blocked ground" % [area_id, sh["id"]])
	if area.hut != Vector2.INF and area.player_blocked_at(area.hut, 0.35):
		errors.append("area:%s: the hut's door is blocked" % area_id)
	for m: Dictionary in area.markers:
		if area.player_blocked_at(m["pos"], 0.35):
			errors.append("area:%s: marker %s stands on blocked ground" % [area_id, m["position_id"]])
	for pr: Dictionary in area.props:
		if area.blocked_at(pr["pos"] - Vector2(0.0, 0.05), 0.0):
			errors.append("area:%s: a %s stands on blocked ground" % [area_id, pr["kind"]])
	for w: Dictionary in area.ways:
		if area.player_blocked_at(w["pos"], 0.35):
			errors.append("area:%s: way %s stands on blocked ground" % [area_id, w["id"]])
	return {"ok": errors.is_empty(), "errors": errors, "area": area}


## The way with this id, or an empty dictionary.
func way(way_id: String) -> Dictionary:
	for w: Dictionary in ways:
		if w["id"] == way_id:
			return w
	return {}


## True when a circle of this radius at p touches blocked ground or leaves the area.
func blocked_at(p: Vector2, radius: float) -> bool:
	if p.x < radius or p.y < radius or p.x > size_m.x - radius or p.y > size_m.y - radius:
		return true
	for r: Dictionary in rects:
		# A building blocks wherever it stands, on a pier too (a lighthouse, a tower).
		if r["kind"] == "building" and r["blocked"] and (r["rect"] as Rect2).grow(radius).has_point(p):
			return true
	for r: Dictionary in rects:
		if r["kind"] in OPENS and (r["rect"] as Rect2).grow_individual(radius, -radius, radius, -radius).has_point(p):
			return false
		# A pier, a beach or a rocky point runs out over the water: open, keeping
		# off its edges (it starts a little inside the promenade, so the two join).
		if r["kind"] in OVER_WATER and (r["rect"] as Rect2).grow(-radius).has_point(p):
			return false
	for r: Dictionary in rects:
		if r["blocked"] and (r["rect"] as Rect2).grow(radius).has_point(p):
			return true
	return false


## blocked_at, and the street furniture too: what the player's walk keeps out of.
func player_blocked_at(p: Vector2, radius: float) -> bool:
	for pr: Dictionary in props:
		if (pr["rect"] as Rect2).grow(radius).has_point(p):
			return true
	return blocked_at(p, radius)


static func _v(a: Variant) -> Vector2:
	return Vector2(float((a as Array)[0]), float((a as Array)[1]))


## The ground kind under a point ("" outside); what lies on top wins.
func ground_at(p: Vector2) -> String:
	var kind := ""
	for r: Dictionary in rects:
		if (r["rect"] as Rect2).has_point(p) and (r["kind"] != "water" or kind == ""):
			kind = String(r["kind"])
	return kind
