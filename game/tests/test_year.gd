extends "res://tests/test_base.gd"
## The angler's year: the twelve lessons, the water under the boat, and what
## the fish do about the bait (YearLessons, BoatWater).

var _db := Db.database()
var _k := Db.constants()


func _lesson(month: int) -> Dictionary:
	return YearLessons.of_month(Db.year(), month)


func _species(id: String) -> Dictionary:
	return Db.record("species", id)


## The hour a fish feeds best.
func _best_slot(sp: Dictionary) -> String:
	var best := "day"
	for s: String in Almanac.SLOTS:
		if float(sp["activity_by_slot"][s]) > float(sp["activity_by_slot"][best]):
			best = s
	return best


## Lets the bait hang at the month's fish until something is decided.
func _wait_for(water: BoatWater, seconds: float, at_fish: bool = true) -> void:
	var t := 0.0
	while t < seconds and water.phase == BoatWater.FISHING:
		if at_fish:
			for f: Dictionary in water.fish:
				if f["species_id"] == water.lesson["species_id"]:
					water.lower_to(float(f["home"]))
					break
		water.step()
		t += BoatWater.DT
		if water.phase == BoatWater.TAKE and water.taker["species_id"] != water.lesson["species_id"]:
			water.take_left_s = 0.0   # another kind: let it go
			water.step()


func test_twelve_months_twelve_real_fish() -> void:
	assert_true(Db.ok(), "the year loads: %s" % str(Db.errors))
	var ids := {}
	for m in range(1, 13):
		ids[_lesson(m)["species_id"]] = true
	assert_eq(ids.size(), 12, "a different fish every month")
	var bad: Dictionary = Db.year().duplicate(true)
	bad["lessons"][9]["month"] = 4
	assert_true(not YearLessons.validate(bad, _db).is_empty(), "bonito in April is refused")
	bad = Db.year().duplicate(true)
	bad["lessons"][0]["spot_id"] = "maro"
	assert_true(not YearLessons.validate(bad, _db).is_empty(), "and a fish where it is not found")


func test_each_lesson_offers_right_and_wrong_baits() -> void:
	for m in range(1, 13):
		var l := _lesson(m)
		var sp := _species(l["species_id"])
		var four := YearLessons.offer(_db, _k, l)
		assert_eq(four.size(), 4, "four things to put on in month %d" % m)
		var right := four.filter(func(o: Dictionary) -> bool: return BoatWater.dislikes(_k, Baiting.item_of(_db, o), sp) == "")
		assert_true(right.size() in [1, 2], "month %d: %d suit %s" % [m, right.size(), sp["id"]])
		var names := {}
		for o: Dictionary in four:
			names[[o["item_id"], o["rig"]]] = true
		assert_eq(names.size(), 4, "all different")
		assert_eq(YearLessons.offer(_db, _k, l), four, "the same four every time")


func test_the_right_hour_bait_and_depth_catch_the_fish_of_every_month() -> void:
	for m in range(1, 13):
		var l := _lesson(m)
		var sp := _species(l["species_id"])
		var water := BoatWater.new(_db, _k, l, _best_slot(sp), 100 + m)
		for o: Dictionary in YearLessons.offer(_db, _k, l):
			if BoatWater.dislikes(_k, Baiting.item_of(_db, o), sp) == "":
				water.set_option(o)
		_wait_for(water, 60.0)
		assert_eq(water.phase, BoatWater.TAKE, "month %d: %s takes" % [m, sp["id"]])
		assert_eq(water.known, {"hour": "right", "bait": "right", "depth": "right"}, "and all three are known")
		var h := water.strike()
		assert_eq(h.get("species_id"), sp["id"], "a strike hooks it")


## One key: hold to pull, let go while the line is too tight, and while the
## fish jumps, shakes its head or kicks on the line.
func _fight(ctx: Dictionary, seed_value: int) -> String:
	var fight := FightController.new(ctx, _k, seed_value)
	var t := 0.0
	while not fight.sim.is_over() and t < 120.0:
		var hud := fight.hud()
		var pull := float(hud["tension_ratio"]) < 0.75 and not fight.sim.jumping and not fight.sim.shaking and not fight.sim.kicking
		fight.advance(1.0 / 30.0, BoatWater.pull_input(_k, fight, pull))
		t += 1.0 / 30.0
	return fight.sim.outcome


