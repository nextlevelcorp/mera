extends Control
## Entry scene: title, note, version, the fishing loop on demo data and the
## water prototype (temporary, see docs/design_direction.md section 5).

const WATER_PROTOTYPE := "res://scenes/water_prototype/water_prototype.tscn"
const FISHING_SCREEN := "res://scenes/fishing/fishing_screen.tscn"

@onready var _title: Label = $Column/Title
@onready var _note: Label = $Column/Note
@onready var _promise: Label = $Column/Promise
@onready var _version: Label = $Column/Version
@onready var _prototype: Button = $Column/WaterPrototype
@onready var _fishing: Button = $Column/Fishing
@onready var _walk: Button = $Column/Walk
var _map_button: Button
## Who made what the game uses: a localised line each, with the names of
## works and people (not translated) filled in.
const CREDITS := [
	["CREDITS_MUSIC", "\"Apple Cider\" (Zane Little Music), \"Another August\" (The Cynic Project, cynicmusic.com)"],
	["CREDITS_SOUNDS", "jasinski, Bashar3A, remaxim, Memoraphile, You're Perfect Studio, Thimras, angeloyazar, qubodup, BMacZero, AntumDeluge, Department64"],
	["CREDITS_TEXTURES", "Poly Haven"],
	["CREDITS_CHARACTERS", "Kenney (kenney.nl), Mini Characters"],
	["CREDITS_DATA", "WoRMS, GBIF"],
]
var _music: Music
var _credits_key: Button
var _scene: TitleScene
var _almanac: Button
var _streak_chip: Label   # the days fished in a row, top left
var _event_key: Button   # this week on the water (CalendarEvents), when there is news
var _home_key: Button   # the shore the title starts from (Homes), to change it
var _update_key: Button   # a newer version is waiting: the player chooses when to reload
## The save the title reads and writes (the screens open the same one); ""
## keeps it in memory (tests).
var profile_path := SaveFile.DEFAULT_PATH


