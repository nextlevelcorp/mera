extends Control
## Debug menu (PRD F15). Loaded by the fishing screen only in a debug build or
## with the mera_debug feature tag, so a release export never shows it. Lets
## the owner reach any flow in a few taps: time slot, wind, clarity, standing
## position, force a bite by species and size, and read the simulation's
## numbers for the last cast, take and fight ("why" view, PRD F10), plus the
## frame-rate figures used for before-and-after measurements.

const SLOTS: Array[String] = ["dawn", "day", "evening", "night"]
const WINDS: Array[int] = [0, 3, 6, 10]
const TIDES: Array[Vector2] = [Vector2(5.2, 0.0), Vector2(0.0, -1.0), Vector2(-5.2, 0.0), Vector2(0.0, 1.0)]   ## level in m, flow
const CLARITIES: Array[float] = [-1.0, 2.0, 5.0, 10.0, 20.0]
const SIZES: Array[float] = [-1.0, 0.1, 0.5, 0.95]
const SIZE_KEYS: Array[String] = ["DBG_SIZE_RANDOM", "DBG_SIZE_SMALL", "DBG_SIZE_MEDIUM", "DBG_SIZE_LARGE"]

var _screen: Control
var _food_view := Control.new()   ## bait fish, hunters and boils of the ShoalField, drawn on the water
var _panel: PanelContainer
var _info: Label
var _species_ids: Array[String] = []
var _species_i := 0
var _size_i := 0
var _clarity_i := 0
var _tide_i := -1
var _buttons := {}
var _info_clock := 0.0


func _init(screen: Control) -> void:
	_screen = screen
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_food_view.visible = false
	_food_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_food_view.draw.connect(_draw_food)
	add_child(_food_view)


## What nobody sees in the game: white bait fish, red hunters (filled on the
## hunt) and yellow boils.
func _draw_food() -> void:
	var f: ShoalField = _screen._shoals
	for p in f.bait:
		_food_view.draw_circle(WaterView.project(p, 0.0, size), 3.0, Color.WHITE)
	for i in f.hunters.size():
		_food_view.draw_circle(WaterView.project(f.hunters[i], 0.0, size), 6.0, Color.RED, f._hunting[i], -1.0 if f._hunting[i] else 2.0)
	for b in f.boils:
		_food_view.draw_arc(WaterView.project(Vector2(b.x, b.y), 0.0, size), 10.0, 0.0, TAU, 16, Color.YELLOW, 2.0)


## The species of the spot being fished, for the species button.
func _load_species() -> void:
	_species_ids.clear()
	_species_i = 0
	for entry: Dictionary in _screen.spot()["species"]:
		_species_ids.append(entry["species_id"])


