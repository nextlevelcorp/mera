class_name Hand3D
extends Node3D
## One of the angler's own hands as a jointed, skinned shape (owner,
## 2026-12-20: "the hands and their movements should be more realistic").
## The hand is modelled open and flat, the way anatomy books draw it, with a
## bone for the palm and three for each finger and the thumb; the skin bends
## smoothly round each joint, so a finger curls the way a real one does,
## with knuckles, creases and nails, instead of being a fixed bent tube.
## Rig3D places the hand and sets its joints every frame. Visual only.
##
## Hand space, in the rig's part units (about 2 mm): origin at the wrist,
## +y along the hand to the fingers, +z out of the back of the hand, +x to
## the right as seen from above with the palm down (the little finger's side
## of a right hand, the thumb's side of a left one).

## Skin and nail tones (sRGB).
const SKIN_BACK := Color(0.64, 0.43, 0.33)
const SKIN_PALM := Color(0.74, 0.52, 0.42)
const SKIN_CREASE := Color(0.50, 0.31, 0.24)
const SKIN_KNUCKLE := Color(0.62, 0.39, 0.31)
const SKIN_TIP := Color(0.76, 0.49, 0.41)
const NAIL := Color(0.80, 0.63, 0.58)
const NAIL_EDGE := Color(0.90, 0.84, 0.78)

## The fingers, index to little: the knuckle's place across the hand (x for
## a right hand) and along it, the three bones' lengths and the radius at
## the knuckle, the two finger joints and the tip.
const FINGERS := [
	{"x": -14.5, "y": 45.0, "bones": [20.0, 12.0, 9.0], "r": [4.7, 4.3, 3.9, 3.3]},
	{"x": -4.8, "y": 46.5, "bones": [22.0, 13.5, 9.5], "r": [4.9, 4.5, 4.0, 3.5]},
	{"x": 4.8, "y": 44.5, "bones": [20.5, 13.0, 9.0], "r": [4.6, 4.2, 3.8, 3.3]},
	{"x": 13.5, "y": 40.5, "bones": [16.0, 9.5, 8.0], "r": [4.1, 3.7, 3.3, 2.9]},
]
## The thumb: its base joint near the wrist on the palm's side, the way it
## points in the open hand, its three bones and radii, and the way its nail
## faces.
const THUMB := {
	"base": Vector3(-11.5, 11.0, -3.5), "dir": Vector3(-0.5, 0.75, -0.43),
	"bones": [17.0, 14.5, 11.0], "r": [6.6, 5.5, 5.0, 4.3], "nail": Vector3(-0.8, 0.1, 0.6),
}
const FINGER_FLAT := 0.86     ## a finger is a little wider than it is deep
const JOINT_FULL := 1.06      ## a finger is this much fuller at its joints
## The knuckles' line slants back towards the little finger: this much
## along the hand per unit across it.
const KNUCKLE_SLANT := 0.16
const PIP_SHARE := 0.7        ## the last joint bends this share of the middle one
const INDEX := 0
const MIDDLE := 1
const RING := 2
const LITTLE := 3
const THUMB_ID := 4

var side := 1                 ## 1 for the right hand, -1 for the left
var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var _rest: Array[Transform3D] = []   ## each bone's rest, in hand space
var _lengths: Array = []             ## per chain (fingers then thumb): three bone lengths
var _radii: Array = []               ## per chain: four radii


func _init(p_side: int, material: Material) -> void:
	side = p_side
	for f: Dictionary in FINGERS:
		_lengths.append(f["bones"])
		_radii.append(f["r"])
	_lengths.append(THUMB["bones"])
	_radii.append(THUMB["r"])
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	_build_skeleton()
	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = _build_mesh()
	mesh_instance.material_override = material
	# The hands move every frame; skip the bounds test.
	mesh_instance.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	var skin := Skin.new()
	for b in _rest.size():
		skin.add_bind(b, _rest[b].affine_inverse())
	mesh_instance.skin = skin
	skeleton.add_child(mesh_instance)
	mesh_instance.skeleton = NodePath("..")