func test_one_key_is_enough_to_land_most_of_them() -> void:
	for m in range(1, 13):
		var l := _lesson(m)
		var water := BoatWater.new(_db, _k, l, _best_slot(_species(l["species_id"])), 7)
		for o: Dictionary in YearLessons.offer(_db, _k, l):
			if BoatWater.dislikes(_k, Baiting.item_of(_db, o), _species(l["species_id"])) == "":
				water.set_option(o)
		var landed := 0
		var ends := {}
		for i in 20:
			var out := _fight(water.fight_context({"species_id": l["species_id"], "u": (i + 0.5) / 20.0, "timing_quality": 0.8, "depth_m": 8.0}), 40 + i)
			ends[out] = int(ends.get(out, 0)) + 1
			landed += int(out == FightSim.OUTCOME_LANDED)
		assert_true(landed >= 12, "month %d: %d of 20 landed: %s" % [m, landed, ends])


func test_a_wrong_hour_or_bait_is_shown_by_the_fish() -> void:
	var l := _lesson(12)   # squid at night
	var water := BoatWater.new(_db, _k, l, "day", 5)
	var sp := _species("kalamar")
	var wrong := {}
	var right := {}
	for o: Dictionary in YearLessons.offer(_db, _k, l):
		if BoatWater.dislikes(_k, Baiting.item_of(_db, o), sp) == "":
			right = o
		else:
			wrong = o
	water.set_option(wrong)
	_wait_for(water, 40.0)
	assert_eq([water.known["hour"], water.known["bait"]], ["wrong", ""], "by day it only shows that the hour is wrong")
	water.set_slot("night")
	assert_eq(water.known["hour"], "", "another hour: not known yet")
	_wait_for(water, 40.0)
	assert_eq([water.known["hour"], water.known["bait"]], ["right", "wrong"], "at night the bait is what is wrong")
	assert_true(water.why_bait in ["food", "size"], "and why")
	water.set_option(right)
	_wait_for(water, 40.0)
	assert_eq(water.phase, BoatWater.TAKE, "a squid jig at night takes it")
	water.take_left_s = 0.0
	water.step()
	assert_eq(water.phase, BoatWater.FISHING, "too late: it lets go")
	assert_eq(water.strike(), {}, "nothing on the line")


func test_the_picture_says_which_way_the_fish_lies() -> void:
	var l := _lesson(11)
	var water := BoatWater.new(_db, _k, l, "dawn", 9)
	water.set_option(YearLessons.offer(_db, _k, l)[0])
	for f: Dictionary in water.fish:
		if f["species_id"] == "lufer":
			f["home"] = 12.0
			f["y"] = 12.0
	water.lower_to(2.0)
	_wait_for(water, 8.0, false)
	assert_eq([water.known["depth"], water.depth_way], ["wrong", 1], "bluefish lie deeper than the bait")
	water.lower_to(12.0)
	assert_eq(water.known["depth"], "", "moving the bait asks again")


func test_a_lesson_is_paid_once_and_kept_with_the_quests() -> void:
	var save := SaveGame.fresh()
	var money := Economy.money(save)
	assert_eq(YearLessons.finish(save, Db.year(), 10, _k), int(Db.year()["reward_money"]), "October is paid")
	assert_eq(YearLessons.finish(save, Db.year(), 10, _k), 0, "once")
	assert_eq(Economy.money(save), money + int(Db.year()["reward_money"]), "into the purse")
	assert_true(YearLessons.is_done(save, 10) and not YearLessons.is_done(save, 11), "October is learnt, November is not")
	assert_eq(save.keys().size(), SaveGame.fresh().keys().size() + int(not SaveGame.fresh().has("quests")), "no new field in the save")
	for m in range(1, 13):
		YearLessons.finish(save, Db.year(), m, _k)
	assert_eq(YearLessons.done_count(save), 12, "a whole year")
	assert_eq(Economy.money(save), money + 12 * int(Db.year()["reward_money"]) + int(Db.year()["year_money"]), "with its own reward")


func test_the_picture_and_the_rules_agree_on_the_depth() -> void:
	var view := BoatView.new()
	view.size = Vector2(1280, 720)
	view.right = 384.0
	view.show_sea(BoatWater.new(_db, _k, _lesson(10), "dawn", 1))
	for d: float in [1.0, 5.0, 12.0, view.depth_m]:
		assert_near(view.depth_at(view.at_depth(d)), d, "a touch at %.0f m asks for %.0f m" % [d, d], 0.01)
	assert_true(view.tip().x < view.size.x - view.right and view.tip().y > 0.0, "the rod is in the picture")
	view.free()


