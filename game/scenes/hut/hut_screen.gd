class_name HutScreen
extends Control
## The angler's hut (owner, 2026-12-23): the tank with the fish brought home,
## the wall of the named big fish, the records and the shelf of finds. Three
## looks to turn to (keys, or a swipe); in the first a tap picks a fish to read
## about or to let go, food can be thrown in, and fish of the bag moved in.
## The rules are Hut's, the room is HutRoom's; this sends the taps and saves.

signal closed

## Where the head is, what it looks at and how wide, for each look; "door" is
## the step inside.
const LOOKS := {
	"door": [Vector3(0.0, 1.50, 2.0), Vector3(0.0, 1.25, -2.0), 58.0],
	"wall": [Vector3(0.05, 1.56, 0.0), Vector3(-2.6, 1.42, 0.0), 50.0],
	"tank": [Vector3(0.0, 1.33, 0.32), Vector3(0.0, 1.20, -1.6), 41.0],
	"shelf": [Vector3(0.15, 1.58, 0.0), Vector3(2.6, 1.55, 0.0), 47.0],
}
const ORDER: Array[String] = ["wall", "tank", "shelf"]
const MOVE_S := 0.9
const DOOR_S := 0.7              ## the room is seen whole this long first
const SWIPE_PX := 90.0
const TAP_PX := 110.0            ## how near a tap must be to a fish or a board

var room: HutRoom
var _things: Array[Node] = []      ## of the room, while it is made in steps
var species: Array = Db.database()["species"]   ## with the size rules of the home shore
var look := "tank"
var picked := -1                 ## the tank's fish that was tapped
var calm := ViewFeel.asked_for_calm()
var _cam := Camera3D.new()
var _from: Array = LOOKS["door"]
var _way := 1.0                  ## 0..1 from _from to the look
var _door_s := DOOR_S
var _t := 0.0
var _press := Vector2.INF
var _title: Label
var _sub: Label
var _tabs := {}
var _tank_keys: HBoxContainer
var _let_go: Button
var _card: VBoxContainer
var _words: Label
var _sheet: PanelContainer
var _sheet_note: Label
var _rows: VBoxContainer
var _ring: Control
var _voice := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()       ## the tank's bubbles


## in_steps: made by build_steps behind the loading view (Main), not at once.
func _init(in_steps := false) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	room = HutRoom.new(in_steps)
	if in_steps:
		process_mode = Node.PROCESS_MODE_DISABLED   # until begin
	else:
		_make_controls()
		refresh()


func build_steps() -> Array[Callable]:
	var out := room.build_steps()
	out.append(_hide_things)
	out.append(_make_controls)
	out.append_array(_refresh_steps())
	return out


## Before the room comes in: all at once they froze the picture for seconds,
## with every shader to compile in one frame.
func _hide_things() -> void:
	_things = (room.get_children() + room.tank.get_children()).filter(func(c: Node) -> bool:
		return c is GeometryInstance3D or c is Node3D and c != room.tank and c.get_child_count() > 0)
	for c: Node3D in _things:
		c.visible = false


## After build_steps: the room's things are shown a few a frame. Meanwhile the
## head is at the door with a wide eye, so that both side walls are in view too.
func unveil_steps() -> Array[Callable]:
	var a_frame := ceili(_things.size() / 20.0)
	var out: Array[Callable] = []
	for i in range(0, _things.size(), a_frame):
		var some := _things.slice(i, i + a_frame)
		out.append(func() -> void:
			for c: Node3D in some:
				c.visible = true)
	_cam.fov = 120.0
	return out


## The end of the steps: from here it runs, from the door.
func begin() -> void:
	_pose()
	process_mode = Node.PROCESS_MODE_INHERIT


