class_name Person3D
extends Node3D
## One real person of the shore (2026-12-23): a body, clothes, hair and hat
## from MakeHuman's CC0 data, built by tools/people/build_people.py into
## assets/people/ (a skinned mesh with a skeleton of 21 bones, one colour
## atlas and one normal map each). The body faces +Z and stands on y = 0.
## The arms are solved every frame (two bones each) so both hands stay closed
## round the rod wherever it goes; the spine, the head and the breath follow
## what the angler is doing. Visual only.

const DIR := "res://assets/people/"
## The elbows fall down, a little out and back.
const ELBOW := Vector3(0.45, -1.0, -0.35)
## Where a hand hangs when it holds nothing (the left; the right mirrors it).
const HANG := Vector3(0.25, 0.80, 0.05)
const FEET := 0.075      ## how far each leg is turned in

static var _materials := {}

var figure := ""        ## its name in DIR
var skeleton: Skeleton3D
var _bone := {}


static func make(name_of: String) -> Person3D:
	var person := from_body((load(DIR + name_of + ".glb") as PackedScene).instantiate(), materials(name_of))
	person.figure = name_of
	return person


## A person from a loaded model and its two materials (skin and cloth, hair).
static func from_body(body: Node3D, mats: Array[StandardMaterial3D]) -> Person3D:
	var person := Person3D.new()
	person.add_child(body)
	person.skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	for i in person.skeleton.get_bone_count():
		person._bone[person.skeleton.get_bone_name(i).replace(".", "_")] = i
	var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	for k in 2:
		mesh.set_surface_override_material(k, mats[k])
	# The model stands with its legs apart; bring the feet nearer.
	for side: String in ["L", "R"]:
		var turn := Quaternion(Vector3.BACK, -FEET if side == "L" else FEET)
		person._turn("upper_leg_" + side, turn)
		person._turn("foot_" + side, turn.inverse())
	return person


## The two materials of a figure: skin and cloth, then hair (cut out).
static func materials(figure: String) -> Array[StandardMaterial3D]:
	if _materials.has(figure):
		return _materials[figure]
	_materials[figure] = skin_and_hair(load(DIR + figure + ".webp"), load(DIR + figure + "_nor.webp"))
	return _materials[figure]


static func skin_and_hair(colour: Texture2D, normal: Texture2D) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	for k in 2:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = colour
		mat.roughness = 0.78 if k == 0 else 0.6
		mat.metallic_specular = 0.35
		if k == 0:
			mat.normal_enabled = true
			mat.normal_texture = normal
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.42
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		out.append(mat)
	return out


## Bends the back and turns the head. lean: forward (+) or back (-); twist:
## to the left (+); look: Vector2(yaw, pitch down) of the head; all radians.
func pose_body(lean: float, twist: float, look: Vector2, breath: float) -> void:
	var half := Quaternion(Vector3.UP, twist * 0.5) * Quaternion(Vector3.RIGHT, lean * 0.5)
	_turn("spine", half)
	_turn("chest", half * Quaternion(Vector3.RIGHT, -0.018 * breath))
	_turn("neck", Quaternion(Vector3.UP, look.x * 0.4) * Quaternion(Vector3.RIGHT, look.y * 0.4 - lean * 0.4))
	_turn("head", Quaternion(Vector3.UP, look.x * 0.6) * Quaternion(Vector3.RIGHT, look.y * 0.6 - lean * 0.4))


