class_name PixelArt
extends RefCounted
## Pixel art for the top-down world, made in code (owner, 2026-11-18: the 2D
## world should look like Stardew Valley; no pixel-art asset host is
## reachable, so nothing is downloaded). Ground tiles are 16 x 16 px (one
## metre; the rock 32 x 32). People are the rail's people rendered to
## 26 x 34 px sprites in four directions with a six-frame walk (`figure`).
## Cached.

const OUTLINE := Color(0.16, 0.11, 0.13)

## The rock tile is two metres across, so its boulders do not repeat every metre.
const ROCK_TILE := 32
const ROCK_CRACK := Color(0.25, 0.23, 0.22)
const BOULDER_SIZES: Array[Vector2i] = [Vector2i(20, 14), Vector2i(26, 17), Vector2i(16, 12), Vector2i(23, 15)]

## Directions of the sprite rows.
enum Dir { DOWN, LEFT, RIGHT, UP }

static var _cache := {}


## The people of the street are the people at the rail (Person3D), rendered to
## small frames by tools/sprites/render_people.gd (2026-12-23). A sheet is a
## standing frame and FIGURE_STEPS walking frames across, four directions down.
const FIGURE_DIR := "res://assets/people/sprites/"
const FIGURE_FRAME := Vector2i(26, 34)
const FIGURE_STEPS := 6
const FIGURES: Array[String] = [
	"male-a", "male-b", "male-c", "male-d", "male-e", "male-f", "male-g",
	"female-a", "female-b", "female-c", "female-d", "female-e", "female-f",
	"male-h", "male-i", "male-j", "female-g", "female-h",
	"male-k", "male-l", "female-i", "female-j",
]


## The frames of a figure: index Dir * (FIGURE_STEPS + 1) + frame (0 standing,
## then two steps of a walk).
static func figure(name: String) -> Array[ImageTexture]:
	var key := "figure:" + name
	if _cache.has(key):
		return _cache[key]
	var sheet: Image = load(FIGURE_DIR + name + ".png")
	var frames: Array[ImageTexture] = []
	for dir in 4:
		for frame in FIGURE_STEPS + 1:
			frames.append(ImageTexture.create_from_image(sheet.get_region(Rect2i(Vector2i(frame, dir) * FIGURE_FRAME, FIGURE_FRAME))))
	_cache[key] = frames
	return frames


