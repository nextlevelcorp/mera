class_name HutRoom
extends Node3D
## The inside of the angler's hut (2026-12-23): a wooden room by the water
## with the tank under its window, the named big fish on boards on the left
## wall, the records in frames on the right one and what was found along the
## shore on the shelf below them. The window shows the home shore in the hour
## and weather it is there now (TitleScene's far shore), and that light lies
## on the floor. Corners and the feet of things are shaded once into the
## walls' vertices, because this renderer has no such shading of its own.
## Visual only: what hangs where comes from Hut, Legends and ShoreFinds.

const SIZE := Vector3(5.2, 2.65, 4.2)        ## across, up, deep; the back wall is at -z
const WINDOW := Rect2(-1.45, 1.66, 2.90, 0.74)   ## in the back wall: x, y up from the floor
const TANK_AT := Vector3(0.0, 0.80, -1.62)
const BOARD := Vector2(0.62, 0.31)
const FRAME := Vector2(0.62, 0.47)
const FRAMES := 8
const GRAIN_M := 1.1                          ## one repeat of the wood on the still parts
const VIEW_PX := Vector2i(1024, 300)
## The light in the room by slot: what the window lays on the floor, its colour
## and direction, the air's own light, and how bright the view is (tuned by eye).
const LIGHTS := {
	"dawn": {"sun": Color(1.0, 0.70, 0.45), "power": 2.4, "dir": Vector3(0.75, -1.0, 1.0), "air": Color(0.62, 0.58, 0.66), "view": 0.9},
	"day": {"sun": Color(1.0, 0.95, 0.85), "power": 3.2, "dir": Vector3(0.30, -1.3, 1.0), "air": Color(0.82, 0.86, 0.90), "view": 0.95},
	"evening": {"sun": Color(1.0, 0.52, 0.26), "power": 2.4, "dir": Vector3(-0.75, -1.0, 1.0), "air": Color(0.62, 0.52, 0.58), "view": 0.9},
	"night": {"sun": Color(0.45, 0.60, 0.95), "power": 0.25, "dir": Vector3(0.30, -1.2, 1.0), "air": Color(0.30, 0.34, 0.46), "view": 1.0},
}
const MEDALS := {"bronze": Color(0.72, 0.42, 0.24), "silver": Color(0.74, 0.78, 0.83), "gold": Color(0.95, 0.70, 0.25)}

var tank: Tank3D
var view: TitleScene                  ## what the window shows
var _view_port := SubViewport.new()
var _env := Environment.new()
var _patch := MeshInstance3D.new()    ## the window's light on the floor
var _batch := {}                      ## material -> SurfaceTool of the still parts, one draw call each
var _pane: ShaderMaterial
var _wall_wood: StandardMaterial3D
var _wood: StandardMaterial3D
var _dark: StandardMaterial3D
var _pine: StandardMaterial3D
var _paint: StandardMaterial3D
var _brass: StandardMaterial3D
var _legends: Array[Fish3D] = []
var _legend_names: Array[Label3D] = []
var _legend_shapes: Array[MeshInstance3D] = []   ## what a board waits for, as a shadow on it
var _records: Array[Dictionary] = []  ## {node, picture, words, medal}
var _shelf := {}                      ## kind -> {mm, words}
var _shades: Array[AABB] = []         ## what darkens the walls and floor near it


func _init(in_steps := false) -> void:
	if not in_steps:
		for step: Callable in build_steps():
			step.call()


## The making of the room in parts, so the loading view can show a frame
## between them (HutScreen.build_steps).
func build_steps() -> Array[Callable]:
	return [_materials, _build_air, func() -> void: tank = Tank3D.new(), _build_tank_stand, _build_window, _build_lamp, _build_boards,
		_build_frames, _build_shelf, _build_corner,
		_build_shell,     # late: it is shaded by what stands before it
		_lay_still_parts]


func _build_air() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.02, 0.02, 0.03)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 5.0
	_env.glow_enabled = true
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.1
	_env.glow_intensity = 0.6
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://ui/sea/window_light.gdshader")
	_patch.material_override = glow
	add_child(_patch)


func _lay_still_parts() -> void:
	for mat: Material in _batch:
		_part(self, (_batch[mat] as SurfaceTool).commit(), mat)
	_batch.clear()
	set_light("day", "clear", "istanbul")


