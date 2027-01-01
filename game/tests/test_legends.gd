extends "res://tests/test_base.gd"
## The named big fish (roadmap R24, 2026-12-23): the data, who tells what and
## when, the days they are about, how one shows itself and takes, the net at
## the wall, and what the save keeps.

const DAY := "2026-12-23"


func _legend(id: String) -> Dictionary:
	for l: Dictionary in Db.legends():
		if l["id"] == id:
			return l
	return {}


## A date the fish is about (or away) on.
func _date(id: String, about: bool) -> String:
	for d in 28:
		var date := "2026-11-%02d" % (d + 1)
		if Legends.is_about(Db.constants(), id, date) == about:
			return date
	return ""


## A fishing session at the fish's own place and hour, with its story heard.
func _session(l: Dictionary, rig: String, date: String) -> FishingSession:
	var s := FishingSession.new(Db.database(), Db.constants(), rig, l["position"], {"slot": l["slot"], "month": 10, "wind_dir": "W", "wind_ms": 3.0, "weather": "clear"})
	s.save = SaveGame.fresh()
	s.legends = Db.legends()
	s.date = date
	Legends.hear(s.save, l["id"], "who")
	return s


func test_every_shore_has_one_named_fish_with_people_who_tell_of_it() -> void:
	assert_true(Db.ok(), "the data loads (%s)" % str(Db.errors))
	assert_eq(Db.legends().size(), Db.database()["spot"].size(), "one for each spot")
	for l: Dictionary in Db.legends():
		var sp := Db.record("species", l["species"])
		assert_true(float(l["length_cm"]) > 0.85 * float(sp["length_max_cm"]), "%s is a giant of its kind" % l["id"])
		for key: String in [l["name_key"], l["story_key"]]:
			assert_true(TranslationServer.translate(key) != key, "%s is translated" % key)


func test_the_loader_refuses_a_fish_nobody_here_tells_of() -> void:
	var shop := {"lures": [{"id": "spin_minnow"}, {"id": "shrimp"}]}
	var r := Legends.load_legends(Db.database(), shop)
	assert_true(not r["ok"], "the squid's reward is not sold in this shop")
	assert_eq((r["errors"] as Array).size(), 1, "and that is the only fault: %s" % str(r["errors"]))


func test_the_story_comes_first_then_the_others_tell() -> void:
	var l := _legend("galata_sultan")
	var save := SaveGame.fresh()
	var quests := [{"id": "q1", "giver": "hasan"}]
	assert_eq(Legends.clue_from(l, "hasan", save, quests), "", "Hasan says nothing before the story is known")
	assert_eq(Legends.clue_from(l, "selma", save, quests), "", "nor does the tackle seller")
	assert_eq(Legends.clue_from(l, "recep", save, quests), "who", "the fishmonger tells the story")
	Legends.hear(save, l["id"], "who")
	assert_eq(Legends.clue_from(l, "recep", save, quests), "", "once")
	assert_eq(Legends.clue_from(l, "selma", save, quests), "how", "the tackle seller answers with the rig")
	assert_eq(Legends.clue_from(l, "hasan", save, quests), "", "Hasan keeps his secret from a stranger")
	(Quests.state(save)["done"] as Array).append("q1")
	assert_eq(Legends.clue_from(l, "hasan", save, quests), "where", "and tells it once a quest of his is done")
	Legends.hear(save, l["id"], "where")
	Legends.hear(save, l["id"], "where")
	assert_eq((Legends.entry(save, l["id"])["heard"] as Array).size(), 2, "a clue is noted once")
	Legends.land(save, l, 4.0, DAY)
	assert_eq(Legends.clue_from(l, "selma", save, quests), "", "nothing is left to tell once it was landed")


func test_it_is_about_on_most_days_the_same_for_everyone() -> void:
	var k := Db.constants()
	var days := 0
	for m in 12:
		for d in 28:
			if Legends.is_about(k, "moda_commodore", "2027-%02d-%02d" % [m + 1, d + 1]):
				days += 1
	assert_near(days / 336.0, float(k["LEGEND_HERE_SHARE"]), "the share of days", 0.08)
	assert_eq(Legends.is_about(k, "moda_commodore", DAY), Legends.is_about(k, "moda_commodore", DAY), "the same answer twice")


