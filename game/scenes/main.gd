extends Control
## Entry scene: the title over the water's edge (TitleWater), and the way
## into every screen.

const WATER_PROTOTYPE := "res://scenes/water_prototype/water_prototype.tscn"
const FISHING_SCREEN := "res://scenes/fishing/fishing_screen.tscn"
const NEWS_WIDE := 540.0   ## the most the week's news takes of the title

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
	["CREDITS_SOUNDS", "jasinski, Bashar3A, remaxim, Memoraphile, You're Perfect Studio, Thimras, angeloyazar, qubodup, BMacZero, AntumDeluge, Department64, XeonFolf, Fantozzi, Kerzoven, themightyglider, IgnasD, jcpmcdonald, rubberduck, syncopika, isaiah658"],
	["CREDITS_SOUNDS_BY", "\"Crickets\" (dklon), \"Flap, Splat, Poo (Yo Frankie!)\" (Blender Foundation)"],
	["CREDITS_TEXTURES", "Poly Haven"],
	["CREDITS_CHARACTERS", "MakeHuman (makehumancommunity.org)"],
	["CREDITS_DATA", "WoRMS, GBIF"],
	["CREDITS_MAPS", "Natural Earth, NASA SRTM"],
	["CREDITS_ENGINE", "Godot Engine"],
]
## What CC BY asks to be told in full: the title, the author, where it is
## from and the licence (docs/reference_docs.md).
const ATTRIBUTIONS := """"Crickets" by dklon, https://opengameart.org/content/crickets, CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/); cut, filtered and levelled.
"Flap, Splat, Poo (Yo Frankie!)" by the Blender Foundation, https://opengameart.org/content/flap-splat-poo-yo-frankie, CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/); cut and levelled.
Species names: World Register of Marine Species (WoRMS), https://www.marinespecies.org, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/)."""
var _music: Music
var _settings: SettingsSheet
var _backup: BackupSheet
var _water: TitleWater           # the title's picture
var _scene: TitleScene           # the shore from near: the opening and the ending play on it
var _mark: Wordmark
var _corner: HBoxContainer       # top right: the home shore, the settings
var _debug_keys: GridContainer   # debug build only
var _year: Button
var _primary: Button       # the one main action, bottom right
var _keys: VBoxContainer   # it, and the week's news over it
var _dock: HBoxContainer   # everything else, small, along the bottom
var _low_left: VBoxContainer   # the days in a row over the dock
var _new_today: Panel      # the dot on today's water while it is not fished
var _settings_button: Button
var _almanac: Button
var _hut: Button
var _streak_chip: Label   # the days fished in a row
var _event_key: Button   # this week on the water (CalendarEvents), when there is news
var _home_key: Button   # the shore the title starts from (Homes), to change it
var _story_key: Button   # the old hand's three things, and the end (Story)
var _keep_key: Button   # an iPhone's browser may erase the save (HomeScreen)
var _update_key: Button   # a newer version is waiting: the player chooses when to reload
## The save the title reads and writes (the screens open the same one); ""
## keeps it in memory (tests).
var profile_path := SaveFile.DEFAULT_PATH


## Reads the save, and sets the volume it holds before the first note.
func _open_save() -> void:
	if OS.has_feature("web"):
		# The browser goes through every entry on each write of the save; the
		# engine's folders for compiled shaders are of no use there (project
		# setting shader_cache/enabled.web) and only slowed it (2026-12-25).
		SaveFile.drop_folder("user://shader_cache")
	if Db.ok():
		Profile.open(profile_path)
		AudioBuses.set_volume(float(SaveGame.settings_of(Profile.save)["volume"]))
		SettingsSheet.speak(Profile.save)


