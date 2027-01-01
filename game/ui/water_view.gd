class_name WaterView
extends Control
## The sea and sky in 3D (owner, 2026-11-15: option A, photorealistic in
## Godot): a Gerstner-wave sea mesh (ui/sea/sea.gdshader), a static sky
## (ui/sea/sky.gdshader), HDR tonemapping and glow, and a camera that
## reproduces project() exactly, so the 2D overlay (rod, line, rail, rings)
## stays in place on the water. Driven by the simulation's chop, visibility
## and light. The water prototype keeps the old 2D shader.

const SEA_SHADER := preload("res://ui/sea/sea.gdshader")
const SKY_SHADER := preload("res://ui/sea/sky.gdshader")
const GULL_SHADER := preload("res://ui/sea/gull.gdshader")
## Made by tools/water/bake_water.py: wave slopes, caustics, foam.
const WAVES := preload("res://assets/water/waves.webp")
const RAIN_SHADER := preload("res://ui/sea/rain.gdshader")
const MAX_RINGS := 12
const MAX_SHADOWS := 8
## The sun's shadow map is 1024 square: the shadows cover 40 m, and the
## engine's default of 4096 is a large depth texture to fill on a phone.
const SHADOW_ATLAS := 1024
const CAM_NEAR := 0.05
const HORIZON := 0.38
const CAM_HEIGHT := 2.2
const FOV := 0.9
const PALETTES := {
	"dawn": [Color(0.25, 0.32, 0.5), Color(0.95, 0.65, 0.5), Color(0.07, 0.16, 0.25), Color(0.16, 0.33, 0.4)],
	"day": [Color(0.25, 0.5, 0.85), Color(0.7, 0.85, 0.95), Color(0.02, 0.12, 0.2), Color(0.05, 0.26, 0.33)],
	"evening": [Color(0.2, 0.2, 0.42), Color(0.98, 0.55, 0.3), Color(0.06, 0.12, 0.22), Color(0.2, 0.28, 0.35)],
	# Solved back through the ACES curve at EXPOSURE's 1.2 (the horizon less the
	# moon's halo), so the screen shows navy #081221 overhead and slate #102038
	# at the horizon, never black.
	"night": [Color(0.084, 0.121, 0.174), Color(0.102, 0.146, 0.21), Color(0.15, 0.205, 0.28), Color(0.22, 0.32, 0.40)],
}
## Seas of another colour (a spot's sea_look): [deep, shallow] for each slot, in
## place of the PALETTES'. Clear water over pale sand is turquoise (design fill).
const SEA_LOOKS := {
	"tropical": {
		"dawn": [Color(0.05, 0.24, 0.34), Color(0.18, 0.52, 0.56)],
		"day": [Color(0.01, 0.20, 0.33), Color(0.03, 0.47, 0.50)],
		"evening": [Color(0.05, 0.19, 0.31), Color(0.17, 0.42, 0.47)],
		"night": [Color(0.13, 0.225, 0.30), Color(0.20, 0.39, 0.45)],
	},
}
## Sun (moon at night) direction in world space (x right, y up, -z away),
## colour, and how bright its disc and glitter are.
const SUNS := {
	"dawn": [Vector3(0.3, 0.12, -1.0), Color(1.0, 0.72, 0.5), 1.0],
	"day": [Vector3(0.2, 0.75, -0.6), Color(1.0, 0.93, 0.8), 1.0],
	"evening": [Vector3(-0.25, 0.10, -1.0), Color(1.0, 0.55, 0.3), 1.0],
	"night": [Vector3(0.15, 0.45, -0.9), Color(0.68, 0.78, 0.95), 0.03],
}
## The colour of the light that falls on the shore and the angler, where it is
## not the sun's own in SUNS: at sunset the whole sky lights things too, and
## the disc's orange alone turned sand and rock brick red.
const LIGHT_COLOURS := {"evening": Color(1.0, 0.69, 0.47)}
## The moon's light on shore, rod and hands: low, cool and silver (SUNS has its
## colour), from ahead, so it draws edges.
const MOON_ENERGY := 0.45
## How much of it the waves throw back in a wide silver path, so crests read.
const MOON_SHEEN := 0.20
## Fill from the open night sky, as a hemisphere light: colour from above,
## colour from below, strength (owner, 2026-12-22).
const NIGHT_FILL := [Color(0x284066ff), Color(0x0b1018ff), 0.55]
## Tonemap exposure per slot (design fill, tuned by eye on screenshots).
const EXPOSURE := {"dawn": 1.05, "day": 1.0, "evening": 1.05, "night": 1.2}
## Bloom per slot: [brightness it starts at, strength]. At night only lamps,
## the moon and their light on the water are bright, so it starts lower.
const BLOOM := {"dawn": [1.2, 0.7], "day": [1.2, 0.7], "evening": [1.2, 0.7], "night": [0.9, 0.85]}

