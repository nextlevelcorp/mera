class_name FishModel
extends RefCounted
## The body of each species as one mesh at rest (2026-12-23), built from
## data/fish_looks.json: a lofted body with a mouth that opens, fins of real
## rays with a membrane between, and eyes. The mesh is one fish long: x runs
## from the snout (0) to the tip of the tail (1), y up to the back, z to its
## left. Fish3D bends it along a spine and lights it in shaders. Three
## surfaces: BODY (skin), FINS, EYES. Built once per species. Visual only.

const DATA := "res://data/fish_looks.json"
const SKIN_DIR := "res://assets/fish/"
const WARP := 0.72                 ## texture u = s ^ WARP (tools/fish/build_fish.py)
const SIDES := 28
const ROUND := ["needle", "eel"]     ## outlines as wide as they are high all the way back
const FIN_STEPS := 5
enum { BODY, FINS, EYES }
## How the body narrows from above: share of the snout-to-tail way, share of the width.
const WIDTH: Array = [[0.0, 0.16], [0.03, 0.36], [0.08, 0.62], [0.15, 0.85], [0.25, 0.98], [0.35, 1.0], [0.5, 0.93], [0.65, 0.7], [0.8, 0.42], [0.92, 0.2], [1.0, 0.1]]
## Rows of the body: close together at the mouth and the head.
const ROWS: Array[float] = [0.0, 0.004, 0.011, 0.022, 0.037, 0.055, 0.075, 0.097, 0.12, 0.145, 0.17, 0.195, 0.22, 0.25, 0.28, 0.315,
	0.35, 0.39, 0.43, 0.47, 0.51, 0.55, 0.59, 0.63, 0.67, 0.71, 0.75, 0.79, 0.825, 0.86, 0.89, 0.92, 0.95, 0.975, 1.0]

static var _data := {}
static var _models := {}

var mesh := ArrayMesh.new()
var look: Dictionary
var body := 0.84                   ## the tail base, as a share of the whole length
var hinge := Vector2.ZERO          ## the corner of the mouth, where the jaws turn
var gill := 0.25                   ## the edge of the gill cover, as a share of the body
var _outline: Dictionary
var _deep := 0.2                   ## the body's depth, in lengths of the fish
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _t := PackedFloat32Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


static func looks() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


## The model of a species; one it does not know looks like a horse mackerel.
static func of(id: String) -> FishModel:
	var species: Dictionary = looks()["species"]
	if not species.has(id):
		id = "istavrit"
	if not _models.has(id):
		_models[id] = FishModel.new(species[id])
	return _models[id]


func _init(record: Dictionary) -> void:
	look = record
	if is_squid():
		_build_squid()
		return
	_outline = looks()["outlines"][look["outline"]]
	var tail: Array = look["tail_fin"]
	var reach: float = tail[1] * (1.0 - minf(tail[3], 0.0))
	body = 1.0 / (1.0 + reach)
	_deep = float(look["depth"]) * body
	gill = float(look["pectoral"][0]) - 0.035
	var corner := float(look["mouth"][0])
	hinge = Vector2(corner * 1.04 * body, _mouth_y(1.0))
	_build_body(corner)
	_commit()
	_build_fins(tail)
	_commit()
	_build_eyes()
	_commit()


func is_squid() -> bool:
	return look.has("squid")


## Half the body's height above (+1) or below (-1) its axis at s, a share of
## the way from the snout to the tail base; in lengths of the fish.
func half_height(s: float, side: float) -> float:
	return maxf(_curve(_outline["top" if side > 0.0 else "bottom"], s), 0.0 if s > 0.02 else -1.0) * _deep


func half_width(s: float) -> float:
	var share := _curve(WIDTH, s)
	if look["outline"] in ROUND:
		share = _curve(_outline["top"], s) * 2.0
	return share * float(_outline["width"]) * _deep * 0.5


## The skin at s and an angle round the body (0 the back, PI the belly).
func skin_at(s: float, angle: float) -> Vector3:
	var up := cos(angle)
	return Vector3(s * body, half_height(s, up) * absf(up) * signf(up), half_width(s) * sin(angle))