## The home shore's hour and weather (WorldClock), and which home it is.
func set_light(slot: String, weather: String, look: String) -> void:
	var l: Dictionary = LIGHTS.get(slot, LIGHTS["day"])
	var grey := float(WaterView.SKIES[weather]["grey"])
	_lay_light(l["dir"])
	var glow := _patch.material_override as ShaderMaterial
	glow.set_shader_parameter("tint", (l["sun"] as Color).lerp(Color(0.80, 0.86, 0.95), grey))
	glow.set_shader_parameter("power", float(l["power"]) * 0.16 * (1.0 - 0.9 * grey))
	_env.ambient_light_color = (l["air"] as Color).lerp(Color(0.42, 0.46, 0.52) * (l["air"] as Color).get_luminance() * 2.0, grey * 0.6)
	_env.ambient_light_energy = 1.0
	_pane.set_shader_parameter("power", l["view"])
	view.look = look
	view.set_sky(slot, weather)


## The window's light falls along dir on the floor: the opening's four corners
## carried down there, its bars drawn by the shader.
func _lay_light(dir: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for uv: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		var from := Vector3(lerpf(WINDOW.position.x, WINDOW.end.x, uv.x), lerpf(WINDOW.end.y, WINDOW.position.y, uv.y), -SIZE.z * 0.5)
		st.set_uv(uv)
		st.add_vertex(from + dir * (from.y - 0.006) / -dir.y)
	_patch.mesh = st.commit()


## The named big fish by their place on the wall: {species_id, name} of each
## one landed, {} for a board still empty; species: what each board waits for.
func set_legends(fish: Array, species: Array) -> void:
	for i in _legends.size():
		var l: Dictionary = fish[i] if i < fish.size() else {}
		_legend_names[i].text = String(l.get("name", "?"))
		_legends[i].visible = not l.is_empty()
		_legend_shapes[i].visible = l.is_empty()
		(_legend_shapes[i].material_override as StandardMaterial3D).albedo_texture = FishPicture.texture_of(String(species[i]))
		if not l.is_empty():
			_legends[i].set_species(String(l["species_id"]))
			var spine := PackedVector3Array()
			for k in 9:
				var u := float(k) / 8.0
				# A cast on a board bends a little, its middle out from the wood.
				spine.append(Vector3(0.24 - 0.48 * u, 0.034 + 0.012 * sin(u * PI * 1.4), 0.055 + 0.018 * sin(u * PI)))
			_legends[i].show_along(spine, Vector3.UP, 0.48, 0.25)


## The records (Hut.records), with their words: {species_id, medal, words}.
func set_records(rows: Array) -> void:
	for i in _records.size():
		var r: Dictionary = rows[i] if i < rows.size() else {}
		var f := _records[i]
		(f["picture"] as MeshInstance3D).visible = not r.is_empty()
		(f["medal"] as MeshInstance3D).visible = not r.is_empty()
		(f["words"] as Label3D).text = String(r.get("words", ""))
		if not r.is_empty():
			((f["picture"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_texture = FishPicture.texture_of(String(r["species_id"]))
			((f["medal"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = MEDALS[r["medal"]]


## How many of each kind were found along the shore (ShoreFinds.count).
func set_finds(counts: Dictionary) -> void:
	for kind: String in _shelf:
		var n := int(counts.get(kind, 0))
		var mm: MultiMesh = _shelf[kind]["mm"]
		mm.visible_instance_count = mini(n, mm.instance_count)
		(_shelf[kind]["words"] as Label3D).text = "×%d" % n


## The view outside is drawn only while the window can be seen.
func show_window(on: bool) -> void:
	_view_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## Where a board or a frame is, for a tap: {kind, index, at}.
func things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _legends.size():
		out.append({"kind": "legend", "index": i, "at": (_legends[i].get_parent() as Node3D).position})
	for i in _records.size():
		out.append({"kind": "record", "index": i, "at": (_records[i]["node"] as Node3D).position})
	return out


func _materials() -> void:
	_wall_wood = _planks("weathered_brown_planks", Color(1.25, 1.16, 1.02))
	_net(_wall_wood)
	_wood = _planks("wood_floor_deck", Color(0.80, 1.02, 1.55))
	_dark = _planks("weathered_brown_planks", Color(0.78, 0.66, 0.55))
	_pine = _planks("wood_floor_deck", Color(1.20, 1.68, 2.45))
	_paint = StandardMaterial3D.new()
	_paint.albedo_color = Color(0.74, 0.95, 0.90)
	_paint.albedo_texture = SeaMaps.grain()
	_paint.uv1_triplanar = true
	_paint.uv1_world_triplanar = true
	_paint.uv1_scale = Vector3.ONE * 5.0
	_paint.roughness = 0.55
	_brass = StandardMaterial3D.new()
	_brass.albedo_color = Color(0.80, 0.60, 0.30)
	_brass.metallic = 0.5
	_brass.roughness = 0.4


## Wood as one picture laid along the grain, without relief or sheen: it fills
## the screen here, and this halves the hut's frame (measured).
static func _planks(asset: String, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/3d/%s/diff.webp" % asset)
	m.albedo_color = tint
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## For a wall or the floor: lit by the points of its net, which carry its shade.
static func _net(m: StandardMaterial3D) -> void:
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.vertex_color_use_as_albedo = true


func _build_tank_stand() -> void:
	tank.position = TANK_AT + Vector3(0, 0.02, 0)
	add_child(tank)
	var w := TankShoal.SIZE.x + 0.12
	var d := TankShoal.SIZE.z + 0.10
	var stand := AABB(Vector3(-w * 0.5, 0.0, TANK_AT.z - d * 0.5), Vector3(w, TANK_AT.y, d))
	_shades.append(stand)
	_box(self, Vector3(w, TANK_AT.y - 0.08, d - 0.06), Vector3(0, (TANK_AT.y - 0.08) * 0.5, TANK_AT.z), _paint)
	_box(self, Vector3(w + 0.06, 0.05, d + 0.04), Vector3(0, TANK_AT.y - 0.025, TANK_AT.z), _wood)
	_box(self, Vector3(w + 0.02, 0.06, d), Vector3(0, 0.03, TANK_AT.z), _dark)
	# Its doors: boards a little out from the body, each with a brass knob.
	for i in 4:
		var x := (float(i) - 1.5) * w / 4.0
		_box(self, Vector3(w / 4.0 - 0.05, TANK_AT.y - 0.24, 0.018), Vector3(x, 0.37, TANK_AT.z + d * 0.5 - 0.022), _paint)
		var knob := _part(self, Tank3D._ball(0.016, 10), _brass)
		knob.position = Vector3(x + (0.19 if i % 2 == 0 else -0.19), 0.44, TANK_AT.z + d * 0.5)
	# The lid with the lamp in it, and the frame that holds the glass.
	var top := TANK_AT.y + 0.02 + TankShoal.SIZE.y
	_box(self, Vector3(w, 0.09, d), Vector3(0, top + 0.045, TANK_AT.z), _wood)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_box(self, Vector3(0.026, TankShoal.SIZE.y, 0.026), Vector3(x * (TankShoal.SIZE.x * 0.5 + 0.02), TANK_AT.y + 0.02 + TankShoal.SIZE.y * 0.5, TANK_AT.z + z * (TankShoal.SIZE.z * 0.5 + 0.02)), _dark)


func _build_window() -> void:
	var vp := _view_port
	vp.size = VIEW_PX
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	view = TitleScene.new()
	view.far_only = true
	vp.add_child(view)
	_pane = ShaderMaterial.new()
	_pane.shader = preload("res://ui/sea/hut_window.gdshader")
	_pane.set_shader_parameter("view", vp.get_texture())
	var quad := QuadMesh.new()
	quad.size = WINDOW.size * 1.35     # stands behind the opening, so it shifts as the head moves
	var pane := _part(self, quad, _pane)
	pane.position = Vector3(WINDOW.get_center().x, WINDOW.get_center().y, -SIZE.z * 0.5 - 0.45)
	var z := -SIZE.z * 0.5
	var c := WINDOW.get_center()
	for s: float in [-1.0, 1.0]:
		_box(self, Vector3(WINDOW.size.x + 0.16, 0.08, 0.14), Vector3(c.x, c.y + s * (WINDOW.size.y * 0.5 + 0.02), z), _paint)
		_box(self, Vector3(0.08, WINDOW.size.y + 0.10, 0.14), Vector3(c.x + s * (WINDOW.size.x * 0.5 + 0.02), c.y, z), _paint)
	for k in [-1, 0, 1]:
		_box(self, Vector3(0.035 if k != 0 else 0.055, WINDOW.size.y, 0.05), Vector3(c.x + float(k) * WINDOW.size.x * 0.25, c.y, z - 0.02), _paint)
	_box(self, Vector3(WINDOW.size.x, 0.028, 0.04), Vector3(c.x, c.y + 0.12, z - 0.02), _paint)
	# The sill, with a small boat on it.
	_box(self, Vector3(WINDOW.size.x + 0.26, 0.035, 0.20), Vector3(c.x, WINDOW.position.y - 0.035, z + 0.09), _wood)


## The lamp over the room: an enamel shade on a cord.
func _build_lamp() -> void:
	var at := Vector3(1.50, 2.27, -0.45)
	var shade := CylinderMesh.new()
	shade.top_radius = 0.045
	shade.bottom_radius = 0.20
	shade.height = 0.15
	shade.cap_bottom = false
	shade.radial_segments = 28
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.30, 0.48, 0.50)
	enamel.roughness = 0.3
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(self, shade, enamel).position = at + Vector3(0, 0.07, 0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(2.4, 1.75, 1.0)
	_part(self, Tank3D._ball(0.045, 14), glow).position = at
	_box(self, Vector3(0.012, SIZE.y - at.y - 0.14, 0.012), at + Vector3(0, (SIZE.y - at.y) * 0.5 + 0.07, 0), _dark)
	for place: Array in [[at + Vector3(0, -0.10, 0), 1.5, 4.6], [Vector3(-1.25, 2.25, 0.0), 1.5, 3.8]]:
		var lamp := OmniLight3D.new()
		lamp.position = place[0]
		lamp.light_color = Color(1.0, 0.74, 0.44)
		lamp.light_energy = place[1]
		lamp.omni_range = place[2]
		lamp.omni_attenuation = 1.1
		lamp.light_cull_mask = 1     # the tank has its own (Tank3D.LAYER)
		add_child(lamp)


## A board for each of the named big fish, in four rows.
func _build_boards() -> void:
	var count := Db.legends().size()
	var across := ceili(count / 4.0)
	var plate := StandardMaterial3D.new()
	plate.albedo_color = Color(0.86, 0.76, 0.52)
	plate.roughness = 0.5
	for i in count:
		var node := _hung(-1.0, (float(i % across) - (across - 1) * 0.5) * 0.70, 2.16 - 0.40 * floorf(float(i) / across))
		_box(node, Vector3(BOARD.x, BOARD.y, 0.028), Vector3(0, 0, 0.014), _pine)
		_box(node, Vector3(BOARD.x + 0.035, 0.022, 0.036), Vector3(0, BOARD.y * 0.5, 0.018), _dark)
		_box(node, Vector3(BOARD.x + 0.035, 0.022, 0.036), Vector3(0, -BOARD.y * 0.5, 0.018), _dark)
		var fish := Fish3D.new()
		node.add_child(fish)
		_legends.append(fish)
		var shade := StandardMaterial3D.new()
		shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shade.albedo_color = Color(0.0, 0.0, 0.0, 0.34)
		var quad := QuadMesh.new()
		quad.size = FishPicture.FRAME * 0.42
		var shape := _part(node, quad, shade)
		shape.position = Vector3(0, 0.028, 0.030)
		_legend_shapes.append(shape)
		_box(node, Vector3(0.34, 0.052, 0.006), Vector3(0, -0.113, 0.031), plate)
		_legend_names.append(_ink(_words(node, Vector3(0, -0.113, 0.036), 40, 660)))


## The records: a picture under glass, its words below and the medal on the
## corner of the frame.
func _build_frames() -> void:
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.90, 0.87, 0.78)
	card.roughness = 0.9
	for i in FRAMES:
		var node := _hung(1.0, (float(i % 4) - 1.5) * 0.76, 2.17 - 0.56 * floorf(i / 4.0))
		_box(node, Vector3(FRAME.x, FRAME.y, 0.03), Vector3(0, 0, 0.015), _dark)
		_box(node, Vector3(FRAME.x - 0.07, FRAME.y - 0.07, 0.006), Vector3(0, 0, 0.031), card)
		var quad := QuadMesh.new()
		quad.size = FishPicture.FRAME * 0.42
		var ink := StandardMaterial3D.new()
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.roughness = 0.7
		var picture := _part(node, quad, ink)
		picture.position = Vector3(0, 0.055, 0.040)
		var words := _ink(_words(node, Vector3(0, -0.130, 0.040), 40, 560))
		var disc := CylinderMesh.new()
		disc.top_radius = 0.036
		disc.bottom_radius = 0.036
		disc.height = 0.010
		disc.radial_segments = 22
		var metal := StandardMaterial3D.new()
		metal.metallic = 0.4
		metal.roughness = 0.32
		var medal := _part(node, disc, metal)
		medal.position = Vector3(FRAME.x * 0.5 - 0.05, FRAME.y * 0.5 - 0.05, 0.044)
		medal.rotation.x = PI * 0.5
		_records.append({"node": node, "picture": picture, "words": words, "medal": medal})


## The shelf of finds: glass and shells in jars, floats in a tray, coins in a
## dish and the bottles in a row.
func _build_shelf() -> void:
	var shelf := _hung(1.0, 0.0, 1.05)
	_shades.append(AABB(Vector3(SIZE.x * 0.5 - 0.26, 1.0, -1.5), Vector3(0.26, 0.05, 3.0)))
	_box(shelf, Vector3(3.0, 0.035, 0.26), Vector3(0, 0, 0.13), _wood)
	for x: float in [-1.3, 0.0, 1.3]:
		_box(shelf, Vector3(0.035, 0.15, 0.20), Vector3(x, -0.09, 0.11), _dark)
	var jar := ShaderMaterial.new()
	jar.shader = preload("res://ui/sea/tank_glass.gdshader")
	jar.set_shader_parameter("tint", Color(0.70, 0.86, 0.86, 0.10))
	jar.set_shader_parameter("reflection", 0.0)
	var stock := {
		"sea_glass": {"x": -1.18, "mesh": Tank3D._ball(0.013, 7), "count": 90, "radius": 0.055, "rise": 0.0021, "colours": [Color(0.35, 0.78, 0.70), Color(0.62, 0.86, 0.78), Color(0.40, 0.62, 0.86), Color(0.86, 0.90, 0.88), Color(0.52, 0.34, 0.14)]},
		"shell": {"x": -0.62, "mesh": _shell_mesh(), "count": 40, "radius": 0.052, "rise": 0.0048, "colours": [Color(0.95, 0.86, 0.76), Color(0.90, 0.68, 0.58), Color(0.98, 0.94, 0.88), Color(0.80, 0.62, 0.52)]},
		"float": {"x": -0.04, "mesh": _float_mesh(), "count": 24, "radius": 0.125, "rise": 0.0032, "colours": [Color.WHITE]},
		"coin": {"x": 0.52, "mesh": _coin_mesh(), "count": 60, "radius": 0.070, "rise": 0.0009, "colours": [Color(0.86, 0.66, 0.30), Color(0.78, 0.78, 0.76), Color(0.72, 0.44, 0.26)]},
		"bottle": {"x": 1.12, "mesh": _bottle_mesh(), "count": 5, "radius": 0.0, "rise": 0.0, "colours": [Color(0.30, 0.52, 0.36)]},
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for kind: String in stock:
		var s: Dictionary = stock[kind]
		var node := Node3D.new()
		node.position = Vector3(s["x"], 0.0175, 0.125)
		shelf.add_child(node)
		if kind in ["sea_glass", "shell"]:
			var glass := CylinderMesh.new()
			glass.top_radius = 0.072
			glass.bottom_radius = 0.072
			glass.height = 0.20
			glass.radial_segments = 26
			_part(node, glass, jar).position.y = 0.10
			var cork := CylinderMesh.new()
			cork.top_radius = 0.066
			cork.bottom_radius = 0.060
			cork.height = 0.035
			_part(node, cork, _wood).position.y = 0.212
		elif kind == "float":
			_box(node, Vector3(0.34, 0.012, 0.20), Vector3(0, 0.006, 0), _dark)
			for e: float in [-1.0, 1.0]:
				_box(node, Vector3(0.34, 0.035, 0.012), Vector3(0, 0.018, e * 0.10), _wood)
				_box(node, Vector3(0.012, 0.035, 0.20), Vector3(e * 0.17, 0.018, 0), _wood)
		elif kind == "coin":
			var dish := CylinderMesh.new()
			dish.top_radius = 0.105
			dish.bottom_radius = 0.060
			dish.height = 0.028
			dish.radial_segments = 26
			_part(node, dish, _paint).position.y = 0.014
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = s["mesh"]
		mm.instance_count = s["count"]
		for i in mm.instance_count:
			var at := Vector3.ZERO
			var turn := Basis.IDENTITY
			if kind == "bottle":
				at = Vector3((float(i) - 2.0) * 0.105, 0.0, 0.012 * (i % 2))
			else:
				var a := rng.randf() * TAU
				var out := sqrt(rng.randf()) * float(s["radius"])
				at = Vector3(cos(a) * out, 0.016 + float(i) * float(s["rise"]), sin(a) * out * (0.62 if kind == "float" else 1.0))
				turn = Basis.from_euler(Vector3(rng.randfn(0.0, 0.5), rng.randf() * TAU, rng.randfn(0.0, 0.5)) if kind != "coin" else Vector3(rng.randfn(0.0, 0.12), rng.randf() * TAU, rng.randfn(0.0, 0.12)))
				if kind == "coin":
					at.y = 0.030 + float(i) * 0.0009
				turn = turn.scaled(Vector3.ONE * rng.randf_range(0.8, 1.15))
			mm.set_instance_transform(i, Transform3D(turn, at))
			var colours: Array = s["colours"]
			mm.set_instance_color(i, colours[rng.randi() % colours.size()])
		mm.visible_instance_count = 0
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = {"sea_glass": 0.35, "shell": 0.55, "float": 0.3, "coin": 0.35, "bottle": 0.1}[kind]
		mat.metallic = 0.45 if kind == "coin" else 0.0
		if kind == "shell":
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if kind == "bottle":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(1, 1, 1, 0.72)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		node.add_child(mi)
		var words := _words(shelf, Vector3(s["x"], -0.002, 0.264), 52, 240)
		_shelf[kind] = {"mm": mm, "words": words}


## The back corners: rods leaning on the right; a ring buoy, a crate and a
## coil of rope on the left.
func _build_corner() -> void:
	var blank := StandardMaterial3D.new()
	blank.albedo_color = Color(0.10, 0.12, 0.15)
	blank.roughness = 0.25
	var cork := StandardMaterial3D.new()
	cork.albedo_color = Color(0.72, 0.52, 0.34)
	cork.roughness = 0.9
	for i in 3:
		var foot := Vector3(1.75 + 0.20 * float(i), 0.02, -1.72 + 0.10 * float(i % 2))
		var rod := Node3D.new()
		rod.position = foot
		rod.basis = Basis(Vector3.RIGHT, -0.13) * Basis(Vector3.BACK, 0.05 - 0.05 * float(i))
		add_child(rod)
		_rod_part(rod, 0.0, 0.46, 0.017, 0.015, cork)
		_rod_part(rod, 0.46, 2.25 - 0.12 * float(i), 0.0115, 0.0045, blank)
		var reel := CylinderMesh.new()
		reel.top_radius = 0.032
		reel.bottom_radius = 0.032
		reel.height = 0.05
		var r := _part(rod, reel, _brass if i == 1 else blank)
		r.position = Vector3(0, 0.36, 0.065)
		_box(rod, Vector3(0.012, 0.014, 0.05), Vector3(0, 0.36, 0.035), blank)
	_shades.append(AABB(Vector3(1.65, 0.0, -1.85), Vector3(0.60, 0.10, 0.25)))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.30
	ring.rings = 40
	ring.ring_segments = 14
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/sea/ring_buoy.gdshader")
	var buoy := _part(self, ring, mat)
	buoy.position = Vector3(-2.02, 1.72, -SIZE.z * 0.5 + 0.07)
	buoy.rotation.x = PI * 0.5
	var crate := AABB(Vector3(-2.42, 0.0, -1.95), Vector3(0.62, 0.36, 0.46))
	_shades.append(crate)
	for k in 3:
		for side: float in [0.0, 1.0]:
			_box(self, Vector3(crate.size.x, 0.095, 0.018), crate.position + Vector3(crate.size.x * 0.5, 0.06 + 0.12 * float(k), side * crate.size.z), _wood)
			_box(self, Vector3(0.018, 0.095, crate.size.z), crate.position + Vector3(side * crate.size.x, 0.06 + 0.12 * float(k), crate.size.z * 0.5), _wood)
	var hemp := StandardMaterial3D.new()
	hemp.albedo_color = Color(0.70, 0.56, 0.36)
	hemp.roughness = 1.0
	for k in 5:
		var coil := TorusMesh.new()
		coil.inner_radius = 0.105 - 0.004 * float(k % 2)
		coil.outer_radius = 0.140 - 0.004 * float(k % 2)
		coil.rings = 28
		coil.ring_segments = 8
		_part(self, coil, hemp).position = crate.get_center() + Vector3(0.01 * float(k % 3), 0.14 + 0.032 * float(k), 0)


## The four walls, the floor and the ceiling, each a net of points shaded by
## what is near it (_dim), and the beams.
func _build_shell() -> void:
	var half := SIZE * 0.5
	_panel(_wall_wood, 1.5, Vector3(-half.x, 0, -half.z), Vector3.RIGHT, Vector3.UP, Vector2(SIZE.x, SIZE.y), Rect2(WINDOW.position + Vector2(half.x, 0), WINDOW.size))
	_panel(_wall_wood, 1.5, Vector3(-half.x, 0, half.z), Vector3.FORWARD, Vector3.UP, Vector2(SIZE.z, SIZE.y))
	_panel(_wall_wood, 1.5, Vector3(half.x, 0, -half.z), Vector3.BACK, Vector3.UP, Vector2(SIZE.z, SIZE.y))
	_panel(_wall_wood, 1.5, Vector3(half.x, 0, half.z), Vector3.LEFT, Vector3.UP, Vector2(SIZE.x, SIZE.y))   # at the edge of a wide phone's side views
	_panel(_wall_wood, 1.5, Vector3(-half.x, SIZE.y, -half.z), Vector3.RIGHT, Vector3.BACK, Vector2(SIZE.x, SIZE.z))
	var boards := _wood.duplicate() as StandardMaterial3D
	_net(boards)
	_panel(boards, 2.0, Vector3(-half.x, 0, half.z), Vector3.RIGHT, Vector3.FORWARD, Vector2(SIZE.x, SIZE.z))
	for z: float in [-1.1, 0.4, 1.7]:
		_box(self, Vector3(SIZE.x, 0.16, 0.13), Vector3(0, SIZE.y - 0.08, z), _dark)


## A flat net from a corner along two edges, facing right x up, with an
## opening cut out of it; its wood repeats every tile metres.
func _panel(mat: Material, tile: float, corner: Vector3, right: Vector3, up: Vector3, size: Vector2, cut := Rect2()) -> void:
	var xs := _stops(size.x, cut.position.x, cut.end.x)
	var ys := _stops(size.y, cut.position.y, cut.end.y)
	var normal := right.cross(up)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ys.size() - 1:
		for i in xs.size() - 1:
			if cut.has_area() and cut.grow(-0.01).has_point(Vector2(xs[i] + xs[i + 1], ys[j] + ys[j + 1]) * 0.5):
				continue
			var a := Vector2(xs[i], ys[j])
			var b := Vector2(xs[i + 1], ys[j + 1])
			for c: Vector2 in [a, Vector2(a.x, b.y), b, a, b, Vector2(b.x, a.y)]:
				var p := corner + right * c.x + up * c.y
				st.set_normal(normal)
				st.set_uv(Vector2(c.x, -c.y) / tile)
				st.set_color(Color.WHITE * _dim(p, normal))
				st.add_vertex(p)
	st.index()
	_part(self, st.commit(), mat)


static func _stops(length: float, a: float, b: float) -> Array[float]:
	var out: Array[float] = []
	var n := ceili(length / 0.13)
	for i in n + 1:
		out.append(length * float(i) / float(n))
	for x: float in [a, b]:
		if x > 0.01 and x < length - 0.01:
			out.append(x)
	out.sort()
	return out


## How much of the room's light reaches a point of a wall: less in the
## corners and beside what stands there.
func _dim(p: Vector3, normal: Vector3) -> float:
	var half := SIZE * 0.5
	var open := 1.0
	for d: Array in [[p.y, Vector3.UP], [SIZE.y - p.y, Vector3.DOWN], [half.x - p.x, Vector3.LEFT], [half.x + p.x, Vector3.RIGHT], [half.z - p.z, Vector3.FORWARD], [half.z + p.z, Vector3.BACK]]:
		if absf(normal.dot(d[1])) < 0.5:
			open *= 1.0 - 0.52 * exp(-float(d[0]) / 0.24)
	for box: AABB in _shades:
		var near := p.clamp(box.position, box.end)
		open *= 1.0 - 0.62 * exp(-p.distance_to(near) / 0.16)
	return open


## A place on a side wall: side -1 the left, +1 the right; x runs to the right
## as one stands before it, z out into the room.
func _hung(side: float, x: float, y: float) -> Node3D:
	var node := Node3D.new()
	node.basis = Basis(Vector3.UP, -side * PI * 0.5)
	node.position = Vector3(side * SIZE.x * 0.5, y, x * side)
	add_child(node)
	return node


func _words(parent: Node3D, at: Vector3, px: int, width: float) -> Label3D:
	var l := Label3D.new()
	l.font_size = px * 2
	l.pixel_size = 0.0005
	l.width = width * 2.0
	l.outline_size = 8
	l.outline_modulate = Color(0.10, 0.06, 0.04, 0.8)
	l.double_sided = false
	l.position = at
	parent.add_child(l)
	return l


## Dark words, for a pale card or plate.
func _ink(l: Label3D) -> Label3D:
	l.modulate = Color(0.16, 0.18, 0.22)
	l.outline_size = 0
	return l


## A still box, joined with the others of its material into one mesh.
func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var place := Transform3D(Basis.IDENTITY, at)
	var node := parent
	while node != self:
		place = node.transform * place
		node = node.get_parent() as Node3D
	if not _batch.has(mat):
		_batch[mat] = SurfaceTool.new()
		(_batch[mat] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var st: SurfaceTool = _batch[mat]
	# The grain runs along the longer side of each face, from a place of its
	# own in the picture, so no two boards are the same.
	var o := place.origin
	var off := Vector2(fposmod(o.x * 3.7 + o.z * 1.9, 1.0), fposmod(o.y * 5.3 + o.z * 2.3 + o.x, 1.0))
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(axis + 1) % 3] = 0.5 * size[(axis + 1) % 3]
			b[(axis + 2) % 3] = 0.5 * size[(axis + 2) % 3] * side
			var along_a := a.length() >= b.length()
			for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
				var m := Vector2(c.x * a.length(), c.y * b.length())
				st.set_normal(place.basis * out)
				st.set_uv((m if along_a else Vector2(m.y, m.x)) / GRAIN_M + off)
				st.add_vertex(place * (out * size[axis] * 0.5 + a * c.x + b * c.y))


func _part(parent: Node3D, m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _rod_part(rod: Node3D, from: float, to: float, wide: float, narrow: float, mat: Material) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = wide
	c.top_radius = narrow
	c.height = to - from
	c.radial_segments = 10
	_part(rod, c, mat).position.y = (from + to) * 0.5


## A scallop, about 3 cm across: a ribbed fan, a little hollow.
static func _shell_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ribs := 18
	for k in ribs + 1:
		var a := lerpf(-1.15, 1.15, float(k) / float(ribs))
		for u: float in [0.0, 0.55, 1.0]:
			st.add_vertex(Vector3(sin(a) * u, sin(u * 2.4) * 0.30 + (0.05 if k % 2 == 0 else 0.0) * u, cos(a) * u) * 0.020)
	for k in ribs:
		for r in 2:
			var i := k * 3 + r
			for idx: int in [i, i + 1, i + 3, i + 1, i + 4, i + 3]:
				st.add_index(idx)
	st.generate_normals()
	return st.commit()


## A fishing float, red above and white below, with a dark band.
static func _float_mesh() -> ArrayMesh:
	return _turned([Vector2(0.0, -0.055), Vector2(0.0025, -0.050), Vector2(0.003, -0.030), Vector2(0.014, -0.018), Vector2(0.020, 0.0), Vector2(0.020, 0.004), Vector2(0.015, 0.018), Vector2(0.004, 0.030), Vector2(0.0025, 0.050), Vector2(0.0, 0.052)],
		func(y: float) -> Color: return Color(0.86, 0.20, 0.13) if y > 0.003 else (Color(0.12, 0.12, 0.14) if y >= 0.0 else Color(0.95, 0.94, 0.90)))


static func _coin_mesh() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0125
	c.bottom_radius = 0.0125
	c.height = 0.0022
	c.radial_segments = 14
	c.rings = 0
	return c


static func _bottle_mesh() -> ArrayMesh:
	return _turned([Vector2(0.0, 0.0), Vector2(0.034, 0.002), Vector2(0.036, 0.012), Vector2(0.036, 0.120), Vector2(0.030, 0.145), Vector2(0.013, 0.165), Vector2(0.012, 0.200), Vector2(0.015, 0.203), Vector2(0.015, 0.212), Vector2(0.0, 0.213)],
		func(y: float) -> Color: return Color(2.0, 1.3, 1.6) if y > 0.201 else Color.WHITE)


## A shape turned on a lathe: points are (radius, height).
static func _turned(points: Array, colour: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 16
	for p: Vector2 in points:
		for s in sides:
			var a := TAU * float(s) / float(sides)
			st.set_color(colour.call(p.y))
			st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	for r in points.size() - 1:
		for s in sides:
			var a := r * sides + s
			var b := r * sides + (s + 1) % sides
			for idx: int in [a, a + sides, b, b, a + sides, b + sides]:
				st.add_index(idx)
	st.generate_normals()
	return st.commit()
