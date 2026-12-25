class_name CloseShot
extends Node3D
## The camera goes to the fish (2026-12-23): when a fish comes out of the
## water the view leaves the angler's eye, meets it at the surface, rides up
## with it to the rail, swings over with it, and kneels down where it lies on
## a wet cloth to be unhooked by the angler's own hands. All of it happens in
## the fishing scene itself, in its light, instead of on a drawn screen.
## LandingView and UnhookView hold the state and the 2D that lies over it
## (the line, drops, the ruler, words); this only places the camera, the fish
## and the hands. Visual only: no rule is decided here.

enum { NONE, LANDING, UNHOOK }

const IN_S := 0.7            ## from the angler's eye to the fish
const OUT_S := 0.55          ## and back
const FISH_SCALE := 1.25     ## a little larger than life, to read on a phone
const ZOOM := 0.8            ## the close shot's field of view, as a share of WaterView.FOV
const FILL := Color(0.80, 0.90, 1.0)   ## the soft light by the camera: a silver fish stays silver in a red dawn
const FILL_ENERGY := 0.55
const FILL_RANGE_M := 2.6
const UNIT_M := 0.0021       ## a hand's part unit in metres
const CLOTH := Color(0.17, 0.27, 0.29)
const HEM := Color(0.40, 0.52, 0.53)
const STEEL := Color(0.80, 0.82, 0.85)

var water: WaterView
var fish := Fish3D.new()
var shot := NONE
var share := 0.0             ## how far the camera has gone from the eye to the shot
var mouth := Vector3.ZERO    ## of the fish, for the line
var tail := Vector3.ZERO
var pull := Vector3.UP       ## the way the line leaves the mouth
var hook_eye := Vector3.ZERO
var ring := Vector4.ZERO     ## the fish stirring the surface (WaterView.set_rings)
var _raise := 0.0            ## the standing place lifted to the landing's height
var _cam := Transform3D.IDENTITY
var _zoom := ZOOM
var _over_from := Transform3D.IDENTITY   ## the camera when the swing over began, from the fish
var _length := 0.3
var _rules: Unhook           ## the unhooking being shown
var _set: Node3D             ## the cloth, the hands, the hook and the tool
var _cloth: MeshInstance3D
var _hand_l: Hand3D
var _hand_r: Hand3D
var _arm_l: MeshInstance3D
var _arm_r: MeshInstance3D
var _hook: MeshInstance3D
var _pliers: MeshInstance3D
var _grip := 0.0             ## the left hand: 0 away, 1 on the fish
var _tool := 0.0             ## the right hand: 0 away, 1 at the hook
var _fill: OmniLight3D
var _net: Node3D             ## the drop net under a named big fish
var _warm := 0               ## frames left of the first, hidden drawing (warm)
var _grip_for := -1.0
var _grip_xf := Transform3D.IDENTITY


func _init(p_water: WaterView = null) -> void:
	water = p_water
	add_child(fish)


func is_on() -> bool:
	return share > 0.0 or shot != NONE


## Draws the fish, the hands and the tools once, tiny and under the sea, so
## their meshes and shaders are ready and the first landing does not stutter.
func warm() -> void:
	if _set == null:
		_build_set()
	fish.set_species("istavrit")
	var at := Vector3(0.0, -1.5, -30.0)
	fish.show_along(PackedVector3Array([at, at + Vector3(0.005, 0.0, 0.0), at + Vector3(0.01, 0.0, 0.0)]), Vector3.UP, 0.01)
	for part: Node3D in _set.get_children():
		part.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), at)
		part.visible = true
	_set.visible = true
	_light_from(at + Vector3(0.0, 0.3, 0.3), 1.0)
	_warm = 3


## The view goes back to the angler's eye.
func release() -> void:
	shot = NONE
	ring = Vector4.ZERO
	if _set != null:
		_set.visible = false
	if _net != null:
		_net.visible = false


func set_fish(species_id: String, length_cm: float) -> void:
	fish.set_species(species_id)
	_length = length_cm / 100.0 * FISH_SCALE
	_grip_for = -1.0


