class_name NpcRoster
extends RefCounted
## The people of the world (roadmap R10): fictional anglers who keep a daily
## routine along the rail, and the two kiosk vendors. Data in
## game/data/npcs.json (design fill); rules here, pure and deterministic:
## where someone is meant to be in a time-of-day slot (plan), and how they
## walk there in a WorldArea (walk_step). The world draws them; the fishing
## view turns the anglers next to the player into its 3D neighbours.

const FILE := "res://data/npcs.json"
const ROLES := ["angler", "vendor"]
const ACTIVITIES := ["fish", "away"]
const SLOTS := ["dawn", "day", "evening", "night"]
const ARRIVE_M := 0.15
const ENTRY_M := 6.0
const DEFAULT_AREA := "galata_bridge"


## A person's name key by id, wherever they live; "" for nobody.
static func name_key(id: String) -> String:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json(FILE, errors)
	if typeof(raw) == TYPE_DICTIONARY:
		for n: Dictionary in (raw as Dictionary).get("npcs", []):
			if n["id"] == id:
				return String(n["name_key"])
	return ""


## Loads and validates the roster of an area (each person names theirs in
## "area", the Galata Bridge when they do not). Returns {"ok", "errors",
## "npcs" (this area's), "all" (everyone, for the quests' givers)}.
static func load_roster(area: WorldArea) -> Dictionary:
	var errors: Array[String] = []
	var raw: Variant = DataStore.read_json(FILE, errors)
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "errors": errors, "npcs": []}
	var d: Dictionary = raw
	if d.get("design_fill", false) != true and not d.has("source"):
		errors.append("npcs: needs a source or design_fill true")
	var markers := {}
	for m: Dictionary in area.markers:
		markers[m["position_id"]] = true
	var shops := {}
	for sh: Dictionary in area.shops:
		shops[sh["id"]] = true
	var seen := {}
	var here: Array = []
	for n: Dictionary in d.get("npcs", []):
		var id := String(n.get("id", ""))
		if seen.has(id) or id == "":
			errors.append("npcs: missing or duplicate id %s" % id)
		seen[id] = true
		if String(n.get("area", DEFAULT_AREA)) != area.id:
			continue   # someone of another place
		n["figure"] = String(n.get("figure", ""))   # whose look they have; "" goes by the jacket
		here.append(n)
		if not String(n.get("role", "")) in ROLES:
			errors.append("npcs:%s: unknown role" % id)
		if n.get("role") == "vendor" and not shops.has(String(n.get("shop", ""))):
			errors.append("npcs:%s: vendor of an unknown shop" % id)
		if n.get("role") == "angler":
			for slot: String in SLOTS:
				var plan: Dictionary = (n.get("schedule", {}) as Dictionary).get(slot, {})
				if not String(plan.get("activity", "")) in ACTIVITIES:
					errors.append("npcs:%s: no plan for %s" % [id, slot])
				elif plan["activity"] == "fish" and not markers.has(String(plan.get("position_id", ""))):
					errors.append("npcs:%s: fishes at an unknown position in %s" % [id, slot])
	return {"ok": errors.is_empty(), "errors": errors, "npcs": here, "all": d.get("npcs", [])}


## Where npc should be in this slot: {present, pos (world m), facing ("E", "W"
## or "S" for a vendor), fishing, position_id}.
static func plan(npc: Dictionary, slot: String, area: WorldArea) -> Dictionary:
	if npc["role"] == "vendor":
		for sh: Dictionary in area.shops:
			if sh["id"] == npc["shop"]:
				return {"present": true, "pos": (sh["pos"] as Vector2) + Vector2(0.0, -1.2), "facing": "S", "fishing": false, "position_id": ""}
		return {"present": false}
	var p: Dictionary = npc["schedule"][slot]
	if p["activity"] != "fish":
		return {"present": false}
	for m: Dictionary in area.markers:
		if m["position_id"] == p["position_id"]:
			return {"present": true, "pos": (m["pos"] as Vector2) + Vector2(0.0, float(p.get("offset_m", 0.0))),
				"facing": m["facing"], "fishing": true, "position_id": p["position_id"]}
	return {"present": false}