func test_the_year_shows_every_month_once() -> void:
	var months: Array = []
	for season: String in YearScreen.SEASONS:
		months.append_array(YearScreen.SEASONS[season])
	months.sort()
	assert_eq(months, range(1, 13), "twelve months in four seasons")
	for m: int in [12, 1, 2]:
		assert_true(YearScreen.SEASONS["winter"].has(m), "month %d is winter" % m)


func test_a_learnt_lesson_is_there_after_a_reload() -> void:
	var save := SaveGame.fresh()
	YearLessons.finish(save, Db.year(), 12, _k)
	var back := SaveGame.from_data(JSON.parse_string(JSON.stringify(save)))["save"] as Dictionary
	assert_true(YearLessons.is_done(back, 12), "December is still learnt")


# ------------------------------------------------- the review of 2026-12-24

## The lesson's water with the bait on that the month's fish takes, at its hour.
func _ready_water(month: int, seed_value: int) -> BoatWater:
	var l := _lesson(month)
	var sp := _species(l["species_id"])
	var water := BoatWater.new(_db, _k, l, _best_slot(sp), seed_value)
	water.set_option(_option(l, true))
	return water


## One of the four baits on the board that the month's fish takes, or refuses.
func _option(l: Dictionary, right: bool) -> Dictionary:
	for o: Dictionary in YearLessons.offer(_db, _k, l):
		if (BoatWater.dislikes(_k, Baiting.item_of(_db, o), _species(l["species_id"])) == "") == right:
			return o
	return {}


func _count(water: BoatWater) -> int:
	return water.fish.filter(func(f: Dictionary) -> bool: return f["species_id"] == water.lesson["species_id"]).size()


## A boat with a fish on the line that the next step brings in.
func _boat_with_a_fish(month: int, species_id: String) -> BoatScreen:
	var l := _lesson(month)
	var boat := BoatScreen.new(l, _best_slot(_species(l["species_id"])), 5)
	boat.pick_bait(boat.offers.find(_option(l, true)))
	for f: Dictionary in boat.water.fish:
		if f["species_id"] == species_id:
			f["state"] = "take"
			boat.water.taker = f
			break
	boat.water.phase = BoatWater.TAKE
	boat.water.take_left_s = 1.0
	boat.press()
	boat.fight.sim.outcome = FightSim.OUTCOME_LANDED
	return boat


func test_a_lost_fish_swims_off_and_can_be_hooked_again() -> void:
	for m: int in [1, 10, 12]:
		var water := _ready_water(m, 100 + m)
		var had := _count(water)
		for i in had + 2:   # more often than there are fish
			_wait_for(water, 90.0)
			assert_eq(water.phase, BoatWater.TAKE, "month %d: a take after %d lost fish" % [m, i])
			water.strike()
			water.go_on()
			assert_eq(_count(water), had, "month %d: no fish is gone for good" % m)


func test_a_key_pressed_while_the_fish_comes_aboard_changes_nothing() -> void:
	var kept := Profile.save
	Profile.save = SaveGame.fresh()
	var boat := _boat_with_a_fish(10, "lufer")
	var left := [false]
	boat.closed.connect(func() -> void: left[0] = true)
	var option := boat.water.option
	var slot := boat.water.slot
	boat._process(0.03)
	assert_eq(boat.fight, null, "the fight is over")
	boat.press()
	boat.pick_bait((boat.offers.find(option) + 1) % boat.offers.size())
	boat.pick_slot("night" if slot != "night" else "day")
	for b: Node in boat.find_children("*", "Button", true, false):
		if (b as Button).text == TranslationServer.translate("PROTO_BACK"):
			(b as Button).pressed.emit()
	assert_eq([boat.water.option, boat.water.slot, left[0]], [option, slot, false], "bait, hour and boat stay as they are")
	for i in 40:
		boat._process(0.03)
	assert_eq(boat.water.phase, BoatWater.FISHING, "and the water lives on")
	assert_eq(boat.card, null, "a bluefish is not October's fish")
	boat.free()
	boat = _boat_with_a_fish(10, "palamut")
	for i in 40:
		boat._process(0.03)
	assert_true(boat.card != null and YearLessons.is_done(Profile.save, 10), "October's own fish ends the lesson")
	boat.free()
	Profile.save = kept


