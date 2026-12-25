class_name EndingView
extends OpeningView
## The end of the game's story (Story, 2026-12-24), told as the opening was:
## the old hand at the rail at dawn, the rig that was lent and is now handed
## on, the shores whose big fish the player landed, and what they fished in
## numbers. After it the game goes on as before.

const LAST: Array[Dictionary] = [
	{"nearer": 1.5, "focus": Vector2(0.37, 0.5)},
	{"nearer": 2.0, "focus": Vector2(0.37, 0.56), "shows": "lure"},
	{"nearer": 1.0, "focus": Vector2(0.38, 0.5), "shows": "places"},
	{"nearer": 1.0, "focus": Vector2(0.38, 0.5), "shows": "numbers"},
]
const TILES := 5   ## the home and STORY_SHORES more: all that ask for the end have landed these

var save: Dictionary
var numbers := HBoxContainer.new()


func _init(home: Dictionary, a_scene: TitleScene, a_save: Dictionary) -> void:
	save = a_save
	super(home, a_scene)
	numbers.set_anchors_preset(Control.PRESET_CENTER_TOP)
	numbers.grow_horizontal = Control.GROW_DIRECTION_BOTH
	numbers.offset_top = 170.0
	numbers.add_theme_constant_override("separation", 16)
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row: Array in numbers_of(save):
		numbers.add_child(_number(row[0], row[1]))
	add_child(numbers)


func _story_of(home: Dictionary) -> Array:
	return home["story"]["pages"]


func _shots() -> Array[Dictionary]:
	return LAST


func _go_word() -> String:
	return tr("STORY_GO")


## The shores whose named fish were landed, each with its fish's name, the
## home's first.
func _lay_places(home: Dictionary) -> void:
	var landed := Db.legends().filter(func(l: Dictionary) -> bool: return Legends.is_caught(save, l["id"]))
	landed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["spot"] == home["spot_id"] and b["spot"] != home["spot_id"])
	for l: Dictionary in landed.slice(0, TILES):
		shores.append(l["spot"])
		places.add_child(_tile(l["spot"], tr(l["name_key"]), TILE))


func show_page(i: int) -> void:
	numbers.visible = _shots()[i].get("shows", "") == "numbers"
	super(i)


## [[the number, what it counts]]: the fish landed, the kinds, the days
## fished and the heaviest fish.
static func numbers_of(a_save: Dictionary) -> Array[Array]:
	var log: Dictionary = a_save.get("log", {})
	var best := ""
	for id: String in log:
		if best == "" or float(log[id]["best_weight_kg"]) > float(log[best]["best_weight_kg"]):
			best = id
	var out: Array[Array] = [
		[str(int((a_save.get("stats", {}) as Dictionary).get("fish_landed", 0))), TranslationServer.translate("STORY_FISH")],
		[str(log.size()), TranslationServer.translate("STORY_KINDS")],
		[str(int(Streak.of(a_save)["total"])), TranslationServer.translate("STORY_DAYS")],
	]
	if best != "":
		out.append([TranslationServer.translate("STORY_KG") % float(log[best]["best_weight_kg"]), TranslationServer.translate("STORY_HEAVIEST") % TranslationServer.translate(Db.record("species", best)["name_key"])])
	return out


func _number(value: String, of: String) -> Control:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	tile.add_child(box)
	for line: Array in [[value, 46], [of, 20]]:
		var l := Label.new()
		l.text = line[0]
		l.custom_minimum_size.x = 190.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if line[1] == 20 else TextServer.AUTOWRAP_OFF
		l.add_theme_font_size_override("font_size", line[1])
		box.add_child(l)
	return tile
