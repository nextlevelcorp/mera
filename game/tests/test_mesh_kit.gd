extends "res://tests/test_base.gd"
## The shapes of MeshKit face outwards: a side turned in is not drawn, and the
## far wall shows through instead.


func test_every_side_faces_the_way_its_normals_point() -> void:
	var tube := MeshKit.new()
	tube.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, 2), Vector3(1, 0, 4)]), PackedFloat32Array([1.0, 1.2, 0.8]), 12, PackedColorArray([Color.WHITE]))
	var lathe := MeshKit.new()
	lathe.lathe(Vector3.ZERO, Vector3(0, 0, 1), PackedVector2Array([Vector2(0, 1), Vector2(2, 1.4), Vector2(2.5, 0.6)]), 12, Color.WHITE)
	var ball := MeshKit.new()
	ball.ellipsoid(Vector3(1, 0, 0), Basis.IDENTITY, Vector3(1, 2, 1.5), Color.WHITE)
	for kit: MeshKit in [tube, lathe, ball]:
		var wrong := 0
		for i in range(0, kit.indices.size(), 3):
			var a := kit.verts[kit.indices[i]]
			var front := (kit.verts[kit.indices[i + 2]] - a).cross(kit.verts[kit.indices[i + 1]] - a)   # clockwise is the front
			if front.length_squared() > 1e-9 and front.dot(kit.normals[kit.indices[i]] + kit.normals[kit.indices[i + 1]] + kit.normals[kit.indices[i + 2]]) <= 0.0:
				wrong += 1
		assert_eq(wrong, 0, "no side of the shape is turned in")


func test_a_cylinder_is_lit_from_its_side() -> void:
	var kit := MeshKit.new()
	kit.lathe(Vector3.ZERO, Vector3(1, 0, 0), PackedVector2Array([Vector2(0, 1), Vector2(3, 1)]), 8, Color.WHITE, false)
	for i in kit.verts.size():
		assert_near(kit.normals[i].dot(Vector3(0, kit.verts[i].y, kit.verts[i].z)), 1.0, "the normal points away from the axis", 1e-4)
