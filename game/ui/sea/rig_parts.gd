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
## handle's knob between thumb and index finger. Visual only.

const SKIN := Color(0.68, 0.46, 0.35)
const SKIN_KNUCKLE := Color(0.66, 0.40, 0.31)
const SKIN_PALM := Color(0.76, 0.54, 0.44)
const NAIL := Color(0.86, 0.70, 0.64)
const REEL_DARK := Color(0.12, 0.125, 0.14)
const REEL_METAL := Color(0.55, 0.57, 0.6)
const REEL_GOLD := Color(0.72, 0.6, 0.38)
const LINE_WHITE := Color(0.9, 0.92, 0.95)
const KNOB_BLACK := Color(0.07, 0.07, 0.075)

## Where the reel's parts sit in the seat frame.
const BODY_Y := 38.0          ## the body's centre below the rod
const SPOOL_X := Vector2(24.0, 40.0)
const HANDLE_Z := 15.0        ## the handle's arm turns in the plane z = HANDLE_Z
const CRANK_R := 22.0         ## from the handle's axis to the knob
const KNOB_LEN := 11.0

## Fingers of the casting hand: x along the rod (the stem at x = 0 sits
## between middle and ring), radius, length of each bone.
const FINGERS := [
	{"x": 16.0, "r": 5.6, "bones": [17.0, 11.0, 8.5]},    # index
	{"x": 5.8, "r": 5.8, "bones": [19.0, 12.0, 9.0]},     # middle
	{"x": -5.2, "r": 5.6, "bones": [18.0, 11.5, 8.5]},    # ring
	{"x": -14.6, "r": 4.8, "bones": [15.0, 9.0, 7.5]},    # little
]


## A point at angle phi round the rod (0 on top, 90 on the right side, 180
## underneath, 270 on the left), at x along it and rho from its axis.
static func round_rod(x: float, phi_deg: float, rho: float) -> Vector3:
	var p := deg_to_rad(phi_deg)
	return Vector3(x, -cos(p) * rho, -sin(p) * rho)