## How far out the lips run, as a share of the body's width: the mouth's line
## lies on the skin, and the skin draws in towards the chin.
func _lip_width(t: float) -> float:
	var line := _mouth_y(t)
	var high := maxf(half_height(t * float(look["mouth"][0]), signf(line)), absf(line) * 1.04 + 0.0001)
	return sqrt(1.0 - pow(line / high, 2.0))


## The height of the closed mouth's line, t from the front (0) to the corner (1).
func _mouth_y(t: float) -> float:
	var front := (_curve(_outline["top"], 0.0) - _curve(_outline["bottom"], 0.0)) * 0.5
	var corner := float(look["mouth"][0])
	var low := -0.72 * _curve(_outline["bottom"], corner)
	return lerpf(front, maxf(float(look["mouth"][1]), low), pow(t, 1.2)) * _deep


func _build_body(corner: float) -> void:
	var rows := ROWS.size()
	# Rows INNER..0 line the mouth, then the rows of the body follow.
	const INNER := 3
	for j in rows + INNER:
		for k in SIDES:
			var a := TAU * k / SIDES
			var up := cos(a)
			var rim := corner * pow(1.0 - absf(up), 0.75)      # the lips run back to the corner
			var line := _mouth_y(rim / corner)
			var u := ROWS[maxi(j - INNER, 0)]
			var s := rim + (1.0 - rim) * u
			var p := skin_at(s, a)
			var lips := 1.0 - pow(1.0 - minf(u / 0.03, 1.0), 2.2)
			p.y = lerpf(line, p.y, lips)
			p.z *= lerpf(_lip_width(rim / corner), 1.0, lips)
			var inside := 0.0
			if j < INNER:
				inside = float(INNER - j) / INNER
				p.x = lerpf(p.x, corner * 1.5 * body, inside)
				p.z *= 1.0 - 0.45 * inside
				p.y = lerpf(p.y, hinge.y, inside)
				s = p.x / body
			var jaw := 1.0 - smoothstep(corner * 0.6, maxf(corner * 2.6, gill * 0.85), s)
			jaw *= smoothstep(0.0, 0.3, -up) if up < 0.0 else -0.25 * smoothstep(0.0, 0.3, up)
			_v.append(p)
			_uv.append(Vector2(pow(s, WARP), acos(clampf(up, -1.0, 1.0)) / PI))
			_uv2.append(Vector2(s, jaw))
			_c.append(Color(inside, 0.0, 0.0))
	# The body ends in a wedge over the roots of the tail's rays.
	for j in 3:
		var t := (j + 1) / 3.0
		for k in SIDES:
			var a := TAU * k / SIDES
			var p := skin_at(1.0, a)
			_v.append(Vector3(p.x + 0.030 * body * t * (1.0 - 0.45 * absf(cos(a))), p.y * (1.0 - 0.10 * t), p.z * sqrt(1.0 - t * 0.98)))
			_uv.append(Vector2(1.0, acos(clampf(cos(a), -1.0, 1.0)) / PI))
			_uv2.append(Vector2(1.0, 0.0))
			_c.append(Color(0.0, 0.0, t))
	_stitch(rows + INNER + 3, SIDES, true)
	if look.has("teeth"):
		for side in [-1.0, 1.0]:
			for jaw_up in [1.0, -1.0]:
				for q in 11:
					var t := 0.05 + 0.085 * q
					var a := acos(clampf(1.0 - pow(t, 1.0 / 0.75), 0.0, 1.0))
					var at := Vector3(t * corner * body, _mouth_y(t), side * half_width(t * corner) * sin(a) * _lip_width(t) * 0.93)
					_spike(at, Vector3(0.0, -jaw_up, 0.0), minf(corner * body * 0.05, half_height(t * corner, 1.0) * 0.45), minf(0.0022, half_height(t * corner, 1.0) * 0.2), Vector2(t * corner, -jaw_up * -1.0 if jaw_up < 0.0 else -0.25), Color(0, 1, 0))
	if look.has("spikes"):
		# A scorpionfish's armour: spines over the eyes, the cheek and the nape.
		for side in [-1.0, 1.0]:
			for q: Array in [[0.075, 0.55], [0.125, 0.42], [0.185, 0.40], [0.225, 0.55], [0.235, 1.25], [0.255, 1.55], [0.215, 1.75]]:
				var at := skin_at(q[0], q[1] * side)
				_spike(at, Vector3(0.75, cos(q[1]) * 0.9 + 0.15, side * sin(q[1])).normalized(), 0.034, 0.008, Vector2(q[0], 0.0), Color(0, 0, 0))


