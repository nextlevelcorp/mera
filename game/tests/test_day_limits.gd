extends "res://tests/test_base.gd"
## How much an angler may keep in a day (2026-12-24): each country's own rule,
## read in its official text, holds on the fish kept today; what is over it
## goes back in the sea. The fish kept are counted without anything new in
## the save.

const SIZES := {"tr_national": "galata_bridge", "es_andalusia": "maro", "it_national": "genova_corso_italia", "pt_national": "sesimbra_port",
	"gr_national": "patras_port", "es_canarias": "gomera_port", "fr_atlantic": "saint_malo", "fr_martinique": "anses_arlet"}


func _fish(species_id: String, kg: float) -> Dictionary:
	return {"species_id": species_id, "weight_kg": kg}


func _many(species_id: String, kg: Array) -> Array:
	return kg.map(func(w: float) -> Dictionary: return _fish(species_id, w))


func _says(jur: String, kept: Array, fish: Dictionary, day := 15, month := 6) -> String:
	return DayLimits.refusal(Db.database(), jur, kept, fish, day, month)


func _session(position: String, rig := "lrf", month := 6) -> FishingSession:
	return FishingSession.new(Db.database(), Db.constants(), rig, position, {"slot": "day", "month": month, "wind_dir": "SW", "wind_ms": 2.0})


## Lands a fish of that length in the session, at a moment.
func _land(s: FishingSession, species_id: String, cm: float, kg: float, at_s := 0.0) -> Dictionary:
	var ctx := s.context(species_id)
	ctx["play"]["fish_length_cm"] = cm
	s.record_outcome(FightSim.OUTCOME_LANDED, ctx, kg, 0, at_s)
	return s.trip["catches"][-1]


func test_martinique_allows_three_snappers_a_day_together() -> void:
	var kept := [_fish("colas", 0.9), _fish("sarde", 0.6)]
	assert_eq(_says("fr_martinique", kept, _fish("colas", 0.9)), "", "a third snapper stays")
	kept.append(_fish("colas", 0.9))
	assert_eq(_says("fr_martinique", kept, _fish("sarde", 0.6)), "count", "a fourth goes back, whichever of the two it is")
	assert_eq(_says("fr_martinique", kept, _fish("becune", 2.0)), "", "a barracuda counts with the jacks, not with the snappers")
	assert_eq(_says("fr_martinique", _many("mayol", [0.5, 0.5, 0.5]), _fish("becune", 2.0)), "count", "and three jacks fill that one")
	assert_eq(_says("fr_martinique", _many("gorette", [0.1, 0.1, 0.1, 0.1, 0.1]), _fish("gorette", 0.1)), "", "the leaflet sets no number for grunts")


func test_france_allows_three_bass_two_pollack_and_ten_mackerel() -> void:
	assert_eq(_says("fr_atlantic", _many("levrek", [1.0, 1.0]), _fish("levrek", 1.0)), "", "the third bass")
	assert_eq(_says("fr_atlantic", _many("levrek", [1.0, 1.0, 1.0]), _fish("levrek", 1.0)), "count", "not a fourth")
	assert_eq(_says("fr_atlantic", _many("lieu", [1.0, 1.0]), _fish("lieu", 1.0)), "count", "two pollack")
	assert_eq(_says("fr_atlantic", _many("uskumru", [0.2, 0.2, 0.2, 0.2, 0.2, 0.2, 0.2, 0.2, 0.2]), _fish("uskumru", 0.2)), "", "the tenth mackerel")


func test_a_closed_season_keeps_nothing() -> void:
	assert_eq(_says("fr_atlantic", [], _fish("levrek", 1.0), 1, 2), "closed", "bass from 1 February")
	assert_eq(_says("fr_atlantic", [], _fish("levrek", 1.0), 31, 3), "closed", "to 31 March, north of 48 degrees")
	assert_eq(_says("fr_atlantic", [], _fish("levrek", 1.0), 1, 4), "", "open on 1 April")
	assert_eq(_says("fr_atlantic", [], _fish("lieu", 1.0), 30, 4), "closed", "pollack from January to the end of April")
	assert_eq(_says("fr_atlantic", [], _fish("lieu", 1.0), 1, 5), "", "open on 1 May")
	assert_eq(_says("tr_national", [], _fish("palamut", 1.0), 15, 5), "closed", "bonito in Turkey")


func test_turkey_counts_five_kilos_or_four_beside_the_largest() -> void:
	assert_eq(_says("tr_national", _many("lufer", [2.0, 2.0]), _fish("lufer", 1.0)), "", "five kilos in all")
	assert_eq(_says("tr_national", _many("lufer", [2.0, 2.0]), _fish("lufer", 2.5)), "", "6.5 kg, but 4 kg without the largest")
	assert_eq(_says("tr_national", _many("lufer", [2.0, 2.5]), _fish("lufer", 2.4)), "kg", "4.4 kg without the largest")
	assert_eq(_says("tr_national", [], _fish("lufer", 7.0)), "", "one fish alone may weigh more")
	assert_eq(_says("tr_national", _many("eskina", [0.6, 0.6, 0.6]), _fish("eskina", 0.6)), "count", "three brown meagres")


