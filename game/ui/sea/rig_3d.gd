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
##
## Since 2026-12-20 the hands are jointed (Hand3D): the fingers of the right
## hand wrap the seat as far as they can without passing into it and grip
## harder as the line tightens; for the cast its index finger picks up the
## line and lets it go with a flick, and the left hand leaves the knob,
## flips the bail open and holds the rod's butt, then comes back the same
## way; while the angler waits a finger taps the rod now and then.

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
## How the right hand holds the seat (hand space, part units): the rod
## crosses the palm on a slant (radians from square to the hand), its centre
## under the knuckles and into the palm; the knuckles sit this far round the
## rod (degrees; 90 is its right side, 180 underneath).
const GRIP_TILT := 1.0
const GRIP_AT := Vector3(0.0, 42.5, -13.0)
const KNUCKLE_PHI := 145.0
## The thumb along the top of the rod: its last joint and its tip this far
## up the rod from the reel's foot.
const THUMB_IP_X := 10.0
const THUMB_TIP_X := 22.0
## Where the index finger holds the line for the cast (seat frame).
const LINE_HOLD := Vector3(34.0, 12.0, 0.0)
## The left hand on the knob: the knob's radius, where its axis crosses the
## hand, how far round it the knuckles sit and how far along it the hand is.
const KNOB_R := 5.0
const KNOB_AT := Vector3(9.5, 50.0, -11.8)
const KNOB_PHI := 275.0
const KNOB_ALONG := 5.5
## Where round the knob the thumb presses (degrees, as KNOB_PHI).
const THUMB_KNOB_PHI := 125.0
## Ring and little fingers curled loosely into the palm while the index and
## middle turn the knob.
const CURLED := [Vector4(0.0, 1.0, 1.3, 0.85), Vector4(-0.05, 1.1, 1.45, 0.95)]
## The left hand flipping the bail (reel frame) and its open fingers.
const BAIL_REACH := Vector3(30.0, 24.0, 12.0)
const OPEN_HAND := [Vector4(0.0, 0.1, 0.15, 0.1), Vector4(0.0, 0.25, 0.4, 0.25), Vector4(0.0, 0.4, 0.6, 0.4), Vector4(0.0, 0.5, 0.7, 0.45), Vector4(0.2, 0.2, 0.15, 0.1)]
## The left hand holding the butt behind the right (seat frame x).
const BUTT_X := -46.0
const BUTT_R := 6.1

## The materials' tuning (owner, 2026-12-22); the skin's is in skin.gdshader.
const SKIN_SHADER := preload("res://ui/sea/skin.gdshader")
const ROD_ROUGHNESS := 0.22
const ROD_CLEARCOAT := 0.85
const ROD_CLEARCOAT_ROUGHNESS := 0.15
const SLEEVE_ROUGHNESS := 0.9
const LINE_MIN_PX := 0.62            ## the least half width of the line on the rod, in pixels of the screen
const SLEEVE_WEAVE := 0.45            ## depth of the weave
const WEAVE_TILE_M := 0.016          ## metres of cloth the weave map covers (8 threads)
const SLEEVE_LEN_M := 0.3            ## about how far the wrist is from the elbow
const HANDLE_TILE := 0.025           ## grain per part unit

var _size := Vector2(1280, 720)
var _blank: MeshInstance3D
var _handle: MeshInstance3D
var _arm_l: MeshInstance3D
var _arm_r: MeshInstance3D
var _line_in: MeshInstance3D   ## the line from the spool through the guides
var _guides: Array[MeshInstance3D] = []
var _finished: Array[MeshInstance3D] = []   ## the reel's body, rotor, spool and handle
var _grade := 0                             ## the finish they wear (RigParts.FINISH)
var _reel: Node3D
var _rotor: Node3D
var _bail: Node3D
var _spool_spin: Node3D
var _crank: Node3D
var _hand_r: Hand3D
var _hand_l: Hand3D
var _grip_r := Transform3D.IDENTITY     ## right hand space to the seat frame
var _grip_knob := Transform3D.IDENTITY  ## left hand space to the knob's frame
var _grip_butt := Transform3D.IDENTITY  ## left hand space to the seat frame, on the butt
var _rod_a: Array[Vector4] = []         ## the right hand's fingers round the seat
var _knob_a: Array[Vector4] = []        ## the left hand's fingers and thumb on the knob
var _butt_a: Array[Vector4] = []        ## ... and on the butt
var _thumb_rod := PackedVector3Array()  ## the right thumb along the seat (hand space)
var _thumb_knob := PackedVector3Array() ## the left thumb on the knob
var _thumb_open := PackedVector3Array() ## ... reaching for the bail
var _thumb_butt := PackedVector3Array() ## ... on the butt
var _line_hold_h := Vector3.ZERO        ## LINE_HOLD in right hand space
var _index_tip := Vector3.ZERO          ## the right index's tip (hand space) while it holds the line
var _blank_mat: StandardMaterial3D
var _thick := 1.0                ## blank thickness, from the rod's power
var _reel_scale := 1.0           ## reel body size, from the reel's size class
var _kit := MeshKit.new()
var _line_pts := PackedVector3Array()   ## the inner line's path, spool to tip
var _arms_for := -1.0                   ## the screen height the sleeves were made for


