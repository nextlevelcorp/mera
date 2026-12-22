class_name SeaMaps
extends RefCounted
## Textures for the 3D sea and sky, made in code (no image assets): a tileable
## ripple normal map and a tileable cloud and noise map. Seeded, so every run
## draws the same sea. Made once and shared.

static var _ripple: ImageTexture
static var _cloud: ImageTexture


static func ripple() -> ImageTexture:
	if _ripple == null:
		var noise := FastNoiseLite.new()
		noise.seed = 11
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.045
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 3
		var img := noise.get_seamless_image(256, 256)
		img.convert(Image.FORMAT_RGBA8)
		img.bump_map_to_normal_map(3.0)
		img.generate_mipmaps()
		_ripple = ImageTexture.create_from_image(img)
	return _ripple


static func cloud() -> ImageTexture:
	if _cloud == null:
		var noise := FastNoiseLite.new()
		noise.seed = 23
		noise.noise_type = FastNoiseLite.TYPE_PERLIN
		noise.frequency = 0.012
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 5
		var img := noise.get_seamless_image(256, 256)
		img.convert(Image.FORMAT_L8)
		img.generate_mipmaps()
		_cloud = ImageTexture.create_from_image(img)
	return _cloud


## The sea surface as a fan around the angler: rings spaced geometrically
## from under the angler to the horizon, and columns spread evenly over the
## angles the view can turn to (the look along the bridge is 56 degrees off
## the water, plus half the field of view). A rectangular grid left a wedge
## of sky showing where the view turned past its edge. Vertices are dense
## close by, where waves are seen, and sparse far away.
static func build_grid(rows: int = 150, cols: int = 150, near_m: float = 0.5, far_m: float = 7000.0, half_angle_deg: float = 105.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(half_angle_deg)
	for r in rows:
		var d := near_m * pow(far_m / near_m, float(r) / float(rows - 1))
		for c in cols:
			var a := lerpf(-half, half, float(c) / float(cols - 1))
			st.add_vertex(Vector3(d * sin(a), 0.0, -d * cos(a)))
	for r in rows - 1:
		for c in cols - 1:
			var i := r * cols + c
			st.add_index(i)
			st.add_index(i + cols)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + cols)
			st.add_index(i + cols + 1)
	return st.commit()


static var _grain: ImageTexture
static var _grain_n: ImageTexture


## Fine grain for paving and worn paint: an albedo/roughness map and its normal map.
static func grain() -> ImageTexture:
	_make_grain()
	return _grain


static func grain_normal() -> ImageTexture:
	_make_grain()
	return _grain_n


static func _make_grain() -> void:
	if _grain != null:
		return
	var noise := FastNoiseLite.new()
	noise.seed = 41
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.16
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	var img := noise.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGBA8)
	var bump := img.duplicate() as Image
	bump.bump_map_to_normal_map(2.5)
	bump.generate_mipmaps()
	img.adjust_bcs(1.0, 0.3, 1.0)
	img.generate_mipmaps()
	_grain = ImageTexture.create_from_image(img)
	_grain_n = ImageTexture.create_from_image(bump)


static var _skin: ImageTexture
static var _weave: ImageTexture
const SKIN_PX := 128
const WEAVE_PX := 64


## Skin close up (skin.gdshader): the small cells between pores with creases
## running across the fingers. R and G hold the relief's slope along the two
## axes (0.5 is flat), B the unevenness of its sheen.
static func skin() -> ImageTexture:
	if _skin == null:
		var cells := _noise_bytes(FastNoiseLite.TYPE_CELLULAR, 53, 0.075, 1, SKIN_PX, SKIN_PX)
		# Drawn narrow and stretched, so the lines run across.
		var lines := _noise_bytes(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 67, 0.09, 2, SKIN_PX / 4, SKIN_PX)
		var patches := _noise_bytes(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 71, 0.03, 3, SKIN_PX, SKIN_PX)
		var n := SKIN_PX * SKIN_PX
		var h := PackedFloat32Array()
		h.resize(n)
		for i in n:
			var line := absf(float(lines[i]) / 127.5 - 1.0)
			h[i] = 0.6 * minf(float(cells[i]) / 110.0, 1.0) + 0.55 * minf(line * 3.0, 1.0)
		var out := PackedByteArray()
		out.resize(n * 3)
		for y in SKIN_PX:
			var row := y * SKIN_PX
			var below := ((y + 1) % SKIN_PX) * SKIN_PX
			for x in SKIN_PX:
				var i := row + x
				out[i * 3] = clampi(int(127.5 + 110.0 * (h[row + (x + 1) % SKIN_PX] - h[i])), 0, 255)
				out[i * 3 + 1] = clampi(int(127.5 + 110.0 * (h[below + x] - h[i])), 0, 255)
				out[i * 3 + 2] = clampi(int(float(patches[i]) * 0.6 + h[i] * 88.0), 0, 255)
		var img := Image.create_from_data(SKIN_PX, SKIN_PX, false, Image.FORMAT_RGB8, out)
		img.generate_mipmaps()
		_skin = ImageTexture.create_from_image(img)
	return _skin


## Woven cloth as a normal map: threads passing over and under each other.
static func weave() -> ImageTexture:
	if _weave == null:
		var img := Image.create(WEAVE_PX, WEAVE_PX, false, Image.FORMAT_RGBA8)
		const THREADS := 8
		for y in WEAVE_PX:
			for x in WEAVE_PX:
				var u := float(x) / WEAVE_PX * THREADS
				var v := float(y) / WEAVE_PX * THREADS
				var over := (int(u) + int(v)) % 2 == 0
				var across := sin(PI * fposmod(v if over else u, 1.0))
				var along := sin(PI * fposmod(u if over else v, 1.0))
				var k := sqrt(across) * (0.45 + 0.55 * along)
				img.set_pixel(x, y, Color(k, k, k))
		img.bump_map_to_normal_map(3.0)
		img.generate_mipmaps()
		_weave = ImageTexture.create_from_image(img)
	return _weave


## Seamless noise as bytes, w x h, stretched to a SKIN_PX square.
static func _noise_bytes(kind: FastNoiseLite.NoiseType, noise_seed: int, freq: float, octaves: int, w: int, h: int) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = kind
	noise.frequency = freq
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	noise.fractal_octaves = octaves
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var img := noise.get_seamless_image(w, h)
	img.convert(Image.FORMAT_L8)
	if w != SKIN_PX or h != SKIN_PX:
		img.resize(SKIN_PX, SKIN_PX, Image.INTERPOLATE_BILINEAR)
	return img.get_data()
