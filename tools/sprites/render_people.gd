extends SceneTree
## Renders Kenney's Mini Characters (CC0) into the walkable world's 26x26
## person frames: four directions (down, left, right, up) by three frames
## (standing, then the walk's two steps), one 78x104 sheet per figure, so the
## street's people are the same people as at the rail (2026-12-13).
## Not part of the game or its exports. Run under a display, from the repo root:
##   SRC="<pack>/Models/GLB format" OUT="$PWD/game/assets/characters/sprites" \
##   xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --script "$PWD/tools/sprites/render_people.gd"
## FIGURES (comma separated, without .glb) picks the figures; all humans by default.
const W := 26
const H := 26
const SCALE := 4              # rendered this many times larger, then reduced
const YAW := [0.0, -PI / 2.0, PI / 2.0, PI]   # PixelArt.Dir: DOWN, LEFT, RIGHT, UP
const HUMANS := "character-male-a,character-male-b,character-male-c,character-male-d,character-male-e,character-male-f,character-male-g,character-female-a,character-female-b,character-female-c,character-female-d,character-female-e,character-female-f"

var _vp: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var src := OS.get_environment("SRC")
	var out := OS.get_environment("OUT")
	var names := (OS.get_environment("FIGURES") if OS.get_environment("FIGURES") != "" else HUMANS).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(W * SCALE, H * SCALE)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.9
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 0.7
	_vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.83          # metres shown top to bottom: the 0.67 m model is about 21 px
	var tilt := deg_to_rad(20.0)
	var centre := Vector3(0, 0.4, 0)
	cam.position = centre + Vector3(0, sin(tilt), cos(tilt)) * 4.0
	_vp.add_child(cam)
	cam.look_at(centre)
	for n in names:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(src.path_join(n + ".glb"), state) != OK:
			push_error("cannot read " + n)
			continue
		var fig: Node3D = doc.generate_scene(state)
		_vp.add_child(fig)
		var anim := fig.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var sheet := Image.create(W * 3, H * 4, false, Image.FORMAT_RGBA8)
		for dir in 4:
			fig.rotation.y = YAW[dir]
			for frame in 3:
				var name := "idle" if frame == 0 else "walk"
				anim.play(name)
				var length := anim.current_animation_length
				anim.seek(0.0 if frame == 0 else length * (0.25 if frame == 1 else 0.75), true)
				anim.pause()
				for i in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				sheet.blit_rect(_reduce(_vp.get_texture().get_image()), Rect2i(0, 0, W, H), Vector2i(frame * W, dir * H))
		sheet.save_png(out.path_join(n.trim_prefix("character-") + ".png"))
		print("wrote ", n)
		fig.free()
	quit()


## SCALE x SCALE blocks to one pixel: the colour of the block's opaque
## pixels, kept where at least half the block is covered; then a dark outline.
func _reduce(big: Image) -> Image:
	big.convert(Image.FORMAT_RGBA8)
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in H:
		for x in W:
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
				c.a = 1.0
				img.set_pixel(x, y, c)
	PixelArt._outline(img)
	return img
