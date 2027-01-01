class_name Stage3D
extends Node3D
## The place the angler stands on, in 3D (roadmap R5): the base of every
## standing-place scene (Bridge3D, Quay3D, Boat3D, Beach3D, Rocks3D). It
## owns what they share: the frame (the edge of the water runs along x at
## edge_z, square to the shore), the lamps that glow as the daylight goes,
## the neighbouring anglers with their rods, and the helpers that build
## shapes and materials in code.
## A subclass sets its numbers in _init, builds its surface in
## _build_surface() and calls build(). The spot's positions name their stage
## in data (position.stage); Stage3D.make(kind) creates it. Visual only.
##
## Local frame: +X along the edge away from the angler, +Y up, +Z towards the
## water; the origin is on the deck at the edge.

const KINDS: Array[String] = ["bridge", "quay", "boat", "beach", "rocks"]
## CC0 PBR texture sets (diff, nor, rough as 512 px WebP) from Poly Haven,
## one folder each, with their source in source.txt and a row in
## docs/reference_docs.md. Fetched by scripts/fetch_polyhaven_textures.py.
const ASSET_DIR := "res://assets/3d"

const ALONG := Vector2(-1.0, 0.0)           ## along the edge, to the angler's left (water metres: x right, z out)
const NORMAL := Vector2(0.0, 1.0)           ## towards the water
const DECK_Y := 0.6
const ROD_DIR := Vector3(0.12, 0.42, 0.9)
const ROD_LEN := 3.0
## The neighbours are six real people (Person3D, MakeHuman's CC0 data,
## 2026-12-23), named as in the street's sprites (PixelArt.FIGURES).
const FIGURES: Array[String] = ["male-a", "female-b", "male-g", "female-d", "male-c", "male-e"]
## Figures only a person of the roster who names one has (NpcRoster, figure).
const NAMED: Array[String] = ["male-k", "female-i"]
## Where the right hand holds the rod while fishing, the butt under the forearm.
const HANDS := Vector3(-0.04, 1.02, 0.30)
const BUTT_M := 0.34                ## how far the rod runs on behind that hand
const FORE_M := 0.30                ## the left hand on the foregrip, ahead of it
const UNHOOK_AT := Vector3(0.27, 1.30, 0.44)   ## the left hand holding a fish up, clear of the rod
const BUCKET_AT := Vector3(0.38, 0.14, 0.0)
const WALK_BACK_M := 0.45           ## how far they step back from the edge to walk
const STEPS_PER_M := 4.4            ## the phase of a walk (TAU for two steps) per metre
const LEAST_ANGLE := 0.0022         ## the thinnest a rod is drawn, as seen: under two pixels of a 720 high view
const BLANK := 5                    ## the pieces a bending rod is drawn with
const REEL := Vector3(0.05, -0.08, 0.10)   ## the reel under the rod: aside, below, ahead of the hand

## No neighbour stands nearer than this along the edge: closer, the figure
## fills the lower left of the view and its feet fall below the screen
## (measured 2026-12-17 on the bridge at 1280x720: at 3.4 m the body ran from
## y 300 to 853, at 5.0 m from 293 to 635).
const NEAREST_M := 4.5
## How far the shore runs on to the angler's right, where the head can turn too.
const RIGHT_M := 90.0

## Rain on the place: how dark and how smooth it goes, as shares of dry.
const WET_DARK := 0.62
const WET_ROUGH := 0.38

## Set by the subclass before build().
var kind := ""
var edge_z := 0.844                 ## how far out from the angler the edge is
var ready_yaw := 0.9                ## the view's turn along the edge while getting ready
var length := 100.0
var people_at: Array[float] = [5.0, 6.8, 9.4, 12.4]
var stand_back := 0.34              ## how far behind the edge the neighbours stand
var lamp_first := 7.0
var lamp_step := 20.0
var lamp_height := 5.2
var near_at := Vector3(-3.0, 4.2, -1.2)   ## the light near the angler: lights the hands, the rod and the near edge
var look := ""                      ## a variant of the kind (look_of), set by make()
var foot := Vector2(0.05, 0.35)      ## where a fish comes up clear of the place: to the side, and past the edge
const VOLCANIC := "volcanic"        ## the look of black sand and black rock (look_of)
const POSTS := "posts"              ## the look of a beach with rows of oak posts against the waves (look_of)
const PALMS := "palms"              ## the look of a beach under coconut palms (look_of)
const TIMBER := "timber"            ## the look of a wooden jetty for a quay (look_of)
var rail_h := 0.0                   ## the height of a rail to lay a rod on; 0: the anglers bring a rod holder

