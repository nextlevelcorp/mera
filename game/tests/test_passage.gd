extends "res://tests/test_base.gd"
## The view between two views (PassageView), its picture of the water
## (WaterColumn), the bait it names, and the street drawn in kept layers.


func _rows(spot_id: String, month: int, slot: String) -> Array:
	return Almanac.today(Db.database(), Db.constants(), Db.record("spot", spot_id), month, slot)["species"]


func test_every_place_has_a_picture_in_every_season() -> void:
	for spot: Dictionary in Db.database()["spot"]:
		var where := Almanac.deepest(spot)
		assert_true(not where.is_empty() and not BoatDrift.is_boat(where), "%s has water at its shore" % spot["id"])
		for month: int in [1, 4, 7, 10]:
			var c := WaterColumn.new()
			c.size = Vector2(1280, 720)
			c.show_place(spot, where, "evening", _rows(spot["id"], month, "evening"), 7)
			for f: Dictionary in c.fish:
				var at: Vector2 = f["at"]
				assert_true(at.x > 0.05 and at.x < 0.95, "%s in %s is in the picture" % [f["species_id"], spot["id"]])
				assert_true(at.y > WaterColumn.SURFACE and at.y < 0.9, "%s in %s is in the water" % [f["species_id"], spot["id"]])
				assert_true(String(f["level"]) != "out", "a fish out of season is not shown")
			c.free()


func test_the_fish_do_not_lie_on_each_other() -> void:
	var worst := 0.0
	for spot: Dictionary in Db.database()["spot"]:
		var rows := _rows(spot["id"], 10, "evening").filter(func(r: Dictionary) -> bool: return r["level"] != "out").slice(0, 7)
		var card: Array[Rect2] = [Rect2(0.18, 0.82, 0.64, 0.18)]
		var fish := WaterColumn.lay_out(rows, Db.database(), 20.0, Vector2(1280, 720), card)
		for i in fish.size():
			var a := _box(fish[i])
			for j in range(i + 1, fish.size()):
				worst = maxf(worst, a.intersection(_box(fish[j])).get_area() / a.get_area())
	assert_true(worst < 0.25, "at most a quarter of one is behind another: %.2f" % worst)


func _box(f: Dictionary) -> Rect2:
	var half := Vector2(float(f["px"]) * 0.5, float(f["px"]) * 0.18)
	return Rect2((f["at"] as Vector2) * Vector2(1280, 720) - half, half * 2.0)


func test_a_name_at_the_edge_stays_on_the_screen() -> void:
	var font := ThemeDB.fallback_font
	for text: String in ["Carapau-do-Mediterrâneo", "Lüfer"]:
		for x: float in [0.0, 70.0, 640.0, 1230.0, 1280.0]:
			var box := WaterColumn.tag_box(font, text, Vector2(x, 300.0), 1280.0)
			assert_true(box.position.x >= 4.0 and box.end.x <= 1276.0, "%s at %d: %s" % [text, x, box])
	var middle := WaterColumn.tag_box(font, "Lüfer", Vector2(640.0, 300.0), 1280.0)
	assert_near(middle.get_center().x, 640.0, "under its fish where there is room", 1.0)


func test_deeper_is_lower() -> void:
	var last := 0.0
	for d: float in [0.0, 2.0, 5.0, 10.0, 20.0]:
		var y := WaterColumn.depth_y(d, 20.0, 720.0)
		assert_true(y > last, "%.0f m" % d)
		last = y


func test_a_tap_finds_the_fish() -> void:
	var c := WaterColumn.new()
	c.size = Vector2(1280, 720)
	var spot := Db.record("spot", "galata_bridge")
	c.show_place(spot, Almanac.deepest(spot), "evening", _rows("galata_bridge", 10, "evening"), 7)
	assert_true(c.fish.size() >= 4, "October has fish")
	for f: Dictionary in c.fish:
		assert_eq(c.fish_at((f["at"] as Vector2) * c.size), f["species_id"], "on it")
	assert_eq(c.fish_at(Vector2(640, 20)), "", "none in the sky")
	c.free()


func test_the_bait_for_a_fish_and_the_fish_for_a_bait_agree() -> void:
	var db := Db.database()
	var k := Db.constants()
	for sp: Dictionary in db["species"]:
		var best := Baiting.best_for(db, k, sp)
		assert_true(not best.is_empty(), "there is something to put on for %s" % sp["id"])
		var seen := {}
		var last := INF
		for b: Dictionary in best:
			assert_true(not seen.has(b["item_id"]), "%s once for %s" % [b["item_id"], sp["id"]])
			seen[b["item_id"]] = true
			assert_true(float(b["rank"]) <= last, "best first")
			last = float(b["rank"])
	for o: Dictionary in Baiting.options(db, SaveGame.fresh()):
		for name_key: String in Baiting.good_for(db, k, o):
			var sp: Dictionary = (db["species"] as Array).filter(func(s: Dictionary) -> bool: return s["name_key"] == name_key)[0]
			assert_true(Baiting.best_for(db, k, sp).any(func(b: Dictionary) -> bool: return b["item_id"] == o["item_id"]), "%s for %s both ways" % [o["item_id"], sp["id"]])


