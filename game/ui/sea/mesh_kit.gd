class_name MeshKit
extends RefCounted
## Builds smooth shapes in code for the angler's rig (2026-12-19, the owner:
## the hands, arms, rod and line did not look real or well made): tubes along
## a path with round ends, solids turned on a lathe and ellipsoids, all with
## smooth normals and a colour per vertex, gathered into one ArrayMesh.
## Visual only.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()


func clear() -> void:
	verts.clear()
	normals.clear()
	colors.clear()
	indices.clear()


## A tube through `centres` with a radius at each centre. `ring_colors` gives a
## colour per centre (or one colour for all). `flat` squashes the section
## (1 = round) along `up`, the direction the section's short axis keeps at
## the first centre. `cap_start`/`cap_end` close the ends with a rounded cap.
func tube(centres: PackedVector3Array, radii: PackedFloat32Array, sides: int, ring_colors: PackedColorArray,
		up: Vector3 = Vector3.UP, flat: float = 1.0, cap_start: bool = true, cap_end: bool = true) -> void:
	var c := centres
	var r := radii
	var col := ring_colors
	if cap_start or cap_end:
		var capped := _with_caps(c, r, col, cap_start, cap_end)
		c = capped[0]
		r = capped[1]
		col = capped[2]
	var n := c.size()
	if n < 2:
		return
	var base := verts.size()
	# The rig rebuilds its tubes every frame, so the loops below write into
	# arrays sized once and read sines from a table.
	var cs := PackedFloat32Array()
	var sn := PackedFloat32Array()
	cs.resize(sides)
	sn.resize(sides)
	for k in sides:
		var a := TAU * k / sides
		cs[k] = cos(a)
		sn[k] = sin(a)
	var inv_flat := 1.0 / maxf(flat, 0.05)
	verts.resize(base + n * sides)
	normals.resize(base + n * sides)
	colors.resize(base + n * sides)
	var w := base
	# Rotation-minimising frames, so the section does not twist along a bend.
	var t0 := (c[1] - c[0]).normalized()
	var y := (up - t0 * up.dot(t0))
	if y.length_squared() < 1e-8:
		y = t0.cross(Vector3.RIGHT if absf(t0.x) < 0.9 else Vector3.FORWARD)
	y = y.normalized()
	var prev_t := t0
	for i in n:
		var t := (c[mini(i + 1, n - 1)] - c[maxi(i - 1, 0)])
		t = t.normalized() if t.length_squared() > 1e-12 else prev_t
		# Carry y over by the rotation from prev_t to t.
		var axis := prev_t.cross(t)
		if axis.length_squared() > 1e-12:
			y = y.rotated(axis.normalized(), prev_t.angle_to(t))
		y = (y - t * y.dot(t)).normalized()
		prev_t = t
		var x := y.cross(t)
		# The slope of the radius tips the normal towards the narrowing end.
		var ds := c[mini(i + 1, n - 1)].distance_to(c[maxi(i - 1, 0)])
		var slope := (r[mini(i + 1, n - 1)] - r[maxi(i - 1, 0)]) / maxf(ds, 1e-6)
		var colour: Color = col[i] if col.size() == n else (col[0] if col.size() > 0 else Color.WHITE)
		var ci := c[i]
		var xr := x * r[i]
		var yr := y * (r[i] * flat)
		var tilt := t * slope
		for k in sides:
			verts[w] = ci + xr * cs[k] + yr * sn[k]
			var nd := x * cs[k] + y * (sn[k] * inv_flat)
			if flat != 1.0:
				nd = nd.normalized()
			normals[w] = (nd - tilt).normalized()
			colors[w] = colour
			w += 1
	var j := indices.size()
	indices.resize(j + (n - 1) * sides * 6)
	for i in n - 1:
		var row := base + i * sides
		for k in sides:
			var a := row + k
			var b := row + (k + 1) % sides
			indices[j] = a
			indices[j + 1] = a + sides
			indices[j + 2] = b
			indices[j + 3] = b
			indices[j + 4] = a + sides
			indices[j + 5] = b + sides
			j += 6