## The casting hand round the reel seat; grip_r is the seat's radius.
static func right_hand(grip_r: float) -> ArrayMesh:
	var kit := MeshKit.new()
	# Each finger rises from its knuckle on the right of the rod and wraps
	# under it, its tip coming round on the left, where the angler sees it.
	for f: Dictionary in FINGERS:
		var r: float = f["r"]
		var rho := grip_r + r * 0.85
		var bones: Array = f["bones"]
		var total := 0.0
		for b: float in bones:
			total += b
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		var cols := PackedColorArray()
		var start_phi := 98.0
		var steps := 12
		for i in steps + 1:
			var s := float(i) / steps * total
			var phi := start_phi + rad_to_deg(s / rho)
			# The knuckle stands off the rod; past it the finger lies close.
			var lift := 1.6 * maxf(0.0, 1.0 - s / (float(bones[0]) * 0.6))
			pts.append(round_rod(float(f["x"]) + 0.06 * s, phi, rho + lift))
			var taper := lerpf(1.0, 0.82, s / total)
			radii.append(r * taper)
			# Knuckles a shade darker, the tip a shade lighter.
			cols.append(SKIN_KNUCKLE if i == 0 else (SKIN_PALM if i == steps else SKIN))
		kit.tube(pts, radii, 12, cols, Vector3(1, 0, 0), 0.86, true, true)
		# The nail on the outside of the last bone.
		var tip_s := total - 4.0
		var tip_phi := start_phi + rad_to_deg(tip_s / rho)
		var nail_at := round_rod(float(f["x"]) + 0.06 * tip_s, tip_phi, rho + r * 0.62)
		var out := round_rod(0.0, tip_phi, 1.0) - round_rod(0.0, tip_phi, 0.0)
		var along := (round_rod(0.0, tip_phi + 10.0, rho) - round_rod(0.0, tip_phi, rho)).normalized()
		kit.ellipsoid(nail_at, Basis(along, out.normalized(), along.cross(out.normalized())), Vector3(3.2, 0.9, r * 0.62), NAIL, 10, 5)
	# The back of the hand: from the knuckle line on the right of the rod
	# down to the wrist, below and behind the rod (the forearm runs back
	# under the butt).
	var back := PackedVector3Array([
		round_rod(-1.0, 98.0, grip_r + 8.0),
		round_rod(-8.0, 118.0, grip_r + 13.0),
		round_rod(-18.0, 135.0, grip_r + 17.0),
		round_rod(-28.0, 145.0, grip_r + 19.0),
	])
	kit.tube(back, PackedFloat32Array([17.0, 17.5, 15.0, 11.5]), 16, PackedColorArray([SKIN_KNUCKLE, SKIN, SKIN, SKIN]), Vector3(0, 0, 1), 0.5, true, false)
	# The knuckles stand out along the back of the hand.
	for f: Dictionary in FINGERS:
		kit.ellipsoid(round_rod(float(f["x"]) - 1.0, 100.0, grip_r + 9.5), Basis.IDENTITY, Vector3(4.6, 3.6, 4.0), SKIN_KNUCKLE, 10, 6)
	# The heel of the hand against the left side of the grip.
	kit.ellipsoid(round_rod(-12.0, 215.0, grip_r + 6.0), Basis.IDENTITY, Vector3(13.0, 8.0, 7.0), SKIN_PALM, 14, 8)
	# The thumb along the top of the rod, pointing up it.
	var thumb := PackedVector3Array([
		round_rod(-10.0, 92.0, grip_r + 11.0),
		round_rod(0.0, 55.0, grip_r + 7.0),
		round_rod(10.0, 22.0, grip_r + 5.0),
		round_rod(19.0, 6.0, grip_r + 4.6),
		round_rod(27.0, 0.0, grip_r + 4.4),
	])
	kit.tube(thumb, PackedFloat32Array([7.5, 5.6, 5.0, 4.6, 4.2]), 12, PackedColorArray([SKIN, SKIN, SKIN_KNUCKLE, SKIN, SKIN]), Vector3(0, -1, 0), 0.85, true, true)
	kit.ellipsoid(round_rod(25.0, 0.0, grip_r + 8.2), Basis.IDENTITY, Vector3(3.6, 0.9, 3.2), NAIL, 10, 5)
	return kit.commit()


## The hand on the handle, in the knob's frame: the knob runs from the
## origin out along +z; the hand closes on its end from beyond it.
static func left_hand() -> ArrayMesh:
	var kit := MeshKit.new()
	# Palm and back of the hand, beyond the knob and towards the angler.
	kit.ellipsoid(Vector3(-6.0, 9.0, KNOB_LEN + 9.0), Basis.IDENTITY.rotated(Vector3.UP, 0.35), Vector3(16.0, 13.0, 8.0), SKIN, 16, 10)
	# Thumb over the knob's top, index under it: a pinch.
	var thumb := PackedVector3Array([Vector3(-10, -2, KNOB_LEN + 10), Vector3(-6, -8, KNOB_LEN + 4), Vector3(0, -8, KNOB_LEN - 3), Vector3(4, -6, KNOB_LEN - 8)])
	kit.tube(thumb, PackedFloat32Array([6.2, 5.0, 4.6, 4.2]), 12, PackedColorArray([SKIN, SKIN_KNUCKLE, SKIN, SKIN]), Vector3(0, -1, 0), 0.85, true, true)
	var index := PackedVector3Array([Vector3(6, 4, KNOB_LEN + 8), Vector3(8, 8, KNOB_LEN + 1), Vector3(5, 8.5, KNOB_LEN - 5), Vector3(0, 6, KNOB_LEN - 8)])
	kit.tube(index, PackedFloat32Array([4.6, 4.3, 4.0, 3.7]), 12, PackedColorArray([SKIN_KNUCKLE, SKIN, SKIN_KNUCKLE, SKIN]), Vector3(1, 0, 0), 0.86, true, true)
	# The other three fingers curled into the palm.
	for k in 3:
		var y0 := 12.0 + 7.5 * k
		var curl := PackedVector3Array([Vector3(6, y0, KNOB_LEN + 9), Vector3(12, y0 + 1.5, KNOB_LEN + 3), Vector3(8, y0 + 2.5, KNOB_LEN - 2), Vector3(1, y0 + 2, KNOB_LEN + 1)])
		kit.tube(curl, PackedFloat32Array([4.3, 4.1, 3.9, 3.6]), 10, PackedColorArray([SKIN_KNUCKLE, SKIN_KNUCKLE, SKIN, SKIN]), Vector3(1, 0, 0), 0.86, true, true)
	kit.ellipsoid(Vector3(3.5, -9.2, KNOB_LEN - 6.5), Basis.IDENTITY, Vector3(2.6, 0.8, 3.0), NAIL, 10, 5)
	return kit.commit()