func _ready() -> void:
	_load_species()
	var toggle := Button.new()
	toggle.text = tr("DBG_OPEN")
	toggle.add_theme_font_size_override("font_size", 20)
	toggle.custom_minimum_size = Vector2(120, 72)
	toggle.anchor_left = 1.0
	toggle.anchor_right = 1.0
	toggle.offset_left = -136.0
	toggle.offset_right = -16.0
	toggle.offset_top = 16.0
	toggle.offset_bottom = 88.0
	toggle.pressed.connect(func() -> void:
		_panel.visible = not _panel.visible
		_refresh())
	add_child(toggle)

	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -548.0
	_panel.offset_right = -16.0
	_panel.offset_top = 96.0
	_panel.anchor_bottom = 1.0
	_panel.offset_bottom = -8.0
	_panel.visible = false
	var tight := UiTheme.panel_box()
	tight.set_content_margin_all(8.0)
	_panel.add_theme_stylebox_override("panel", tight)
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	_add(grid, "slot", func() -> void:
		var c: Dictionary = _screen.conditions
		c["slot"] = SLOTS[(SLOTS.find(c["slot"]) + 1) % SLOTS.size()]
		_screen.stop_clock()   # conditions set here stay; the clock no longer moves them
		_screen.apply_conditions())
	_add(grid, "month", func() -> void:
		var c: Dictionary = _screen.conditions
		c["month"] = int(c["month"]) % 12 + 1
		_screen.stop_clock()
		_screen.apply_conditions())
	_add(grid, "tide", func() -> void:
		if _screen.spot().has("tide"):
			_tide_i = (_tide_i + 1) % TIDES.size()
			_screen.conditions["tide"] = {"level_m": TIDES[_tide_i].x, "flow": TIDES[_tide_i].y}
			_screen.stop_clock()
			_screen.apply_conditions())
	_add(grid, "wind", func() -> void:
		var c: Dictionary = _screen.conditions
		c["wind_ms"] = WINDS[(WINDS.find(int(c["wind_ms"])) + 1) % WINDS.size()]
		_screen.stop_clock()
		_screen.apply_conditions())
	_add(grid, "dir", func() -> void:
		var c: Dictionary = _screen.conditions
		var dirs := CatchModel.WIND_DIRECTIONS
		c["wind_dir"] = dirs[(dirs.find(c["wind_dir"]) + 1) % dirs.size()]
		_screen.stop_clock()
		_screen.apply_conditions())
	_add(grid, "weather", func() -> void:
		var c: Dictionary = _screen.conditions
		set_weather(c, _screen.spot(), Weather.KINDS[(Weather.KINDS.find(String(c.get("weather", "clear"))) + 1) % Weather.KINDS.size()])
		_screen.stop_clock()
		_screen.apply_conditions())
	_add(grid, "clarity", func() -> void:
		_clarity_i = (_clarity_i + 1) % CLARITIES.size()
		_screen.clarity_override = CLARITIES[_clarity_i]
		_screen.apply_conditions())
	_add(grid, "position", func() -> void:
		var positions: Array = _screen.spot()["positions"]
		var i: int = _screen._position_index(_screen.position_id)
		_screen.set_rig(_screen.rig, positions[(i + 1) % positions.size()]["id"]))
	# Fifteen spots: a list by country instead of stepping through them (2026-11-23).
	_add(grid, "spot", func() -> void:
		var picker := spot_picker(func(id: String) -> void:
			_screen.set_rig(_screen.rig, MapModel.spot(Db.database(), id)["positions"][0]["id"])
			_load_species()
			_refresh())
		add_child(picker)
		picker.popup_centered())
	_add(grid, "rig", func() -> void:
		var t := FightSetup.TACKLES
		_screen.set_rig(t[(t.find(_screen.rig) + 1) % t.size()], _screen.position_id))
	_add(grid, "stage", func() -> void:
		var kinds: Array[String] = [""]
		kinds.append_array(Stage3D.KINDS)
		_screen.stage_override = kinds[(kinds.find(_screen.stage_override) + 1) % kinds.size()]
		_screen.apply_stage())
	_add(grid, "species", func() -> void: _species_i = (_species_i + 1) % _species_ids.size())
	_add(grid, "size", func() -> void: _size_i = (_size_i + 1) % SIZES.size())
	_add(grid, "water", func() -> void: _screen._water.set_detail(not _screen._water.detail))
	_add(grid, "shadows", func() -> void: _screen._water.set_shadows(not _screen._water.shadows))
	_add(grid, "mirrors", func() -> void: _screen._water.mirrors = not _screen._water.mirrors)
	_add(grid, "glow", func() -> void: _screen._water.set_glow(not _screen._water.glow))
	_add(grid, "lamps", func() -> void: _screen._water.set_lamp_lights(not _screen._water.lamp_lights))
	_add(grid, "food", func() -> void: _food_view.visible = not _food_view.visible)
	# The boat without level or rent (owner, 2026-11-24: "I cannot test the boat").
	_add(grid, "boat", func() -> void:
		_screen.debug_boat()
		_load_species())
	# The link challenge's end without ten casts (2026-12-12).
	_add(grid, "challenge", func() -> void:
		_screen.debug_end_challenge()
		_panel.visible = false)
	# The unhooking screen without landing a fish (2026-12-19).
	_add(grid, "unhook", func() -> void:
		_screen.debug_unhook(_species_ids[_species_i])
		_panel.visible = false)
	# The photo mode without landing a fish (2026-12-23).
	_add(grid, "photo", func() -> void:
		_screen.debug_photo(_species_ids[_species_i], absf(SIZES[_size_i]))
		_panel.visible = false)
	# The day's limit full of the picked species, to see the next one go back.
	_add(grid, "limit", func() -> void:
		_screen.debug_fill_limit(_species_ids[_species_i])
		_panel.visible = false)
	# Every lure and bait, with the level locks off for this run (2026-12-23).
	_add(grid, "tackle", func() -> void:
		give_tackle(_screen.save)
		_panel.visible = false
		_screen.open_baiting())
	_add(grid, "motion", func() -> void:
		if _screen._motion:
			_screen._motion.invert = not _screen._motion.invert
			_screen._gesture.calibrated = false)
	# Lands the fish on the line at once (2026-12-20): the browser test runs
	# too slowly to reel one in, and the landing, unhooking and the trip's
	# quests come after it.
	_add(grid, "land", func() -> void:
		_screen.debug_land()
		_panel.visible = false)
	# The neighbour beside the player has a strong fish on (2027-01-01).
	_add(grid, "beside", func() -> void:
		_screen._neighbours.hook(0)
		_panel.visible = false)
	# The fish on the line jumps at once, to see the camera and the splash.
	_add(grid, "jump", func() -> void:
		_screen.debug_jump()
		_panel.visible = false)
	# It runs hard enough to pull the rod flat against a held Pull (2027-01-02).
	_add(grid, "run", func() -> void:
		_screen.debug_run()
		_panel.visible = false)
	# The outfits of every rig, a grade up each time (Gear, 2026-12-23).
	_add(grid, "gear", func() -> void:
		wear(_screen.save, Gear.grade_of(_screen.save, _screen.rig) % Gear.GRADES + 1)
		_screen.apply_conditions())
	var bite := Button.new()
	bite.text = tr("DBG_FORCE_BITE")
	bite.add_theme_font_size_override("font_size", 22)
	bite.custom_minimum_size = Vector2(0, 72)
	bite.pressed.connect(func() -> void:
		_screen.force_bite(_species_ids[_species_i], SIZES[_size_i])
		_panel.visible = false)
	box.add_child(bite)
	# The named big fish of this place, whatever the day and the rig (2026-12-23).
	var legend := Button.new()
	legend.text = tr("DBG_LEGEND")
	legend.add_theme_font_size_override("font_size", 20)
	legend.custom_minimum_size = Vector2(0, 56)
	legend.pressed.connect(func() -> void:
		_screen.force_legend()
		_panel.visible = false)
	box.add_child(legend)
	# A fish that swims after the lure (2027-01-01): a chaser and a stalker.
	var follows := HBoxContainer.new()
	for kind: String in ["chase", "stalk"]:
		var f := Button.new()
		f.text = tr("DBG_FOLLOW_%s" % kind.to_upper())
		f.add_theme_font_size_override("font_size", 18)
		f.custom_minimum_size = Vector2(240, 52)
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.pressed.connect(func() -> void:
			for s: Dictionary in _screen.spot()["species"]:
				var id := String(s["species_id"])
				if (WaitSim.follow_want(Db.constants(), Db.record("species", id), 1.0) == "faster") == (kind == "chase"):
					_screen.force_follow(id)
					break
			_panel.visible = false)
		follows.add_child(f)
	box.add_child(follows)
	# Pulls that are not fish (2026-11-21): weed, or the bottom.
	var fouls := HBoxContainer.new()
	for kind: String in ["weed", "snag"]:
		var b := Button.new()
		b.text = tr("DBG_FORCE_%s" % kind.to_upper())
		b.add_theme_font_size_override("font_size", 18)
		b.custom_minimum_size = Vector2(240, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_screen.force_foul(kind)
			_panel.visible = false)
		fouls.add_child(b)
	box.add_child(fouls)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 14)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(480, 0)
	box.add_child(_info)
	_refresh()


