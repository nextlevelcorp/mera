class_name PassageView
extends CanvasLayer
## Between two views (owner, 2026-12-24: going from the street to the water
## looked like a freeze): the water of the place ahead, seen from the side
## (WaterColumn), with a float that crosses it as the view behind is made,
## and what is biting there now with the bait for it. The work comes in steps
## with a frame between them, so the float keeps moving.

const LEAST_S := 1.4       ## shown at least this long, so it can be read
const FADE_S := 0.35

var column := WaterColumn.new()
var _place := Label.new()
var _when := Label.new()
var _tip := Label.new()
var _wait := Label.new()
var _began := 0
var _root := Control.new()


func _init() -> void:
	layer = 88   # under the still of the view that is left (Main), over the views
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.progress = 0.0
	column.clear_of = [Rect2(0.18, 0.82, 0.64, 0.18)]   # the card below
	_root.add_child(column)
	_place.add_theme_font_size_override("font_size", 44)
	_place.position = Vector2(48, 22)
	_when.add_theme_font_size_override("font_size", 22)
	_when.position = Vector2(50, 78)
	for l: Label in [_place, _when]:
		_root.add_child(l)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_bottom = -22.0
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	for l: Label in [_tip, _wait]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(l)
	_tip.add_theme_font_size_override("font_size", 23)
	_wait.add_theme_font_size_override("font_size", 20)
	_wait.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	_root.add_child(card)


## The place ahead. position_id: where on it, empty for its deepest place.
func show_place(spot: Dictionary, position_id: String, conditions: Dictionary) -> void:
	var where := Almanac.deepest(spot)
	for p: Dictionary in spot["positions"]:
		if p["id"] == position_id:
			where = p
	var slot := String(conditions.get("slot", "day"))
	var month := int(conditions.get("month", 1))
	var a := Almanac.today(Db.database(), Db.constants(), spot, month, slot, String(conditions.get("weather", "clear")))
	if not is_inside_tree():   # on the screen it fills it by its anchors
		column.size = Vector2(1280, 720)
	column.show_place(spot, where, slot, a["species"], 7)
	_place.text = tr(String(spot["name_key"]))
	_when.text = "%s, %s" % [tr("SLOT_%s" % slot.to_upper()), tr("MONTH_%d" % month)]
	var ink := UiTheme.PEARL if slot == "night" else UiTheme.INK
	_place.add_theme_color_override("font_color", ink)
	_when.add_theme_color_override("font_color", ink)
	_tip.text = ""
	# On the first trip a sabiki is on the rod (FishingScreen.pick_rig): a fish
	# that takes it, not the likeliest one with another bait.
	var first_trip := (Profile.save.get("log", {}) as Dictionary).is_empty()
	for f: Dictionary in column.fish if first_trip else column.fish.slice(0, 1):
		var sp := Db.record("species", f["species_id"])
		var baits := Baiting.best_for(Db.database(), Db.constants(), sp, func(o: Dictionary) -> bool: return first_trip and o["item_id"] != FightSetup.lure_id(FishingScreen.FIRST_TRIP_RIG))
		if not baits.is_empty():
			var use := in_bag(baits, Profile.save)
			column.bait = use["item_id"]
			_tip.text = tr("PASSAGE_TIP") % [tr(sp["name_key"]), tr(use["name_key"])]
			break
	_tip.visible = _tip.text != ""
	_wait.text = tr("PASSAGE_WAIT")
	_began = Time.get_ticks_msec()


## Over the same water, on the way into the angler's hut on its shore
## (HutScreen): after show_place.
func show_hut(save: Dictionary, level: int) -> void:
	_place.text = tr("MAIN_HUT")
	_tip.text = tr("HUT_EMPTY") if Hut.tank(save).is_empty() else HutScreen.room_text(save, level)
	_tip.visible = true
	_wait.text = tr("PASSAGE_WAIT_HUT")


## The best bait the player has, else the best there is.
static func in_bag(baits: Array[Dictionary], save: Dictionary) -> Dictionary:
	for b: Dictionary in baits:
		if Inventory.count(save, b["item_id"]) > 0:
			return b
	return baits[0]


## Does the work, a frame (or more, when drawing it is work too) after each
## step. from..to: the part of the way the float covers meanwhile.
func run(steps: Array[Callable], from: float, to: float) -> void:
	for i in steps.size():
		steps[i].call()
		column.progress = lerpf(from, to, float(i + 1) / steps.size())
		await get_tree().process_frame


## The rest of the shortest time, then it fades and goes.
func leave() -> void:
	var left := LEAST_S - (Time.get_ticks_msec() - _began) / 1000.0
	var t := create_tween()
	t.tween_property(column, "progress", 1.0, maxf(left, 0.15))
	await t.finished
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := create_tween()
	f.tween_property(_root, "modulate:a", 0.0, FADE_S)
	f.tween_callback(queue_free)