var _people: Array[Node3D] = []
var _figures: Array[int] = []   # which of FIGURES each neighbour wears
var _rods: Array = []          # per person: the blank's BLANK pieces, the handle and the reel (MeshInstance3D)
var _tips: Array[Vector3] = [] # local tip of each rod
var _catches: Array[Fish3D] = []   # the fish each neighbour lifts
var _flaps: Array[FishFlap] = []   # and how it thrashes
var _lamp_mat: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _steel: StandardMaterial3D
var _wet := 0.0
## The debug menu can switch the lamps' real lights off to measure their cost.
var lights_enabled := true


## The stage of a kind (KINDS), or null for "" or an unknown kind. look
## picks a variant where a kind has one (look_of).
static func make(stage_kind: String, stage_look: String = "") -> Stage3D:
	match stage_kind:
		"bridge":
			return Bridge3D.new()
		"quay":
			return Quay3D.new(stage_look)
		"boat":
			return Boat3D.new()
		"beach":
			return Beach3D.new(stage_look)
		"rocks":
			return Rocks3D.new(stage_look)
	return null


## The look of a position's stage from its structure_tags: VOLCANIC for a
## beach or rocks tagged as volcanic, POSTS for a beach with oak posts, PALMS
## for one with palms, TIMBER for a timber jetty, rock armour as
## Rocks3D.look_for, else "".
static func look_of(stage_kind: String, tags: Array) -> String:
	if not stage_kind in ["beach", "rocks", "quay"]:
		return ""
	for tag: String in tags:
		var word := tag.to_lower()
		if stage_kind == "quay":
			if word.contains(TIMBER):
				return TIMBER
		elif word.contains(VOLCANIC):
			return VOLCANIC
		elif stage_kind == "beach" and word.contains("oak"):
			return POSTS
		elif stage_kind == "beach" and word.contains("palm"):
			return PALMS
	return Rocks3D.look_for(tags) if stage_kind == "rocks" else ""


func build() -> void:
	var f3 := Vector3(ALONG.x, 0.0, -ALONG.y)
	var n3 := Vector3(NORMAL.x, 0.0, -NORMAL.y)
	transform = Transform3D(Basis(f3, Vector3.UP, n3), Vector3(0.0, DECK_Y, -edge_z))
	_steel = pbr_material("metal_plate", Color(0.3, 0.42, 0.4), 1.0, 0.55)
	_build_surface()
	_build_lamps(_steel)
	for i in NeighborAnglers.COUNT if not people_at.is_empty() else 0:
		_build_person(i)


## Where a landed fish is laid down to be unhooked (stage space: x along the
## edge, y up from the deck, z out over the water), its y square to the ground.
func landing_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.55))


## Where the player stands to be photographed with a catch (stage space),
## their back to the water.
func photo_spot() -> Vector3:
	return Vector3(0.0, 0.0, -0.45)


## The deck, the rail or coping and everything else of the place itself.
func _build_surface() -> void:
	pass


## Lamps glow as the daylight goes (light: 1 day, 0 night).
func set_light(light: float) -> void:
	var dark := clampf((0.75 - light) / 0.5, 0.0, 1.0)
	_lamp_mat.emission_energy_multiplier = 0.05 + 6.0 * dark
	for l: OmniLight3D in _lights:
		l.light_energy = 5.0 * dark
		l.visible = lights_enabled and dark > 0.02


## The sea's chop (0 to 1), for a place whose look follows the waves (Rocks3D).
func set_sea(_chop: float) -> void:
	pass


## Rain on the place, 0..1: its stone, wood and metal darken and shine.
func set_wet(wet: float) -> void:
	if wet == _wet:
		return
	_wet = wet
	var done := {}
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var mat := mi.material_override as StandardMaterial3D
		if mat == null or mat == _lamp_mat or done.has(mat):
			continue
		done[mat] = true
		if not mat.has_meta("dry"):
			mat.set_meta("dry", [mat.albedo_color, mat.roughness, mat.metallic_specular])
		var dry: Array = mat.get_meta("dry")
		var c: Color = dry[0]
		mat.albedo_color = c.lerp(Color(c.r * WET_DARK, c.g * WET_DARK, c.b * WET_DARK, c.a), wet)
		mat.roughness = lerpf(float(dry[1]), float(dry[1]) * WET_ROUGH, wet)


