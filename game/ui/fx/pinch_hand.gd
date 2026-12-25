class_name PinchHand
extends SubViewport
## The angler's own hand with finger and thumb together, seen from above, as
## one still picture for the bait bench (owner, 2026-12-25): the game's 3D
## hand (Hand3D) in the player's skin and sleeve, rendered once and kept.
## Its arm runs to the right; draw_on turns it, and mirrors it for the left.

const MM := Vector2(250.0, 132.0)    ## what the picture shows
const TIPS := Vector2(30.0, 96.0)    ## where finger and thumb meet in it
const PIXELS := Vector2i(1250, 660)
const M := 0.001

var picture: Texture2D


func _init() -> void:
	size = PIXELS
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = MM.y * M
	cam.near = 0.01
	cam.far = 1.0
	cam.position = Vector3(0.0, 0.4, 0.0)
	cam.rotation.x = -PI * 0.5
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.6, 0.0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 1.0
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.86, 0.88, 0.95)
	world.environment.ambient_light_energy = 0.42
	add_child(world)
	var hand := Hand3D.new(1, Rig3D.skin_material())
	add_child(hand)
	var pinch := Vector3(-13.0, 47.0, -30.0)
	hand.pose_points(Hand3D.INDEX, hand.reach_points(Hand3D.INDEX, pinch + Vector3(0.0, 2.0, 1.0), Vector3.BACK, 0.35))
	hand.pose_points(Hand3D.THUMB_ID, hand.reach_points(Hand3D.THUMB_ID, pinch + Vector3(-1.0, -3.0, -1.0), Vector3.LEFT, 0.15))
	for c in [Hand3D.MIDDLE, Hand3D.RING, Hand3D.LITTLE]:
		hand.pose_angles(c, Vector4(0.0, 0.85 + 0.12 * c, 1.15, 0.8))
	var tips := Vector3(TIPS.x - MM.x * 0.5, 0.0, TIPS.y - MM.y * 0.5)
	var at := Hand3D.place(pinch, Vector3.UP, Vector3.BACK, tips, Vector3.LEFT, Vector3.UP.rotated(Vector3.LEFT, 1.0))
	hand.transform = Transform3D(at.basis.scaled(Vector3.ONE * M), at.origin * M)
	var arm := MeshInstance3D.new()
	arm.mesh = ArrayMesh.new()
	arm.material_override = Rig3D.sleeve_material()
	Rig3D.shape_arm(arm, 15.0 * M, 27.0 * M, false)
	Rig3D.place_arm(arm, hand.transform.origin, hand.transform.origin + Vector3(0.20, 0.0, 0.012))
	add_child(arm)


## Keeps the picture and gives the 3D scene back.
func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := get_texture().get_image()
	if image != null and not image.is_empty():
		image.generate_mipmaps()
		picture = ImageTexture.create_from_image(image)
	for c in get_children():
		c.queue_free()
	size = Vector2i(2, 2)


## Draws it with finger and thumb at `at`, the arm going away towards
## `angle` (0 is to the right), k pixels per millimetre.
func draw_on(ci: CanvasItem, at: Vector2, angle: float, k: float, left: bool, alpha := 1.0) -> void:
	if picture == null:
		return
	for shade: bool in [true, false]:
		# The mirror comes after the turn, so the left one turns the other way.
		ci.draw_set_transform(at + (Vector2(1.5, 3.5) * k if shade else Vector2.ZERO), -angle if left else angle, Vector2(k, -k if left else k))
		ci.draw_texture_rect(picture, Rect2(-TIPS, MM), false, Color(0, 0, 0, 0.22 * alpha) if shade else Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO)