## Moves the camera; called once a frame after the shot was posed.
func step(delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			fish.hide_fish()
			_set.visible = false
			_light_from(Vector3.ZERO, 0.0)
		return
	if shot != NONE:
		share = minf(share + delta / IN_S, 1.0)
	else:
		share = maxf(share - delta / OUT_S, 0.0)
		_raise = 0.0
		if share < 0.6:
			fish.hide_fish()
	if water == null:
		return
	var k := smoothstep(0.0, 1.0, share)
	var eye := Transform3D(Basis(Vector3.UP, WaterView.view_yaw), Vector3(0.0, WaterView.eye_height(), 0.0))
	_light_from(_cam * Vector3(-0.35, 0.30, 0.05), k)
	water.set_shot(eye.interpolate_with(_cam, k) if share > 0.0 else eye, lerpf(1.0, _zoom, k), k, _raise)


func _light_from(at: Vector3, share_of: float) -> void:
	if _fill == null:
		_fill = OmniLight3D.new()
		_fill.light_color = FILL
		_fill.omni_range = FILL_RANGE_M
		_fill.light_specular = 0.6
		add_child(_fill)
	_fill.visible = share_of > 0.0
	# None at noon, when the sun does it all.
	_fill.light_energy = FILL_ENERGY * share_of * (1.0 - smoothstep(0.55, 0.95, water._light if water != null else 0.0))
	_fill.position = at


static func look(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, from).looking_at(at, Vector3.UP)


# ----------------------------------------------------------------- the landing

## v: the landing's state. Called every frame while it is shown.
func pose_landing(v: LandingView) -> void:
	shot = LANDING
	_zoom = ZOOM
	if _set != null:
		_set.visible = false
	var stage: Stage3D = water.stage if water != null else null
	var edge := stage.edge_z if stage != null else 0.8
	if v.beach:
		_pose_on_sand(v, stage as Beach3D)
	else:
		_pose_hanging(v, stage, edge)
	if v.end() == "over":
		_pose_over(v)
	_pose_net(v)


## The drop net a neighbour lowers for a big fish: its ring round the fish's
## tail, the bag under it and three cords to one rope up the wall. It goes
## with the fish over the rail and stays down if the fish falls off.
func _pose_net(v: LandingView) -> void:
	if _net == null:
		if not v.net:
			return
		_net = DropNet.new()
		add_child(_net)
	_net.visible = v.net and not v.beach and (v.end() != "over" or v.end_t() < LandingView.OVER_S * 0.6)
	if not _net.visible or v.end() == "fall":
		return
	var up := (mouth - tail).normalized()
	var at := mouth.lerp(tail, 0.62)
	_net.transform = Transform3D(Basis(Quaternion(Vector3.UP, up.lerp(Vector3.UP, 0.6).normalized())).scaled(Vector3.ONE * _length), at)


## Hung from the line, turning on it, kicking an S down its body.
func _pose_hanging(v: LandingView, stage: Stage3D, edge: float) -> void:
	var dist := clampf(_length / (WaterView.FOV * ZOOM * 0.50), 0.5, 2.3)
	var top := v.height_m + 0.35
	var y := lerpf(_length * 0.72, maxf(top, _length + 0.4), v.lift)
	var foot := stage.foot if stage != null else Vector2(0.05, 0.35)
	var z := -(edge + foot.y + dist)
	mouth = Vector3(foot.x + sin(v.swing) * 0.30, y + 0.02 * sin(v.clock() * 2.1), z)
	var tilt := v.swing * 0.55
	var spin := 0.3 + 0.45 * sin(v.clock() * 0.9) + v.swing * 0.8
	if v.end() == "fall":
		var t := v.end_t()
		mouth.y -= 4.9 * t * t
		tilt += t * 4.0
	var down := Vector3(sin(tilt), -cos(tilt), 0.0)
	var back := Vector3(-cos(spin), 0.0, sin(spin))
	var bend := ((0.30 + 0.45 * v.thrash) if v.kicking else 0.07) * sin(v.clock() * (13.0 if v.kicking else 2.6))
	_show(down, back, bend, v.kicking, 0.28 + (0.18 * absf(sin(v.clock() * 9.0)) if v.kicking else 0.0))
	if v.end() == "fall" and mouth.y < -0.05:
		fish.hide_fish()
	pull = Vector3(-v.swing * 0.25, 1.0, 0.12).normalized()
	var low := maxf(1.0 - v.lift * 5.0, 0.0)
	ring = Vector4(mouth.x, mouth.z, 0.15 + fmod(v.clock() * 0.5, 0.7), low * 0.8)
	var standing := Stage3D.DECK_Y + WaterView.drop + (stage.rail_h if stage != null else 0.0)
	_raise = maxf(v.height_m - standing, 0.0) * smoothstep(0.0, 0.7, v.lift)
	var centre := Vector3(foot.x, maxf(mouth.y, _length * 0.6) - _length * 0.42, z)
	_cam = look(centre + Vector3(-0.10 * dist, maxf(0.24 * dist, 0.62 - centre.y), dist), centre + Vector3(0.0, 0.05 * dist, 0.0))


## Drawn head first up the wet sand, flapping on its side.
func _pose_on_sand(v: LandingView, beach: Beach3D) -> void:
	var from := beach.waterline_z() - 0.1 if beach != null else 5.0
	var out := lerpf(from, 1.7, v.lift)
	if v.end() == "fall":
		out = lerpf(out, from + 1.0, smoothstep(0.0, 1.0, v.end_t() / LandingView.FALL_S))
	var slope := Beach3D.SLOPE
	var ground := func(at: float) -> Vector3:
		var p := Vector3(0.0, -slope * at, at)
		return beach.transform * p if beach != null else Vector3(p.x, 0.6 + p.y, -p.z)
	var wide := _length * _half_width(0.3)
	mouth = ground.call(out) + Vector3(sin(v.clock() * 0.8) * 0.05, wide * 1.05, 0.0)
	var away := ((ground.call(out + 1.0) as Vector3) - (ground.call(out) as Vector3)).normalized()
	var yaw := 0.25 * sin(v.clock() * 1.3) + (0.35 * sin(v.clock() * 9.0) if v.kicking else 0.0)
	away = away.rotated(Vector3.UP, yaw)
	var bend := absf((0.32 + 0.45 * v.thrash) * sin(v.clock() * 11.0)) if v.kicking else 0.03
	_show(away, Vector3(-1.0, -0.35, 0.0).rotated(Vector3.UP, yaw), bend, v.kicking, 0.3)
	pull = Vector3(0.05, 0.35, 1.0).normalized()
	ring = Vector4.ZERO
	_raise = 0.0
	var dist := clampf(_length / (WaterView.FOV * ZOOM * 0.52), 0.75, 2.0)
	var centre := mouth + away * _length * 0.45
	_cam = look(centre + Vector3(-0.42, 0.72, 0.62) * dist, centre + Vector3(0.05, 0.06, -0.1) * dist)


## Over the rail in an arc and down to where it will be unhooked: it keeps
## its height until it is past the edge. The camera swings along with it.
func _pose_over(v: LandingView) -> void:
	var o := clampf(v.end_t() / LandingView.OVER_S, 0.0, 1.0)
	var from := mouth
	var centre := mouth.lerp(tail, 0.45)
	if o <= 0.05:
		_over_from = Transform3D(_cam.basis, _cam.origin - centre)
	var turn := smoothstep(0.25, 1.0, o)
	var leaving := (tail - mouth).normalized()
	_raise *= 1.0 - smoothstep(0.3, 1.0, o)
	var rest := _ground(_raise).origin
	var lying := rest + _lying()
	var past := smoothstep(0.0, 0.75, o)
	mouth = Vector3(lerpf(from.x, lying.x, past), lerpf(from.y, lying.y, smoothstep(0.45, 1.0, o)) + (0.55 if v.beach else 0.3) * sin(PI * o), lerpf(from.z, lying.z, past))
	var along := leaving.slerp(Vector3.LEFT, turn)
	_show(along, Vector3(-1.0, 0.0, 0.3).lerp(Vector3.FORWARD, turn), 0.3 * sin(v.clock() * 12.0) * (1.0 - o), true, 0.3)
	centre = mouth.lerp(tail, 0.45)
	var to := _kneeling(rest)
	var off := _over_from.origin.lerp(to.origin - (lying + Vector3.LEFT * _length * 0.45), turn)
	_cam = Transform3D(Basis(_over_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), turn)), centre + off)
	ring = Vector4.ZERO