## The anglers beside the player, from the world (FishingRequest.neighbours):
## as many figures as colours; the rest are hidden. A colour names an angler
## of the world, so the same angler is always the same figure; names holds the
## figures of those who have one of their own ("" for the others).
func set_people(colors: Array, names: Array = []) -> void:
	for i in _people.size():
		_people[i].visible = i < colors.size()
		if i < colors.size():
			var own := (FIGURES + NAMED).find(String(names[i])) if i < names.size() else -1
			_dress(i, own if own >= 0 else figure_for(colors[i] as Color))


## Which of FIGURES an angler of this colour wears.
static func figure_for(color: Color) -> int:
	return absi(hash(color.to_html(false))) % FIGURES.size()


## The name of figure f, of FIGURES and then NAMED.
static func figure_name(f: int) -> String:
	return FIGURES[f] if f < FIGURES.size() else NAMED[f - FIGURES.size()]


## Puts figure f on neighbour i.
func _dress(i: int, f: int) -> void:
	if _figures[i] == f:
		return
	_figures[i] = f
	var person := _people[i]
	var old := person.get_node_or_null("Figure")
	if old:
		person.remove_child(old)
		old.queue_free()
	var figure := Person3D.make(figure_name(f))
	figure.name = "Figure"
	person.add_child(figure)


## How many anglers stand here beside the player; none in a boat.
func people_count() -> int:
	return _people.size()


func visible_people() -> int:
	var n := 0
	for p: Node3D in _people:
		n += 1 if p.visible else 0
	return n


## Moves the anglers to this session's places (NeighborAnglers.layout).
func arrange(spots: Array[Dictionary]) -> void:
	for i in mini(spots.size(), _people.size()):
		_people[i].position = Vector3(float(spots[i]["x"]) * float(spots[i].get("way", 1.0)), 0.0, -stand_back - float(spots[i]["back"]))
		_people[i].rotation.y = float(spots[i]["turn"])
		_people[i].set_meta("z", _people[i].position.z)