func _init() -> void:
	# The blank: painted carbon under a clear lacquer.
	_blank_mat = _mat(Color(0.05, 0.05, 0.06), 0.3, ROD_ROUGHNESS)
	_blank_mat.clearcoat_enabled = true
	_blank_mat.clearcoat = ROD_CLEARCOAT
	_blank_mat.clearcoat_roughness = ROD_CLEARCOAT_ROUGHNESS
	var handle_mat := _mat(Color.WHITE, 0.15, 0.7)
	handle_mat.vertex_color_use_as_albedo = true
	_relief(handle_mat, SeaMaps.grain_normal(), 0.6, Vector3.ONE * HANDLE_TILE)
	var sleeve := sleeve_material()
	var skin := skin_material()
	var reel_mat := _mat(Color.WHITE, 0.55, 0.32)
	reel_mat.vertex_color_use_as_albedo = true
	var line_mat := _mat(Color(0.86, 0.89, 0.93), 0.0, 0.35)
	_blank = _holder(_blank_mat)
	_handle = _part(self, null, handle_mat)
	_arm_l = _holder(sleeve)
	_arm_r = _holder(sleeve)
	_line_in = _holder(line_mat)
	_line_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in GUIDE_SIZES.size():
		var g := _part(self, null, reel_mat)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_guides.append(g)
	# The reel: body still, rotor and bail turning with the handle, spool
	# turning when line goes out, the handle's crank on the left.
	_reel = Node3D.new()
	add_child(_reel)
	_finished.append(_part(_reel, null, reel_mat))
	_rotor = Node3D.new()
	_rotor.position = Vector3(10.0, RigParts.BODY_Y, 0.0)
	_reel.add_child(_rotor)
	_finished.append(_part(_rotor, null, reel_mat))
	_bail = Node3D.new()
	_bail.position = Vector3(21.0, 0.0, 0.0)
	_rotor.add_child(_bail)
	_part(_bail, RigParts.bail(), reel_mat).position = Vector3(-21.0, 0.0, 0.0)
	_spool_spin = Node3D.new()
	_spool_spin.position = Vector3(0.0, RigParts.BODY_Y, 0.0)
	_reel.add_child(_spool_spin)
	_finished.append(_part(_spool_spin, null, reel_mat))
	_crank = Node3D.new()
	_crank.position = Vector3(0.0, RigParts.BODY_Y, RigParts.HANDLE_Z)
	_reel.add_child(_crank)
	_finished.append(_part(_crank, null, reel_mat))
	_finish(1)
	_hand_r = Hand3D.new(1, skin)
	add_child(_hand_r)
	_hand_l = Hand3D.new(-1, skin)
	add_child(_hand_l)
	_make_grips()