# ------------------------------------------------------------------ anatomy

## The bones of chain c (0-3 fingers, 4 thumb), from the hand out.
static func bones_of(c: int) -> PackedInt32Array:
	var b := 1 + 3 * c
	return PackedInt32Array([b, b + 1, b + 2])


static func bone_count() -> int:
	return 16


## Where chain c starts, in hand space: a finger's knuckle or the thumb's base.
func base_of(c: int) -> Vector3:
	return _rest[bones_of(c)[0]].origin


func lengths_of(c: int) -> Array:
	return _lengths[c]


func radii_of(c: int) -> Array:
	return _radii[c]


func _thumb_basis() -> Basis:
	var y: Vector3 = (THUMB["dir"] as Vector3) * Vector3(side, 1, 1)
	y = y.normalized()
	var hint: Vector3 = (THUMB["nail"] as Vector3) * Vector3(side, 1, 1)
	var z := (hint - y * hint.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _build_skeleton() -> void:
	skeleton.add_bone("hand")
	_rest.append(Transform3D.IDENTITY)
	var names := ["index", "middle", "ring", "little", "thumb"]
	for c in 5:
		var basis := Basis.IDENTITY
		var origin := Vector3.ZERO
		if c < 4:
			var f: Dictionary = FINGERS[c]
			origin = Vector3(float(f["x"]) * side, float(f["y"]), 0.0)
		else:
			basis = _thumb_basis()
			origin = (THUMB["base"] as Vector3) * Vector3(side, 1, 1)
		var parent := 0
		var lengths: Array = _lengths[c]
		for k in 3:
			var b := skeleton.add_bone("%s_%d" % [names[c], k])
			skeleton.set_bone_parent(b, parent)
			var local := Transform3D(basis, origin) if k == 0 else Transform3D(Basis.IDENTITY, Vector3(0.0, float(lengths[k - 1]), 0.0))
			skeleton.set_bone_rest(b, local)
			_rest.append(_rest[parent] * local)
			parent = b
	skeleton.reset_bone_poses()


# ------------------------------------------------------------------ posing

## Chain c's joints in hand space for the given angles (radians): x turns
## the first bone towards the thumb's side, y, z, w bend the three joints
## towards the palm. Returns base, two joints and the tip.
func points_for(c: int, a: Vector4) -> PackedVector3Array:
	var ids := bones_of(c)
	var lengths: Array = _lengths[c]
	var g: Basis = _rest[ids[0]].basis * Basis(Vector3.BACK, side * a.x) * Basis(Vector3.RIGHT, -a.y)
	var p: Vector3 = _rest[ids[0]].origin
	var pts := PackedVector3Array([p])
	var bends := [a.z, a.w]
	for k in 3:
		p += g.y * float(lengths[k])
		pts.append(p)
		if k < 2:
			g = g * Basis(Vector3.RIGHT, -float(bends[k]))
	return pts


## Poses chain c by angles (see points_for).
func pose_angles(c: int, a: Vector4) -> void:
	var ids := bones_of(c)
	var r0: Basis = skeleton.get_bone_rest(ids[0]).basis
	skeleton.set_bone_pose_rotation(ids[0], (r0 * Basis(Vector3.BACK, side * a.x) * Basis(Vector3.RIGHT, -a.y)).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(ids[1], Quaternion(Vector3.RIGHT, -a.z))
	skeleton.set_bone_pose_rotation(ids[2], Quaternion(Vector3.RIGHT, -a.w))


## Poses chain c so each bone points at the next of `pts` (base, two
## joints, tip, in hand space); the bones keep their lengths.
func pose_points(c: int, pts: PackedVector3Array) -> void:
	var ids := bones_of(c)
	var lengths: Array = _lengths[c]
	var parent := Basis.IDENTITY
	var origin: Vector3 = _rest[ids[0]].origin
	for k in 3:
		var rest_local: Basis = skeleton.get_bone_rest(ids[k]).basis
		var now := parent * rest_local
		var want := pts[k + 1] - origin
		var g := now
		if want.length_squared() > 1e-8:
			g = Basis(Quaternion(now.y.normalized(), want.normalized())) * now
		skeleton.set_bone_pose_rotation(ids[k], (parent.transposed() * g).get_rotation_quaternion())
		parent = g
		origin += g.y * float(lengths[k])


## How far chain c bends round a bar (axis through `at` along `dir`, of
## radius bar_r) without passing into it: each joint bends as far as it can
## in turn, the last joint following the middle one. Returns the angles as
## for points_for (no turn towards the thumb).
func grip_angles(c: int, at: Vector3, dir: Vector3, bar_r: float) -> Vector4:
	var r: Array = _radii[c]
	var a := Vector4.ZERO
	var clear := func(angles: Vector4, upto: int) -> bool:
		var pts := points_for(c, angles)
		for k in upto:
			var seg_r := maxf(float(r[k]), float(r[k + 1])) * JOINT_FULL * (0.5 + 0.5 * FINGER_FLAT)
			if seg_line_distance(pts[k], pts[k + 1], at, dir) < bar_r + seg_r:
				return false
		return true
	a.y = _largest(0.0, deg_to_rad(90.0), func(t: float) -> bool: return clear.call(Vector4(0.0, t, 0.0, 0.0), 1))
	var y := a.y
	a.z = _largest(0.0, deg_to_rad(110.0), func(t: float) -> bool: return clear.call(Vector4(0.0, y, t, t * PIP_SHARE), 3))
	a.w = a.z * PIP_SHARE
	return a


## The largest value in [lo, hi] for which ok holds (ok(lo) assumed).
static func _largest(lo: float, hi: float, ok: Callable) -> float:
	if ok.call(hi):
		return hi
	for i in 14:
		var mid := (lo + hi) * 0.5
		if ok.call(mid):
			lo = mid
		else:
			hi = mid
	return lo


## Distance from segment p-q to the line through `at` along unit `dir`.
static func seg_line_distance(p: Vector3, q: Vector3, at: Vector3, dir: Vector3) -> float:
	var pp := (p - at) - dir * (p - at).dot(dir)
	var d := q - p
	var dd := d - dir * d.dot(dir)
	var l2 := dd.length_squared()
	var t := 0.0 if l2 < 1e-9 else clampf(-pp.dot(dd) / l2, 0.0, 1.0)
	return (pp + dd * t).length()


## Chain c reaching its tip to `target` (hand space), the middle joint
## bending away from `pole`'s side: two-bone reach with the last joint bent
## by `tip_bend` radians. Returns base, two joints, tip.
func reach_points(c: int, target: Vector3, pole: Vector3, tip_bend: float) -> PackedVector3Array:
	var lengths: Array = _lengths[c]
	var base := base_of(c)
	var l1 := float(lengths[0])
	var l2 := float(lengths[1]) + float(lengths[2]) * cos(tip_bend * 0.5)
	var to := target - base
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.01)
	var fwd := to.normalized() if to.length_squared() > 1e-8 else Vector3.UP
	var up := (pole - fwd * pole.dot(fwd))
	up = up.normalized() if up.length_squared() > 1e-8 else fwd.cross(Vector3.RIGHT).normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var a := acos(cos_a)
	var j1 := base + (fwd * cos(a) + up * sin(a)) * l1
	var tip := base + fwd * d
	var mid_dir := (tip - j1).normalized()
	var j2 := j1 + mid_dir.rotated(fwd.cross(up).normalized(), -tip_bend * 0.5) * float(lengths[1])
	return PackedVector3Array([base, j1, j2, tip])


## Chain c laid along a path: the first two bones reach the second joint to
## `joint` (bending towards `pole`), the last bone points at `tip`.
func lay_points(c: int, joint: Vector3, tip: Vector3, pole: Vector3) -> PackedVector3Array:
	var lengths: Array = _lengths[c]
	var base := base_of(c)
	var l1 := float(lengths[0])
	var l2 := float(lengths[1])
	var to := joint - base
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.01)
	var fwd := to.normalized() if to.length_squared() > 1e-8 else Vector3.UP
	var up := (pole - fwd * pole.dot(fwd))
	up = up.normalized() if up.length_squared() > 1e-8 else fwd.cross(Vector3.RIGHT).normalized()
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var j1 := base + (fwd * cos(a) + up * sin(a)) * l1
	var j2 := base + fwd * d
	var last := (tip - j2)
	last = last.normalized() if last.length_squared() > 1e-8 else fwd
	return PackedVector3Array([base, j1, j2, j2 + last * float(lengths[2])])