func _ready() -> void:
	UiTheme.install()   # every screen shares the controls' look (R21)
	UiFeel.install(get_tree())   # keys squash and pop, sheets ease in
	_music = Music.new()
	add_child(_music)
	_music.play("town")
	# The save, read here so the title shows its streak, best and home before
	# a screen has opened it.
	if Db.ok():
		Profile.open(profile_path)
	# The web build is an installable app that plays offline (owner approval
	# 2026-11-28). Its service worker keeps the last version; a new one waits
	# for the player to tap the key on the title (2026-12-19: reloading on its
	# own threw the player out of the game the moment they reached the title).
	_update_key = Button.new()
	_update_key.text = tr("PWA_UPDATE_READY")
	_update_key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_update_key.add_theme_stylebox_override("normal", UiTheme.chip_box())
	_update_key.add_theme_color_override("font_color", UiTheme.ROPE)
	_update_key.add_theme_font_size_override("font_size", 20)
	_update_key.visible = false
	_update_key.pressed.connect(func() -> void: JavaScriptBridge.pwa_update())
	$Column.add_child(_update_key)
	$Column.move_child(_update_key, _promise.get_index() + 1)
	if OS.has_feature("web"):
		JavaScriptBridge.pwa_update_available.connect(_on_pwa_update)
		_on_pwa_update()
	_title.text = tr("TITLE")
	_note.text = tr("MAIN_TAGLINE")
	# What realism players complain of elsewhere is the grind and the money
	# (founder/demand_2026-12.md); Mera has neither, and says so (owner, 2026-12-11).
	_promise.text = tr("MAIN_PROMISE")
	# The engine's version is for the debug build; a player sees the game's.
	_version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.0.0")
	if OS.has_feature("mera_debug"):
		_version.text += " · Godot %s" % Engine.get_version_info().string
	# A new player's way in is one tap to the rail (proof sprint, 2026-11-28):
	# fishing at the Galata Bridge is the primary key, then the walk and the
	# map; the water prototype is for the debug build only.
	_prototype.text = tr("PROTO_OPEN")
	_prototype.pressed.connect(func() -> void: get_tree().change_scene_to_file.call_deferred(WATER_PROTOTYPE))
	_prototype.visible = OS.has_feature("mera_debug")
	_fishing.theme_type_variation = UiTheme.PRIMARY
	_fishing.pressed.connect(_start_fishing)
	_walk.pressed.connect(_start_walk)
	# Link challenges (owner, 2026-12-12: multiplayer starts with links). A
	# link's challenge is the first key; else a key to start one to send.
	var code := ChallengeLink.code_from_page()
	if code != "":
		Game.challenge = Challenge.decode(Db.database(), code)
		if Game.challenge.is_empty():
			_note.text = tr("CHALLENGE_BAD_LINK")
		elif Challenge.same_water(Game.challenge, _today()):
			Game.challenge["daily"] = _today()["daily"]   # a friend's link to today's water
	var challenge_key := Button.new()
	challenge_key.custom_minimum_size = _walk.custom_minimum_size
	if not Game.challenge.is_empty():
		challenge_key.text = tr("CHALLENGE_ACCEPT") % tr(MapModel.spot(Db.database(), Game.challenge["spot_id"])["name_key"])
		challenge_key.theme_type_variation = UiTheme.PRIMARY
		_fishing.theme_type_variation = ""
	else:
		var today := _today()
		challenge_key.text = tr("DAILY_KEY") % [tr(MapModel.spot(Db.database(), today["spot_id"])["name_key"]), tr("SLOT_%s" % String(today["slot"]).to_upper())]
		var best := SaveGame.daily_best(Profile.save, String(today["daily"]))
		if not best.is_empty():
			challenge_key.text += " · " + tr("DAILY_BEST_SHORT") % int(best["score_g"])
	challenge_key.pressed.connect(_open_challenge)
	$Column.add_child(challenge_key)
	# The map (R17): a country, then a spot.
	_map_button = Button.new()
	_map_button.text = tr("MAIN_MAP")
	_map_button.custom_minimum_size = _walk.custom_minimum_size
	_map_button.pressed.connect(_open_map)
	$Column.add_child(_map_button)
	# What is biting now at a real place (proof sprint): a reason to open the
	# game on a day without fishing, and of use on a day with it.
	var almanac := Button.new()
	almanac.text = tr("MAIN_ALMANAC")
	almanac.custom_minimum_size = _walk.custom_minimum_size
	almanac.pressed.connect(_open_almanac)
	$Column.add_child(almanac)
	# This week on the water (CalendarEvents), over the home's waters.
	_event_key = Button.new()
	_event_key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_event_key.add_theme_stylebox_override("normal", UiTheme.chip_box())
	_event_key.add_theme_stylebox_override("disabled", UiTheme.chip_box())
	_event_key.add_theme_color_override("font_color", UiTheme.ROPE)
	_event_key.add_theme_color_override("font_disabled_color", UiTheme.ROPE)
	_event_key.add_theme_font_size_override("font_size", 20)
	_event_key.pressed.connect(func() -> void: _open_fishing(Game.fishing_request(String(_event_key.get_meta("spot_id", "")))))
	$Column.add_child(_event_key)
	$Column.move_child(_event_key, _promise.get_index() + 1)
	var keys: Array[Button] = [challenge_key, _prototype, _walk, _map_button, almanac]
	_almanac = almanac
	_show_newcomer_keys()
	_lay_out(challenge_key if not Game.challenge.is_empty() else _fishing, keys)
	_apply_home()


