class_name MapScreen
extends Control
## The map (roadmap R17, owner decision D6; one living chart since
## 2026-12-23): the whole coast at once, a tab per country that the view flies
## to, and every place as a small picture of its own street with a ring that
## fills with the species found there. Tapping a place opens its card: what
## lives there, what runs this week, who waits for the player, and "Fish
## here", which flies in and emits spot_chosen(spot_id). SeaChart draws the
## chart and moves the view; what a place has to tell is MapModel.place_state.

signal spot_chosen(spot_id: String)
signal closed

const PLACES := "res://assets/map/places/"
const PIN_R := 32.0                 ## a place's picture on a country's chart
const FAR_PIN_R := 20.0             ## and seen from afar
const KEYS_H := 92.0                ## the row of the countries' keys, with its margin
const FAR_SCALE := 60.0             ## px per degree: below it the whole coast is in view
const NEAREST := 150.0               ## px per degree on a country's chart: nearer, the relief blurs
const CARD_W := 392.0
const FLY_S := 1.1
const FISH_PER_ROW := 5
## Where a country's name stands, [lat, lon], clear of its places (design fill).
const NAMES := {"TR": [38.9, 34.0], "GR": [36.0, 21.3], "IT": [42.7, 12.6], "ES": [40.1, -3.6], "PT": [41.0, -8.0], "IC": [29.6, -17.6], "FR": [46.4, 2.6], "MQ": [17.0, -61.0]}

var country := ""            ## "" with the whole coast in view
var selected := ""           ## the place whose card is open
var chart: SeaChart
var _title: Label
var _hint: Label
var _tabs: HBoxContainer
var _pins: Control
var _info: PanelContainer
var _picture: TextureRect
var _info_text: RichTextLabel
var _fish: GridContainer
var _go: Button
var _back: Button
var _veil: ColorRect
var _t := 0.0
var _leaving := -1.0         ## seconds since "Fish here", < 0 while staying
var _state := {}             ## spot id -> MapModel.place_state
var _roads: Array = []       ## the coach lines, [spot id, spot id]
var _pressed_at := Vector2.INF
var _size_seen := Vector2.ZERO


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	chart = SeaChart.new()
	chart.gui_input.connect(_on_chart_input)
	chart.moved_by_hand.connect(func() -> void: _pressed_at = Vector2.INF)
	add_child(chart)
	_pins = _layer(Control.new())
	_pins.draw.connect(_draw_pins)
	var head := UiTheme.chip_column(18.0)
	add_child(head)
	_title = UiTheme.chip(_label(28))
	_hint = UiTheme.chip(_label(20))
	head.add_child(_title)
	head.add_child(_hint)
	_tabs = HBoxContainer.new()
	_tabs.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tabs.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tabs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tabs.offset_bottom = -20.0
	_tabs.add_theme_constant_override("separation", 10)
	add_child(_tabs)
	add_child(_build_card())
	_back = Instrument.back_key(back)
	add_child(_back)
	_veil = _layer(ColorRect.new())
	_veil.color = Color(UiTheme.PEARL, 0.0)