func _process(delta: float) -> void:
	if _food_view.visible:
		_food_view.queue_redraw()
	_info_clock -= delta
	if _panel.visible and _info_clock <= 0.0:
		_info_clock = 0.5
		_refresh()


## A list of every spot, under its country, for the debug menus; picking one
## calls on_pick with the spot's id.
static func spot_picker(on_pick: Callable) -> PopupMenu:
	var menu := PopupMenu.new()
	menu.add_theme_font_size_override("font_size", 22)
	var ids: Array[String] = []
	for c: Dictionary in MapModel.countries(Db.database()):
		if (c["spots"] as Array).is_empty():
			continue
		menu.add_separator(TranslationServer.translate(c["name_key"]))
		ids.append("")
		for s: Dictionary in c["spots"]:
			menu.add_item(TranslationServer.translate(s["name_key"]))
			ids.append(String(s["id"]))
	menu.index_pressed.connect(func(i: int) -> void:
		if ids[i] != "":
			on_pick.call(ids[i])
		menu.queue_free())
	menu.popup_hide.connect(func() -> void:
		if is_instance_valid(menu):
			menu.queue_free.call_deferred())
	return menu


func _add(grid: GridContainer, id: String, on_press: Callable) -> void:
	var b := Button.new()
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(240, 44)
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		on_press.call()
		_refresh())
	grid.add_child(b)
	_buttons[id] = b


## Puts the outfits of one grade in the bag for every rig, and takes the others out.
static func wear(save: Dictionary, grade: int) -> void:
	for rig: String in FightSetup.TACKLES:
		for g in [2, 3]:
			Inventory.remove(save, Gear.rod_id(rig, g), Inventory.count(save, Gear.rod_id(rig, g)))
		if grade > 1:
			Inventory.add(save, Gear.rod_id(rig, grade))


static func give_tackle(save: Dictionary) -> void:
	Db.locks_off = true
	for l: Dictionary in Db.shop()["lures"]:
		Inventory.add(save, l["id"], 5)


