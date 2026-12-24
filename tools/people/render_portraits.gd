extends SceneTree
## Renders the portraits of the anglers a player can be (AnglerLook, shown by
## AnglerPicker): each from the hips up with a rod in hand, on a clear
## background. Not part of the game or its exports. Run under a display, from
## the repo root:
##   OUT="$PWD/game/assets/people/portraits" \
##   xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --script "$PWD/tools/people/render_portraits.gd"
const SIZE := Vector2i(368, 600)
const TALL_M := 0.97       # shown from top to bottom
const OVER_M := 0.06       # above the head
const ROD := Vector3(-0.10, 1.0, 0.10)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.80, 0.88, 1.0)
	env.environment.ambient_light_energy = 0.42
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	vp.add_child(env)
	for l: Array in [[Vector3(-32, 38, 0), Color(1.0, 0.94, 0.85), 0.95], [Vector3(-18, -150, 0), Color(1.0, 0.82, 0.62), 0.6]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_color = l[1]
		sun.light_energy = l[2]
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 16.0
	vp.add_child(cam)
	for look: Dictionary in AnglerLook.LOOKS:
		var person := Person3D.make(look["figure"])
		vp.add_child(person)
		person.rotation.y = 0.22
		person.pose_body(0.0, -0.05, Vector2.ZERO, 0.0)
		var tall: float = (person.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb().end.y
		var hand := Vector3(-0.27, tall * 0.62, 0.24)
		person.pose_hand("R", hand, ROD.normalized())
		person.pose_hand("L", Person3D.HANG, Vector3(0.0, 0.2, 1.0))
		person.add_child(_rod(hand))
		var middle := tall + OVER_M - TALL_M / 2.0
		cam.position = Vector3(0.0, middle + 0.05, TALL_M / 2.0 / tan(deg_to_rad(cam.fov / 2.0)))
		cam.look_at(Vector3(0.0, middle, 0.0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.fix_alpha_edges()
		img.save_webp(out.path_join(String(look["figure"]) + ".webp"), true, 0.86)
		print("wrote ", look["figure"])
		person.free()
	quit()


## A rod through the closed hand: a dark blank over a cork handle.
func _rod(hand: Vector3) -> Node3D:
	var rod := Node3D.new()
	for part: Array in [[0.0055, 0.0035, 1.6, 0.86, Color(0.10, 0.11, 0.13)], [0.0125, 0.0115, 0.42, -0.06, Color(0.72, 0.55, 0.38)]]:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = part[0]
		mesh.top_radius = part[1]
		mesh.height = part[2]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[4]
		mat.roughness = 0.45
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position.y = part[3]
		rod.add_child(mi)
	rod.transform = Transform3D(Basis(Quaternion(Vector3.UP, ROD.normalized())), hand)
	return rod