func test_italy_spain_and_portugal_weigh_in_their_own_way() -> void:
	assert_eq(_says("it_national", _many("levrek", [2.5, 2.0]), _fish("levrek", 1.0)), "kg", "Italy: five kilos in all")
	assert_eq(_says("it_national", [], _fish("levrek", 6.0)), "", "or one heavier fish")
	assert_eq(_says("es_andalusia", _many("levrek", [2.5, 2.4]), _fish("levrek", 3.0)), "", "Andalusia: one fish is not counted")
	assert_eq(_says("es_andalusia", _many("levrek", [2.5, 2.6]), _fish("levrek", 3.0)), "kg", "the others weigh over five kilos")
	assert_eq(_says("pt_national", _many("levrek", [3.0, 3.0, 3.0]), _fish("levrek", 3.0)), "", "Portugal: ten kilos beside the largest")
	assert_eq(_says("pt_national", _many("levrek", [3.0, 3.0, 3.0, 3.0]), _fish("levrek", 3.0)), "kg", "twelve is too much")


func test_only_a_limit_read_in_the_official_text_is_applied() -> void:
	var heavy := _many("cipura", [3.0, 3.0, 3.0])
	assert_eq(_says("gr_national", heavy, _fish("cipura", 3.0)), "", "Greece's comes from guides")
	assert_eq(_says("es_canarias", heavy, _fish("sargoz", 3.0)), "", "the Canary Islands' own rule was not read")
	assert_true(DayLimits.all_of(Db.database(), "gr_national").size() == 1, "the guide still tells the Greek one")
	for jur: String in SIZES:
		var j := Regulations.jurisdiction(Db.database(), jur)
		for l: Dictionary in j.get("day_limits", []):
			assert_true(l.has("kg") != l.has("count"), "%s: a limit is a weight or a number" % jur)
			assert_true(String(l.get("note", "")) != "", "%s: a limit says where it was read" % jur)
			assert_true(bool(j["official"]) == (l["status"] == "read"), "%s: applied only where the text was read" % jur)


func test_the_tally_names_the_limit_that_holds_for_a_fish() -> void:
	var db := Db.database()
	var t := DayLimits.tally(db, "fr_martinique", [_fish("colas", 0.9), _fish("becune", 2.0), _fish("gorette", 0.1)], "sarde")
	assert_eq([t["kind"], t["have"], t["max"], t["species"]], ["count", 1.0, 3.0, ["colas", "sarde"]], "the snappers")
	assert_eq(DayLimits.tally(db, "fr_martinique", [], "gorette"), {}, "no limit, no tally")
	t = DayLimits.tally(db, "tr_national", _many("lufer", [2.0, 2.0]), "lufer")
	assert_eq([t["kind"], t["have"], t["max"], t["rest"]], ["kg", 4.0, 5.0, false], "in all")
	t = DayLimits.tally(db, "tr_national", _many("lufer", [2.0, 2.0, 2.5]), "lufer")
	assert_eq([t["have"], t["max"], t["rest"]], [4.0, 4.0, true], "past five kilos: without the largest")


func test_a_landing_over_the_limit_goes_back() -> void:
	var s := _session("arlet_ponton")
	for i in 3:
		assert_true(_land(s, "colas", 42.0, 0.9)["kept"], "yellowtail %d stays" % (i + 1))
	var fourth := _land(s, "colas", 45.0, 1.1)
	assert_true(not fourth["kept"], "the fourth does not")
	assert_eq(String(fourth["over"]), "count", "and says why")
	assert_true(_land(s, "gorette", 18.0, 0.1)["kept"], "a grunt still does")


func test_a_fish_let_go_frees_its_place() -> void:
	var s := _session("arlet_ponton")
	for cm: float in [42.0, 41.0, 43.0]:
		_land(s, "colas", cm, 0.9)
	assert_eq(s.release_landing(1), 1, "the last one goes back by choice")
	assert_true(not s.trip["catches"][2]["kept"], "it left the bucket")
	assert_true(_land(s, "colas", 52.0, 1.6)["kept"], "and a bigger one takes its place")


func test_the_fish_of_an_earlier_trip_today_count_and_yesterdays_do_not() -> void:
	var noon := Time.get_unix_time_from_datetime_string("2026-06-10T16:00:00") as float   # noon in Martinique
	var s := _session("arlet_ponton")
	s.carried = [{"species_id": "colas", "weight_kg": 0.9, "at_s": noon - 3600.0}, {"species_id": "sarde", "weight_kg": 0.6, "at_s": noon - 7200.0},
		{"species_id": "colas", "weight_kg": 0.9, "at_s": noon - 86400.0}]
	assert_eq(s.kept_today(noon).size(), 2, "today's two")
	assert_true(_land(s, "colas", 42.0, 0.9, noon)["kept"], "the third of today")
	assert_true(not _land(s, "colas", 42.0, 0.9, noon + 60.0)["kept"], "not a fourth")
	assert_true(_land(s, "colas", 42.0, 0.9, noon + 86400.0)["kept"], "tomorrow starts again")


