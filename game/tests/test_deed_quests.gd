extends "res://tests/test_base.gd"
## Quests that ask for a deed in one trip (2026-12-20): land at dawn or at
## night, unhook cleanly, land a fish that dived, put an undersize fish back,
## several species in one trip. The trip that does it completes and pays.
## Some ask for the deed several times over any trips (need.times); the
## count so far is kept in the save (owner approved, 2026-12-20).


func _quests() -> Array:
	var area: WorldArea = WorldArea.load_area("galata_bridge", Db.database())["area"]
	var q := Quests.load_quests(NpcRoster.load_roster(area)["all"], Db.database(), Db.shop())
	assert_true(q["ok"], "the quests load: %s" % str(q["errors"]))
	return q["quests"]


func _quest(id: String) -> Dictionary:
	for q: Dictionary in _quests():
		if q["id"] == id:
			return q
	return {}


func _catch(species_id: String, extra: Dictionary = {}) -> Dictionary:
	var c := {"species_id": species_id, "length_cm": 20.0, "weight_kg": 0.1, "kept": true, "slot": "day", "dives": 0}
	c.merge(extra, true)
	return c


func _trip(catches: Array) -> Dictionary:
	var t := Game.empty_result()
	t["catches"] = catches
	t["casts"] = 3
	return t


func test_every_deed_is_known_translated_and_named() -> void:
	var deeds := _quests().filter(func(q: Dictionary) -> bool: return Quests.is_event(q))
	assert_true(deeds.size() >= 6, "several deed quests")
	var events := {}
	for q: Dictionary in deeds:
		events[q["need"]["event"]] = true
		var text := TalkPanel.deed_text(q)
		assert_true(text != "" and not text.begins_with("QUEST_"), "%s says what to do: %s" % [q["id"], text])
		assert_true(NpcRoster.name_key(q["giver"]) != "", "%s has a giver with a name" % q["id"])
	assert_eq(events.size(), Quests.EVENTS.size(), "every kind of deed is asked for somewhere")


func test_each_deed_is_met_by_its_trip_only() -> void:
	var dawn := _quest("cemil_dawn")
	assert_true(Quests.event_met(dawn, _trip([_catch("istavrit", {"slot": "dawn"})])), "a fish at dawn")
	assert_true(not Quests.event_met(dawn, _trip([_catch("istavrit")])), "not one by day")
	assert_true(not Quests.event_met(dawn, _trip([])), "not an empty trip")
	var night := _quest("kemal_night")
	assert_true(Quests.event_met(night, _trip([_catch("lufer", {"slot": "night"})])), "a fish at night")
	var clean := _quest("hasan_clean")
	assert_true(Quests.event_met(clean, _trip([_catch("istavrit", {"unhook": {"clean": true, "time_s": 3.2, "cut": false}})])), "clean in 3.2 s")
	assert_true(not Quests.event_met(clean, _trip([_catch("istavrit", {"unhook": {"clean": true, "time_s": 4.5, "cut": false}})])), "clean but too slow")
	assert_true(not Quests.event_met(clean, _trip([_catch("istavrit", {"unhook": {"clean": false, "time_s": 2.0, "cut": false}})])), "fast with a mistake")
	assert_true(not Quests.event_met(clean, _trip([_catch("istavrit")])), "a fish never unhooked (a sabiki's extra) does not count")
	var dive := _quest("nuri_dive")
	assert_true(Quests.event_met(dive, _trip([_catch("sargoz", {"dives": 2})])), "a fish that dived and was landed")
	assert_true(not Quests.event_met(dive, _trip([_catch("sargoz")])), "not one that never dived")
	var release := _quest("yusuf_release")
	assert_true(Quests.event_met(release, _trip([_catch("istavrit", {"kept": false})])), "an undersize fish put back")
	assert_true(not Quests.event_met(release, _trip([_catch("istavrit")])), "not one kept")
	var variety := _quest("joao_variety")
	assert_true(Quests.event_met(variety, _trip([_catch("istavrit"), _catch("sargoz"), _catch("izmarit")])), "three species")
	assert_true(not Quests.event_met(variety, _trip([_catch("istavrit"), _catch("istavrit"), _catch("sargoz")])), "three fish of two species")


func test_a_trip_completes_an_active_deed_once_and_pays() -> void:
	var quests := _quests()
	var save := SaveGame.fresh()
	var k := Db.constants()
	var q := _quest("cemil_dawn")
	var trip := _trip([_catch("istavrit", {"slot": "dawn"})])
	assert_true(Quests.complete_events(save, quests, trip, k).is_empty(), "a deed not taken pays nothing")
	Quests.accept(save, q)
	assert_true(not Quests.can_complete(save, q, {}), "a deed is never handed over")
	var money := Economy.money(save)
	var done := Quests.complete_events(save, quests, trip, k)
	assert_eq(done.size(), 1, "the trip did it")
	assert_eq((done[0]["quest"] as Dictionary)["id"], "cemil_dawn", "that quest")
	assert_true(Quests.is_done(save, "cemil_dawn") and not Quests.is_active(save, "cemil_dawn"), "it is done")
	assert_eq(Economy.money(save), money + int(q["reward"]["money"]), "and paid")
	assert_true(Quests.complete_events(save, quests, trip, k).is_empty(), "never twice")
	var line := TalkPanel.done_text(done[0])
	assert_true(line.contains(tr(q["title_key"])) and line.contains(tr(q["thanks_key"])), "the summary names it and the giver's words")