func test_a_fish_does_not_follow_the_bait_out_of_its_water() -> void:
	for m in range(1, 13):
		var water := _ready_water(m, 100 + m)
		var its := {}
		for f: Dictionary in water.fish:
			if f["species_id"] == water.lesson["species_id"]:
				its = f
		water.fish.assign([its])
		var home := float(its["home"])
		water.lower_to(home)
		water.bait_m = water.want_m
		its.merge({"x": 0.9, "y": water.bait_m, "state": "look", "left_s": float(_k["YEAR_LOOK_S"])}, true)
		water.lower_to(water.deep_m * 0.96 if home < water.deep_m * 0.5 else 0.5)
		for i in 300:
			water.step()
			assert_true(water.phase == BoatWater.FISHING or absf(water.bait_m - home) <= water.notice_m(), "month %d: taken at %.1f m, it lives at %.1f m" % [m, water.bait_m, home])
			if water.phase != BoatWater.FISHING:
				break
		if absf(water.bait_m - home) > water.notice_m():
			assert_true(water.known["depth"] != "right", "month %d: %.1f m is not called right for a fish at %.1f m" % [m, water.bait_m, home])


func test_moving_the_bait_takes_the_depth_mark_away_at_once() -> void:
	var boat := BoatScreen.new(_lesson(10), "dawn", 5)
	boat.pick_bait(0)
	boat.water.known["depth"] = "right"
	boat.refresh()
	boat.view.lowered.emit(12.0)
	boat._process(0.01)
	assert_eq(boat.water.known["depth"], "", "another depth: not known")
	assert_eq(boat._shown, boat.water.known, "and the marks are drawn again")
	boat.free()


func test_a_slow_drag_asks_about_the_depth_again() -> void:
	var water := _ready_water(10, 3)
	_wait_for(water, 60.0)
	assert_eq(water.known["depth"], "right", "bonito took there")
	water.strike()
	water.go_on()
	var from := water.want_m
	for i in 20:
		water.lower_to(from - 0.3 * i)
	assert_eq(water.known["depth"], "", "six metres up in small steps is another depth")


func test_the_new_bait_is_not_drawn_as_the_refused_one() -> void:
	var l := _lesson(10)
	var water := BoatWater.new(_db, _k, l, _best_slot(_species(l["species_id"])), 5)
	water.set_option(_option(l, false))
	_wait_for(water, 60.0)
	for i in 600:
		if water.fish.any(func(f: Dictionary) -> bool: return f["reason"] in ["food", "size"]):
			break
		water.step()
	assert_true(water.fish.any(func(f: Dictionary) -> bool: return f["reason"] in ["food", "size"]), "a fish turned the bait down")
	water.set_option(_option(l, true))
	assert_true(not water.fish.any(func(f: Dictionary) -> bool: return f["reason"] in ["food", "size"]), "the bait put on now was not refused")


func test_the_call_to_strike_stays_on_the_screen() -> void:
	var boat := BoatScreen.new(_lesson(10), "dawn", 5)
	boat.water.known["depth"] = "wrong"
	boat.water.depth_way = 1
	boat.water.phase = BoatWater.TAKE
	boat.water.events.append({"type": "take", "species_id": "lufer"})
	boat._hear()
	assert_eq(boat._hint.text, TranslationServer.translate("LESSON_TAKE"), "a bluefish has the bait: strike")
	boat.free()


func test_a_fish_on_its_way_into_the_boat_is_not_in_the_water_too() -> void:
	var boat := _boat_with_a_fish(10, "palamut")
	var its := boat.water.taker
	assert_eq(boat.view.in_water(its), false, "on the line it is drawn on the line")
	boat._process(0.03)
	assert_eq(boat.view.in_water(its), false, "and coming aboard it is drawn coming aboard")
	for f: Dictionary in boat.water.fish:
		assert_true(f == its or boat.view.in_water(f), "the others swim on")
	boat.free()


func test_a_level_from_a_lesson_is_told_on_its_card() -> void:
	var kept := Profile.save
	Profile.save = SaveGame.fresh()
	var l := _lesson(3)
	var water := _ready_water(3, 1)
	var up := Profile.finish_lesson(3)
	assert_true(int(up["to"]) > int(up["from"]), "the first lesson raises the level")
	var card := LessonCard.new(l, water, 20.0, up)
	var said := "\n".join(PackedStringArray(card.news))
	assert_true(said.contains(str(int(up["to"]))), "the new level: %s" % said)
	for id: String in up["items"]:
		assert_true(said.contains(TranslationServer.translate(Db.item(id)["name_key"])), "%s is named" % id)
	card.free()
	card = LessonCard.new(l, water, 20.0, {"paid": 60, "from": 4, "to": 4, "money": 0, "items": {}})
	assert_eq(card.news, [] as Array[String], "no new level: nothing to tell")
	card.free()
	Profile.save = kept
