class_name WorldScreen
extends Node2D
## The top-down world (architecture.md 4): one area (the Galata Bridge by
## default, or another place's from game/data/areas), a
## player walking with the stick under the left thumb, and the fishing
## markers on the rails. At a marker the action button fishes: the screen
## emits fish_requested with a FishingRequest and the owner (main.gd) opens
## the fishing view; resume() takes the result back. A view over WorldWalk,
## WorldArea, NpcRoster and Crowd: it holds no rules. Pixel art in a
## three-quarter view (owner, 2026-11-18: Stardew Valley style), drawn by
## WorldPainter and PixelArt.

signal fish_requested(request: Dictionary)
signal closed
## The door of the player's own hut (HutScreen).
signal hut_requested
signal guide_requested
## The player took a way on to another area: main.gd opens it, with the
## player at its way `arrive` (2026-12-19).
signal way_taken(to_area: String, arrive: String)

const DEBUG_MENU := "res://debug/world_debug.gd"
const STICK_RADIUS := 110.0
## The camera is close, as in Stardew Valley: three screen pixels per art
## pixel, about 27 m across at 1280 px.
const CAMERA_ZOOM := 2.0   ## 2026-12-13: wider, so the water is in view from the plazas
## Slot tint over the whole world: the same conditions that light the sea.
const TINT := {
	"dawn": Color(1.0, 0.91, 0.89), "day": Color(1.0, 1.0, 1.0),
	"evening": Color(1.0, 0.86, 0.76), "night": Color(0.47, 0.54, 0.80),
}
## Where the shadow of a metre of height falls, in metres (night has none).
const SUN := {"dawn": Vector2(-1.1, 0.42), "day": Vector2(0.45, 0.30), "evening": Vector2(1.2, 0.40), "night": Vector2.ZERO}
## The air (world_air.gdshader): cloud shadows, the rim, the sun's colour with
## its strength, and the side it comes from.
const AIR := {
	"dawn": [0.10, 0.16, Color(1.0, 0.72, 0.66, 0.22), 1.0], "day": [0.17, 0.10, Color(1.0, 0.95, 0.80, 0.09), -1.0],
	"evening": [0.10, 0.20, Color(1.0, 0.60, 0.34, 0.28), -1.0], "night": [0.0, 0.34, Color(0.5, 0.6, 1.0, 0.06), 1.0],
}
## The water: deep, shallow, glint, and how strong its net of light is.
const WATER := {
	"dawn": [Color(0.16, 0.36, 0.54), Color(0.60, 0.68, 0.76), Color(1.0, 0.90, 0.86), 0.8], "day": [Color(0.10, 0.36, 0.54), Color(0.34, 0.70, 0.76), Color(0.86, 0.97, 1.0), 1.0],
	"evening": [Color(0.13, 0.31, 0.52), Color(0.44, 0.56, 0.74), Color(1.0, 0.84, 0.60), 0.6], "night": [Color(0.10, 0.21, 0.42), Color(0.26, 0.42, 0.62), Color(0.80, 0.90, 1.0), 0.45],
}

## Water of another colour (a spot's sea_look): [deep, shallow] in place of WATER's.
const WATER_LOOKS := {
	"tropical": {
		"dawn": [Color(0.18, 0.50, 0.62), Color(0.62, 0.80, 0.80)], "day": [Color(0.08, 0.52, 0.66), Color(0.42, 0.85, 0.82)],
		"evening": [Color(0.14, 0.42, 0.56), Color(0.48, 0.72, 0.74)], "night": [Color(0.09, 0.26, 0.44), Color(0.25, 0.50, 0.62)],
	},
}

## How each weather (Weather.KINDS) changes the street, a design fill: a tint
## over the slot's, how much of the sun is left, how fast clouds go over, the
## rain and the fog.
const SKIES := {
	"clear": [Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.0],
	"cloud": [Color(0.90, 0.93, 0.98), 0.25, 1.2, 0.0, 0.0],
	"rain": [Color(0.76, 0.83, 0.93), 0.0, 1.5, 1.0, 0.0],
	"fog": [Color(0.88, 0.92, 0.96), 0.0, 0.4, 0.0, 1.0],
	"gale": [Color(0.90, 0.92, 0.96), 0.7, 7.0, 0.0, 0.0],
}

## Which area to open (game/data/areas/<id>.json); set before setup().
var area_id := "galata_bridge"
## The way of this area the player comes in by (set before setup()); empty: the start point.
var arrive_way := ""
var area: WorldArea
var walk: WorldWalk
var conditions := {}
## Where the save is read from; tests set "" to keep it in memory.
var profile_path := SaveFile.DEFAULT_PATH

var _cam: Camera2D
var _hud: CanvasLayer
var _pad: Control
var _knob: Panel
var _action: Button
var _prompt: Label
var _guide: Control      ## arrow to the closest fishing place
var _guide_label: Label
var _toast: Label
var _toast_s := 0.0
var _level_card: PanelContainer   ## a level just reached; the toast waits behind it
var _shop: ShopPanel
var _talk: TalkPanel
var _bag: BagPanel
var _album: AlbumPanel
var _guide_key: Button
var _fanfare: AudioStreamPlayer
var _journal: Label
var _next_goal: Label
var _rank_label: Label
var _rank_bar: ProgressBar
var _goal_bar: ProgressBar
var _unlock_label: Label
var _quests: Array = []
var _marks: Dictionary = {}   ## person id -> "offer", "ready" or "" (Quests.mark)
var _wallet: Label
var _stick := Vector2.ZERO
var _touching := false
var _time := 0.0
var _moving := false
var life: StreetLife                ## the animals, and prints on the sand
var finds: Array[Dictionary] = []   ## what the sea left today (ShoreFinds)
var _audio: WorldAudio
## The conditions follow Game's clock at this place (not fixed by a test).
var _clock_driven := false
var _clock_applied := {}   ## the clock's slot and hour last applied
var _clock_now := {}       ## the clock's last reading, for the time shown
var _clock_check_s := 0.0
var _clock: Button         ## the time and slot, top right; opens the wait panel
var _wait: WaitPanel
var _settings: SettingsSheet
var _settings_key: Button


func _ready() -> void:
	setup()


## Loads the area and builds the controls. conditions: set before for a fixed
## set (tests, the debug menu); empty follows the clock at the area's place.
func setup() -> void:
	var loaded := WorldArea.load_area(area_id, Db.database())
	if not loaded["ok"]:
		push_error("World area failed to load: %s" % str(loaded["errors"]))
		return
	area = loaded["area"]
	Profile.open(profile_path)
	walk = WorldWalk.new(area, Db.constants())
	var came_by := area.way(arrive_way)
	if not came_by.is_empty():
		walk.teleport(came_by["pos"])
	if conditions.is_empty():
		conditions = clock_conditions()
		_clock_driven = true
		_clock_applied = conditions.duplicate()
		_clock_now = _clock_applied
	_build_art()
	var roster := NpcRoster.load_roster(area)
	if not roster["ok"]:
		push_error("NPC roster failed to load: %s" % str(roster["errors"]))
	for n: Dictionary in roster["npcs"]:
		var rec := n.duplicate()
		var c: Array = n["jacket"]
		rec["jacket_color"] = Color(c[0], c[1], c[2])
		# The figure they wear at the rail, from the same colour.
		rec["frames"] = PixelArt.figure(rec["figure"] if rec["figure"] != "" else Stage3D.FIGURES[Stage3D.figure_for(rec["jacket_color"])])
		_npcs.append(rec)
	var q := Quests.load_quests(roster["all"], Db.database(), Db.shop())
	if not q["ok"]:
		push_error("Quests failed to load: %s" % str(q["errors"]))
	var here := {}
	for n: Dictionary in roster["npcs"]:
		here[n["id"]] = true
	_quests = (q["quests"] as Array).filter(func(quest: Dictionary) -> bool: return here.has(quest["giver"]))
	finds = ShoreFinds.today(area, Time.get_date_dict_from_system(), Db.constants())
	apply_conditions()
	settle_npcs()
	_cam = Camera2D.new()
	_cam.limit_left = 0
	_cam.limit_top = int(-BACKDROP_M * area.px_per_m)
	_cam.limit_right = int(area.size_m.x * area.px_per_m)
	_cam.limit_bottom = int(area.size_m.y * area.px_per_m)
	_cam.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	_cam.position_smoothing_enabled = true
	_cam.position_smoothing_speed = 8.0
	_cam.position = camera_target() * area.px_per_m
	add_child(_cam)
	if _cam.is_inside_tree():
		_cam.make_current()
	_audio = WorldAudio.new()
	add_child(_audio)
	_build_hud()
	_build_debug()


## Relights the world for the conditions' time of day: a canvas tint, the
## lamps after dark, and the passers-by of the slot.
func apply_conditions() -> void:
	_apply_art_light()
	_replan_npcs()
	_set_things()


## The conditions at this place by Game's clock (WorldClock).
func clock_conditions() -> Dictionary:
	return Profile.clock_at(Db.record("spot", area.spot_id))


## Time moved on (it passes as it does outside, or the player waited): when
## the clock's slot or hour changed, the conditions follow and the world
## relights, and a new time of day is told in a toast.
func follow_clock() -> void:
	if not _clock_driven:
		return
	_clock_now = clock_conditions()
	if _clock_now["slot"] == _clock_applied.get("slot") and _clock_now["hour"] == _clock_applied.get("hour"):
		return
	var new_slot: bool = _clock_now["slot"] != _clock_applied.get("slot")
	var new_weather: bool = _clock_now["weather"] != _clock_applied.get("weather", "clear")
	_clock_applied = _clock_now
	conditions.merge(_clock_now, true)
	apply_conditions()
	if new_weather:
		show_toast(WaitPanel.weather_text(String(_clock_now["weather"]), climate()), 5.0)
	elif new_slot:
		show_toast(tr("CLOCK_NOW_%s" % String(_clock_now["slot"]).to_upper()), 3.0)
	if new_slot:
		if _wait.visible:
			open_wait()   # its keys were for the time of day that has just begun