## A dark outline round everything drawn, as pixel art has.
static func _outline(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var solid := []
	for y in h:
		for x in w:
			solid.append(img.get_pixel(x, y).a > 0.5)
	for y in h:
		for x in w:
			if solid[y * w + x]:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and solid[ny * w + nx]:
					img.set_pixel(x, y, OUTLINE)
					break


## A ground tile: four metres (64 x 64) of cobble or asphalt, two metres
## (32 x 32) of paving or rock, one metre (16 x 16) of crossing (zebra
## stripe) or sand.
static func tile(kind: String) -> ImageTexture:
	var key := "tile:" + kind
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	match kind:
		"cobble":
			# Four metres of setts in a running bond (2026-12-18; one metre
			# repeated too plainly): rows of stones of mixed widths and tones,
			# lit from the top left, a few dark or mossy ones, wrapping round the
			# tile so it joins without a seam.
			img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.4, 0.37, 0.34))
			for row in 8:
				var x0 := rng.randi_range(0, 7)
				var x := x0
				while x < x0 + 64:
					var w := rng.randi_range(6, 10)
					var c := Color(0.66, 0.6, 0.53).lerp(Color(0.74, 0.67, 0.58), rng.randf())
					var roll := rng.randf()
					if roll < 0.07:
						c = c.darkened(0.18)
					elif roll < 0.11:
						c = c.lerp(Color(0.5, 0.56, 0.4), 0.35)
					for px in w - 1:
						for py in 7:
							img.set_pixel((x + px) % 64, row * 8 + py, c)
						img.set_pixel((x + px) % 64, row * 8, c.lightened(0.14))
						img.set_pixel((x + px) % 64, row * 8 + 6, c.darkened(0.12))
					img.set_pixel(x % 64, row * 8 + 1 + rng.randi() % 5, c.lightened(0.08))
					x += w
		"paving":
			# Two metres of square slabs, each a little different, with a
			# speckle and here and there a crack.
			img = Image.create(32, 32, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.6, 0.57, 0.53))
			for sy in 2:
				for sx in 2:
					var c := Color(0.73, 0.7, 0.65).lerp(Color(0.78, 0.75, 0.7), rng.randf())
					img.fill_rect(Rect2i(sx * 16, sy * 16, 15, 15), c)
					for i in 8:
						img.set_pixel(sx * 16 + rng.randi() % 15, sy * 16 + rng.randi() % 15, c.darkened(0.06))
					for i in 15:
						img.set_pixel(sx * 16 + i, sy * 16, c.lightened(0.08))
			var cx := 18 + rng.randi() % 8
			for i in 7:
				img.set_pixel(cx + i % 3, 3 + i, Color(0.58, 0.55, 0.5))
		"asphalt":
			# Four metres: grain, a patch of newer tar and a hairline crack.
			img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.3, 0.3, 0.33))
			img.fill_rect(Rect2i(36, 10, 18, 12), Color(0.285, 0.285, 0.315))
			for i in 420:
				img.set_pixel(rng.randi() % 64, rng.randi() % 64, Color(0.36, 0.36, 0.39) if i % 2 == 0 else Color(0.26, 0.26, 0.28))
			var cy := 40
			for x in range(4, 30):
				cy = clampi(cy + rng.randi_range(-1, 1), 34, 48)
				img.set_pixel(x, cy, Color(0.265, 0.265, 0.29))
		"crossing":
			img.fill(Color(0.3, 0.3, 0.33))
			img.fill_rect(Rect2i(0, 2, 16, 5), Color(0.9, 0.9, 0.86))
			img.fill_rect(Rect2i(0, 10, 16, 5), Color(0.9, 0.9, 0.86))
		"sand":
			# Pale sand with lighter and darker grains and a ripple.
			img.fill(Color(0.87, 0.79, 0.6))
			for i in 26:
				img.set_pixel(rng.randi() % 16, rng.randi() % 16, Color(0.93, 0.87, 0.7) if i % 2 == 0 else Color(0.79, 0.7, 0.52))
			for i in 5:
				img.set_pixel(5 + i, 11 - i % 2, Color(0.82, 0.74, 0.56))
		"rock":
			img = Image.create(ROCK_TILE, ROCK_TILE, false, Image.FORMAT_RGBA8)
			_rock_tile(img, rng)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## A cat's poses as pixels, facing right: K outline, B coat, D its markings,
## W chest, E eye, P nose.
const CAT := {
	"sit": [
		".......K..K.", "......KBKKBK", "......KBBBBK", "......KEBBEK", "......KBPPBK", ".....KBBWWK.",
		"....KBBDBWK.", "K..KBBDBBWK.", "KK.KBDBBBWK.", ".KKKBBBBBBK.", "..KKKKKKKKK."],
	"walk_a": [
		"K..........K.K", "KK........KBKB", ".K........KBBE", ".KKKKKKKKKBBBP", "..KBDBDBDBBWWK", "..KBBDBDBBBWK.",
		"..KBBBBBBBBWK.", "..KBKKKKKKBKK.", "..KK......KK.."],
	"walk_b": [
		".K.........K.K", ".KK.......KBKB", "..K.......KBBE", ".KKKKKKKKKBBBP", "..KBDBDBDBBWWK", "..KBBDBDBBBWK.",
		"..KBBBBBBBBWK.", "...KBKKKKBK...", "...KKK..KKK..."],
}
## Ginger tabby, black with a white chest, grey tabby, white with ginger patches.
const CAT_COATS: Array = [
	{"B": Color(0.90, 0.60, 0.32), "D": Color(0.76, 0.44, 0.20), "W": Color(0.98, 0.92, 0.82)},
	{"B": Color(0.24, 0.23, 0.27), "D": Color(0.19, 0.18, 0.22), "W": Color(0.96, 0.96, 0.95)},
	{"B": Color(0.60, 0.59, 0.60), "D": Color(0.42, 0.41, 0.44), "W": Color(0.88, 0.87, 0.86)},
	{"B": Color(0.97, 0.95, 0.91), "D": Color(0.88, 0.62, 0.36), "W": Color(1.0, 1.0, 1.0)}]