# --------------------------------------------------------------- the unhooking

## Where the fish is laid down, in the scene, square to the ground.
func _ground(raise: float) -> Transform3D:
	if water == null or water.stage == null:
		return Transform3D(Basis.IDENTITY, Vector3(0.0, Stage3D.DECK_Y + WaterView.drop + raise, -0.3))
	return Transform3D(water.stage.transform.basis, Vector3(0.0, Stage3D.DECK_Y + WaterView.drop + raise, -water.stage.edge_z)) * water.stage.landing_spot()


## The mouth of the fish on its side, from there; room is left at its head
## for the right hand.
func _lying() -> Vector3:
	return Vector3(_length * 0.36, _length * _half_width(0.3) * 1.02 + 0.010, 0.0)


func _kneeling(rest: Vector3) -> Transform3D:
	var dist := clampf(_length / 0.74, 0.36, 1.0)
	return look(rest + Vector3(0.0, 0.88, 0.56) * dist, rest + Vector3(0.0, 0.02, 0.05) * dist)


## v: the unhooking's state, every frame while it is open.
func pose_unhook(v: UnhookView, delta: float) -> void:
	shot = UNHOOK
	_raise = 0.0
	_zoom = ZOOM
	if _set == null:
		_build_set()
	_set.visible = true
	var rules := v.unhook
	if rules != _rules:
		_rules = rules
		_grip = 0.0
		_tool = 0.0
	var held := rules.stage != Unhook.STAGE_GRIP
	var kick := rules.kicking and not rules.is_done()
	_grip = move_toward(_grip, 1.0 if held else 0.0, delta * 4.5)
	var ground := _ground(0.0)
	var rest := ground.origin
	_cam = _kneeling(rest)
	_cloth.transform = Transform3D(ground.basis * Basis(Vector3.UP, 0.10) * Basis.from_scale(Vector3(_length * 1.55, 1.0, _length * 0.85)), rest + Vector3(-_length * 0.1, 0.004, 0.0))
	# The fish on its side, head to the right; loose, it hops as it kicks.
	var hard := (0.35 + 0.5 * v.thrash) * (0.35 if held else 1.0)
	var beat := sin(v.clock() * 14.0)
	var hop := absf(beat) * 0.028 * hard if kick and not held else 0.0
	mouth = rest + _lying() + Vector3(0.0, hop, 0.0)
	var slew := 0.10 * beat * hard if kick else 0.0
	_show(Vector3.LEFT.rotated(Vector3.UP, slew), Vector3.FORWARD, absf(beat) * hard * 0.75 if kick else 0.015 + 0.012 * sin(v.clock() * 2.2), kick,
			0.24 + 0.10 * sin(v.clock() * 3.1) + (0.30 if rules.site != "lip" else 0.0))
	_pose_hook(v)
	_pose_grip(v, kick)
	_pose_tool(v, delta)


