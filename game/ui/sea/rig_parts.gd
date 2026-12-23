class_name RigParts
extends RefCounted
## The shapes of the angler's own rig, made once in code (2026-12-19, the
## owner: the hands, arms, rod and line did not look real). Units are the old
## screen pixels at the reel seat; Rig3D scales them by depth. The frame is
## the rod's at the reel seat: x along the rod towards the tip, y straight
## down from the rod (the reel hangs there), z to the angler's left (the
## reel's handle is on that side, turned by the left hand).
##
## How the hands hold a spinning rod, as anglers are taught: the reel's stem
## between the middle and ring fingers of the casting hand, the fingers
## wrapped under the rod, the thumb along its top; the other hand turns the
## handle's knob between thumb and index finger. Visual only. The hands
## themselves are jointed meshes since 2026-12-20 (Hand3D, posed by Rig3D).

## The colours of an outfit by its grade (Gear; linear, like every vertex
## colour here): the reel's body, its metal and spool, the thread round the
## guides, and the grip, rings and seat of the handle. 1 the first rod,
## 2 carbon with foam grips, 3 handbuilt.
const FINISH := {
	1: {"body": Color(0.12, 0.125, 0.14), "metal": Color(0.55, 0.57, 0.6), "spool": Color(0.72, 0.6, 0.38), "thread": Color(0.42, 0.08, 0.07),
		"grip": Color(0.7, 0.55, 0.38), "ring": Color(0.78, 0.8, 0.84), "seat": Color(0.16, 0.16, 0.18)},
	2: {"body": Color(0.075, 0.085, 0.10), "metal": Color(0.50, 0.53, 0.58), "spool": Color(0.035, 0.15, 0.36), "thread": Color(0.04, 0.16, 0.38),
		"grip": Color(0.032, 0.033, 0.036), "ring": Color(0.05, 0.19, 0.42), "seat": Color(0.055, 0.06, 0.072)},
	3: {"body": Color(0.47, 0.455, 0.42), "metal": Color(0.72, 0.48, 0.17), "spool": Color(0.75, 0.50, 0.17), "thread": Color(0.55, 0.36, 0.08),
		"grip": Color(0.47, 0.30, 0.155), "ring": Color(0.72, 0.48, 0.17), "seat": Color(0.10, 0.035, 0.014)},
}
const LINE_WHITE := Color(0.9, 0.92, 0.95)
const KNOB_BLACK := Color(0.07, 0.07, 0.075)

## Where the reel's parts sit in the seat frame.
const BODY_Y := 38.0          ## the body's centre below the rod
const SPOOL_X := Vector2(24.0, 40.0)
const HANDLE_Z := 15.0        ## the handle's arm turns in the plane z = HANDLE_Z
const CRANK_R := 22.0         ## from the handle's axis to the knob
const KNOB_LEN := 11.0

## A point at angle phi round the rod (0 on top, 90 on the right side, 180
## underneath, 270 on the left), at x along it and rho from its axis.
static func round_rod(x: float, phi_deg: float, rho: float) -> Vector3:
	var p := deg_to_rad(phi_deg)
	return Vector3(x, -cos(p) * rho, -sin(p) * rho)


## A turned shape with clean edges: every inner point of the profile is
## doubled, so each face keeps its own shade.
static func _edged(profile: Array) -> PackedVector2Array:
	var out := PackedVector2Array([profile[0]])
	for p: Vector2 in profile.slice(1, -1):
		out.append_array([p, p])
	out.append(profile[-1])
	return out