## Puts a hand ("L" or "R") at a point, closed round something that runs
## along dir (towards the thumb). Call after pose_body.
func pose_hand(side: String, at: Vector3, dir: Vector3) -> void:
	var sign := 1.0 if side == "L" else -1.0
	var upper: int = _bone["upper_arm_" + side]
	var lower: int = _bone["lower_arm_" + side]
	var hand: int = _bone["hand_" + side]
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var grip := skeleton.get_bone_rest(_bone["grip_" + side])
	# Turn the fist about the rod until its wrist points back at the elbow.
	var y := dir.normalized()
	var back := shoulder + Vector3(sign * 0.14, -0.3, -0.05) - at
	var z := (back - y * back.dot(y)).normalized()
	var wrist := grip.affine_inverse().origin
	var turn := Basis(y.cross(z), y, z) * Basis(Vector3.UP, -atan2(wrist.x, wrist.z))
	var target := Transform3D(turn, at) * grip.affine_inverse()
	# Two bones to the wrist, the elbow hanging.
	var bone_a := skeleton.get_bone_rest(lower).origin
	var bone_b := skeleton.get_bone_rest(hand).origin
	var a := bone_a.length()
	var b := bone_b.length()
	var reach := target.origin - shoulder
	var d := clampf(reach.length(), absf(a - b) + 0.01, a + b - 0.004)
	reach = reach.normalized()
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var pole := ELBOW * Vector3(sign, 1.0, 1.0)
	pole = (pole - reach * pole.dot(reach)).normalized()
	var elbow := shoulder + reach * along + pole * sqrt(maxf(a * a - along * along, 0.0))
	var end := shoulder + reach * d
	skeleton.set_bone_global_pose(upper, Transform3D(Basis(Quaternion(bone_a.normalized(), (elbow - shoulder).normalized())), shoulder))
	skeleton.set_bone_global_pose(lower, Transform3D(Basis(Quaternion(bone_b.normalized(), (end - elbow).normalized())), elbow))
	skeleton.set_bone_global_pose(hand, Transform3D(target.basis, end))


## Standing with nothing in the hands.
func pose_stand() -> void:
	pose_body(0.02, 0.0, Vector2.ZERO, 0.0)
	for side: String in ["L", "R"]:
		_turn("upper_leg_" + side, Quaternion.IDENTITY)
		_turn("lower_leg_" + side, Quaternion.IDENTITY)
		_turn("foot_" + side, Quaternion.IDENTITY)
		pose_hand(side, hang(side), Vector3(0.0, 0.1, 1.0))


## A step of a walk (phase in radians, 0 to TAU for two steps), arms swinging.
func pose_walk(phase: float) -> void:
	pose_body(0.04, 0.10 * sin(phase), Vector2(-0.10 * sin(phase), 0.05), 0.0)
	pose_steps(phase, 1.0)
	for side: String in ["L", "R"]:
		var swing := -sin(phase + (0.0 if side == "L" else PI))
		pose_hand(side, hang(side) + Vector3(0.0, 0.07 * absf(swing), 0.26 * swing), Vector3(0.0, 0.25 + 0.5 * maxf(swing, 0.0), 1.0))


## The legs alone: walk 0 stands, 1 walks; brace sets one foot forward and
## one back, to hold against a fish.
func pose_steps(phase: float, walk: float, brace := 0.0) -> void:
	for side: String in ["L", "R"]:
		var at := phase + (0.0 if side == "L" else PI)
		var feet := Quaternion(Vector3.BACK, (-FEET if side == "L" else FEET) * (1.0 - walk))
		var step := (-0.30 if side == "L" else 0.20) * brace
		_turn("upper_leg_" + side, feet * Quaternion(Vector3.RIGHT, (-0.48 * sin(at) - 0.08) * walk + step))
		_turn("lower_leg_" + side, Quaternion(Vector3.RIGHT, (0.12 + 0.75 * maxf(cos(at + 0.35), 0.0)) * walk + 0.22 * brace))
		_turn("foot_" + side, feet.inverse() * Quaternion(Vector3.RIGHT, -0.10 * walk - 0.10 * brace))


## Where a hand hangs at the person's side.
static func hang(side: String) -> Vector3:
	return HANG * Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)


## The middle of a closed hand now, in the person's space (used by the tests).
func hand_at(side: String) -> Vector3:
	return skeleton.get_bone_global_pose(_bone["grip_" + side]).origin


func _turn(bone: String, q: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_bone[bone], q)