## The left hand closed on the fish behind its head: the palm over the
## flank, the fingers round the back, the thumb by the gill cover.
func _pose_grip(v: UnhookView, kick: bool) -> void:
	var u := 0.58 if fish.model.is_squid() else 0.37
	var at := mouth.lerp(tail, u)
	var tall := _half_height(u) * _length / UNIT_M
	var thick := _half_width(u) * _length / UNIT_M
	var r := clampf(lerpf(thick, tall, 0.55), 4.0, 46.0)
	if absf(r - _grip_for) > 0.5:
		_grip_for = r
		var lean := 0.32
		var across := Vector3(cos(lean), sin(lean), 0.0)
		var hold := Vector3(4.0, 40.0, -(7.0 + r))
		_grip_xf = Hand3D.place(hold, across, Vector3.BACK, Vector3(0.0, thick - r, 0.0) * UNIT_M, Vector3.RIGHT, Vector3(0.0, 1.0, 0.30))
		for c in 4:
			_hand_l.pose_angles(c, _hand_l.grip_angles(c, hold, across, r))
		_hand_l.pose_angles(Hand3D.THUMB_ID, Vector4(0.25, 0.55, 0.25, 0.35))
	var near := maxf(smoothstep(0.0, 1.0, _grip), 0.82 * sin(PI * v.reach()))
	var away := Vector3(-0.16, 0.10, 0.34) * (1.0 - near)
	var shake := Vector3(sin(v.clock() * 31.0), 0.0, cos(v.clock() * 27.0)) * (0.0022 if kick else 0.0004)
	_hand_l.transform = Transform3D(_grip_xf.basis.scaled(Vector3.ONE * UNIT_M), at + away + shake + _grip_offset())
	_hand_l.visible = near > 0.01
	_arm_l.visible = _hand_l.visible
	var wrist := _hand_l.transform.origin
	Rig3D.place_arm(_arm_l, wrist, wrist + Vector3(-0.13, 0.13, 0.30))