## Where an angler enters the area: the area's entry nearest their spot, else
## the end plaza nearest it, in front of the buildings that close it.
static func entry_point(target: Vector2, area: WorldArea) -> Vector2:
	if not area.entries.is_empty():
		var best := area.entries[0]
		for e: Vector2 in area.entries:
			if e.distance_to(target) < best.distance_to(target):
				best = e
		return best
	return Vector2(target.x, ENTRY_M if target.y < area.size_m.y * 0.5 else area.size_m.y - ENTRY_M)


## One walking step towards target, around blocked ground: someone whose way
## is blocked first walks to the nearer of the area's open lanes (the plazas
## with the zebra crossings on the bridge, the promenade on a waterfront),
## goes along it and comes back along the walkway or pier; on a breakwater
## that turns, they go by its bend. Returns the new position.
static func walk_step(pos: Vector2, target: Vector2, dt: float, area: WorldArea, speed: float) -> Vector2:
	if pos.distance_to(target) <= ARRIVE_M:
		return target   # there: no way to look for (this was most of the street's frame)
	var goal := _next_goal(pos, target, area)
	var step := goal - pos
	var d := step.length()
	if d <= ARRIVE_M:
		return goal
	var reach := minf(speed * clampf(dt, 0.0, 0.1), d)
	# Straight on if open, else slide along one axis (the larger first), else wait.
	var tries: Array[Vector2] = [pos + step / d * reach]
	var along_x := Vector2(signf(step.x) * minf(reach, absf(step.x)), 0.0)
	var along_y := Vector2(0.0, signf(step.y) * minf(reach, absf(step.y)))
	tries.append_array([pos + along_x, pos + along_y] if absf(step.x) > absf(step.y) else [pos + along_y, pos + along_x])
	for next: Vector2 in tries:
		if next != pos and not area.blocked_at(next, 0.2):
			return next
	return pos


## Where to head next: target when the way there is open; a bend when pos is
## out beyond it, or target is (no lane runs straight to the far side of a
## bend); else along the nearer open lane.
static func _next_goal(pos: Vector2, target: Vector2, area: WorldArea) -> Vector2:
	if not _blocked_between(pos, target, area):
		return target
	for bend: Vector2 in area.bends:
		if _beyond(pos, bend, area):
			return bend
	var to := target
	for bend: Vector2 in area.bends:
		if _beyond(target, bend, area):
			if not _blocked_between(pos, bend, area):
				return bend
			to = bend
	var y_cross := area.lanes_y[0]
	for y: float in area.lanes_y:
		if absf(pos.y - y) + absf(to.y - y) < absf(pos.y - y_cross) + absf(to.y - y_cross):
			y_cross = y
	if absf(pos.y - y_cross) > 0.3 and absf(pos.x - to.x) > 0.3:
		return Vector2(pos.x, y_cross)
	return Vector2(to.x, y_cross) if absf(pos.x - to.x) > 0.3 else to


## True when p is out beyond the bend: it sees the bend, but no lane straight
## up or down from it.
static func _beyond(p: Vector2, bend: Vector2, area: WorldArea) -> bool:
	if p.distance_to(bend) <= ARRIVE_M or _blocked_between(p, bend, area):
		return false
	for y: float in area.lanes_y:
		if not _blocked_between(p, Vector2(p.x, y), area):
			return false
	return true


static func _blocked_between(a: Vector2, b: Vector2, area: WorldArea) -> bool:
	for i in range(1, 12):
		if area.blocked_at(a.lerp(b, float(i) / 12.0), 0.2):
			return true
	return false


## The person within reach of pos who is nearest, from {id: pos}; "" for none.
static func nearest(pos: Vector2, people: Dictionary, reach: float) -> String:
	var best := ""
	var best_d := reach
	for id: String in people:
		var d := pos.distance_to(people[id])
		if d <= best_d:
			best = id
			best_d = d
	return best
