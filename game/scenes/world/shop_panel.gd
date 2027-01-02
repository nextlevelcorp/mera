class_name ShopPanel
extends PanelContainer
## The fishmonger and the tackle shop of the world (roadmap R8) as one panel:
## the fishmonger lists the fish in the bag with what they fetch (an undersize
## fish is not bought and can be released); the tackle shop sells lures. All
## rules are Economy's; this only shows them and sends the player's choice.
## Reads and changes the save through Profile.

const ROWS_H := 360.0      ## the wares' own height, less when a clue stands above them
const STORY_W := 780.0
const STORY_SIZE := 21
const SEPARATION := 10

signal closed
signal changed   ## money or bag changed, so a HUD can refresh

var kind := ""
var species: Array = Db.database()["species"]   ## with the size rules of the place (Regulations.species_at)

var legend := {}   ## the named big fish of this place (Legends): the seller may tell of it

var _story: Label
var _title: Label
var _money: Label
var _tabs: HBoxContainer      ## the tackle shop's two counters
var show_gear := false        ## the rods' counter is open
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _all: Button              ## sells every fish; under the list, so it is always in sight
var _note: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(820, 0)
	box.add_theme_constant_override("separation", SEPARATION)
	add_child(box)
	_title = _label(30)
	box.add_child(UiTheme.header(_title, func() -> void:
		visible = false
		closed.emit()))
	_money = UiTheme.chip(_label(22), UiTheme.BUTTER)
	_money.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_money)
	_story = _label(STORY_SIZE, " ")
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.custom_minimum_size = Vector2(STORY_W, 0)
	box.add_child(UiTheme.chip(_story, UiTheme.LILAC))
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	box.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	_scroll.add_child(_rows)
	_all = _button(tr("SHOP_SELL_ALL"), 24)
	_all.theme_type_variation = UiTheme.PRIMARY
	_all.pressed.connect(func() -> void:
		var r := Economy.sell_all(Profile.save, Db.shop(), species)
		_after(tr(Plural.key("SHOP_SOLD", int(r["count"]))) % [int(r["count"]), Plural.text("MONEY_FMT", int(r["money"]))]))
	box.add_child(_all)
	_note = _label(20)
	box.add_child(_note)
	visible = false


## kind_id: "fishmonger" or "tackle".
func open(kind_id: String) -> void:
	kind = kind_id
	_note.text = ""
	visible = true
	_tell()
	_scroll.custom_minimum_size.y = rows_height(_story.text if _story.visible else "")
	_refresh()


## The seller's clue about the big fish of this place, once.
func _tell() -> void:
	var seller := String((legend.get("tellers", {}) as Dictionary).get("who" if kind == "fishmonger" else "how", ""))
	var clue := Legends.clue_from(legend, seller, Profile.save, [])
	_story.visible = clue != ""
	if clue == "":
		return
	Legends.hear(Profile.save, legend["id"], clue)
	Profile.flush()
	_story.text = story_text(legend, clue, Profile.save)


## The clue in the seller's words, and how much of the fish is known.
static func story_text(l: Dictionary, clue: String, save: Dictionary) -> String:
	var text := "%s\n%s" % [TalkPanel.clue_text(l, clue), TalkPanel.heard_text(l, save)]
	if clue == "who":
		text = "%s\n%s" % [TranslationServer.translate(l["name_key"]), text]   # the others say its name themselves
	return text


## The room the clue takes from the wares, so the panel stays on the screen.
static func story_height(text: String) -> float:
	if text == "":
		return 0.0
	var chip := UiTheme.chip_box().get_minimum_size()
	return ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, STORY_W - chip.x, STORY_SIZE).y + chip.y + SEPARATION


static func rows_height(text: String) -> float:
	return ROWS_H - story_height(text)


func _refresh() -> void:
	for row: Container in [_rows, _tabs]:
		for c in row.get_children():
			c.queue_free()
	var save := Profile.save
	_money.text = Plural.text("MONEY_FMT", Economy.money(save))
	_all.visible = false
	if kind == "fishmonger":
		_title.text = tr("SHOP_FISHMONGER")
		_fill_fishmonger(save)
		_scroll.custom_minimum_size.y = rows_height(_story.text if _story.visible else "") - (_all.get_combined_minimum_size().y + SEPARATION if _all.visible else 0.0)
	else:
		_title.text = tr("SHOP_TACKLE")
		for gear: bool in [false, true]:
			var tab := _button(tr("SHOP_TAB_GEAR" if gear else "SHOP_TAB_LURES"), 22)
			tab.custom_minimum_size.x = 220.0
			if gear == show_gear:
				tab.theme_type_variation = UiTheme.PRIMARY
			tab.pressed.connect(func() -> void:
				show_gear = gear
				_refresh())
			_tabs.add_child(tab)
		if show_gear:
			_fill_gear(save)
		else:
			_fill_tackle(save)


