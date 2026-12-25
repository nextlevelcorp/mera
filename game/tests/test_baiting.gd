extends "res://tests/test_base.gd"
## Roadmap R20: baiting the hook by hand (owner decision D9).


func _cond() -> Dictionary:
	return {"slot": "dawn", "month": 10, "wind_dir": "NE", "wind_ms": 3}


func _pos() -> String:
	return Db.database()["spot"][0]["positions"][0]["id"]


func _session(rig: String) -> FishingSession:
	var s := FishingSession.new(Db.database(), Db.constants(), rig, _pos(), _cond())
	s.save = SaveGame.fresh()
	Inventory.add(s.save, "shrimp", 20)
	return s


## The hand moves along the way a stroke goes, v board widths a second, until
## the stroke is done or `upto` is reached; the bench is driven the same way.
func _push(kind: String, st: Dictionary, state: Dictionary, v: float, upto: float) -> void:
	for i in 2000:
		if float(state["at"]) >= upto:
			return
		Baiting.step(Db.constants(), kind, st, state, Baiting.way(kind, st, state) * v / 60.0, 1.0 / 60.0)


func _thread_of(kind: String) -> Dictionary:
	for st: Dictionary in Baiting.strokes(kind):
		if st["type"] == "thread":
			return st
	return {}


func test_every_kind_of_bait_has_its_own_strokes() -> void:
	for kind: String in Baiting.STROKES:
		var strokes := Baiting.strokes(kind)
		assert_true(strokes.size() >= 2 and strokes.size() <= 3, "%s has two or three strokes" % kind)
		for st: Dictionary in strokes:
			for locale: String in SaveGame.LANGUAGES:
				assert_true(TranslationServer.get_translation_object(locale).get_message(st["key"]) != "", "%s is translated to %s" % [st["key"], locale])
			for v: Vector2 in Baiting.rail(kind, st):
				assert_true(v.x >= 0.0 and v.x <= 1.0 and v.y >= 0.0 and v.y <= Baiting.ASPECT, "%s stays in the close-up: %s" % [st["key"], v])
	var db := Db.database()
	for pair: Array in [["shrimp", "shrimp"], ["ragworm", "ragworm"], ["mussel", "mussel"], ["live_istavrit", "live"]]:
		assert_eq(Baiting.bait_kind(Db.record("bait", pair[0])), pair[1], "%s is put on its own way" % pair[0])
	assert_eq(Baiting.kind_of(FightSetup.build(db, "istavrit", "lrf", _pos(), 0.5, _cond())["lure"]), "soft_plastic", "an LRF rig threads a soft plastic")


## Nobody's finger turns exactly where the bait does (seen in the browser,
## 2026-12-25: it stuck in the bend). One that follows the wire a hand's
## breadth ahead of the bait still brings it round.
func test_a_finger_that_turns_the_bend_early_still_brings_the_bait_round() -> void:
	var k := Db.constants()
	for kind: String in ["shrimp", "ragworm", "mussel", "soft_plastic"]:
		var st := _thread_of(kind)
		var state := Baiting.begin(st)
		var line := Baiting.rail(kind, st)
		var ahead := Baiting.length_of(line) - Baiting.length_of(Baiting.wire(kind)) - Baiting.GAP + 0.11
		var way := float(st["mark"]) + Baiting.GAP
		for i in 200:
			Baiting.step(k, kind, st, state, Baiting.tangent_at(line, ahead + way * i / 200.0) * way / 200.0, 1.0 / 60.0)
		assert_true(float(state["at"]) >= float(st["mark"]) - float(k["BAIT_MARK_TOL"]), "%s comes along to its mark: %.3f of %.3f" % [kind, state["at"], st["mark"]])