## The place's card, at the right.
func _build_card() -> PanelContainer:
	_info = PanelContainer.new()
	_info.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_info.grow_vertical = Control.GROW_DIRECTION_BOTH
	_info.offset_right = -20.0
	_info.visible = false
	var frame := UiTheme.panel_box()
	frame.set_content_margin_all(18.0)
	_info.add_theme_stylebox_override("panel", frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(CARD_W - 36.0, 0)
	box.add_theme_constant_override("separation", 10)
	_info.add_child(box)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(0, 150)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var round_off := ShaderMaterial.new()
	round_off.shader = preload("res://scenes/map/round_corners.gdshader")
	round_off.set_shader_parameter("size_px", Vector2(CARD_W - 36.0, 150.0))
	_picture.material = round_off
	box.add_child(_picture)
	_info_text = RichTextLabel.new()
	_info_text.bbcode_enabled = true
	_info_text.fit_content = true
	_info_text.scroll_active = false
	_info_text.custom_minimum_size = Vector2(CARD_W - 36.0, 0)
	_info_text.add_theme_font_size_override("normal_font_size", 20)
	_info_text.add_theme_font_size_override("bold_font_size", 26)
	box.add_child(_info_text)
	_fish = GridContainer.new()
	_fish.columns = FISH_PER_ROW
	_fish.add_theme_constant_override("h_separation", 4)
	_fish.add_theme_constant_override("v_separation", 0)
	box.add_child(_fish)
	_go = Button.new()
	_go.text = tr("MAP_FISH_HERE")
	_go.theme_type_variation = UiTheme.PRIMARY
	_go.custom_minimum_size = Vector2(0, 76)
	_go.add_theme_font_size_override("font_size", 26)
	_go.pressed.connect(_leave)
	box.add_child(_go)
	return _info


func _ready() -> void:
	open_countries()


## The whole coast.
func open_countries() -> void:
	country = ""
	_title.text = tr("MAP_TITLE")
	_hint.text = tr("MAP_HINT")
	_close_card()
	if _tabs.get_child_count() == 0:
		_read_places()
		_build_tabs()
	_mark_tab()
	chart.go(_whole_view(), 0.0 if _size_seen == Vector2.ZERO else FLY_S)


## A country's own chart.
func open_country(code: String) -> void:
	country = code
	_close_card()
	for c: Dictionary in MapModel.countries(Db.database()):
		if c["country"] == code:
			_title.text = tr(c["name_key"])
			_hint.text = tr("MAP_RULES_READ") if c["official"] else tr("MAP_RULES_UNOFFICIAL")
	_mark_tab()
	chart.go(_country_view(), FLY_S)


## Opens a place's card.
func select(spot_id: String) -> void:
	selected = spot_id
	var spot := MapModel.spot(Db.database(), spot_id)
	var state: Dictionary = _state.get(spot_id, {"found": 0, "total": 0, "quests": [], "event": {}})
	_picture.texture = _picture_of(spot_id)
	_info_text.text = _card_text(spot, state)
	for c in _fish.get_children():
		_fish.remove_child(c)
		c.queue_free()
	var log: Dictionary = Profile.save.get("log", {})
	for e: Dictionary in spot.get("species", []):
		var id := String(e["species_id"])
		var cell := Control.new()
		cell.custom_minimum_size = Vector2((CARD_W - 36.0) / FISH_PER_ROW - 4.0, 32.0)
		cell.tooltip_text = tr(Almanac._species(Db.database(), id)["name_key"])
		cell.add_child(FishPicture.make(id, cell.custom_minimum_size * 0.5, 54.0, Color.TRANSPARENT if log.has(id) else Color(UiTheme.INK_SOFT, 0.45)))
		_fish.add_child(cell)
	_info.visible = true
	_tabs.visible = false
	_info.reset_size()
	if is_inside_tree():
		chart.go(_country_view(), FLY_S * 0.6)


func _card_text(spot: Dictionary, state: Dictionary) -> String:
	var soft := UiTheme.INK_SOFT.to_html(false)
	var lines: Array[String] = ["[b]%s[/b]" % tr(spot["name_key"]),
		"[color=#%s]%s · %.2f° %s, %.2f° %s[/color]" % [soft, tr("MAP_SHORE_%s" % String(spot.get("shore_type", "pier")).to_upper()),
			absf(float(spot["lat"])), "N" if float(spot["lat"]) >= 0.0 else "S", absf(float(spot["lon"])), "E" if float(spot["lon"]) >= 0.0 else "W"]]
	var event: Dictionary = state["event"]
	if not event.is_empty():
		lines.append("[color=#2c7862]%s[/color]" % (tr("MAP_RUN_HERE") % tr(event["name_key"])))
	for id: String in state["quests"].slice(0, 2):
		for q: Dictionary in Quests.all():
			if q["id"] == id:
				lines.append(tr("MAP_WAITS") % [tr(NpcRoster.name_key(q["giver"])), tr(q["title_key"])])
	var stands := (spot["positions"] as Array).filter(func(p: Dictionary) -> bool: return not BoatDrift.is_boat(p)).size()
	var where := tr("MAP_POSITIONS") % stands
	for p: Dictionary in spot["positions"]:
		if BoatDrift.is_boat(p):
			where += " · " + tr("MAP_BOAT") % int(p.get("rent_tl", 0))
	lines.append(where)
	lines.append(tr("MAP_FOUND") % [state["found"], state["total"]])
	return "\n".join(lines)


## Back: from a place's card to the country, from the country to the whole
## coast, from there out of the map.
func back() -> void:
	if selected != "":
		_close_card()
		chart.go(_country_view(), FLY_S * 0.6)
	elif country != "":
		open_countries()
	else:
		closed.emit()


func _close_card() -> void:
	selected = ""
	_info.visible = false
	_tabs.visible = true


## "Fish here": the view flies in and pales, then the place opens.
func _leave() -> void:
	if not is_inside_tree() or ViewFeel.asked_for_calm():
		spot_chosen.emit(selected)
		return
	if _leaving >= 0.0:
		return
	_leaving = 0.0
	chart.go(chart.clamped(_xy(MapModel.spot(Db.database(), selected)), SeaChart.MOST), 0.7)


func _process(delta: float) -> void:
	_t += delta
	if size != _size_seen:   # the first layout, and a phone turned round
		_size_seen = size
		chart.go(_whole_view() if country == "" else _country_view(), 0.0)
	if _leaving >= 0.0:
		_leaving += delta
		_veil.color.a = smoothstep(0.3, 0.7, _leaving)
		if _leaving >= 0.72:
			_leaving = -1.0
			spot_chosen.emit(selected)
			return
	_pins.queue_redraw()


## A tap that was not a drag: a place, or from afar the country it is in.
func _on_chart_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_pressed_at = event.position
	elif _pressed_at.distance_to(event.position) < 14.0:
		var id := spot_at(event.position)
		if id == "":
			return
		var code := _country_of(id)
		if code != country:
			open_country(code)
		else:
			select(id)


## The place under a point of the screen, "" for none.
func spot_at(px: Vector2) -> String:
	var best := ""
	var best_d := 50.0
	var shown := pins()
	for id: String in shown:
		var d := (shown[id] as Vector2).distance_to(px)
		if d < best_d:
			best = id
			best_d = d
	return best


func _country_of(spot_id: String) -> String:
	for c: Dictionary in MapModel.countries(Db.database()):
		for s: Dictionary in c["spots"]:
			if s["id"] == spot_id:
				return c["country"]
	return ""


static func _xy(spot: Dictionary) -> Vector2:
	return MapModel.chart_xy(float(spot["lat"]), float(spot["lon"]))


## Where each place's picture is on the screen now: its own point, or moved
## aside so that close ones can each be tapped.
func pins() -> Dictionary:
	var ids: Array[String] = []
	var at: Array[Vector2] = []
	for s: Dictionary in Db.database()["spot"]:
		ids.append(s["id"])
		at.append(chart.to_screen(_xy(s)))
	var out := {}
	var apart := _pin_r() * 2.3
	# Country by country: a crowded city must not push the next one's places.
	for c: Dictionary in MapModel.countries(Db.database()):
		var own: Array[Vector2] = []
		var own_ids: Array[String] = []
		for s: Dictionary in c["spots"]:
			own_ids.append(s["id"])
			own.append(at[ids.find(s["id"])])
		var shown := MapModel.spread(own, apart)
		for i in own_ids.size():
			out[own_ids[i]] = shown[i]
	return out


## How near the view is: 0 with the whole coast in it, 1 on a country.
func _nearness() -> float:
	return smoothstep(FAR_SCALE * 0.7, FAR_SCALE * 1.6, chart.scale_px)


func _pin_r() -> float:
	return lerpf(FAR_PIN_R, PIN_R, _nearness())


func _whole_view() -> Array:
	var box := _box_of(Db.database()["spot"], 0.0)
	var view := chart.fitting(box.grow(1.0), Rect2(90.0, 130.0, size.x - 180.0, size.y - 260.0))
	# On a wide screen the coast is higher than that: then the lowest place
	# still stands clear of the countries' keys, and the north goes up beside
	# the title.
	var middle: Vector2 = view[0]
	middle.y = maxf(middle.y, box.end.y - (size.y * 0.5 - KEYS_H - FAR_PIN_R * 1.5) / float(view[1]))
	return chart.clamped(middle, view[1])


func _country_view() -> Array:
	var spots := MapModel.spots_in(Db.database(), country)
	var right := CARD_W + 30.0 if _info.visible else 0.0
	var into := Rect2(150.0, 262.0, size.x - 300.0 - right, size.y - 422.0)
	var box := _box_of(spots, 0.0)
	var least := into.size / NEAREST
	return chart.fitting(box.grow_individual(maxf(least.x - box.size.x, 0.0) * 0.5, maxf(least.y - box.size.y, 0.0) * 0.5, maxf(least.x - box.size.x, 0.0) * 0.5, maxf(least.y - box.size.y, 0.0) * 0.5), into)


static func _box_of(spots: Array, margin: float) -> Rect2:
	var box := Rect2(_xy(spots[0]), Vector2.ZERO)
	for s: Dictionary in spots:
		box = box.expand(_xy(s))
	return box.grow(margin)


func _read_places() -> void:
	var errors: Array[String] = []
	var npcs: Array = (DataStore.read_json(NpcRoster.FILE, errors) as Dictionary).get("npcs", [])
	var today := Time.get_date_dict_from_system()
	for s: Dictionary in Db.database()["spot"]:
		var street: Dictionary = DataStore.read_json("res://data/areas/%s.json" % s["id"], errors)
		for way: Dictionary in street.get("ways", []):
			if way["kind"] == "coach" and String(s["id"]) < String(way["to"]):
				_roads.append([s["id"], way["to"]])
		_state[s["id"]] = MapModel.place_state(Db.database(), Db.constants(), Profile.save, npcs, Quests.all(), s["id"], today)


## The name on a tab, the chart and the opening: a region's rules carry the
## region's own name after the comma ("Spain, Andalusia").
static func country_name(c: Dictionary) -> String:
	return String(TranslationServer.translate(c["name_key"])).get_slice(",", 0)


## One tab per country, from west to east as they lie, each with a bar of how
## many of its species are in the log.
func _build_tabs() -> void:
	var list := MapModel.countries(Db.database()).filter(func(c: Dictionary) -> bool: return not (c["spots"] as Array).is_empty())
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["spots"][0]["lon"]) < float(b["spots"][0]["lon"]))
	var log: Dictionary = Profile.save.get("log", {})
	for c: Dictionary in list:
		var b := Button.new()
		b.text = country_name(c)
		b.name = String(c["country"])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 70)
		b.add_theme_font_size_override("font_size", 20)
		var species := {}
		for s: Dictionary in c["spots"]:
			for e: Dictionary in s["species"]:
				species[e["species_id"]] = log.has(e["species_id"])
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = species.size()
		bar.value = species.values().count(true)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_left = 18.0
		bar.offset_right = -18.0
		bar.offset_top = -18.0
		bar.offset_bottom = -12.0
		b.add_child(bar)
		var code := String(c["country"])
		b.pressed.connect(func() -> void: open_country(code))
		_tabs.add_child(b)