## Poses the neighbours and their rods from NeighborAnglers.people: fishing,
## reeling a fish in, casting, baiting the hook with the rod upright, or at
## rest with the rod on the rail or in its holder.
func pose(people: Array[Dictionary], time: float) -> void:
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	for i in mini(people.size(), _people.size()):
		if not _people[i].visible:
			continue
		var p: Dictionary = people[i]
		var walk := float(p.get("walk", 0.0))
		if float(p.get("at", -1.0)) >= 0.0:
			_people[i].position.x = float(p["at"]) * float(p["way"])
			_people[i].position.z = float(_people[i].get_meta("z")) - WALK_BACK_M * walk   # round the lamps
			_people[i].rotation.y = float(p["face"])
		var bend: float = float(p["bend"]) + 0.15 * float(p["kick"])
		var yank := float(p.get("yank", 0.0))                     # dragged along by a running fish
		var work := clampf(float(p["bend"]) * 1.6, 0.0, 1.0) * (1.0 - yank)   # leaning back against it
		var strong := float(p.get("strong", 0.3))
		var shake := sin(time * 27.0 + i) * 0.02 * yank
		var bait := maxf(float(p.get("raise", 0.0)), walk)        # the rod upright
		var rest := float(p.get("lay", 0.0))
		var swing := float(p.get("swing", 0.0))                   # +1 over the shoulder, below 0 following through
		var dir := ROD_DIR.normalized()
		dir = dir.lerp(Vector3(0.04, 0.72, 0.69), work * 0.45)
		dir = dir.lerp(Vector3(0.05, 1.0, 0.16).normalized(), bait)
		dir = dir.lerp(Vector3(0.06, 0.86, 0.50), 0.75 * float(p.get("lift", 0.0)))
		dir = dir.lerp(Vector3(0.05 + shake * 3.0, 0.02, 1.0), 0.75 * yank)
		dir = dir.lerp(Vector3(-0.10, 0.62, -0.78), maxf(swing, 0.0)).lerp(Vector3(0.05, 0.05, 1.0), maxf(-swing, 0.0)).normalized()
		var at := HANDS + Vector3(shake, 0.05 * work - 0.04 * yank, -0.05 * work + 0.16 * yank)
		at = at.lerp(Vector3(-0.20, 1.44, 0.14), maxf(swing, 0.0)).lerp(Vector3(-0.06, 1.22, 0.42), maxf(-swing, 0.0))
		var right := at
		var rod_at := at
		if rail_h > 0.0:
			dir = dir.lerp(Vector3(0.95, 0.06, 0.2).normalized(), rest).normalized()
			rod_at = at.lerp(Vector3(0.1, rail_h + 0.05, -_people[i].position.z), rest)
		else:
			dir = dir.lerp(Vector3(0.05, 0.83, 0.55).normalized(), rest).normalized()
			rod_at = at.lerp(Vector3(0.42, 0.62, 0.42), rest)
		var droop := Vector3(0.0, -0.95 * bend, 0.22 * bend)
		var tip := rod_at + dir * ROD_LEN + droop + Vector3(0.0, sin(float(p["bob"]) * 1.1) * 0.02, 0.0)
		var mid := rod_at + dir * ROD_LEN * 0.55 + droop * 0.22
		_tips[i] = tip
		# The blank as a curve through mid: straight at the butt, bent at the tip.
		var ctrl := mid * 2.0 - (rod_at + tip) * 0.5
		var last := rod_at
		var away := _people[i].global_position.distance_to(eye.global_position) if eye != null else 0.0
		for k in BLANK:
			var t := float(k + 1) / BLANK
			var next := rod_at.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t)
			_stretch(_rods[i][k], last, next, true, thick(lerpf(0.008, 0.002, float(k) / BLANK), away))
			last = next
		_stretch(_rods[i][BLANK], rod_at - dir * BUTT_M, rod_at + dir * FORE_M)
		var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.99 else Vector3.LEFT
		var under := side.cross(dir).normalized()                 # up from the rod
		var reel := rod_at + under * REEL.y + dir * REEL.z
		(_rods[i][BLANK + 1] as MeshInstance3D).transform = Transform3D(Basis(under.cross(dir), dir, -under), reel)
		# The body: leaning back against a fish, turning with the cast,
		# looking at the water, at the hook, or about.
		var person := _people[i].get_node("Figure") as Person3D
		var wander := sin(time * 0.31 + i * 2.7) * sin(time * 0.17 + i * 1.3)
		var slump := float(p.get("slump", 0.0))
		var watch := float(p.get("watch", 0.0))
		var gaze := Vector2(wander * (0.25 + 0.6 * rest) * (1.0 - absf(watch)) + watch * 1.1 - _people[i].rotation.y * absf(watch), 0.10 + 0.42 * bait * (1.0 - walk) - 0.1 * absf(swing) + 0.5 * slump)
		person.pose_body(0.05 - (0.12 + 0.22 * strong) * work + (0.16 + 0.18 * strong) * yank + 0.12 * slump + 0.05 * bait - 0.10 * maxf(swing, 0.0) + 0.14 * maxf(-swing, 0.0),
			-0.42 * maxf(swing, 0.0) + 0.05 * wander, gaze, sin(time * (1.5 + 1.5 * work) + i))
		person.pose_steps(float(p.get("at", 0.0)) * STEPS_PER_M, walk, maxf(work, yank) * strong)
		var crank := time * 9.0 * signf(maxf(float(p.get("wind", 0.0)) - 0.2, 0.0))
		var knob := reel - side * REEL.x * 1.6 + (dir * cos(crank) + under * sin(crank)) * 0.05
		var left := knob.lerp(rod_at + dir * FORE_M * 0.9, maxf(bait, yank)).lerp(rod_at - dir * (BUTT_M - 0.06), absf(swing))
		# Baiting: the left hand works at the hook, which hangs before the chest.
		left = left.lerp(Vector3(0.10 + 0.02 * sin(time * 5.0 + i), 1.16, 0.34), bait * (1.0 - walk))
		if float(p.get("in_hand", 0.0)) > 0.0:
			left = left.lerp(UNHOOK_AT, bait)
		left = left.lerp(Person3D.hang("L"), walk)
		var forward := Vector3(0.0, 0.1, 1.0)
		person.pose_hand("R", right.lerp(Person3D.hang("R"), rest), dir.lerp(forward, rest))
		person.pose_hand("L", left.lerp(Person3D.hang("L"), rest), dir.lerp(forward, maxf(rest, bait * 0.7)))
		_people[i].rotation.z = sin(time * 0.7 + i * 1.9) * 0.006 + shake * 0.8
		var bucket := _people[i].get_node_or_null("Bucket") as Node3D
		if bucket:   # carried along in the left hand
			bucket.position = BUCKET_AT.lerp(Person3D.hang("L") + Vector3(0.04, -0.34, 0.0), walk)
		_pose_catch(i, p, time)