func _ready() -> void:
	UiTheme.install()   # every screen shares the controls' look (R21)
	UiFeel.install(get_tree())   # keys squash and pop, sheets ease in
	# The save, read here so the title shows its streak, best and home before
	# a screen has opened it.
	_open_save()
	_music = Music.new()
	add_child(_music)
	_music.play("town")
	# The web build is an installable app that plays offline (owner approval
	# 2026-11-28). Its service worker keeps the last version; a new one waits
	# for the player to tap the key on the title (2026-12-19: reloading on its
	# own threw the player out of the game the moment they reached the title).
	_update_key = Button.new()
	_update_key.text = tr("PWA_UPDATE_READY")
	_update_key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_update_key.custom_minimum_size.y = UiTheme.LEAST_KEY
	_update_key.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.SEA_GLASS))
	_update_key.add_theme_font_size_override("font_size", 20)
	_update_key.visible = false
	_update_key.pressed.connect(func() -> void: JavaScriptBridge.pwa_update())
	$Column.add_child(_update_key)
	$Column.move_child(_update_key, _promise.get_index() + 1)
	_story_key = Button.new()
	_story_key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_story_key.custom_minimum_size.y = UiTheme.LEAST_KEY
	_story_key.add_theme_font_size_override("font_size", 22)
	_story_key.pressed.connect(_open_story)
	$Column.add_child(_story_key)
	$Column.move_child(_story_key, _note.get_index() + 1)
	_keep_key = Button.new()
	_keep_key.text = tr("KEEP_KEY")
	_keep_key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_keep_key.custom_minimum_size.y = UiTheme.LEAST_KEY
	_keep_key.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.BUTTER))
	_keep_key.add_theme_font_size_override("font_size", 20)
	_keep_key.pressed.connect(func() -> void: _backup.open())
	$Column.add_child(_keep_key)
	$Column.move_child(_keep_key, _story_key.get_index() + 1)
	FreshBuild.take()
	if OS.has_feature("web"):
		JavaScriptBridge.pwa_update_available.connect(_on_pwa_update)
		_on_pwa_update()
	LostPicture.watch()
	_note.text = tr("PICTURE_LOST" if LostPicture.came_back() else "MAIN_TAGLINE")
	# What realism players complain of elsewhere is the grind and the money
	# (founder/demand_2026-12.md); Mera has neither, and says so (owner, 2026-12-11).
	_promise.text = tr("MAIN_PROMISE")
	# The engine's version is for the debug build; a player sees the game's.
	_version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.0.0")
	if OS.has_feature("mera_debug"):
		_version.text += " · Godot %s" % Engine.get_version_info().string
	_prototype.text = tr("PROTO_OPEN")
	_prototype.pressed.connect(func() -> void: get_tree().change_scene_to_file.call_deferred(WATER_PROTOTYPE))
	_prototype.visible = OS.has_feature("mera_debug")
	_fishing.pressed.connect(_start_fishing)
	_walk.pressed.connect(_start_walk)
	# Link challenges (owner, 2026-12-12: multiplayer starts with links). A
	# link's challenge is the first key; else today's water is on the dock.
	var code := ChallengeLink.code_from_page()
	if code != "":
		Game.challenge = Challenge.decode(Db.database(), code)
		if Game.challenge.is_empty():
			_note.text = tr("CHALLENGE_BAD_LINK")
		elif Challenge.same_water(Game.challenge, _today()):
			Game.challenge["daily"] = _today()["daily"]   # a friend's link to today's water
	var challenge_key := _new_key(_open_challenge)
	var invited := not Game.challenge.is_empty()
	if invited:
		challenge_key.text = tr("CHALLENGE_ACCEPT") % tr(MapModel.spot(Db.database(), Game.challenge["spot_id"])["name_key"])
	# This week on the water (CalendarEvents), over the home's waters.
	_event_key = _new_key(func() -> void: _open_fishing(Game.fishing_request(String(_event_key.get_meta("spot_id", "")))))
	_event_key.custom_minimum_size.y = UiTheme.LEAST_KEY
	_event_key.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.SKY))
	_event_key.add_theme_stylebox_override("disabled", UiTheme.chip_box())
	_event_key.add_theme_color_override("font_disabled_color", UiTheme.INK)
	_event_key.add_theme_font_size_override("font_size", 20)
	_map_button = _new_key(_open_map)      # a country, then a spot (R17)
	_almanac = _new_key(_open_almanac)     # what is biting now at a real place
	_hut = _new_key(_open_hut)             # the tank, the records, the named big fish
	_year = _new_key(_open_year)           # which fish when, with what and how deep
	_lay_out(challenge_key if invited else _fishing)
	_fill_dock(_fishing if invited else challenge_key, invited)
	_add_sheets()
	_show_newcomer_keys()
	if asks_language(Profile.save):
		_ask_language()
	else:
		_settle_home()
		_mark_arrives()
	_apply_home()


func _new_key(on_press: Callable) -> Button:
	var key := Button.new()
	key.pressed.connect(on_press)
	return key


## The title as a picture (TitleWater, 2026-12-25): the name in the open sky
## at the left, the main key at the bottom right, the others small along the
## dark sea floor.
func _lay_out(primary: Button) -> void:
	_primary = primary
	_scene = TitleScene.new()
	_scene.visible = false
	add_child(_scene)
	move_child(_scene, $Background.get_index() + 1)
	_water = TitleWater.new()
	add_child(_water)
	move_child(_water, _scene.get_index() + 1)
	var col: VBoxContainer = $Column
	col.set_anchors_preset(Control.PRESET_TOP_LEFT)
	col.offset_left = 44.0
	col.offset_top = 30.0
	col.offset_right = 620.0
	col.offset_bottom = 400.0
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 6)
	var name_room := Control.new()
	name_room.custom_minimum_size = Vector2(0, Wordmark.X + 14.0)
	name_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark = Wordmark.new()
	_mark.position = -Wordmark.MARGIN * Wordmark.X
	name_room.add_child(_mark)
	col.add_child(name_room)
	col.move_child(name_room, 0)
	for l: Label in [_note, _promise]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.add_theme_constant_override("outline_size", 10)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.move_child(_promise, _note.get_index() + 1)
	_update_key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# Top right: the home shore, to change it (Homes), and the settings.
	_corner = HBoxContainer.new()
	_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.add_theme_constant_override("separation", 8)
	add_child(_corner)
	_home_key = Instrument.dress(_new_key(func() -> void: _pick_home(func(home_id: String) -> void:
		Profile.set_home(home_id)
		_apply_home())), "map", UiTheme.SKY, false)
	_settings_button = _new_key(func() -> void: _settings.open())
	_settings_button.tooltip_text = tr("SET_BUTTON")
	var gear := Instrument.new(Instrument.Kind.GLYPH)
	gear.glyph = "settings"
	_settings_button.add_child(gear)
	for k: Button in [_home_key, _settings_button]:
		k.custom_minimum_size = Vector2.ONE * UiTheme.LEAST_KEY
		k.add_theme_font_size_override("font_size", 20)
		_corner.add_child(k)
	# The days fished in a row (Streak), once there is one: over the dock.
	_streak_chip = Label.new()
	_streak_chip.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.BUTTER))
	_streak_chip.add_theme_font_size_override("font_size", 20)
	_streak_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# Bottom right: the main key, and the week's news over it.
	_keys = VBoxContainer.new()
	_keys.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_keys.offset_left = -28.0
	_keys.offset_top = -28.0
	_keys.offset_right = -28.0
	_keys.offset_bottom = -28.0
	_keys.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.add_theme_constant_override("separation", 12)
	add_child(_keys)
	_event_key.size_flags_horizontal = Control.SIZE_SHRINK_END
	_keys.add_child(_event_key)
	if primary.get_parent() != null:
		primary.get_parent().remove_child(primary)
	_keys.add_child(primary)
	primary.theme_type_variation = UiTheme.PRIMARY
	primary.custom_minimum_size = Vector2(340, 92)
	primary.size_flags_horizontal = Control.SIZE_SHRINK_END
	primary.add_theme_font_size_override("font_size", UiTheme.fit_size(primary.text, 384.0, 30))


