class_name Rig3D
extends Node3D
## The angler's own rod, reel, hands and forearms as lit 3D shapes (owner,
## 2026-11-16: graphics; 2026-12-19: "the hands and arms still do not look
## real or well made, nor do the rod and line"). AnglerRig and RodSpring own
## the motion in screen space; every frame this lifts their points to 3D at a
## depth that grows along the rod, so the shapes land exactly where the 2D
## rig was drawn (the line, drawn on the overlay, meets the rod tip; the rig
## is a child of the camera and its points are in camera space) while the
## sun, the lamps and the sky light them. Sizes are authored in the old
## screen pixels and scaled by depth.
##
## Since 2026-12-19 the reel hangs under the rod as a spinning reel does, its
## handle on the left; the right hand holds the reel seat with the reel's stem
## between its middle and ring fingers and the thumb along the top, the left
## hand turns the handle's knob. The shapes come from RigParts (made once)
## and the rod's tubes are rebuilt each frame along the bending blank. The
## line runs from the spool through the guides to the tip. Visual only.

const DEPTH_BUTT := 0.75
const DEPTH_TIP := 2.6
const SIDES := 8
const BLANK_RINGS := 18
const SEAT_T := 0.2           ## where the reel's foot sits along the rod
const SEAT_R := 6.2           ## the reel seat's radius (part units)
## Part units to screen pixels: hands, reel and handle are drawn this much
## larger than the old 2D rig, at the size a real hand and reel have at
## arm's length (a hand about four grips wide).
const NEAR := 2.3
## The rod's handle, butt to winding check: (x along the rod from the reel's
## foot, radius, part), in part units. Parts: 0 butt cap, 1 grip, 2 metal
## ring, 3 reel seat. Stiff, so it is made once and moved with the hand.
const HANDLE := [
	[-62.0, 6.0, 0], [-60.6, 6.5, 0], [-58.4, 6.5, 0], [-58.0, 6.2, 1], [-36.0, 6.1, 1],
	[-16.4, 6.0, 1], [-16.0, 6.9, 2], [-14.4, 6.9, 2], [-14.0, SEAT_R, 3], [14.0, SEAT_R, 3],
	[14.4, 6.9, 2], [16.0, 6.9, 2], [16.4, 6.5, 1], [26.0, 5.6, 1], [27.6, 4.6, 2],
	[28.4, 4.4, 2],
]
## The guides' ring radius and height above the blank, butt to tip (px).
const GUIDE_SIZES := [[7.0, 13.0], [5.2, 10.0], [4.0, 8.0], [3.2, 6.6], [2.7, 5.6], [2.3, 4.8], [2.0, 4.2]]

var _size := Vector2(1280, 720)
var _blank: MeshInstance3D
var _handle: MeshInstance3D
var _arm_l: MeshInstance3D
var _arm_r: MeshInstance3D
var _line_in: MeshInstance3D   ## the line from the spool through the guides
var _guides: Array[MeshInstance3D] = []
var _reel: Node3D
var _rotor: Node3D
var _bail: Node3D
var _spool_spin: Node3D
var _crank: Node3D
var _hand_r: MeshInstance3D
var _hand_l: MeshInstance3D
var _blank_mat: StandardMaterial3D
var _thick := 1.0                ## blank thickness, from the rod's power
var _reel_scale := 1.0           ## reel body size, from the reel's size class
var _kit := MeshKit.new()
var _line_pts := PackedVector3Array()   ## the inner line's path, spool to tip
var _arms_for := -1.0                   ## the screen height the sleeves were made for