func test_the_day_is_the_places_own() -> void:
	var spot := Db.record("spot", "anses_arlet")
	var late := Time.get_unix_time_from_datetime_string("2026-06-11T02:00:00") as float   # 22:00 on 10 June there
	assert_eq(DayLimits.of_day(Db.database(), spot, [{"at_s": late}], late - 8.0 * 3600.0).size(), 1, "the evening belongs to the same day in Martinique")
	assert_eq(DayLimits.of_day(Db.database(), Db.record("spot", "galata_bridge"), [{"at_s": late}], late - 8.0 * 3600.0).size(), 0, "in Istanbul it is already the next morning")


func test_todays_fish_are_read_from_the_bag_at_the_start() -> void:
	var save := SaveGame.fresh()
	Inventory.add_fish(save, "colas", 42.0, 0.9, "2026-06-10")
	Inventory.add_fish(save, "sarde", 30.0, 0.5, "2026-06-09")
	var got := DayLimits.from_bag(save, "2026-06-10", 1000.0)
	assert_eq(got, [{"species_id": "colas", "weight_kg": 0.9, "at_s": 1000.0}], "only today's, as kept now")


func test_a_trip_adds_what_it_kept_to_the_day() -> void:
	var was: Dictionary = Profile.save
	var before: Array = Game.day_catch
	Profile.save = SaveGame.fresh()
	Game.day_catch = []
	var trip := Game.empty_result()
	trip["catches"] = [{"species_id": "colas", "length_cm": 42.0, "weight_kg": 0.9, "kept": true, "at_s": 500.0},
		{"species_id": "colas", "length_cm": 44.0, "weight_kg": 1.0, "kept": false, "at_s": 600.0}]
	Profile.apply(trip, 1, Profile.level_parts())
	assert_eq(Game.day_catch, [{"species_id": "colas", "weight_kg": 0.9, "at_s": 500.0}], "the one kept, also after it is sold")
	assert_eq(Profile.save.keys(), SaveGame.fresh().keys() + (["quests"] if Profile.save.has("quests") else []), "and nothing new in the save")
	Profile.save = was
	Game.day_catch = before


func test_a_legal_fish_let_go_is_no_undersize_deed() -> void:
	var quest := {"need": {"event": "release_undersize"}}
	var s := _session("arlet_ponton")
	_land(s, "colas", 42.0, 0.9)
	s.release_landing(1)
	assert_true(not Quests.event_met(quest, s.trip), "a legal yellowtail put back by choice")
	for i in 3:
		_land(s, "sarde", 30.0, 0.5)
	_land(s, "sarde", 30.0, 0.5)
	assert_true(not Quests.event_met(quest, s.trip), "nor one over the day's limit")
	_land(s, "colas", 30.0, 0.4)
	assert_true(Quests.event_met(quest, s.trip), "an undersize one over the limit went back as the quest asks")


func test_no_quest_asks_for_more_than_a_day_allows() -> void:
	var db := Db.database()
	var npcs: Array = (DataStore.read_json(NpcRoster.FILE, [] as Array[String]) as Dictionary)["npcs"]
	for q: Dictionary in Quests.all():
		var need: Dictionary = q["need"]
		if not need.has("count") or not need.has("species"):
			continue
		var npc := npcs.filter(func(n: Dictionary) -> bool: return n["id"] == q["giver"])
		var jur := String(Db.record("spot", String(npc[0].get("area", NpcRoster.DEFAULT_AREA)))["jurisdiction"])
		var sp := Db.record("species", need["species"])
		var cm := maxf(float(need.get("min_length_cm", 0.0)), float(Regulations.rule(db, jur, need["species"]).get("min_length_cm", sp["length_min_cm"])))
		var kept: Array = []
		for i in int(need["count"]):
			var fish := _fish(need["species"], float(sp["lw_a"]) * pow(cm, float(sp["lw_b"])) / 1000.0)
			assert_eq(DayLimits.refusal(db, jur, kept, fish, 15, 9), "", "%s: fish %d of %d may be kept" % [q["id"], i + 1, int(need["count"])])
			kept.append(fish)


func test_a_quest_waits_for_the_season_to_open() -> void:
	var db := Db.database()
	var spot := Db.record("spot", "saint_malo")
	assert_true(Almanac.not_to_bring(db, Db.constants(), spot, 3, 10).has("lieu"), "no pollack to bring in March")
	assert_true(not Almanac.not_to_bring(db, Db.constants(), spot, 9, 10).has("lieu"), "but in September")