## The reel's still parts: foot on the seat, stem, body, side cover and the
## handle's boss on the left.
static func reel_body(seat_r: float) -> ArrayMesh:
	var kit := MeshKit.new()
	# Foot: a plate along the seat.
	kit.tube(PackedVector3Array([Vector3(-13, seat_r + 1.5, 0), Vector3(13, seat_r + 1.5, 0)]), PackedFloat32Array([2.4, 2.4]), 10, PackedColorArray([REEL_DARK]), Vector3(0, 1, 0), 0.45)
	# Stem: a blade down to the body, narrow seen from the side.
	kit.tube(PackedVector3Array([Vector3(0, seat_r + 2, 0), Vector3(-1, BODY_Y - 22, 0), Vector3(-3, BODY_Y - 10, 0)]), PackedFloat32Array([3.6, 3.4, 5.0]), 12, PackedColorArray([REEL_DARK]), Vector3(1, 0, 0), 0.55, false, false)
	# Body: the gearbox.
	kit.ellipsoid(Vector3(-3, BODY_Y, 0), Basis.IDENTITY, Vector3(15.0, 13.0, 11.0), REEL_DARK, 18, 10)
	# Side cover and the handle's boss on the left side.
	kit.lathe(Vector3(-3, BODY_Y, 0), Vector3(0, 0, 1), PackedVector2Array([Vector2(8.0, 0.0), Vector2(8.0, 9.5), Vector2(10.5, 8.5), Vector2(11.5, 6.0)]), 18, REEL_METAL)
	kit.lathe(Vector3(0, BODY_Y, 0), Vector3(0, 0, 1), PackedVector2Array([Vector2(11.0, 0.0), Vector2(11.0, 3.2), Vector2(HANDLE_Z, 2.6)]), 12, REEL_METAL)
	return kit.commit()


## The rotor: a cup round the spool's shaft, two arms and the line roller.
## Turned round x by the handle.
static func rotor() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.lathe(Vector3.ZERO, Vector3(1, 0, 0), PackedVector2Array([Vector2(0.0, 5.0), Vector2(2.0, 11.0), Vector2(8.0, 14.0), Vector2(12.0, 14.5), Vector2(12.5, 12.0)]), 20, REEL_DARK)
	for sgn: float in [-1.0, 1.0]:
		kit.tube(PackedVector3Array([Vector3(8, sgn * 13.5, 0), Vector3(16, sgn * 16.5, 0), Vector3(21, sgn * 17.0, 0)]), PackedFloat32Array([3.0, 2.4, 2.0]), 10, PackedColorArray([REEL_DARK]), Vector3(0, 0, 1), 0.6)
	# Line roller on one arm.
	kit.lathe(Vector3(21, 17.0, -2.5), Vector3(0, 0, 1), PackedVector2Array([Vector2(0, 2.4), Vector2(5, 2.4)]), 10, REEL_METAL)
	return kit.commit()