## Far-shore lights by time of slot (generic city lights, design fill).
const CITY_LIGHTS := {"dawn": 0.3, "day": 0.0, "evening": 0.35, "night": 1.0}

## How each kind of weather (Weather.KINDS) looks, a design fill tuned by eye:
## how grey the sky goes, how much more cloud there is, the mist in the air
## (thickness for each metre) with how much of the sky it hides, and the rain.
const SKIES := {
	"clear": {"grey": 0.0, "cloud": 0.0, "mist": 0.0, "veil": 0.0, "rain": 0.0},
	"cloud": {"grey": 0.55, "cloud": 0.35, "mist": 0.0, "veil": 0.0, "rain": 0.0},
	"rain": {"grey": 0.88, "cloud": 0.6, "mist": 0.009, "veil": 0.35, "rain": 1.0},
	"fog": {"grey": 0.8, "cloud": 0.3, "mist": 0.055, "veil": 0.92, "rain": 0.0},
	"gale": {"grey": 0.6, "cloud": 0.5, "mist": 0.0035, "veil": 0.12, "rain": 0.0},
}
## How light fades in the water. Its green fades by CLEAR_K over the depth a
## white disc is last seen at (Poole and Atkins 1929), for which the clarity
## scale of the place, 1 to 20, is read as metres (design fill);
## red and blue by these shares of that, and pure water takes red away on top.
const CLEAR_K := 1.7
const FADE := Vector3(1.35, 1.0, 1.2)
const PURE := Vector3(0.28, 0.03, 0.005)

## What the water mirrors besides the sky: a second camera under the surface
## sees only things of this render layer, those out over the water (a leaping
## fish, gulls, the neighbours' rods and catches, splashes). Who stands on a
## straight edge beside the player does not show in the water to them: the
## ray would have to bounce on the ground.
const MIRROR_LAYER := 1 << 18
const ARMS_TO_RAD := 0.5         ## the camera turned further than this from the sea leaves the arms behind
const MIRROR_SHARE := 0.5        ## its picture's size against the view's
const MIRROR_YAW := 0.2          ## turned this far the view has the neighbours' rods over the water

## Streaks of rain in view at once.
const RAIN_STREAKS := 620

## The view's turn to the left of straight out over the water, in radians.
## The world is square to the rail (z out over the water); the angler looks
## along the bridge while getting ready (BRIDGE_YAW) and turns to the water
## to cast and fish (0). project() and the 3D camera share it.
const BRIDGE_YAW := 0.9856
## The sun and moon stand this far to the left of straight out, so they are in
## view both along the bridge and facing the water.
const SUN_YAW := 0.49
static var view_yaw := 0.0
## How many metres more the place stands over the sea than usual: a quay at
## low water (Tide.water's drop_m). The eye and the stage rise by it.
static var drop := 0.0

var detail := true
## Quality switches the debug menu flips to find what costs frame time on a
## phone (owner measurement 2026-11-17: worst 1% fell from 47 to 34 fps).
var shadows := true
var glow := true
var lamp_lights := true
var mirrors := true
var lean := false   ## the QualityGovernor's last step: no shadows
var camera: Camera3D
var stage: Stage3D
var rig3d: Rig3D
static var _shore_shader: Shader
var _sea: ShaderMaterial
var _sky: ShaderMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _root: Node3D
var gulls_mm: MultiMeshInstance3D
var fish_world: Fish3D
var splash: Splash3D
var traffic: Traffic3D
var _shot_zoom := 1.0
var _shot_centred := 0.0
var _crop_zoom := 1.0
var _crop_at := Vector2(0.5, 0.5)
var shot: CloseShot              ## the camera's close shots of a fish
var _light := 1.0
var _chop := 0.3
var _mirror: SubViewport
var _mirror_cam: Camera3D
var _mirror_env: Environment
var _mirror_sun: DirectionalLight3D
var weather := "clear"
var sea_look := ""               ## the water's colour (SEA_LOOKS), set before set_conditions
var _rain: MultiMeshInstance3D
var _rain_mat: ShaderMaterial


