class_name Fish3D
extends Node3D
## A fish as a lit 3D body (roadmap R6): a tube along a spine of points with a
## laterally compressed cross-section, coloured per species from vertex
## colours (back, flank and belly from LandingView.LOOKS, plus the species'
## mark: scutes, stripes, bars, a spot or a gold brow), a tail fin, a dorsal
## fin and an eye. Body depth, tail shape and a beak come from SHAPES; a squid
## is a mantle with fins and a bundle of arms. Used for what is above the
## water: a jump (world space) and the landing and lift on the line (camera
## space, like Rig3D). A fish under the water is not a mesh: the sea shader
## draws it as a shadow (sea.gdshader, fish_shadow). Visual only.

const SIDES := 12
const RINGS := 24
## Per-species body, a game-design fill drawn from the usual look of each
## species: [depth against the default body, tail ("fork", "round" or
## "square"), beak length as a share of the body]. A species missing here
## uses DEFAULT_SHAPE.
const DEFAULT_SHAPE := [1.0, "fork", 0.0]
const SHAPES := {
	"istavrit": [1.0, "fork", 0.0], "lufer": [1.05, "fork", 0.0], "palamut": [1.0, "fork", 0.0],
	"izmarit": [0.95, "fork", 0.0], "kalamar": [1.0, "squid", 0.0], "cipura": [1.6, "fork", 0.0],
	"levrek": [1.05, "fork", 0.0], "sargoz": [1.65, "fork", 0.0], "uskumru": [0.95, "fork", 0.0],
	"hamsi": [0.75, "fork", 0.0], "mezgit": [0.9, "square", 0.0], "barbunya": [1.1, "fork", 0.0],
	"isparoz": [1.75, "fork", 0.0], "kefal": [0.95, "fork", 0.0], "zargana": [0.45, "fork", 0.14],
	"iskorpit": [1.3, "round", 0.0], "eskina": [1.35, "round", 0.0], "minekop": [1.25, "square", 0.0],
	"istrongilos": [1.05, "fork", 0.0], "mercan": [1.45, "fork", 0.0], "hani": [1.2, "square", 0.0],
	"kayabaligi": [1.0, "round", 0.0], "karagoz": [1.55, "fork", 0.0], "mirmir": [1.25, "fork", 0.0],
	"melanur": [1.25, "fork", 0.0], "gunbaligi": [0.85, "round", 0.0],
}
const GOLD := Color(0.9, 0.75, 0.3)

var species_id := ""
var _look: Array = LandingView.LOOKS["istavrit"]
var _shape: Array = DEFAULT_SHAPE
var _mi: MeshInstance3D
var _eye: MeshInstance3D
var _mesh := ArrayMesh.new()


func _init() -> void:
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.28
	mat.metallic = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mi.material_override = mat
	_mi.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	_eye = MeshInstance3D.new()
	_eye.mesh = ball
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.03, 0.04)
	dark.roughness = 0.2
	_eye.material_override = dark
	_eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_eye)
	visible = false


## Takes the look of a species (an unknown id keeps the horse mackerel's
## colours and the default body). A squid is matte; a fish has a sheen.
func set_species(id: String) -> void:
	species_id = id
	_look = LandingView.LOOKS.get(id, LandingView.LOOKS["istavrit"])
	_shape = SHAPES.get(id, DEFAULT_SHAPE)
	var mat := _mi.material_override as StandardMaterial3D
	mat.metallic = 0.05 if is_squid() else 0.35
	mat.roughness = 0.5 if is_squid() else 0.28


func is_squid() -> bool:
	return String(_shape[1]) == "squid"


