class_name Splash3D
extends Node3D
## Splashes on the 3D sea (2026-12-23): a pool of bursts that share one mesh
## of drops; splash.gdshader flies them. strength 0..1.2: a lure landing is
## about 0.3, a fish falling back from a jump 1.2.

const POOL := 5
const DROPS := 170
const LIFE_S := 1.3
const FULL_SIZE_M := 8.0   ## up to here a splash has its own size
const LARGEST := 2.2
const SHADER := preload("res://ui/sea/splash.gdshader")

static var _drops: MultiMesh

var _ages: Array[float] = []
var _next := 0


func _init() -> void:
	for i in POOL:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = drops()
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
		mi.visible = false
		add_child(mi)
		_ages.append(LIFE_S)


## The drops' own numbers, seeded, so every run draws the same splash.
static func drops() -> MultiMesh:
	if _drops == null:
		_drops = MultiMesh.new()
		_drops.transform_format = MultiMesh.TRANSFORM_3D
		_drops.use_custom_data = true
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		_drops.mesh = quad
		_drops.instance_count = DROPS
		var rng := RandomNumberGenerator.new()
		rng.seed = 17
		for i in DROPS:
			_drops.set_instance_transform(i, Transform3D.IDENTITY)
			_drops.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), float(i) / DROPS))
	return _drops


func set_tint(tint: Color) -> void:
	for mi: MultiMeshInstance3D in get_children():
		(mi.material_override as ShaderMaterial).set_shader_parameter("tint", tint)


## A splash is drawn larger the farther out it is, as the fish is, so that it
## can be read on a phone.
func burst(at: Vector3, strength: float) -> void:
	var mi: MultiMeshInstance3D = get_child(_next)
	_ages[_next] = 0.0
	_next = (_next + 1) % POOL
	mi.position = at
	mi.scale = Vector3.ONE * scale_at(Vector2(at.x, at.z).length())
	mi.visible = true
	(mi.material_override as ShaderMaterial).set_shader_parameter("strength", strength)
	(mi.material_override as ShaderMaterial).set_shader_parameter("age", 0.0)


static func scale_at(distance_m: float) -> float:
	return clampf(distance_m / FULL_SIZE_M, 1.0, LARGEST)


func step(delta: float) -> void:
	for i in POOL:
		if _ages[i] >= LIFE_S:
			continue
		_ages[i] += delta
		var mi: MultiMeshInstance3D = get_child(i)
		mi.visible = _ages[i] < LIFE_S
		(mi.material_override as ShaderMaterial).set_shader_parameter("age", _ages[i])


func live() -> int:
	var n := 0
	for a: float in _ages:
		n += 1 if a < LIFE_S else 0
	return n