## The hands' holds, worked out once: where each hand sits and how far its
## fingers bend round what it holds.
func _make_grips() -> void:
	# Right hand round the reel seat, the index towards the tip.
	var to_index := Vector3(-cos(GRIP_TILT), sin(GRIP_TILT), 0.0)
	_grip_r = Hand3D.place(GRIP_AT, to_index, Vector3.BACK, Vector3.ZERO, Vector3.RIGHT, RigParts.round_rod(0.0, KNUCKLE_PHI, 1.0))
	for c in 4:
		_rod_a.append(_hand_r.grip_angles(c, GRIP_AT, to_index.normalized(), SEAT_R))
	var inv := _grip_r.affine_inverse()
	_line_hold_h = inv * LINE_HOLD
	_thumb_rod = _hand_r.lay_points(Hand3D.THUMB_ID, inv * RigParts.round_rod(THUMB_IP_X, 14.0, SEAT_R + 4.8),
			inv * RigParts.round_rod(THUMB_TIP_X, 6.0, SEAT_R + 4.2), inv.basis * RigParts.round_rod(0.0, 60.0, 1.0))
	# Left hand on the knob (its axis is +z from the crank's arm), the index
	# nearest the arm; the ring and little fingers curled below.
	var l_index := Vector3(1.0, 0.0, 0.0)
	var round_knob := Vector3(cos(deg_to_rad(KNOB_PHI)), sin(deg_to_rad(KNOB_PHI)), 0.0)
	_grip_knob = Hand3D.place(KNOB_AT, l_index, Vector3.BACK, Vector3(0.0, 0.0, KNOB_ALONG), Vector3(0.0, 0.0, -1.0), round_knob)
	for c in 2:
		_knob_a.append(_hand_l.grip_angles(c, KNOB_AT, l_index, KNOB_R))
	_knob_a.append_array(CURLED)
	var k_inv := _grip_knob.affine_inverse()
	var press := Vector3(cos(deg_to_rad(THUMB_KNOB_PHI)), sin(deg_to_rad(THUMB_KNOB_PHI)), 0.0)
	var tip := press * (KNOB_R + 4.8) + Vector3(0.0, 0.0, KNOB_ALONG + 1.0)
	# The thumb's last bone lies along the knob's side, not across it: from
	# the pad, round towards the wrist and a little out.
	var side_way := Vector3(-press.y, press.x, 0.0)
	if side_way.dot(_grip_knob.origin - tip) < 0.0:
		side_way = -side_way
	var ip := tip + (side_way * 0.85 + press * 0.5).normalized() * 10.0
	_thumb_knob = _hand_l.lay_points(Hand3D.THUMB_ID, k_inv * ip, k_inv * tip, k_inv.basis * press)
	_thumb_open = _hand_l.points_for(Hand3D.THUMB_ID, OPEN_HAND[Hand3D.THUMB_ID])
	# Left hand on the butt, mirroring the right on the seat.
	var l_to_index := Vector3(cos(GRIP_TILT), sin(GRIP_TILT), 0.0)
	var l_at := Vector3(-GRIP_AT.x, GRIP_AT.y, GRIP_AT.z)
	_grip_butt = Hand3D.place(l_at, l_to_index, Vector3.BACK, Vector3(BUTT_X, 0.0, 0.0), Vector3.RIGHT, RigParts.round_rod(0.0, 360.0 - KNUCKLE_PHI, 1.0))
	for c in 4:
		_butt_a.append(_hand_l.grip_angles(c, l_at, l_to_index.normalized(), BUTT_R))
	var b_inv := _grip_butt.affine_inverse()
	_thumb_butt = _hand_l.lay_points(Hand3D.THUMB_ID, b_inv * RigParts.round_rod(BUTT_X + THUMB_IP_X, 346.0, BUTT_R + 4.8),
			b_inv * RigParts.round_rod(BUTT_X + THUMB_TIP_X, 354.0, BUTT_R + 4.2), b_inv.basis * RigParts.round_rod(0.0, 300.0, 1.0))


## The rig in hand (R18): the blank's colour, its thickness from the rod's
## power (1 to 20) and the reel's size from its size class (2000 to 4000).
func set_look(colour: Color, power: int, reel_size: int, grade: int = 1) -> void:
	_finish(grade)
	_blank_mat.albedo_color = colour
	_thick = look_thickness(power)
	_reel_scale = look_reel_scale(reel_size)


## The rod's handle, guides and reel in the finish of this grade.
func _finish(grade: int) -> void:
	if grade == _grade:
		return
	_grade = grade
	_handle.mesh = _handle_mesh(grade)
	for i in _guides.size():
		_guides[i].mesh = RigParts.guide(float(GUIDE_SIZES[i][0]), float(GUIDE_SIZES[i][1]), _blank_px(AnglerRig.GUIDES[i], 1.0), grade)
	var meshes: Array[ArrayMesh] = [RigParts.reel_body(SEAT_R, grade), RigParts.rotor(grade), RigParts.spool(grade), RigParts.handle(grade)]
	for i in meshes.size():
		_finished[i].mesh = meshes[i]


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
	var seat_xf := Transform3D(seat * mpp, _lift(seat2, z_seat))
	_handle.transform = seat_xf
	_hand_r.transform = seat_xf * _grip_r
	_pose_right_hand(rig)
	# A larger or smaller reel still stands on the seat with its foot.
	var reel_xf := Transform3D(seat * (mpp * _reel_scale), seat_xf * Vector3(0.0, SEAT_R * (1.0 - _reel_scale), 0.0))
	_reel.transform = reel_xf
	_rotor.rotation.x = rig.crank
	_spool_spin.rotation.x = rig.spool
	_bail.rotation.y = -2.5 if AnglerRig.bail_shown(rig.cast_pose) else 0.0
	_crank.rotation.z = rig.crank
	_pose_left_hand(rig, seat, mpp, seat_xf, reel_xf)
	_pose_guides(rig)
	_pose_line_in(rig, reel_xf)
	# Forearms: sleeves from the wrists to elbows below the screen.
	# The casting forearm comes from the lower right, nearer than the rod's
	# butt, which it hides; the other comes up from below on the left.
	var wrist_r := _hand_r.transform * Vector3(0.0, -4.0, 0.0)
	var elbow_r := _lift(Vector2(size.x * 1.02, size.y * 1.3), 0.45)
	var wrist_l := _hand_l.transform * Vector3(0.0, -4.0, 0.0)
	if _arms_for != size.y:
		_arms_for = size.y
		shape_arm(_arm_l, 11.0 * mpp, 48.0 * _mpp(0.5))
		shape_arm(_arm_r, 11.5 * mpp, 60.0 * _mpp(0.45))
	place_arm(_arm_l, wrist_l, _lift(Vector2(size.x * 0.42, size.y * 1.25), 0.5))
	place_arm(_arm_r, wrist_r, elbow_r)