## What opens over the title's keys, so it comes after them.
func _add_sheets() -> void:
	_settings = SettingsSheet.of_profile()
	_settings.add_languages()
	_settings.language_chosen.connect(func(_code: String) -> void: get_tree().reload_current_scene.call_deferred())
	add_child(_settings)
	_backup = BackupSheet.new()
	_backup.replaced.connect(func() -> void: get_tree().reload_current_scene.call_deferred())
	add_child(_backup)
	var more_keys := HBoxContainer.new()
	more_keys.add_theme_constant_override("separation", 12)
	_settings.rows.add_child(more_keys)
	more_keys.add_child(_settings_key("ANGLER_KEY", func() -> void:
		var picker := AnglerPicker.new(AnglerLook.mine()["figure"])
		picker.picked.connect(func(figure: String) -> void:
			picker.queue_free()
			_wear(figure))
		add_child(picker)))
	more_keys.add_child(_settings_key("BACKUP_KEY", func() -> void: _backup.open()))
	more_keys.add_child(_settings_key("CREDITS_KEY", _open_credits))
	$Column.remove_child(_version)
	_version.add_theme_font_size_override("font_size", 20)
	_version.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	_settings.rows.add_child(_version)
	if OS.has_feature("mera_debug"):
		_add_debug_keys()


## The dock: small keys along the sea floor. second: fishing on one's own
## when a friend's link is the main key (invited), else today's water.
func _fill_dock(second: Button, invited: bool) -> void:
	_low_left = VBoxContainer.new()
	_low_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_low_left.offset_left = 28.0
	_low_left.offset_top = -16.0
	_low_left.offset_bottom = -16.0
	_low_left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_low_left.add_theme_constant_override("separation", 14)
	add_child(_low_left)
	_low_left.add_child(_streak_chip)
	_update_streak_chip()
	_dock = HBoxContainer.new()
	_dock.add_theme_constant_override("separation", 4)
	_low_left.add_child(_dock)
	for l: Array in [
			[second, "DOCK_FISH" if invited else "DOCK_TODAY", "hook" if invited else "cup", UiTheme.BUTTER],
			[_almanac, "DOCK_NOW", "fish", UiTheme.SEA_GLASS],
			[_map_button, "MAIN_MAP", "map", UiTheme.SKY],
			[_walk, "DOCK_WALK", "walk", UiTheme.MIST],
			[_hut, "DOCK_HUT", "hut", UiTheme.CORAL],
			[_year, "DOCK_YEAR", "year", UiTheme.LILAC]]:
		var key: Button = l[0]
		if key.get_parent() != null:
			key.get_parent().remove_child(key)
		key.text = tr(l[1])
		_dock.add_child(Instrument.dock(key, l[2], l[3]))
	_new_today = Panel.new()
	var dot := StyleBoxFlat.new()
	dot.bg_color = UiTheme.APRICOT
	dot.border_color = UiTheme.PEARL
	dot.set_border_width_all(3)
	dot.set_corner_radius_all(11)
	_new_today.add_theme_stylebox_override("panel", dot)
	_new_today.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_today.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_new_today.offset_left = UiTheme.DOCK_DISC * 0.5 - 20.0
	_new_today.offset_right = UiTheme.DOCK_DISC * 0.5 + 2.0
	_new_today.offset_top = 4.0
	_new_today.offset_bottom = 26.0
	second.add_child(_new_today)
	_new_today.visible = not invited and SaveGame.daily_best(Profile.save, String(_today()["daily"])).is_empty()


## The name is written once, the first time the game shows its title.
static var _mark_written := false


func _mark_arrives() -> void:
	if _mark_written or ViewFeel.asked_for_calm():
		return
	_mark_written = true
	_mark.draw_in()


## A key at the foot of the title's settings: it closes them and opens
## something else.
func _settings_key(words: String, open: Callable) -> Button:
	var key := Button.new()
	key.text = tr(words)
	key.custom_minimum_size.y = 72
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.add_theme_font_size_override("font_size", 22)
	key.pressed.connect(func() -> void:
		_settings.visible = false
		open.call())
	return key