## The title as a picture (owner, 2026-12-12: minimal, fun, professional):
## the drawn evening at the Golden Horn behind, the name over the sky, and
## the keys over the water, one primary key above a grid of the others.
func _lay_out(primary: Button, keys: Array[Button]) -> void:
	_scene = TitleScene.new()
	add_child(_scene)
	move_child(_scene, $Background.get_index() + 1)
	var col: VBoxContainer = $Column
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = -340.0
	col.offset_right = 340.0
	col.offset_top = 28.0
	col.offset_bottom = -24.0
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 10)
	_title.add_theme_font_size_override("font_size", 104)
	for l: Label in [_title, _note]:
		l.add_theme_color_override("font_outline_color", Color(UiTheme.SEA_DEEP, 0.55))
		l.add_theme_constant_override("outline_size", 12 if l == _title else 6)
	var chip := UiTheme.chip_box()
	_promise.add_theme_stylebox_override("normal", chip)
	_promise.add_theme_color_override("font_color", UiTheme.BRASS)
	_promise.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# The version goes to the corner, out of the way.
	col.remove_child(_version)
	add_child(_version)
	_version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_version.offset_left = -360.0
	_version.offset_top = -34.0
	_version.offset_right = -16.0
	_version.offset_bottom = -8.0
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version.modulate.a = 0.6
	# The days fished in a row (Streak), top left, once there is one.
	_streak_chip = Label.new()
	_streak_chip.add_theme_stylebox_override("normal", UiTheme.chip_box())
	_streak_chip.add_theme_color_override("font_color", UiTheme.BRASS)
	_streak_chip.add_theme_font_size_override("font_size", 20)
	var corner := VBoxContainer.new()
	corner.position = Vector2(16, 16)
	corner.add_theme_constant_override("separation", 6)
	add_child(corner)
	_streak_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	corner.add_child(_streak_chip)
	_update_streak_chip()
	# The home shore, to change it (Homes).
	_home_key = Button.new()
	_home_key.flat = true
	_home_key.add_theme_font_size_override("font_size", 18)
	_home_key.add_theme_color_override("font_color", UiTheme.ROPE)
	_home_key.pressed.connect(func() -> void: _pick_home(func(home_id: String) -> void:
		Profile.set_home(home_id)
		_apply_home(), "HOME_PICK_CHANGE", String(_home()["id"])))
	corner.add_child(_home_key)
	# Thanks to the people whose music and sounds the game uses.
	_credits_key = Button.new()
	_credits_key.text = tr("CREDITS_KEY")
	_credits_key.flat = true
	_credits_key.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_credits_key.offset_left = -200.0
	_credits_key.offset_top = 12.0
	_credits_key.offset_right = -16.0
	_credits_key.offset_bottom = 56.0
	_credits_key.pressed.connect(_open_credits)
	add_child(_credits_key)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	if primary.get_parent() == col:
		col.remove_child(primary)
	col.add_child(primary)
	primary.theme_type_variation = UiTheme.PRIMARY
	primary.custom_minimum_size = Vector2(0, 92)
	primary.add_theme_font_size_override("font_size", 30)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	if primary != _fishing:
		keys.insert(0, _fishing)
		_fishing.theme_type_variation = &""
	for k: Button in keys:
		if k == primary or (k == _prototype and not k.visible):
			continue
		k.get_parent().remove_child(k)
		grid.add_child(k)
		k.custom_minimum_size = Vector2(0, 70)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_theme_font_size_override("font_size", 22)
	# An odd key out spans the row: the grid's last cell stays empty instead.
	if grid.get_child_count() % 2 == 1:
		var last: Button = grid.get_child(grid.get_child_count() - 1)
		grid.remove_child(last)
		col.add_child(last)


## One line for a calendar event, in the player's language.
static func event_text(e: Dictionary) -> String:
	var fish := TranslationServer.translate(String(e["name_key"]))
	var place := TranslationServer.translate(String(MapModel.spot(Db.database(), String(e["spot_id"]))["name_key"]))
	var slot := TranslationServer.translate("SLOT_%s" % String(e["best_slot"]).to_upper())
	match String(e["kind"]):
		"open":
			return TranslationServer.translate("EVENT_OPEN") % [fish, place, slot]
		"closed":
			return TranslationServer.translate("EVENT_CLOSED") % fish
	return TranslationServer.translate("EVENT_RUN") % [fish, place, slot]


## Today's water (Challenge.daily) by the phone's date.
func _today() -> Dictionary:
	return Challenge.daily(Db.database(), Db.constants(), Time.get_date_dict_from_system())


## Fishes the link's challenge, or else today's water.
func _open_challenge() -> void:
	var ch := Game.challenge
	Game.challenge = {}
	if ch.is_empty():
		ch = _today()
	var request := Game.fishing_request(ch["spot_id"], ch["position_id"], ch["rig"])
	request["challenge"] = ch
	_open_fishing(request)


## The map opens over the title; a spot with a walkable area opens the
## world, any other spot opens the fishing view there.
func _open_map() -> void:
	var map := MapScreen.new()
	map.closed.connect(func() -> void:
		map.queue_free()
		_show_title(true))
	map.spot_chosen.connect(func(spot_id: String) -> void:
		map.queue_free()
		if FileAccess.file_exists("res://data/areas/%s.json" % spot_id):
			_open_world(spot_id)
		else:
			_open_fishing(Game.fishing_request(spot_id)))
	_show_title(false)
	add_child(map)


## The almanac opens over the title; "Fish here" goes to the place as the map does.
func _open_almanac() -> void:
	var screen := AlmanacScreen.new()
	screen.closed.connect(func() -> void:
		screen.queue_free()
		_show_title(true))
	screen.spot_chosen.connect(func(spot_id: String) -> void:
		screen.queue_free()
		if FileAccess.file_exists("res://data/areas/%s.json" % spot_id):
			_open_world(spot_id)
		else:
			_open_fishing(Game.fishing_request(spot_id)))
	_show_title(false)
	add_child(screen)