func test_the_session_keeps_what_the_deeds_need() -> void:
	var s := FishingSession.new(Db.database(), Db.constants(), "lrf", "karakoy_east", {"slot": "dawn", "month": 5, "wind_dir": "NE", "wind_ms": 2.0})
	var ctx := s.context("istavrit")
	ctx["play"]["fish_length_cm"] = 18.0
	s.record_outcome(FightSim.OUTCOME_LANDED, ctx, 0.06, 2)
	s.note_unhook({"clean": true, "time_s": 2.4, "cut": false, "mistakes": 0})
	var c: Dictionary = (s.result()["catches"] as Array)[0]
	assert_eq(c["slot"], "dawn", "the time of day")
	assert_eq(int(c["dives"]), 2, "the dives")
	assert_true(bool(c["unhook"]["clean"]) and float(c["unhook"]["time_s"]) == 2.4, "how the hook came out")
	assert_true(Quests.event_met(_quest("hasan_clean"), s.result()), "a real trip meets the deed")



func _clean(time_s: float) -> Dictionary:
	return _catch("istavrit", {"unhook": {"clean": true, "time_s": time_s, "cut": false}})


func test_a_deed_asked_several_times_counts_over_trips() -> void:
	var quests := _quests()
	var save := SaveGame.fresh()
	var k := Db.constants()
	var q := _quest("hasan_clean5")
	assert_eq(Quests.times(q), 5, "five clean unhooks")
	assert_eq(Quests.times(_quest("hasan_clean")), 1, "a deed without times is asked once")
	Quests.accept(save, q)
	var money := Economy.money(save)
	var step := Quests.complete_events(save, quests, _trip([_clean(3.0), _clean(5.5)]), k)
	assert_eq(step.size(), 1, "the trip moved the quest on")
	assert_true(not step[0]["done"], "but did not finish it")
	assert_eq(int(step[0]["progress"]), 2, "two of them")
	assert_eq(Quests.progress(save, "hasan_clean5"), 2, "the count is kept")
	assert_eq(Economy.money(save), money, "nothing is paid yet")
	assert_true(Quests.is_active(save, "hasan_clean5"), "the quest stays taken")
	assert_true(Quests.complete_events(save, quests, _trip([_clean(7.0)]), k).is_empty(), "a slow unhook does not count")
	assert_eq(Quests.progress(save, "hasan_clean5"), 2, "nor change the count")
	var done := Quests.complete_events(save, quests, _trip([_clean(2.0), _clean(4.0), _clean(4.5)]), k)
	assert_eq(done.size(), 1, "the third trip finishes it")
	assert_true(done[0]["done"], "done")
	assert_true(Quests.is_done(save, "hasan_clean5"), "it is done")
	assert_eq(Economy.money(save), money + int(q["reward"]["money"]), "and paid once")
	assert_true(not (Quests.state(save)["progress"] as Dictionary).has("hasan_clean5"), "its count is cleared")
	assert_true(Quests.complete_events(save, quests, _trip([_clean(2.0)]), k).is_empty(), "never again")


func test_a_count_is_kept_by_the_save_and_an_older_save_starts_at_none() -> void:
	var save := SaveGame.fresh()
	Quests.accept(save, _quest("kemal_night5"))
	Quests.complete_events(save, _quests(), _trip([_catch("lufer", {"slot": "night"}), _catch("istavrit", {"slot": "night"})]), Db.constants())
	var back := SaveGame.from_data(JSON.parse_string(JSON.stringify(save)))
	assert_eq(back["status"], SaveGame.STATUS_OK, "the save reads back")
	assert_eq(Quests.progress(back["save"], "kemal_night5"), 2, "with the count")
	var old := SaveGame.fresh()
	old["quests"] = {"active": ["kemal_night5"], "done": []}
	assert_eq(Quests.progress(old, "kemal_night5"), 0, "a save from before the count starts at none")
	assert_true(typeof(old["quests"]["progress"]) == TYPE_DICTIONARY, "and gets the field on first use")


func test_a_deed_asked_several_times_says_so() -> void:
	var q := _quest("teresa_dawn3")
	var text := TalkPanel.deed_text(q)
	assert_true(text.contains("3") and text.contains(tr("QUEST_DEED_DAWN_CATCH")), "what and how many times: %s" % text)
	var line := TalkPanel.done_text({"quest": q, "done": false, "progress": 1, "times": 3})
	assert_true(line.contains(tr(q["title_key"])) and line.contains("1") and line.contains("3"), "the summary says how far it has come: %s" % line)
	for id: String in ["hasan_clean5", "kemal_night5", "yusuf_release3", "teresa_dawn3"]:
		var each := _quest(id)
		assert_true(Quests.times(each) >= 2 and each["need"]["event"] != "species_variety", "%s is asked several times" % id)
