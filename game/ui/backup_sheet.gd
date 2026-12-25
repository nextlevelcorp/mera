class_name BackupSheet
extends PanelContainer
## The save as a code (owner, 2026-12-24): copy it or keep it as a file, and
## bring one from another phone. What a code holds is shown beside what is on
## this phone before anything is replaced, and the replaced save can be
## brought back. The code is SaveCode's, the writing Profile's.

signal replaced   ## another save is in place: every word and number is old

var question := VBoxContainer.new()
var take := Button.new()
var keep := Button.new()
var answer := Label.new()
var steps := Label.new()   ## an iPhone's browser: how to keep the save from being erased (HomeScreen)
var _keys := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _here := Label.new()
var _found := Label.new()
var _undo: Button
var _offered := {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	_rows.custom_minimum_size.x = 720.0
	_rows.add_theme_constant_override("separation", 12)
	add_child(_rows)
	var title := _words(Label.new(), 30)
	title.text = tr("BACKUP_TITLE")
	_rows.add_child(UiTheme.header(title, func() -> void: visible = false))
	_rows.add_child(_words(steps, 22))
	_rows.add_child(_words(_here, 22))
	_rows.add_child(_keys)
	_rows.add_child(question)
	_rows.add_child(_words(answer, 22))
	for box: VBoxContainer in [_keys, question]:
		box.add_theme_constant_override("separation", 12)
	_row("BACKUP_TAKE", [_ask_key("BACKUP_COPY", func() -> void: SaveTransfer.copy(SaveCode.encode(Profile.save))), _key("BACKUP_FILE", _download) if SaveTransfer.has_files() else null])
	_row("BACKUP_BRING", [_ask_key("BACKUP_PASTE", func() -> void: SaveTransfer.ask_paste(tr("BACKUP_ASK"))), _ask_key("BACKUP_OPEN", SaveTransfer.ask_file) if SaveTransfer.has_files() else null])
	_undo = _key("BACKUP_UNDO", func() -> void: _ask(Profile.before()))
	_undo.theme_type_variation = UiTheme.QUIET
	_keys.add_child(_undo)
	question.add_child(_words(_found, 26))
	var warning := _words(Label.new(), 22)
	warning.text = tr("BACKUP_REPLACES")
	question.add_child(warning)
	take = _key("BACKUP_YES", func() -> void:
		Profile.replace(_offered)
		visible = false
		replaced.emit())
	take.theme_type_variation = UiTheme.PRIMARY
	keep = _key("BACKUP_NO", func() -> void: show_question(false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(keep)
	row.add_child(take)
	question.add_child(row)
	show_question(false)
	set_process(false)
	visible = false


func open() -> void:
	answer.text = ""
	steps.visible = HomeScreen.missing()
	if steps.visible:
		steps.text = "\n".join([tr("KEEP_WHY"), "1. " + tr("KEEP_COPY") % tr("BACKUP_COPY"), "2. " + tr("KEEP_ADD"), "3. " + tr("KEEP_PASTE") % [tr("SET_BUTTON"), tr("BACKUP_KEY"), tr("BACKUP_PASTE")]])
	_rows.custom_minimum_size.x = 1040.0 if steps.visible else 720.0
	show_question(false)
	visible = true


## Reads a text for a code and, when it holds one, asks the player.
func offer(text: String) -> void:
	var read := SaveCode.decode(text)
	if read["status"] == SaveCode.WHOLE:
		_ask(read["save"])
	else:
		answer.text = tr("BACKUP_NEWER" if read["status"] == SaveCode.NEWER else "BACKUP_DAMAGED")


func show_question(on: bool) -> void:
	question.visible = on
	_keys.visible = not on
	_undo.visible = not Profile.before().is_empty()
	_here.text = tr("BACKUP_HERE") % _summary(Profile.save)


func _process(_delta: float) -> void:
	var got := SaveTransfer.take()
	if got == "":
		return
	set_process(false)
	match got:
		SaveTransfer.COPIED:
			answer.text = tr("KEEP_COPIED" if steps.visible else "BACKUP_COPIED")
		SaveTransfer.REFUSED:
			answer.text = tr("BACKUP_REFUSED")
		_:
			offer(got)


func _ask(save: Dictionary) -> void:
	_offered = save
	_found.text = tr("BACKUP_FOUND") % _summary(save)
	answer.text = ""
	show_question(true)


func _download() -> void:
	SaveTransfer.download(SaveCode.encode(Profile.save), Time.get_date_string_from_system())
	answer.text = tr("BACKUP_SAVED")


func _summary(save: Dictionary) -> String:
	var h := SaveCode.holds(save, Db.goals(), Db.constants())
	var text := tr("BACKUP_HOLDS") % [h["level"], h["fish"], h["species"]]
	return text if h["last_day"] == "" else "%s · %s" % [text, tr("BACKUP_LAST_DAY") % h["last_day"]]


func _row(heading: String, keys: Array) -> void:
	var head := _words(Label.new(), 22)
	head.text = tr(heading)
	_keys.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for key: Variant in keys:
		if key != null:
			row.add_child(key)
	_keys.add_child(row)


func _key(text: String, on_tap: Callable) -> Button:
	var key := Button.new()
	key.text = tr(text)
	key.custom_minimum_size = Vector2(0, 72)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.add_theme_font_size_override("font_size", 22)
	key.pressed.connect(on_tap)
	return key


## A key for something the browser does as the finger lifts (SaveTransfer).
func _ask_key(text: String, ask: Callable) -> Button:
	var key := _key(text, func() -> void:
		SaveTransfer.lift()
		set_process(true))
	key.button_down.connect(ask)
	return key


func _words(l: Label, font_size: int) -> Label:
	l.add_theme_font_size_override("font_size", font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