## The reel's still parts: foot on the seat, stem, gearbox with a cover on
## each side and a cap behind, and the handle's boss on the left.
static func reel_body(seat_r: float, grade := 1) -> ArrayMesh:
	var f: Dictionary = FINISH[grade]
	var kit := MeshKit.new()
	var side := Vector3(0, 0, 1)
	var mid := Vector3(-3, BODY_Y, 0)
	kit.tube(PackedVector3Array([Vector3(-15, seat_r + 0.9, 0), Vector3(-9, seat_r + 1.5, 0), Vector3(9, seat_r + 1.5, 0), Vector3(15, seat_r + 0.9, 0)]), PackedFloat32Array([1.6, 2.6, 2.6, 1.6]), 16, PackedColorArray([f["body"]]), Vector3(0, 1, 0), 0.45)
	# The stem: a blade, narrow seen from the side, that leans back into the gearbox.
	kit.tube(PackedVector3Array([Vector3(0, seat_r + 1.6, 0), Vector3(0, seat_r + 5, 0), Vector3(-1.2, BODY_Y - 21, 0), Vector3(-3, BODY_Y - 9, 0)]), PackedFloat32Array([5.2, 3.3, 3.2, 5.6]), 18, PackedColorArray([f["body"]]), Vector3(1, 0, 0), 0.55, false, false)
	kit.ellipsoid(mid, Basis.IDENTITY, Vector3(15.0, 13.0, 9.6), f["body"], 24, 12)
	kit.lathe(mid, Vector3(-1, 0, 0), _edged([Vector2(10.5, 9.6), Vector2(13.6, 8.4), Vector2(15.8, 6.8), Vector2(17.0, 4.6), Vector2(17.4, 0.0)]), 20, f["body"], false)
	kit.lathe(mid, Vector3(-1, 0, 0), _edged([Vector2(12.6, 9.0), Vector2(13.0, 9.35), Vector2(14.0, 8.9), Vector2(14.2, 8.2)]), 20, f["metal"], false)
	for out: float in [1.0, -1.0]:
		var axis := side * out
		kit.lathe(mid, axis, _edged([Vector2(4.0, 12.4), Vector2(8.6, 11.8), Vector2(9.6, 10.9), Vector2(9.6, 9.6)]), 20, f["body"], false)
		kit.lathe(mid, axis, _edged([Vector2(9.2, 10.0), Vector2(10.1, 9.7), Vector2(10.4, 9.0), Vector2(10.1, 8.3), Vector2(9.4, 8.2)]), 20, f["metal"], false)
		kit.lathe(mid, axis, _edged([Vector2(9.7, 8.4), Vector2(9.9, 5.0), Vector2(9.7, 0.0)]), 20, f["body"], false)
		for i in 3:
			var a := TAU * i / 3.0 + 0.4
			kit.ellipsoid(mid + axis * 9.9 + Vector3(cos(a), sin(a), 0) * 6.4, Basis.IDENTITY, Vector3(0.95, 0.95, 0.5), f["metal"], 8, 4)
	kit.lathe(Vector3(0, BODY_Y, 0), side, _edged([Vector2(9.0, 4.4), Vector2(11.0, 4.2), Vector2(11.6, 3.4), Vector2(HANDLE_Z - 1.0, 3.2), Vector2(HANDLE_Z, 2.6)]), 20, f["metal"])
	return kit.commit()


## The rotor: a cup round the spool's shaft with a bright band, two arms and
## the line roller. Turned round x by the handle.
static func rotor(grade := 1) -> ArrayMesh:
	var f: Dictionary = FINISH[grade]
	var kit := MeshKit.new()
	var axis := Vector3(1, 0, 0)
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(0.0, 5.0), Vector2(1.4, 10.4), Vector2(3.2, 12.4), Vector2(9.0, 14.2), Vector2(12.2, 14.6), Vector2(12.8, 14.0), Vector2(12.6, 12.0)]), 20, f["body"])
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(5.6, 13.0), Vector2(5.9, 13.7), Vector2(6.9, 14.0), Vector2(7.2, 13.5)]), 20, f["metal"], false)
	for sgn: float in [-1.0, 1.0]:
		kit.tube(PackedVector3Array([Vector3(6.5, sgn * 12.4, 0), Vector3(10, sgn * 14.6, 0), Vector3(16, sgn * 16.6, 0), Vector3(20, sgn * 17.1, 0), Vector3(22.4, sgn * 17.0, 0)]), PackedFloat32Array([4.2, 3.6, 2.7, 2.4, 1.6]), 16, PackedColorArray([f["body"]]), Vector3(0, 0, 1), 0.6)
		kit.ellipsoid(Vector3(20.6, sgn * 18.3, 0), Basis.IDENTITY, Vector3(1.3, 0.6, 1.3), f["metal"], 8, 4)
	# The line roller on one arm.
	kit.lathe(Vector3(21.4, 16.8, -3.2), Vector3(0, 0, 1), _edged([Vector2(0, 2.0), Vector2(0.4, 2.7), Vector2(1.6, 2.1), Vector2(4.6, 2.1), Vector2(5.8, 2.7), Vector2(6.2, 2.0)]), 16, f["spool"])
	return kit.commit()


