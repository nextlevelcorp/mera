class_name PhotoShot
extends Node3D
## The scene of the photo mode (2026-12-23): the player's own figure stands
## where they fish, back to the water, and holds up the catch, while the
## camera goes round them. All in the fishing scene itself, in its light and
## weather, so the picture shows the real shore and hour. PhotoView holds the
## fingers, the keys and the print. Visual only.

const FIGURE := "female-c"                 ## the player in the streets (WorldScreen.PLAYER_FIGURE)
const POSES: Array[String] = ["show", "lens", "high", "kiss"]
const TURN := Vector2(-1.25, 1.25)         ## how far round the figure the camera goes (radians): the sea stays behind
const TIP := Vector2(-0.10, 0.55)          ## how far down and up
const NEAR_FAR := Vector2(0.62, 3.2)       ## metres from the camera to what it looks at
const ZOOM := 0.75                         ## the lens, as a share of WaterView.FOV
const SMALL_M := 0.24                      ## a fish shorter than this hangs from the line; longer ones lie in both hands
const FLASH := Color(1.0, 0.96, 0.90)
const SOFT := 9.0                          ## how fast the camera follows the fingers

var water: WaterView
var pose := 0
var turn := Vector2(0.38, 0.05)            ## where the fingers put the camera: round and up
var far := 1.75
var _turn := turn                          ## and where it is now
var _far := 3.2
var _fish := Fish3D.new()
var _line: MeshInstance3D
var _person: Person3D
var _light: OmniLight3D
var _length := 0.3
var _hands := {}                           ## where the pose puts everything now, eased towards the pose chosen
var _t := 0.0


func _init(p_water: WaterView = null) -> void:
	water = p_water
	_person = Person3D.make(FIGURE)
	add_child(_person)
	_fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_person.add_child(_fish)
	var thread := CylinderMesh.new()
	thread.top_radius = 0.0007
	thread.bottom_radius = 0.0007
	thread.height = 1.0
	thread.radial_segments = 5
	_line = MeshInstance3D.new()
	_line.mesh = thread
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.90, 0.93)
	mat.roughness = 0.3
	_line.material_override = mat
	_person.add_child(_line)
	_light = OmniLight3D.new()
	_light.light_color = FLASH
	_light.omni_range = 5.0
	add_child(_light)
	if water != null and water.stage != null:
		_person.transform = Transform3D(Basis.IDENTITY, water.stage.transform * water.stage.photo_spot())


func set_fish(species_id: String, length_cm: float) -> void:
	_fish.set_species(species_id)
	_length = length_cm / 100.0
	_hands = {}


func next_pose() -> void:
	pose = (pose + 1) % POSES.size()


## The fingers: by = the share of the screen they moved, across and down.
func drag(by: Vector2) -> void:
	turn = Vector2(clampf(turn.x - by.x * 3.0, TURN.x, TURN.y), clampf(turn.y + by.y * 1.6, TIP.x, TIP.y))


## Nearer (more than 1) or further.
func closer(by: float) -> void:
	far = clampf(far / maxf(by, 0.01), NEAR_FAR.x, NEAR_FAR.y)


func step(delta: float) -> void:
	_t += delta
	var k := 1.0 - exp(-SOFT * delta)
	_turn = _turn.lerp(turn, k)
	_far = lerpf(_far, far, k)
	var want := holding(POSES[pose], _length)
	if _hands.is_empty():
		_hands = want
	for part: String in want:
		_hands[part] = lerp(_hands[part], want[part], k)
	_hold()
	_aim()


## Where a pose puts the fish (mouth and tail) and the two hands, in the
## figure's space: x to its left, z towards the camera.
static func holding(how: String, length: float) -> Dictionary:
	if length < SMALL_M:
		var fist: Vector3 = {"show": Vector3(-0.26, 1.42, 0.34), "lens": Vector3(-0.10, 1.40, 0.56), "high": Vector3(-0.22, 1.80, 0.20), "kiss": Vector3(-0.05, 1.66 + length * 0.1, 0.27)}[how]
		var mouth := fist + Vector3(0.0, -0.105, 0.0)
		return {"mouth": mouth, "tail": mouth + Vector3(0.0, -length, 0.0), "back": Vector3(0.95, 0.0, -0.30), "right": fist, "right_dir": Vector3(0.12, 1.0, 0.10),
			"left": Person3D.hang("L"), "left_dir": Vector3(0.0, 0.1, 1.0), "sag": 0.0, "lean": 0.0}
	var middle: Vector3 = {"show": Vector3(0.0, 1.14, 0.31), "lens": Vector3(0.0, 1.20, 0.53), "high": Vector3(0.0, 1.80, 0.16), "kiss": Vector3(0.12, 1.42, 0.30)}[how]
	var along: Vector3 = {"show": Vector3(1.0, -0.16, 0.0), "lens": Vector3(1.0, -0.10, 0.0), "high": Vector3(1.0, -0.06, 0.0), "kiss": Vector3(0.80, -0.42, 0.22)}[how].normalized()
	var mouth := middle - along * length * 0.5
	if how == "kiss":
		mouth = Vector3(0.0, 1.515, 0.165)      # at the lips
	var tail := mouth + along * length
	return {"mouth": mouth, "tail": tail, "back": Vector3.UP, "right": mouth.lerp(tail, 0.27) + Vector3(0.0, -0.075 * length, 0.0), "right_dir": Vector3(along.x, 0.2, 0.3),
		"left": mouth.lerp(tail, minf(0.83, 0.75 / length)), "left_dir": -along, "sag": 0.06, "lean": -0.05 if how == "high" else (0.03 if how == "lens" else 0.0)}