## _grip_xf was worked out in hand units round a target in metres.
func _grip_offset() -> Vector3:
	var hold := Vector3(4.0, 40.0, -(7.0 + _grip_for))
	var thick := _half_width(0.58 if fish.model.is_squid() else 0.37) * _length
	return Vector3(0.0, thick - _grip_for * UNIT_M, 0.0) - _grip_xf.basis * hold * UNIT_M


## The hook where it sits: through the lip, back in the mouth, or swallowed
## with only the line to see. Out, it leaves along the line with the tool.
func _pose_hook(v: UnhookView) -> void:
	pull = Vector3(0.62, 0.55, -0.55).normalized()
	var size := clampf(_length * 0.085, 0.014, 0.030)
	var deep := {"lip": 0.10, "mouth": -0.35}.get(v.unhook.site, -1.0) as float
	var gone := v.hook_gone()
	var at := mouth + pull * size * deep
	at += pull * 0.30 * gone * gone
	_hook.visible = v.unhook.site != "deep"
	var side := pull.cross(Vector3.UP).normalized()
	_hook.transform = Transform3D(Basis(side.cross(pull).normalized(), pull, side).scaled(Vector3.ONE * size), at)
	hook_eye = at + pull * size if _hook.visible else mouth - pull * 0.004


## The right hand comes in for the hook, with the pliers or bare, and draws
## it out along the line.
func _pose_tool(v: UnhookView, delta: float) -> void:
	_tool = move_toward(_tool, 1.0 if v.tool() != "" else 0.0, delta * (6.0 if v.tool() != "" else 3.0))
	var on := _tool > 0.01
	_hand_r.visible = on
	_arm_r.visible = on
	_pliers.visible = on and v.tool() != "fingers"
	if not on:
		return
	var near := smoothstep(0.0, 1.0, _tool)
	var at := hook_eye + Vector3(0.20, 0.10, 0.26) * (1.0 - near)
	var jaws := Vector3(-0.52, -0.50, -0.70).normalized()     # from the hand to the hook
	if _pliers.visible:
		var x := jaws.cross(Vector3.UP).normalized()
		_pliers.transform = Transform3D(Basis(x, -jaws, x.cross(-jaws)), at)
		var hold := Vector3(0.0, 42.5, -14.0)
		var to_index := Vector3(-cos(0.6), sin(0.6), 0.0)
		var xf := Hand3D.place(hold, to_index, Vector3.BACK, Vector3.ZERO, jaws, Vector3(0.25, 1.0, 0.35))
		for c in 4:
			_hand_r.pose_angles(c, _hand_r.grip_angles(c, hold, to_index, 7.0))
		_hand_r.pose_angles(Hand3D.THUMB_ID, Vector4(0.1, 0.5, 0.5, 0.4))
		_hand_r.transform = Transform3D(xf.basis.scaled(Vector3.ONE * UNIT_M), at - jaws * 0.115 - xf.basis * hold * UNIT_M)
	else:
		# Finger and thumb: the pinch in the hand's own space, put on the hook.
		var pinch := Vector3(-11.0, 66.0, -24.0)
		var xf := Hand3D.place(pinch, Vector3(0.0, 1.0, 0.0), Vector3.BACK, Vector3.ZERO, jaws, Vector3(0.1, 1.0, 0.45))
		_hand_r.pose_points(Hand3D.INDEX, _hand_r.reach_points(Hand3D.INDEX, pinch, Vector3.BACK, 0.5))
		_hand_r.pose_points(Hand3D.THUMB_ID, _hand_r.reach_points(Hand3D.THUMB_ID, pinch, Vector3.LEFT, 0.2))
		for c in [Hand3D.MIDDLE, Hand3D.RING, Hand3D.LITTLE]:
			_hand_r.pose_angles(c, Vector4(0.0, 0.75 + 0.12 * c, 1.1, 0.75))
		_hand_r.transform = Transform3D(xf.basis.scaled(Vector3.ONE * UNIT_M), at - xf.basis * pinch * UNIT_M)
	var wrist := _hand_r.transform.origin
	Rig3D.place_arm(_arm_r, wrist, wrist + Vector3(0.20, 0.14, 0.24))


