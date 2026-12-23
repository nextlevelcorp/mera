class_name PhotoView
extends Control
## The photo mode (owner, 2026-12-23: "photograph the fish from any angle and
## share it"). It opens from the result of a landed fish. The frame shows
## what the picture will hold; a finger goes round the angler, two come
## nearer, a key changes the pose and the round key takes the picture, which
## comes out as a print to share, save or take again. The scene is PhotoShot,
## the print PhotoPrint; the game sends nothing itself (CardShare).

signal closed
signal shutter                             ## the picture is taken: the click and the buzz are the screen's

const FRAME_SHARE := 0.86                  ## the frame's height as a share of the screen's
const FLASH_S := 0.35
const COLUMN := 168.0                      ## the keys' column on the right
const PRINT_SHARE := 0.74

var shot: PhotoShot
var info := {}
var can_share := false
var _printed: Image
var _busy := false
var _flash := 0.0
var _fingers := {}
var _hint: Label
var _keys: VBoxContainer
var _shutter: Button
var _print: TextureRect
var _after: HBoxContainer
var _give: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var back := Button.new()
	back.theme_type_variation = UiTheme.HUD_KEY
	back.position = Vector2(16, 16)
	back.custom_minimum_size = Vector2(88, 80)
	back.tooltip_text = tr("FISH_CLOSE")
	back.pressed.connect(close)
	var cross := Instrument.new(Instrument.Kind.GLYPH)
	cross.glyph = "close"
	back.add_child(cross)
	add_child(back)
	_hint = UiTheme.chip(Label.new())
	_hint.text = tr("PHOTO_HINT")
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -64.0
	add_child(_hint)
	_keys = VBoxContainer.new()
	_keys.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_keys.grow_vertical = Control.GROW_DIRECTION_BOTH
	_keys.offset_left = -COLUMN + 8.0
	_keys.offset_right = -16.0
	_keys.add_theme_constant_override("separation", 28)
	add_child(_keys)
	_shutter = Button.new()
	_shutter.custom_minimum_size = Vector2(128, 128)
	_shutter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shutter.tooltip_text = tr("PHOTO_TAKE")
	for state: String in ["normal", "hover", "pressed", "focus"]:
		_shutter.add_theme_stylebox_override(state, _round_key(state))
	_shutter.pressed.connect(take)
	_keys.add_child(_shutter)
	_keys.add_child(_key("PHOTO_POSE", func() -> void: shot.next_pose()))
	_print = TextureRect.new()
	_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_print.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print.visible = false
	add_child(_print)
	_after = HBoxContainer.new()
	_after.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_after.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_after.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_after.offset_bottom = -20.0
	_after.add_theme_constant_override("separation", 20)
	_after.visible = false
	add_child(_after)
	var once_more := _key("PHOTO_AGAIN", again)
	once_more.custom_minimum_size.x = 220.0
	_after.add_child(once_more)
	_give = _key("PHOTO_SAVE", hand_over)
	_give.theme_type_variation = UiTheme.PRIMARY
	_give.custom_minimum_size.x = 300.0
	_after.add_child(_give)
	resized.connect(_place_print)