## A rigid placement taking hand space onto another frame: the line through
## `at` along `dir` goes to the line through `to_at` along `to_dir`, and the
## direction `out` (square to dir) to `to_out`.
static func place(at: Vector3, dir: Vector3, out: Vector3, to_at: Vector3, to_dir: Vector3, to_out: Vector3) -> Transform3D:
	var a := dir.normalized()
	var o := (out - a * out.dot(a)).normalized()
	var ta := to_dir.normalized()
	var to := (to_out - ta * to_out.dot(ta)).normalized()
	var b := Basis(a, o, a.cross(o)).orthonormalized()
	var tb := Basis(ta, to, ta.cross(to)).orthonormalized()
	var r := tb * b.transposed()
	return Transform3D(r, to_at - r * at)


## The skin's points as the skeleton now bends them (for checks).
func skinned_points() -> PackedVector3Array:
	var arrays := mesh_instance.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var now: Array[Transform3D] = []
	for b in _rest.size():
		now.append(skeleton.get_bone_global_pose(b) * _rest[b].affine_inverse())
	var out := PackedVector3Array()
	out.resize(verts.size())
	for i in verts.size():
		var p := Vector3.ZERO
		for k in 4:
			var w := weights[i * 4 + k]
			if w > 0.0:
				p += (now[bones[i * 4 + k]] * verts[i]) * w
		out[i] = p
	return out