## The right hand: fingers round the seat, gripping harder with the line's
## tension; the index finger taps while the angler waits and holds the line
## for the cast; the thumb along the top.
func _pose_right_hand(rig: AnglerRig) -> void:
	var tight := Vector4(0.0, 0.06, 0.1, 0.07) * rig.squeeze
	for c in 4:
		var a: Vector4 = _rod_a[c] + tight
		if c == Hand3D.INDEX:
			a.y -= 0.45 * rig.fidget
			if rig.index_hold > 0.0 or rig.flick > 0.0:
				var grip := _hand_r.points_for(c, a)
				var hold := _hand_r.reach_points(c, _line_hold_h, Vector3.BACK, 0.5)
				var free := _hand_r.points_for(c, Vector4(0.0, -0.15, 0.15, 0.1))
				var pts := PackedVector3Array()
				for k in 4:
					pts.append(grip[k].lerp(hold[k], rig.index_hold).lerp(free[k], rig.flick * 0.85))
				_hand_r.pose_points(c, pts)
				_index_tip = pts[3]
				continue
		_hand_r.pose_angles(c, a)
	_hand_r.pose_points(Hand3D.THUMB_ID, _thumb_rod)


## The left hand: on the knob, turning with it; for the cast to the bail
## and down to the butt, its fingers opening on the way.
func _pose_left_hand(rig: AnglerRig, seat: Basis, mpp: float, seat_xf: Transform3D, reel_xf: Transform3D) -> void:
	var knob := _crank.position + Vector3(cos(rig.crank), sin(rig.crank), 0.0) * RigParts.CRANK_R
	# The wrist rolls a little round the knob as the handle goes round.
	var roll := Basis(Vector3(0, 0, 1), sin(rig.crank + 0.6) * 0.22)
	var on_knob := Transform3D(seat * mpp, reel_xf * knob) * Transform3D(roll, Vector3.ZERO) * _grip_knob
	var on_bail := Transform3D(seat * mpp, reel_xf * BAIL_REACH) * _grip_knob
	var on_butt := seat_xf * _grip_butt
	var u := AnglerRig.knob_to_bail(rig.cast_pose)
	var v := AnglerRig.bail_to_butt(rig.cast_pose)
	_hand_l.transform = on_knob.interpolate_with(on_bail, u) if v <= 0.0 else on_bail.interpolate_with(on_butt, v)
	var pinch := Vector4(0.0, 0.04, 0.08, 0.05) * clampf(absf(rig.crank_speed) / 10.0, 0.0, 1.0)
	for c in 4:
		var a: Vector4 = _knob_a[c] + (pinch if c < 2 else Vector4.ZERO)
		a = a.lerp(OPEN_HAND[c], u)
		a = a.lerp(_butt_a[c], v)
		_hand_l.pose_angles(c, a)
	var thumb := PackedVector3Array()
	for k in 4:
		thumb.append(_thumb_knob[k].lerp(_thumb_open[k], u).lerp(_thumb_butt[k], v))
	_hand_l.pose_points(Hand3D.THUMB_ID, thumb)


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
static func _handle_mesh(grade := 1) -> ArrayMesh:
	var f: Dictionary = RigParts.FINISH[grade]
	var kit := MeshKit.new()
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var cols := PackedColorArray()
	var tones := [Color(0.1, 0.1, 0.1), f["grip"], f["ring"], f["seat"]]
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
	# Never thinner than a pixel of the screen, or a small one shows it as dots.
	var thick := maxf(0.45, LINE_MIN_PX * _size.y / float(get_window().size.y) if is_inside_tree() else 0.0)
	var leave := reel_xf * Vector3(RigParts.SPOOL_X.y - 3.0, RigParts.BODY_Y - 14.5, 0.0)
	pts.append(leave)
	radii.append(thick * _mpp(_depth(SEAT_T)))
	# For the cast the line runs over the index finger's tip.
	if rig.index_hold > 0.5:
		pts.append(_hand_r.transform * _index_tip)
		radii.append(thick * _mpp(_depth(SEAT_T)))
	for i in _guides.size():
		var g := _guides[i].transform
		var h: float = GUIDE_SIZES[i][1]
		pts.append(g * Vector3(0.0, h - float(GUIDE_SIZES[i][0]) * 0.55, 0.0))
		radii.append(lerpf(thick, 0.45, smoothstep(0.7, 0.95, AnglerRig.GUIDES[i])) * _mpp(_depth(AnglerRig.GUIDES[i])))
	pts.append(_lift(rig.at(1.0), DEPTH_TIP))
	radii.append(0.45 * _mpp(DEPTH_TIP))   # thinner than the rod's tip, which it must not hide
	_line_pts = pts
	_kit.clear()
	_kit.tube(pts, radii, 4, PackedColorArray([Color.WHITE]), Vector3.UP, 1.0, false, false)
	_kit.commit(_line_in.mesh as ArrayMesh)