# ---------------------------------------------------------------------- pieces

## The fish from `mouth` along a direction, bent sideways like a kick.
func _show(along: Vector3, back: Vector3, bend: float, kicking: bool, gape: float) -> void:
	var up := back.slide(along).normalized()
	var side := along.cross(up)
	var pts := PackedVector3Array()
	for i in 13:
		var u := float(i) / 12.0
		var off := bend * (u * u - (0.55 * sin(PI * u) * (1.0 - u) if kicking else 0.0)) * _length * 0.42
		pts.append(mouth + along * u * _length * (1.0 - 0.10 * absf(bend) * u) + side * off)
	tail = pts[12]
	fish.show_along(pts, up, _length, gape)


func _half_width(u: float) -> float:
	return 0.065 if fish.model == null or fish.model.is_squid() else fish.model.half_width(u / fish.model.body)


func _half_height(u: float) -> float:
	if fish.model == null or fish.model.is_squid():
		return 0.068
	return (fish.model.half_height(u / fish.model.body, 1.0) + fish.model.half_height(u / fish.model.body, -1.0)) * 0.5


func _build_set() -> void:
	_set = Node3D.new()
	add_child(_set)
	_cloth = _part(cloth_mesh(), _cloth_material())
	var skin := Rig3D.skin_material()
	var sleeve := Rig3D.sleeve_material()
	_hand_l = Hand3D.new(-1, skin)
	_hand_r = Hand3D.new(1, skin)
	_set.add_child(_hand_l)
	_set.add_child(_hand_r)
	_arm_l = _part(ArrayMesh.new(), sleeve)
	_arm_r = _part(ArrayMesh.new(), sleeve)
	for arm: MeshInstance3D in [_arm_l, _arm_r]:
		Rig3D.shape_arm(arm, 15.0 * UNIT_M, 25.0 * UNIT_M, false)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = STEEL
	steel.metallic = 0.75
	steel.roughness = 0.28
	_hook = _part(hook_mesh(), steel)
	var tool_mat := StandardMaterial3D.new()
	tool_mat.vertex_color_use_as_albedo = true
	tool_mat.vertex_color_is_srgb = true
	tool_mat.metallic = 0.35
	tool_mat.roughness = 0.42
	_pliers = _part(pliers_mesh(), tool_mat)


