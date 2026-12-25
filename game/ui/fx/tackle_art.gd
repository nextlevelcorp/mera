class_name TackleArt
extends RefCounted
## The pictures of lures, baits and terminal tackle (game/assets/tackle/),
## rendered from models by tools/tackle/render_pictures.gd: the line's end at
## the middle of the left edge, the tail to the right.

const DIR := "res://assets/tackle/"
const OUTFIT := Vector2(14.0, 8.6)
## What each picture shows, in centimetres.
const FRAME := {
	"lrf_soft": Vector2(5.9, 2.2), "lrf_worm": Vector2(7.0, 2.0), "lrf_metal": Vector2(4.2, 1.8),
	"spin_minnow": Vector2(11.0, 5.4), "spin_spoon": Vector2(8.6, 2.9), "spin_popper": Vector2(10.2, 4.6), "spin_jig": Vector2(8.3, 3.6),
	"egi_jig": Vector2(9.6, 2.9), "egi_glow": Vector2(9.6, 2.9),
	"fly": Vector2(1.4, 1.0), "fly_fine": Vector2(1.0, 0.7), "fly_big": Vector2(2.9, 2.2),
	"lead": Vector2(2.4, 1.2), "float": Vector2(6.3, 1.1), "shot": Vector2(0.7, 0.7), "hook": Vector2(2.1, 2.2),
	"shrimp": Vector2(2.6, 2.8), "ragworm": Vector2(4.1, 3.4), "mussel": Vector2(3.5, 2.9),
	# On the bait board, laid straight and without a hook.
	"lrf_soft_body": Vector2(5.9, 1.4), "lrf_worm_body": Vector2(7.0, 1.0), "shrimp_whole": Vector2(7.1, 1.9), "shrimp_peeled": Vector2(7.1, 1.9),
	"ragworm_body": Vector2(7.9, 1.0), "mussel_shut": Vector2(5.2, 3.0), "mussel_open": Vector2(5.2, 5.0), "mussel_meat": Vector2(4.2, 1.8),
	"wire_leader": Vector2(4.2, 3.0),
	# The better outfits: a handle's length with its reel, a tenth of RigParts' units.
	"lrf_rod_2": OUTFIT, "lrf_rod_3": OUTFIT, "spin_rod_2": OUTFIT, "spin_rod_3": OUTFIT, "capari_rod_2": OUTFIT, "capari_rod_3": OUTFIT,
	"float_rod_2": OUTFIT, "float_rod_3": OUTFIT, "bottom_rod_2": OUTFIT, "bottom_rod_3": OUTFIT, "egi_rod_2": OUTFIT, "egi_rod_3": OUTFIT,
}


## The feathered hook of each sabiki.
const FLY := {"capari_rig": "fly", "capari_fine": "fly_fine", "capari_big": "fly_big"}
const LIVE := "istavrit"   ## the fish a live bait is


## The picture, kept by the canvas item that draws it (see FishPicture.held_by).
static func held_by(ci: CanvasItem, id: String) -> Texture2D:
	var key := "tackle_%s" % id
	if not ci.has_meta(key):
		ci.set_meta(key, load("%s%s.webp" % [DIR, id]))
	return ci.get_meta(key)


## Draws it with the line's end at `at`, its tail towards `angle` (0 is to
## the right), k pixels per centimetre. flip turns its back to the other side.
static func draw(ci: CanvasItem, at: Vector2, id: String, k: float, angle: float, flip := false, tint := Color.WHITE) -> void:
	var f: Vector2 = FRAME[id]
	ci.draw_set_transform(at, angle, Vector2(k, -k if flip else k))
	ci.draw_texture_rect(held_by(ci, id), Rect2(0.0, -f.y * 0.5, f.x, f.y), false, tint)
	ci.draw_set_transform(Vector2.ZERO)


## Draws it bent along a line of points (its line end at the first), k pixels
## per centimetre across; from and to are the shares of its length shown.
static func draw_along(ci: CanvasItem, points: PackedVector2Array, id: String, k: float, flip := false, tint := Color.WHITE, from := 0.0, to := 1.0) -> void:
	var half := float((FRAME[id] as Vector2).y) * k * (-0.5 if flip else 0.5)
	var n := points.size()
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	var uv_top := PackedVector2Array()
	var uv_low := PackedVector2Array()
	var total := 0.0
	for i in range(1, n):
		total += points[i].distance_to(points[i - 1])
	var walked := 0.0
	for i in n:
		if i > 0:
			walked += points[i].distance_to(points[i - 1])
		var side := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized().orthogonal()
		top.append(points[i] + side * half)
		low.append(points[i] - side * half)
		var u := lerpf(from, to, walked / maxf(total, 0.001))
		uv_top.append(Vector2(u, 0.0))
		uv_low.append(Vector2(u, 1.0))
	# One strip of triangles: polygons fail where a tight bend makes it cross itself.
	var corners := top + low
	var uvs := uv_top + uv_low
	var indices := PackedInt32Array()
	for i in n - 1:
		indices.append_array([i, i + 1, n + i, i + 1, n + i + 1, n + i])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), indices, corners, PackedColorArray([tint]), uvs, PackedInt32Array(), PackedFloat32Array(), held_by(ci, id).get_rid())


## A lure or bait of the bag laid flat in a rectangle, as large as it fits: a
## sabiki as a length of its line with three hooks and the lead, a live bait
## as the fish.
static func draw_item(ci: CanvasItem, item_id: String, rect: Rect2, tint := Color.WHITE) -> void:
	var mid := rect.get_center()
	if FLY.has(item_id):
		var y := rect.position.y + rect.size.y * 0.30
		var from := Vector2(rect.position.x, y)
		var k: float = rect.size.x * 0.24 / float((FRAME[FLY[item_id]] as Vector2).x)
		var lead_k := rect.size.x * 0.14 / float((FRAME["lead"] as Vector2).x)
		ci.draw_line(from, Vector2(rect.end.x - 2.4 * lead_k, y), Color(0.45, 0.52, 0.58, 0.8 * tint.a), 1.5, true)
		for i in 3:
			var at := from + Vector2(rect.size.x * (0.06 + 0.26 * i), 0.0)
			ci.draw_line(at, at + Vector2(8.0, 14.0), Color(0.45, 0.52, 0.58, 0.8 * tint.a), 1.2, true)
			draw(ci, at + Vector2(8.0, 14.0), FLY[item_id], k, 0.12, false, tint)
		draw(ci, Vector2(rect.end.x - 2.4 * lead_k, y), "lead", lead_k, 0.0, false, tint)
	elif FRAME.has(item_id):
		var f: Vector2 = FRAME[item_id]
		var size := f * minf(rect.size.x / f.x, rect.size.y / f.y)
		ci.draw_texture_rect(held_by(ci, item_id), Rect2(mid - size * 0.5, size), false, tint)
	else:
		var long := minf(rect.size.x / FishPicture.FRAME.x, rect.size.y / FishPicture.FRAME.y)
		ci.draw_texture_rect(FishPicture.held_by(ci, LIVE), Rect2(mid - FishPicture.FRAME * long * 0.5, FishPicture.FRAME * long), false, tint)