## Hidden, it rests. Hiding a Control leaves the 3D scene under it on screen,
## so the viewport's 3D is what stops; it comes back when the sea does, or
## when this view goes.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		get_viewport().disable_3d = not visible
	elif what == NOTIFICATION_EXIT_TREE:
		get_viewport().disable_3d = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop = 0.0   # what the last place left
	var root := Node3D.new()
	root.name = "Sea3D"
	add_child(root)
	_sky = ShaderMaterial.new()
	_sky.shader = SKY_SHADER
	_sea = ShaderMaterial.new()
	_sea.shader = SEA_SHADER
	for m: ShaderMaterial in [_sky, _sea]:
		m.set_shader_parameter("cloud_tex", SeaMaps.cloud())
	_sea.set_shader_parameter("waves_tex", WAVES)
	_sea.set_shader_parameter("waves_near", WAVES)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 6.0
	_env.glow_enabled = true
	_env.glow_bloom = 0.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	root.add_child(world_env)
	_sun = DirectionalLight3D.new()
	root.add_child(_sun)
	var mesh := MeshInstance3D.new()
	mesh.mesh = SeaMaps.build_grid()
	mesh.material_override = _sea
	mesh.extra_cull_margin = 16.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	camera = make_camera()
	root.add_child(camera)
	_root = root
	var gull_mm := MultiMesh.new()
	gull_mm.transform_format = MultiMesh.TRANSFORM_3D
	gull_mm.use_custom_data = true
	gull_mm.mesh = GullFlock.gull_mesh()
	gulls_mm = MultiMeshInstance3D.new()
	gulls_mm.multimesh = gull_mm
	var gull_mat := ShaderMaterial.new()
	gull_mat.shader = GULL_SHADER
	gulls_mm.material_override = gull_mat
	gulls_mm.custom_aabb = AABB(Vector3(-200, -5, -300), Vector3(400, 60, 300))
	gulls_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gulls_mm.layers |= MIRROR_LAYER
	root.add_child(gulls_mm)
	fish_world = Fish3D.new()
	fish_world.layers |= MIRROR_LAYER
	root.add_child(fish_world)
	splash = Splash3D.new()
	for mi: MultiMeshInstance3D in splash.get_children():
		mi.layers |= MIRROR_LAYER
	root.add_child(splash)
	traffic = Traffic3D.new()
	root.add_child(traffic)
	rig3d = Rig3D.new()
	camera.add_child(rig3d)
	_make_mirror()
	shot = CloseShot.new(self)
	root.add_child(shot)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS, false)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 40.0


## The mirror: a small picture from under the water, which the sea's shader
## lays over the sky it reflects. Its sun has no shadows and lights nothing
## else, so the picture costs a few draw calls and no second shadow map.
func _make_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.transparent_bg = true
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.positional_shadow_atlas_size = 0
	add_child(_mirror)
	_mirror_env = Environment.new()
	_mirror_env.background_mode = Environment.BG_CLEAR_COLOR
	_mirror_env.sky = _env.sky
	_mirror_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_mirror_cam = Camera3D.new()
	_mirror_cam.cull_mask = MIRROR_LAYER
	camera.cull_mask = 0xFFFFF & ~MIRROR_LAYER
	_mirror_sun = DirectionalLight3D.new()
	_mirror_sun.layers = MIRROR_LAYER
	_root.add_child(_mirror_sun)
	_mirror_cam.environment = _mirror_env
	_mirror.add_child(_mirror_cam)
	_mirror_cam.current = true
	_sea.set_shader_parameter("mirror_tex", _mirror.get_texture())


## Is there something near to mirror? Straight out there is mostly only sky,
## which the sea's shader mirrors by itself, and the second camera rests.
func has_mirror() -> bool:
	return mirrors and not lean and (fish_world.visible or splash.live() > 0 or (stage != null and absf(camera.rotation.y) > MIRROR_YAW))