## Debug build only: one key steps the picture through every hour and
## weather, one shows the opening again.
func _add_debug_keys() -> void:
	_debug_keys = GridContainer.new()
	_debug_keys.columns = 2
	_debug_keys.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_debug_keys.offset_left = 28.0
	_debug_keys.offset_top = -184.0
	_debug_keys.offset_bottom = -184.0
	_debug_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_debug_keys)
	$Column.remove_child(_prototype)
	_prototype.custom_minimum_size = Vector2.ZERO
	_prototype.add_theme_font_size_override("font_size", 20)
	_debug_keys.add_child(_prototype)
	var opening := Button.new()
	opening.text = "Debug: opening"
	opening.add_theme_font_size_override("font_size", 20)
	opening.pressed.connect(func() -> void: _play_intro(_home(), func() -> void: _show_title(true)))
	var key := Button.new()
	key.text = "Debug: sky"
	key.add_theme_font_size_override("font_size", 20)
	_debug_keys.add_child(key)
	_debug_keys.add_child(opening)
	var ending := Button.new()
	ending.text = "Debug: ending"
	ending.add_theme_font_size_override("font_size", 20)
	ending.pressed.connect(func() -> void:   # a made-up save: the player's own is left alone
		var made := Profile.save.duplicate(true)
		for l: Dictionary in Db.legends():
			if not Legends.is_caught(made, l["id"]):
				Legends.land(made, l, 4.0, "2026-12-24")
		_play_ending(_home(), made))
	_debug_keys.add_child(ending)
	var keep := Button.new()
	keep.text = "Debug: iPhone"
	keep.add_theme_font_size_override("font_size", 20)
	keep.pressed.connect(func() -> void:
		HomeScreen.pretend = not HomeScreen.pretend
		_show_keep_key()
		_keep_key.visible = HomeScreen.pretend)   # with no fish in the log too
	_debug_keys.add_child(keep)
	var language := Button.new()
	language.text = "Debug: language"
	language.add_theme_font_size_override("font_size", 20)
	language.pressed.connect(_ask_language)
	_debug_keys.add_child(language)
	# Both builds look alike and an installed app may keep this one open, so
	# the way into the real game stands on the title (owner, 2026-12-25).
	var real := Button.new()
	real.text = tr("DBG_RELEASE")
	real.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	real.custom_minimum_size.y = UiTheme.LEAST_KEY
	real.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.CORAL))
	real.add_theme_font_size_override("font_size", 22)
	real.pressed.connect(func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.location.href = '%s'" % release_page(str(JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)))))
	$Column.add_child(real)
	$Column.move_child(real, _note.get_index() + 1)
	var state := {"i": 0}
	key.pressed.connect(func() -> void:
		var slots: Array = TitleScene.SLOTS.keys()
		var kinds: Array = WaterView.SKIES.keys()
		var i: int = state["i"]
		state["i"] = i + 1
		_water.set_sky(slots[i % slots.size()], kinds[(i / slots.size()) % kinds.size()])
		_fish_of_now(_water.slot, _water.weather)
		_ink_for_sky())


## The real game's page, from the debug build's own in the folder under it.
static func release_page(page: String) -> String:
	return page.get_slice("?", 0).get_slice("#", 0).get_base_dir().trim_suffix("/debug").trim_suffix("/") + "/"


## The home shore's sky as it is there now: the hour and the weather
## (WorldClock), as the game itself would show it.
static func sky_now(spot_id: String) -> Dictionary:
	return Profile.clock_at(Db.record("spot", spot_id))


## scene: a TitleScene or the TitleWater.
static func show_sky(scene: Control, spot_id: String) -> void:
	var now := sky_now(spot_id)
	scene.call(&"set_sky", String(now["slot"]), String(now.get("weather", "clear")), clampf(float(now.get("wind_ms", 3.0)) / 14.0, 0.1, 1.0))


## The fish of the home water at this hour, in the title's picture.
func _fish_of_now(slot: String, weather: String) -> void:
	var spot := Db.record("spot", String(_home()["spot_id"]))
	var month: int = Time.get_date_dict_from_system()["month"]
	_water.set_life(Almanac.today(Db.database(), Db.constants(), spot, month, slot, weather)["species"])


## The words that stand on the picture itself: ink over a light sky, pearl
## over a dark one, each with a soft edge of the other.
func _ink_for_sky() -> void:
	var dark := _water.is_dark()
	var ink := UiTheme.PEARL if dark else UiTheme.INK
	var edge := Color(UiTheme.INK, 0.5) if dark else Color(UiTheme.PEARL, 0.75)
	_mark.set_ink(ink, Color(edge, 0.5))
	for l: Label in [_note, _promise]:
		l.add_theme_color_override("font_color", ink)
		l.add_theme_color_override("font_outline_color", edge)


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
	map.spot_chosen.connect(func(spot_id: String) -> void: _go_to_spot(spot_id, map))
	_show_title(false)
	add_child(map)


func _go_to_spot(spot_id: String, leaving: Control) -> void:
	if FileAccess.file_exists("res://data/areas/%s.json" % spot_id):
		_enter_street(spot_id, leaving)
	else:
		_open_fishing(Game.fishing_request(spot_id), null, leaving)


## The guide, over the title, where "Fish here" goes to the place as the map
## does, or over a street, about the water there.
func _open_almanac(world: WorldScreen = null) -> void:
	var screen := AlmanacScreen.new()
	screen.save = Profile.save
	if world != null:
		screen.spot_index = Db.database()["spot"].find(Db.record("spot", world.area.spot_id))
		screen.read_clock()
		screen.look_only()
		world.pause()
	else:
		_show_title(false)
	screen.closed.connect(func() -> void:
		screen.queue_free()
		if world != null:
			world.wake()
		else:
			_show_title(true))
	screen.spot_chosen.connect(func(spot_id: String) -> void: _go_to_spot(spot_id, screen))
	add_child(screen)


## The angler's year over the title: twelve months, and the boat for each.
func _open_year() -> void:
	_show_title(false)
	var year := YearScreen.new()
	year.closed.connect(func() -> void:
		year.queue_free()
		_show_title(true))
	year.lesson_chosen.connect(func(month: int) -> void: _open_lesson(month, year))
	add_child(year)


func _open_lesson(month: int, year: Control) -> BoatScreen:
	var lesson := YearLessons.of_month(Db.year(), month)
	var boat := BoatScreen.new(lesson, "day", hash([month, Time.get_ticks_msec()]))
	boat.closed.connect(func() -> void:
		boat.queue_free()
		_open_year())
	boat.spot_chosen.connect(func(spot_id: String) -> void:
		_go_to_spot(spot_id, boat))
	boat.guide_requested.connect(func() -> void: _open_lesson_guide(boat))
	year.queue_free()
	add_child(boat)
	return boat


## The guide during a lesson, at its place and month.
func _open_lesson_guide(boat: BoatScreen) -> void:
	var screen := AlmanacScreen.new()
	screen.save = Profile.save
	screen.spot_index = Db.database()["spot"].find(boat.water.spot)
	screen.look_only()
	boat.pause(true)
	screen.closed.connect(func() -> void:
		screen.queue_free()
		boat.pause(false))
	add_child(screen)
	screen.go_to(int(boat.lesson["month"]), boat.water.slot)


## The angler's hut, over the title or over the street before its door. The
## room is made a part a frame behind the loading view (owner, 2026-12-25: it
## froze the picture for seconds).
func _open_hut(world: WorldScreen = null) -> HutScreen:
	var home := Homes.chosen(Profile.save, Db.constants())
	var still := await _still(get_viewport_rect().size * 0.5)
	if world != null:
		world.pause()
	else:
		_show_title(false)
	var view := await _passage(String(home["spot_id"]), "", {}, still, true)
	var hut := HutScreen.new(true)
	hut.species = Regulations.species_at(Db.database(), String(Db.record("spot", home["spot_id"]).get("jurisdiction", "")))
	hut.closed.connect(func() -> void:
		hut.queue_free()
		if world != null:
			world.wake()
		else:
			_show_title(true))
	add_child(hut)
	var sharp := get_viewport().scaling_3d_scale
	get_viewport().scaling_3d_scale = 0.25   # what is drawn behind the view only has to be compiled
	await view.run(hut.build_steps(), 0.05, 0.5)
	hut.set_sky(sky_now(String(home["spot_id"])), String(home["look"]))
	await view.run(hut.unveil_steps(), 0.5, 0.95)
	get_viewport().scaling_3d_scale = sharp
	hut.begin()
	for i in 2:
		await get_tree().process_frame
	await view.leave()
	return hut


## The top-down world opens over the title. Its fishing markers open the
## fishing view over it (architecture.md 3); Back returns to the title.
func _open_world(area_id: String = "galata_bridge", arrive_way: String = "") -> WorldScreen:
	var world := WorldScreen.new()
	world.area_id = area_id
	world.arrive_way = arrive_way
	world.fish_requested.connect(func(request: Dictionary) -> void: _open_fishing(request, world))
	world.way_taken.connect(func(to_area: String, arrive: String) -> void: _take_way(world, to_area, arrive))
	world.hut_requested.connect(_open_hut.bind(world))
	world.guide_requested.connect(_open_almanac.bind(world))
	world.closed.connect(func() -> void:
		world.queue_free()
		_show_title(true))
	_show_title(false)
	add_child(world)
	return world


## The water of the place ahead over everything, while it is made
## (PassageView). still: the view that is left, which melts into it. hut: on
## the way into the hut there, not to the water.
func _passage(spot_id: String, position_id: String, conditions: Dictionary, still: TextureRect, hut := false) -> PassageView:
	var view := PassageView.new()
	add_child(view)
	var spot: Dictionary = Db.record("spot", spot_id)
	if conditions.is_empty():
		conditions = Profile.clock_at(spot)
	view.show_place(spot, position_id, conditions)
	if hut:
		view.show_hut(Profile.save, Profile.level())
	await get_tree().process_frame
	_melt(still, 1.0 if ViewFeel.asked_for_calm() else 1.45, 0.35)
	await get_tree().create_timer(0.36).timeout
	return view


## A street opens behind the passage view. from: the screen that chose it.
func _enter_street(area_id: String, from: Node, arrive_way: String = "") -> WorldScreen:
	var spot_id := String(WorldArea.load_area(area_id, Db.database())["area"].spot_id)
	var still := await _still(get_viewport_rect().size * 0.5)
	if from != null:
		from.queue_free()
	var view := await _passage(spot_id, "", {}, still)
	var made: Array[WorldScreen] = []
	var steps: Array[Callable] = [func() -> void: made.append(_open_world(area_id, arrive_way))]
	await view.run(steps, 0.35, 0.75)
	await get_tree().process_frame   # its first frame is a long one
	view.leave()
	return made[0]


## A way leads on to another area (2026-12-19), with the player at the way
## they came out by.
func _take_way(from: WorldScreen, to_area: String, arrive: String) -> void:
	var world := await _enter_street(to_area, from, arrive)
	var toast := tr(Db.record("spot", world.area.spot_id)["name_key"])
	var trip := WorldScreen.trip_text(int(world.area.way(arrive).get("minutes", 0)))
	if trip != "":
		toast = tr("WORLD_ARRIVED") % [toast, trip]
	world.show_toast(toast, 4.0)


## Fishing mode opens over whoever called; the result comes back (to the
## world when it called, else to the title). leaving: a screen that chose the
## place and goes away.
func _open_fishing(request: Dictionary, world: WorldScreen = null, leaving: Control = null) -> void:
	# One trip, not two games (2026-12-13): a still of this view moves in on the
	# angler and melts into the water seen from the side (PassageView,
	# 2026-12-24), which stays while the 3D view is made behind it a step a
	# frame; then the camera comes down to the angler (Arrival).
	var focus := world.player_on_screen() if world != null else _water.angler_on_screen()
	if leaving != null:
		focus = get_viewport_rect().size * 0.5
	if world != null:
		world.pause_hud()
	else:
		_show_words(false)
	var still := await _still(focus)
	if leaving != null:
		leaving.queue_free()
	var calm := ViewFeel.asked_for_calm()
	if not calm:
		var lean := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		lean.tween_property(still, "scale", Vector2.ONE * 1.18, 0.28)
		await lean.finished
	var screen: FishingScreen = (load(FISHING_SCREEN) as PackedScene).instantiate()
	screen.request = request
	screen.in_steps = true
	# The level and experience as the trip begins: the trip saves some of its
	# experience on the way, and the level-up is paid when it ends.
	var level_from := Profile.level()
	var parts_from := Profile.level_parts()
	var newcomer := Profile.newcomer()
	screen.finished.connect(func(result: Dictionary) -> void:
		var last := await _still(get_viewport_rect().size * Vector2(0.5, 0.6))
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
		elif newcomer and not Profile.newcomer() and String(request["spot_id"]) == String(_home()["spot_id"]) and (request.get("challenge", {}) as Dictionary).is_empty():
			# The first fish is taken to the street, where everyone wants to see it.
			_melt(last, 1.0, 0.45)
			(await _enter_street(String(_home()["area_id"]), null)).resume(result, earned, up)
			return
		else:
			_show_title(true)
			_note.text = tr("TRIP_SUMMARY") % [int(result["casts"]), (result["catches"] as Array).size()] + "\n" + Plural.text("BAG_SUMMARY", Inventory.fish_count(Profile.save))
			for entry: Dictionary in up["quests"]:
				_note.text += "\n" + TalkPanel.done_text(entry)
			if (up["day"] as Dictionary).get("new_day", false):
				_note.text += "\n" + WorldScreen.day_text(up["day"])
		_melt(last, 1.0 if ViewFeel.asked_for_calm() else 1.12, 0.45), CONNECT_ONE_SHOT)
	if world != null:
		world.pause()
	else:
		_show_title(false)
	_music.play("water")
	var view := await _passage(String(request["spot_id"]), String(request.get("position_id", "")), request.get("conditions", {}), still)
	add_child(screen)
	get_viewport().scaling_3d_scale = 0.25   # what is drawn behind the view only has to be compiled
	await view.run(screen.build_steps(), 0.05, 0.4)
	await view.run(screen.unveil_steps(), 0.4, 0.95)
	screen.arrive()   # the figure, the true size and the shadows are drawn once behind the view too
	for i in 3:
		await get_tree().process_frame
	screen.begin()
	view.leave()


## The view as it is now, held over everything while what is under it changes.
## focus: the point it will grow from.
func _still(focus: Vector2) -> TextureRect:
	await RenderingServer.frame_post_draw
	var layer := CanvasLayer.new()
	layer.layer = 90              # over the world's own layers, under the turn-your-phone guard
	add_child(layer)
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.pivot_offset = focus
	return rect


## Lets a still go: it grows to a scale and fades over a time.
func _melt(still: TextureRect, to: float, time: float) -> void:
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween().set_parallel()
	t.tween_property(still, "modulate:a", 0.0, time)
	t.tween_property(still, "scale", Vector2.ONE * to, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.chain().tween_callback(still.get_parent().queue_free)


## A newer version of the web app is waiting: the title offers it.
func _on_pwa_update() -> void:
	_update_key.visible = JavaScriptBridge.pwa_needs_update()


## The title's words and keys, without its picture.
func _show_words(on: bool) -> void:
	if on:
		_update_streak_chip()
	for c: Control in [$Column, _keys, _low_left, _corner]:
		if c != null:
			c.visible = on
	_settings.visible = false
	_backup.visible = false
	if _debug_keys != null:
		_debug_keys.visible = on
	if on:
		_show_story_key(not (Profile.save.get("log", {}) as Dictionary).is_empty())


## The title's column and background are canvas items and would cover a 3D scene.
func _show_title(on: bool) -> void:
	_show_words(on)
	$Background.visible = on
	_water.visible = on
	_scene.visible = false
	if on:
		_scene.nearer = 1.0   # the opening may have come closer
		_music.play("town")
		_show_newcomer_keys()
		_apply_home()   # the hour has moved on
		_new_today.visible = _new_today.get_parent() != _fishing and SaveGame.daily_best(Profile.save, String(_today()["daily"])).is_empty()
	if on and OS.has_feature("web"):
		_on_pwa_update()


## The shore from near in place of the water's edge, as the home has it now:
## the opening and the ending move over it.
func _show_shore() -> TitleScene:
	_show_words(false)
	show_sky(_scene, String(_home()["spot_id"]))
	_scene.visible = true
	_water.visible = false
	return _scene


## Before the first fish the title offers fishing, today's water, the walk
## and the year; the map and the rest come in once a fish is in the log
## (2026-12-12: fewer choices for a newcomer).
func _show_newcomer_keys() -> void:
	var newcomer := Profile.newcomer()
	_map_button.visible = not newcomer
	_almanac.visible = not newcomer
	_hut.visible = not newcomer
	_show_story_key(not newcomer)
	_show_keep_key()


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
	var home := _home()
	var go := func() -> void: _open_fishing(Game.fishing_request(String(home["spot_id"])))
	if needs_intro(Profile.save, _intro_seen):
		_intro_seen = true
		_play_intro(home, go)
	else:
		go.call()


func _start_walk() -> void:
	_enter_street(String(_home()["area_id"]), null)


## Whether this is a first launch, which asks for the language and nothing
## else (owner, 2026-12-25). Who has fished in the phone's language goes on.
static func asks_language(save: Dictionary) -> bool:
	return SaveGame.settings_of(save)["language"] == "" and (save.get("log", {}) as Dictionary).is_empty()


## The question over the title's picture, its words and keys away till then.
func _ask_language() -> void:
	_show_words(false)
	$Column.visible = true
	for c: Control in $Column.get_children():
		c.visible = c == _mark.get_parent()   # only the game's name
	var picker := LanguagePicker.new()
	picker.picked.connect(func(code: String) -> void:
		SaveGame.set_setting(Profile.save, "language", code)
		Profile.flush()
		get_tree().reload_current_scene.call_deferred())
	add_child(picker)


## A newcomer starts on the shore their language suggests (Homes); the
## corner key changes it.
func _settle_home() -> void:
	var k := Db.constants()
	if Homes.needs_choice(Profile.save, k):
		Profile.set_home(Homes.suggested(k, TranslationServer.get_locale().get_slice("_", 0)))


func _wear(figure: String) -> void:
	SaveGame.set_setting(Profile.save, "angler", figure)
	Profile.flush()


## The home shore, or until one is settled the one the phone's language suggests.
func _home() -> Dictionary:
	var k := Db.constants()
	if Homes.needs_choice(Profile.save, k):
		return Homes.of(k, Homes.suggested(k, TranslationServer.get_locale().get_slice("_", 0)))
	return Homes.chosen(Profile.save, k)


## The title as the home shore shows it (Homes): the primary key, the walk,
## the skyline, this week's news there and the corner key to change it.
func _apply_home() -> void:
	var k := Db.constants()
	var home := _home()
	if _primary == _fishing:
		_fishing.text = tr(String(home["fish_key"]))
		_fishing.add_theme_font_size_override("font_size", UiTheme.fit_size(_fishing.text, 384.0, 30))
	_scene.look = String(home["look"])
	_water.look = String(home["look"])
	show_sky(_water, String(home["spot_id"]))
	_fish_of_now(_water.slot, _water.weather)
	_ink_for_sky()
	_home_key.text = tr(String(home["name_key"]))
	var events := CalendarEvents.current(Db.database(), k, home["events"], Time.get_date_dict_from_system())
	_event_key.visible = not events.is_empty() and not Profile.newcomer()   # not before they can fish
	if events.is_empty():
		return
	var e: Dictionary = events[0]
	_event_key.disabled = String(e["kind"]) == "closed"
	_say_news(event_text(e) + ("" if _event_key.disabled else "  ›"))   # it goes there
	_event_key.set_meta("spot_id", String(e["spot_id"]))


## The week's news on its key: long news takes two lines, not more width, and
## breaks before its last part.
func _say_news(words: String) -> void:
	var wide := _news_width(words)
	if wide > NEWS_WIDE and words.contains(" · "):
		var at := words.rfind(" · ")
		words = words.left(at) + "\n" + words.substr(at + 3)
		wide = maxf(_news_width(words.get_slice("\n", 0)), _news_width(words.get_slice("\n", 1)))
	_event_key.text = words
	_event_key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide > NEWS_WIDE else TextServer.AUTOWRAP_OFF
	_event_key.custom_minimum_size = Vector2(minf(wide, NEWS_WIDE), 68.0 if words.contains("\n") or wide > NEWS_WIDE else UiTheme.LEAST_KEY)


func _news_width(line: String) -> float:
	return ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 34.0


## Another home shore: a card per home with its skyline, the current one
## first and primary, and a line on what opens by travelling.
func _pick_home(then: Callable) -> void:
	var k := Db.constants()
	var first := String(_home()["id"])
	var shade := ColorRect.new()
	shade.color = UiTheme.SHADE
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
	head.text = tr("HOME_PICK_CHANGE")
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
	more.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	more.add_theme_font_size_override("font_size", 20)
	box.add_child(more)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.25)


## One home on the picker: its skyline, its name and a line about it.
func _home_card(home: Dictionary, suggested: bool, chosen: Callable) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(400, 320)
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
	show_sky(view, String(home["spot_id"]))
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
	blurb.add_theme_font_size_override("font_size", 20)
	box.add_child(blurb)
	for l: Label in [place, blurb]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


## The opening over the title's picture (OpeningView); Skip or the last page
## goes to the rail.
func _play_intro(home: Dictionary, then: Callable) -> void:
	var opening := OpeningView.new(home, _show_shore())
	add_child(opening)
	opening.ended.connect(func() -> void:
		opening.queue_free()
		then.call())
	opening.show_page(0)


## Shown once there is a save worth keeping.
func _show_keep_key() -> void:
	_keep_key.visible = HomeScreen.missing() and not (Profile.save.get("log", {}) as Dictionary).is_empty()


## The old hand's three things (Story) under the name: how many are done, or
## that they wait to be told of it.
func _show_story_key(on: bool) -> void:
	_story_key.visible = on
	if not on:
		return
	var k := Db.constants()
	var story: Dictionary = Story.home_of(Profile.save, k)["story"]
	var waits := Story.is_ready(Profile.save, k) and not Story.is_told(Profile.save)
	_story_key.text = tr(story["wait"]) if waits else "%s · %d / 3" % [tr(story["key"]), 3 if Story.is_told(Profile.save) else Story.done_count(Profile.save, k)]
	_story_key.add_theme_stylebox_override("normal", UiTheme.chip_box(UiTheme.APRICOT if waits else UiTheme.PEARL))


func _open_story() -> void:
	if Story.is_ready(Profile.save, Db.constants()) or Story.is_told(Profile.save):
		_play_ending(Story.home_of(Profile.save, Db.constants()), Profile.save)
		return
	_show_words(false)
	var road := RoadCard.new(_home(), Profile.save)
	road.closed.connect(func() -> void:
		road.queue_free()
		_show_title(true))
	var ways := {"year": _open_year, "shores": _open_map, "own": _start_walk}
	road.go.connect(func(step: String) -> void:
		road.queue_free()
		(ways[step] as Callable).call())
	add_child(road)


## The end (EndingView) at dawn; the first time it is kept, and the thanks
## follow. save: the game's own, or one made up to look at it (debug).
func _play_ending(home: Dictionary, save: Dictionary) -> void:
	_show_shore().set_sky("dawn", "clear")
	var ending := EndingView.new(home, _scene, save)
	add_child(ending)
	ending.ended.connect(func() -> void:
		ending.queue_free()
		var first := is_same(save, Profile.save) and not Story.is_told(save)
		if first:
			Profile.tell_story()
		_show_title(true)
		if first:
			_open_credits())
	ending.show_page(0)


## Who made the music, sounds and textures (docs/reference_docs.md).
func credits_text() -> String:
	var lines: Array[String] = []
	for c: Array in CREDITS:
		lines.append(tr(c[0]) % c[1])
	return "\n\n".join(lines)


## The licence texts the game has to carry: what CC BY asks for, the
## engine's, and those of the libraries and fonts it is built from.
func licence_text() -> String:
	var parts: Array[String] = [ATTRIBUTIONS, "Godot Engine\n\n" + Engine.get_license_text()]
	for c: Dictionary in Engine.get_copyright_info():
		var lines: Array[String] = [String(c["name"])]
		for p: Dictionary in c["parts"]:
			for owner_line: String in p["copyright"]:
				lines.append("© " + owner_line)
			lines.append(String(p["license"]))
		parts.append("\n".join(lines))
	var full := Engine.get_license_info()
	for id: String in full:
		parts.append(id + "\n\n" + String(full[id]))
	return "\n\n".join(parts)


func _open_licences() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := Label.new()
	head.text = tr("CREDITS_LICENCES")
	head.add_theme_font_size_override("font_size", 30)
	box.add_child(UiTheme.header(head, panel.queue_free))
	var text := RichTextLabel.new()
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 20)
	text.add_theme_color_override("default_color", UiTheme.INK)
	text.text = licence_text()
	box.add_child(text)
	add_child(panel)