func _make_controls() -> void:
	add_child(room)
	room.add_child(_cam)
	_cam.current = true
	_cam.near = 0.05
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	add_child(Instrument.back_key(func() -> void: closed.emit()))
	var top := UiTheme.chip_column(20.0)
	add_child(top)
	_title = UiTheme.chip(_label(26))
	_sub = UiTheme.chip(_label(20))
	top.add_child(_title)
	top.add_child(_sub)
	var tabs := _row(Control.PRESET_BOTTOM_LEFT)
	for id in ORDER:
		var tab := _key("HUT_LOOK_%s" % id.to_upper(), turn_to.bind(id))
		tab.toggle_mode = true
		tabs.add_child(tab)
		_tabs[id] = tab
	_tank_keys = _row(Control.PRESET_BOTTOM_RIGHT)
	_tank_keys.add_child(_key("HUT_FEED", feed))
	var add := _key("HUT_ADD", open_sheet)
	add.theme_type_variation = UiTheme.PRIMARY
	_tank_keys.add_child(add)
	_card = VBoxContainer.new()
	_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_top = -118.0
	_card.offset_bottom = -118.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_constant_override("separation", 8)
	add_child(_card)
	_words = UiTheme.chip(_label(22))
	_card.add_child(_words)
	_let_go = _key("HUT_LET_GO", let_go)
	_let_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.add_child(_let_go)
	_build_sheet()
	_voice.stream = AudioCache.ogg("%s/plop.ogg" % SoundDirector.AUDIO_DIR, false)
	_voice.bus = AudioBuses.EFFECTS
	add_child(_voice)
	_air.stream = AudioCache.ogg("%s/bubbles_loop.ogg" % SoundDirector.AUDIO_DIR, true)
	_air.bus = AudioBuses.EFFECTS
	_air.volume_db = -16.0
	_air.autoplay = true
	add_child(_air)
	_pose()


## The hour and weather at the home shore (WorldClock.at) and its picture.
func set_sky(now: Dictionary, home_look: String) -> void:
	room.set_light(String(now.get("slot", "day")), String(now.get("weather", "clear")), home_look)


## Everything the room shows, from the save.
func refresh(dropped := false) -> void:
	for step: Callable in _refresh_steps(dropped):
		step.call()


func _refresh_steps(dropped := false) -> Array[Callable]:
	return [
		func() -> void: room.tank.set_fish(Hut.tank(Profile.save), dropped),
		func() -> void: room.set_legends(legends(Profile.save), Db.legends().map(func(l: Dictionary) -> String: return l["species"])),
		func() -> void: room.set_records(records(Profile.save)),
		_refresh_finds, _refresh_words]


func _refresh_finds() -> void:
	var counts := {}
	for kind in ShoreFinds.KINDS:
		counts[kind] = ShoreFinds.count(Profile.save, kind)
	room.set_finds(counts)


