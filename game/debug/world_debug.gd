extends Control
## Debug menu of the world (CLAUDE.md: every flow reachable from the debug
## menu). Loaded only in a debug build or with the mera_debug feature tag, so
## a release export never has it. Sets the time of day and jumps to a
## fishing marker.

const DebugMenu := preload("res://debug/debug_menu.gd")   # its spot list
const SLOTS: Array[String] = ["dawn", "day", "evening", "night"]

var _world: WorldScreen
var _panel: PanelContainer
var _slot: Button
var _weather: Button
var _marker_i := 0
var _shop_i := 0
var _way_i := 0
var _small_i := 0
var _person_i := 0


func _init(world: WorldScreen) -> void:
	_world = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var toggle := Button.new()
	toggle.text = tr("DBG_OPEN")
	toggle.add_theme_font_size_override("font_size", 20)
	toggle.anchor_left = 1.0
	toggle.anchor_right = 1.0
	toggle.offset_left = -136.0
	toggle.offset_right = -16.0
	toggle.offset_top = 16.0
	toggle.offset_bottom = 88.0
	toggle.pressed.connect(func() -> void: _panel.visible = not _panel.visible)
	add_child(toggle)
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -400.0
	_panel.offset_right = -16.0
	_panel.offset_top = 96.0
	_panel.visible = false
	var tight := UiTheme.panel_box()
	tight.set_content_margin_all(10.0)
	_panel.add_theme_stylebox_override("panel", tight)
	_panel.anchor_bottom = 1.0
	_panel.offset_bottom = -8.0
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	_slot = Button.new()
	_slot.add_theme_font_size_override("font_size", 20)
	_slot.custom_minimum_size = Vector2(340, 50)
	_slot.pressed.connect(func() -> void:
		var c: Dictionary = _world.conditions
		c["slot"] = SLOTS[(SLOTS.find(c["slot"]) + 1) % SLOTS.size()]
		_world.stop_clock()   # a slot set here stays; the clock no longer moves it
		_world.apply_conditions()
		_refresh())
	box.add_child(_slot)
	_weather = Button.new()
	_weather.add_theme_font_size_override("font_size", 20)
	_weather.custom_minimum_size = Vector2(340, 50)
	_weather.pressed.connect(func() -> void:
		var i := Weather.KINDS.find(_world.weather())
		_world.stop_clock()
		DebugMenu.set_weather(_world.conditions, Db.record("spot", _world.area.spot_id), Weather.KINDS[(i + 1) % Weather.KINDS.size()])
		_world.apply_conditions()
		_refresh())
	box.add_child(_weather)
	var jump := Button.new()
	jump.text = tr("DBG_NEXT_MARKER")
	jump.add_theme_font_size_override("font_size", 20)
	jump.custom_minimum_size = Vector2(340, 50)
	jump.pressed.connect(func() -> void:
		var m: Dictionary = _world.area.markers[_marker_i % _world.area.markers.size()]
		_marker_i += 1
		_world.walk.teleport(m["pos"] + Vector2(0.0, 1.2))
		_panel.visible = false)
	box.add_child(jump)
	# Any spot on the map, straight to its fishing view (2026-11-23).
	var fish_at := Button.new()
	fish_at.text = tr("DBG_FISH_AT")
	fish_at.add_theme_font_size_override("font_size", 20)
	fish_at.custom_minimum_size = Vector2(340, 50)
	fish_at.pressed.connect(func() -> void:
		var picker := DebugMenu.spot_picker(func(id: String) -> void:
			_panel.visible = false
			_world.fish_requested.emit(Game.fishing_request(id)))
		add_child(picker)
		picker.popup_centered())
	box.add_child(fish_at)
	# Any walkable place, straight to its street (2026-12-19); a spot with no
	# street is ignored.
	var walk_at := Button.new()
	walk_at.text = tr("DBG_WALK_AT")
	walk_at.add_theme_font_size_override("font_size", 20)
	walk_at.custom_minimum_size = Vector2(340, 50)
	walk_at.pressed.connect(func() -> void:
		var picker := DebugMenu.spot_picker(func(id: String) -> void:
			if FileAccess.file_exists("%s/%s.json" % [WorldArea.DIR, id]):
				_panel.visible = false
				_world.way_taken.emit(id, ""))
		add_child(picker)
		picker.popup_centered())
	box.add_child(walk_at)
	# Reach the shops and the people quickly, to check their panels.
	var to_shop := Button.new()
	to_shop.text = tr("DBG_NEXT_SHOP")
	to_shop.add_theme_font_size_override("font_size", 20)
	to_shop.custom_minimum_size = Vector2(340, 50)
	to_shop.pressed.connect(func() -> void:
		var sh: Dictionary = _world.area.shops[_shop_i % _world.area.shops.size()]
		_shop_i += 1
		_world.walk.teleport(sh["pos"])
		_panel.visible = false)
	box.add_child(to_shop)
	# The ways on to the next area (2026-12-19).
	var to_way := Button.new()
	to_way.text = tr("DBG_NEXT_WAY")
	to_way.add_theme_font_size_override("font_size", 20)
	to_way.custom_minimum_size = Vector2(340, 50)
	to_way.disabled = _world.area.ways.is_empty()
	to_way.pressed.connect(func() -> void:
		var w: Dictionary = _world.area.ways[_way_i % _world.area.ways.size()]
		_way_i += 1
		_world.walk.teleport(w["pos"])
		_panel.visible = false)
	box.add_child(to_way)
	var to_person := Button.new()
	to_person.text = tr("DBG_NEXT_PERSON")
	to_person.add_theme_font_size_override("font_size", 20)
	to_person.custom_minimum_size = Vector2(340, 50)
	to_person.pressed.connect(func() -> void:
		var here: Array = []
		for n: Dictionary in _world._npcs:
			var st: Dictionary = _world._npc_state[n["id"]]
			if st["present"]:
				here.append(st["target"])
		if here.is_empty():
			return
		var at: Vector2 = here[_person_i % here.size()]
		_person_i += 1
		for off: Vector2 in [Vector2(0, 1.2), Vector2(0, -1.2), Vector2(1.2, 0), Vector2(-1.2, 0)]:
			if not _world.area.player_blocked_at(at + off, float(Db.constants()["WALK_RADIUS_M"])):
				_world.walk.teleport(at + off)
				break
		_panel.visible = false)
	box.add_child(to_person)
	# The day's finds, then the cats (2026-12-23).
	var to_small := Button.new()
	to_small.text = tr("DBG_NEXT_SMALL")
	to_small.add_theme_font_size_override("font_size", 20)
	to_small.custom_minimum_size = Vector2(340, 50)
	to_small.pressed.connect(func() -> void:
		var i := _small_i % (_world.finds.size() + _world.life.cats.size())
		_small_i += 1
		var at: Vector2 = _world.finds[i]["pos"] if i < _world.finds.size() else _world.life.cats[i - _world.finds.size()]["pos"]
		_world.walk.teleport(at + (Vector2.ZERO if i < _world.finds.size() else Vector2(-0.8, 0.0)))
		_panel.visible = false)
	box.add_child(to_small)
	# All that is told about the big fish here (2026-12-23).
	var clues := Button.new()
	clues.text = tr("DBG_CLUES")
	clues.add_theme_font_size_override("font_size", 20)
	clues.custom_minimum_size = Vector2(340, 50)
	clues.pressed.connect(func() -> void:
		var l := Legends.of_spot(Db.legends(), _world.area.spot_id)
		if not l.is_empty():
			for kind: String in Legends.CLUES:
				Legends.hear(Profile.save, l["id"], kind)
			Profile.flush()
		_panel.visible = false)
	box.add_child(clues)
	# Each person here moves on to their next quest, to reach later quests
	# (2026-12-20); nothing is paid.
	var skip := Button.new()
	skip.text = tr("DBG_SKIP_QUESTS")
	skip.add_theme_font_size_override("font_size", 20)
	skip.custom_minimum_size = Vector2(340, 50)
	skip.pressed.connect(func() -> void:
		var save := Profile.save
		for n: Dictionary in _world._npcs:
			var q := Quests.current(_world._quests, n["id"], save)
			if not q.is_empty():
				var st := Quests.state(save)
				(st["active"] as Array).erase(q["id"])
				(st["progress"] as Dictionary).erase(q["id"])
				(st["done"] as Array).append(q["id"])
		Profile.flush())
	box.add_child(skip)
	for entry: Array in [["DBG_GIVE_MONEY", 0], ["DBG_GIVE_FISH", 1], ["DBG_GIVE_LURES", 2]]:
		var give := Button.new()
		give.text = tr(entry[0])
		give.add_theme_font_size_override("font_size", 20)
		give.custom_minimum_size = Vector2(340, 50)
		var which: int = entry[1]
		give.pressed.connect(func() -> void: _give(which))
		box.add_child(give)
	# The level-up banner, without earning the experience (2026-12-13, by level 2026-12-18).
	var rank_up := Button.new()
	rank_up.text = tr("DBG_LEVEL_UP")
	rank_up.add_theme_font_size_override("font_size", 20)
	rank_up.custom_minimum_size = Vector2(340, 50)
	rank_up.pressed.connect(func() -> void:
		_panel.visible = false
		var n := Profile.level()
		var up := AnglerLevel.rewards(Db.levels(), n, n + 1)
		up["from"] = n
		up["to"] = n + 1
		_world.celebrate_level(up))
	box.add_child(rank_up)
	# The hut with everything in it, without catching it (2026-12-23).
	var hut := Button.new()
	hut.text = tr("DBG_HUT")
	hut.add_theme_font_size_override("font_size", 20)
	hut.custom_minimum_size = Vector2(340, 50)
	hut.pressed.connect(func() -> void:
		_panel.visible = false
		_fill_hut()
		_world.hut_requested.emit())
	box.add_child(hut)
	_refresh()


