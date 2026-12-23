extends SceneTree
## Renders the shore's people (Person3D, tools/people/build_people.py) into
## the walkable world's frames: four directions (down, left, right, up) by
## PixelArt.FIGURE_STEPS + 1 frames (standing, then a walk of two steps), one
## sheet per figure, so the street's people are the same people as at the rail
## (2026-12-23). The heads are drawn larger, as pixel art has them.
## Not part of the game or its exports. Run under a display, from the repo root:
##   SRC=<folder with NAME.glb, NAME.webp, NAME_nor.webp> \
##   OUT="$PWD/game/assets/people/sprites" \
##   xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --script "$PWD/tools/sprites/render_people.gd"
## FIGURES (comma separated) picks the figures; PixelArt.FIGURES by default.
const SCALE := 6              # rendered this many times larger, then reduced
const YAW := [0.0, -PI / 2.0, PI / 2.0, PI]   # PixelArt.Dir: DOWN, LEFT, RIGHT, UP
const HEAD := 1.42
const TALL_M := 2.06          # metres shown top to bottom

var _vp: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var src := OS.get_environment("SRC")
	var out := OS.get_environment("OUT")
	var wanted := OS.get_environment("FIGURES")
	var names := wanted.split(",") if wanted != "" else PackedStringArray(PixelArt.FIGURES)
	var w := PixelArt.FIGURE_FRAME.x
	var h := PixelArt.FIGURE_FRAME.y
	DirAccess.make_dir_recursive_absolute(out)
	_vp = SubViewport.new()
	_vp.size = PixelArt.FIGURE_FRAME * SCALE
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 1.0
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 0.9
	_vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = TALL_M
	var tilt := deg_to_rad(18.0)
	var centre := Vector3(0, TALL_M * 0.5 - 0.10, 0)
	cam.position = centre + Vector3(0, sin(tilt), cos(tilt)) * 6.0
	_vp.add_child(cam)
	cam.look_at(centre)
	for n in names:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(src.path_join(n + ".glb"), state) != OK:
			push_error("cannot read " + n)
			continue
		var person := Person3D.from_body(doc.generate_scene(state), Person3D.skin_and_hair(
			ImageTexture.create_from_image(Image.load_from_file(src.path_join(n + ".webp"))),
			ImageTexture.create_from_image(Image.load_from_file(src.path_join(n + "_nor.webp")))))
		_vp.add_child(person)
		person.skeleton.set_bone_pose_scale(person.skeleton.find_bone("head"), Vector3.ONE * HEAD)
		var steps := PixelArt.FIGURE_STEPS
		var sheet := Image.create(w * (steps + 1), h * 4, false, Image.FORMAT_RGBA8)
		for dir in 4:
			person.rotation.y = YAW[dir]
			for frame in steps + 1:
				if frame == 0:
					person.pose_stand()
				else:
					person.pose_walk(TAU * (frame - 1) / steps)
				for i in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				sheet.blit_rect(_reduce(_vp.get_texture().get_image(), w, h), Rect2i(0, 0, w, h), Vector2i(frame * w, dir * h))
		sheet.save_png(out.path_join(n + ".png"))
		print("wrote ", n)
		person.free()
	quit()


## SCALE x SCALE blocks to one pixel: the colour of the block's opaque
## pixels, kept where at least half the block is covered; then a dark outline.
func _reduce(big: Image, w: int, h: int) -> Image:
	big.convert(Image.FORMAT_RGBA8)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var sum := Color(0, 0, 0, 0)
			var n := 0
			for dy in SCALE:
				for dx in SCALE:
					var c := big.get_pixel(x * SCALE + dx, y * SCALE + dy)
					if c.a > 0.5:
						sum += c
						n += 1
			if n * 2 >= SCALE * SCALE:
				var c := sum / float(n)
				# Small figures read better with more colour than a photo has.
				c = Color.from_hsv(c.h, minf(c.s * 1.25, 1.0), minf(c.v * 1.12, 1.0))
				img.set_pixel(x, y, c)
	PixelArt._outline(img)
	return img