func test_a_movement_let_go_near_its_end_is_made() -> void:
	var k := Db.constants()
	for kind: String in Baiting.STROKES:
		for st: Dictionary in Baiting.strokes(kind):
			if st["type"] != "slide":
				continue
			var state := Baiting.begin(st)
			state["at"] = Baiting.goal(st) * 0.7
			assert_true(not Baiting.done(k, kind, st, state, false), "%s: most of the way is not enough" % st["key"])
			state["at"] = Baiting.goal(st) * 0.9
			assert_true(not Baiting.done(k, kind, st, state, true), "%s: a finger that is still down goes on" % st["key"])
			assert_true(Baiting.done(k, kind, st, state, false), "%s: let go near the end, it is made" % st["key"])


func test_a_bait_slips_off_until_it_is_past_the_barb() -> void:
	var k := Db.constants()
	var st := _thread_of("ragworm")
	var state := Baiting.begin(st)
	_push("ragworm", st, state, 0.3, float(k["BAIT_BARB"]) * 0.6)
	assert_eq(Baiting.let_go(k, st, state), "slip", "let go on the bare point: it slips off")
	assert_eq(float(state["at"]), -Baiting.GAP, "and lies before the point again")
	_push("ragworm", st, state, 0.3, float(k["BAIT_BARB"]) + 0.05)
	var held := float(state["at"])
	Baiting.step(k, "ragworm", st, state, -Baiting.way("ragworm", st, state) * 0.2, 1.0 / 60.0)
	assert_eq(float(state["at"]), held, "past the barb it does not come back")
	assert_eq(Baiting.let_go(k, st, state), "short", "and stays where it was let go, not far enough yet")
	assert_true(not Baiting.done(k, "ragworm", st, state, false), "so the stroke is not over")


func test_a_bait_sits_well_at_its_mark_and_bunches_up_past_it() -> void:
	var k := Db.constants()
	for kind: String in ["shrimp", "ragworm", "mussel", "soft_plastic"]:
		var st := _thread_of(kind)
		var good := Baiting.begin(st)
		_push(kind, st, good, 0.3, float(st["mark"]))
		assert_true(not Baiting.done(k, kind, st, good, true), "%s: the finger decides when it is enough" % kind)
		assert_eq(Baiting.let_go(k, st, good), "", "%s: let go at the mark" % kind)
		assert_true(Baiting.done(k, kind, st, good, false), "%s: is on" % kind)
		assert_true(Baiting.score(k, st, good) > 0.99, "%s: and sits well (%.2f)" % [kind, Baiting.score(k, st, good)])
		var far := Baiting.begin(st)
		_push(kind, st, far, 0.3, float(st["mark"]) + float(k["BAIT_MARK_TOL"]) + float(k["BAIT_BUNCH"]) * 0.8)
		assert_true(Baiting.score(k, st, far) < 0.4, "%s: pushed on, it bunches up (%.2f)" % [kind, Baiting.score(k, st, far)])
		assert_eq(Baiting.fault(k, st, far), "over", "%s: and the bench can say so" % kind)
		_push(kind, st, far, 0.3, 9.0)
		assert_true(Baiting.done(k, kind, st, far, true), "%s: there is an end to it" % kind)


func test_a_shove_tears_a_soft_bait_and_a_slow_push_does_not() -> void:
	var k := Db.constants()
	var score := {}
	for kind: String in ["ragworm", "soft_plastic"]:
		for v: float in [0.5, 2.6]:
			var st := _thread_of(kind)
			var state := Baiting.begin(st)
			_push(kind, st, state, v, float(st["mark"]))
			score[[kind, v]] = Baiting.score(k, st, state)
			if kind == "ragworm" and v > 1.0:
				assert_eq(Baiting.fault(k, st, state), "torn", "the worm tore")
	assert_true(score[["ragworm", 0.5]] > 0.99, "slowly it stays whole")
	assert_true(score[["ragworm", 2.6]] < 0.6, "a shove tears a worm (%.2f)" % score[["ragworm", 2.6]])
	assert_true(score[["soft_plastic", 2.6]] > score[["ragworm", 2.6]] + 0.2, "a soft plastic takes more (%.2f)" % score[["soft_plastic", 2.6]])


