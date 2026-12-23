extends "res://tests/test_base.gd"
## Taking the hook out of a landed fish (docs/data_model.md 5.7, 2026-12-19):
## grip it while it lies still, then the tool the hook's place needs.

var _k: Dictionary


func _setup() -> void:
	var errors: Array[String] = []
	_k = DataStore.load_constants(errors)


func _species(thrash: int = 10, teeth: int = 1, venomous: bool = false) -> Dictionary:
	return {"id": "test", "surface_thrash": thrash, "teeth": teeth, "venomous": venomous}


## Steps the fish until it lies still (or kicks, if kicks is true).
func _wait_for(u: Unhook, kicks: bool) -> void:
	var guard := 0
	while u.kicking != kicks and guard < 1000:
		u.step(1.0 / 30.0)
		guard += 1


func test_a_lure_is_never_swallowed_and_a_late_strike_on_bait_is() -> void:
	_setup()
	var counts := {"lure": {}, "late": {}, "on_time": {}}
	for i in 1000:
		var u := (float(i) + 0.5) / 1000.0
		for kind: String in counts:
			var site := Unhook.hook_site(_k, kind != "lure", 0.0 if kind == "late" else 1.0, u)
			counts[kind][site] = int(counts[kind].get(site, 0)) + 1
	assert_eq(int(counts["lure"].get("deep", 0)), 0, "a lure is struck at the take and never swallowed")
	assert_true(int(counts["lure"]["lip"]) > int(counts["lure"]["mouth"]), "most fish on a lure are hooked in the lip")
	assert_true(int(counts["late"]["deep"]) > int(counts["on_time"]["deep"]), "a late strike on bait lets more fish swallow it (%d against %d)" % [counts["late"]["deep"], counts["on_time"]["deep"]])
	assert_eq(Unhook.right_tool("lip"), "fingers", "a lip hook comes out by hand")
	assert_eq(Unhook.right_tool("mouth"), "pliers", "a hook in the mouth needs pliers")
	assert_eq(Unhook.right_tool("deep"), "cut", "a swallowed hook is left in and the line cut")


func test_a_grip_in_a_kick_slips_and_a_still_fish_is_held() -> void:
	_setup()
	var u := Unhook.new(_k, _species(), "lip", 5)
	_wait_for(u, true)
	var before := u.time_s
	assert_eq(u.grip(), "slipped", "a fish grabbed mid-kick slips out of the hand")
	assert_true(u.time_s > before + 1.0, "a slip costs time out of the water")
	assert_eq(u.stage, Unhook.STAGE_GRIP, "and the grip starts again")
	_wait_for(u, false)
	assert_eq(u.grip(), "gripped", "a fish lying still is held")
	assert_eq(u.stage, Unhook.STAGE_HOOK, "then the hook")
	assert_eq(u.grip(), "", "gripping again does nothing")


func test_a_venomous_fish_grabbed_mid_kick_stings() -> void:
	_setup()
	var u := Unhook.new(_k, _species(10, 1, true), "lip", 5)
	_wait_for(u, true)
	var before := u.time_s
	assert_eq(u.grip(), "stung", "the spines of a venomous fish sting a hand that grabs it kicking")
	assert_true(u.time_s - before >= float(_k["UNHOOK_STING_S"]), "a sting costs more time than a slip")


func test_each_place_needs_its_tool() -> void:
	_setup()
	var cases := [
		["lip", "fingers", "out"], ["lip", "pliers", "out"],
		["mouth", "fingers", "no_reach"], ["mouth", "pliers", "out"],
		["deep", "fingers", "no_reach"], ["deep", "pliers", "too_deep"], ["deep", "cut", "cut"],
	]
	for c: Array in cases:
		var u := Unhook.new(_k, _species(), String(c[0]), 9)
		_wait_for(u, false)
		u.grip()
		_wait_for(u, false)
		assert_eq(u.use(String(c[1])), String(c[2]), "%s with %s" % [c[0], c[1]])
	var good := Unhook.new(_k, _species(), "deep", 9)
	_wait_for(good, false)
	good.grip()
	_wait_for(good, false)
	good.use("cut")
	assert_true(good.is_done() and bool(good.result()["clean"]) and bool(good.result()["cut"]), "cutting a swallowed hook is the clean way")
	var waste := Unhook.new(_k, _species(), "lip", 9)
	_wait_for(waste, false)
	waste.grip()
	_wait_for(waste, false)
	waste.use("cut")
	assert_true(waste.is_done() and not bool(waste.result()["clean"]), "cutting a hook that could have come out is not clean")


func test_teeth_bite_fingers_and_a_kick_spoils_the_tool() -> void:
	_setup()
	var u := Unhook.new(_k, _species(10, 18), "lip", 3)
	_wait_for(u, false)
	u.grip()
	_wait_for(u, false)
	assert_eq(u.use("fingers"), "bitten", "fingers near a bluefish's teeth get bitten")
	_wait_for(u, false)
	assert_eq(u.use("pliers"), "out", "pliers take the hook out of a toothy fish")
	var w := Unhook.new(_k, _species(), "lip", 3)
	_wait_for(w, false)
	w.grip()
	_wait_for(w, true)
	assert_eq(w.use("fingers"), "wriggled", "a tool used while the held fish kicks slips")
	assert_eq(int(w.result()["mistakes"]), 1, "and counts as a mistake")