func test_it_is_met_only_at_its_place_hour_and_day_by_one_who_heard_of_it() -> void:
	var k := Db.constants()
	var l := _legend("galata_sultan")
	var here := _date(l["id"], true)
	var c := {"slot": l["slot"]}
	var save := SaveGame.fresh()
	var hunt := func(position: String, conditions: Dictionary, date: String) -> bool:
		return not Legends.hunted(Db.legends(), k, save, l["spot"], position, conditions, date).is_empty()
	assert_true(not hunt.call(l["position"], c, here), "not before anyone told of it")
	Legends.hear(save, l["id"], "who")
	assert_true(hunt.call(l["position"], c, here), "at its place, hour and day")
	assert_true(not hunt.call("karakoy_east", c, here), "not from another place")
	assert_true(not hunt.call(l["position"], {"slot": "day"}, here), "not at another hour")
	assert_true(not hunt.call(l["position"], c, _date(l["id"], false)), "not on a day it is away")
	Legends.lost(save, l["id"], here)
	assert_true(not hunt.call(l["position"], c, here), "not again on the day it was lost")
	assert_eq(int(Legends.entry(save, l["id"])["met"]), 1, "the loss is remembered")


func test_it_shows_itself_and_takes_its_own_rig_only() -> void:
	var l := _legend("sarayburnu_drummer")
	var date := _date(l["id"], true)
	for rig: String in [l["rig"], "spin"]:
		var signs := 0
		var takes := 0
		for i in 12:
			var s := _session(l, rig, date)
			s.seed_counter = 100 + i
			var w := s.start_wait(s.context(l["species"]), 38.0, 0.0)
			assert_true(not w.legend.is_empty(), "it is there with either rig")
			for t in int(90.0 / WaitSim.DT):
				w.step()
			for e: Dictionary in w.events:
				if e["event"] == "legend_sign":
					signs += 1
					assert_eq(bool(e["shy"]), rig != String(l["rig"]), "it is shy of the wrong rig")
				if e.has("legend"):
					takes += 1
		assert_true(signs >= 12, "it shows itself (%d signs, %s)" % [signs, rig])
		if rig == String(l["rig"]):
			assert_true(takes >= 5, "and takes its own rig (%d takes)" % takes)
		else:
			assert_eq(takes, 0, "and never the wrong one")


func test_the_other_fish_do_not_notice_it() -> void:
	var l := _legend("sarayburnu_drummer")
	var run := func(date: String) -> Array:
		var s := _session(l, "spin", date)
		s.seed_counter = 7
		var w := s.start_wait(s.context(l["species"]), 38.0, 0.0)
		for t in int(60.0 / WaitSim.DT):
			w.step()
		return w.events.filter(func(e: Dictionary) -> bool: return not String(e["event"]).begins_with("legend"))
	assert_eq(run.call(_date(l["id"], true)), run.call(_date(l["id"], false)), "the same seed gives the same takes with it there or away")


func test_hooked_it_fights_as_itself_and_comes_up_in_a_net() -> void:
	var l := _legend("sarayburnu_drummer")
	var s := _session(l, l["rig"], _date(l["id"], true))
	var ctx := s.fight_context({"species_id": l["species"], "u": 0.5, "distance_m": 24.0, "timing_quality": 0.7, "legend": l})
	assert_eq(ctx["legend"]["id"], l["id"], "the context carries it")
	assert_near(float(ctx["play"]["fish_length_cm"]), float(l["length_cm"]), "at its own length", 0.01)
	assert_eq(ctx["species"]["strength"], l["fight"]["strength"], "with its own strength")
	assert_true(Db.record("species", l["species"])["strength"] != l["fight"]["strength"], "the species record is left alone")
	assert_true(bool(ctx["play"]["net"]), "and a net at the wall")
	var landed := 0
	for i in 12:
		var f := FightSim.new(ctx, Db.constants(), 0.8, i + 1)
		var r := f.run(func(st: Dictionary) -> Dictionary:
			var line := float(st["line_strength_kg"])
			if st["in_landing"]:
				return {"reel": 0.0 if f.kicking else 0.9, "rod": 0.0, "drag_kg": line * 0.5}
			return {"reel": 1.0, "rod": 1.0 if f.diving else 0.0, "drag_kg": line * 0.7})
		if r["outcome"] == FightSim.OUTCOME_LANDED:
			landed += 1
	assert_true(landed >= 8, "a careful angler lands it (%d of 12)" % landed)