func test_a_live_bait_calms_down_in_a_still_hand() -> void:
	var k := Db.constants()
	var st: Dictionary = Baiting.strokes("live")[0]
	var still := Baiting.begin(st)
	var shaky := Baiting.begin(st)
	for i in 120:
		Baiting.step(k, "live", st, still, Vector2.ZERO, 1.0 / 60.0)
		Baiting.step(k, "live", st, shaky, Vector2(0.01 if i % 2 == 0 else -0.01, 0.0), 1.0 / 60.0)
	assert_true(Baiting.done(k, "live", st, still, true) and Baiting.score(k, st, still) == 1.0, "held still")
	assert_true(Baiting.score(k, st, shaky) < 0.3, "a shaking hand does not calm it (%.2f)" % Baiting.score(k, st, shaky))
	assert_eq(Baiting.fault(k, st, shaky), "shaken", "and is named")
	Baiting.let_go(k, st, still)
	assert_true(not Baiting.done(k, "live", st, still, true), "let go, it must be held again")


func test_a_thread_is_wound_by_going_round() -> void:
	var k := Db.constants()
	var st: Dictionary = Baiting.strokes("mussel")[2]
	var state := Baiting.begin(st)
	var turns := 0.0
	while not Baiting.done(k, "mussel", st, state, true) and turns < 10.0:
		turns += 1.0 / 40.0
		Baiting.step(k, "mussel", st, state, Vector2.from_angle(turns * TAU) * 0.02, 1.0 / 60.0)
	assert_true(absf(turns - float(st["turns"])) < 0.5, "%d turns: %.1f" % [int(st["turns"]), turns])


func test_the_quality_is_what_can_go_wrong() -> void:
	assert_true(is_equal_approx(Baiting.quality([1.0, 0.5]), 0.75), "the mean of the strokes that can go wrong")
	assert_eq(Baiting.quality([]), 1.0, "a lure on its snap is on")
	for kind: String in ["minnow", "sabiki"]:
		for st: Dictionary in Baiting.strokes(kind):
			assert_true(not Baiting.can_go_wrong(st), "%s only has to be done" % st["key"])
	assert_eq(Baiting.rating_key(0.9), "BAIT_RESULT_GOOD", "good")
	assert_eq(Baiting.rating_key(0.1), "BAIT_RESULT_POOR", "poor")


func test_the_choice_lists_every_rig_with_its_stock() -> void:
	var save := SaveGame.fresh()
	Inventory.add(save, "shrimp", 4)
	Inventory.add(save, "lrf_soft", 2)
	var opts := Baiting.options(Db.database(), save)
	var by_item := {}
	var shrimp_rigs: Array[String] = []
	for o: Dictionary in opts:
		by_item[o["item_id"]] = o
		if o["item_id"] == "shrimp":
			shrimp_rigs.append(String(o["rig"]))
	assert_eq(int(by_item["shrimp"]["stock"]), 4, "shrimp from the bag")
	assert_eq(shrimp_rigs, ["float", "bottom"] as Array[String], "goes under a float or on the bottom")
	assert_eq(int(by_item["lrf_soft"]["stock"]), 2, "soft plastics")
	assert_eq(by_item["lrf_soft"]["rig"], "lrf", "on the light rod")
	assert_eq(int(by_item["live_istavrit"]["stock"]), 0, "no legal horse mackerel yet")
	assert_eq(by_item["live_istavrit"]["kind"], "live", "a live bait")