func _process(_delta: float) -> void:
	var on := has_mirror() and is_visible_in_tree()
	_sea.set_shader_parameter("mirror_on", 1.0 if on else 0.0)
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	_mirror.size = Vector2i((size * MIRROR_SHARE).max(Vector2(16, 16)))
	var xf := mirrored(camera.global_transform)
	_mirror_cam.transform = xf
	_mirror_cam.set_frustum(camera.size, Vector2(camera.frustum_offset.x, -camera.frustum_offset.y), camera.near, 400.0)


## The camera at xf as it stands under the water, looking up through the
## surface: what it sees, turned upside down, is what the water mirrors.
static func mirrored(xf: Transform3D) -> Transform3D:
	var flip := Vector3(1.0, -1.0, 1.0)
	var b := xf.basis
	return Transform3D(Basis(b.x * flip, -b.y * flip, b.z * flip), xf.origin * flip)


## The water of a position: its depth_profile and how clear it is (metres to
## a white disc's last sight), which say how far down one sees and the bed.
func set_water(profile: Array, clarity_m: float) -> void:
	var at: Array[Vector2] = []
	for p: Dictionary in profile:
		at.append(Vector2(float(p["distance_m"]), float(p["depth_m"])))
	while at.size() < 3:
		at.append(at[at.size() - 1] + Vector2(20.0, 0.0))
	_sea.set_shader_parameter("bed_depth", Vector3(at[0].y, at[1].y, at[2].y))
	_sea.set_shader_parameter("bed_at", Vector2(at[1].x, at[2].x))
	_sea.set_shader_parameter("absorb", fade_of(clarity_m))


static func fade_of(clarity_m: float) -> Vector3:
	return FADE * CLEAR_K / maxf(clarity_m, 1.0) + PURE


## A camera that sees exactly what project() computes: at CAM_HEIGHT, looking
## level along -z, with the frustum shifted so the horizon sits at HORIZON.
static func make_camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, eye_height(), 0.0)
	cam.near = CAM_NEAR
	cam.far = 9000.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.set_frustum(CAM_NEAR * FOV, Vector2(0.0, -(0.5 - HORIZON) * CAM_NEAR * FOV), CAM_NEAR, 9000.0)
	cam.current = true
	return cam


## weather: one of Weather.KINDS; light already has its share of it (CatchModel).
## wind: metres sideways the rain drifts for each metre it falls, x to the
## right and z towards the angler.
func set_conditions(slot: String, chop: float, visibility: float, light: float, kind := "clear", wind := Vector2.ZERO) -> void:
	weather = kind
	var look: Dictionary = SKIES[kind]
	var grey := float(look["grey"])
	var palette: Array = grey_palette(palette_of(slot, sea_look), grey)
	var sun: Array = (SUNS[slot] as Array).duplicate()
	sun[1] = (sun[1] as Color).lerp(Color.BLACK, grey * 0.9)   # its glow in the air goes behind the cloud
	sun[2] = float(sun[2]) * pow(1.0 - grey, 2.0)
	var sun_dir := (sun[0] as Vector3).normalized().rotated(Vector3.UP, SUN_YAW)
	for m: ShaderMaterial in [_sky, _sea]:
		m.set_shader_parameter("sky_top", palette[0])
		m.set_shader_parameter("sky_horizon", palette[1])
		m.set_shader_parameter("sun_dir", sun_dir)
		m.set_shader_parameter("sun_color", sun[1])
		m.set_shader_parameter("sun_power", sun[2])
		m.set_shader_parameter("cloud_cover", minf(0.25 + 0.45 * chop + float(look["cloud"]), 0.98))
		m.set_shader_parameter("light", light)
		m.set_shader_parameter("city_lights", float(CITY_LIGHTS[slot]) * (1.0 - 0.75 * float(look["veil"])))
	_sea.set_shader_parameter("moon_sheen", MOON_SHEEN * (1.0 - grey) if slot == "night" else 0.0)
	_sea.set_shader_parameter("rain", look["rain"])
	_sea.set_shader_parameter("chop", chop)
	_chop = chop
	if stage != null:
		stage.set_sea(chop)
		stage.set_wet(float(look["rain"]))
	_sea.set_shader_parameter("visibility", visibility)
	_sea.set_shader_parameter("water_deep", palette[2])
	_sea.set_shader_parameter("water_shallow", palette[3])
	_sea.set_shader_parameter("detail", 1.0 if detail else 0.0)
	_env.tonemap_exposure = EXPOSURE[slot]
	_env.glow_hdr_threshold = BLOOM[slot][0]
	_env.glow_intensity = BLOOM[slot][1]
	_sky.set_shader_parameter("fill_sky", NIGHT_FILL[0])
	_sky.set_shader_parameter("fill_ground", NIGHT_FILL[1])
	_sky.set_shader_parameter("fill", NIGHT_FILL[2] if slot == "night" else 0.0)
	# Under cloud the light comes from the whole sky: paler, weaker from the sun.
	_sun.light_color = (LIGHT_COLOURS.get(slot, SUNS[slot][1]) as Color).lerp(Color(0.86, 0.9, 0.95), grey)
	_mirror_sun.light_color = _sun.light_color
	_sun.light_energy = (MOON_ENERGY if slot == "night" else 0.25 + 1.6 * light) * (1.0 - 0.6 * grey)
	_mirror_sun.light_energy = _sun.light_energy
	_env.fog_enabled = float(look["mist"]) > 0.0
	_env.fog_density = look["mist"]
	_env.fog_sky_affect = look["veil"]
	_env.fog_light_color = (palette[1] as Color).lerp(palette[0], 0.12)
	set_rain(float(look["rain"]), wind, (palette[1] as Color).lerp(Color.WHITE, 0.35))
	_light = light
	traffic.set_air((palette[1] as Color).lerp(palette[0], 0.25), float(CITY_LIGHTS[slot]), float(look["mist"]))
	splash.set_tint((palette[1] as Color).lerp(Color.WHITE, 0.45) * clampf(0.35 + 0.65 * light, 0.0, 1.0))
	_apply_quality()
	if sun_dir.y > 0.0:
		_sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP if absf(sun_dir.x) + absf(sun_dir.z) > 0.01 else Vector3.FORWARD)
		_mirror_sun.transform = _sun.transform