## Waits at the water until the slot next begins here (PRD F3: the player
## picks the time of day); the clock and the world move on at once.
func wait_for(slot: String) -> void:
	var waited := WorldClock.until(Db.database(), Db.constants(), Db.record("spot", area.spot_id), Game.now_utc(), slot)
	Game.waited_s += waited
	_clock_driven = true
	follow_clock()
	show_toast(WaitPanel.waited_text(slot, waited, String(conditions.get("weather", "clear")), climate()), 4.0)


## The slots to wait for here, in the order they come (WorldClock.choices).
func wait_choices() -> Array:
	return WorldClock.choices(Db.database(), Db.constants(), Db.record("spot", area.spot_id), Game.now_utc(), String(conditions.get("slot", "")))


## The conditions stay as they are set (the debug menu): the clock no longer
## moves them and its time is no longer shown, here or in the fishing view
## (a request's conditions without a time are fixed). Waiting returns to it.
func stop_clock() -> void:
	_clock_driven = false
	_clock_now = {}
	_clock_applied = {}   # so the next wait applies whatever time it brings
	conditions.erase("minute")


## The climate of the area's place (Weather).
func climate() -> Dictionary:
	return Weather.climate(Db.database(), Db.record("spot", area.spot_id))


## The time and slot now: "17:42 · Evening", or the slot alone when the
## conditions are fixed; with the weather when there is any to speak of.
func clock_text() -> String:
	var slot := tr("SLOT_%s" % String(conditions.get("slot", "day")).to_upper())
	var weather := String(conditions.get("weather", "clear"))
	if weather != "clear":
		slot += "\n" + tr(Weather.name_key(weather, climate()))   # its own line: together they outgrow the key
	var sea := conditions if _clock_now.is_empty() else _clock_now
	if sea.has("tide"):
		slot += (" · " if weather != "clear" else "\n") + Tide.words(sea)
	if _clock_now.is_empty():
		return slot
	return "%02d:%02d · %s" % [int(_clock_now["hour"]), int(_clock_now["minute"]), slot]


func open_settings() -> void:
	_close_panels()
	_settings.open()


func _panels() -> Array[Control]:
	return [_shop, _talk, _bag, _album, _wait, _settings]


func _close_panels() -> void:
	for p: Control in _panels():
		p.visible = false


## A panel is open over the street.
func _busy() -> bool:
	return _panels().any(func(p: Control) -> bool: return p.visible)


## Opens the wait panel with the times of day still to come here.
func open_wait() -> void:
	_close_panels()
	_wait.open(wait_choices(), clock_text(), climate())


## Everyone gets their plan for the slot; someone who was away arrives from
## the plaza nearest their spot and walks there.
func _replan_npcs() -> void:
	var slot := String(conditions.get("slot", "day"))
	for n: Dictionary in _npcs:
		var p := NpcRoster.plan(n, slot, area)
		var st: Dictionary = _npc_state.get(n["id"], {"present": false, "phase": 0.0})
		if p["present"]:
			if not st["present"]:
				st["pos"] = NpcRoster.entry_point(p["pos"], area) if n["role"] == "angler" else p["pos"]
			st["target"] = p["pos"]
			st["fishing"] = p["fishing"]
			st["facing"] = p["facing"]
			st["position_id"] = p["position_id"]
		st["present"] = p["present"]
		_npc_state[n["id"]] = st


## Puts everyone where their plan says, at once (opening the world).
func settle_npcs() -> void:
	for id: String in _npc_state:
		var st: Dictionary = _npc_state[id]
		if st["present"]:
			st["pos"] = st["target"]


## The anglers fishing on the same side of the bridge as that marker, arrived.
func neighbours_of(marker: Dictionary) -> Array:
	var out: Array = []
	for n: Dictionary in _npcs:
		var st: Dictionary = _npc_state[n["id"]]
		if st["present"] and st["fishing"] and st["facing"] == marker["facing"] and (st["pos"] as Vector2).distance_to(st["target"]) < 0.3:
			out.append({"id": n["id"], "jacket": n["jacket_color"], "figure": n["figure"]})
	return out


## While the fishing view is open the world sleeps: hidden, not processed,
## and its camera off (a camera would shift every other 2D control).
func pause() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	_canvas_tint.visible = false   # it would tint the fishing view's controls too
	_lights.visible = false
	_over.visible = false   # a layer of its own: hiding this node does not hide it
	_audio.fade_out()
	_hud.visible = false
	_cam.enabled = false
	_stick = Vector2.ZERO
	_touching = false


## The keys and the clock go, the street stays (Main takes its still).
func pause_hud() -> void:
	_hud.visible = false


## Where the player stands on the screen, the camera's limits included.
func player_on_screen() -> Vector2:
	return get_viewport().get_canvas_transform() * (walk.pos * area.px_per_m)


## The street again after pause().
func wake() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	_canvas_tint.visible = true
	_lights.visible = true
	_over.visible = true
	_audio.fade_in()
	_hud.visible = true
	_cam.enabled = true
	if _cam.is_inside_tree():
		_cam.make_current()
		_cam.reset_smoothing()
	# Time went on while fishing (or the angler waited there): the world
	# catches up now, so the clock's next tick does not cover the summary.
	follow_clock()
	_clock.text = clock_text()


## Whether this is the player's own shore: only there does the hut open.
func is_home() -> bool:
	return Homes.chosen(Profile.save, Db.constants())["spot_id"] == area.spot_id


## Back from fishing: the result of the visit as a short toast, the
## experience it brought, and a level-up banner when it raised the level.
## up: Profile.apply's result ({from, to, money, items, xp}).
func resume(result: Dictionary, earned: Array = [], up: Dictionary = {}) -> void:
	wake()
	_answered.clear()
	var text := tr("TRIP_SUMMARY") % [int(result["casts"]), (result["catches"] as Array).size()]
	for id: String in earned:
		if id.begins_with("week:"):
			for t: Dictionary in Db.weekly():
				if t["id"] == id.trim_prefix("week:"):
					text += "\n" + tr("WEEK_DONE") % tr(t["title_key"])
		else:
			text += "\n" + tr("BADGE_EARNED") % BadgeTile.title(_goal(id))
			if id == Story.ID:
				text += "\n" + tr(Homes.chosen(Profile.save, Db.constants())["story"]["wait"])
	for entry: Dictionary in up.get("quests", []):
		text += "\n" + TalkPanel.done_text(entry)
	var day: Dictionary = up.get("day", {})
	if day.get("new_day", false):
		text += "\n" + day_text(day)
	var xp: Dictionary = up.get("xp", {})
	if not xp.is_empty():
		text += "\n" + xp_text(xp)
	show_toast(text, 4.0 + 2.0 * (earned.size() + 2 * (up.get("quests", []) as Array).size()))
	if int(up.get("to", 0)) > int(up.get("from", 0)):
		celebrate_level(up)


## A new day fished as one line: "Day 5 in a row!", or the days in all when
## the streak starts again, and a milestone's reward (Streak).
static func day_text(day: Dictionary) -> String:
	var text := TranslationServer.translate("STREAK_DAY") % int(day["streak"]) if int(day["streak"]) > 1 else TranslationServer.translate("STREAK_FIRST") % int(day["total"])
	if int(day.get("milestone", 0)) > 0:
		text += " " + TranslationServer.translate("STREAK_MILESTONE") % [int(day["milestone"]), reward_text(Streak.reward(int(day["milestone"]), Db.constants()))]
	return text


## The streak on the goal card: "3 days in a row · best 5 · 12 days fished",
## or "" before the first day fished.
static func streak_text(save: Dictionary, date: String) -> String:
	var s := Streak.current(save, date)
	if int(s["total"]) == 0:
		return ""
	return TranslationServer.translate("STREAK_CARD") % [int(s["streak"]), int(s["best"]), int(s["total"])]


## The experience a trip brought as one line: "+215 XP · fish 30 · ...".
static func xp_text(xp: Dictionary) -> String:
	var parts: Array[String] = []
	for part: String in AnglerLevel.PARTS:
		if xp.has(part):
			parts.append(TranslationServer.translate("XP_PART_" + part.to_upper()) % int(xp[part]))
	return TranslationServer.translate("TRIP_XP") % [AnglerLevel.total(xp), " · ".join(parts)]


## Money and tackle as one line ("45 TL, 2 Sabiki rig").
static func reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	if int(reward.get("money", 0)) > 0:
		parts.append(Plural.text("MONEY_FMT", int(reward["money"])))
	var items: Dictionary = reward.get("items", {})
	for id: String in items:
		var record := Db.item(id)
		parts.append("%d %s" % [int(items[id]), TranslationServer.translate(record.get("name_key", id))])
	return ", ".join(parts)