func test_a_new_rig_must_be_rigged_by_hand_first() -> void:
	var s := _session("lrf")
	assert_true(not s.needs_baiting(s.context("istavrit")), "the rig in hand at arrival is ready")
	s.rig = "spin"
	s.rig_changed()
	assert_true(s.needs_baiting(s.context("istavrit")), "a changed rig needs rigging")
	assert_true(s.bait_hook(s.context("istavrit"), 0.6), "rigged")
	assert_true(not s.needs_baiting(s.context("istavrit")), "and is ready")
	assert_true(is_equal_approx(float(s.context("istavrit")["lure"]["rig_quality"]), 0.6), "the quality goes into the catch context")


func test_a_badly_put_on_bait_draws_fewer_fish() -> void:
	var k := Db.constants()
	var db := Db.database()
	var good := FightSetup.build(db, "istavrit", "float", _pos(), 0.5, _cond())
	var poor := FightSetup.build(db, "istavrit", "float", _pos(), 0.5, _cond(), {"rig_quality": 0.0})
	var env := CatchModel.environment(k, good["spot"], good["position"], _cond())
	var a1 := float(CatchModel.attraction(k, good["species"], good["lure"], good["play"], env, 10.0)["attraction"])
	var a0 := float(CatchModel.attraction(k, poor["species"], poor["lure"], poor["play"], env, 10.0)["attraction"])
	assert_true(is_equal_approx(a0, a1 * float(k["RIG_Q_MIN"])), "a poor baiting keeps RIG_Q_MIN of the draw (%.4f vs %.4f)" % [a0, a1])
	assert_true(not poor["play"].has("rig_quality"), "the setting does not leak into play")


func test_a_badly_put_on_shrimp_flies_off_and_is_stolen_more() -> void:
	var lost := [0, 0]
	var stolen := [0, 0]
	for i in 2:
		var q := 1.0 if i == 0 else 0.0
		var s := _session("float")
		Inventory.add(s.save, "shrimp", 400)
		for n in 200:
			if s.needs_baiting(s.context("istavrit")):
				s.bait_hook(s.context("istavrit"), q)
			if s.cast(s.context("istavrit"), 0.8)["bait_lost"]:
				lost[i] += 1
				continue
			if s.bait_mouthed():
				stolen[i] += 1
	assert_eq(lost[0], 0, "a perfectly baited shrimp never flies off")
	assert_true(lost[1] > 40, "a poorly baited one often does (%d of 200)" % lost[1])
	assert_true(stolen[1] > stolen[0], "and is stolen more (%d vs %d)" % [stolen[1], stolen[0]])


func test_a_well_hooked_live_bait_lasts_longer() -> void:
	var vig := []
	for q: float in [1.0, 0.0]:
		var s := _session("float")
		Inventory.add_fish(s.save, "istavrit", 16.0, 0.05, "2026-11-18")
		s.float_bait = "live_istavrit"
		s.bait_hook(s.context("lufer"), q)
		s.wear_live(20.0)
		vig.append(float(s.live["vigor"]))
	assert_true(vig[0] > vig[1], "well hooked it swims on (%.2f vs %.2f)" % vig)


func test_a_lost_lure_must_be_tied_on_again() -> void:
	var s := _session("lrf")
	var ctx := s.context("istavrit")
	s.record_outcome(FightSim.OUTCOME_LINE_BREAK, ctx, 0.0)
	assert_true(s.needs_baiting(s.context("istavrit")), "a new lure goes on by hand")


## The finger on the bench, the way each stroke goes, at v board widths a second.
func _by_hand(p: BaitScreen, kind: String, item: String, v: float) -> float:
	var got := [-1.0]
	p.done.connect(func(q: float) -> void: got[0] = q)
	p.open_rig(kind, "x", item)
	var b: BaitBench = p.bench
	for i in 4000:
		if not p.visible:
			break
		if b.stroke >= Baiting.strokes(kind).size():
			b._process(1.0 / 60.0)   # the result is read
			continue
		var st: Dictionary = Baiting.strokes(kind)[b.stroke]
		var at := Vector2(0.5, 0.3)
		b.press(at)
		var on := b.stroke
		for n in 900:
			if b.stroke != on or (st["type"] == "thread" and float(b.state["at"]) >= float(st["mark"])):
				break
			at += Baiting.way(kind, st, b.state) * v / 60.0 if st["type"] != "wind" else Vector2.from_angle(n * 0.2) * 0.02
			b.move(at)
			b._process(1.0 / 60.0)
		b.release()
	return got[0]