func _init() -> void:
	_blank_mat = _mat(Color(0.05, 0.05, 0.06), 0.3, 0.2)
	var handle_mat := _mat(Color.WHITE, 0.15, 0.7, 40.0)
	handle_mat.vertex_color_use_as_albedo = true
	var sleeve := _mat(Color.WHITE, 0.0, 0.92, 22.0)
	sleeve.vertex_color_use_as_albedo = true
	var skin := _mat(Color.WHITE, 0.0, 0.58)
	skin.vertex_color_use_as_albedo = true
	skin.rim_enabled = true
	skin.rim = 0.35
	skin.rim_tint = 0.7
	var reel_mat := _mat(Color.WHITE, 0.55, 0.32)
	reel_mat.vertex_color_use_as_albedo = true
	var line_mat := _mat(Color(0.86, 0.89, 0.93), 0.0, 0.35)
	_blank = _holder(_blank_mat)
	_handle = _part(self, _handle_mesh(), handle_mat)
	_arm_l = _holder(sleeve)
	_arm_r = _holder(sleeve)
	_line_in = _holder(line_mat)
	_line_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in GUIDE_SIZES.size():
		var size: Array = GUIDE_SIZES[i]
		var g := _part(self, RigParts.guide(float(size[0]), float(size[1]), _blank_px(AnglerRig.GUIDES[i], 1.0)), reel_mat)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_guides.append(g)
	# The reel: body still, rotor and bail turning with the handle, spool
	# turning when line goes out, the handle's crank on the left.
	_reel = Node3D.new()
	add_child(_reel)
	_part(_reel, RigParts.reel_body(SEAT_R), reel_mat)
	_rotor = Node3D.new()
	_rotor.position = Vector3(10.0, RigParts.BODY_Y, 0.0)
	_reel.add_child(_rotor)
	_part(_rotor, RigParts.rotor(), reel_mat)
	_bail = Node3D.new()
	_bail.position = Vector3(21.0, 0.0, 0.0)
	_rotor.add_child(_bail)
	_part(_bail, RigParts.bail(), reel_mat).position = Vector3(-21.0, 0.0, 0.0)
	_spool_spin = Node3D.new()
	_spool_spin.position = Vector3(0.0, RigParts.BODY_Y, 0.0)
	_reel.add_child(_spool_spin)
	_part(_spool_spin, RigParts.spool(), reel_mat)
	_crank = Node3D.new()
	_crank.position = Vector3(0.0, RigParts.BODY_Y, RigParts.HANDLE_Z)
	_reel.add_child(_crank)
	_part(_crank, RigParts.handle(), reel_mat)
	_hand_r = _part(self, RigParts.right_hand(SEAT_R), skin)
	_hand_l = _part(self, RigParts.left_hand(), skin)


## The rig in hand (R18): the blank's colour, its thickness from the rod's
## power (1 to 20) and the reel's size from its size class (2000 to 4000).
func set_look(colour: Color, power: int, reel_size: int) -> void:
	_blank_mat.albedo_color = colour
	_thick = look_thickness(power)
	_reel_scale = look_reel_scale(reel_size)


static func look_thickness(power: int) -> float:
	return clampf(0.75 + 0.04 * float(power), 0.75, 1.55)


static func look_reel_scale(reel_size: int) -> float:
	return clampf(float(reel_size) / 3000.0, 0.7, 1.4)


## rig: the 2D rig after update(); pts: RodSpring.points(); size: the overlay's size.
func pose(rig: AnglerRig, pts: PackedVector2Array, size: Vector2) -> void:
	if pts.size() < 4 or size.y < 2.0:
		visible = false
		return
	visible = true
	_size = size
	rig.prepare(pts)
	var tremor := Vector2(sin(rig.time * 37.0), sin(rig.time * 29.0 + 1.0)) * rig.tension * rig.tension * 1.6
	_pose_blank(rig)
	# The seat's frame: x up the rod, y straight down from it, z to the left.
	var seat2 := rig.at(SEAT_T) + tremor
	var z_seat := _depth(SEAT_T)
	var seat := _seat_frame(rig)
	var mpp := _mpp(z_seat) * NEAR
	_hand_r.transform = Transform3D(seat * mpp, _lift(seat2, z_seat))
	_handle.transform = _hand_r.transform
	var reel_xf := Transform3D(seat * (mpp * _reel_scale), _lift(seat2, z_seat))
	_reel.transform = reel_xf
	_rotor.rotation.x = rig.crank
	_spool_spin.rotation.x = rig.spool
	_bail.rotation.y = -2.5 if rig.bail_open else 0.0
	_crank.rotation.z = rig.crank
	# The left hand on the knob; for the cast it moves to the spool to hold
	# the line on a finger.
	var knob := _crank.position + Vector3(cos(rig.crank), sin(rig.crank), 0.0) * RigParts.CRANK_R
	var at_spool := Vector3(RigParts.SPOOL_X.y + 4.0, RigParts.BODY_Y - 20.0, 2.0)
	var hand_at := knob.lerp(at_spool, rig.cast_pose)
	var wobble := Basis(Vector3(0, 0, 1), sin(rig.crank) * 0.18)
	_hand_l.transform = Transform3D((seat * mpp) * wobble, reel_xf * hand_at)
	_pose_guides(rig)
	_pose_line_in(rig, reel_xf)
	# Forearms: sleeves from the wrists to elbows below the screen.
	# The casting forearm comes from the lower right, nearer than the rod's
	# butt, which it hides; the other comes up from below on the left.
	var wrist_r := _hand_r.transform * RigParts.round_rod(-30.0, 150.0, SEAT_R + 14.0)
	var elbow_r := _lift(Vector2(size.x * 1.02, size.y * 1.3), 0.45)
	var wrist_l := _hand_l.transform * Vector3(-12.0, 16.0, RigParts.KNOB_LEN + 16.0)
	if _arms_for != size.y:
		_arms_for = size.y
		_arm_shape(_arm_l, 9.5 * mpp, 48.0 * _mpp(0.5))
		_arm_shape(_arm_r, 10.5 * mpp, 60.0 * _mpp(0.45))
	_place_arm(_arm_l, wrist_l, _lift(Vector2(size.x * 0.42, size.y * 1.25), 0.5))
	_place_arm(_arm_r, wrist_r, elbow_r)


