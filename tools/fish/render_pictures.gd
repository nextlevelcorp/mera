extends SceneTree
## Renders a still picture of every species from the game's own 3D fish
## (Fish3D): side on for the album, the catch card and the bait board, and
## from above for the bucket. Needs a display (xvfb-run is enough):
##   godot --path game --rendering-driver opengl3 --script ../tools/fish/render_pictures.gd
## Writes game/assets/fish/pic/ID.webp and ID_top.webp; with ids after "--",
## only theirs.

const OVER := 3   ## drawn this much larger, then reduced


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := ProjectSettings.globalize_path("res://assets/fish/pic/")
	DirAccess.make_dir_recursive_absolute(out)
	var side := _studio(Vector2i(640, 320), FishPicture.FRAME.y)
	var top := _studio(Vector2i(320, 160), FishPicture.FRAME.y)
	var only := OS.get_cmdline_user_args()
	for id: String in FishModel.looks()["species"]:
		if not only.is_empty() and not id in only:
			continue
		# A squid lies on its side: its fins would be seen edge on.
		var back := Vector3(0.0, 0.45, 0.9) if FishModel.of(id).is_squid() else Vector3.UP
		await _shoot(side, id, back, Vector2i(640, 320), out + id + ".webp")
		await _shoot(top, id, Vector3.BACK, Vector2i(320, 160), out + id + "_top.webp")
	quit()


func _studio(px: Vector2i, tall: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = px * OVER
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.80, 0.86, 0.92)
	mat.sky_horizon_color = Color(0.95, 0.97, 0.98)
	mat.ground_horizon_color = Color(0.70, 0.72, 0.73)
	mat.ground_bottom_color = Color(0.48, 0.50, 0.53)
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.1
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 24, 0)
	sun.light_energy = 1.25
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = tall
	cam.position = Vector3(0, 0, 3)
	vp.add_child(cam)
	var fish := Fish3D.new()
	fish.name = "Fish"
	vp.add_child(fish)
	return vp


func _shoot(vp: SubViewport, id: String, back: Vector3, px: Vector2i, path: String) -> void:
	var fish := vp.get_node("Fish") as Fish3D
	fish.set_species(id)
	var spine := PackedVector3Array()
	for k in 13:
		spine.append(Vector3(0.5 - k / 12.0, 0.0, 0.0))
	fish.show_along(spine, back, 1.0, 0.0)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS)
	img.save_webp(path, true, 0.88)
