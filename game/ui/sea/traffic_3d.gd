class_name Traffic3D
extends Node3D
## Draws SeaTraffic's boats: one mesh each, built in code, flat shaded. Bow
## towards +X. Generic craft, no real vessel is modelled.

const SHADER := preload("res://ui/sea/boat_far.gdshader")
const WHITE := Color(0.90, 0.90, 0.87)
const GLASS := Color(0.10, 0.14, 0.18)
const WARM := Color(1.0, 0.78, 0.45, 0.0)    ## alpha 0: a lamp
const PORT := Color(1.0, 0.12, 0.08, 0.0)
const STARBOARD := Color(0.1, 1.0, 0.35, 0.0)

static var _models := {}

var _mat := ShaderMaterial.new()
var _shown: Array[MeshInstance3D] = []


func _init() -> void:
	_mat.shader = SHADER


## mist: how thick it is for each metre (WaterView.SKIES).
func set_air(colour: Color, dark: float, mist: float) -> void:
	_mat.set_shader_parameter("clear_m", 2600.0 / (1.0 + 400.0 * mist))
	_mat.set_shader_parameter("air", colour)
	_mat.set_shader_parameter("lamps", dark)


func pose(boats: Array[Dictionary], chop: float) -> void:
	while _shown.size() < boats.size():
		var mi := MeshInstance3D.new()
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_shown.append(mi)
	for i in _shown.size():
		_shown[i].visible = i < boats.size()
		if i >= boats.size():
			continue
		var b: Dictionary = boats[i]
		_shown[i].mesh = model(b["kind"])
		var t: float = b["rock"]
		var lively := (0.25 + chop) * 9.0 / float(SeaTraffic.KINDS[b["kind"]]["length"])   # a ship hardly moves
		var turn := Basis(Vector3.UP, 0.0 if float(b["way"]) > 0.0 else PI)
		var heel := 0.16 * float(b["way"]) if b["kind"] == "sail" else 0.0   # a sail leans with the wind, always to the same side
		_shown[i].transform = Transform3D(
			turn * Basis(Vector3.RIGHT, heel + 0.07 * lively * sin(t * 1.3)) * Basis(Vector3.BACK, 0.05 * lively * sin(t * 0.9 + 1.0)),
			Vector3(float(b["x"]), 0.12 * lively * sin(t * 1.1 + 2.0), -float(b["z"])))


static func model(kind: String) -> ArrayMesh:
	if not _models.has(kind):
		_models[kind] = _build(kind)
	return _models[kind]


