class_name DropNet
extends Node3D
## The net let down on a rope from a bridge, a quay or the rocks for a fish
## too heavy for its line (Legends, 2026-12-23): an iron ring, a knotted bag
## under it and three cords to one rope. One unit is the fish's length; the
## origin is the middle of the ring.

const RING := 0.34       ## the ring's radius
const BAG := 0.52        ## how deep the bag hangs
const ROPE := 6.0        ## the rope goes on out of the picture


func _init() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.24, 0.27, 0.29)
	iron.metallic = 0.6
	iron.roughness = 0.5
	var ring := TorusMesh.new()
	ring.inner_radius = RING - 0.012
	ring.outer_radius = RING + 0.012
	ring.rings = 32
	ring.ring_segments = 8
	_add(ring, iron, Transform3D.IDENTITY)
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color(0.72, 0.66, 0.50)
	cord.roughness = 0.9
	var knot := Vector3(0.0, 0.95, 0.0)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		_rope(Vector3(cos(a) * RING, 0.0, sin(a) * RING), knot, cord)
	_rope(knot, knot + Vector3(0.0, ROPE, 0.0), cord)
	var twine := StandardMaterial3D.new()
	twine.albedo_texture = _knots()
	twine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	twine.alpha_scissor_threshold = 0.4
	twine.cull_mode = BaseMaterial3D.CULL_DISABLED
	twine.roughness = 0.9
	_add(_bag(), twine, Transform3D.IDENTITY)


## The bag: a sack narrowing to its foot, with the net's mesh over it.
static func _bag() -> ArrayMesh:
	const ROUND := 24
	const DOWN := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in DOWN + 1:
		var v := float(j) / DOWN
		var r := RING * sqrt(maxf(1.0 - v * v * 0.97, 0.0))
		for i in ROUND + 1:
			var a := TAU * i / ROUND
			st.set_uv(Vector2(float(i) / ROUND * 14.0, v * 6.0))
			st.add_vertex(Vector3(cos(a) * r, -BAG * v, sin(a) * r))
	for j in DOWN:
		for i in ROUND:
			var a := j * (ROUND + 1) + i
			for k: int in [a, a + 1, a + ROUND + 1, a + 1, a + ROUND + 2, a + ROUND + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


## One diamond of the mesh, tiled over the bag.
static func _knots() -> ImageTexture:
	const N := 64
	var img := Image.create(N, N, true, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var u := float(x) / N
			var w := float(y) / N
			var d := minf(absf(fposmod(u + w, 1.0) - 0.5), absf(fposmod(u - w, 1.0) - 0.5))
			img.set_pixel(x, y, Color(0.80, 0.76, 0.62, 1.0 - smoothstep(0.05, 0.11, d)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _rope(from: Vector3, to: Vector3, mat: Material) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.007
	m.bottom_radius = 0.007
	m.height = from.distance_to(to)
	m.radial_segments = 6
	m.rings = 1
	_add(m, mat, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))


func _add(mesh: Mesh, mat: Material, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = at
	mi.extra_cull_margin = 1.0
	add_child(mi)
