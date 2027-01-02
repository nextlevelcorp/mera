class_name OpeningView
extends Control
## What a newcomer sees before the first cast (owner, 2026-12-13: the game had
## no start; 2026-12-24: it was three pages of text on a grey shade): the
## title's own picture comes along the shore, then close to the angler there,
## who lends their rig, and is whole again as the other shores come in. The
## words are the home's (Homes' intro), one line to a page.

signal ended

## Where the picture stands on each page: how much closer than whole, and the
## point in the middle (TitleScene.nearer, focus).
const SHOTS: Array[Dictionary] = [
	{"nearer": 1.5, "focus": Vector2(0.64, 0.46)},
	{"nearer": 2.0, "focus": Vector2(0.37, 0.56), "shows": "lure"},
	{"nearer": 1.0, "focus": Vector2(0.38, 0.5), "shows": "places"},
]
const MOVE_S := 1.6
const WORDS_W := 700.0
const TILE := Vector2(208, 117)     ## at most: more countries stand smaller
const ROW_W := 1200.0
const GAP := 14.0

var scene: TitleScene
var calm := ViewFeel.asked_for_calm()
var shores: Array[String] = []      ## a place of every country, their own first
var card := PanelContainer.new()
var places := HBoxContainer.new()
var lure := TacklePicture.new(FightSetup.lure_id(FishingScreen.FIRST_TRIP_RIG))
var words := Label.new()
var skip := Button.new()
var next := Button.new()
var _pages: Array = []
var _page := 0
var _over := false
var _shown_ms := 0
var _dots := Control.new()
var _move: Tween


func _init(home: Dictionary, a_scene: TitleScene) -> void:
	scene = a_scene
	_pages = _story_of(home)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_lay_places(home)
	places.set_anchors_preset(Control.PRESET_CENTER_TOP)
	places.grow_horizontal = Control.GROW_DIRECTION_BOTH
	places.offset_top = 150.0
	places.add_theme_constant_override("separation", int(GAP))
	places.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(places)
	_lay_card()


## The pages' texts, and where the picture stands on each (EndingView has
## its own).
func _story_of(home: Dictionary) -> Array:
	return home["intro"]


func _shots() -> Array[Dictionary]:
	return SHOTS


func _go_word() -> String:
	return tr("INTRO_GO")


## A shore of every country, the home first.
func _lay_places(home: Dictionary) -> void:
	var countries := MapModel.countries(Db.database()).filter(func(c: Dictionary) -> bool: return not (c["spots"] as Array).is_empty())
	var tile := TILE * minf(1.0, (ROW_W - GAP * (countries.size() - 1)) / (TILE.x * countries.size()))
	for c: Dictionary in countries:
		var ids: Array = (c["spots"] as Array).map(func(s: Dictionary) -> String: return s["id"])
		if ids.has(home["spot_id"]):
			shores.push_front(home["spot_id"])
			places.add_child(_tile(home["spot_id"], MapScreen.country_name(c), tile))
			places.move_child(places.get_child(-1), 0)
		else:
			shores.append(ids[0])
			places.add_child(_tile(ids[0], MapScreen.country_name(c), tile))


## At the bottom: the rig on the page that lends it, the words, and under
## them how far it is and the two keys.
func _lay_card() -> void:
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_bottom = -22.0
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	lure.custom_minimum_size = Vector2(150, 150)
	row.add_child(lure)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	row.add_child(box)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(WORDS_W, 0)
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", 25)
	box.add_child(words)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 12)
	box.add_child(keys)
	_dots.custom_minimum_size = Vector2(26.0 * _pages.size(), 0)
	_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dots.draw.connect(func() -> void:
		for i in _pages.size():
			_dots.draw_circle(Vector2(8.0 + 26.0 * i, _dots.size.y * 0.5), 7.0, UiTheme.APRICOT_EDGE if i == _page else UiTheme.LINE, true, -1.0, true))
	keys.add_child(_dots)
	skip.text = tr("INTRO_SKIP")
	skip.theme_type_variation = UiTheme.QUIET
	skip.custom_minimum_size = Vector2(150, 72)
	skip.pressed.connect(_end)
	keys.add_child(skip)
	next.theme_type_variation = UiTheme.PRIMARY
	next.custom_minimum_size = Vector2(240, 72)
	next.pressed.connect(_turn)
	keys.add_child(next)


## A shore with a name under it.
func _tile(spot_id: String, under: String, px: Vector2) -> Control:
	var tile := VBoxContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_constant_override("separation", 8)
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = px
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture = load(MapScreen.PLACES + spot_id + ".webp")
	var round_off := ShaderMaterial.new()
	round_off.shader = preload("res://scenes/map/round_corners.gdshader")
	round_off.set_shader_parameter("size_px", px)
	picture.material = round_off
	tile.add_child(picture)
	var place := Label.new()
	place.text = under
	place.add_theme_font_size_override("font_size", UiTheme.LEAST)
	tile.add_child(UiTheme.chip(place))
	return tile


func show_page(i: int) -> void:
	_page = i
	words.text = tr(String(_pages[i]))
	words.size.x = WORDS_W
	next.text = _go_word() if i == _pages.size() - 1 else tr("INTRO_NEXT")
	var shot := _shots()[i]
	lure.visible = shot.get("shows", "") == "lure"
	words.custom_minimum_size.x = WORDS_W if lure.visible else WORDS_W + 174.0   # the keys stay where they are
	_shown_ms = Time.get_ticks_msec()
	places.visible = shot.get("shows", "") == "places"
	_dots.queue_redraw()
	if _move != null:
		_move.kill()
	if calm or not is_inside_tree():
		scene.nearer = shot["nearer"]
		scene.focus = shot["focus"]
		return
	words.modulate.a = 0.0
	create_tween().tween_property(words, "modulate:a", 1.0, 0.4)
	_move = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move.tween_property(scene, "nearer", shot["nearer"], MOVE_S)
	_move.tween_property(scene, "focus", shot["focus"], MOVE_S)
	if places.visible:   # one country after the other
		for n in places.get_child_count():
			var tile: Control = places.get_child(n)
			tile.modulate.a = 0.0
			_move.tween_property(tile, "modulate:a", 1.0, 0.35).set_delay(0.5 + 0.18 * n)


func _turn() -> void:
	if _page == _pages.size() - 1:
		_end()
	elif not _over:
		show_page(_page + 1)


## A tap anywhere turns the page too, but not one that came with the last.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() - _shown_ms > 400:
		_turn()


func _end() -> void:
	if not _over:   # a second tap finds it over
		_over = true
		ended.emit()