## Loads what the neighbours catch before it is needed, so that the first
## fish does not stop the picture.
func stock(ids: Array) -> void:
	for fish: Fish3D in _catches:
		for id: String in ids:
			fish.set_species(id)


## Neighbour i's fish: up out of the water below the rod tip, then in the
## hand that takes it off the hook. Hidden the rest of the time.
func _pose_catch(i: int, p: Dictionary, time: float) -> void:
	var fish := _catches[i]
	var held := float(p.get("in_hand", 0.0))
	var lifting := int(p.get("state", 0)) == NeighborAnglers.S.LIFT
	var leap := float(p.get("leap", 0.0))
	if String(p.get("species", "")) == "" or (held <= 0.0 and not lifting and leap <= 0.0):
		fish.hide_fish()
		return
	fish.set_species(String(p["species"]))
	var long := float(p["length_m"])
	var mouth := UNHOOK_AT
	var spine := PackedVector3Array()
	var line := NeighborAnglers.line_at(p) if lifting or leap > 0.0 else Vector2.ZERO
	var under := lure_water(i, line.x, line.y)
	var water := (transform * _people[i].transform).affine_inverse() * Vector3(under.x, 0.0, -under.y)
	if leap > 0.0:
		# Out of the water in a bow, shaking its head, larger the farther out (as the player's own fish).
		long *= Splash3D.scale_at(line.x) * 1.5
		var v := 1.0 - leap / NeighborAnglers.LEAP_S
		var way := signf(float(p["swerve"]))
		mouth = water + Vector3((v - 0.5) * 1.6 * way, 4.0 * v * (1.0 - v) * (0.7 + 0.6 * float(p["strong"])), 0.0)
		var nose := Vector3(way, 1.6 - 3.2 * v, 0.0).normalized()
		for k in 6:
			var s := k / 5.0
			spine.append(mouth - nose * s * long + Vector3(0.0, 0.0, sin(time * 26.0 - s * 3.0) * 0.28 * s * long))
		fish.show_along(spine, Vector3(0.0, 1.0, 0.0), long, 0.25)
		fish.set_meta("mouth", mouth)
		return
	# It comes in bouts: thrashing, then hanging still for a moment.
	var flap := _flaps[i]
	flap.step(clampf(time - float(fish.get_meta("at", time)), 0.0, 0.1), sin(time * 4.3 + i * 1.7) > 0.0, false, 0.0 if lifting else 0.5)
	fish.set_meta("at", time)
	if lifting:
		var u := smoothstep(0.0, NeighborAnglers.LIFT_S, float(p["t"]))
		mouth = water.lerp(_tips[i] + Vector3(0.0, -1.3, 0.0), minf(u * 1.6, 1.0)).lerp(mouth, smoothstep(0.55, 1.0, u))
		mouth += Vector3(sin(time * 5.2 + i), 2.0 * flap.hop, 0.4 * sin(time * 3.9)) * 0.22 * sin(u * PI)   # swinging
	else:
		mouth += Vector3(0.02 * flap.front, flap.hop, 0.0)
	# It hangs by the mouth and throws itself about, less in the hand (FishFlap).
	var down := Vector3.DOWN.rotated(Vector3.BACK, 0.3 * flap.front)
	var back := Vector3.BACK.rotated(Vector3.UP, flap.turn)
	fish.show_along(flap.spine(mouth, down, back, long), flap.back(down, back), long, 0.25)
	fish.set_meta("mouth", mouth)