func _fill_fishmonger(save: Dictionary) -> void:
	var rows := Economy.bag_fish(save, Db.shop(), species)
	if rows.is_empty():
		_rows.add_child(_label(22, tr("SHOP_NO_FISH")))
		return
	var sellable := 0
	for row: Dictionary in rows:
		var name_text := "%s · %.0f cm · %.2f kg" % [tr(Db.record("species", row["species_id"])["name_key"]), row["length_cm"], row["weight_kg"]]
		var line := HBoxContainer.new()
		var info := _label(20, name_text if not row["undersize"] else "%s\n%s" % [name_text, tr("SHOP_UNDERSIZE")])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_child(info)
		var index: int = row["index"]
		if row["undersize"]:
			var release := _button(tr("SHOP_RELEASE"), 20)
			release.pressed.connect(func() -> void:
				Economy.release(Profile.save, index)
				_after())
			line.add_child(release)
		else:
			sellable += 1
			var sell := _button("%s · %s" % [tr("SHOP_SELL"), Plural.text("MONEY_FMT", int(row["value"]))], 20)
			sell.pressed.connect(func() -> void:
				Economy.sell(Profile.save, Db.shop(), species, index)
				_after())
			line.add_child(sell)
		_rows.add_child(line)
	_all.visible = sellable > 1


## The shop's lures and baits, each with its picture and what it is for, the
## ones for one rod under its name.
func _fill_tackle(save: Dictionary) -> void:
	var under := "-"
	for lure: Dictionary in Db.shop()["lures"]:
		var id: String = lure["id"]
		var item := Db.item(id)
		var shelf := String(item.get("rig", "leader" if item.has("rigs") else ""))   # "" is the bait, for the float and the bottom rig
		if shelf != under:
			under = shelf
			_rows.add_child(_label(22, tr({"": "SHOP_SHELF_BAIT", "leader": "SHOP_SHELF_LEADER"}.get(shelf, "RIG_SHORT_%s" % shelf.to_upper()))))
		_add_ware(save, lure, "[b]%s[/b] · %s" % [tr(Db.item(id)["name_key"]), tr("SHOP_OWNED") % Inventory.count(save, id)], tr(BaitScreen.tip_key(id)), Db.opens_at(save, shelf, id))


## The rods with their reels: for each rig the outfit one grade above the one
## in the bag, and what it gives over that one.
func _fill_gear(save: Dictionary) -> void:
	for rig: String in FightSetup.TACKLES:
		var grade := Gear.grade_of(save, rig)
		var have := tr("GEAR_HAVE") % tr(Gear.part(Db.database(), "rod", rig, grade)["name_key"])
		_rows.add_child(_label(20, have if grade < Gear.GRADES else have + " · " + tr("GEAR_BEST")))
		if grade == Gear.GRADES:
			continue
		var id := Gear.rod_id(rig, grade + 1)
		var g := Gear.gains(Db.constants(), Db.database(), rig, grade + 1)
		var level := Db.opens_at(save, rig, id)
		var reel := tr("GEAR_WITH") % tr(Gear.part(Db.database(), "reel", rig, grade + 1)["name_key"])
		_add_ware(save, {"id": id, "price": Economy.lure_price(Db.shop(), id)}, "[b]%s[/b]" % tr(Db.item(id)["name_key"]), reel + "\n" + tr("GEAR_GAINS") % [g["cast_m"], g["strike_s"], g["drag_kg"]], level)


## One thing for sale: its picture, words, and the key that buys it or the level that opens it.
func _add_ware(save: Dictionary, ware: Dictionary, title: String, about: String, level: int) -> void:
	var id: String = ware["id"]
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	var picture := TacklePicture.new(id, level > 0 and not Economy.is_gear(Db.shop(), id))   # an outfit to save for shows its colours
	picture.custom_minimum_size = Vector2(150, 72)
	line.add_child(picture)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_font_size_override("normal_font_size", 20)
	info.add_theme_font_size_override("bold_font_size", 22)
	info.text = "%s\n[color=#%s]%s[/color]" % [title, UiTheme.INK_SOFT.to_html(false), about]
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(info)
	var buy := _button(tr("UNLOCK_SHORT") % level if level > 0 else "%s · %s" % [tr("SHOP_BUY"), Plural.text("MONEY_FMT", int(ware["price"]))], 20)
	buy.custom_minimum_size.x = 190.0
	buy.disabled = level > 0 or Economy.money(save) < int(ware["price"])
	buy.pressed.connect(func() -> void:
		if not Economy.buy(Profile.save, Db.shop(), id):
			_note.text = tr("SHOP_POOR")
		_after())
	line.add_child(buy)
	_rows.add_child(line)


func _after(note: String = "") -> void:
	Profile.flush()
	if note != "":
		_note.text = note
	changed.emit()
	_refresh()


func _label(size: int, text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
	return l


func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, 72)
	return b