## Two of them could not be landed by anyone until 2027-01-01.
func test_every_named_fish_can_be_landed() -> void:
	for l: Dictionary in Db.legends():
		var wire := {"leader_id": Gear.LEADER} if int(l["fight"]["teeth"]) >= 10 else {}
		var ctx := FightSetup.build(Db.database(), l["species"], l["rig"], l["position"], 0.5, {"slot": l["slot"], "month": 10, "wind_dir": "SW", "wind_ms": 3}, wire, Db.constants())
		ctx["species"] = Legends.species_of(l, ctx["species"])
		ctx["play"]["fish_length_cm"] = float(l["length_cm"])
		ctx["play"]["net"] = true
		var landed := 0
		for i in 10:
			var f := FightSim.new(ctx, Db.constants(), 0.85, i + 1)
			var r := f.run(func(st: Dictionary) -> Dictionary:
				return {"reel": 0.0 if st["kicking"] else 1.0, "rod": 1.0 if st["diving"] else 0.0, "drag_kg": f.b_eff * 0.7})
			landed += 1 if r["outcome"] == FightSim.OUTCOME_LANDED else 0
		assert_true(landed >= 6, "%s: a careful angler lands it (%d of 10)" % [l["id"], landed])


func test_landed_it_is_let_go_and_kept_on_the_wall() -> void:
	var l := _legend("galata_sultan")
	var save := SaveGame.fresh()
	var money := int(save["money"])
	Legends.land(save, l, 4.2, DAY)
	assert_true(Legends.is_caught(save, l["id"]), "caught for good")
	assert_eq(Legends.caught_count(Db.legends(), save), 1, "and counted")
	assert_eq(int(save["money"]), money + int(l["reward"]["money"]), "the reward's money")
	assert_eq(SaveGame.from_data(JSON.parse_string(JSON.stringify(save)))["status"], SaveGame.STATUS_OK, "the save loads again")
	assert_eq(int(AnglerLevel.parts(save, [], Db.constants())["legends"]), int(Db.constants()["LEVEL_XP_LEGEND"]), "and it counts for the angler's level")


func test_a_version_4_save_gains_its_wall() -> void:
	var v4 := SaveGame.fresh()
	v4.erase("wall")
	v4["version"] = 4
	SaveGame.record_catch(v4, "lufer", 30.0, 0.3, "2026-12-01")
	var loaded := SaveGame.from_data(v4)
	assert_eq(loaded["status"], SaveGame.STATUS_MIGRATED, "version 4 migrates")
	assert_eq(loaded["save"]["wall"]["legends"], {}, "with an empty wall")
	assert_eq(int(loaded["save"]["log"]["lufer"]["count"]), 1, "the log is kept")
	var broken: Dictionary = (loaded["save"] as Dictionary).duplicate(true)
	broken["wall"] = []
	assert_eq(SaveGame.from_data(broken)["status"], SaveGame.STATUS_RESET, "a broken wall resets the save")


func test_the_album_shows_only_what_was_heard() -> void:
	var save := SaveGame.fresh()
	var card := func() -> Dictionary:
		return AlbumPanel.legend_cards(save).filter(func(c: Dictionary) -> bool: return c["id"] == "galata_sultan")[0]
	assert_eq(card.call()["name"], "???", "a stranger's name is not known")
	Legends.hear(save, "galata_sultan", "who")
	assert_eq(card.call()["name"], TranslationServer.translate("LEGEND_GALATA_SULTAN"), "then it is")
	assert_eq((card.call()["lines"] as Array)[1], TranslationServer.translate("LEGEND_LINE_WHEN") % "?", "its hour is still a question")
	Legends.hear(save, "galata_sultan", "when")
	assert_eq((card.call()["lines"] as Array)[1], TranslationServer.translate("LEGEND_LINE_WHEN") % TranslationServer.translate("SLOT_DAWN"), "until someone tells it")
	Legends.land(save, _legend("galata_sultan"), 4.2, DAY)
	assert_true(card.call()["caught"], "landed")