func _mark_tab() -> void:
	for b: Button in _tabs.get_children():
		b.set_pressed_no_signal(String(b.name) == country)
		b.theme_type_variation = UiTheme.PRIMARY if String(b.name) == country else &""


static var _pictures := {}
static func _picture_of(spot_id: String) -> Texture2D:
	if not _pictures.has(spot_id):
		var path := PLACES + spot_id + ".webp"
		_pictures[spot_id] = load(path) if ResourceLoader.exists(path) else null
	return _pictures[spot_id]


func _draw_pins() -> void:
	var font := get_theme_default_font()
	var near := _nearness()
	if near < 1.0:
		for c: Dictionary in MapModel.countries(Db.database()):
			if NAMES.has(c["country"]):
				var at := chart.to_screen(MapModel.chart_xy(NAMES[c["country"]][0], NAMES[c["country"]][1]))
				var name := country_name(c)
				var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
				_pins.draw_string_outline(font, at - Vector2(w * 0.5, -8), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(UiTheme.PEARL, 0.65 * (1.0 - near)))
				_pins.draw_string(font, at - Vector2(w * 0.5, -8), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(UiTheme.INK, 0.8 * (1.0 - near)))
	var shown := pins()
	var order := shown.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return b == selected or (a != selected and (shown[a] as Vector2).y < (shown[b] as Vector2).y))
	for road: Array in _roads:
		if near > 0.5 and (country == "" or _country_of(road[0]) == country):
			_draw_road(shown[road[0]], shown[road[1]])
	var view := Rect2(Vector2.ZERO, size).grow(PIN_R * 2.0)
	for id: String in order:
		if view.has_point(shown[id]):
			var spot := MapModel.spot(Db.database(), id)
			# Another country's places stay small and unnamed until it is chosen.
			_draw_place(id, spot, shown[id], chart.to_screen(_xy(spot)), near if country == "" or _country_of(id) == country else 0.0)