## The top-down world opens over the title. Its fishing markers open the
## fishing view over it (architecture.md 3); Back returns to the title.
func _open_world(area_id: String = "galata_bridge", arrive_way: String = "") -> WorldScreen:
	var world := WorldScreen.new()
	world.area_id = area_id
	world.arrive_way = arrive_way
	world.fish_requested.connect(func(request: Dictionary) -> void: _open_fishing(request, world))
	world.way_taken.connect(func(to_area: String, arrive: String) -> void: _take_way(world, to_area, arrive))
	world.closed.connect(func() -> void:
		world.queue_free()
		_show_title(true))
	_show_title(false)
	add_child(world)
	return world


## A way leads on to another area (2026-12-19): the curtain falls, the next
## area opens with the player at the way they came out by, and it lifts.
func _take_way(from: WorldScreen, to_area: String, arrive: String) -> void:
	var curtain := _curtain()
	await get_tree().create_timer(0.35).timeout
	from.queue_free()
	var world := _open_world(to_area, arrive)
	move_child(curtain, -1)
	var toast := tr(Db.record("spot", world.area.spot_id)["name_key"])
	var trip := WorldScreen.trip_text(int(world.area.way(arrive).get("minutes", 0)))
	if trip != "":
		toast = tr("WORLD_ARRIVED") % [toast, trip]
	world.show_toast(toast, 2.5)
	await get_tree().process_frame
	await get_tree().process_frame
	var t := create_tween()
	t.tween_property(curtain, "modulate:a", 0.0, 0.5)
	t.tween_callback(curtain.queue_free)


## Fishing mode opens over whoever called; the result comes back (to the
## world when it called, else to the title).
func _open_fishing(request: Dictionary, world: WorldScreen = null) -> void:
	# A short curtain, so the walk and the water read as one trip rather than
	# two games, and the load's hitch happens in the dark (2026-12-13).
	var curtain := _curtain()
	await get_tree().create_timer(0.3).timeout
	var screen: FishingScreen = (load(FISHING_SCREEN) as PackedScene).instantiate()
	screen.request = request
	# The level and experience as the trip begins: the trip saves some of its
	# experience on the way, and the level-up is paid when it ends.
	var level_from := Profile.level()
	var parts_from := Profile.level_parts()
	screen.finished.connect(func(result: Dictionary) -> void:
		screen.queue_free()
		Weekly.refresh(Profile.save, Db.weekly(), Db.constants(), Time.get_date_string_from_system())
		var before := Mastery.badges(Db.goals(), Profile.save, Db.constants())
		var week_before := _weekly_done()
		var up := Profile.apply(result, level_from, parts_from)
		var earned := Mastery.earned(before, Mastery.badges(Db.goals(), Profile.save, Db.constants()))
		for id: String in _weekly_done():
			if not week_before.has(id):
				earned.append("week:" + id)
		_music.play("town")
		if world != null:
			world.resume(result, earned, up)
		else:
			_show_title(true)
			_note.text = tr("TRIP_SUMMARY") % [int(result["casts"]), (result["catches"] as Array).size()] + "\n" + Plural.text("BAG_SUMMARY", Inventory.fish_count(Profile.save))
			for entry: Dictionary in up["quests"]:
				_note.text += "\n" + TalkPanel.done_text(entry)
			if (up["day"] as Dictionary).get("new_day", false):
				_note.text += "\n" + WorldScreen.day_text(up["day"]))
	if world != null:
		world.pause()
	else:
		_show_title(false)
	_music.play("water")
	add_child(screen)
	move_child(curtain, -1)
	await get_tree().process_frame   # the first frames after a load are long: fade after them
	await get_tree().process_frame
	var t := create_tween()
	t.tween_property(curtain, "modulate:a", 0.0, 0.5)
	t.tween_callback(curtain.queue_free)


## A newer version of the web app is waiting: the title offers it.
func _on_pwa_update() -> void:
	_update_key.visible = JavaScriptBridge.pwa_needs_update()


