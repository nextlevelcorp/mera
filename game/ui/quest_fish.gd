class_name QuestFish
extends VBoxContainer
## What a quest's fish asks of the player (2026-12-24): the fish with how
## likely it is here now and its year in twelve fields, when it comes if it is
## away, and what to put on for it, from what the player's level opens. The
## guide's own row and pictures; the rules are Almanac's and Baiting's.

const WAYS := 2


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## {row: Almanac.today's row of the species here ({} when it does not live
## here), year: Almanac.year, ways: Baiting.ways_for, away: when it comes,
## in words, "" while it is about}. conditions: month, slot, weather.
static func of(species_id: String, spot: Dictionary, conditions: Dictionary, save: Dictionary) -> Dictionary:
	var db := Db.database()
	var k := Db.constants()
	var out := {"row": {}, "year": [] as Array[Dictionary], "ways": [] as Array[Dictionary], "away": ""}
	var month := int(conditions["month"])
	var slot := String(conditions["slot"])
	for r: Dictionary in Almanac.today(db, k, spot, month, slot, String(conditions.get("weather", "clear")))["species"]:
		if r["species_id"] == species_id:
			out["row"] = r
	if (out["row"] as Dictionary).is_empty():
		return out
	out["year"] = Almanac.year(db, k, spot, slot, species_id)
	var sp := Db.record("species", species_id)
	var best := Baiting.best_for(db, k, sp, func(o: Dictionary) -> bool: return Db.opens_at(save, o["rig"], o["item_id"]) > 0)
	out["ways"] = Baiting.ways_for(best if not best.is_empty() else Baiting.best_for(db, k, sp), WAYS)
	if Almanac.away(db, k, spot, month).has(species_id):
		var spans: Array[String] = []
		for run: Array in Almanac.runs(db, k, spot, species_id):
			spans.append("%s – %s" % [TranslationServer.translate("MONTH_%d" % run[0]), TranslationServer.translate("MONTH_%d" % run[1])])
		out["away"] = TranslationServer.translate("QUEST_AWAY") % ", ".join(spans)
	elif DayLimits.closed(db, String(spot["jurisdiction"]), species_id, int(conditions.get("day", 15)), month):
		out["away"] = TranslationServer.translate("QUEST_CLOSED") % LimitWords.span(out["row"]["closed_season"])
	return out


func show_fish(species_id: String, spot: Dictionary, conditions: Dictionary, save: Dictionary) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var hint := of(species_id, spot, conditions, save)
	visible = not (hint["row"] as Dictionary).is_empty()
	if not visible:
		return
	var fish := FishRow.new(hint["row"], hint["year"], int(conditions["month"]))
	fish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fish.focus_mode = Control.FOCUS_NONE
	add_child(fish)
	if hint["away"] != "":
		var away := _label(hint["away"], UiTheme.CORAL_INK)
		away.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(away)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	for way: Dictionary in hint["ways"]:
		var picture := TacklePicture.new(way["item_id"])
		picture.custom_minimum_size = Vector2(76, 48)
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(picture)
		var name_of := _label(tr(way["name_key"]), UiTheme.INK)
		name_of.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_of.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_of)


func _label(text: String, ink: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiTheme.LEAST)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
