extends "res://tests/test_base.gd"
## Quests that ask for a deed in one trip (2026-12-20): land at dawn or at
## night, unhook cleanly, land a fish that dived, put an undersize fish back,
## several species in one trip. The trip that does it completes and pays.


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