## A screen point at depth z (metres in front of the camera) as a 3D point.
func _lift(p: Vector2, z: float) -> Vector3:
	return Rig3D.lift_point(p, z, _size)


## A screen point at depth z in front of the camera, as a point in the
## camera's own space (so a child of the camera lands where it is drawn).
static func lift_point(p: Vector2, z: float, size: Vector2) -> Vector3:
	var aspect := size.x / maxf(size.y, 1.0)
	return Vector3((p.x / size.x - 0.5) * aspect * WaterView.FOV * z,
			-(p.y / size.y - WaterView.HORIZON) * WaterView.FOV * z, -z)


## Metres per screen pixel at depth z.
func _mpp(z: float) -> float:
	return z * WaterView.FOV / _size.y


## Depth grows slowly along the handle and fast beyond it, so the handle,
## the hands and the reel are seen from the side rather than end on.
static func _depth(t: float) -> float:
	return lerpf(DEPTH_BUTT, DEPTH_TIP, pow(t, 1.6))


## The rod's direction at share t, in 3D.
func _along(rig: AnglerRig, t: float) -> Vector3:
	var a := clampf(t - 0.02, 0.0, 1.0)
	var b := clampf(t + 0.02, 0.0, 1.0)
	return (_lift(rig.at(b), _depth(b)) - _lift(rig.at(a), _depth(a))).normalized()


## "Down" from the rod, made square to it. The camera looks level while an
## angler looks down at the reel, so the rig's down leans towards the camera
## (the same as tilting the rig) and the reel is seen from above and behind,
## as from the angler's own eyes.
const RIG_DOWN := Vector3(0.0, -1.0, 0.8)


func _down(along: Vector3) -> Vector3:
	var g := RIG_DOWN.normalized()
	var d := g - along * g.dot(along)
	return d.normalized() if d.length_squared() > 1e-8 else Vector3.BACK


## The seat's frame (unit axes): x up the rod, y down from it, z to the left.
func _seat_frame(rig: AnglerRig) -> Basis:
	var x := _along(rig, SEAT_T)
	var y := _down(x)
	return Basis(x, y, x.cross(y))


func _pose_blank(rig: AnglerRig) -> void:
	_kit.clear()
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var t0 := 0.25
	for i in BLANK_RINGS:
		var u := float(i) / float(BLANK_RINGS - 1)
		var t := lerpf(t0, 1.0, u)
		var z := _depth(t)
		centres.append(_lift(rig.at(t), z))
		radii.append(_blank_px(t, _thick) * _mpp(z))
	_kit.tube(centres, radii, SIDES, PackedColorArray([Color.WHITE]), Vector3.UP, 1.0, false, true)
	_kit.commit(_blank.mesh as ArrayMesh)


## Butt cap, grips, the reel seat between its metal hoods, the winding check.
static func _handle_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var cols := PackedColorArray()
	var tones := [Color(0.1, 0.1, 0.1), Color(0.7, 0.55, 0.38), Color(0.78, 0.8, 0.84), Color(0.16, 0.16, 0.18)]
	for h: Array in HANDLE:
		centres.append(Vector3(float(h[0]), 0.0, 0.0))
		radii.append(float(h[1]))
		cols.append(tones[int(h[2])])
	kit.tube(centres, radii, 16, cols, Vector3.UP, 1.0, true, false)
	return kit.commit()


## The blank's radius in screen pixels at share t (from the fore grip up).
static func _blank_px(t: float, thick: float) -> float:
	return lerpf(4.6 * thick, 1.1 * thick, pow(clampf((t - 0.25) / 0.75, 0.0, 1.0), 0.75))