## Where the mouth of neighbour i's fish is, in water metres like tip_water;
## INF when no fish is up.
func fish_water(i: int) -> Vector3:
	var fish := _catches[i]
	if not fish.visible:
		return Vector3.INF
	var g: Vector3 = transform * _people[i].transform * fish.get_meta("mouth")
	return Vector3(g.x, g.y, -g.z)


## Rod tip of neighbour i in water metres: Vector3(x right, height, z out).
func tip_water(i: int) -> Vector3:
	var g: Vector3 = _people[i].transform * _tips[i]
	g = transform * g
	return Vector3(g.x, g.y, -g.z)


## Where neighbour i's lure is on the water: cast_m out from the edge, side
## (-1..1) along it. Vector2(x right, z out).
func lure_water(i: int, cast_m: float, side: float) -> Vector2:
	var t := tip_water(i)
	return Vector2(t.x, t.z) + NORMAL * cast_m * 0.85 + ALONG * side * cast_m


## The cast that puts neighbour i's lure at a point on the water, the inverse
## of lure_water: Vector2(cast_m, side).
func aim_for(i: int, at: Vector2) -> Vector2:
	var t := tip_water(i)
	var to := at - Vector2(t.x, t.z)
	var cast_m := maxf(to.dot(NORMAL) / 0.85, 0.1)
	return Vector2(cast_m, to.dot(ALONG) / cast_m)


# ------------------------------------------------------------------ building

func _build_lamps(steel: StandardMaterial3D) -> void:
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.95, 0.93, 0.85)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.82, 0.52)
	var x := lamp_first
	while x - lamp_step > -RIGHT_M and lamp_first < length:
		x -= lamp_step
	var n := 0
	while x < length - 10.0:
		var pole := CylinderMesh.new()
		pole.top_radius = 0.045
		pole.bottom_radius = 0.085
		pole.height = lamp_height
		pole.radial_segments = 10
		_mesh(pole, steel).position = Vector3(x, lamp_height * 0.5, -0.3)
		_box(Vector3(1.5, 0.05, 0.05), Vector3(x, lamp_height - 0.05, -0.3), steel)
		for sgn: float in [-1.0, 1.0]:
			var globe := SphereMesh.new()
			globe.radius = 0.15
			globe.height = 0.3
			globe.radial_segments = 12
			globe.rings = 6
			_mesh(globe, _lamp_mat).position = Vector3(x + sgn * 0.75, lamp_height - 0.22, -0.3)
		if x > 0.0 and n < 2:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.8, 0.52)
			light.omni_range = 17.0
			light.omni_attenuation = 1.4
			light.position = Vector3(x, lamp_height - 0.4, -0.3)
			add_child(light)
			_lights.append(light)
			n += 1
		x += lamp_step
	# The lamp behind the angler: lights the hands, the rod and the near rail.
	var near := OmniLight3D.new()
	near.light_color = Color(1.0, 0.8, 0.52)
	near.omni_range = 9.0
	near.omni_attenuation = 1.2
	near.position = near_at
	add_child(near)
	_lights.append(near)