## A small cone from the skin at `at` along dir.
func _spike(at: Vector3, dir: Vector3, long: float, wide: float, uv2: Vector2, colour: Color) -> void:
	var a := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.UP).normalized()
	var b := dir.cross(a)
	var first := _v.size()
	for k in 4:
		var ang := TAU * k / 4
		_push(at + (a * cos(ang) + b * sin(ang)) * wide - dir * wide, a * cos(ang) + b * sin(ang), Vector2(pow(uv2.x, WARP), 0.3), uv2, colour)
	_push(at + dir * long, dir, Vector2(pow(uv2.x, WARP), 0.3), uv2, colour)
	for k in 4:
		_i.append_array(PackedInt32Array([first + k, first + 4, first + (k + 1) % 4]))


## Triangles over a grid of rows by columns, and normals from them.
func _stitch(rows: int, cols: int, round: bool, first := 0) -> void:
	for j in rows - 1:
		for k in cols if round else cols - 1:
			var a := first + j * cols + k
			var b := first + j * cols + (k + 1) % cols
			_i.append_array(PackedInt32Array([a, a + cols, b, b, a + cols, b + cols]))
	_n.resize(_v.size())
	for j in rows:
		for k in cols:
			var along := _v[first + mini(j + 1, rows - 1) * cols + k] - _v[first + maxi(j - 1, 0) * cols + k]
			var next := (k + 1) % cols if round else mini(k + 1, cols - 1)
			var prev := (k + cols - 1) % cols if round else maxi(k - 1, 0)
			var across := _v[first + j * cols + next] - _v[first + j * cols + prev]
			var normal := along.cross(across)
			_n[first + j * cols + k] = normal.normalized() if normal.length() > 1e-9 else Vector3.LEFT


func _push(p: Vector3, normal: Vector3, uv: Vector2, uv2: Vector2, colour: Color) -> void:
	_v.append(p)
	_n.append(normal)
	_uv.append(uv)
	_uv2.append(uv2)
	_c.append(colour)


# -------------------------------------------------------------------- the fins

func _build_fins(tail: Array) -> void:
	for f: Array in look["dorsal"]:
		_ridge_fin(f, 1.0, float(look["dorsal_len"]))
	for f: Array in look["anal"]:
		_ridge_fin(f, -1.0, float(look["anal_len"]))
	if look.has("finlets"):
		for side: float in [1.0, -1.0]:
			var n: int = look["finlets"][0 if side > 0.0 else 1]
			for q in n:
				var s := lerpf(0.765, 0.945, float(q) / (n - 1))
				_ridge_fin([s, s + 0.013, 4, 0, [1.0, 0.85, 0.5], 0.9], side, 0.032)
	_tail(tail)
	for side: float in [1.0, -1.0]:
		var p: Array = look["pectoral"]
		var up: float = clampf(float(p[1]) * 1.5, -0.85, 0.85)
		var root := skin_at(p[0], acos(up)) * Vector3(1, 1, side)
		_fan(root, float(p[2]) * body, 0.12, -deg_to_rad(p[3]), int(p[4]), side, 0.34, 0.5 if float(p[3]) < 40.0 else 0.12, 0.05 * _deep * (1.0 if float(p[3]) < 40.0 else 3.0))
		var v: Array = look["pelvic"]
		var under := skin_at(v[0], PI * 0.90) * Vector3(1, 1, side)
		_fan(under, float(v[1]) * body, -0.42, -0.95, 7, side, 0.22, 0.45, 0.004)
	if look.has("barbels"):
		for q in int(look["barbels"][0]):
			_barbel(skin_at(0.045, PI * (0.93 + 0.14 * q)), float(look["barbels"][1]) * body)