## A slot's palette over a sea of this look ("" for the ordinary one).
static func palette_of(slot: String, look: String) -> Array:
	return (PALETTES[slot] as Array).slice(0, 2) + (SEA_LOOKS[look][slot] as Array) if SEA_LOOKS.has(look) else PALETTES[slot]


## A slot's palette under cloud: each colour goes to its own grey, a little
## blue; the sky overhead comes down to the horizon's.
static func grey_palette(palette: Array, grey: float) -> Array:
	var out: Array = []
	var low := (palette[1] as Color).get_luminance()
	for i in palette.size():
		var c: Color = palette[i]
		var l := lerpf(c.get_luminance(), low, 0.25) if i == 0 else (low * 0.9 if i == 1 else c.get_luminance())
		out.append(c.lerp(Color(l * 0.95, l, l * 1.06), grey * (1.0 if i < 2 else 0.55)))
	return out


## Rain before the camera, 0..1; built the first time it falls.
func set_rain(amount: float, wind: Vector2, tint: Color) -> void:
	if amount <= 0.0:
		if _rain != null:
			_rain.visible = false
		return
	if _rain == null:
		_rain = _make_rain()
		_root.add_child(_rain)
	_rain.visible = true
	_rain_mat.set_shader_parameter("amount", amount)
	_rain_mat.set_shader_parameter("lean", Vector3(wind.x, 0.0, wind.y))
	_rain_mat.set_shader_parameter("tint", tint)


func _make_rain() -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = RAIN_STREAKS
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in RAIN_STREAKS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = RAIN_SHADER
	mi.material_override = _rain_mat
	mi.custom_aabb = AABB(Vector3(-200, -50, -300), Vector3(400, 200, 600))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Puts the standing place of a kind (Stage3D.KINDS) in the scene; "" or an
## unknown kind leaves only the sea.
func set_stage(kind: String, look: String = "") -> void:
	if stage != null and stage.kind == kind and stage.look == look:
		return
	if stage != null:
		stage.queue_free()
		stage = null
	stage = Stage3D.make(kind, look)
	_sea.shader = sea_shader(stage is Beach3D)
	_sea.set_shader_parameter("edge_out", stage.edge_z if stage != null else 0.0)
	_sea.set_shader_parameter("lap", 1.0 if stage is Rocks3D or (stage is Quay3D and look != Stage3D.TIMBER) else 0.0)
	if stage is Beach3D:
		_sea.set_shader_parameter("shore_plane", (stage as Beach3D).shore_plane())
	if stage != null:
		_root.add_child(stage)
		stage.position.y = Stage3D.DECK_Y + drop
		stage.lights_enabled = lamp_lights
		stage.set_light(_light)
		stage.set_sea(_chop)
		stage.set_wet(float(SKIES[weather]["rain"]))