## Shows the fish along spine (head first, any number of points above 2).
## back: the direction of its back (it is flattened across this axis'
## perpendicular); length_m: the fish's length, which sets its thickness.
func show_along(spine_in: PackedVector3Array, back: Vector3, length_m: float) -> void:
	if spine_in.size() < 3:
		visible = false
		return
	visible = true
	var spine := _resample(spine_in, RINGS)
	var n := spine.size()
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(n * SIDES)
	colors.resize(n * SIDES)
	var axes_a := PackedVector3Array()
	var axes_b := PackedVector3Array()
	var last_a := back
	for i in n:
		var s := float(i) / float(n - 1)
		var t := (spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var a := (back - t * back.dot(t)).normalized()
		if a.length() < 0.5:
			a = last_a
		last_a = a
		var b := t.cross(a).normalized()
		axes_a.append(a)
		axes_b.append(b)
		var ra := height(s) * length_m
		var rb := FishBody.half_width(s) * length_m * (0.9 if is_squid() else 0.55)
		for k in SIDES:
			var ang := TAU * k / SIDES
			var up := cos(ang)         # +1 on the back, -1 on the belly
			verts[i * SIDES + k] = spine[i] + a * up * ra + b * sin(ang) * rb
			colors[i * SIDES + k] = colour_at(s, up, k)
	for i in n - 1:
		for k in SIDES:
			var p := i * SIDES + k
			var q := i * SIDES + (k + 1) % SIDES
			indices.append_array(PackedInt32Array([p, q, p + SIDES, q, q + SIDES, p + SIDES]))
	# Close the snout (with a beak where the species has one).
	var head_t := (spine[1] - spine[0]).normalized()
	var snout := verts.size()
	verts.append(spine[0] - head_t * length_m * (0.02 + float(_shape[2])))
	colors.append((_look[0] as Color).darkened(0.1))
	for k in SIDES:
		indices.append_array(PackedInt32Array([snout, (k + 1) % SIDES, k]))
	var fin_colour := (_look[0] as Color).darkened(0.12)
	if is_squid():
		_add_squid_fins(spine, axes_b, length_m, verts, colors, indices)
	else:
		_add_tail(spine, back, length_m, fin_colour, verts, colors, indices)
		# The dorsal fin: one sail along the back over the front half.
		var i0 := int(0.3 * (n - 1))
		var i1 := int(0.62 * (n - 1))
		var im := int((i0 + i1) * 0.5)
		var d0 := verts.size()
		verts.append(verts[i0 * SIDES])
		verts.append(verts[i1 * SIDES])
		verts.append(verts[im * SIDES] + axes_a[im] * height(0.45) * length_m * 0.45 + (spine[i1] - spine[i0]) * 0.3)
		for _i in 3:
			colors.append(fin_colour)
		indices.append_array(PackedInt32Array([d0, d0 + 1, d0 + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The eye, a little behind the snout (a squid's behind its arms) and
	# towards the viewer's side.
	var es := 0.3 if is_squid() else 0.07
	var ei := int(es * (n - 1))
	var h0 := height(es + 0.05) * length_m
	_eye.position = spine[ei] + axes_a[ei] * h0 * 0.25 + axes_b[ei] * FishBody.half_width(es + 0.05) * length_m * 0.5
	_eye.scale = Vector3.ONE * maxf(length_m * 0.018, 0.004)
	_eye.visible = true


## Half-height of the body at s (0 head, 1 tail), as a share of length. A
## fish is FishBody's profile times its species' depth; a squid is a thin
## bundle of arms, the head, then the mantle narrowing to its tip.
func height(s: float) -> float:
	if is_squid():
		if s < 0.28:
			return 0.02 + 0.03 * s / 0.28
		return 0.085 * (1.0 - 0.8 * pow(clampf((s - 0.32) / 0.68, 0.0, 1.0), 2.0))
	return FishBody.half_width(s) * float(_shape[0])


## The colour at s along the body and up (+1 back, -1 belly) round it; k is
## the ring's side, used for a squid's speckles.
func colour_at(s: float, up: float, k: int) -> Color:
	var back: Color = _look[0]
	var flank: Color = _look[1]
	var belly: Color = _look[2]
	var c := belly.lerp(flank, smoothstep(-0.75, -0.15, up)).lerp(back, smoothstep(0.15, 0.7, up))
	# Each mark is a soft weight, so it reads at the few rings a body has.
	match String(_look[3]):
		"scutes":
			c = c.lerp(flank.darkened(0.35), (1.0 - smoothstep(0.1, 0.25, absf(up))) * _window(s, 0.3, 0.97))
		"stripes":
			c = c.lerp(back.darkened(0.4), smoothstep(0.2, 0.9, sin(TAU * (s * 7.0 + up * 1.2))) * smoothstep(0.1, 0.4, up) * _window(s, 0.15, 0.9))
		"bands":
			c = c.lerp(c.darkened(0.4), smoothstep(0.1, 0.8, sin(TAU * s * 6.0)) * smoothstep(-0.7, -0.3, up) * _window(s, 0.15, 0.88))
		"two_bands":
			c = c.lerp(Color(0.08, 0.08, 0.1), maxf(_window(s, 0.2, 0.28), _window(s, 0.8, 0.88)) * smoothstep(-0.6, -0.2, up) * 0.85)
		"fine_bands":
			c = c.lerp(c.darkened(0.45), float(int(round(s * (RINGS - 1))) % 2 == 0) * smoothstep(-0.6, -0.2, up) * _window(s, 0.18, 0.9))
		"tail_spot":
			var from_wrist := absf(s - 0.87)
			c = c.lerp(Color(0.95, 0.96, 0.97), (1.0 - smoothstep(0.06, 0.1, from_wrist)) * smoothstep(-0.5, 0.0, up))
			c = c.lerp(Color(0.06, 0.06, 0.08), (1.0 - smoothstep(0.02, 0.05, from_wrist)) * smoothstep(-0.5, 0.0, up))
		"zigzag":
			var off := absf(up - 0.25 - 0.25 * sin(TAU * s * 6.0))
			c = c.lerp(LandingView.ORANGE, (1.0 - smoothstep(0.2, 0.45, off)) * _window(s, 0.1, 0.92))
		"spot":
			c = c.lerp(back.darkened(0.5), 1.0 - smoothstep(0.25, 0.6, Vector2((s - 0.38) * 4.0, up - 0.15).length()))
		"gold_brow":
			c = c.lerp(GOLD, smoothstep(0.2, 0.5, up) * _window(s, 0.04, 0.18))
		"squid":
			if fposmod(sin(float(k) * 78.2 + s * 311.7) * 43758.5, 1.0) > 0.72:
				c = back.darkened(0.3)
	return c


## 1 between from and to along the body, easing to 0 just outside.
static func _window(s: float, from: float, to: float) -> float:
	return smoothstep(from - 0.04, from + 0.04, s) * (1.0 - smoothstep(to - 0.04, to + 0.04, s))


## Spine resampled to count points evenly along its segments.
static func _resample(spine: PackedVector3Array, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := spine.size()
	for j in count:
		var f := float(j) / float(count - 1) * float(n - 1)
		var i := mini(int(f), n - 2)
		out.append(spine[i].lerp(spine[i + 1], f - float(i)))
	return out


## The tail fin past the last ring: forked (two lobes), square (a straight
## edge) or round (a fan).
func _add_tail(spine: PackedVector3Array, back: Vector3, length_m: float, colour: Color, verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var n := spine.size()
	var tail := spine[n - 1]
	var tt := (spine[n - 1] - spine[n - 2]).normalized()
	var ta := (back - tt * back.dot(tt)).normalized()
	var fin := length_m * 0.17 * clampf(float(_shape[0]), 0.6, 1.2)
	var v0 := verts.size()
	verts.append(tail)
	match String(_shape[1]):
		"round", "square":
			var is_round := String(_shape[1]) == "round"
			for j in 7:
				var u := (float(j) / 6.0) * 2.0 - 1.0    # -1 belly to +1 back
				var reach := fin * (0.85 * sqrt(1.0 - u * u * 0.8) if is_round else 0.8)
				verts.append(tail + tt * reach + ta * u * fin * 0.6)
			for j in 6:
				indices.append_array(PackedInt32Array([v0, v0 + 1 + j, v0 + 2 + j]))
		_:
			verts.append(tail + tt * fin * 0.55)
			verts.append(tail + tt * fin + ta * fin * 0.8)
			verts.append(tail + tt * fin - ta * fin * 0.8)
			indices.append_array(PackedInt32Array([v0, v0 + 2, v0 + 1, v0, v0 + 1, v0 + 3]))
	while colors.size() < verts.size():
		colors.append(colour)


## A squid's two fins: flat triangles to either side of the mantle's tip.
func _add_squid_fins(spine: PackedVector3Array, axes_b: PackedVector3Array, length_m: float, verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var n := spine.size()
	var i0 := int(0.72 * (n - 1))
	var tip := spine[n - 1]
	var b := axes_b[n - 1]
	var v0 := verts.size()
	verts.append(spine[i0])
	verts.append(tip)
	verts.append(spine[int((i0 + n - 1) * 0.5)] + b * length_m * 0.11)
	verts.append(spine[int((i0 + n - 1) * 0.5)] - b * length_m * 0.11)
	for _i in 4:
		colors.append((_look[0] as Color).darkened(0.05))
	indices.append_array(PackedInt32Array([v0, v0 + 1, v0 + 2, v0, v0 + 3, v0 + 1]))


func hide_fish() -> void:
	visible = false
