class_name AnglerPicker
extends ColorRect
## Who goes fishing (owner, 2026-12-24): six portraits over the title, the
## one worn now standing out. A newcomer picks before the first shore; later
## it is a key in the title's settings, with a way out. Portraits are made by
## tools/people/render_portraits.gd.

signal picked(figure: String)

const CARD := Vector2(184, 300)

var panel := PanelContainer.new()
var cards := {}   ## figure -> its card


func _init(worn: String = "", can_leave: bool = false) -> void:
	color = UiTheme.SHADE
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := Label.new()
	head.text = tr("ANGLER_PICK_TITLE")
	head.add_theme_font_size_override("font_size", 34)
	if can_leave:
		box.add_child(UiTheme.header(head, queue_free))
	else:
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for look: Dictionary in AnglerLook.LOOKS:
		var card := _card(look["figure"])
		if look["figure"] == worn:
			card.theme_type_variation = UiTheme.PRIMARY
		cards[look["figure"]] = card
		row.add_child(card)
	if not can_leave:
		var later := Label.new()
		later.text = tr("ANGLER_PICK_LATER")
		later.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		later.add_theme_color_override("font_color", UiTheme.INK_SOFT)
		later.add_theme_font_size_override("font_size", 20)
		box.add_child(later)


func _card(figure: String) -> Button:
	var card := Button.new()
	card.custom_minimum_size = CARD
	card.pressed.connect(func() -> void: picked.emit(figure))
	var view := TextureRect.new()
	view.texture = load(AnglerLook.portrait_path(figure))
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	return card