func _build_person(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + i
	var person := Node3D.new()
	person.position = Vector3(people_at[i] if i < people_at.size() else -people_at[i - people_at.size()], 0.0, -stand_back - 0.08 * rng.randf())
	person.rotation.y = rng.randf_range(-0.25, 0.25)
	var tall := rng.randf_range(0.97, 1.03)
	person.scale = Vector3.ONE * tall
	add_child(person)
	_people.append(person)
	_figures.append(-1)
	_dress(i, i % FIGURES.size())
	if i % 2 == 0:
		# A bucket for the catch at the feet.
		var bucket := CylinderMesh.new()
		bucket.top_radius = 0.15
		bucket.bottom_radius = 0.12
		bucket.height = 0.28
		bucket.radial_segments = 12
		var b := MeshInstance3D.new()
		b.mesh = bucket
		b.material_override = _material(Color(0.75, 0.78, 0.8) if i == 0 else Color(0.2, 0.35, 0.6), 0.0, 0.5, 0.0)
		b.name = "Bucket"
		b.position = BUCKET_AT
		person.add_child(b)
	var rod_mat := _material(Color(0.05, 0.05, 0.06), 0.3, 0.3, 0.0)
	var grip_mat := _material(Color(0.13, 0.12, 0.12), 0.0, 0.85, 0.0)
	var parts: Array = []
	var sizes: Array = []
	for k in BLANK:
		sizes.append([lerpf(0.008, 0.002, float(k) / BLANK), lerpf(0.008, 0.002, float(k + 1) / BLANK), rod_mat])
	sizes.append([0.015, 0.012, grip_mat])
	for r: Array in sizes:
		var seg := CylinderMesh.new()
		seg.bottom_radius = r[0]
		seg.top_radius = r[1]
		seg.height = 1.0
		seg.radial_segments = 6
		seg.rings = 1
		parts.append(_piece(person, seg, r[2]))
	# A fixed-spool reel, seen from metres away: the spool under the rod.
	var spool := CapsuleMesh.new()
	spool.radius = 0.028
	spool.height = 0.10
	spool.radial_segments = 10
	spool.rings = 3
	var reel := _piece(person, spool, _material(Color(0.45, 0.47, 0.5), 0.5, 0.4, 0.0))
	parts.append(reel)
	for part: MeshInstance3D in parts:
		part.layers |= WaterView.MIRROR_LAYER
	_rods.append(parts)
	_tips.append(HANDS + ROD_DIR.normalized() * ROD_LEN)
	var fish := Fish3D.new()
	fish.layers |= WaterView.MIRROR_LAYER
	person.add_child(fish)
	_catches.append(fish)
	_flaps.append(FishFlap.new(0.3, 0.6, _flaps.size() + 1))
	if rail_h <= 0.0:
		# The rod holder beside the feet, where the rod stands at rest.
		var tube := CylinderMesh.new()
		tube.top_radius = 0.022
		tube.bottom_radius = 0.016
		tube.height = 0.75
		tube.radial_segments = 8
		var holder := _piece(person, tube, _material(Color(0.55, 0.57, 0.6), 0.6, 0.4, 0.0))
		var up := Vector3(0.05, 0.83, 0.55).normalized()
		holder.transform = Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)).orthonormalized(), Vector3(0.40, 0.31, 0.22))


func _piece(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## How many times thicker a round thing of this radius is drawn so far away:
## thinner than a pixel it came out as a row of dashes (2027-01-01).
static func thick(radius: float, dist: float) -> float:
	return maxf(1.0, LEAST_ANGLE * dist / (2.0 * radius))


## Puts a unit-height mesh (its Y axis) between two points; scale_len stretches it.
func _stretch(mi: MeshInstance3D, from: Vector3, to: Vector3, scale_len: bool = true, wide: float = 1.0) -> void:
	var d := to - from
	var len := maxf(d.length(), 0.001)
	var y := d / len
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x * wide, y * (len if scale_len else 1.0), z * wide), (from + to) * 0.5)


func _box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := _mesh(m, mat)
	mi.position = at
	return mi


func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	add_child(mi)
	return mi


## A lit material from a texture set in ASSET_DIR (albedo times tint, normal,
## roughness), projected on the shape from three sides in world space so it
## needs no UVs; tile_m is how many metres one repeat covers. Without the
## files the grain material stands in, so a missing asset shows as plain
## shapes and not as an error.
static func pbr_material(asset: String, tint: Color, tile_m: float, metallic: float = 0.0) -> StandardMaterial3D:
	var dir := "%s/%s" % [ASSET_DIR, asset]
	if not ResourceLoader.exists("%s/diff.webp" % dir):
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = tint * 0.6
		fallback.roughness = 0.8
		return fallback
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("%s/diff.webp" % dir)
	mat.albedo_color = tint
	mat.normal_enabled = true
	mat.normal_texture = load("%s/nor.webp" % dir)
	mat.roughness = 1.0
	mat.roughness_texture = load("%s/rough.webp" % dir)
	mat.metallic = metallic
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / tile_m
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


## A lit material with the shared grain as wear; tile sets how fine it is (0: none).
func _material(colour: Color, metallic: float, roughness: float, tile: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.metallic = metallic
	mat.roughness = roughness
	if tile > 0.0:
		mat.albedo_texture = SeaMaps.grain()
		mat.albedo_color = colour * 1.5
		mat.normal_enabled = true
		mat.normal_texture = SeaMaps.grain_normal()
		mat.normal_scale = 0.5
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * tile
	return mat