func _key(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = tr(text)
	b.custom_minimum_size = Vector2(144, 84)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(on_press)
	return b


## The shutter: a white disc in a ring, as on a camera.
static func _round_key(state: String) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = UiTheme.APRICOT if state == "pressed" else UiTheme.PEARL
	b.border_color = Color(UiTheme.PEARL, 0.55)
	b.set_border_width_all(12)
	b.set_corner_radius_all(64)
	b.corner_detail = 20
	b.border_blend = false
	b.shadow_color = Color(UiTheme.INK, 0.35)
	b.shadow_size = 6
	return b


## scene: a PhotoShot already in the 3D scene; card: CatchCard.info_of.
func open(scene: PhotoShot, card: Dictionary, sheet: bool) -> void:
	shot = scene
	info = card
	can_share = sheet
	visible = true
	again()


func is_open() -> bool:
	return visible


func close() -> void:
	if _busy:
		return
	visible = false
	closed.emit()


## Back to the frame, for another picture.
func again() -> void:
	_printed = null
	_print.visible = false
	_after.visible = false
	_keys.visible = true
	_hint.visible = true
	queue_redraw()


## What the picture will hold, on the screen: three by two, in the middle.
static func frame(view: Vector2) -> Rect2:
	var tall := view.y * FRAME_SHARE
	var wide := tall * PhotoPrint.PICTURE.x / float(PhotoPrint.PICTURE.y)
	return Rect2((view - Vector2(wide, tall)) * 0.5, Vector2(wide, tall))


func take() -> void:
	if _busy or shot == null or _printed != null:
		return
	_busy = true
	_flash = 1.0
	_keys.visible = false
	_hint.visible = false
	shutter.emit()
	var raw: Image = await shot.picture(PhotoPrint.PICTURE, FRAME_SHARE)
	_printed = await PhotoPrint.render(self, raw, info)
	_print.texture = ImageTexture.create_from_image(_printed)
	_give.text = tr("PHOTO_SHARE") if can_share else tr("PHOTO_SAVE")
	_print.visible = true
	_after.visible = true
	_place_print()
	_print.scale = Vector2.ONE * 0.86
	_print.rotation = 0.06
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_print, "scale", Vector2.ONE, 0.4)
	t.tween_property(_print, "rotation", 0.0, 0.4)
	_busy = false
	queue_redraw()


## The print to the share sheet, or saved.
func hand_over() -> void:
	if _printed == null:
		return
	var file := String(info["file"]).replace(".png", "-photo.jpg")
	if not CardShare.hand_over(_printed, file, CatchCard.share_text(info), can_share):
		_give.text = tr("PHOTO_SAVED")


func _place_print() -> void:
	var tall := size.y * PRINT_SHARE
	_print.size = Vector2(tall * PhotoPrint.SIZE.x / PhotoPrint.SIZE.y, tall)
	_print.position = Vector2((size.x - _print.size.x) * 0.5, 22.0)
	_print.pivot_offset = _print.size * 0.5


func step(delta: float) -> void:
	shot.step(delta)
	if _flash > 0.0:
		_flash = maxf(_flash - delta / FLASH_S, 0.0)
		queue_redraw()


func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	if _printed != null:
		draw_rect(whole, UiTheme.SHADE)
	else:
		var f := frame(size)
		var dim := Color(UiTheme.INK, 0.45)
		draw_rect(Rect2(0, 0, size.x, f.position.y), dim)
		draw_rect(Rect2(0, f.end.y, size.x, size.y - f.end.y), dim)
		draw_rect(Rect2(0, f.position.y, f.position.x, f.size.y), dim)
		draw_rect(Rect2(f.end.x, f.position.y, size.x - f.end.x, f.size.y), dim)
		var arm := 44.0
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var at := f.position + f.size * c
			var dir := Vector2(1.0 - 2.0 * c.x, 1.0 - 2.0 * c.y)
			draw_polyline(PackedVector2Array([at + Vector2(0, arm * dir.y), at, at + Vector2(arm * dir.x, 0)]), UiTheme.PEARL, 4.0, true)
	if _flash > 0.0:
		draw_rect(whole, Color(1, 1, 1, _flash * _flash))


## One finger or the mouse goes round, two fingers or the wheel come nearer.
func _gui_input(event: InputEvent) -> void:
	if shot == null or _printed != null:
		return
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			_fingers[t.index] = t.position
		else:
			_fingers.erase(t.index)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if _fingers.size() == 2 and _fingers.has(d.index):
			for i: int in _fingers:
				if i != d.index:
					shot.closer(d.position.distance_to(_fingers[i]) / maxf((_fingers[d.index] as Vector2).distance_to(_fingers[i]), 1.0))
		_fingers[d.index] = d.position
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and _fingers.size() < 2:
		shot.drag((event as InputEventMouseMotion).relative / size.y)
	elif event is InputEventMouseButton and event.pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
			shot.closer(1.12)
		elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
			shot.closer(1.0 / 1.12)