## The title's column and background are canvas items and would cover a 3D scene.
func _show_title(on: bool) -> void:
	if on:
		_update_streak_chip()
	if _streak_chip != null:
		_streak_chip.visible = on and _streak_chip.text != ""
	$Column.visible = on
	$Background.visible = on
	_scene.visible = on
	_home_key.visible = on and not Homes.needs_choice(Profile.save, Db.constants())
	_version.visible = on
	_credits_key.visible = on
	if on:
		_music.play("town")
		_show_newcomer_keys()
	if on and OS.has_feature("web"):
		_on_pwa_update()


## Before the first fish the title offers fishing, today's water and the
## walk; the map and the almanac come in once a fish is in the log
## (2026-12-12: fewer choices for a newcomer).
func _show_newcomer_keys() -> void:
	var newcomer := (Profile.save.get("log", {}) as Dictionary).is_empty()
	_map_button.visible = not newcomer
	_almanac.visible = not newcomer


## The weekly tasks done this week (for announcing new ones after a trip).
func _weekly_done() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in Db.weekly():
		if Weekly.progress(t, Profile.save, Db.constants())["done"]:
			out.append(String(t["id"]))
	return out


## A newcomer's first tap on the rail says where they are and why
## (2026-12-13: the owner found the game had no start), in the words of the
## home they chose (Homes). Shown once per run of the game, so a player who
## leaves before the first fish is not told twice.
static var _intro_seen := false


func _update_streak_chip() -> void:
	if _streak_chip == null:
		return
	var s := Streak.current(Profile.save, Time.get_date_string_from_system())
	_streak_chip.text = title_streak_text(s) if int(s["streak"]) > 0 else ""
	_streak_chip.visible = _streak_chip.text != ""


## The title's streak chip: "3 days in a row", and while the last day fished
## was yesterday, what fishing today makes of it.
static func title_streak_text(s: Dictionary) -> String:
	if s["at_risk"]:
		return TranslationServer.translate(Plural.key("STREAK_TITLE_RISK", int(s["streak"]))) % [int(s["streak"]), int(s["streak"]) + 1]
	return Plural.text("STREAK_TITLE", int(s["streak"]))


static func needs_intro(save: Dictionary, seen: bool) -> bool:
	return not seen and (save.get("log", {}) as Dictionary).is_empty()


func _start_fishing() -> void:
	_with_home(func(home: Dictionary) -> void:
		var go := func() -> void: _open_fishing(Game.fishing_request(String(home["spot_id"])))
		if needs_intro(Profile.save, _intro_seen):
			_intro_seen = true
			_play_intro(home["intro"], go)
		else:
			go.call())


func _start_walk() -> void:
	_with_home(func(home: Dictionary) -> void: _open_world(String(home["area_id"])))


## A newcomer chooses a first shore before anything else (Homes); everyone
## else goes on from the one they have.
func _with_home(then: Callable) -> void:
	var k := Db.constants()
	if not Homes.needs_choice(Profile.save, k):
		then.call(Homes.chosen(Profile.save, k))
		return
	_pick_home(func(home_id: String) -> void:
		Profile.set_home(home_id)
		_apply_home()
		then.call(Homes.of(k, home_id)))


## The chosen home, or before a choice the one the phone's language suggests.
func _home() -> Dictionary:
	var k := Db.constants()
	if Homes.needs_choice(Profile.save, k):
		return Homes.of(k, Homes.suggested(k, OS.get_locale_language()))
	return Homes.chosen(Profile.save, k)


## The title as the home shore shows it (Homes): the primary key, the walk,
## the skyline, this week's news there and the corner key to change it.
## Before a choice: neutral keys over the suggested home's skyline.
func _apply_home() -> void:
	var k := Db.constants()
	var choosing := Homes.needs_choice(Profile.save, k)
	var home := _home()
	_fishing.text = tr("FISH_START") if choosing else tr(String(home["fish_key"]))
	_walk.text = tr("MAIN_WALK_START") if choosing else tr(String(home["walk_key"]))
	_scene.look = String(home["look"])
	_home_key.text = tr("HOME_KEY") % tr(String(home["name_key"]))
	_home_key.visible = $Column.visible and not choosing
	var events := CalendarEvents.current(Db.database(), k, home["events"], Time.get_date_dict_from_system())
	_event_key.visible = not events.is_empty()
	if events.is_empty():
		return
	var e: Dictionary = events[0]
	_event_key.text = event_text(e)
	_event_key.disabled = String(e["kind"]) == "closed"
	if not _event_key.disabled:
		_event_key.text += "  ›"   # it goes there
	_event_key.set_meta("spot_id", String(e["spot_id"]))


