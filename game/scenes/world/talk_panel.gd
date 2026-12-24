class_name TalkPanel
extends PanelContainer
## Talking to someone in the world (roadmap R11): what they ask for, how much
## of it is in the bag, the reward, and the choice to accept or hand over.
## All rules are Quests'; this shows them and sends the player's choice.
## Reads and changes the save through Profile.

signal closed
## up: the levels the quest raised and what they paid (Profile.pay_levels).
signal completed(quest: Dictionary, up: Dictionary)

var npc := {}
var quest := {}
var quests: Array = []
var legend := {}         ## the named big fish of this place (Legends)
var clue := ""           ## the clue being told now, or ""
var spot := {}           ## the place's record, and its {month, slot, weather} now
var conditions := {"month": 1, "slot": "day", "weather": "clear"}
var local_species: Array = Db.database()["species"]   ## with the size rules of the place (Regulations.species_at)

var _away: Array[String] = []
var _away_date := Vector2i.ZERO
var _name: Label
var _title: Label
var _text: Label
var _fish: QuestFish     ## the fish they ask for: its season here and its bait
var _info: Label
var _act: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_name = _label(30)
	box.add_child(_name)
	_title = _label(24)
	UiTheme.chip(_title, UiTheme.BUTTER)   # the quest's name, a tag under the person's
	_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_title)
	_text = _label(22)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text)
	_fish = QuestFish.new()
	_fish.visible = false
	box.add_child(_fish)
	_info = _label(20)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	box.add_child(_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_act = _button("", 24)
	_act.theme_type_variation = UiTheme.PRIMARY
	_act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act.pressed.connect(_on_act)
	row.add_child(_act)
	var close := _button(tr("QUEST_CLOSE"), 24)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	row.add_child(close)
	visible = false


func open(npc_record: Dictionary) -> void:
	npc = npc_record
	visible = true
	clue = Legends.clue_from(legend, npc["id"], Profile.save, quests)
	if clue != "":
		Legends.hear(Profile.save, legend["id"], clue)
		Profile.flush()
	_refresh()


## The quest this person is on with the player now (Quests.current), and
## what they are marked with in the street (Quests.mark).
func quest_of(npc_id: String) -> Dictionary:
	return Quests.current(quests, npc_id, Profile.save, away(), local_species)


func mark_of(npc_id: String) -> String:
	return Quests.mark(quests, npc_id, Profile.save, away(), local_species)


## The fish no one can ask for here now (Almanac.not_to_bring), worked out once a day.
func away() -> Array[String]:
	var today := Vector2i(int(conditions["month"]), int(conditions.get("day", 15)))
	if _away_date != today:
		_away_date = today
		_away = Almanac.not_to_bring(Db.database(), Db.constants(), spot, today.x, today.y)
	return _away


func _refresh() -> void:
	var save := Profile.save
	_name.text = tr(npc["name_key"])
	_fish.visible = false
	if clue != "":
		_title.text = tr(legend["name_key"])
		_text.text = clue_text(legend, clue)
		_info.text = heard_text(legend, save)
		_act.visible = true
		_act.disabled = false
		_act.text = tr("LEGEND_NOTED")
		return
	quest = quest_of(npc["id"])
	if quest.is_empty():
		_title.text = ""
		_text.text = tr("QUEST_NOTHING")
		if not legend.is_empty() and Legends.has_heard(save, legend["id"], "where") and String(legend["tellers"]["where"]) == String(npc["id"]):
			_title.text = tr(legend["name_key"])
			_text.text = today_text(legend, save, Time.get_date_string_from_system())
		_info.text = ""
		_act.visible = false
		return
	_title.text = tr(quest["title_key"])
	_text.text = tr(quest["ask_key"])
	if Quests.is_event(quest):
		_refresh_deed(save)
		return
	var species := _wanted()
	_fish.show_fish(species["id"], spot, conditions, save)
	var have := Quests.matching(save, quest, species).size()
	var need := "%s × %d" % [tr(species["name_key"]), int(quest["need"]["count"])]
	var least := Quests.min_length(quest, species)
	if least > 0.0:   # a fish with no legal size and no wish asks for no length
		need += " (%s)" % (tr("QUEST_MIN_LENGTH") % int(ceilf(least)))
	var parts: Array[String] = [need]
	if Quests.is_active(save, quest["id"]):
		parts.append(tr("QUEST_PROGRESS") % [mini(have, int(quest["need"]["count"])), int(quest["need"]["count"])])
	parts.append(tr("QUEST_REWARD") % reward_text(quest))
	_info.text = "\n".join(parts)
	_act.visible = true
	if Quests.is_active(save, quest["id"]):
		_act.text = tr("QUEST_HAND_OVER")
		_act.disabled = not Quests.can_complete(save, quest, species)
	else:
		_act.text = tr("QUEST_ACCEPT")
		_act.disabled = false


## What someone tells about the big fish: the fishmonger its story, the
## others where, when and with what it is caught.
static func clue_text(l: Dictionary, kind: String) -> String:
	var who := TranslationServer.translate(l["name_key"])
	match kind:
		"who":
			return TranslationServer.translate(l["story_key"])
		"where":
			var place := ""
			for p: Dictionary in Db.record("spot", l["spot"])["positions"]:
				if p["id"] == l["position"]:
					place = TranslationServer.translate(p["name_key"])
			return TranslationServer.translate("LEGEND_WHERE_%d" % (absi(hash(l["id"])) % 3)) % [who, place]
		"when":
			return TranslationServer.translate("LEGEND_WHEN_%s" % String(l["slot"]).to_upper()) % who
	return TranslationServer.translate("LEGEND_HOW_%s" % String(l["rig"]).to_upper()) % who


## How much of it is known: "Noted in the album · 2 of 4".
static func heard_text(l: Dictionary, save: Dictionary) -> String:
	return TranslationServer.translate("LEGEND_HEARD") % [(Legends.entry(save, l["id"])["heard"] as Array).size(), Legends.CLUES.size()]


## Today's word on it from the angler who knows its place: about, away, met
## already today, or landed for good.
static func today_text(l: Dictionary, save: Dictionary, date: String) -> String:
	var who := TranslationServer.translate(l["name_key"])
	var key := "LEGEND_TODAY_AWAY"
	if Legends.is_caught(save, l["id"]):
		key = "LEGEND_TODAY_CAUGHT"
	elif String(Legends.entry(save, l["id"])["last"]) == date:
		key = "LEGEND_TODAY_MET"
	elif Legends.is_about(Db.constants(), l["id"], date):
		key = "LEGEND_TODAY_HERE"
	return TranslationServer.translate(key) % who


## A quest for a deed in one trip: what to do and the reward; once taken
## there is nothing to hand over, the trip that does it pays.
func _refresh_deed(save: Dictionary) -> void:
	var parts: Array[String] = [deed_text(quest)]
	var active := Quests.is_active(save, quest["id"])
	if active and Quests.times(quest) > 1:
		parts.append(tr("QUEST_DEED_SO_FAR") % [Quests.progress(save, quest["id"]), Quests.times(quest)])
		parts.append(tr("QUEST_DEED_PENDING_TIMES"))
	elif active:
		parts.append(tr("QUEST_DEED_PENDING"))
	parts.append(tr("QUEST_REWARD") % reward_text(quest))
	_info.text = "\n".join(parts)
	_act.visible = not active
	_act.text = tr("QUEST_ACCEPT_DEED")
	_act.disabled = false


## The deed a quest asks for, in words: "Land a fish at dawn".
static func deed_text(q: Dictionary) -> String:
	var need: Dictionary = q["need"]
	var key := "QUEST_DEED_%s" % String(need["event"]).to_upper()
	var text := TranslationServer.translate(key)
	match String(need["event"]):
		"clean_unhook":
			text = text % int(ceilf(float(need["within_s"])))
		"species_variety":
			text = text % int(need["count"])
	if need.has("species"):
		text += " (%s)" % TranslationServer.translate(Db.record("species", need["species"])["name_key"])
	if Quests.times(q) > 1:
		text = TranslationServer.translate("QUEST_DEED_TIMES") % [text, Quests.times(q)]
	return text


## A finished deed quest as the trip's summary tells it: the giver's words
## and the money it paid (the full reward was named when it was taken); one
## the trip moved on but did not finish, as how far it has come.
## entry: one of Quests.complete_events' results.
static func done_text(entry: Dictionary) -> String:
	var q: Dictionary = entry["quest"]
	if not entry.get("done", true):
		return TranslationServer.translate("QUEST_DEED_STEP") % [TranslationServer.translate(q["title_key"]), int(entry["progress"]), int(entry["times"])]
	var money := int((q.get("reward", {}) as Dictionary).get("money", 0))
	var paid := Plural.text("MONEY_FMT", money) if money > 0 else reward_text(q)
	var line := TranslationServer.translate("QUEST_DEED_DONE") % [TranslationServer.translate(q["title_key"]), paid]
	var giver := NpcRoster.name_key(q["giver"])
	if giver != "":
		line += "\n" + TranslationServer.translate("QUEST_SAYS") % [TranslationServer.translate(giver), TranslationServer.translate(q["thanks_key"])]
	return line


## The reward in words: money, items, experience.
static func reward_text(q: Dictionary) -> String:
	var r: Dictionary = q.get("reward", {})
	var parts: Array[String] = []
	if int(r.get("money", 0)) > 0:
		parts.append(Plural.text("MONEY_FMT", int(r["money"])))
	var items: Dictionary = r.get("items", {})
	for id: String in items:
		var record := Db.item(id)
		parts.append("%d %s" % [int(items[id]), TranslationServer.translate(record["name_key"])])
	var xp: Dictionary = r.get("xp", {})
	for skill: String in xp:
		parts.append(TranslationServer.translate("QUEST_XP") % [int(xp[skill]), TranslationServer.translate("SKILL_%s" % skill.to_upper())])
	return ", ".join(parts)


## The species the quest asks for, under the rules of this place.
func _wanted() -> Dictionary:
	for sp: Dictionary in local_species:
		if sp["id"] == quest["need"]["species"]:
			return sp
	return {}


func _on_act() -> void:
	var save := Profile.save
	if clue != "":
		clue = ""   # told; now what else they have to say
		_refresh()
		return
	if quest.is_empty():
		return
	if Quests.is_active(save, quest["id"]):
		var species := _wanted()
		var from := Profile.level()
		var done := Quests.complete(save, quest, species, Db.constants())
		if done["ok"]:
			var up := Profile.pay_levels(from)
			Profile.flush()
			var finished := quest
			_refresh()
			_title.text = tr(finished["title_key"])
			_text.text = tr(finished["thanks_key"])
			_info.text = tr("QUEST_REWARD") % reward_text(finished)
			_fish.visible = false
			_act.visible = false
			completed.emit(finished, up)
	else:
		Quests.accept(save, quest)
		Profile.flush()
		_refresh()


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 80)
	b.add_theme_font_size_override("font_size", font_size)
	return b
