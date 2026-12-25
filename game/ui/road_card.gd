class_name RoadCard
extends PanelContainer
## The three things the old hand asked (Story), over the title: a picture,
## what to do, how far it is, and a tap that goes where it is done.

signal go(step: String)
signal closed

const WIDE := 860.0
const PICTURE := Vector2(132, 74)

var keys := {}   ## step id -> Button


func _init(home: Dictionary, save: Dictionary) -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDE
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var head := Label.new()
	head.text = tr(home["story"]["key"])
	head.add_theme_font_size_override("font_size", 30)
	box.add_child(UiTheme.header(head, func() -> void: closed.emit()))
	var ask := Label.new()
	ask.text = tr(home["story"]["ask"])
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ask.custom_minimum_size.x = WIDE
	ask.add_theme_font_size_override("font_size", 23)
	box.add_child(ask)
	var own := {}
	for l: Dictionary in Db.legends():
		if l["id"] == Story.own_fish(home):
			own = l
	for s: Dictionary in Story.steps(save, Db.constants()):
		var id := String(s["id"])
		var words := tr("STORY_STEP_" + id.to_upper())
		if id == "own":
			words = words % tr(own["name_key"])
		var picture: Texture2D = null
		match id:
			"year":
				var month := int(Time.get_date_dict_from_system()["month"])
				picture = FishPicture.held_by(self, YearLessons.of_month(Db.year(), month)["species_id"])
			"shores":
				picture = load(MapScreen.PLACES + "genova_corso_italia.webp")
			"own":
				picture = FishPicture.held_by(self, own["species"])
		var key := _row(picture, words, s)
		key.pressed.connect(func() -> void: go.emit(id))
		keys[id] = key
		box.add_child(key)


func _row(picture: Texture2D, words: String, step: Dictionary) -> Button:
	var done: bool = step["value"] >= step["target"]
	var key := Button.new()
	key.custom_minimum_size = Vector2(WIDE, 104)
	key.disabled = done
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_child(row)
	var view := TextureRect.new()
	view.texture = picture
	view.custom_minimum_size = PICTURE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(view)
	var text := Label.new()
	text.text = words
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 23)
	row.add_child(text)
	var far := Label.new()
	far.text = tr("STORY_STEP_DONE") if done else "%d / %d" % [step["value"], step["target"]]
	far.add_theme_font_size_override("font_size", 22)
	far.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(UiTheme.chip(far, UiTheme.SEA_GLASS if done else UiTheme.BUTTER))
	return key