## The first shore: a card per home with its skyline, the one the phone's
## language suggests (or, when changing, the current one) first and
## primary, and a line on what opens later.
func _pick_home(then: Callable, title_key := "HOME_PICK_TITLE", first := "") -> void:
	var k := Db.constants()
	if first == "":
		first = Homes.suggested(k, OS.get_locale_language())
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.1, 0.14, 0.92)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	shade.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := Label.new()
	head.text = tr(title_key)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 34)
	box.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var homes := Homes.all(k).duplicate()
	homes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) == first and String(b["id"]) != first)
	for h: Dictionary in homes:
		row.add_child(_home_card(h, String(h["id"]) == first, func() -> void:
			shade.queue_free()
			then.call(String(h["id"]))))
	var more := Label.new()
	var away := Homes.elsewhere(Db.database(), k)
	more.text = tr("HOME_PICK_MORE") % [away[0], away[1]]
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	more.add_theme_color_override("font_color", UiTheme.ROPE)
	more.add_theme_font_size_override("font_size", 20)
	box.add_child(more)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.25)


## One home on the picker: its skyline, its name and a line about it.
func _home_card(home: Dictionary, suggested: bool, chosen: Callable) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(400, 300)
	if suggested:
		card.theme_type_variation = UiTheme.PRIMARY
	card.pressed.connect(chosen)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var frame := Control.new()
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(376, 150)
	box.add_child(frame)
	var view := TitleScene.new()
	view.look = String(home["look"])
	frame.add_child(view)
	var place := Label.new()
	place.text = tr(String(home["name_key"]))
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place.add_theme_font_size_override("font_size", 26)
	box.add_child(place)
	var blurb := Label.new()
	blurb.text = tr(String(home["blurb_key"]))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.custom_minimum_size = Vector2(376, 0)
	blurb.add_theme_font_size_override("font_size", 18)
	box.add_child(blurb)
	for l: Label in [place, blurb]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


## Short pages over a dark shade; Skip or the last page goes to the rail.
func _play_intro(pages: Array, then: Callable) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.1, 0.14, 0.92)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	shade.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(700, 120)
	text.add_theme_font_size_override("font_size", 28)
	box.add_child(text)
	var dots := Label.new()
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.add_theme_color_override("font_color", UiTheme.ROPE)
	box.add_child(dots)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var skip := Button.new()
	skip.text = tr("INTRO_SKIP")
	skip.custom_minimum_size = Vector2(200, 64)
	row.add_child(skip)
	var next := Button.new()
	next.theme_type_variation = UiTheme.PRIMARY
	next.custom_minimum_size = Vector2(280, 64)
	row.add_child(next)
	var state := {"page": 0}   # a lambda keeps a copy of a plain local
	var show_page := func() -> void:
		var i: int = state["page"]
		text.text = tr(String(pages[i]))
		dots.text = "%d / %d" % [i + 1, pages.size()]   # the font has no bullet glyphs
		next.text = tr("INTRO_GO") if i == pages.size() - 1 else tr("INTRO_NEXT")
		text.modulate.a = 0.0
		create_tween().tween_property(text, "modulate:a", 1.0, 0.4)
	var finish := func() -> void:
		shade.queue_free()
		then.call()
	next.pressed.connect(func() -> void:
		state["page"] = int(state["page"]) + 1
		if int(state["page"]) >= pages.size():
			finish.call()
		else:
			show_page.call())
	skip.pressed.connect(finish)
	show_page.call()


## Who made the music, sounds and textures (docs/reference_docs.md).
func _open_credits() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := Label.new()
	head.text = tr("CREDITS_TITLE")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 34)
	box.add_child(head)
	var body := Label.new()
	var lines: Array[String] = []
	for c: Array in CREDITS:
		lines.append(tr(c[0]) % c[1])
	body.text = "\n\n".join(lines)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 20)
	box.add_child(body)
	var close := Button.new()
	close.text = tr("CREDITS_CLOSE")
	close.pressed.connect(panel.queue_free)
	box.add_child(close)
	add_child(panel)


## A dark curtain over everything, fading in. (A place name on it drew in
## the desktop build but not in the web build, 2026-12-13; the fishing view
## names the place in its status line.)
func _curtain() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.06, 0.1, 0.14)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.modulate.a = 0.0
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	create_tween().tween_property(c, "modulate:a", 1.0, 0.25)
	return c