## The bail wire: half a ring in front of the spool from one arm to the
## other. Closed (for the retrieve) it lies forward; open, it folds back.
static func bail() -> ArrayMesh:
	var kit := MeshKit.new()
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 17:
		var a := PI * float(i) / 16.0
		pts.append(Vector3(21.0 + sin(a) * 10.0, cos(a) * 17.0, sin(a) * 4.0))
		radii.append(0.8 + 0.5 * absf(cos(a)) * absf(cos(a)))
	kit.tube(pts, radii, 8, PackedColorArray([Color(0.82, 0.84, 0.88)]), Vector3(0, 0, 1))
	return kit.commit()


## The spool: a skirt with a ring of holes, the wound line, the front lip and
## the drag knob.
static func spool(grade := 1) -> ArrayMesh:
	var f: Dictionary = FINISH[grade]
	var kit := MeshKit.new()
	var axis := Vector3(1, 0, 0)
	var x0 := SPOOL_X.x
	var x1 := SPOOL_X.y
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(x0, 13.6), Vector2(x0, 15.1), Vector2(x0 + 0.5, 15.6), Vector2(x0 + 3.6, 15.6), Vector2(x0 + 4.2, 15.0), Vector2(x0 + 4.4, 12.6)]), 28, f["spool"])
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(0, cos(a), sin(a))
		kit.ellipsoid(Vector3(x0 + 2.0, 0, 0) + out * 15.45, Basis(axis, out, axis.cross(out)), Vector3(0.95, 0.35, 1.35), f["body"], 8, 4)
	# The line lies on the spool in turns.
	var turns := PackedVector2Array()
	for i in 19:
		var u := float(i) / 18.0
		turns.append(Vector2(lerpf(x0 + 4.4, x1 - 3.4, u), 13.7 + 0.35 * sin(u * PI) + 0.16 * cos(u * TAU * 6.0)))
	kit.lathe(Vector3.ZERO, axis, turns, 28, LINE_WHITE, false)
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(x1 - 3.4, 13.0), Vector2(x1 - 3.0, 14.8), Vector2(x1 - 2.4, 15.4), Vector2(x1 - 0.8, 15.2), Vector2(x1, 14.2), Vector2(x1 + 0.2, 10.4)]), 28, f["spool"], false)
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(x1 + 0.1, 10.8), Vector2(x1 + 0.7, 9.8), Vector2(x1 + 0.7, 8.0)]), 20, f["body"], false)
	# The drag knob: fluted, with a bright cap.
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(x1 + 0.6, 8.6), Vector2(x1 + 1.4, 8.6), Vector2(x1 + 1.8, 7.4), Vector2(x1 + 6.4, 6.8), Vector2(x1 + 7.2, 5.8)]), 20, f["body"])
	for k in 10:
		var a := TAU * k / 10.0
		var dir := Vector3(0, cos(a), sin(a))
		kit.tube(PackedVector3Array([Vector3(x1 + 2.0, 0, 0) + dir * 7.3, Vector3(x1 + 6.3, 0, 0) + dir * 6.8]), PackedFloat32Array([0.95, 0.85]), 6, PackedColorArray([KNOB_BLACK]), dir, 1.0, false)
	kit.lathe(Vector3.ZERO, axis, _edged([Vector2(x1 + 7.0, 5.4), Vector2(x1 + 7.8, 5.0), Vector2(x1 + 8.0, 4.2), Vector2(x1 + 7.6, 3.6), Vector2(x1 + 7.7, 0.0)]), 20, f["metal"], false)
	return kit.commit()


