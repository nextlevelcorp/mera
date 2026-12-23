class_name WorldWalk
extends RefCounted
## The player walking in a WorldArea (architecture.md 4): 8-direction-or-analog
## movement at a fixed walking speed, sliding along blocked ground, and the
## nearest fishing marker within reach. Pure and deterministic: input is a
## stick vector, time is the step. Speeds are design fills (constants.json).

var area: WorldArea
var pos: Vector2
var facing := Vector2.DOWN

var _speed: float
var _radius: float
var _reach: float


func _init(world_area: WorldArea, constants: Dictionary) -> void:
	area = world_area
	pos = area.start_m
	_speed = float(constants["WALK_M_PER_S"])
	_radius = float(constants["WALK_RADIUS_M"])
	_reach = float(constants["INTERACT_M"])


## Moves for dt seconds with the stick (length 0..1; longer is clamped).
func step(dt: float, stick: Vector2) -> void:
	var v := stick.limit_length(1.0)
	if v.length() < 0.05:
		return
	facing = v.normalized()
	var move := v * _speed * clampf(dt, 0.0, 0.1)
	# Each axis on its own, so a wall slides instead of stopping.
	var tx := pos + Vector2(move.x, 0.0)
	if not area.player_blocked_at(tx, _radius):
		pos = tx
	var ty := pos + Vector2(0.0, move.y)
	if not area.player_blocked_at(ty, _radius):
		pos = ty


## The marker within reach, nearest first, or an empty dictionary.
func nearest_marker() -> Dictionary:
	var best := {}
	var best_d := _reach
	for m: Dictionary in area.markers:
		var d := pos.distance_to(m["pos"])
		if d <= best_d:
			best_d = d
			best = m
	return best


## Where the guide arrow points (2026-12-13): the closest fishing marker,
## or an empty dictionary when there is none or one is already within reach.
func guide_target() -> Dictionary:
	if not nearest_marker().is_empty():
		return {}
	var best := {}
	var best_d := INF
	for m: Dictionary in area.markers:
		var d := pos.distance_to(m["pos"])
		if d < best_d:
			best_d = d
			best = m
	return best


## The shop within reach, or an empty dictionary.
func nearest_shop() -> Dictionary:
	var best := {}
	var best_d := _reach
	for sh: Dictionary in area.shops:
		var d := pos.distance_to(sh["pos"])
		if d <= best_d:
			best_d = d
			best = sh
	return best


## The way on to another area within reach, or an empty dictionary.
func nearest_way() -> Dictionary:
	var best := {}
	var best_d := _reach
	for w: Dictionary in area.ways:
		var d := pos.distance_to(w["pos"])
		if d <= best_d:
			best_d = d
			best = w
	return best


## Whether the player stands before the hut's door.
func at_hut() -> bool:
	return pos.distance_to(area.hut) <= _reach


func teleport(p: Vector2) -> void:
	pos = p