## A new level: a banner in the middle with the level, a new title, what it
## paid and what it opens, over a burst of confetti and a short fanfare.
## up: {from, to, money, items} (Profile.pay_levels).
func celebrate_level(up: Dictionary) -> void:
	var from := int(up["from"])
	var to := int(up["to"])
	var levels := Db.levels()
	var banner := PanelContainer.new()
	_level_card = banner
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	banner.add_child(col)
	var lines: Array = [[tr("LEVEL_UP_BANNER") % to, 44, UiTheme.INK]]
	var title := AnglerLevel.title(levels, to)
	if title > AnglerLevel.title(levels, from):
		lines.append([tr("LEVEL_NEW_TITLE") % tr("RANK_%d" % title), 26, UiTheme.INK])
	var paid := reward_text(up)
	if paid != "":
		lines.append([tr("LEVEL_REWARD") % paid, 22, UiTheme.INK_SOFT])
	for u: Dictionary in Mastery.opened_between(Db.unlocks(), from, to):
		lines.append([tr("RANK_UP_OPENS") % tr(u["name_key"]), 22, UiTheme.INK_SOFT])
	for l: Array in lines:
		var label := Label.new()
		label.text = l[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", l[1])
		label.add_theme_color_override("font_color", l[2])
		col.add_child(label)
	_hud.add_child(banner)
	banner.reset_size()
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	banner.position = (view - banner.size) * 0.5 - Vector2(0, 60)
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(0.6, 0.6)
	var confetti := _confetti()
	confetti.position = view * Vector2(0.5, 0.42)
	_hud.add_child(confetti)
	_hud.move_child(banner, -1)
	confetti.emitting = true
	_fanfare.play()
	var t := create_tween()
	t.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(4.0)
	t.tween_property(banner, "modulate:a", 0.0, 0.6)
	t.tween_callback(banner.queue_free)
	t.tween_callback(confetti.queue_free)


## A one-shot burst of paper bits in the theme's colours.
func _confetti() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 90
	p.lifetime = 2.6
	p.explosiveness = 0.95
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = 260.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 420)
	p.damping_min = 20.0
	p.damping_max = 60.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 9.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	ramp.colors = PackedColorArray([UiTheme.APRICOT, UiTheme.BUTTER, UiTheme.SEA_GLASS, UiTheme.CORAL])
	p.color_initial_ramp = ramp
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	return p


func _goal(id: String) -> Dictionary:
	for g: Dictionary in Db.goals():
		if g["id"] == id:
			return g
	return {}


## The next goal as one line ("Next: Land 10 fish · 3/10"), empty when all are done.
static func next_goal_text(save: Dictionary, spot: Dictionary = {}, away: Array[String] = []) -> String:
	var g := Mastery.next_goal(Db.goals(), save, Db.constants(), spot, away)
	if g.is_empty():
		return TranslationServer.translate("GOAL_ALL_DONE")
	var p := Mastery.progress(g, save, Db.constants())
	return TranslationServer.translate("GOAL_NEXT") % [BadgeTile.title(g), int(p["value"]), int(p["target"])]


