class_name Arrival
extends Node3D
## The camera comes down to the water (2026-12-23), where the screen used to
## go black between the street and the rod: it starts high behind the place
## with the player's own figure at the edge, comes down over their shoulder
## and stops at their eye, and the rod rises into view. The street's camera
## has moved in on the same person just before (Main._still). Visual only.

const TIME_S := 2.0
const FIGURE := "female-c"                    ## the player in the streets (WorldScreen.PLAYER_FIGURE)
const FROM := Vector3(2.6, 7.4, 9.5)          ## where it starts, from the eye: right, up, back
const OVER := Vector3(0.75, 0.75, 2.6)        ## and what it bends towards: over the right shoulder
const LOOK := Vector3(-1.2, -1.6, -7.0)       ## what it looks at first, from the eye
const HIDE_M := 0.75                          ## nearer than this the figure would fill the view
const ROD_FROM := 0.72                        ## the share of the way at which the rod starts to rise
const ROD_DROP_M := 0.75
const ROD := Vector3(0.10, 0.62, 0.78)        ## how the figure holds it

var water: WaterView
var share := 0.0
var _figure: Person3D
var _t := 0.0


func _init(p_water: WaterView = null) -> void:
	water = p_water
	if water == null or water.stage == null:
		return
	_figure = Person3D.make(FIGURE)
	add_child(_figure)
	_figure.pose_body(0.04, 0.0, Vector2(0.0, 0.08), 0.0)
	var dir := ROD.normalized()
	var hand := Stage3D.HANDS + Vector3(0.0, 0.04, 0.02)
	_figure.pose_hand("R", hand, dir)
	_figure.pose_hand("L", hand + dir * Stage3D.FORE_M * 0.9, dir)
	var blank := CylinderMesh.new()
	blank.bottom_radius = 0.011
	blank.top_radius = 0.003
	blank.height = Stage3D.ROD_LEN + Stage3D.BUTT_M
	blank.radial_segments = 6
	var rod := MeshInstance3D.new()
	rod.mesh = blank
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.10, 0.11)
	mat.roughness = 0.3
	rod.material_override = mat
	rod.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir)), hand + dir * (blank.height * 0.5 - Stage3D.BUTT_M))
	_figure.add_child(rod)
	_place()


## Moves the camera on; true once it has reached the eye.
func step(delta: float) -> bool:
	_t += delta
	share = clampf(_t / TIME_S, 0.0, 1.0)
	_place()
	if share >= 1.0:
		water.rig3d.position = Vector3.ZERO
	return share >= 1.0


func finish() -> void:
	_t = TIME_S


func _place() -> void:
	if water == null:
		return
	var cam := path(share, WaterView.view_yaw)
	water.set_shot(cam, 1.0, 0.0, 0.0)
	var up := smoothstep(ROD_FROM, 1.0, share)
	water.rig3d.visible = up > 0.0
	water.rig3d.position = Vector3(0.0, -ROD_DROP_M * (1.0 - up), 0.0)
	if _figure != null:
		_figure.transform = Transform3D(Basis(Vector3.UP, PI + WaterView.view_yaw * 0.35), Vector3(0.0, water.stage.position.y, 0.12))
		_figure.visible = cam.origin.distance_to(eye(0.0).origin) > HIDE_M


static func eye(yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(0.0, WaterView.CAM_HEIGHT, 0.0))


## The camera at a share of the way: a bent path that starts and ends gently.
static func path(at: float, yaw: float) -> Transform3D:
	var k := at * at * (3.0 - 2.0 * at)
	k = lerpf(k, 1.0 - pow(1.0 - at, 3.0), 0.45)      # quick away, slow to arrive
	var to := eye(yaw)
	var from := to.origin + to.basis * FROM
	var over := to.origin + to.basis * OVER
	var pos := from.lerp(over, k).lerp(over.lerp(to.origin, k), k)
	var first := Transform3D(Basis.IDENTITY, from).looking_at(to.origin + to.basis * LOOK, Vector3.UP).basis
	return Transform3D(Basis(Quaternion(first).slerp(Quaternion(to.basis), smoothstep(0.0, 1.0, k))), pos)