## Puts a kind of weather into conditions, with the wind that comes with it.
static func set_weather(c: Dictionary, spot: Dictionary, kind: String) -> void:
	if String(c.get("weather", "")) == "gale":
		c["wind_ms"] = 3.0   # the gale is over
	Weather.blow(Db.constants(), Weather.climate(Db.database(), spot), c, kind, 0.7)


func _refresh() -> void:
	if _buttons.is_empty() or _screen._ctx.is_empty():
		return
	var c: Dictionary = _screen.conditions
	_buttons["slot"].text = "%s: %s" % [tr("DBG_SLOT"), tr("SLOT_%s" % String(c["slot"]).to_upper())]
	_buttons["month"].text = "%s: %d" % [tr("DBG_MONTH"), int(c["month"])]
	_buttons["tide"].text = "%s: %s" % [tr("DBG_TIDE"), Tide.words(c) if c.has("tide") else "–"]
	_buttons["wind"].text = "%s: %d m/s" % [tr("DBG_WIND"), int(c["wind_ms"])]
	_buttons["dir"].text = "%s: %s" % [tr("DBG_WIND_DIR"), c["wind_dir"]]
	_buttons["weather"].text = "%s: %s" % [tr("DBG_WEATHER"), tr(Weather.name_key(String(c.get("weather", "clear")), Weather.climate(Db.database(), _screen.spot())))]
	var clarity: float = CLARITIES[_clarity_i]
	_buttons["clarity"].text = "%s: %s" % [tr("DBG_CLARITY"), tr("DBG_AUTO") if clarity < 0.0 else str(int(clarity))]
	_buttons["spot"].text = "%s: %s" % [tr("DBG_SPOT"), tr(_screen.spot()["name_key"])]
	_buttons["boat"].text = tr("DBG_BOAT_OFF") if _screen.in_boat() else (tr("DBG_BOAT_ON") if not _screen.boat_position().is_empty() else tr("DBG_BOAT_NONE"))
	_buttons["position"].text = "%s: %s" % [tr("FISH_POSITION"), tr(_screen._ctx["position"]["name_key"])]
	_buttons["rig"].text = "%s: %s" % [tr("FIGHT_TACKLE"), tr(_screen._ctx["rod"]["name_key"])]
	_buttons["species"].text = "%s: %s" % [tr("FIGHT_SPECIES"), tr(_screen._species_by_id(_species_ids[_species_i])["name_key"])]
	_buttons["stage"].text = "%s: %s" % [tr("DBG_STAGE"), tr("DBG_STAGE_%s" % ("DATA" if _screen.stage_override == "" else _screen.stage_override.to_upper()))]
	_buttons["size"].text = "%s: %s" % [tr("DBG_SIZE"), tr(SIZE_KEYS[_size_i])]
	_buttons["shadows"].text = "%s: %s" % [tr("DBG_SHADOWS"), tr("DBG_ON") if _screen._water.shadows else tr("DBG_OFF")]
	_buttons["mirrors"].text = "%s: %s" % [tr("DBG_MIRRORS"), tr("DBG_ON") if _screen._water.mirrors else tr("DBG_OFF")]
	_buttons["glow"].text = "%s: %s" % [tr("DBG_GLOW"), tr("DBG_ON") if _screen._water.glow else tr("DBG_OFF")]
	_buttons["lamps"].text = "%s: %s" % [tr("DBG_LAMPS"), tr("DBG_ON") if _screen._water.lamp_lights else tr("DBG_OFF")]
	_buttons["food"].text = "%s: %s" % [tr("DBG_FOOD"), tr("DBG_ON") if _food_view.visible else tr("DBG_OFF")]
	_buttons["water"].text = "%s: %s" % [tr("DBG_WATER_DETAIL"), tr("DBG_ON") if _screen._water.detail else tr("DBG_OFF")]
	_buttons["challenge"].text = tr("DBG_CHALLENGE_END")
	_buttons["unhook"].text = tr("DBG_UNHOOK")
	_buttons["limit"].text = tr("DBG_LIMIT")
	_buttons["photo"].text = tr("DBG_PHOTO")
	_buttons["tackle"].text = tr("DBG_GIVE_LURES")
	_buttons["gear"].text = tr("DBG_GEAR") % Gear.grade_of(_screen.save, _screen.rig)
	_buttons["land"].text = tr("DBG_LAND")
	_buttons["jump"].text = tr("DBG_JUMP")
	_buttons["run"].text = tr("DBG_RUN")
	_buttons["beside"].text = tr("DBG_BESIDE")
	var inverted: bool = _screen._motion != null and _screen._motion.invert
	_buttons["motion"].text = "%s: %s" % [tr("DBG_MOTION"), tr("DBG_INVERTED") if inverted else tr("DBG_NORMAL")]
	_info.text = _screen.debug_info()