func _part(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.extra_cull_margin = 1.0
	_set.add_child(mi)
	return mi


## A wet cloth, one unit wide, with soft folds and a paler hem (the skin's
## slime keeps better on it than on dry stone).
static func cloth_mesh() -> ArrayMesh:
	const N := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in N + 1:
		for i in N + 1:
			var u := float(i) / N
			var v := float(j) / N
			var wave := 0.0045 * sin(u * 11.0 + v * 4.0) + 0.0035 * sin(v * 17.0 - u * 6.0)
			var frame := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			var x := u - 0.5 + 0.012 * sin(v * 9.0)
			var z := v - 0.5 + 0.015 * sin(u * 7.0)
			st.set_uv(Vector2(u, v))
			st.set_color(HEM if frame > 0.05 and frame < 0.08 else CLOTH)
			st.add_vertex(Vector3(x, 0.006 + wave * smoothstep(0.0, 0.06, frame), z))
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			for k: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func _cloth_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.55
	mat.normal_enabled = true
	mat.normal_texture = SeaMaps.weave()
	mat.normal_scale = 0.3
	mat.uv1_scale = Vector3(36.0, 20.0, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## A hook one unit long: the eye at the top (+y), the shank, the bend and a
## barbed point.
static func hook_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	pts.append(Vector3(0.0, 0.92, 0.0))
	radii.append(0.045)
	for i in 13:
		var a := PI * i / 12.0
		pts.append(Vector3(0.26 - 0.26 * cos(a), 0.02 - 0.27 * sin(a), 0.0))
		radii.append(0.05)
	pts.append(Vector3(0.50, 0.22, 0.0))
	radii.append(0.038)
	pts.append(Vector3(0.47, 0.40, 0.0))
	radii.append(0.006)
	kit.tube(pts, radii, 8, PackedColorArray([Color.WHITE]))
	kit.tube(PackedVector3Array([Vector3(0.50, 0.24, 0.0), Vector3(0.42, 0.14, 0.0)]), PackedFloat32Array([0.03, 0.004]), 6, PackedColorArray([Color.WHITE]))
	var eye := PackedVector3Array()
	var eye_r := PackedFloat32Array()
	for i in 13:
		var a := TAU * i / 12.0
		eye.append(Vector3(0.075 * sin(a), 1.0 - 0.075 * cos(a), 0.0))
		eye_r.append(0.032)
	kit.tube(eye, eye_r, 6, PackedColorArray([Color.WHITE]), Vector3.BACK, 1.0, false, false)
	return kit.commit()


## Long-nosed pliers in metres: the jaws' tip at the origin, the handles
## going up +y.
static func pliers_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var metal := Color(0.62, 0.64, 0.67)
	var grip := Color(0.86, 0.38, 0.27)
	for s: float in [-1.0, 1.0]:
		kit.tube(PackedVector3Array([Vector3(0.0012 * s, 0.0, 0.0), Vector3(0.0035 * s, 0.025, 0.0), Vector3(0.0055 * s, 0.045, 0.0)]),
				PackedFloat32Array([0.0014, 0.0030, 0.0055]), 10, PackedColorArray([metal]), Vector3.BACK, 0.8)
		kit.tube(PackedVector3Array([Vector3(-0.003 * s, 0.050, 0.0), Vector3(-0.012 * s, 0.075, 0.0), Vector3(-0.0135 * s, 0.110, 0.0), Vector3(-0.009 * s, 0.150, 0.0)]),
				PackedFloat32Array([0.0045, 0.0058, 0.0062, 0.0055]), 10, PackedColorArray([grip]), Vector3.BACK, 0.85)
	kit.lathe(Vector3(0.0, 0.050, -0.006), Vector3.BACK, PackedVector2Array([Vector2(0.0, 0.006), Vector2(0.001, 0.008), Vector2(0.011, 0.008), Vector2(0.012, 0.006)]), 16, metal)
	return kit.commit()