## The guides stand under the blank, on the reel's side, square to it.
func _pose_guides(rig: AnglerRig) -> void:
	for i in _guides.size():
		var t: float = AnglerRig.GUIDES[i]
		var z := _depth(t)
		var x := _along(rig, t)
		var y := _down(x)
		var blank_r := _blank_px(t, _thick)
		var mpp := _mpp(z)
		var surface := _lift(rig.at(t), z) + y * blank_r * mpp
		_guides[i].transform = Transform3D(Basis(x, y, x.cross(y)) * mpp, surface)


## The line from the spool's lip through each guide's ring to the tip.
func _pose_line_in(rig: AnglerRig, reel_xf: Transform3D) -> void:
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var leave := reel_xf * Vector3(RigParts.SPOOL_X.y - 3.0, RigParts.BODY_Y - 14.5, 0.0)
	pts.append(leave)
	radii.append(0.45 * _mpp(_depth(SEAT_T)))
	for i in _guides.size():
		var g := _guides[i].transform
		var h: float = GUIDE_SIZES[i][1]
		pts.append(g * Vector3(0.0, h - float(GUIDE_SIZES[i][0]) * 0.55, 0.0))
		radii.append(0.45 * _mpp(_depth(AnglerRig.GUIDES[i])))
	pts.append(_lift(rig.at(1.0), DEPTH_TIP))
	radii.append(0.45 * _mpp(DEPTH_TIP))
	_line_pts = pts
	_kit.clear()
	_kit.tube(pts, radii, 4, PackedColorArray([Color.WHITE]), Vector3.UP, 1.0, false, false)
	_kit.commit(_line_in.mesh as ArrayMesh)


## A forearm in its sleeve: skin at the wrist, a knitted cuff, then the
## jacket's sleeve widening to the elbow, with a few folds. Made along z
## from the wrist (0) to the elbow (1) with radii in metres; _place_arm
## stretches it between the two points each frame.
func _arm_shape(mi: MeshInstance3D, wrist_r: float, er: float) -> void:
	var skin := RigParts.SKIN
	var cuff := Color(0.11, 0.14, 0.2)
	var cloth := Color(0.17, 0.23, 0.32)
	var fold := Color(0.13, 0.18, 0.26)
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var cols := PackedColorArray()
	var rows := [
		[-0.02, 0.8, skin], [0.0, 0.92, skin], [0.03, 1.0, skin], [0.035, 1.3, cuff], [0.05, 1.36, cuff],
		[0.07, 1.36, cuff], [0.1, 1.3, cuff], [0.105, 1.5, cloth],
	]
	for row: Array in rows:
		centres.append(Vector3(0.0, 0.0, float(row[0])))
		radii.append(wrist_r * float(row[1]))
		cols.append(row[2])
	# The sleeve: wider to the elbow, gathered in soft folds.
	for k in 6:
		var u := 0.15 + 0.85 * float(k) / 5.0
		centres.append(Vector3(0.0, 0.0, u))
		var r := lerpf(wrist_r * 1.55, er, pow(u, 0.8))
		radii.append(r * (1.0 + 0.05 * sin(u * 23.0)))
		cols.append(fold if k % 2 == 1 else cloth)
	_kit.clear()
	_kit.tube(centres, radii, 14, cols, Vector3.UP, 0.88, true, false)
	_kit.commit(mi.mesh as ArrayMesh)


func _place_arm(mi: MeshInstance3D, wrist: Vector3, elbow: Vector3) -> void:
	var d := elbow - wrist
	var len := maxf(d.length(), 1e-4)
	var dir := d / len
	var side := dir.cross(Vector3.BACK)
	side = side.normalized() if side.length_squared() > 1e-6 else Vector3.RIGHT
	mi.transform = Transform3D(Basis(side, side.cross(dir) * -1.0, dir * len), wrist)


# ------------------------------------------------------------------ building

func _holder(mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ArrayMesh.new()
	mi.material_override = mat
	# The shapes move with the rod every frame; skip the bounds test.
	mi.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	add_child(mi)
	return mi


func _part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _mat(colour: Color, metallic: float, roughness: float, tile: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.metallic = metallic
	mat.roughness = roughness
	if tile > 0.0:
		mat.normal_enabled = true
		mat.normal_texture = SeaMaps.grain_normal()
		mat.normal_scale = 0.6
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * tile
	return mat
