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


func _ready() -> void:
	UiTheme.install()   # every screen shares the controls' look (R21)
	UiFeel.install(get_tree())   # keys squash and pop, sheets ease in
	_music = Music.new()
	add_child(_music)
	_music.play("town")
	# The web build is an installable app that plays offline (owner approval
	# 2026-11-28). Its service worker keeps the last version; a new one is
	# taken at the title, where nothing is lost by reloading.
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
	_fishing.text = tr("FISH_OPEN")
	_fishing.theme_type_variation = UiTheme.PRIMARY
	_fishing.pressed.connect(_start_fishing)
	_walk.text = tr("MAIN_WALK")
	_walk.pressed.connect(_open_world)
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
	# This week on the water (CalendarEvents): a season opening, a run, or a
	# closed season, over Istanbul's shores; a run or an opening fishes there.
	var events := CalendarEvents.current(Db.database(), Db.constants(), Db.constants()["DAILY_SPOTS"], Time.get_date_dict_from_system())
	if not events.is_empty():
		var e: Dictionary = events[0]
		_event_key = Button.new()
		_event_key.text = event_text(e)
		_event_key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_event_key.add_theme_stylebox_override("normal", UiTheme.chip_box())
		_event_key.add_theme_color_override("font_color", UiTheme.ROPE)
		_event_key.add_theme_font_size_override("font_size", 20)
		if String(e["kind"]) == "closed":
			_event_key.disabled = true
			_event_key.add_theme_stylebox_override("disabled", UiTheme.chip_box())
			_event_key.add_theme_color_override("font_disabled_color", UiTheme.ROPE)
		else:
			_event_key.text += "  ›"   # it goes there
			_event_key.pressed.connect(func() -> void: _open_fishing(Game.fishing_request(String(e["spot_id"]))))
		$Column.add_child(_event_key)
		$Column.move_child(_event_key, _promise.get_index() + 1)
	var keys: Array[Button] = [challenge_key, _prototype, _walk, _map_button, almanac]
	_almanac = almanac
	_show_newcomer_keys()
	_lay_out(challenge_key if not Game.challenge.is_empty() else _fishing, keys)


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
	_streak_chip.position = Vector2(16, 16)
	add_child(_streak_chip)
	_update_streak_chip()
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
func _open_world(area_id: String = "galata_bridge") -> void:
	var world := WorldScreen.new()
	world.area_id = area_id
	world.fish_requested.connect(func(request: Dictionary) -> void: _open_fishing(request, world))
	world.closed.connect(func() -> void:
		world.queue_free()
		_show_title(true))
	_show_title(false)
	add_child(world)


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
			_note.text = tr("TRIP_SUMMARY") % [int(result["casts"]), (result["catches"] as Array).size()] + "\n" + tr("BAG_SUMMARY") % Inventory.fish_count(Profile.save)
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


## A newer version of the web app is waiting: reload into it now when the
## title is showing, else when it shows again.
func _on_pwa_update() -> void:
	if JavaScriptBridge.pwa_needs_update() and $Column.visible:
		JavaScriptBridge.pwa_update()


## The title's column and background are canvas items and would cover a 3D scene.
func _show_title(on: bool) -> void:
	if on:
		_update_streak_chip()
	if _streak_chip != null:
		_streak_chip.visible = on and _streak_chip.text != ""
	$Column.visible = on
	$Background.visible = on
	_scene.visible = on
	_version.visible = on
	_credits_key.visible = on
	if on:
		_music.play("town")
		_show_newcomer_keys()
	if on and OS.has_feature("web"):
		_on_pwa_update()


## Before the first fish the title offers fishing, today's water and the
## walk; the map and the almanac come in once a fish is in the log
## (2026-12-12: fewer choices for a newcomer). The save is only read here.
func _show_newcomer_keys() -> void:
	var save: Dictionary = Profile.save if Profile.persistent() else SaveFile.load_save()["save"]
	var newcomer := (save.get("log", {}) as Dictionary).is_empty()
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
## (2026-12-13: the owner found the game had no start). Shown once per run
## of the game, so a player who leaves before the first fish is not told twice.
static var _intro_seen := false
const INTRO: Array[String] = ["INTRO_1", "INTRO_2", "INTRO_3"]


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
		return TranslationServer.translate("STREAK_TITLE_RISK") % [int(s["streak"]), int(s["streak"]) + 1]
	return TranslationServer.translate("STREAK_TITLE") % int(s["streak"])


static func needs_intro(save: Dictionary, seen: bool) -> bool:
	return not seen and (save.get("log", {}) as Dictionary).is_empty()


func _start_fishing() -> void:
	var save: Dictionary = Profile.save if Profile.persistent() else SaveFile.load_save()["save"]
	if needs_intro(save, _intro_seen):
		_intro_seen = true
		_play_intro(func() -> void: _open_fishing(Game.fishing_request()))
	else:
		_open_fishing(Game.fishing_request())


## Three short pages over a dark shade; Skip or the last page goes to the rail.
func _play_intro(then: Callable) -> void:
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
		text.text = tr(INTRO[i])
		dots.text = "%d / %d" % [i + 1, INTRO.size()]   # the font has no bullet glyphs
		next.text = tr("INTRO_GO") if i == INTRO.size() - 1 else tr("INTRO_NEXT")
		text.modulate.a = 0.0
		create_tween().tween_property(text, "modulate:a", 1.0, 0.4)
	var finish := func() -> void:
		shade.queue_free()
		then.call()
	next.pressed.connect(func() -> void:
		state["page"] = int(state["page"]) + 1
		if int(state["page"]) >= INTRO.size():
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