## A coach line between two places: dashes that run along a slight bow.
func _draw_road(a: Vector2, b: Vector2) -> void:
	var bow := (a + b) * 0.5 + (b - a).orthogonal() * 0.14
	var long := a.distance_to(b)
	var at := fposmod(_t * 14.0, 18.0)
	while at < long:
		var p := _on_bow(a, bow, b, at / long)
		var q := _on_bow(a, bow, b, minf((at + 9.0) / long, 1.0))
		_pins.draw_line(p, q, Color(UiTheme.PEARL, 0.9), 6.0, true)
		_pins.draw_line(p, q, UiTheme.APRICOT_EDGE.darkened(0.25), 3.0, true)
		at += 18.0


static func _on_bow(a: Vector2, bow: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(bow, k).lerp(bow.lerp(b, k), k)


func _draw_place(id: String, spot: Dictionary, at: Vector2, real: Vector2, near: float) -> void:
	var on := id == selected
	var r := lerpf(FAR_PIN_R, PIN_R, near) * (1.18 + 0.03 * sin(_t * 3.0) if on else 1.0)
	var state: Dictionary = _state.get(id, {})
	if at.distance_to(real) > 3.0:   # moved aside: a thread to the real place
		_pins.draw_line(real, at, Color(UiTheme.INK, 0.6 * near), 2.0, true)
		_pins.draw_circle(real, 4.5, Color(UiTheme.PEARL, near))
		_pins.draw_circle(real, 3.0, Color(UiTheme.CORAL_INK, near))
	var event: Dictionary = state.get("event", {})
	_pins.draw_circle(at + Vector2(0, 4), r + 6.0, Color(UiTheme.INK, 0.25))
	_pins.draw_circle(at, r + 5.0, UiTheme.APRICOT if on else UiTheme.PEARL)
	# The ring: how many of the place's species are in the log.
	_pins.draw_arc(at, r + 2.0, 0.0, TAU, 48, Color(UiTheme.INK, 0.12), 3.5, true)
	var share := float(state.get("found", 0)) / maxf(float(state.get("total", 0)), 1.0)
	if share > 0.0:
		_pins.draw_arc(at, r + 2.0, -PI * 0.5, -PI * 0.5 + TAU * share, 48, Color("4fae93"), 3.5, true)
	var picture := _picture_of(id)
	if picture != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var square := picture.get_height() / float(picture.get_width()) * 0.5
		for i in 40:
			var v := Vector2.from_angle(TAU * i / 40.0)
			pts.append(at + v * r)
			uvs.append(Vector2(0.5 + v.x * square, 0.5 + v.y * 0.5))
		_pins.draw_colored_polygon(pts, Color.WHITE, uvs, picture)
	if not (state.get("quests", []) as Array).is_empty() and near > 0.5:
		var b := at + Vector2(r * 0.78, -r * 0.78)
		_pins.draw_circle(b, 12.0, UiTheme.PEARL)
		_pins.draw_circle(b, 10.0, UiTheme.BUTTER)
		_pins.draw_rect(Rect2(b + Vector2(-1.5, -6.0), Vector2(3.0, 7.0)), UiTheme.INK)
		_pins.draw_circle(b + Vector2(0, 4.0), 1.8, UiTheme.INK)
	if not event.is_empty() and near > 0.5:
		_draw_run(String(event["species_id"]), at, r)
	if near > 0.0:
		_draw_name(tr(spot["name_key"]), at, real, r, near)


## A place's name under its picture; a moved one's on its outer side.
func _draw_name(name: String, at: Vector2, real: Vector2, r: float, near: float) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 20.0
	var c := at + Vector2(0.0, r + 24.0)
	if at.distance_to(real) > 3.0:
		if absf(at.x - real.x) > 8.0:
			c = at + Vector2(signf(at.x - real.x) * (r + 14.0 + w * 0.5), 0.0)
		elif at.y < real.y:
			c = at - Vector2(0.0, r + 24.0)
	c.x = clampf(c.x, w * 0.5 + 8.0, maxf(size.x - w * 0.5 - 8.0, w * 0.5 + 8.0))
	var tag := UiTheme.chip_box(Color(UiTheme.PEARL, 0.93 * near))
	_pins.draw_style_box(tag, Rect2(c - Vector2(w * 0.5, 15.0), Vector2(w, 30.0)))
	_pins.draw_string(font, c + Vector2(-w * 0.5 + 10.0, 6.5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UiTheme.INK, near))


## This week's fish swims round the picture of its place.
func _draw_run(species_id: String, at: Vector2, r: float) -> void:
	var long := 46.0
	var round_r := r + 17.0
	var a := _t * 0.55 + at.x * 0.01
	var spine := PackedVector2Array()
	for i in 7:
		var k := i / 6.0
		var sway := 2.4 * k * k * sin(_t * 7.0 - k * 4.0)
		spine.append(at + Vector2.from_angle(a - k * long / round_r) * (round_r + sway))
	FishPicture.draw_bent(_pins, FishPicture.held_by(_pins, species_id), spine, long, true, Color.WHITE)


func _layer(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