## The handle: the arm out from its axis and the knob at its end, in the
## crank's frame (the axis is z, the arm along +x, the knob along +z).
static func handle(grade := 1) -> ArrayMesh:
	var f: Dictionary = FINISH[grade]
	var kit := MeshKit.new()
	var side := Vector3(0, 0, 1)
	kit.tube(PackedVector3Array([Vector3(-5.5, 0, 0), Vector3(-2, 0, 0), Vector3(3, 0.2, 0.1), Vector3(CRANK_R * 0.5, 0.7, 0.5), Vector3(CRANK_R - 4.0, 0.3, 0.9), Vector3(CRANK_R + 2.0, 0, 1.0)]), PackedFloat32Array([2.2, 3.5, 3.3, 2.0, 1.9, 2.4]), 18, PackedColorArray([f["metal"]]), side, 0.5)
	kit.lathe(Vector3.ZERO, side, _edged([Vector2(1.0, 2.6), Vector2(2.2, 2.4), Vector2(2.6, 1.8), Vector2(2.7, 0.0)]), 18, f["spool"], false)
	kit.lathe(Vector3(CRANK_R, 0, 0), side, PackedVector2Array([Vector2(0.0, 2.0), Vector2(1.2, 2.4), Vector2(1.6, 3.8), Vector2(3.4, 4.9), Vector2(5.4, 5.2), Vector2(7.6, 5.0), Vector2(9.6, 4.2), Vector2(KNOB_LEN - 0.3, 3.0)]), 20, KNOB_BLACK)
	kit.lathe(Vector3(CRANK_R, 0, 0), side, _edged([Vector2(KNOB_LEN - 0.6, 2.9), Vector2(KNOB_LEN, 2.5), Vector2(KNOB_LEN + 0.1, 0.0)]), 20, f["spool"], false)
	return kit.commit()


## A guide: a ring with its dark insert on a frame of two legs down to the
## blank, the legs' feet bound with thread. In the guide's frame: x along
## the rod, y from the blank out through the ring; the blank's surface at
## the origin. `height` is the ring's centre above the blank.
static func guide(ring_r: float, height: float, blank_r: float, grade := 1) -> ArrayMesh:
	var kit := MeshKit.new()
	var ring := PackedVector3Array()
	var rr := PackedFloat32Array()
	for i in 17:
		var a := TAU * float(i) / 16.0
		ring.append(Vector3(0, height + cos(a) * ring_r, sin(a) * ring_r))
		rr.append(ring_r * 0.2)
	kit.tube(ring, rr, 6, PackedColorArray([Color(0.75, 0.77, 0.8)]), Vector3(1, 0, 0), 1.0, false, false)
	var insert := PackedVector3Array()
	var ir := PackedFloat32Array()
	for i in 17:
		var a := TAU * float(i) / 16.0
		insert.append(Vector3(0, height + cos(a) * ring_r * 0.82, sin(a) * ring_r * 0.82))
		ir.append(ring_r * 0.12)
	kit.tube(insert, ir, 6, PackedColorArray([Color(0.1, 0.1, 0.11)]), Vector3(1, 0, 0), 1.0, false, false)
	var leg_r := maxf(ring_r * 0.14, 0.6)
	var foot := ring_r * 1.6 + 3.0
	for sgn: float in [-1.0, 1.0]:
		kit.tube(PackedVector3Array([Vector3(sgn * foot, 0.4, 0), Vector3(sgn * ring_r * 0.5, height - ring_r * 0.95, 0)]), PackedFloat32Array([leg_r, leg_r]), 6, PackedColorArray([Color(0.7, 0.72, 0.76)]), Vector3(0, 0, 1))
		# The thread wrap over the foot, round the blank.
		kit.lathe(Vector3(sgn * foot, -blank_r, 0), Vector3(1, 0, 0), PackedVector2Array([Vector2(-3.0, blank_r + 0.2), Vector2(-2.5, blank_r + 0.7), Vector2(2.5, blank_r + 0.7), Vector2(3.0, blank_r + 0.2)]), 10, FINISH[grade]["thread"], false)
	return kit.commit()