## The bail wire: half a ring in front of the spool from one arm to the
## other. Closed (for the retrieve) it lies forward; open, it folds back.
static func bail() -> ArrayMesh:
	var kit := MeshKit.new()
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		pts.append(Vector3(21.0 + sin(a) * 10.0, cos(a) * 17.0, sin(a) * 4.0))
		radii.append(0.9)
	kit.tube(pts, radii, 6, PackedColorArray([Color(0.82, 0.84, 0.88)]), Vector3(0, 0, 1))
	return kit.commit()


## The spool: skirt, the band of line, the front lip and the drag knob.
static func spool() -> ArrayMesh:
	var kit := MeshKit.new()
	var x0 := SPOOL_X.x
	var x1 := SPOOL_X.y
	kit.lathe(Vector3.ZERO, Vector3(1, 0, 0), PackedVector2Array([Vector2(x0, 14.0), Vector2(x0 + 1.0, 15.5), Vector2(x0 + 4.0, 15.5), Vector2(x0 + 4.5, 12.5)]), 24, REEL_GOLD)
	kit.lathe(Vector3.ZERO, Vector3(1, 0, 0), PackedVector2Array([Vector2(x0 + 4.4, 13.6), Vector2(x0 + 6.0, 14.0), Vector2(x1 - 4.0, 14.0), Vector2(x1 - 3.2, 13.6)]), 24, LINE_WHITE, false)
	kit.lathe(Vector3.ZERO, Vector3(1, 0, 0), PackedVector2Array([Vector2(x1 - 3.4, 13.0), Vector2(x1 - 2.6, 15.0), Vector2(x1, 15.0), Vector2(x1 + 0.6, 9.0)]), 24, REEL_GOLD)
	# Drag knob with grips round it.
	var knob := PackedVector2Array([Vector2(x1, 7.5), Vector2(x1 + 1.0, 7.8), Vector2(x1 + 6.0, 7.2), Vector2(x1 + 7.5, 4.0)])
	kit.lathe(Vector3.ZERO, Vector3(1, 0, 0), knob, 18, REEL_DARK)
	for k in 8:
		var a := TAU * k / 8.0
		var dir := Vector3(0, cos(a), sin(a))
		kit.tube(PackedVector3Array([Vector3(x1 + 1.5, 0, 0) + dir * 7.6, Vector3(x1 + 5.5, 0, 0) + dir * 7.2]), PackedFloat32Array([1.1, 1.0]), 6, PackedColorArray([KNOB_BLACK]), dir)
	return kit.commit()


## The handle: the arm out from its axis and the knob at its end, in the
## crank's frame (the axis is z, the arm along +x, the knob along +z).
static func handle() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.tube(PackedVector3Array([Vector3(-6, 0, 0), Vector3(CRANK_R * 0.5, 0.6, 0.5), Vector3(CRANK_R, 0, 1.0)]), PackedFloat32Array([2.8, 2.2, 2.4]), 10, PackedColorArray([REEL_METAL]), Vector3(0, 0, 1), 0.55)
	kit.lathe(Vector3(CRANK_R, 0, 0), Vector3(0, 0, 1), PackedVector2Array([Vector2(0.0, 2.2), Vector2(1.5, 4.0), Vector2(4.0, 5.2), Vector2(KNOB_LEN - 2.0, 5.0), Vector2(KNOB_LEN, 3.4)]), 16, KNOB_BLACK)
	return kit.commit()


## A guide: a ring with its dark insert on a frame of two legs down to the
## blank, the legs' feet bound with thread. In the guide's frame: x along
## the rod, y from the blank out through the ring; the blank's surface at
## the origin. `height` is the ring's centre above the blank.
static func guide(ring_r: float, height: float, blank_r: float) -> ArrayMesh:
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
		kit.lathe(Vector3(sgn * foot, -blank_r, 0), Vector3(1, 0, 0), PackedVector2Array([Vector2(-3.0, blank_r + 0.2), Vector2(-2.5, blank_r + 0.7), Vector2(2.5, blank_r + 0.7), Vector2(3.0, blank_r + 0.2)]), 10, Color(0.42, 0.08, 0.07), false)
	return kit.commit()