func test_the_bait_in_the_bag_is_named_first() -> void:
	var sp := Db.record("species", "lufer")
	var best := Baiting.best_for(Db.database(), Db.constants(), sp)
	assert_true(best.size() >= 2, "a bluefish takes more than one lure")
	var save := SaveGame.fresh()
	save["inventory"]["items"] = []
	Inventory.add(save, best[1]["item_id"], 1)
	assert_eq(PassageView.in_bag(best, save)["item_id"], best[1]["item_id"], "what the player has")
	save["inventory"]["items"] = []
	assert_eq(PassageView.in_bag(best, save)["item_id"], best[0]["item_id"], "with an empty bag the best there is")


func test_the_view_names_the_fish_and_its_bait() -> void:
	Profile.open("")
	var v := PassageView.new()
	v.show_place(Db.record("spot", "galata_bridge"), "karakoy_east", {"slot": "evening", "month": 10})
	assert_true(v._tip.text.contains(v.column.fish[0]["name"]), "the likeliest fish: %s" % v._tip.text)
	assert_true(v.column.bait != "", "with its bait on the line")
	v.free()


## The angler of the opening lends a sabiki; the next picture told of mussel
## for a sea bream (seen in the browser, 2026-12-24).
func test_the_first_trip_names_a_fish_for_the_rig_that_was_lent() -> void:
	Profile.open("")
	var lent := FightSetup.lure_id(FishingScreen.FIRST_TRIP_RIG)
	for h: Dictionary in Homes.all(Db.constants()):
		for month in range(1, 13):
			for slot: String in ["dawn", "day", "evening", "night"]:
				var v := PassageView.new()
				v.show_place(Db.record("spot", h["spot_id"]), "", {"slot": slot, "month": month})
				assert_eq(v.column.bait, lent, "%s, month %d, %s" % [h["id"], month, slot])
				assert_true(v._tip.visible, "%s, month %d, %s: named" % [h["id"], month, slot])
				v.free()
	SaveGame.record_catch(Profile.save, "sargoz", 20.0, 0.2, "2026-12-24")
	var later := PassageView.new()
	later.show_place(Db.record("spot", "sesimbra_port"), "", {"slot": "day", "month": 12})
	assert_true(later._tip.text.contains(later.column.fish[0]["name"]), "afterwards the likeliest fish again: %s" % later._tip.text)
	later.free()
	Profile.open("")


func test_the_steps_make_the_same_screen_as_the_setup() -> void:
	var a := FishingScreen.new()
	a.setup("")
	var b := FishingScreen.new()
	b.in_steps = true
	for step: Callable in b.build_steps(""):
		step.call()
	assert_eq(b.phase, a.phase, "ready to cast")
	assert_eq(b.get_child_count(), a.get_child_count(), "with everything on it")
	var parts := b._water.parts_in_view()
	var steps := b.unveil_steps()
	assert_eq(steps.size(), parts.size() + 1, "a step for each part and one for the keys")
	assert_true(not parts.is_empty() and not parts[0].visible, "hidden first")
	for step: Callable in steps:
		step.call()
	for p: Node3D in parts:
		assert_true(p.visible, "%s is back" % p.name)
	a.free()
	b.free()


func test_the_street_draws_again_only_what_moves() -> void:
	var w := WorldScreen.new()
	w.profile_path = ""
	w.conditions = {"slot": "day", "month": 7, "wind_dir": "N", "wind_ms": 3}
	w.setup()
	var still := 0
	var moving := 0
	for th: StreetThing in w._things:
		if th.every_s < 0.0:
			still += 1
			assert_true(not th.step(1.0, Rect2(-100, -100, 1000, 1000)), "%s is kept" % th.kind)
		elif th.every_s == 0.0:
			moving += 1
	assert_true(still > 20 and moving > 5, "%d stand, %d move" % [still, moving])
	w._process(0.016)
	for th: StreetThing in w._things:
		assert_near(th.position.y + th.pen.position.y, 0.0, "the pen draws in the area's own coordinates", 0.001)
		if th.kind == "player":
			assert_near(th.position.y, w.walk.pos.y * w.area.px_per_m, "the player is sorted by the feet", 0.01)
	var before := w._things.size()
	w.conditions["slot"] = "night"
	w.apply_conditions()
	assert_true(w._things.size() > before / 2 and w._stand.get_child_count() >= w._things.size(), "made anew at night")
	w.free()


func test_a_far_thing_is_not_drawn_again() -> void:
	var th := StreetThing.new("walker", null, Vector2(5, 5), 16.0, func(_ci: Node2D, _k: String, _d: Variant) -> void: pass, 0.0)
	assert_true(th.step(0.016, Rect2(0, 0, 20, 12)), "in view")
	th.stand(Vector2(60, 5))
	assert_true(not th.step(0.016, Rect2(0, 0, 20, 12)), "out of view")
	th.free()