## A forearm in its sleeve: skin at the wrist, a knitted cuff, then the
## jacket's sleeve widening to the elbow, with a few folds. Made along z
## from the wrist (0) to the elbow (1) with radii in metres; place_arm
## stretches it between the two points each frame.
static func shape_arm(mi: MeshInstance3D, wrist_r: float, er: float, bare_wrist: bool = true) -> void:
	var look := AnglerLook.mine()
	var skin: Color = look["skin"]["back"]
	var cloth: Color = look["sleeve"]
	var cuff := cloth.darkened(0.37)
	var fold := cloth.darkened(0.21)
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var cols := PackedColorArray()
	var rows := [
		[-0.02, 0.8, skin], [0.0, 0.92, skin], [0.03, 1.0, skin], [0.035, 1.3, cuff], [0.05, 1.36, cuff],
		[0.07, 1.36, cuff], [0.1, 1.3, cuff], [0.105, 1.5, cloth],
	]
	if not bare_wrist:
		rows = rows.slice(3)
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
	var kit := MeshKit.new()
	kit.tube(centres, radii, 14, cols, Vector3.UP, 0.88, true, false)
	kit.commit(mi.mesh as ArrayMesh)


static func place_arm(mi: MeshInstance3D, wrist: Vector3, elbow: Vector3) -> void:
	var d := elbow - wrist
	var len := maxf(d.length(), 1e-4)
	var dir := d / len
	var side := dir.cross(Vector3.BACK)
	side = side.normalized() if side.length_squared() > 1e-6 else Vector3.RIGHT
	mi.transform = Transform3D(Basis(side, side.cross(dir) * -1.0, dir * len), wrist)


# ------------------------------------------------------------------ building

## The angler's skin and jacket sleeve, shared with the close shot's hands.
static func skin_material() -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = SKIN_SHADER
	skin.set_shader_parameter("skin_map", SeaMaps.skin())
	var back: Color = AnglerLook.mine()["skin"]["back"]
	skin.set_shader_parameter("rim_take", minf(back.get_luminance() / (AnglerLook.LIGHT["back"] as Color).get_luminance(), 1.0))
	return skin


static func sleeve_material() -> StandardMaterial3D:
	var sleeve := _mat(Color.WHITE, 0.0, SLEEVE_ROUGHNESS)
	sleeve.vertex_color_use_as_albedo = true
	sleeve.metallic_specular = 0.1
	# The sleeve is made one unit long and stretched to the elbow.
	_relief(sleeve, SeaMaps.weave(), SLEEVE_WEAVE, Vector3(1.0, 1.0, SLEEVE_LEN_M) / WEAVE_TILE_M)
	return sleeve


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


static func _mat(colour: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


## A fine relief laid on from three sides, fixed to the part (not the world),
## so it does not slide over it as the hands move.
static func _relief(mat: StandardMaterial3D, map: Texture2D, strength: float, scale_v: Vector3) -> void:
	mat.normal_enabled = true
	mat.normal_texture = map
	mat.normal_scale = strength
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar = true
	mat.uv1_scale = scale_v