# ------------------------------------------------------------------ building

var _kit := MeshKit.new()
var _bone_ids := PackedInt32Array()
var _bone_w := PackedFloat32Array()


func _build_mesh() -> ArrayMesh:
	_kit.clear()
	_palm()
	for c in 4:
		_finger(c)
	_thumb()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _kit.verts
	arrays[Mesh.ARRAY_NORMAL] = _kit.normals
	arrays[Mesh.ARRAY_COLOR] = _kit.colors
	# The rest shape for the skin's relief (skin.gdshader): x and y in UV; z
	# and how much the skin faces sideways in UV2.
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in _kit.verts.size():
		var p := _kit.verts[i]
		var n := _kit.normals[i]
		uv.append(Vector2(p.x, p.y))
		uv2.append(Vector2(p.z, n.x * n.x / maxf(n.x * n.x + n.z * n.z, 1e-4)))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = _kit.indices
	arrays[Mesh.ARRAY_BONES] = _bone_ids
	arrays[Mesh.ARRAY_WEIGHTS] = _bone_w
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Gives the vertices added since `from` their weights (from `weigh`, which
## returns [bone ids, weights] for a rest point) and their colour (from
## `tone`, given the point and its normal).
func _finish(from: int, weigh: Callable, tone: Callable) -> void:
	for i in range(from, _kit.verts.size()):
		var p := _kit.verts[i]
		var wb: Array = weigh.call(p)
		var ids: Array = wb[0]
		var ws: Array = wb[1]
		for k in 4:
			_bone_ids.append(int(ids[k]) if k < ids.size() else 0)
			_bone_w.append(float(ws[k]) if k < ws.size() else 0.0)
		_kit.colors[i] = tone.call(p, _kit.normals[i])


## Back of the hand towards palm: the side the normal faces.
static func _skin(n: Vector3) -> Color:
	return SKIN_PALM.lerp(SKIN_BACK, smoothstep(-0.35, 0.45, n.z))


## The palm and the wrist: a rounded slab, widest across the knuckles, with
## the pads under the thumb and the little finger.
func _palm() -> void:
	var rows := [
		# y, half width, half depth, centre x (right hand), centre z
		[-8.0, 12.0, 7.4, -0.5, 0.2], [-2.0, 12.2, 7.4, -0.6, 0.2], [5.0, 14.2, 7.8, -1.0, 0.0],
		[14.0, 16.8, 8.0, -1.0, -0.4], [24.0, 18.4, 7.8, -0.7, -0.4], [33.0, 19.2, 7.2, -0.5, -0.2],
		[40.0, 19.2, 6.6, -0.5, -0.2], [46.0, 17.8, 5.6, -0.5, -0.9],
		# The webs between the fingers, on the palm's side.
		[50.5, 16.0, 3.4, -0.5, -2.8],
	]
	var from := _kit.verts.size()
	_loft(rows, 24)
	_finish(from, _weigh_palm, func(_p: Vector3, n: Vector3) -> Color: return _skin(n))
	# Pads at the heel of the hand, under the thumb and the little finger.
	from = _kit.verts.size()
	var th := _thumb_basis()
	_kit.ellipsoid(Vector3(-9.5 * side, 17.0, -4.6), Basis(th.x, th.y, th.z), Vector3(8.5, 14.0, 6.8), SKIN_PALM, 14, 8)
	var thumb_meta := bones_of(THUMB_ID)[0]
	_finish(from, func(_p: Vector3) -> Array: return [[0, thumb_meta], [0.55, 0.45]], func(_p: Vector3, n: Vector3) -> Color: return _skin(n))
	from = _kit.verts.size()
	_kit.ellipsoid(Vector3(10.5 * side, 16.0, -4.4), Basis.IDENTITY, Vector3(6.8, 12.5, 4.6), SKIN_PALM, 12, 8)
	_finish(from, func(_p: Vector3) -> Array: return [[0], [1.0]], func(_p: Vector3, n: Vector3) -> Color: return _skin(n))


## Weights for the palm: the hand's bone, handing over to the nearest two
## fingers along the knuckles.
func _weigh_palm(p: Vector3) -> Array:
	var t := smoothstep(36.0, 51.0, p.y) * 0.75
	if t <= 0.0:
		return [[0], [1.0]]
	# The fingers either side of p across the hand.
	var xs: Array[float] = []
	for f: Dictionary in FINGERS:
		xs.append(float(f["x"]) * side)
	var order := [0, 1, 2, 3] if side > 0 else [3, 2, 1, 0]
	var lo: int = order[0]
	var hi: int = order[0]
	var u := 0.0
	if p.x <= xs[order[0]]:
		lo = order[0]
		hi = order[0]
	elif p.x >= xs[order[3]]:
		lo = order[3]
		hi = order[3]
	else:
		for k in 3:
			var a: int = order[k]
			var b: int = order[k + 1]
			if p.x >= xs[a] and p.x <= xs[b]:
				lo = a
				hi = b
				u = (p.x - xs[a]) / maxf(xs[b] - xs[a], 1e-4)
				break
	var b_lo := bones_of(lo)[0]
	var b_hi := bones_of(hi)[0]
	if lo == hi:
		return [[0, b_lo], [1.0 - t, t]]
	return [[0, b_lo, b_hi], [1.0 - t, t * (1.0 - u), t * u]]


## A finger along +y from inside the palm to its rounded tip, its knuckles
## raised, its nail on the last bone.
func _finger(c: int) -> void:
	var f: Dictionary = FINGERS[c]
	var x := float(f["x"]) * side
	var y0 := float(f["y"])
	var lengths: Array = f["bones"]
	var r: Array = f["r"]
	var l1 := float(lengths[0])
	var l2 := float(lengths[1])
	var l3 := float(lengths[2])
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var along := [-7.0, -3.5, 0.0, 3.0, 7.0, 12.0, l1 - 3.5, l1 - 1.2, l1, l1 + 1.4, l1 + 4.0, l1 + l2 * 0.6,
			l1 + l2 - 1.2, l1 + l2, l1 + l2 + 1.0, l1 + l2 + l3 * 0.45, l1 + l2 + l3]
	for s: float in along:
		centres.append(Vector3(x, y0 + s, 0.0))
		radii.append(_finger_r(s, lengths, r))
	var from := _kit.verts.size()
	_kit.tube(centres, radii, 14, PackedColorArray([SKIN_BACK]), Vector3.BACK, FINGER_FLAT, false, true)
	var ids := bones_of(c)
	var weigh := func(p: Vector3) -> Array: return _weigh_chain(p.y - y0, l1, l2, ids)
	var tone := func(p: Vector3, n: Vector3) -> Color: return _finger_tone(p.y - y0, n, l1, l2, l3)
	_finish(from, weigh, tone)
	# Knuckles: the big one where the finger leaves the hand, a smaller one
	# at the middle joint.
	from = _kit.verts.size()
	_kit.ellipsoid(Vector3(x, y0 + 0.5, float(r[0]) * 0.8), Basis.IDENTITY, Vector3(float(r[0]) * 0.86, 4.2, 2.8), SKIN_KNUCKLE, 12, 7)
	_kit.ellipsoid(Vector3(x, y0 + l1 + 0.3, float(r[1]) * FINGER_FLAT * 0.55), Basis.IDENTITY, Vector3(float(r[1]) * 0.78, 3.0, 2.2), SKIN_KNUCKLE, 10, 6)
	_finish(from, weigh, func(_p: Vector3, n: Vector3) -> Color: return SKIN_KNUCKLE.lerp(SKIN_PALM, smoothstep(0.2, -0.6, n.z)))
	# The nail, on the back of the last bone, its free edge paler.
	var tip_r := float(r[3])
	var nail_y := y0 + l1 + l2 + l3 * 0.5
	from = _kit.verts.size()
	_kit.ellipsoid(Vector3(x, nail_y, tip_r * FINGER_FLAT - 0.35), Basis.IDENTITY, Vector3(tip_r * 0.74, l3 * 0.5, 0.95), NAIL, 12, 6)
	var dist := ids[2]
	_finish(from, func(_p: Vector3) -> Array: return [[dist], [1.0]], func(p: Vector3, _n: Vector3) -> Color: return NAIL_EDGE if p.y > nail_y + l3 * 0.32 else NAIL)


## A finger's radius at s along it from the knuckle: tapering to the tip,
## slightly fuller at each joint.
static func _finger_r(s: float, lengths: Array, r: Array) -> float:
	var l1 := float(lengths[0])
	var l2 := float(lengths[1])
	var l3 := float(lengths[2])
	var base: float
	if s <= 0.0:
		base = float(r[0]) * (1.0 + 0.05 * clampf(-s / 6.0, 0.0, 1.0))
	elif s <= l1:
		base = lerpf(float(r[0]), float(r[1]), s / l1)
	elif s <= l1 + l2:
		base = lerpf(float(r[1]), float(r[2]), (s - l1) / l2)
	else:
		base = lerpf(float(r[2]), float(r[3]), clampf((s - l1 - l2) / l3, 0.0, 1.0))
	var joint := 0.0
	for at: float in [l1, l1 + l2]:
		joint = maxf(joint, 1.0 - absf(s - at) / 2.2)
	# The flesh between the joints slims a touch.
	return base * (1.0 + (JOINT_FULL - 1.0) * joint)


## Weights along a finger or the thumb: the hand, then each bone in turn,
## blended over a few units round each joint so the skin bends smoothly.
static func _weigh_chain(s: float, l1: float, l2: float, ids: PackedInt32Array) -> Array:
	var t0 := smoothstep(-4.0, 3.0, s)
	var t1 := smoothstep(l1 - 2.5, l1 + 2.5, s)
	var t2 := smoothstep(l1 + l2 - 2.0, l1 + l2 + 2.0, s)
	return [[0, ids[0], ids[1], ids[2]], [1.0 - t0, t0 * (1.0 - t1), t1 * (1.0 - t2), t2]]


## A finger's colour: back or palm by the normal, darker creases across the
## back of each joint, a pinker pad at the tip.
static func _finger_tone(s: float, n: Vector3, l1: float, l2: float, l3: float) -> Color:
	var c := _skin(n)
	for at: float in [l1, l1 + l2]:
		var band := clampf(1.0 - absf(s - at) / 1.3, 0.0, 1.0)
		if n.z > 0.15:
			c = c.lerp(SKIN_CREASE, band * 0.55)
		elif n.z < -0.2:
			c = c.lerp(SKIN_CREASE, band * 0.3)
	var tip := smoothstep(l1 + l2 + l3 * 0.3, l1 + l2 + l3, s)
	return c.lerp(SKIN_TIP, tip * 0.5)


## The thumb, from inside the pad at its base to its tip, with its nail.
func _thumb() -> void:
	var b := _thumb_basis()
	var base := (THUMB["base"] as Vector3) * Vector3(side, 1, 1)
	var lengths: Array = THUMB["bones"]
	var r: Array = THUMB["r"]
	var l1 := float(lengths[0])
	var l2 := float(lengths[1])
	var l3 := float(lengths[2])
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var along := [-5.0, 0.0, 5.0, 10.0, l1 - 2.0, l1, l1 + 2.0, l1 + l2 * 0.55, l1 + l2 - 1.0, l1 + l2,
			l1 + l2 + 1.0, l1 + l2 + l3 * 0.5, l1 + l2 + l3]
	for s: float in along:
		centres.append(base + b.y * s)
		var rr: float
		if s <= l1:
			rr = lerpf(float(r[0]), float(r[1]), clampf(s / l1, 0.0, 1.0))
		elif s <= l1 + l2:
			rr = lerpf(float(r[1]), float(r[2]), (s - l1) / l2)
		else:
			rr = lerpf(float(r[2]), float(r[3]), clampf((s - l1 - l2) / l3, 0.0, 1.0))
		radii.append(rr)
	var from := _kit.verts.size()
	_kit.tube(centres, radii, 14, PackedColorArray([SKIN_BACK]), b.z, 0.84, false, true)
	var ids := bones_of(THUMB_ID)
	# The thumb's normal against its own back (its nail side), not the hand's.
	var weigh := func(p: Vector3) -> Array: return _weigh_chain((p - base).dot(b.y), l1, l2, ids)
	var tone := func(p: Vector3, n: Vector3) -> Color: return _finger_tone((p - base).dot(b.y), Vector3(0, 0, n.dot(b.z)), l1, l2, l3)
	_finish(from, weigh, tone)
	var tip_r := float(r[3])
	var nail_s := l1 + l2 + l3 * 0.5
	from = _kit.verts.size()
	_kit.ellipsoid(base + b.y * nail_s + b.z * (tip_r * 0.84 - 0.35), b, Vector3(tip_r * 0.78, l3 * 0.5, 1.0), NAIL, 12, 6)
	var dist := ids[2]
	_finish(from, func(_p: Vector3) -> Array: return [[dist], [1.0]], func(p: Vector3, _n: Vector3) -> Color: return NAIL_EDGE if (p - base).dot(b.y) > nail_s + l3 * 0.32 else NAIL)


## A lofted slab through rows of [y, half width, half depth, centre x,
## centre z], its sections rounded rectangles, closed at both ends; normals
## from the faces.
func _loft(rows: Array, sides: int) -> void:
	var base := _kit.verts.size()
	var n := rows.size()
	# The back of the hand is domed, the palm flatter.
	const EXP_BACK := 2.0
	const EXP_PALM := 2.5
	var ring_pts: Array[PackedVector3Array] = []
	for row: Array in rows:
		var pts := PackedVector3Array()
		var ry := float(row[0])
		for k in sides:
			var t := TAU * float(k) / sides
			# The same turn as MeshKit's tubes, so the faces point outwards.
			var cx := -cos(t)
			var sz := sin(t)
			var e := EXP_BACK if sz > 0.0 else EXP_PALM
			var px := signf(cx) * pow(absf(cx), 2.0 / e) * float(row[1])
			var pz := signf(sz) * pow(absf(sz), 2.0 / e) * float(row[2])
			# The far rows follow the knuckles' slant.
			var x := float(row[3]) * side + px
			var y := ry - KNUCKLE_SLANT * x * side * smoothstep(28.0, 46.0, ry)
			# On the back, a low ridge over each long bone of the hand,
			# rising from the wrist towards its knuckle.
			if pz > 0.0:
				var ridge := 0.0
				for f: Dictionary in FINGERS:
					var dx := (x - float(f["x"]) * side) / 3.2
					ridge += exp(-dx * dx)
				pz += 0.7 * ridge * smoothstep(8.0, 38.0, ry) * clampf(sz * 1.6, 0.0, 1.0)
			pts.append(Vector3(x, y, float(row[4]) + pz))
		ring_pts.append(pts)
	for pts in ring_pts:
		for p in pts:
			_kit.verts.append(p)
			_kit.normals.append(Vector3.ZERO)
			_kit.colors.append(SKIN_BACK)
	for i in n - 1:
		for k in sides:
			var a := base + i * sides + k
			var b := base + i * sides + (k + 1) % sides
			_kit.indices.append_array(PackedInt32Array([a, a + sides, b, b, a + sides, b + sides]))
	# Close each end with a fan round its centre.
	for end in 2:
		var ring := 0 if end == 0 else n - 1
		var row: Array = rows[ring]
		var centre := _kit.verts.size()
		var push := -2.5 if end == 0 else 3.5
		_kit.verts.append(Vector3(float(row[3]) * side, float(row[0]) + push, float(row[4])))
		_kit.normals.append(Vector3.ZERO)
		_kit.colors.append(SKIN_BACK)
		for k in sides:
			var a := base + ring * sides + k
			var b := base + ring * sides + (k + 1) % sides
			_kit.indices.append_array(PackedInt32Array([centre, a, b] if end == 0 else [centre, b, a]))
	_face_normals(base)


## Smooth normals for the vertices from `base` on, from the triangles that
## use them.
func _face_normals(base: int) -> void:
	var acc := {}
	var i := 0
	while i < _kit.indices.size():
		var a := _kit.indices[i]
		var b := _kit.indices[i + 1]
		var c := _kit.indices[i + 2]
		i += 3
		if a < base and b < base and c < base:
			continue
		# Front faces turn clockwise, so the outward normal is this way round.
		var nrm := (_kit.verts[c] - _kit.verts[a]).cross(_kit.verts[b] - _kit.verts[a])
		for v in [a, b, c]:
			if v >= base:
				_kit.normals[v] += nrm
	for v in range(base, _kit.verts.size()):
		var nv := _kit.normals[v]
		_kit.normals[v] = nv.normalized() if nv.length_squared() > 1e-12 else Vector3.BACK