## The boards in the data's order: {} for a fish not landed.
static func legends(save: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in Db.legends():
		var c: Dictionary = Legends.entry(save, l["id"])["caught"]
		out.append({} if c.is_empty() else {"species_id": String(l["species"]), "name": TranslationServer.translate(l["name_key"]),
			"words": "%s · %s" % [TranslationServer.translate(l["name_key"]), TranslationServer.translate("LEGEND_LINE_CAUGHT") % [float(c["length_cm"]), float(c["weight_kg"]), String(c["date"])]]})
	return out


static func records(save: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in Hut.records(save, Db.database()["species"], HutRoom.FRAMES, Db.constants()):
		r["words"] = "%s\n%.1f cm · %.2f kg" % [TranslationServer.translate(Db.record("species", r["species_id"])["name_key"]), r["length_cm"], r["weight_kg"]]
		out.append(r)
	return out


func turn_to(id: String) -> void:
	_from = _now()
	_way = 0.0
	_door_s = 0.0
	look = id
	picked = -1
	_sheet.visible = false
	room.show_window(true)
	_refresh_words()


## Food over the middle of the tank, or over x metres along it.
func feed(x := INF) -> void:
	room.tank.shoal.feed(x if x != INF else randf_range(-0.6, 0.6))
	_plop()


func _plop() -> void:
	if is_inside_tree():
		_voice.play()


## Lets the picked fish go.
func let_go() -> void:
	if picked < 0:
		return
	var id := String(Hut.tank(Profile.save)[picked]["species_id"])
	Hut.let_go(Profile.save, picked)
	Profile.flush()
	picked = -1
	_plop()
	refresh()
	_words.text = tr("HUT_LET_GO_DONE") % tr(Db.record("species", id)["name_key"])


## The bag's fish, each with a key to move it in or the reason it stays out.
func open_sheet() -> void:
	picked = -1
	_refresh_words()
	_sheet.visible = true
	_fill_sheet()


## The sheet's rows, for the tests and the screen alike: {text, why, row}.
static func bag_rows(save: Dictionary, species_list: Array, level: int) -> Array[Dictionary]:
	var k := Db.constants()
	var out: Array[Dictionary] = []
	for row: Dictionary in Economy.bag_fish(save, Db.shop(), species_list):
		if String(row["species_id"]) == "":
			continue
		var why := Hut.refusal(save, row, level, k)
		var words := {"": "", "small": TranslationServer.translate("SHOP_UNDERSIZE"), "big": TranslationServer.translate("HUT_BIG") % int(k["TANK_FISH_CM"]), "full": TranslationServer.translate("HUT_FULL")}
		out.append({"text": "%s · %.0f cm" % [TranslationServer.translate(Db.record("species", row["species_id"])["name_key"]), row["length_cm"]], "why": words[why], "row": row})
	return out


func _fill_sheet() -> void:
	for c in _rows.get_children():
		c.queue_free()
	var level := Profile.level()
	var rows := bag_rows(Profile.save, species, level)
	_sheet_note.text = room_text(Profile.save, level)
	if rows.is_empty():
		_rows.add_child(_line(tr("SHOP_NO_FISH")))
	for r: Dictionary in rows:
		var line := HBoxContainer.new()
		line.add_child(_line(r["text"] + (" · " + r["why"] if r["why"] != "" else "")))
		if r["why"] == "":
			var put := _key("HUT_PUT", func() -> void: put_in(r["row"]))
			put.custom_minimum_size = Vector2(0, 60)
			line.add_child(put)
		_rows.add_child(line)


func put_in(row: Dictionary) -> void:
	if Hut.put_in(Profile.save, row, Profile.level(), Db.constants()):
		Profile.flush()
		refresh(true)
		_plop()
		_fill_sheet()


## "3 of 4 fish · room for one more at level 5".
static func room_text(save: Dictionary, level: int) -> String:
	var k := Db.constants()
	var room_now := Hut.room(level, k)
	var text := TranslationServer.translate("HUT_ROOM") % [Hut.tank(save).size(), room_now]
	if room_now < int(k["TANK_MAX"]):
		var per := int(k["TANK_LEVELS_PER_PLACE"])
		text += " · " + TranslationServer.translate("HUT_ROOM_NEXT") % ((floori(level / float(per)) + 1) * per)
	return text


func _refresh_words() -> void:
	for id: String in _tabs:
		(_tabs[id] as Button).set_pressed_no_signal(id == look)
	_tank_keys.visible = look == "tank"
	_let_go.visible = look == "tank" and picked >= 0
	_words.text = ""
	match look:
		"wall":
			_title.text = tr("ALBUM_TAB_LEGENDS")
			var landed := legends(Profile.save).filter(func(l: Dictionary) -> bool: return not l.is_empty()).size()
			_sub.text = tr("LEGEND_ALBUM_SUMMARY") % [landed, Db.legends().size()]
		"shelf":
			_title.text = tr("HUT_RECORDS_TITLE")
			_sub.text = "" if not (Profile.save["log"] as Dictionary).is_empty() else tr("HUT_NO_RECORDS")
		_:
			_title.text = tr("HUT_TITLE")
			_sub.text = room_text(Profile.save, Profile.level())
			if picked >= 0:
				var f: Dictionary = Hut.tank(Profile.save)[picked]
				_words.text = tr("HUT_FISH") % [tr(Db.record("species", f["species_id"])["name_key"]), float(f["length_cm"]), String(f["date"])]
			elif Hut.tank(Profile.save).is_empty():
				_words.text = tr("HUT_EMPTY")
	_sub.visible = _sub.text != ""


func _process(delta: float) -> void:
	_t += delta
	if _door_s > 0.0:
		_door_s -= delta if not calm else DOOR_S
		if _door_s <= 0.0:
			_way = 0.0
	elif _way < 1.0:
		_way = minf(_way + delta / (MOVE_S if not calm else 0.01), 1.0)
		if _way >= 1.0:
			room.show_window(look == "tank")
	_pose()
	_ring.queue_redraw()


## The camera between the last look and this one, breathing a little.
func _now() -> Array:
	var u := smoothstep(0.0, 1.0, _way) if _door_s <= 0.0 else 0.0
	var a := _from
	var b: Array = LOOKS[look]
	# Turning goes by direction, so the head turns and does not slide past the wall.
	var da := (a[1] as Vector3) - (a[0] as Vector3)
	var db := (b[1] as Vector3) - (b[0] as Vector3)
	var at := (a[0] as Vector3).lerp(b[0], u)
	var dir := da.normalized().slerp(db.normalized(), u) * lerpf(da.length(), db.length(), u)
	return [at, at + dir, lerpf(a[2], b[2], u)]


func _pose() -> void:
	var p := _now()
	var sway := Vector3.ZERO if calm else Vector3(sin(_t * 0.37) * 0.020, sin(_t * 0.83) * 0.007, 0.0)
	_cam.position = (p[0] as Vector3) + sway
	_cam.basis = Basis.looking_at((p[1] as Vector3) - (p[0] as Vector3))
	_cam.fov = p[2]


func _gui_input(event: InputEvent) -> void:
	var b := event as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	if b.pressed:
		_press = b.position
	elif _press != Vector2.INF:
		var run := b.position.x - _press.x
		if absf(run) > SWIPE_PX:
			var i := clampi(ORDER.find(look) - int(signf(run)), 0, ORDER.size() - 1)
			if ORDER[i] != look:
				turn_to(ORDER[i])
		else:
			tap(b.position)
		_press = Vector2.INF


## What a tap on the room picks: a fish of the tank, a board or a frame.
func tap(at: Vector2) -> void:
	if _sheet.visible or _way < 1.0:
		return
	if look == "tank":
		picked = -1
		var best := TAP_PX
		for i in room.tank.shoal.fish.size():
			var d := at.distance_to(_on_screen(room.tank.to_global(room.tank.fish_at(i))))
			if d < best:
				best = d
				picked = i
		_refresh_words()
		return
	var near := {}
	var best_d := TAP_PX * 1.4
	for thing: Dictionary in room.things():
		if (thing["kind"] == "legend") == (look == "wall"):
			var d := at.distance_to(_on_screen(thing["at"]))
			if d < best_d:
				best_d = d
				near = thing
	_words.text = ""
	if near.is_empty():
		return
	if near["kind"] == "legend":
		var l: Dictionary = legends(Profile.save)[near["index"]]
		if l.is_empty():
			var card: Dictionary = AlbumPanel.legend_cards(Profile.save)[near["index"]]
			_words.text = "%s · %s" % [card["name"], card["place"]]
		else:
			_words.text = l["words"]
	else:
		var rows := records(Profile.save)
		if int(near["index"]) < rows.size():
			var r: Dictionary = rows[near["index"]]
			_words.text = "%s · %s" % [String(r["words"]).replace("\n", " · "), tr("ALBUM_MEDAL_%s" % String(r["medal"]).to_upper())]


func _on_screen(world: Vector3) -> Vector2:
	return _cam.unproject_position(world) * size / Vector2(get_viewport().get_visible_rect().size)


func _draw_ring() -> void:
	if look != "tank" or picked < 0 or _way < 1.0 or picked >= room.tank.shoal.fish.size():
		return
	var at := _on_screen(room.tank.to_global(room.tank.fish_at(picked)))
	var r := 40.0 + float(room.tank.shoal.fish[picked]["length"]) * 150.0
	_ring.draw_arc(at, r, 0.0, TAU, 48, Color(UiTheme.PEARL, 0.75 + 0.2 * sin(_t * 4.0)), 3.0, true)


func _build_sheet() -> void:
	_sheet = PanelContainer.new()
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(720, 0)
	box.add_theme_constant_override("separation", 10)
	_sheet.add_child(box)
	box.add_child(UiTheme.header(_label(30, tr("HUT_ADD")), func() -> void: _sheet.visible = false))
	_sheet_note = _line("")
	_sheet_note.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	box.add_child(_sheet_note)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_rows)
	_sheet.visible = false
	add_child(_sheet)


func _row(preset: Control.LayoutPreset) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 20)
	r.grow_vertical = Control.GROW_DIRECTION_BEGIN
	r.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	r.add_theme_constant_override("separation", 10)
	add_child(r)
	return r


func _key(text_key: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = tr(text_key)
	b.custom_minimum_size = Vector2(0, 76)
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(pressed)
	return b


func _label(px: int, text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	return l


func _line(text: String) -> Label:
	var l := _label(20, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
