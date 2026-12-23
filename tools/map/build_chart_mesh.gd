extends SceneTree
## Bakes tools/map/land.json for the map screen, on the chart's own axes
## (MapModel.chart_xy, degrees): chart_land.res is the land, cut into cells so
## that each piece triangulates quickly; chart_coast.res is the coast, a strip
## of no width whose UV is the way out, widened by chart_coast.gdshader to the
## same few pixels at any zoom.
## Run: godot --headless --path game --script ../tools/map/build_chart_mesh.gd

const OUT := "res://assets/map/"
const CELL := 3.0


func _initialize() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/map/land.json")))
	var land_v := PackedVector2Array()
	var land_i := PackedInt32Array()
	var coast_v := PackedVector2Array()
	var coast_uv := PackedVector2Array()
	var coast_i := PackedInt32Array()
	var size := MapModel.chart_size()
	for flat: Array in raw["rings"]:
		var ring := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			ring.append(MapModel.chart_xy(float(flat[i + 1]), float(flat[i])))
		if ring[0].distance_to(ring[-1]) < 1e-5:
			ring.remove_at(ring.size() - 1)
		var lo := ring[0]
		var hi := ring[0]
		for v: Vector2 in ring:
			lo = lo.min(v)
			hi = hi.max(v)
		for cx in range(floori(lo.x / CELL), ceili(hi.x / CELL)):
			for cy in range(floori(lo.y / CELL), ceili(hi.y / CELL)):
				var a := Vector2(cx, cy) * CELL
				var cell := PackedVector2Array([a, a + Vector2(CELL, 0), a + Vector2(CELL, CELL), a + Vector2(0, CELL)])
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring, cell):
					var tris := Geometry2D.triangulate_polygon(piece)
					for t: int in tris:
						land_i.append(land_v.size() + t)
					land_v.append_array(piece)
		var n := ring.size()
		for i in n:
			var p := ring[i]
			var q := ring[(i + 1) % n]
			# The box cuts the land at its edge: no coast there.
			if _on_edge(p, q, size):
				continue
			var out := (q - p).normalized().orthogonal()
			var k := coast_v.size()
			for end: Vector2 in [p, q]:
				# Joined ends share their mean direction, so the line does not break at a bend.
				var j := i if end == p else (i + 1) % n
				var before := (ring[j] - ring[(j - 1 + n) % n]).normalized().orthogonal()
				var after := (ring[(j + 1) % n] - ring[j]).normalized().orthogonal()
				var mean := (before + after).normalized() if (before + after).length() > 0.2 else out
				coast_v.append_array([end, end])
				coast_uv.append_array([mean, -mean])
			coast_i.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	for s: Array in [["chart_land", land_v, PackedVector2Array(), land_i], ["chart_coast", coast_v, coast_uv, coast_i]]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s[1]
		if not (s[2] as PackedVector2Array).is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = s[2]
		arrays[Mesh.ARRAY_INDEX] = s[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		print("%s: %d vertices, %s" % [s[0], (s[1] as PackedVector2Array).size(), error_string(ResourceSaver.save(mesh, OUT + String(s[0]) + ".res", ResourceSaver.FLAG_COMPRESS))])
	quit()


func _on_edge(p: Vector2, q: Vector2, size: Vector2) -> bool:
	for axis in 2:
		for edge: float in [0.0, size[axis]]:
			if absf(p[axis] - edge) < 0.002 and absf(q[axis] - edge) < 0.002:
				return true
	return false