func test_every_bait_goes_on_by_hand() -> void:
	for pair: Array in [["shrimp", "shrimp"], ["ragworm", "ragworm"], ["mussel", "mussel"], ["live", "live_istavrit"],
			["soft_plastic", "lrf_soft"], ["soft_plastic", "lrf_worm"], ["minnow", "spin_minnow"], ["sabiki", "capari_rig"]]:
		var p := BaitScreen.new()
		var q := _by_hand(p, pair[0], pair[1], 0.4)
		assert_true(not p.visible, "%s: it closes when the bait is on" % pair[1])
		assert_true(q > 0.95, "%s: a calm hand puts it on well (%.2f)" % [pair[1], q])
		p.free()
	var hasty := BaitScreen.new()
	var q := _by_hand(hasty, "ragworm", "ragworm", 3.0)
	assert_true(q < 0.8, "a hasty one tears the worm (%.2f)" % q)
	assert_true(hasty.bench.why == "BAIT_WHY_TORN", "and is told why: %s" % hasty.bench.why)
	hasty.free()


func test_the_screen_asks_for_baiting_before_a_cast() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "float", _cond())
	scr.setup("")
	Inventory.add(Profile.save, "shrimp", 5)
	scr.begin_charge()
	assert_true(scr._bait_screen.visible and scr._bait_screen.stage == "choose", "a bare hook opens the baiting screen on the choice")
	assert_eq(scr.phase, FishingScreen.Phase.READY, "and does not start the cast")
	var lrf := {}
	for o: Dictionary in Baiting.options(Db.database(), Profile.save):
		if o["item_id"] == "lrf_soft":
			lrf = o
	scr._on_bait_chosen(lrf)
	assert_eq(scr.rig, "lrf", "choosing a soft plastic switches to the light rod")
	assert_eq(scr._bait_screen.stage, "rig", "then the hook")
	assert_eq(scr._bait_screen.kind, "soft_plastic", "with the soft plastic")
	scr._on_baited(1.0)
	scr.begin_charge()
	assert_eq(scr.phase, FishingScreen.Phase.CHARGE, "baited, the cast charges")
	scr.free()


## The screen covers everything, so the 3D water behind it rests: baiting by
## hand needs every frame the phone has (2026-12-25).
func test_the_water_rests_while_the_hook_is_baited() -> void:
	var scr := FishingScreen.new()
	scr.request = Game.fishing_request("", "", "float", _cond())
	scr.setup("")
	var view := SubViewport.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.add_child(scr)
	scr.open_baiting()
	# Hiding a Control does not hide the 3D scene under it: the viewport has to stop.
	assert_true(view.disable_3d, "nothing in 3D is drawn behind the board")
	scr._bait_screen.visible = false
	assert_true(not view.disable_3d, "and the sea is back when the board closes")
	scr.open_baiting()
	view.remove_child(scr)
	assert_true(not view.disable_3d, "leaving the water gives the 3D view back")
	view.free()
	scr.free()


func test_a_bait_waits_where_the_finger_left_it() -> void:
	var p := BaitScreen.new()
	p.open_rig("minnow", "x", "spin_minnow")
	var b: BaitBench = p.bench
	var st: Dictionary = Baiting.strokes("minnow")[0]
	b.press(Vector2(0.9, 0.5))
	b.move(Vector2(0.9, 0.5) + Baiting.way("minnow", st, b.state) * 0.04)
	b.release()
	assert_eq(b.stroke, 0, "half way and lifted: the stroke is not over")
	var at := float(b.state["at"])
	assert_true(at > 0.03, "it moved with the finger, wherever that was")
	b.press(Vector2(0.1, 0.1))
	assert_eq(float(b.state["at"]), at, "a new touch elsewhere does not make it jump")
	b.move(Vector2(0.1, 0.1) + Baiting.way("minnow", st, b.state) * 0.2)
	b._process(0.016)
	assert_eq(b.stroke, 1, "and carries on from there")
	p.free()