## The sea's shader; over a beach a variant that clears in the shallows. Only
## there is the sea see-through, so only there does it cost blending.
static func sea_shader(shore: bool) -> Shader:
	if not shore:
		return SEA_SHADER
	if _shore_shader == null:
		_shore_shader = Shader.new()
		_shore_shader.code = SEA_SHADER.code.replace("render_mode ", "#define SHORE\nrender_mode depth_draw_always, ")
	return _shore_shader


## The place's own skyline (Horizon) for a position facing a compass
## direction; an empty profile keeps the generic ridge.
func set_horizon(prof: Dictionary, facing: String) -> void:
	var on := not prof.is_empty()
	var tex: ImageTexture = ImageTexture.create_from_image(Horizon.image(prof)) if on else null
	for m: ShaderMaterial in [_sky, _sea]:
		m.set_shader_parameter("horizon_on", 1.0 if on else 0.0)
		m.set_shader_parameter("horizon_bearing", Horizon.bearing(facing))
		m.set_shader_parameter("horizon_tex", tex)


## Rings and boils on the surface, from SplashFx.rings (world: x right, z out).
## At most MAX_RINGS, the strongest first when there are more.
func set_rings(rings: Array[Dictionary], extra: Array[Vector4] = []) -> void:
	_sea.set_shader_parameter("ring_count", 0)
	var packed := pack_rings(rings, extra)
	_sea.set_shader_parameter("rings", packed)
	_sea.set_shader_parameter("ring_count", packed.size())


## The shader's ring array (x, z in the sea's own coordinates where z runs
## away as a negative number; radius; strength). Extra rings come first.
static func pack_rings(rings: Array[Dictionary], extra: Array[Vector4] = []) -> PackedVector4Array:
	var live: Array[Vector4] = []
	live.append_array(extra)
	for r: Dictionary in rings:
		var world: Vector2 = r["world"]
		var strength := SplashFx.ring_alpha(r)
		if strength > 0.02:
			live.append(Vector4(world.x, -world.y, SplashFx.ring_radius(r), strength))
	live.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w > b.w)
	var out := PackedVector4Array()
	for v: Vector4 in live.slice(0, MAX_RINGS):
		out.append(v)
	return out


## A fish under the surface as soft dark blobs along its spine (water
## metres, head first); strength 0..1 hides it with distance and clarity.
## An empty spine clears the shadow.
func set_fish_shadow(spine: PackedVector2Array, radius_m: float, strength: float) -> void:
	var out := PackedVector4Array()
	if spine.size() >= 2 and strength > 0.01:
		var step := float(spine.size() - 1) / float(MAX_SHADOWS - 1)
		for i in MAX_SHADOWS:
			var p: Vector2 = spine[mini(int(roundf(step * i)), spine.size() - 1)]
			var s := float(i) / float(MAX_SHADOWS - 1)
			out.append(Vector4(p.x, -p.y, maxf(radius_m * (0.6 + 0.8 * sin(PI * clampf(s * 0.9 + 0.05, 0.0, 1.0))), 0.06), strength))
	_sea.set_shader_parameter("shadow_count", 0)
	_sea.set_shader_parameter("fish_shadow", out if not out.is_empty() else PackedVector4Array([Vector4()]))
	_sea.set_shader_parameter("shadow_count", out.size())


## A node of its own in the 3D scene (Arrival).
func add_to_scene(node: Node3D) -> void:
	_root.add_child(node)


func set_view_yaw(yaw: float) -> void:
	view_yaw = yaw
	if not shot.is_on():
		camera.rotation.y = yaw


## The angler's eye over the sea.
static func eye_height() -> float:
	return CAM_HEIGHT + drop


func set_drop(m: float) -> void:
	camera.position.y += m - drop
	drop = m
	if stage != null:
		stage.position.y = Stage3D.DECK_Y + drop