## A fin along the back (side +1) or under the belly (-1).
## f: [from, to, rays, spines among them, [length along it], lean].
func _ridge_fin(f: Array, side: float, longest: float) -> void:
	var n := int(f[2])
	var first := _v.size()
	for i in n:
		var t := float(i) / (n - 1)
		var s := lerpf(f[0], f[1], t)
		var root := Vector3(s * body, side * (half_height(s, side) - 0.012 * _deep), 0.0)
		var lean := float(f[5]) + 0.28 * t + 0.12
		var long := longest * body * _along(f[4], t)
		var spiny := 1.0 if i < int(f[3]) else 0.0
		for q in FIN_STEPS:
			var v := float(q) / (FIN_STEPS - 1)
			var a := lean + 0.30 * v * v * (1.0 - spiny * 0.6)
			_push(root + Vector3(sin(a), side * cos(a), 0.0) * long * v, Vector3(0, 0, 1), Vector2(i, v), Vector2(s * body, 0.0), Color(spiny, 0.0, 0.0))
	_grid(n, first)


func _grid(n: int, first: int) -> void:
	for i in n - 1:
		for q in FIN_STEPS - 1:
			var a := first + i * FIN_STEPS + q
			_i.append_array(PackedInt32Array([a, a + 1, a + FIN_STEPS, a + FIN_STEPS, a + 1, a + FIN_STEPS + 1]))


func _tail(tail: Array) -> void:
	var n := int(tail[4]) * 2 - 1
	var first := _v.size()
	var long := float(tail[1]) * body
	var span := float(tail[2]) * body
	var fork := float(tail[3])
	var lower := float(look.get("lower_lobe", 1.0))      # a shark's is short
	for i in n:
		var t := float(i) / (n - 1) * 2.0 - 1.0          # +1 the upper lobe
		var h := half_height(1.0, t) * 0.92
		var root := Vector3(body * 0.982, h * t, 0.0)
		var wing := pow(absf(t), 1.35 if fork > 0.0 else 1.8)
		var tip := Vector3(body + long * (1.0 - fork * (1.0 - wing)), span * signf(t) * pow(absf(t), 0.85), 0.0)
		if t < 0.0:
			tip = Vector3(lerpf(body, tip.x, lower), tip.y * lower, 0.0)
		var knee := root + Vector3(long * 0.34, (tip.y - root.y) * 0.52, 0.0)
		for q in FIN_STEPS:
			var v := float(q) / (FIN_STEPS - 1)
			_push(root.lerp(knee, v).lerp(knee.lerp(tip, v), v), Vector3(0, 0, 1), Vector2(i * 0.5, v), Vector2(body, 0.0), Color(0.0, 1.0, 0.0))
	_grid(n, first)


## A paired fin: rays from a root on the skin, from angle a0 to a1 (from
## straight back, up positive), held out from the body by `out`.
func _fan(root: Vector3, long: float, a0: float, a1: float, n: int, side: float, out: float, taper: float, base: float) -> void:
	var first := _v.size()
	for i in n:
		var t := float(i) / (n - 1)
		var a := lerpf(a0, a1, t)
		var dir := Vector3(cos(a) * cos(out), sin(a) * cos(out), side * sin(out))
		var ray := long * (1.0 - taper * pow(t, 1.1)) * (0.86 + 0.14 * sin(PI * minf(t * 2.0, 1.0)))
		for q in FIN_STEPS:
			var v := float(q) / (FIN_STEPS - 1)
			var bow := Vector3(0, 0, -side * 0.10 * ray * v * v)
			_push(root + Vector3(0.0, -base * t, 0.0) + dir * ray * v + bow, Vector3(-side * sin(out), 0.0, side * cos(out)), Vector2(i, v), Vector2(root.x, 0.0), Color(0.0, 0.5, 0.0))
	_grid(n, first)