func _card_label(parent: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _card_bar(parent: Control, tint: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = tint.darkened(0.08)
	fill.set_corner_radius_all(5)
	b.add_theme_stylebox_override("fill", fill)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b


func _update_goal_card() -> void:
	var k := Db.constants()
	var lp := AnglerLevel.progress(k, AnglerLevel.total(Profile.level_parts()))
	_rank_label.text = tr("LEVEL_CARD") % [int(lp["level"]), tr("RANK_%d" % AnglerLevel.title(Db.levels(), int(lp["level"])))]
	if float(lp["share"]) < 1.0:
		_rank_label.text += "\n" + tr("LEVEL_XP") % [int(lp["have"]), int(lp["need"])]
	_rank_bar.value = float(lp["share"])
	var spot := Db.record("spot", area.spot_id)
	_talk.conditions = conditions
	var away := _talk.away()
	for n: Dictionary in _npcs:
		_marks[n["id"]] = _talk.mark_of(n["id"])
	_step = _first_step()
	_next_goal.text = next_goal_text(Profile.save, spot, away)
	var g := Mastery.next_goal(Db.goals(), Profile.save, k, spot, away)
	_goal_bar.visible = not g.is_empty()
	if not g.is_empty():
		_goal_bar.value = Mastery.share_of(g, Mastery.progress(g, Profile.save, k))
	var u := Mastery.next_unlock(Db.unlocks(), Db.goals(), Profile.save, k)
	var lines: Array[String] = []
	if not u.is_empty():
		lines.append(tr("UNLOCK_CARD") % [tr(u["name_key"]), int(u["level"])])
	var streak := streak_text(Profile.save, Time.get_date_string_from_system())
	if streak != "":
		lines.append(streak)
	_unlock_label.visible = not lines.is_empty()
	_unlock_label.text = "\n".join(lines)


## What a beginner's first day points to here, or {}.
func _first_step() -> Dictionary:
	var people := {}
	for n: Dictionary in _npcs:
		if _npc_state[n["id"]]["present"]:
			people[n["id"]] = _npc_state[n["id"]]["pos"]
	return FirstSteps.next(Profile.save, _quests, _marks, people, area.shops, _shop.species, Db.shop(), walk.pos, _answered)


## The step in words: "Show your fish: Teresa".
func _step_text() -> String:
	if _step["step"] == FirstSteps.SELL:
		return tr("WORLD_STEP_SELL")
	for n: Dictionary in _npcs:
		if n["id"] == _step["id"]:
			return tr("WORLD_STEP_%s" % String(_step["step"]).to_upper()) % tr(n["name_key"])
	return ""


func show_toast(text: String, seconds: float) -> void:
	_toast.text = text
	_toast_s = seconds


## The FishingRequest for the marker in reach, or an empty dictionary.
func fishing_request() -> Dictionary:
	var m := walk.nearest_marker()
	if m.is_empty():
		return {}
	return Game.fishing_request(area.spot_id, m["position_id"], "", conditions.duplicate(), neighbours_of(m))


func fish() -> void:
	var request := fishing_request()
	if not request.is_empty():
		fish_requested.emit(request)


## The person in reach to talk to (present, standing still), or {}.
## A fishing marker nearer than them wins.
func talk_target() -> Dictionary:
	var people := {}
	for n: Dictionary in _npcs:
		var st: Dictionary = _npc_state[n["id"]]
		if st["present"] and (st["pos"] as Vector2).distance_to(st["target"]) < 0.3:
			people[n["id"]] = st["pos"]
	var reach := float(Db.constants()["INTERACT_M"])
	var id := NpcRoster.nearest(walk.pos, people, reach)
	if id == "":
		return {}
	var m := walk.nearest_marker()
	if not m.is_empty() and walk.pos.distance_to(m["pos"]) < walk.pos.distance_to(people[id]):
		return {}
	for n: Dictionary in _npcs:
		if n["id"] == id:
			return n
	return {}


## Whether this person has something new to tell about the big fish here.
func has_story(npc_id: String) -> bool:
	return Legends.clue_from(_shop.legend, npc_id, Profile.save, _quests) != ""


## The indices of today's finds here that were picked up.
func _taken_here() -> Array[int]:
	return ShoreFinds.taken(Profile.save, area.id, Time.get_date_string_from_system())


## Walking over something the sea left picks it up: a few coins, or a note.
func _pick_up() -> void:
	var i := ShoreFinds.in_reach(finds, _taken_here(), walk.pos, float(Db.constants()["FIND_REACH_M"]))
	if i < 0:
		return
	var kind := String(finds[i]["kind"])
	ShoreFinds.take(Profile.save, area.id, Time.get_date_string_from_system(), i, kind)
	_audio.cue("find", 0.6)
	if kind == "bottle":
		Profile.flush()
		var top: Dictionary = Almanac.today(Db.database(), Db.constants(), Db.record("spot", area.spot_id), int(conditions["month"]), String(conditions["slot"]), String(conditions.get("weather", "clear")))["species"][0]
		show_toast(tr("WORLD_FIND_BOTTLE") % [tr(top["name_key"]), tr("SLOT_%s" % String(top["best_slot"]).to_upper())], 6.0)
		return
	var coins := ShoreFinds.coins(kind, Db.constants())
	Profile.save["money"] = Economy.money(Profile.save) + coins
	Profile.flush()
	show_toast(tr("WORLD_FIND_%s" % kind.to_upper()) + " · +" + Plural.text("MONEY_FMT", coins), 3.0)


## The action button: a shop in reach opens it, else someone in reach is
## talked to, else a cat is stroked, else a way leads on, else a fishing
## marker fishes.
func act() -> void:
	var shop := walk.nearest_shop()
	var person := talk_target()
	var way := walk.nearest_way()
	var cat := life.cat_near(walk.pos, CAT_REACH_M)
	if not shop.is_empty():
		_shop.open(shop["id"])
		if shop["id"] == "fishmonger":
			_answered.append(FirstSteps.SELL)
			_step = {}
	elif not person.is_empty():
		_talk.open(person)
		_answered.append(FirstSteps.SHOW)
		_step = {}
	elif cat >= 0:
		life.stroke(cat)
		_audio.cue("purr", 0.4)
		Input.vibrate_handheld(60)
	elif not way.is_empty():
		take_way(way)
	elif is_home() and walk.at_hut():
		hut_requested.emit()
	else:
		fish()


## The trip takes the way's minutes off the game's clock (2026-12-18), so a
## coach from dawn arrives by day.
func take_way(way: Dictionary) -> void:
	_audio.fade_out()
	Game.waited_s += float(way.get("minutes", 0)) * 60.0
	way_taken.emit(way["to"], way["arrive"])


## A trip's length as read: "20 min", "3 h", "3 h 30 min"; empty for none.
static func trip_text(minutes: int) -> String:
	if minutes <= 0:
		return ""
	if minutes < 60:
		return TranslationServer.translate("WORLD_TRIP_MIN") % minutes
	if minutes % 60 == 0:
		return TranslationServer.translate("WORLD_TRIP_H") % floori(minutes / 60.0)
	return TranslationServer.translate("WORLD_TRIP_HM") % [floori(minutes / 60.0), minutes % 60]


func _process(delta: float) -> void:
	if walk == null:
		return
	_time += delta
	_clock_check_s -= delta
	if _clock_check_s <= 0.0:
		_clock_check_s = 1.0
		follow_clock()
		_clock.text = clock_text()
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	walk.step(delta, keys if keys.length() > 0.0 else _stick)
	var speed := float(Db.constants()["NPC_WALK_M_PER_S"])
	for n: Dictionary in _npcs:
		var st: Dictionary = _npc_state[n["id"]]
		if st["present"]:
			var before: Vector2 = st["pos"]
			st["pos"] = NpcRoster.walk_step(before, st["target"], delta, area, speed)
			st["phase"] = float(st["phase"]) + before.distance_to(st["pos"]) * 4.5
	var moved := walk.pos.distance_to(_last_pos)
	_moving = moved > 0.0001
	life.step(delta, walk.pos, _moving)
	if life.took_off:
		_audio.cue("flutter", 0.3)
	_pick_up()
	var stride := int(_walk_phase / 2.0)
	_walk_phase += moved * 4.5
	if int(_walk_phase / 2.0) != stride:
		_audio.step(walk.pos, area)   # one foot down every second walk frame
		life.foot_down(walk.pos, walk.facing, int(_walk_phase / 2.0) % 2 == 0)
	_audio.update(delta, walk.pos, area, conditions, _time, Db.constants())
	_last_pos = walk.pos
	_cam.position = (camera_target() * area.px_per_m).round()
	var m := walk.nearest_marker()
	var shop := walk.nearest_shop()
	var person := talk_target()
	var way := walk.nearest_way()
	var cat := life.cat_near(walk.pos, CAT_REACH_M)
	var hut := is_home() and walk.at_hut()
	_action.visible = (hut or not m.is_empty() or not shop.is_empty() or not person.is_empty() or not way.is_empty() or cat >= 0) and not _busy()
	if not shop.is_empty():
		_prompt.text = tr("SHOP_%s" % String(shop["id"]).to_upper())
		_action.text = tr("WORLD_OPEN_SHOP")
	elif not person.is_empty():
		_prompt.text = tr(person["name_key"])
		_action.text = tr("WORLD_TALK") % tr(person["name_key"])
	elif cat >= 0:
		_prompt.text = tr("WORLD_CAT")
		_action.text = tr("WORLD_STROKE")
	elif not way.is_empty():
		_prompt.text = tr("WORLD_WAY_%s" % String(way["kind"]).to_upper()) % tr(way["sign_key"])
		var trip := trip_text(int(way["minutes"]))
		if trip != "":
			_prompt.text += " · " + trip
		_action.text = tr("WORLD_GO_%s" % String(way["kind"]).to_upper())
	elif hut:
		_prompt.text = tr("MAIN_HUT")
		_action.text = tr("WORLD_ENTER")
	elif m.is_empty():
		_prompt.text = tr("WORLD_WALK_HINT") if _step.is_empty() else _step_text()
	else:
		_prompt.text = tr(_position_name_key(m["position_id"]))
		_action.text = tr("WORLD_FISH_HERE")
	_wallet.text = "%s · %s" % [Plural.text("MONEY_FMT", Economy.money(Profile.save)), Plural.text("WORLD_BAG", Inventory.fish_count(Profile.save))]
	_update_guide()
	_journal.text = journal_text()
	_journal.visible = _journal.text != ""
	_goal_s -= delta
	if _goal_s <= 0.0:
		_goal_s = 0.5
		_update_goal_card()
	var waits := is_instance_valid(_level_card)
	if not waits:
		_toast_s = maxf(_toast_s - delta, 0.0)
	_toast.visible = _toast_s > 0.0 and not waits
	if is_inside_tree():
		var seen := _seen_m()
		_air.set_shader_parameter("view_m", seen.position)
		_air.set_shader_parameter("span_m", seen.size)
	_step_things(delta)
	_boats.queue_redraw()


## The guide arrow: at the edge of a ring round the player, towards the
## closest fishing place, with its distance; hidden at a place or in a panel.
func _update_guide() -> void:
	var m := walk.guide_target() if _step.is_empty() else _step
	_guide.visible = not m.is_empty() and not _busy()
	_guide_label.visible = _guide.visible
	if not _guide.visible or not is_inside_tree():
		return
	var to: Vector2 = (m["pos"] as Vector2) - walk.pos
	var player_px := player_on_screen()
	var dir := to.normalized()
	_guide.position = player_px + dir * 110.0
	_guide.rotation = dir.angle()
	_guide_label.text = tr("WORLD_GUIDE_M") % int(round(to.length()))
	_guide_label.position = _guide.position + Vector2(-_guide_label.size.x * 0.5, 26)


## Where the camera looks: at the player, and towards the landmarks at the
## top of the area (the tower above Karaköy, the Castel Nuovo) as the player
## nears the top of the walkable ground.
func camera_target() -> Vector2:
	var near_top := clampf((area.top_open_y + 7.0 - walk.pos.y) / 7.0, 0.0, 1.0)
	return walk.pos - Vector2(0.0, near_top * area.look_ahead_m)


## The active quests' titles for the HUD, or "" with none.
func journal_text() -> String:
	var titles: Array[String] = []
	for q: Dictionary in _quests:
		if Quests.is_active(Profile.save, q["id"]):
			titles.append(tr(q["title_key"]))
	return quests_line(titles)


## The quests taken here, on the street's card: the first by its name, the
## others as a number, so the card stays small.
static func quests_line(titles: Array[String]) -> String:
	if titles.is_empty():
		return ""
	return TranslationServer.translate("QUEST_JOURNAL") % titles[0] + (" +%d" % (titles.size() - 1) if titles.size() > 1 else "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not _busy() and _action.visible:
		act()


func _position_name_key(position_id: String) -> String:
	for p: Dictionary in Db.record("spot", area.spot_id)["positions"]:
		if p["id"] == position_id:
			return p["name_key"]
	return ""


# ------------------------------------------------------------------ drawing

## Pixel-art tiles of each walkable ground kind (PixelArt.tile).
const TILES := {"plaza": "cobble", "walkway": "paving", "road": "asphalt", "building": "asphalt", "pier": "paving", "beach": "sand", "rocks": "rock"}
## Looks with no ground tile of their own: they stand in the sea (the water
## shows round them), on the sand (the beach shows round them), on rocks or
## on a square.
const NO_TILE := ["ore_loader", "armour_blocks", "moored_boats", "sea_fort", "striped_lighthouse", "clock_tower", "yali_mosque", "pier_hall", "lighthouse", "wind_rose", "lido", "gozzi", "sea_wall", "faros", "white_tower", "hut", "fort_national", "oak_posts", "coconut_palm", "palm_islet"]
const WATER_SHADER := preload("res://scenes/world/world_water.gdshader")
const GROUND_SHADER := preload("res://scenes/world/world_ground.gdshader")
const AIR_SHADER := preload("res://scenes/world/world_air.gdshader")
## Lamps and windows light up from dusk.
const LIT_SLOTS := ["dawn", "evening", "night"]
const GLOW := {"dawn": 0.35, "day": 0.0, "evening": 0.7, "night": 1.0}
const CAT_REACH_M := 1.4
const GULLS := 5
const SHORE_M := 1.5                ## how far past its own edge the sand is drawn for the waves
## Above the Karaköy roofs the camera may look this far, so the tower shows,
## and near the top it looks ahead by up to the area's look_ahead_m.
const BACKDROP_M := 8.0
## What walks: its shadow moves with it.
const WALKERS := ["npc", "walker", "player"]

var _canvas_tint: CanvasModulate
var _hud_tint: CanvasModulate   ## the interface at night (UiTheme.NIGHT_DIM)
var _road: Node2D
var _traffic: Node2D
var _far: Node2D
var _floor: Node2D
var _low: Node2D        ## marks on the ground that change, and moving shadows
var _stand: Node2D      ## holds _things, sorted by y
var _top: Node2D
var _things: Array[StreetThing] = []
var _far_s := 0.0
var _step := {}         ## what a first day points to now (FirstSteps.next)
var _answered: Array[String] = []   ## its steps already answered since the last trip
var _goal_s := 0.0      ## until the goal card is read again
var _tiles := {}                     ## kind -> TextureRect
var _water_mats: Array[ShaderMaterial] = []
var _ground_mats: Array[ShaderMaterial] = []
var _boats: Node2D                   ## ferries, drawn under the bridge deck
var _lights: CanvasLayer             ## lamp glow, outside the slot tint
var _glows: Array[Sprite2D] = []
var _pools: Array[Sprite2D] = []     ## the light the lamps and the kiosks throw on the ground
var _over: CanvasLayer               ## the air over the street
var _air: ShaderMaterial
var _wet_lamps: Array[Vector2] = []  ## where a lamp's light lies on the water
var _walk_phase := 0.0
var _npcs: Array = []                ## NpcRoster records, with jacket_color and frames
var _npc_state := {}                 ## id -> {pos, target, present, fishing, facing, position_id, phase}
var _crowd: Array[Dictionary] = []   ## Crowd.passers_by for the slot, with frames
var _player_frames: Array[ImageTexture] = []
var _last_pos := Vector2.ZERO
var _crossings: Array[Rect2] = []


## Tiles, water, ferries' layer, lamp glow: built once after the area is loaded.
func _build_art() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s := area.px_per_m
	for r: Dictionary in area.rects:
		var rect: Rect2 = r["rect"]
		if r["kind"] == "crossing":
			_crossings.append(rect)
		if r["kind"] != "water":
			continue
		var water := ColorRect.new()
		water.position = rect.position * s
		water.size = rect.size * s
		water.z_index = -3
		water.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = WATER_SHADER
		mat.set_shader_parameter("noise_tex", SeaMaps.cloud())
		mat.set_shader_parameter("size_m", rect.size)
		mat.set_shader_parameter("origin_m", rect.position)
		mat.set_shader_parameter("px_per_m", s)
		# Foam only where the water meets stone, not at the edge of the map.
		mat.set_shader_parameter("foam_edges", Vector4(
			1.0 if rect.position.x > 0.01 else 0.0, 1.0 if rect.position.y > 0.01 else 0.0,
			1.0 if rect.end.x < area.size_m.x - 0.01 else 0.0, 1.0 if rect.end.y < area.size_m.y - 0.01 else 0.0))
		water.material = mat
		add_child(water)
		_water_mats.append(mat)
	_boats = Node2D.new()
	_boats.z_index = -2
	_boats.draw.connect(_draw_boats)
	add_child(_boats)
	for r: Dictionary in area.rects:
		var kind := String(r["kind"])
		if not TILES.has(kind) or (kind == "building" and r["look"] in NO_TILE):
			continue
		var rect: Rect2 = r["rect"]
		if kind == "road" and area.road_axis == "y":
			# The road runs on into the city beyond both ends.
			rect = rect.grow_individual(0.0, BACKDROP_M, 0.0, BACKDROP_M)
		var ground := TextureRect.new()
		ground.texture = PixelArt.tile(TILES[kind])
		ground.stretch_mode = TextureRect.STRETCH_TILE
		ground.position = (rect.position * s).round()
		ground.size = (rect.size * s).round()
		ground.z_index = -1
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shore := Vector3.ZERO
		if kind == "beach":
			# The sand runs on into the sea; the shader lets the waves cut it.
			shore = Vector3(1.0 if area.ground_at(Vector2(rect.position.x - 0.5, rect.end.y - 1.0)) == "water" else 0.0,
				1.0 if area.ground_at(Vector2(rect.end.x + 0.5, rect.end.y - 1.0)) == "water" else 0.0,
				1.0 if range(1, int(rect.size.x)).any(func(x: int) -> bool: return area.ground_at(Vector2(rect.position.x + x, rect.end.y + 0.5)) == "water") else 0.0)
			var wide := rect.grow_individual(shore.x * SHORE_M, 0.0, shore.y * SHORE_M, shore.z * SHORE_M)
			ground.position = (wide.position * s).round()
			ground.size = (wide.size * s).round()
		var stone := ShaderMaterial.new()
		stone.shader = GROUND_SHADER
		stone.set_shader_parameter("noise_tex", SeaMaps.cloud())
		stone.set_shader_parameter("origin_px", ground.position)
		stone.set_shader_parameter("shore", shore)
		stone.set_shader_parameter("dry_m", Vector3(rect.position.x, rect.end.x, rect.end.y))
		if r["look"] == Stage3D.VOLCANIC:
			stone.set_shader_parameter("ground", WorldPainter.BLACK_SAND if kind == "beach" else WorldPainter.BASALT)
		if kind in ["plaza", "walkway"]:
			stone.set_shader_parameter("paving", WorldArea.PAVINGS.find(area.paving))
		ground.material = stone
		_ground_mats.append(stone)
		add_child(ground)
		_tiles[kind] = ground
	# What lies on the ground, drawn once over the tiles (2026-12-18).
	var details := Node2D.new()
	details.z_index = -1
	details.draw.connect(func() -> void: WorldPainter.ground_details(details, area, _crossings, NO_TILE))
	add_child(details)
	_build_layers()
	_canvas_tint = CanvasModulate.new()
	add_child(_canvas_tint)
	_over = CanvasLayer.new()
	_over.layer = 1
	add_child(_over)
	var air := ColorRect.new()
	air.set_anchors_preset(Control.PRESET_FULL_RECT)
	air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air = ShaderMaterial.new()
	_air.shader = AIR_SHADER
	_air.set_shader_parameter("cloud_tex", SeaMaps.cloud())
	air.material = _air
	_over.add_child(air)
	_lights = CanvasLayer.new()
	_lights.layer = 1
	_lights.follow_viewport_enabled = true
	add_child(_lights)
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 64
	glow.height = 64
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.45, 0.55))
	g.set_color(1, Color(1.0, 0.8, 0.45, 0.0))
	g.add_point(0.4, Color(1.0, 0.76, 0.42, 0.20))
	glow.gradient = g
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for lamp: Vector2 in area.lamps:
		for side in [-0.6, 0.6]:
			var sp := Sprite2D.new()
			sp.texture = glow
			sp.material = add
			sp.position = ((lamp + Vector2(side, -3.3)) * s).round()
			sp.scale = Vector2(0.75, 0.75)
			_lights.add_child(sp)
			_glows.append(sp)
	var lit_spots := area.lamps.duplicate()
	for sh: Dictionary in area.shops:
		lit_spots.append((sh["pos"] as Vector2) + Vector2(0, 1.6))
	for at: Vector2 in lit_spots:
		var pool := Sprite2D.new()
		pool.texture = glow
		pool.material = add
		pool.position = (at * s).round()
		pool.scale = Vector2(2.6, 1.35)
		_lights.add_child(pool)
		_pools.append(pool)
	for lamp: Vector2 in area.lamps:
		for down in range(1, 6):
			if area.ground_at(lamp + Vector2(0, down)) == "water":
				_wet_lamps.append(lamp + Vector2(0, down))
				break
	_player_frames = PixelArt.figure(AnglerLook.mine()["figure"])


## Where a wind from each quarter carries the rain across the picture: the
## map's top is north, so an easterly blows it to the left.
const WIND_X := {"N": 0.0, "NE": -0.7, "E": -1.0, "SE": -0.7, "S": 0.0, "SW": 0.7, "W": 1.0, "NW": 0.7}


## What the camera shows, in metres of the area.
func _seen_m() -> Rect2:
	if not is_inside_tree():
		return Rect2(Vector2.ZERO, area.size_m)
	var view := get_viewport().get_canvas_transform().affine_inverse()
	var from := view * Vector2.ZERO / area.px_per_m
	return Rect2(from, view * get_viewport_rect().size / area.px_per_m - from)


## The weather now, one of Weather.KINDS.
func weather() -> String:
	return String(conditions.get("weather", "clear"))


func _apply_art_light() -> void:
	var slot := String(conditions.get("slot", "day"))
	var sky: Array = SKIES[weather()]
	var wind := WIND_X.get(String(conditions.get("wind_dir", "N")), 0.0) as float
	if _canvas_tint:
		_canvas_tint.color = TINT.get(slot, Color.WHITE) * sky[0]
	if _hud_tint:
		_hud_tint.color = UiTheme.NIGHT_DIM if slot == "night" else Color.WHITE
	for gl: Sprite2D in _glows:
		gl.modulate = Color(1, 1, 1, GLOW.get(slot, 0.0))
		gl.visible = float(GLOW.get(slot, 0.0)) > 0.01
	for pool: Sprite2D in _pools:
		pool.modulate = Color(1, 1, 1, 0.75 * float(GLOW.get(slot, 0.0)))
		pool.visible = float(GLOW.get(slot, 0.0)) > 0.01
	var sea := water_of(slot, String(Db.record("spot", area.spot_id).get("sea_look", "")) if area else "")
	for m: ShaderMaterial in _water_mats:
		for i in 4:
			m.set_shader_parameter(["deep", "shallow", "glint", "light"][i], sea[i])
		m.set_shader_parameter("light", float(sea[3]) * lerpf(0.35, 1.0, sky[1]))
		m.set_shader_parameter("rain", sky[3])
		m.set_shader_parameter("rough", 1.0 if weather() == "gale" else 0.0)
	for m: ShaderMaterial in _ground_mats:
		m.set_shader_parameter("rained", sky[3])
	if _air:
		for i in 4:
			_air.set_shader_parameter(["clouds", "rim", "sun", "sun_side"][i], AIR.get(slot, AIR["day"])[i])
		var sun: Color = AIR.get(slot, AIR["day"])[2]
		_air.set_shader_parameter("sun", Color(sun, sun.a * float(sky[1])))
		_air.set_shader_parameter("clouds", float(AIR.get(slot, AIR["day"])[0]) * (1.5 if weather() == "gale" else sky[1]))
		_air.set_shader_parameter("gust", sky[2])
		_air.set_shader_parameter("rain", sky[3])
		_air.set_shader_parameter("lean", wind * float(conditions.get("wind_ms", 3.0)) / 16.0)
		_air.set_shader_parameter("fog", float(sky[4]) * (0.75 if slot == "night" else 1.0))
		_air.set_shader_parameter("fog_colour", Color(0.80, 0.85, 0.89) * (TINT.get(slot, Color.WHITE) as Color))
	if area:
		_crowd = Crowd.passers_by(area, slot, hash(area.id + slot), Db.constants())
		for w: Dictionary in _crowd:
			w["frames"] = PixelArt.figure(walker(int(w["palette"]), AnglerLook.mine()["figure"]))
		life = StreetLife.new(area, Db.constants(), slot, hash(area.id + slot + "life"))


## WATER at a slot, in the colours of a sea of this look ("" for the ordinary one).
static func water_of(slot: String, look: String) -> Array:
	var sea: Array = WATER.get(slot, WATER["day"])
	return (WATER_LOOKS[look].get(slot, WATER_LOOKS[look]["day"]) as Array) + sea.slice(2) if WATER_LOOKS.has(look) else sea


## The figure of a passer-by: anyone but the player's own.
static func walker(palette: int, mine: String) -> String:
	var others := PixelArt.FIGURES.filter(func(f: String) -> bool: return f != mine)
	return others[absi(palette) % others.size()]


func _draw_boats() -> void:
	var glow: float = GLOW.get(String(conditions.get("slot", "day")), 0.0)
	if glow > 0.0:
		for at: Vector2 in _wet_lamps:
			WorldPainter.lamp_on_water(_boats, at, _time, glow)
	for f: Dictionary in Crowd.ferries(area, _time, Db.constants()):
		WorldPainter.ferry(_boats, f["x"], f["y"], f["dir"], _time)


## The street's layers, back to front. What never changes is drawn once (again
## when the light does); traffic, people and animals every frame.
func _build_layers() -> void:
	_road = _layer(_draw_road)
	_traffic = _layer(_draw_traffic)
	_far = _layer(_draw_far)
	_floor = _layer(_draw_floor)
	_low = _layer(_draw_low)
	_stand = Node2D.new()
	_stand.y_sort_enabled = true
	add_child(_stand)
	_top = _layer(_draw_top)


func _layer(painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(painter)
	add_child(n)
	return n


## Everything that stands: made anew when the light, the crowd or the animals
## change. Slow things (plants in the wind, smoke) are drawn ten times a second.
func _set_things() -> void:
	for th: StreetThing in _things:
		th.queue_free()
	_things.clear()
	var lit := String(conditions.get("slot", "day")) in LIT_SLOTS
	for b: Dictionary in area.rects:
		if b["kind"] == "building":
			var r: Rect2 = b["rect"]
			var smoking: bool = b["look"] == "hut" and lit and is_home()
			var th := _thing("building", b, Vector2(r.get_center().x, r.end.y), 0.1 if smoking else StreetThing.STILL)
			th.reach_m = Vector2(r.size.x, r.size.y + 6.0)
	for sh: Dictionary in area.shops:
		var at: Vector2 = sh["pos"]
		_thing("kiosk_back", sh, at + Vector2(0.0, -1.3))
		_thing("kiosk_front", sh, at + Vector2(0.0, 1.2))
	for lamp: Vector2 in area.lamps:
		_thing("lamp", lamp, lamp)
	for cart: Vector2 in area.carts:
		_thing("cart", cart, cart)
	for sign: Dictionary in area.signs:
		_thing("sign", sign, sign["pos"])
	for w: Dictionary in area.ways:
		_thing("way", [w, false], (w["pos"] as Vector2) + Vector2(0.0, -0.6))
	for i in area.props.size():
		var pr: Dictionary = area.props[i]
		_thing("prop", [pr, i], pr["pos"], 0.1 if pr["kind"] == "planter" else StreetThing.STILL)
	for n: Dictionary in _npcs:
		_thing("npc", n, Vector2.ZERO, 0.0).visible = false   # until _step_things finds them here
	for w: Dictionary in _crowd:
		_thing("walker", [w, Crowd.walker_at(w, _time)], Vector2.ZERO, 0.0)
	_thing("player", null, walk.pos, 0.0)
	for c: Dictionary in life.cats:
		_thing("cat", c, c["pos"], 0.0)
	for b: Dictionary in life.birds:
		_thing("pigeon", b, b["pos"], 0.0)
	for i in finds.size():
		_thing("find", [finds[i], i], finds[i]["pos"], 0.0)
	for n: Node2D in [_road, _far, _floor]:
		n.queue_redraw()


func _thing(kind: String, data: Variant, foot: Vector2, every := StreetThing.STILL) -> StreetThing:
	var th := StreetThing.new(kind, data, foot, area.px_per_m, _draw_item, every)
	_things.append(th)
	_stand.add_child(th)
	return th


## Moves what moves, and draws again what has to be.
func _step_things(delta: float) -> void:
	var view := _seen_m()
	var near_way := walk.nearest_way()
	var taken := _taken_here()
	for th: StreetThing in _things:
		match th.kind:
			"npc":
				var st: Dictionary = _npc_state.get(th.data["id"], {"present": false})
				th.visible = st["present"]
				if th.visible:
					th.stand(st["pos"])
			"walker":
				th.data[1] = Crowd.walker_at(th.data[0], _time)
				th.stand(th.data[1]["pos"])
			"player":
				th.stand(walk.pos)
			"cat":
				th.stand(th.data["pos"])
			"pigeon":
				th.visible = not th.data["air"]
				th.stand(th.data["pos"])
			"find":
				th.visible = not th.data[1] in taken
			"way":
				# Its ring turns while the player stands at it.
				var active: bool = near_way == th.data[0]
				if active or th.data[1]:
					th.data[1] = active
					th.pen.queue_redraw()
		th.step(delta, view)
	_far_s -= delta
	if _far_s <= 0.0 and view.position.y < 1.0:
		_far_s = 0.2   # its clouds drift a few pixels a second
		_far.queue_redraw()
	if area.trams or area.road_axis != "":
		_traffic.queue_redraw()
	_low.queue_redraw()
	_top.queue_redraw()


func _draw_road() -> void:
	var road := Rect2()
	for r: Dictionary in area.rects:
		if r["kind"] == "road":
			road = r["rect"]
			if area.road_axis == "y":
				road = road.grow_individual(0.0, BACKDROP_M, 0.0, BACKDROP_M)
	WorldPainter.road(_road, road, _crossings, area)


func _draw_traffic() -> void:
	var k := Db.constants()
	for t: Dictionary in Crowd.trams(area, _time, k):
		WorldPainter.tram(_traffic, t["x"], t["y"], t["dir"])
	for c: Dictionary in Crowd.cars(area, _time, String(conditions.get("slot", "day")), k):
		if area.road_axis == "x":
			WorldPainter.car_side(_traffic, c["x"], c["y"], c["dir"], c["colour"])
		else:
			WorldPainter.car(_traffic, c["x"], c["y"], c["dir"], c["colour"])


## Over the traffic, which leaves behind the far houses.
func _draw_far() -> void:
	var grey := 1.0 - float(SKIES[weather()][1])
	if area.backdrop == "hills":
		WorldPainter.far_hills(_far, -1.0, area.size_m.x + 1.0, -BACKDROP_M - 1.0, 0.5, hash(area.id), _time, grey)
	elif area.backdrop == "mountains":
		WorldPainter.far_mountains(_far, -1.0, area.size_m.x + 1.0, -BACKDROP_M - 1.0, 0.5, hash(area.id), _time, grey)
	else:
		WorldPainter.far_city(_far, -1.0, area.size_m.x + 1.0, -BACKDROP_M - 1.0, 0.5, hash(area.id), _time, grey)


## Edges and rails, and the shadows of what does not move.
func _draw_floor() -> void:
	for rail: Dictionary in area.rails:
		WorldPainter.rail(_floor, rail["from"], rail["to"])
	for r: Dictionary in area.rects:
		match String(r["kind"]):
			"pier":
				if r["look"] == Stage3D.TIMBER:
					WorldPainter.jetty(_floor, r["rect"], int(r["seed"]))
					continue
				WorldPainter.pier_edge(_floor, r["rect"])
				if r["look"] == "steps":
					WorldPainter.steps(_floor, r["rect"])
			"rocks":
				WorldPainter.rock_edge(_floor, r["rect"], int(r["seed"]), WorldPainter.BASALT_LIT if r["look"] == Stage3D.VOLCANIC else Color.WHITE)
	var sun := _shade()
	if sun != Vector2.ZERO:
		for th: StreetThing in _things:
			if not th.kind in WALKERS:
				_cast(_floor, th.kind, th.data, sun)


func _draw_low() -> void:
	for p: Dictionary in life.prints:
		WorldPainter.foot_print(_low, p, StreetLife.PRINT_S)
	for l: Dictionary in life.leaps:
		WorldPainter.leap(_low, l)
	var near := walk.nearest_marker()
	for m: Dictionary in area.markers:
		WorldPainter.marker(_low, m["pos"], m["facing"], not near.is_empty() and near["position_id"] == m["position_id"], _time)
	var sun := _shade()
	if sun != Vector2.ZERO:
		var view := _seen_m()
		for th: StreetThing in _things:
			if th.kind in WALKERS and th.in_view(view):
				_cast(_low, th.kind, th.data, sun)


func _draw_top() -> void:
	for n: Dictionary in _npcs:
		if not _npc_state[n["id"]]["present"]:
			continue
		if has_story(n["id"]):
			WorldPainter.story_mark(_top, _npc_state[n["id"]]["pos"], _time)
		elif String(_marks.get(n["id"], "")) != "":
			WorldPainter.quest_mark(_top, _npc_state[n["id"]]["pos"], _marks[n["id"]] == "ready", _time)
	for b: Dictionary in life.birds:
		if b["air"]:
			WorldPainter.pigeon(_top, b, _time)
	if weather() == "gale":
		var across := float(WIND_X[String(conditions["wind_dir"])])
		WorldPainter.blown_leaves(_top, _seen_m(), -1.0 if across < 0.0 else 1.0, _time)
	for i in (mini(GULLS, area.gulls.size()) if GullFlock.flies_at(String(conditions.get("slot", "day"))) else 0):
		var a := _time * (0.18 + i * 0.03) + i * 1.7
		var centre := area.gulls[i]
		WorldPainter.gull(_top, centre + Vector2(cos(a) * 5.0, sin(a) * 3.0), _time + i * 0.4, 3.0)


## Where the shadow of one metre of height falls; zero when nothing throws one
## (at night, and under cloud).
func _shade() -> Vector2:
	return SUN.get(String(conditions.get("slot", "day")), Vector2.ZERO) if float(SKIES[weather()][1]) > 0.5 else Vector2.ZERO


## The shadow a standing thing throws on the ground.
func _cast(ci: Node2D, kind: String, data: Variant, sun: Vector2) -> void:
	match kind:
		"building":
			var fp: Rect2 = data["rect"]
			if data["look"] in WorldPainter.LOW_LOOKS:
				return
			WorldPainter.cast_box(ci, fp.position.x, fp.size.x, fp.end.y, 5.0, sun)
		"kiosk_front":
			var at: Vector2 = data["pos"]
			WorldPainter.cast_box(ci, at.x - 2.3, 4.6, at.y + 1.2, 3.2, sun)
		"lamp":
			WorldPainter.cast_box(ci, data.x - 0.08, 0.16, data.y, 3.6, sun)
			WorldPainter.cast_crown(ci, data, 0.75, 0.2, 3.5, sun)
		"sign", "way":
			var foot: Vector2 = data["pos"] if kind == "sign" else data[0]["pos"]
			WorldPainter.cast_box(ci, foot.x - 1.0, 2.0, foot.y, 1.4, sun * 0.6)
		"cart":
			WorldPainter.cast_box(ci, data.x - 0.9, 1.8, data.y, 2.2, sun)
		"prop":
			var pr: Dictionary = data[0]
			var r: Rect2 = pr["rect"]
			if pr["kind"] == "planter":
				WorldPainter.cast_box(ci, r.get_center().x - 0.1, 0.2, r.end.y, 1.2, sun)
				WorldPainter.cast_crown(ci, pr["pos"], 0.75, 0.55, 1.7, sun)
			else:
				WorldPainter.cast_box(ci, r.position.x, r.size.x, r.end.y, 0.7, sun)
		"npc":
			var st: Dictionary = _npc_state[data["id"]]
			WorldPainter.cast_person(ci, data["frames"], st["pos"], Vector2.DOWN, float(st["phase"]), false, sun)
		"walker":
			WorldPainter.cast_person(ci, data[0]["frames"], data[1]["pos"], data[1]["facing"], data[1]["phase"], true, sun)
		"player":
			WorldPainter.cast_person(ci, _player_frames, walk.pos, walk.facing, _walk_phase, _moving, sun)


func _draw_item(ci: Node2D, kind: String, data: Variant) -> void:
	var lit := String(conditions.get("slot", "day")) in LIT_SLOTS
	match kind:
		"prop":
			WorldPainter.prop(ci, String(data[0]["kind"]), data[0]["pos"], int(data[1]), area.paving, _time)
		"building":
			var fp: Rect2 = data["rect"]
			var sign_text := tr(data["sign_key"]) if data["sign_key"] != "" else ""
			match String(data["look"]):
				"galata_tower":
					WorldPainter.galata_tower(ci, Vector2(fp.position.x + 11.0, fp.position.y + 4.0))
					WorldPainter.house_row(ci, fp, int(data["seed"]), sign_text, lit)
				"mosque":
					WorldPainter.mosque(ci, fp)
				"bazaar":
					WorldPainter.bazaar(ci, fp, sign_text)
				"castle":
					WorldPainter.castle(ci, fp)
				"palace":
					WorldPainter.palace(ci, fp, int(data["seed"]))
				"lighthouse":
					WorldPainter.lighthouse(ci, fp, lit)
				"hut":
					WorldPainter.hut(ci, fp, lit, is_home(), _time)
				"clock_tower":
					WorldPainter.clock_tower(ci, fp)
				"yali_mosque":
					WorldPainter.yali_mosque(ci, fp)
				"pier_hall":
					WorldPainter.pier_hall(ci, fp)
				"aqueduct":
					WorldPainter.aqueduct(ci, fp)
				"eagle_aqueduct":
					WorldPainter.eagle_aqueduct(ci, fp)
				"watchtower":
					WorldPainter.watchtower(ci, fp, int(data["seed"]))
				"canal_grande":
					WorldPainter.canal_grande(ci, fp, lit)
				"piazza_unita":
					WorldPainter.piazza_unita(ci, fp, lit)
				"castle_stairs":
					WorldPainter.castle_stairs(ci, fp, lit)
				"st_andrew":
					WorldPainter.st_andrew(ci, fp)
				"faros":
					WorldPainter.faros(ci, fp, lit)
				"palazzi":
					WorldPainter.palazzi(ci, fp, int(data["seed"]), lit)
				"coast_fort":
					WorldPainter.coast_fort(ci, fp)
				"boccadasse":
					WorldPainter.boccadasse(ci, fp, int(data["seed"]), lit)
				"sea_wall":
					WorldPainter.sea_wall(ci, fp)
				"lido":
					WorldPainter.lido(ci, fp)
				"gozzi":
					WorldPainter.gozzi(ci, fp)
				"wind_rose":
					WorldPainter.wind_rose(ci, fp)
				"cliff":
					WorldPainter.cliff(ci, fp, int(data["seed"]))
				"malo_houses":
					WorldPainter.malo_houses(ci, fp, int(data["seed"]), lit)
				"malo_castle":
					WorldPainter.malo_castle(ci, fp, int(data["seed"]), lit)
				"malo_walls":
					WorldPainter.malo_walls(ci, fp, int(data["seed"]), lit)
				"fort_national":
					WorldPainter.fort_national(ci, fp, int(data["seed"]))
				"oak_posts":
					WorldPainter.oak_posts(ci, fp, int(data["seed"]))
				"creole_houses":
					WorldPainter.creole_houses(ci, fp, int(data["seed"]), lit)
				"arlet_church":
					WorldPainter.arlet_church(ci, fp, int(data["seed"]), lit)
				"coconut_palm":
					WorldPainter.coconut_palm(ci, Vector2(fp.get_center().x, fp.end.y), 3.6 + 0.35 * (int(data["seed"]) % 4), int(data["seed"]))
				"palm_islet":
					WorldPainter.palm_islet(ci, fp, int(data["seed"]))
				"lava_cliff":
					WorldPainter.cliff(ci, fp, int(data["seed"]), WorldPainter.LAVA)
				"torre_conde":
					WorldPainter.torre_conde(ci, fp, int(data["seed"]))
				"canary_town":
					WorldPainter.canary_town(ci, fp, int(data["seed"]), lit)
				"white_village":
					WorldPainter.white_village(ci, fp, int(data["seed"]), lit)
				"striped_lighthouse":
					WorldPainter.lighthouse(ci, fp, lit, true)
				"citadel":
					WorldPainter.citadel(ci, fp, sign_text)
				"hill_fort":
					WorldPainter.hill_fort(ci, fp, int(data["seed"]))
				"ore_loader":
					WorldPainter.ore_loader(ci, fp)
				"armour_blocks":
					WorldPainter.armour_blocks(ci, fp, int(data["seed"]))
				"white_tower":
					WorldPainter.white_tower(ci, fp)
				"arcades":
					WorldPainter.arcades(ci, fp, int(data["seed"]))
				"port_cranes":
					WorldPainter.port_cranes(ci, fp, int(data["seed"]))
				"sea_fort":
					WorldPainter.sea_fort(ci, fp)
				"moored_boats":
					WorldPainter.moored_boats(ci, fp, int(data["seed"]))
				_:
					WorldPainter.house_row(ci, fp, int(data["seed"]), sign_text, lit)
		"cat":
			WorldPainter.cat(ci, data, _time)
		"pigeon":
			WorldPainter.pigeon(ci, data, _time)
		"find":
			WorldPainter.find(ci, data[0]["pos"], data[0]["kind"], _time)
		"kiosk_back":
			WorldPainter.kiosk_back(ci, data["pos"], data["id"] == "fishmonger")
		"kiosk_front":
			WorldPainter.kiosk_front(ci, data["pos"], data["id"] == "fishmonger", tr("SHOP_%s" % String(data["id"]).to_upper()))
		"lamp":
			WorldPainter.lamp(ci, data, lit)
		"cart":
			WorldPainter.simit_cart(ci, data)
		"sign":
			WorldPainter.place_sign(ci, data["pos"], tr(data["key"]))
		"way":
			WorldPainter.way_post(ci, data[0]["pos"], data[0]["kind"], tr(data[0]["sign_key"]), data[1], _time)
		"npc":
			var st: Dictionary = _npc_state[data["id"]]
			var arrived: bool = (st["pos"] as Vector2).distance_to(st["target"]) < 0.3
			var face := Vector2.DOWN
			if arrived and st["fishing"]:
				face = Vector2(1.0 if st["facing"] == "E" else -1.0, 0.0)
			elif not arrived:
				face = ((st["target"] as Vector2) - (st["pos"] as Vector2)).normalized()
			if arrived and st["fishing"] and st["facing"] == "W":
				WorldPainter.rod_out(ci, st["pos"], st["facing"], _time)
			WorldPainter.person(ci, data["frames"], st["pos"], face, float(st["phase"]), not arrived)
			if arrived and st["fishing"] and st["facing"] == "E":
				WorldPainter.rod_out(ci, st["pos"], st["facing"], _time)
			# Anglers fish on in the rain and shopkeepers stand under their awning.
			if weather() == "rain" and not (arrived and st["fishing"]) and not area.shops.any(func(sh: Dictionary) -> bool: return (sh["pos"] as Vector2).distance_to(st["pos"]) < 2.0):
				WorldPainter.umbrella(ci, st["pos"], hash(data["id"]), float(st["phase"]), not arrived)
		"walker":
			var at: Dictionary = data[1]
			WorldPainter.person(ci, data[0]["frames"], at["pos"], at["facing"], at["phase"], true)
			if weather() == "rain":
				WorldPainter.umbrella(ci, at["pos"], int(data[0]["palette"]), at["phase"], true)
		"player":
			# No rod while walking: the angler carries it packed (owner, 2026-11-18).
			var f := walk.facing if walk.facing.length() > 0.01 else Vector2.DOWN
			WorldPainter.person(ci, _player_frames, walk.pos, f, _walk_phase, _moving)
			if weather() == "rain":
				WorldPainter.umbrella(ci, walk.pos, 1, _walk_phase, _moving)


# ------------------------------------------------------------------ controls

const TILE_W := 104.0


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	_hud_tint = CanvasModulate.new()
	_hud.add_child(_hud_tint)
	var back := _tile(tr("PROTO_BACK"), 0, "back", UiTheme.MIST)
	back.pressed.connect(func() -> void: closed.emit())
	var bag := _tile(tr("BAG_TITLE"), 1, "bag", UiTheme.APRICOT)
	bag.pressed.connect(func() -> void:
		_close_panels()
		_bag.open())
	var album := _tile(tr("ALBUM_TITLE"), 2, "album", UiTheme.BUTTER)
	album.pressed.connect(func() -> void:
		_close_panels()
		_album.open())
	# What is here, the wallet and the news, on chips from the top down.
	var column := UiTheme.chip_column(16.0)
	_hud.add_child(column)
	_prompt = UiTheme.chip(_label(24))
	column.add_child(_prompt)
	_wallet = UiTheme.chip(_label(20))
	column.add_child(_wallet)
	_toast = UiTheme.chip(_label(24), UiTheme.BUTTER)
	_toast.custom_minimum_size = Vector2(560, 0)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long line wraps instead of running off the screen
	_toast.visible = false
	column.add_child(_toast)
	# The arrow to the closest fishing place.
	_guide = Control.new()
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(26, 0), Vector2(-12, -18), Vector2(-4, 0), Vector2(-12, 18)])
	arrow.color = UiTheme.APRICOT
	_guide.add_child(arrow)
	var rim := Line2D.new()
	rim.points = PackedVector2Array([Vector2(26, 0), Vector2(-12, -18), Vector2(-4, 0), Vector2(-12, 18), Vector2(26, 0)])
	rim.width = 3.0
	rim.default_color = UiTheme.INK
	_guide.add_child(rim)
	_guide_label = UiTheme.chip(_label(20))
	_hud.add_child(_guide)
	_hud.add_child(_guide_label)
	# The stick pad under the left thumb.
	_pad = Panel.new()
	var ring := UiTheme.chip_box(Color(UiTheme.PEARL, 0.45))
	ring.border_color = Color(UiTheme.PEARL, 0.9)
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(140)
	_pad.add_theme_stylebox_override("panel", ring)
	_pad.anchor_top = 1.0
	_pad.anchor_bottom = 1.0
	_pad.offset_left = 16.0
	_pad.offset_right = 296.0
	_pad.offset_top = -296.0
	_pad.offset_bottom = -16.0
	_pad.gui_input.connect(_on_pad_input)
	_hud.add_child(_pad)
	_knob = Panel.new()
	var round := StyleBoxFlat.new()
	round.bg_color = UiTheme.PEARL
	round.border_color = UiTheme.SKY.darkened(0.15)
	round.set_border_width_all(4)
	round.set_corner_radius_all(40)
	_knob.add_theme_stylebox_override("panel", round)
	_knob.size = Vector2(80, 80)
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.add_child(_knob)
	_knob.position = _pad.size * 0.5 - _knob.size * 0.5
	_pad.resized.connect(_center_knob)
	# The action button under the right thumb, shown at a marker.
	_action = _button(tr("WORLD_FISH_HERE"), 26)
	_action.theme_type_variation = UiTheme.PRIMARY
	_action.anchor_left = 1.0
	_action.anchor_right = 1.0
	_action.anchor_top = 1.0
	_action.anchor_bottom = 1.0
	_action.offset_right = -16.0
	_action.offset_left = -316.0
	_action.offset_bottom = -16.0
	_action.offset_top = -216.0
	_action.visible = false
	_action.pressed.connect(act)
	_hud.add_child(_action)
	# The goal card under the Bag (R22; 2026-12-13): the level, its title and
	# the experience to the next, the next goal and how far to it, what opens
	# next (by level since 2026-12-18) and the quests taken.
	var card := PanelContainer.new()
	card.position = Vector2(16, 124)
	card.custom_minimum_size = Vector2(3.0 * TILE_W + 2.0 * 8.0, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := UiTheme.panel_box()
	face.bg_color = Color(UiTheme.PEARL, 0.93)
	face.set_content_margin_all(16.0)
	face.set_corner_radius_all(18)
	face.shadow_size = 6
	face.shadow_offset = Vector2(0, 3)
	card.add_theme_stylebox_override("panel", face)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	_rank_label = _card_label(col, 20, UiTheme.INK)
	_rank_bar = _card_bar(col, UiTheme.APRICOT)
	_next_goal = _card_label(col, 20, UiTheme.INK)
	_goal_bar = _card_bar(col, UiTheme.SEA_GLASS)
	_unlock_label = _card_label(col, 20, UiTheme.INK_SOFT)
	_journal = _card_label(col, 20, UiTheme.INK_SOFT)
	_hud.add_child(card)
	var local := Regulations.species_at(Db.database(), String(Db.record("spot", area.spot_id).get("jurisdiction", "")))
	_shop = ShopPanel.new()
	_shop.species = local
	_shop.legend = Legends.of_spot(Db.legends(), area.spot_id)
	_hud.add_child(_shop)
	_talk = TalkPanel.new()
	_talk.local_species = local
	_talk.quests = _quests
	_talk.spot = Db.record("spot", area.spot_id)
	_talk.legend = _shop.legend
	_talk.completed.connect(func(q: Dictionary, up: Dictionary) -> void:
		show_toast(tr("QUEST_DONE_TOAST") % tr(q["title_key"]), 4.0)
		if int(up["to"]) > int(up["from"]):
			celebrate_level(up))
	_hud.add_child(_talk)
	_bag = BagPanel.new()
	_bag.species = local
	_bag.levelled.connect(celebrate_level)
	_hud.add_child(_bag)
	_album = AlbumPanel.new()
	_hud.add_child(_album)
	_fanfare = AudioStreamPlayer.new()
	_fanfare.stream = CueSynth.make("level_up")
	_fanfare.bus = AudioBuses.EFFECTS
	add_child(_fanfare)
	# The time at this place, top right: a tap offers to wait for another
	# time of day (PRD F3).
	_clock = _button(clock_text(), 22)
	_clock.anchor_left = 1.0
	_clock.anchor_right = 1.0
	_clock.offset_left = -276.0
	_clock.offset_right = -16.0
	_clock.offset_top = 16.0
	_clock.offset_bottom = 96.0
	Instrument.dress(_clock, "clock", UiTheme.LILAC, false)
	_clock.pressed.connect(open_wait)
	_hud.add_child(_clock)
	_hud.move_child(_clock, _shop.get_index())   # under the panels, so it never covers their close key
	# What is biting here now, under the time.
	_guide_key = _button(tr("GUIDE_KEY"), 22)
	_guide_key.anchor_left = 1.0
	_guide_key.anchor_right = 1.0
	_guide_key.offset_left = -276.0
	_guide_key.offset_right = -16.0
	_guide_key.offset_top = 104.0
	_guide_key.offset_bottom = 168.0
	Instrument.dress(_guide_key, "fish", UiTheme.SKY, false)
	_guide_key.pressed.connect(func() -> void: guide_requested.emit())
	_hud.add_child(_guide_key)
	_hud.move_child(_guide_key, _shop.get_index())
	# How loud it is and how the phone's motion counts, under the guide.
	_settings_key = _button(tr("SET_BUTTON"), 22)
	_settings_key.anchor_left = 1.0
	_settings_key.anchor_right = 1.0
	_settings_key.offset_left = -276.0
	_settings_key.offset_right = -16.0
	_settings_key.offset_top = 176.0
	_settings_key.offset_bottom = 240.0
	Instrument.dress(_settings_key, "settings", UiTheme.MIST, false)
	_settings_key.pressed.connect(open_settings)
	_hud.add_child(_settings_key)
	_hud.move_child(_settings_key, _shop.get_index())
	_settings = SettingsSheet.of_profile()
	_hud.add_child(_settings)
	_wait = WaitPanel.new()
	_wait.chosen.connect(wait_for)
	_hud.add_child(_wait)


func _center_knob() -> void:
	if not _touching:
		_knob.position = _pad.size * 0.5 - _knob.size * 0.5


func _on_pad_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_touching = event.pressed
		if not _touching:
			_stick = Vector2.ZERO
			_center_knob()
			return
	elif not (event is InputEventScreenDrag or event is InputEventMouseMotion) or not _touching:
		return
	var offset: Vector2 = event.position - _pad.size * 0.5
	_stick = (offset / STICK_RADIUS).limit_length(1.0)
	_knob.position = _pad.size * 0.5 + _stick * STICK_RADIUS * 0.7 - _knob.size * 0.5


## A square key in the top left row: its sign over its word.
func _tile(text: String, place: int, glyph: String, tint: Color) -> Button:
	var b := Instrument.dress(_button(text, UiTheme.fit_size(text, TILE_W - 10.0, 20)), glyph, tint, true)
	b.position = Vector2(16.0 + place * (TILE_W + 8.0), 16.0)
	b.custom_minimum_size = Vector2(TILE_W, 96.0)
	_hud.add_child(b)
	return b


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	return b


func _build_debug() -> void:
	if not (OS.is_debug_build() or OS.has_feature("mera_debug")):
		return
	if not ResourceLoader.exists(DEBUG_MENU):
		return
	var menu: Control = (load(DEBUG_MENU) as GDScript).new(self)
	_hud.add_child(menu)
	for key: Button in [_clock, _guide_key, _settings_key]:   # the debug key takes the corner
		key.offset_left -= 136.0
		key.offset_right -= 136.0