func test_a_second_finger_or_an_emulated_mouse_does_not_end_a_stroke() -> void:
	var p := BaitScreen.new()
	p.open_rig("minnow", "x", "spin_minnow")
	var b: BaitBench = p.bench
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)
	b.size = Vector2(1280, 720)
	var touch := func(index: int, at: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = index
		e.position = b.to_px(at)
		e.pressed = down
		b._gui_input(e)
	touch.call(0, Vector2(0.5, 0.3), true)
	assert_true(b.touching, "the thumb took the hook")
	touch.call(1, Vector2(0.1, 0.1), true)
	touch.call(1, Vector2(0.1, 0.1), false)
	assert_true(b.touching, "a palm touching and lifting does not let go of it")
	var m := InputEventMouseButton.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = false
	b._gui_input(m)
	assert_true(b.touching, "nor does the mouse event the phone makes from the touch")
	p.free()


func test_the_leader_key_breaks_no_word() -> void:
	var p := BaitScreen.new()
	var key := p._leader
	var room := key.offset_right - key.offset_left - key.get_theme_stylebox("normal").get_minimum_size().x
	for locale: String in SaveGame.LANGUAGES:
		var words := TranslationServer.get_translation_object(locale)
		for l: Dictionary in Db.database()["leader"]:
			for word: String in String(words.get_message(l["name_key"])).split(" "):
				var wide := key.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, key.get_theme_font_size("font_size")).x
				assert_true(wide <= room, "%s: %s needs %.0f of %.0f" % [locale, word, wide, room])
	p.free()


func test_each_bait_says_what_it_suits() -> void:
	var by_item := {}
	for o: Dictionary in Baiting.options(Db.database(), Profile.save):
		by_item[o["item_id"]] = Baiting.good_for(Db.database(), Db.constants(), o)
	assert_true("SPECIES_BLUEFISH" in by_item["spin_minnow"] and not "SPECIES_PICAREL" in by_item["spin_minnow"], "a minnow for the hunters, not the picarel: %s" % str(by_item["spin_minnow"]))
	assert_true("SPECIES_HORSE_MACKEREL" in by_item["shrimp"] and not "SPECIES_BLUEFISH" in by_item["shrimp"], "shrimp for the crustacean eaters: %s" % str(by_item["shrimp"]))
	assert_true("SPECIES_PICAREL" in by_item["capari_rig"], "the sabiki takes the plankton picker")
	assert_true("SPECIES_WHITE_BREAM" in by_item["mussel"] and "SPECIES_GILTHEAD" in by_item["mussel"], "mussel for the breams: %s" % str(by_item["mussel"]))
	assert_true("SPECIES_STRIPED_BREAM" in by_item["ragworm"], "worm for the bream of the sand: %s" % str(by_item["ragworm"]))
	assert_true("SPECIES_ANCHOVY" in by_item["capari_fine"] and not "SPECIES_ANCHOVY" in by_item["capari_big"], "tiny hooks for tiny mouths")
	assert_true("SPECIES_BONITO" in by_item["capari_big"], "large feathers for bonito: %s" % str(by_item["capari_big"]))
	for id: String in by_item:
		assert_true(not (by_item[id] as Array).is_empty(), "%s is good for something" % id)
	var here := Baiting.good_for(Db.database(), Db.constants(), {"rig": "float", "float_bait": "mussel", "item_id": "mussel"}, ["sargoz"])
	assert_eq(here, ["SPECIES_WHITE_BREAM"] as Array[String], "at a place only its own fish are named")