## A feeler under the chin, hanging back.
func _barbel(root: Vector3, long: float) -> void:
	var first := _v.size()
	for i in 2:
		for q in FIN_STEPS:
			var v := float(q) / (FIN_STEPS - 1)
			var wide := 0.0035 * (1.0 - 0.75 * v) * (i * 2 - 1)
			_push(root + Vector3(long * 0.75 * v + wide * 0.4, -long * 0.42 * sin(v * 2.2) + wide, signf(root.z) * long * 0.10 * v), Vector3(0, 0, 1), Vector2(0.0, v), Vector2(root.x, 0.0), Color(1.0, 0.0, 1.0))
	_grid(2, first)


# -------------------------------------------------------------------- the eyes

func _build_eyes() -> void:
	var e: Array = look["eye"]
	var high := clampf(float(e[1]) / _curve(_outline["top"], e[0]), -0.9, 0.95)
	var angle := acos(high)
	var at := skin_at(e[0], angle)
	var normal := Vector3(0.0, high / maxf(half_height(e[0], 1.0), 0.001), sin(angle) / maxf(half_width(e[0]), 0.001)).normalized()
	normal = (normal + Vector3(-0.18, 0.0, 1.1)).normalized()
	for side: float in [1.0, -1.0]:
		var flip := Vector3(1, 1, side)
		_eye(at * flip, normal * flip, float(e[2]) * body)


func _eye(at: Vector3, normal: Vector3, r: float) -> void:
	var a := Vector3.RIGHT.slide(normal).normalized()
	var b := normal.cross(a)
	var first := _v.size()
	const AROUND := 18
	for ring in 5:
		var rho := float(ring) / 4.0
		for k in AROUND:
			var ang := TAU * k / AROUND
			var way := a * cos(ang) + b * sin(ang)
			var dome := sqrt(maxf(1.0 - rho * rho * 0.92, 0.0))
			_push(at + way * r * rho + normal * r * (0.62 * dome - 0.30), (way * rho * 0.75 + normal * dome).normalized(),
				Vector2(cos(ang), sin(ang)) * rho, Vector2(at.x, 0.0), Color(1, 1, 1))
	for ring in 4:
		for k in AROUND:
			var p := first + ring * AROUND + k
			var q := first + ring * AROUND + (k + 1) % AROUND
			_i.append_array(PackedInt32Array([p, q, p + AROUND, q, q + AROUND, p + AROUND]))


# ------------------------------------------------------------------- the squid