func _hold() -> void:
	var breath := sin(_t * 1.7)
	var look := Vector2(clampf(_turn.x, -0.8, 0.8), clampf(-_turn.y * 0.5, -0.2, 0.1))   # at the camera
	if POSES[pose] == "kiss":
		look = Vector2(0.0, 0.02)
	_person.pose_body(float(_hands["lean"]) + 0.008 * sin(_t * 0.6), 0.05 + 0.02 * sin(_t * 0.43), look, breath)
	var up := Vector3(0.0, 0.0025 * breath, 0.0)
	_person.pose_hand("R", (_hands["right"] as Vector3) + up, _hands["right_dir"])
	_person.pose_hand("L", (_hands["left"] as Vector3) + up, _hands["left_dir"])
	var mouth: Vector3 = _hands["mouth"] + up
	var tail: Vector3 = _hands["tail"] + up
	var hung := _length < SMALL_M
	var swing := Vector3(0.018 * sin(_t * 1.3), 0.0, 0.010 * sin(_t * 0.9)) if hung else Vector3.ZERO
	var pts := PackedVector3Array()
	for i in 13:
		var u := i / 12.0
		pts.append(mouth.lerp(tail, u) + swing * (0.3 + u) + Vector3(0.0, -float(_hands["sag"]) * _length * sin(PI * u), 0.0))
	_fish.show_along(pts, _hands["back"], _length, 0.22)
	_line.visible = hung
	if hung:
		var top: Vector3 = _hands["right"] + up + Vector3(0.0, -0.022, 0.0)   # out of the bottom of the fist
		var way := top - pts[0]
		_line.transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1.0, way.length(), 1.0)), (top + pts[0]) * 0.5)


## The camera on its round: far away it looks at the whole figure, up close
## at the fish.
func _aim() -> void:
	if water == null:
		return
	var fish_at: Vector3 = (_hands["mouth"] as Vector3).lerp(_hands["tail"], 0.5)
	var whole := Vector3(fish_at.x * 0.3, 1.22 + maxf(fish_at.y - 1.22, 0.0) * 0.45, 0.10)
	var at := fish_at.lerp(whole, smoothstep(NEAR_FAR.x + 0.25, 1.9, _far))
	at = _person.transform * at
	var way := Vector3(sin(_turn.x) * cos(_turn.y), sin(_turn.y), cos(_turn.x) * cos(_turn.y))
	var from := at + way * _far
	from.y = maxf(from.y, _person.position.y + 0.45)
	var cam := CloseShot.look(from, at)
	# Weak at noon, a phone's flash at night.
	_light.position = cam * Vector3(-0.15, 0.25, 0.0)
	_light.light_energy = lerpf(1.1, 0.45, clampf(water._light, 0.0, 1.0)) * clampf(_far, 0.5, 2.2)
	water.set_shot(cam, ZOOM, 1.0, 0.0)
	water._sun.directional_shadow_max_distance = _far + 5.0   # the figure's own shadow on the ground too


## The picture in the frame: the middle of the view, share of its height
## tall, drawn again at its own size (not the phone's), without the keys.
func picture(size: Vector2i, share: float) -> Image:
	var vp := SubViewport.new()
	vp.size = size
	vp.world_3d = water.camera.get_world_3d()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.set_frustum(WaterView.CAM_NEAR * WaterView.FOV * ZOOM * share, Vector2.ZERO, WaterView.CAM_NEAR, water.camera.far)
	cam.transform = water.camera.global_transform
	vp.add_child(cam)
	add_child(vp)
	cam.current = true
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