## How high the waves near the shore stand, metres (sea.gdshader, `amp`): what
## floats among them is drawn this much higher, or they would hide it.
func wave_m() -> float:
	return 0.04 + 0.26 * _chop


## The camera away from the angler's eye (CloseShot): its place, its field of
## view as a share of FOV, how far the picture's middle has moved from the
## horizon to the lens (0..1), and how far the standing place is lifted. The
## rig keeps pointing out over the water, so it leaves the picture.
func set_shot(xf: Transform3D, zoom: float, centred: float, raise: float) -> void:
	camera.transform = xf
	_shot_zoom = zoom
	_shot_centred = centred
	_apply_lens()
	rig3d.transform = Transform3D(xf.basis.inverse() * Basis(Vector3.UP, view_yaw), Vector3.ZERO)
	# Turned down to a fish on the sand, the picture would show where the arms end.
	rig3d.visible = centred < 0.5 and xf.basis.z.angle_to(Basis(Vector3.UP, view_yaw).z) < ARMS_TO_RAD
	if stage != null:
		stage.position.y = Stage3D.DECK_Y + drop + raise
	# Up close the sun's shadows need the whole of their map near the camera.
	_sun.directional_shadow_max_distance = lerpf(40.0, 3.0, centred)


## A crop of the view (ViewFeel): how much closer, and the point of the view
## in the picture's middle, in shares. A crop of a flat picture is the same
## crop of the lens, so what is drawn over the sea can follow it exactly.
func set_crop(zoom: float, at: Vector2) -> void:
	_crop_zoom = zoom
	_crop_at = at
	_apply_lens()


func _apply_lens() -> void:
	var tall := CAM_NEAR * FOV * _shot_zoom
	var wide := tall * size.x / maxf(size.y, 1.0)
	var middle := Vector2(0.0, -(0.5 - HORIZON) * tall * (1.0 - _shot_centred))
	middle += Vector2((_crop_at.x - 0.5) * wide, (0.5 - _crop_at.y) * tall)
	camera.set_frustum(tall / _crop_zoom, middle, CAM_NEAR, 9000.0)


func set_shadows(on: bool) -> void:
	shadows = on
	_apply_quality()


func set_lean(on: bool) -> void:
	lean = on
	_apply_quality()


## What is in view of the 3D scene, for showing it part by part behind the
## passage view: the sea first, which is the most to compile.
func parts_in_view() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in _root.get_children() + (stage.get_children() if stage != null else []) + [rig3d]:
		if n is Node3D and n.visible and not n is Camera3D and n != stage and not n is Light3D:
			out.append(n)
	return out


func set_glow(on: bool) -> void:
	glow = on
	_apply_quality()


func set_lamp_lights(on: bool) -> void:
	lamp_lights = on
	_apply_quality()


## Shadows only when the sun is up enough to show them: at night the moon's
## shadows are invisible and not worth a pass.
func _apply_quality() -> void:
	_env.glow_enabled = glow
	_sun.shadow_enabled = shadows and not lean and _light > 0.3 and float(SKIES[weather]["grey"]) < 0.7
	if stage:
		stage.lights_enabled = lamp_lights
		stage.set_light(_light)


## Debug menu: switch the extra water detail off and on to measure its cost.
func set_detail(on: bool) -> void:
	detail = on
	_sea.set_shader_parameter("detail", 1.0 if on else 0.0)


func shader_parameter(name_id: String) -> Variant:
	return _sea.get_shader_parameter(name_id)


## Screen position of a point on the water (x metres to the right, z metres
## away), at height h above the surface. Same camera as the shader.
static func project(world: Vector2, h: float, view_size: Vector2) -> Vector2:
	var aspect := view_size.x / maxf(view_size.y, 1.0)
	var c := cos(view_yaw)
	var sn := sin(view_yaw)
	var x := world.x * c + world.y * sn
	var z := maxf(world.y * c - world.x * sn, 0.5)
	var u := 0.5 + x / (z * aspect * FOV)
	var v := HORIZON + (eye_height() - h) / (z * FOV)
	return Vector2(u * view_size.x, v * view_size.y)


## Distance of a water point in front of the view (negative: behind it).
static func view_depth(world: Vector2) -> float:
	return world.y * cos(view_yaw) - world.x * sin(view_yaw)