## Arms first (it is lifted by them), then the head, then the mantle with a
## fin on either side of its tip.
func _build_squid() -> void:
	body = 1.0
	gill = 2.0
	var profile: Array = [[0.262, 0.016], [0.268, 0.027], [0.285, 0.035], [0.31, 0.038], [0.335, 0.034], [0.36, 0.031], [0.352, 0.044], [0.350, 0.051], [0.355, 0.055]]
	const MANTLE: Array = [[0.355, 0.055], [0.42, 0.064], [0.50, 0.067], [0.60, 0.063], [0.70, 0.053], [0.80, 0.039], [0.90, 0.021], [0.97, 0.007], [1.0, 0.001]]
	for q in 22:
		var x := lerpf(0.37, 1.0, q / 21.0)
		profile.append([x, _curve(MANTLE, x)])
	for row: Array in profile:
		for k in SIDES:
			var a := TAU * k / SIDES
			_v.append(Vector3(row[0], cos(a) * row[1], sin(a) * row[1] * 0.92))
			_uv.append(Vector2(pow(row[0], WARP), acos(clampf(cos(a), -1.0, 1.0)) / PI))
			_uv2.append(Vector2(row[0], 0.0))
			_c.append(Color(0, 0, 0))
	_stitch(profile.size(), SIDES, true)
	for arm in 10:
		var tentacle := arm >= 8
		var a := TAU * (arm + 0.5) / 8.0 if not tentacle else PI * (0.42 + 0.0) * (1.0 if arm == 8 else -1.0)
		var from := Vector3(0.292, cos(a) * 0.022, sin(a) * 0.022)
		var long := 0.285 if tentacle else 0.170 + 0.022 * sin(arm * 2.3)
		var first := _v.size()
		const ROUND := 7
		for q in 9:
			var v := float(q) / 8.0
			var spread := 0.022 + 0.016 * sin(v * 2.6 + arm)
			var centre := Vector3(from.x - long * v, cos(a + 0.5 * v) * spread, sin(a + 0.5 * v) * spread)
			var r := lerpf(0.0085, 0.0015, v) if not tentacle else (0.0038 if v < 0.72 else 0.0085 * sin(PI * clampf((v - 0.66) / 0.38, 0.0, 1.0)) + 0.001)
			r *= smoothstep(-0.02, 0.10, v)
			for k in ROUND:
				var b := TAU * k / ROUND
				_push(centre + Vector3(0.0, cos(b), sin(b)) * r, Vector3(0.0, cos(b), sin(b)), Vector2(0.55 + 0.35 * v, 0.30 + 0.35 * absf(sin(b * 0.5))), Vector2(centre.x, 0.0), Color(0, 0, 0))
		for q in 8:
			for k in ROUND:
				var p := first + q * ROUND + k
				var o := first + q * ROUND + (k + 1) % ROUND
				_i.append_array(PackedInt32Array([p, o, p + ROUND, o, o + ROUND, p + ROUND]))
	_commit()
	for side: float in [1.0, -1.0]:
		var first := _v.size()
		const RAYS := 16
		for i in RAYS:
			var t := float(i) / (RAYS - 1)
			var x := lerpf(0.60, 0.995, t)
			var wide := 0.155 * pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), 0.8) * (1.0 - 0.25 * t)
			for q in FIN_STEPS:
				var v := float(q) / (FIN_STEPS - 1)
				_push(Vector3(x + 0.02 * v, 0.012, side * (0.012 + wide * v)), Vector3.UP, Vector2(0.0, v), Vector2(x, 0.0), Color(0.0, 0.0, 1.0))
		_grid(RAYS, first)
	_commit()
	for side: float in [1.0, -1.0]:
		_eye(Vector3(0.305, 0.006, side * 0.031), Vector3(-0.1, 0.05, side).normalized(), 0.021)
	_commit()


# ----------------------------------------------------------------------- tools

## The surface built so far goes into the mesh, with its tangents along the body.
func _commit() -> void:
	for k in _v.size():
		var n := _n[k]
		var t := Vector3.RIGHT.slide(n)
		t = t.normalized() if t.length() > 0.01 else Vector3.UP.slide(n).normalized()
		_t.append_array(PackedFloat32Array([t.x, t.y, t.z, -1.0 if _v[k].z > 0.0 else 1.0]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_TANGENT] = _t
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_INDEX] = _i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_t = PackedFloat32Array()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()


## A smooth line through control points [x, y], x rising.
static func _curve(points: Array, x: float) -> float:
	var n := points.size()
	if x <= float(points[0][0]):
		return points[0][1]
	for i in n - 1:
		if x <= float(points[i + 1][0]):
			var x0: float = points[i][0]
			var x1: float = points[i + 1][0]
			var y0: float = points[i][1]
			var y1: float = points[i + 1][1]
			var w := x1 - x0
			var slope := (y1 - y0) / w
			var m0 := slope if i == 0 else (y1 - float(points[i - 1][1])) / (x1 - float(points[i - 1][0]))
			var m1 := slope if i == n - 2 else (float(points[i + 2][1]) - y0) / (float(points[i + 2][0]) - x0)
			var t := (x - x0) / w
			var t2 := t * t
			var t3 := t2 * t
			return y0 * (2.0 * t3 - 3.0 * t2 + 1.0) + m0 * w * (t3 - 2.0 * t2 + t) + y1 * (3.0 * t2 - 2.0 * t3) + m1 * w * (t3 - t2)
	return points[n - 1][1]


## A value along evenly spaced numbers, t from 0 to 1.
static func _along(values: Array, t: float) -> float:
	var f := t * (values.size() - 1)
	var i := mini(int(f), values.size() - 2)
	return lerpf(values[i], values[i + 1], f - i)