## A full tank, two fish in the bag for it, records, landed big fish and finds.
func _fill_hut() -> void:
	var save := Profile.save
	var date := Time.get_date_string_from_system()
	var tank: Array = []
	for row: Array in [["istavrit", 16.0], ["istavrit", 17.0], ["istavrit", 15.0], ["levrek", 38.0], ["karagoz", 26.0], ["iskorpit", 23.0]]:
		tank.append({"species_id": row[0], "length_cm": row[1], "date": date})
	(save["hut"] as Dictionary)["tank"] = tank.slice(0, Hut.room(Profile.level(), Db.constants()))
	for row: Array in [["lufer", 48.0, 1.4], ["levrek", 61.0, 2.6], ["sargoz", 33.0, 0.8], ["istavrit", 19.0, 0.06], ["palamut", 55.0, 2.0]]:
		SaveGame.record_catch(save, row[0], row[1], row[2], date)
	Inventory.add_fish(save, "gunbaligi", 20.0, 0.1, date)
	Inventory.add_fish(save, "lufer", 58.0, 2.4, date)
	for i in 6:
		var l: Dictionary = Db.legends()[i * 2]
		((save["wall"] as Dictionary)["legends"] as Dictionary)[l["id"]] = {"heard": Legends.CLUES.duplicate(), "met": 1, "last": date, "caught": {"length_cm": 90.0, "weight_kg": 6.0, "date": date}}
	(save["finds"] as Dictionary)["counts"] = {"sea_glass": 34, "shell": 18, "float": 9, "coin": 21, "bottle": 3}
	Profile.flush()


## Hands the player something to test the shops with.
func _give(which: int) -> void:
	var save := Profile.save
	match which:
		0:
			save["money"] = Economy.money(save) + 100
		1:
			for i in 3:
				var legal: String = ["istavrit", "lufer", "palamut"][i]
				var species := Db.record("species", legal)
				var length := float(species["regulation"]["min_length_cm"]) + 4.0 + 3.0 * i
				Inventory.add_fish(save, legal, length, 0.002 * pow(length, 2.2) / 4.0, Time.get_date_string_from_system())
				# Into the log too, as if caught, so the album shows medals (2026-12-18).
				SaveGame.record_catch(save, legal, length, 0.002 * pow(length, 2.2) / 4.0, Time.get_date_string_from_system())
		2:
			for id: String in Db.shop()["starting_stock"]:
				Inventory.add(save, id, 5)
	Profile.flush()


func _refresh() -> void:
	_slot.text = "%s: %s" % [tr("DBG_SLOT"), tr("SLOT_%s" % String(_world.conditions["slot"]).to_upper())]
	_weather.text = "%s: %s" % [tr("DBG_WEATHER"), tr(Weather.name_key(_world.weather(), _world.climate()))]