static func _build(kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"fisher":
			_hull(st, 9.0, 1.45, 0.85, 0.75, Color(0.13, 0.36, 0.55), Color(0.55, 0.16, 0.12))
			_box(st, Vector3(1.2, 1.75, 0.0), Vector3(2.0, 1.9, 1.7), WHITE)
			_box(st, Vector3(1.25, 2.15, 0.0), Vector3(2.06, 0.6, 1.76), GLASS)
			_box(st, Vector3(1.1, 2.78, 0.0), Vector3(2.5, 0.14, 2.0), Color(0.75, 0.33, 0.16))
			_box(st, Vector3(-0.3, 3.0, 0.0), Vector3(0.14, 3.2, 0.14), WHITE)
			_beam(st, Vector3(-0.3, 2.2, 0.0), Vector3(-3.6, 3.6, 0.0), 0.11, WHITE)
			_box(st, Vector3(-2.6, 1.05, 0.0), Vector3(1.6, 0.7, 1.5), Color(0.78, 0.50, 0.16))   # the nets
			_box(st, Vector3(-0.3, 4.7, 0.0), Vector3(0.32, 0.32, 0.32), WARM)
			_lights(st, Vector3(2.0, 2.3, 0.92), 0.22)
		"sail":
			_hull(st, 11.0, 1.6, 0.95, 0.35, WHITE, Color(0.12, 0.2, 0.34))
			_box(st, Vector3(-0.4, 1.25, 0.0), Vector3(4.0, 0.55, 1.5), Color(0.86, 0.85, 0.8))
			_box(st, Vector3(0.9, 7.2, 0.0), Vector3(0.16, 12.6, 0.16), Color(0.6, 0.62, 0.64))
			_beam(st, Vector3(0.9, 1.9, 0.0), Vector3(-4.2, 1.95, 0.5), 0.15, Color(0.6, 0.62, 0.64))
			_sail(st, Vector3(0.75, 13.2, 0.0), Vector3(0.75, 2.1, 0.0), Vector3(-4.1, 2.15, 0.5), 0.5)
			_sail(st, Vector3(1.0, 11.8, 0.0), Vector3(5.2, 1.5, 0.0), Vector3(0.3, 1.9, 0.9), 0.7)
		"ferry":
			_hull(st, 42.0, 5.0, 2.6, 0.9, Color(0.16, 0.2, 0.26), Color(0.5, 0.13, 0.1))
			_box(st, Vector3(-1.5, 3.9, 0.0), Vector3(33.0, 2.6, 8.6), WHITE)
			_box(st, Vector3(-2.0, 6.5, 0.0), Vector3(27.0, 2.6, 7.6), WHITE)
			_box(st, Vector3(7.5, 8.9, 0.0), Vector3(5.0, 2.2, 6.0), WHITE)
			_box(st, Vector3(7.7, 9.2, 0.0), Vector3(5.06, 0.9, 6.06), GLASS)
			_box(st, Vector3(-4.0, 9.6, 0.0), Vector3(3.2, 3.8, 2.6), Color(0.85, 0.52, 0.15))
			_box(st, Vector3(-4.0, 11.2, 0.0), Vector3(3.26, 0.8, 2.66), GLASS)
			for row: Vector3 in [Vector3(4.1, 31.0, 4.33), Vector3(6.7, 25.0, 3.83)]:
				var n := int(row.y / 1.9)
				for k in n:
					var x := -1.5 + row.y * ((k + 0.5) / n - 0.5)
					for side: float in [-1.0, 1.0]:
						# Every window glows at night; by day it is a dark pane.
						_box(st, Vector3(x, row.x, side * row.z), Vector3(1.2, 1.0, 0.08), GLASS)
						_box(st, Vector3(x, row.x - 0.1, side * (row.z + 0.03)), Vector3(0.9, 0.6, 0.08), Color(0.34, 0.27, 0.16, 0.0))
			_box(st, Vector3(7.0, 12.2, 0.0), Vector3(0.25, 4.0, 0.25), WHITE)
			_box(st, Vector3(7.0, 14.3, 0.0), Vector3(0.5, 0.5, 0.5), WARM)
			_lights(st, Vector3(9.0, 8.2, 3.2), 0.5)
		"ship":
			_hull(st, 130.0, 10.0, 7.5, 2.4, Color(0.14, 0.24, 0.34), Color(0.48, 0.14, 0.1))
			_box(st, Vector3(-50.0, 14.5, 0.0), Vector3(14.0, 15.0, 17.0), WHITE)
			_box(st, Vector3(-46.0, 20.0, 0.0), Vector3(7.0, 1.8, 17.3), GLASS)
			_box(st, Vector3(-56.0, 23.0, 0.0), Vector3(6.0, 7.0, 5.0), Color(0.75, 0.45, 0.14))
			var paint := [Color(0.55, 0.2, 0.15), Color(0.18, 0.34, 0.5), Color(0.72, 0.68, 0.6), Color(0.25, 0.42, 0.33), Color(0.78, 0.46, 0.16)]
			for bay in 7:
				for high in (4 if bay in [1, 2, 4] else 3):
					_box(st, Vector3(-34.0 + bay * 13.0, 9.0 + high * 2.7, 0.0), Vector3(12.0, 2.6, 17.0), paint[(bay * 3 + high * 2) % paint.size()])
			_box(st, Vector3(58.0, 13.0, 0.0), Vector3(0.8, 11.0, 0.8), WHITE)
			_box(st, Vector3(58.0, 19.0, 0.0), Vector3(2.2, 2.2, 2.2), WARM)
			_box(st, Vector3(-50.0, 27.5, 0.0), Vector3(2.2, 2.2, 2.2), WARM)
			_lights(st, Vector3(-44.0, 17.5, 9.0), 2.0)
	st.generate_normals()
	return st.commit()


## The sidelights: red to port, green to starboard.
static func _lights(st: SurfaceTool, at: Vector3, size: float) -> void:
	_box(st, Vector3(at.x, at.y, -at.z), Vector3.ONE * size, PORT)
	_box(st, at, Vector3.ONE * size, STARBOARD)


## A hull along X: length, half the beam, the height of its side amidships and
## how much higher the bow stands. The paint ends at the water in another
## colour, a light rail runs along the top.
static func _hull(st: SurfaceTool, length: float, half: float, side: float, rise: float, paint: Color, foot: Color) -> void:
	const N := 10
	var deck := Color(0.55, 0.5, 0.42)
	var rings: Array = []
	for i in N + 1:
		var t := float(i) / N                                     # 0 the stern, 1 the bow
		var wide := half * minf(1.0, 0.78 + t * 0.9) * sqrt(maxf(1.0 - pow(maxf(t - 0.45, 0.0) / 0.55, 2.2), 0.0))
		var top := side + rise * pow(absf(t - 0.35) / 0.65, 2.0)
		var x := (t - 0.5) * length
		var rake := length * 0.05 * maxf(t - 0.7, 0.0) / 0.3      # the stem leans forward: the foot stands back
		rings.append([Vector3(x - rake, -0.14 * side - 0.3, wide * 0.55), Vector3(x - rake * 0.8, 0.14 * side, wide * 0.86), Vector3(x, top * 0.88, wide), Vector3(x, top, wide * 1.02)])
	for i in N:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for s: float in [1.0, -1.0]:
			var m := Vector3(1.0, 1.0, s)
			for k in 3:
				_quad(st, a[k] * m, b[k] * m, b[k + 1] * m, a[k + 1] * m, [foot, paint, WHITE][k])
		var low := Vector3(1.0, 1.0, -1.0)
		_quad(st, a[2], b[2], b[2] * low, a[2] * low, deck)
		if i >= N / 2 - 1:
			# The bow wave along the forward half, higher towards the stem.
			var w := Vector2(float(i), float(i + 1)) / N
			for s: float in [1.0, -1.0]:
				var out := Vector3(1.0, 1.0, s)
				var lift := Vector2(0.10 + 0.5 * maxf(w.x - 0.5, 0.0), 0.10 + 0.5 * maxf(w.y - 0.5, 0.0)) * side
				_quad(st, (a[1] + Vector3(0, -a[1].y - 0.3, half * 0.22)) * out, (b[1] + Vector3(0, -b[1].y - 0.3, half * 0.22)) * out,
					(b[1] + Vector3(0, -b[1].y + lift.y, 0.04)) * out, (a[1] + Vector3(0, -a[1].y + lift.x, 0.04)) * out, Color(0.93, 0.95, 0.96))
	var stern: Array = rings[0]
	for k in 3:
		_quad(st, stern[k], stern[k + 1], stern[k + 1] * Vector3(1, 1, -1), stern[k] * Vector3(1, 1, -1), [foot, paint, WHITE][k])


## A sail between its head, tack and clew, filled by the wind towards +Z.
static func _sail(st: SurfaceTool, head: Vector3, tack: Vector3, clew: Vector3, belly: float) -> void:
	const N := 5
	var cloth := Color(0.95, 0.94, 0.9)
	var rows: Array = []
	for i in N + 1:
		var v := float(i) / N
		var row: Array[Vector3] = []
		for j in N + 1:
			var u := float(j) / N
			var p := head.lerp(tack, v).lerp(head.lerp(clew, v), u)
			p.z += belly * sin(u * PI) * sin(minf(v * 1.2, 1.0) * PI * 0.5) * v
			p.x -= 0.35 * sin(v * PI) * u                          # the leech stands out a little
			row.append(p)
		rows.append(row)
	for i in N:
		for j in N:
			_quad(st, rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], cloth)


static func _beam(st: SurfaceTool, from: Vector3, to: Vector3, thick: float, colour: Color) -> void:
	var x := (to - from).normalized()
	var z := Vector3.BACK
	_box(st, (from + to) * 0.5, Vector3(from.distance_to(to), thick, thick), colour, Basis(x, z.cross(x).normalized(), z))


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, colour: Color, turn := Basis.IDENTITY) -> void:
	var h := size * 0.5
	for axis in 3:
		for s: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			_quad(st, at + turn * ((n - u - v) * h), at + turn * ((n + u - v) * h), at + turn * ((n + u + v) * h), at + turn * ((n - u + v) * h), colour)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	st.set_smooth_group(-1)
	st.set_color(colour)
	for p: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(p)