func test_a_thrashing_species_kicks_more() -> void:
	_setup()
	var share := {}
	for thrash in [1, 20]:
		var u := Unhook.new(_k, _species(thrash), "lip", 21)
		var kicking := 0
		for i in 3000:
			u.step(1.0 / 30.0)
			if u.kicking:
				kicking += 1
		share[thrash] = float(kicking) / 3000.0
	assert_true(share[20] > share[1] * 1.5, "a fish that thrashes spends more time kicking (%s against %s)" % [str(share[20]), str(share[1])])
	var a := Unhook.new(_k, _species(), "lip", 4)
	var b := Unhook.new(_k, _species(), "lip", 4)
	for i in 200:
		a.step(1.0 / 30.0)
		b.step(1.0 / 30.0)
		assert_eq(a.kicking, b.kicking, "the same seed kicks at the same time")


func test_the_view_runs_the_steps_and_finishes() -> void:
	_setup()
	var sp: Dictionary = {}
	for s: Dictionary in Db.database()["species"]:
		if s["id"] == "iskorpit":
			sp = s
	var view := UnhookView.new()
	view.size = Vector2(1280, 720)
	var done := [false]
	view.finished.connect(func() -> void: done[0] = true)
	var u := Unhook.new(_k, sp, "mouth", 8)
	view.open(u, sp, 18.0, "Scorpionfish · 18.0 cm")
	assert_true(view.is_open() and view._grip_button.visible and not view._tools.visible, "it opens on the grip")
	assert_eq(view._prompt.text, tr("UNHOOK_PROMPT_GRIP_VENOM"), "a venomous fish is named so before the grip")
	while u.kicking or u.time_s < 0.1:
		view.advance(1.0 / 30.0)
	assert_eq(view.press_grip(), "gripped", "the Grip key on a still fish")
	assert_true(view._tools.visible and not view._grip_button.visible, "then the three tools")
	assert_eq(view._prompt.text, tr("UNHOOK_SITE_MOUTH"), "the hook's place is named")
	while u.kicking:
		view.advance(1.0 / 30.0)
	assert_eq(view.press_tool("fingers"), "no_reach", "a wrong tool says why")
	assert_eq(view._feedback.text, tr("UNHOOK_EV_NO_REACH"), "in words")
	while u.kicking:
		view.advance(1.0 / 30.0)
	assert_eq(view.press_tool("pliers"), "out", "the right tool")
	for i in 60:
		view.advance(1.0 / 30.0)
	assert_true(done[0] and not view.visible, "the view closes after its last word")
	# A lip hook within reach: cutting it is named a mistake, not a fix.
	var lip := Unhook.new(_k, sp, "lip", 8)
	view.open(lip, sp, 18.0, "Scorpionfish · 18.0 cm")
	while lip.kicking or lip.time_s < 0.1:
		view.advance(1.0 / 30.0)
	view.press_grip()
	while lip.kicking:
		view.advance(1.0 / 30.0)
	assert_eq(view.press_tool("cut"), "cut", "the line is cut")
	assert_eq(view._feedback.text, tr("UNHOOK_EV_CUT_NEEDLESS"), "a needless cut is called one")
	view.free()


func test_the_hands_and_the_hook_follow_the_unhooking() -> void:
	_setup()
	var w := WaterView.new()
	w.set_stage("quay")
	var view := UnhookView.new()
	view.shot = w.shot
	var u := Unhook.new(_k, Db.record("species", "sargoz"), "lip", 3)
	view.open(u, Db.record("species", "sargoz"), 24.0, "White seabream")
	var frame := func(n: int) -> void:
		for i in n:
			view.advance(1.0 / 30.0)
			w.shot.pose_unhook(view, 1.0 / 30.0)
			w.shot.step(1.0 / 30.0)
	frame.call(30)
	var shot := w.shot
	assert_near(shot.share, 1.0, "the camera has come down to the fish", 1e-4)
	assert_true(w.camera.position.distance_to(shot.mouth) < 0.7 and not w.rig3d.visible, "close, and the rod is out of the picture")
	assert_true(not shot._hand_l.visible and not shot._hand_r.visible, "no hand on it yet")
	while u.kicking:
		frame.call(1)
	view.press_grip()
	frame.call(12)
	assert_true(shot._hand_l.visible and not shot._hand_r.visible, "the left hand grips")
	var hook := shot.hook_eye
	assert_true(hook.distance_to(shot.mouth) < 0.05, "the hook is at the lip (%.3f m)" % hook.distance_to(shot.mouth))
	while u.kicking:
		frame.call(1)
	view.press_tool("fingers")
	frame.call(3)
	assert_true(shot._hand_r.visible and not shot._pliers.visible, "a bare right hand for the fingers")
	frame.call(24)
	assert_true(shot.hook_eye.distance_to(shot.mouth) > 0.15, "and the hook leaves with it")
	shot.release()
	for i in 30:
		shot.step(1.0 / 30.0)
	assert_true(not shot.is_on() and w.rig3d.visible, "then the view is back at the angler's eye")
	assert_near(w.camera.position.y, WaterView.CAM_HEIGHT, "at its height", 1e-4)
	view.free()
	w.free()