static func cat(coat: int, pose: String) -> ImageTexture:
	var key := "cat:%d:%s" % [coat, pose]
	if _cache.has(key):
		return _cache[key]
	var rows: Array = CAT[pose]
	var img := Image.create(String(rows[0]).length(), rows.size(), false, Image.FORMAT_RGBA8)
	var colours := {"K": OUTLINE, "E": Color(0.55, 0.78, 0.35), "P": Color(0.92, 0.58, 0.56)}
	colours.merge(CAT_COATS[coat % CAT_COATS.size()])
	for y in rows.size():
		for x in String(rows[y]).length():
			var c := String(rows[y])[x]
			if c != ".":
				img.set_pixel(x, y, colours[c])
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## Weathered limestone: rounded boulders of mixed sizes with dark cracks
## between them, each lit from the top left in three tones. Cellular noise:
## every pixel belongs to the nearest of nine jittered points, distances wrap
## round the tile so it tiles without a seam, and the border between two cells
## is a crack.
static func _rock_tile(img: Image, rng: RandomNumberGenerator) -> void:
	var n := img.get_width()
	var step := n / 3.0
	var points: Array[Vector2] = []
	var tones: Array[Color] = []
	for cy in 3:
		for cx in 3:
			points.append(Vector2((cx + rng.randf_range(0.15, 0.85)) * step, (cy + rng.randf_range(0.15, 0.85)) * step))
			tones.append(Color(0.6, 0.57, 0.52).lerp(Color(0.72, 0.68, 0.6), rng.randf()))
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d1 := INF
			var d2 := INF
			var near := 0
			var off := Vector2.ZERO
			for i in points.size():
				var d := p - points[i]
				d.x -= n * roundf(d.x / n)
				d.y -= n * roundf(d.y / n)
				var dist := d.length()
				if dist < d1:
					d2 = d1
					d1 = dist
					near = i
					off = d
				elif dist < d2:
					d2 = dist
			var gap := d2 - d1
			if gap < 1.2:
				img.set_pixel(x, y, ROCK_CRACK)
				continue
			# From the boulder's middle (0) to its edge (1), on the lit side or not.
			var t := d1 / (d1 + gap * 0.5)
			var lit := -(off.x + off.y) / maxf(d1, 0.001) * 0.7071 * t
			var c: Color = tones[near]
			if lit > 0.4:
				c = c.lightened(0.16)
			elif lit < -0.3 or (gap < 2.6 and off.y > 0.0):
				c = c.darkened(0.2)
			if rng.randf() < 0.025:
				c = c.darkened(0.14)
			img.set_pixel(x, y, c)


## A boulder for the broken edge of a rocky point, in one of four sizes: an
## irregular round stone lit from the top left, dark and wet at its foot,
## outlined. Cached.
static func boulder(variant: int) -> ImageTexture:
	var key := "boulder:%d" % posmod(variant, BOULDER_SIZES.size())
	if _cache.has(key):
		return _cache[key]
	var size := BOULDER_SIZES[posmod(variant, BOULDER_SIZES.size())]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var base := Color(0.6, 0.57, 0.52).lerp(Color(0.7, 0.66, 0.58), rng.randf())
	# The radius bumps in and out round the stone, so no two are the same oval.
	var bumps: Array[float] = []
	for i in 8:
		bumps.append(rng.randf_range(0.84, 1.0))
	var centre := Vector2(size) * 0.5
	var radius := centre - Vector2(1.5, 1.5)
	for y in size.y:
		for x in size.x:
			var d := (Vector2(x + 0.5, y + 0.5) - centre) / radius
			var a := fposmod(atan2(d.y, d.x) / TAU * 8.0, 8.0)
			var i := int(a)
			if d.length() > lerpf(bumps[i], bumps[(i + 1) % 8], a - i):
				continue
			var c := base
			if d.y > 0.7:
				c = base.darkened(0.45)
			elif d.y > 0.4 or -(d.x + d.y) * 0.7071 < -0.45:
				c = base.darkened(0.22)
			elif -(d.x + d.y) * 0.7071 > 0.3:
				c = base.lightened(0.18)
			img.set_pixel(x, y, c)
	_outline(img)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