func _open_credits() -> void:
	add_child(credits_card())


func credits_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(1080, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := Label.new()
	head.text = tr("CREDITS_TITLE")
	head.add_theme_font_size_override("font_size", 30)
	box.add_child(UiTheme.header(head, panel.queue_free))
	var body := Label.new()
	body.text = credits_text()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 1040.0
	body.add_theme_font_size_override("font_size", 20)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1064, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(body)
	box.add_child(scroll)
	var licences := Button.new()
	licences.text = tr("CREDITS_LICENCES")
	licences.custom_minimum_size.y = UiTheme.LEAST_KEY
	licences.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	licences.add_theme_font_size_override("font_size", 20)
	licences.pressed.connect(_open_licences)
	var privacy := licences.duplicate(0) as Button
	privacy.text = tr("PRIVACY_KEY")
	privacy.pressed.connect(func() -> void: add_child(privacy_card()))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(licences)
	row.add_child(privacy)
	box.add_child(row)
	return panel


## What the game keeps and who sees what, in plain words. The full notice
## (docs/legal/) waits for the owner's name and address and a lawyer.
func privacy_text() -> String:
	return "\n\n".join([tr("PRIVACY_ASKS"), tr("PRIVACY_SAVE"), tr("PRIVACY_SITE"), tr("PRIVACY_ERASE")])


func privacy_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := Label.new()
	head.text = tr("PRIVACY_KEY")
	head.add_theme_font_size_override("font_size", 30)
	box.add_child(UiTheme.header(head, panel.queue_free))
	var body := Label.new()
	body.text = privacy_text()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 860.0
	body.add_theme_font_size_override("font_size", 22)
	box.add_child(body)
	return panel