## Rings added at each end so the tube closes in a quarter circle.
static func _with_caps(c: PackedVector3Array, r: PackedFloat32Array, col: PackedColorArray, at_start: bool, at_end: bool) -> Array:
	const STEPS := 4
	var oc := PackedVector3Array()
	var orad := PackedFloat32Array()
	var ocol := PackedColorArray()
	var n := c.size()
	var first: Color = col[0] if col.size() > 0 else Color.WHITE
	var last: Color = col[col.size() - 1] if col.size() > 0 else Color.WHITE
	if at_start:
		var t := (c[1] - c[0]).normalized()
		for s in range(STEPS, 0, -1):
			var th := PI * 0.5 * float(s) / STEPS
			oc.append(c[0] - t * r[0] * sin(th))
			orad.append(maxf(r[0] * cos(th), r[0] * 0.02))
			ocol.append(first)
	for i in n:
		oc.append(c[i])
		orad.append(r[i])
		ocol.append(col[i] if col.size() == n else first)
	if at_end:
		var t := (c[n - 1] - c[n - 2]).normalized()
		for s in range(1, STEPS + 1):
			var th := PI * 0.5 * float(s) / STEPS
			oc.append(c[n - 1] + t * r[n - 1] * sin(th))
			orad.append(maxf(r[n - 1] * cos(th), r[n - 1] * 0.02))
			ocol.append(last)
	return [oc, orad, ocol]


## A solid turned round `axis` through `origin`: `profile` holds (distance
## along the axis, radius) pairs from one end to the other. Closed at both
## ends when the radius there is above zero.
func lathe(origin: Vector3, axis: Vector3, profile: PackedVector2Array, sides: int, colour: Color, close_ends: bool = true) -> void:
	var a := axis.normalized()
	var x := a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := a.cross(x)
	var n := profile.size()
	var base := verts.size()
	for i in n:
		var prev := profile[maxi(i - 1, 0)]
		var next := profile[mini(i + 1, n - 1)]
		var d := next - prev
		# The outward normal of the profile, turned round with the section.
		var pn := Vector2(-d.y, d.x).normalized() if d.length_squared() > 1e-12 else Vector2(0, 1)
		for k in sides:
			var ang := TAU * k / sides
			var radial := x * cos(ang) + y * sin(ang)
			verts.append(origin + a * profile[i].x + radial * profile[i].y)
			normals.append((radial * pn.y + a * pn.x).normalized())
			colors.append(colour)
	for i in n - 1:
		for k in sides:
			var p := base + i * sides + k
			var q := base + i * sides + (k + 1) % sides
			indices.append_array(PackedInt32Array([p, p + sides, q, q, p + sides, q + sides]))
	if close_ends:
		for end in 2:
			var ring := 0 if end == 0 else n - 1
			if profile[ring].y <= 0.0:
				continue
			var centre := verts.size()
			var out := -a if end == 0 else a
			verts.append(origin + a * profile[ring].x)
			normals.append(out)
			colors.append(colour)
			for k in sides:
				var p := base + ring * sides + k
				var q := base + ring * sides + (k + 1) % sides
				var tri := PackedInt32Array([centre, p, q] if end == 0 else [centre, q, p])
				indices.append_array(tri)


## An ellipsoid with radii along the columns of `b` (unit axes).
func ellipsoid(centre: Vector3, b: Basis, radii: Vector3, colour: Color, segs: int = 14, rings: int = 8) -> void:
	var base := verts.size()
	for i in rings + 1:
		var v := PI * float(i) / rings
		for k in segs:
			var u := TAU * float(k) / segs
			var unit := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			verts.append(centre + b.x * unit.x * radii.x + b.y * unit.y * radii.y + b.z * unit.z * radii.z)
			var nl := Vector3(unit.x / radii.x, unit.y / radii.y, unit.z / radii.z)
			normals.append((b.x * nl.x + b.y * nl.y + b.z * nl.z).normalized())
			colors.append(colour)
	for i in rings:
		for k in segs:
			var p := base + i * segs + k
			var q := base + i * segs + (k + 1) % segs
			indices.append_array(PackedInt32Array([p, p + segs, q, q, p + segs, q + segs]))


## The gathered shapes as one surface (replacing what `into` held).
func commit(into: ArrayMesh = null) -> ArrayMesh:
	var mesh := into if into != null else ArrayMesh.new()
	mesh.clear_surfaces()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
