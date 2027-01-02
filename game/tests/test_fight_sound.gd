extends "res://tests/test_base.gd"
## The fight is heard (2027-01-02): the reel sounds when its handle turns, the
## drag when the fish takes line, at any frame rate, and the strain follows
## the fish's beats. On a phone at 60 frames a second both had been at -40 dB.

const FPS: Array[int] = [30, 60, 120]

var _k := Db.constants()


## In the tree, where it can play.
func _director() -> SoundDirector:
	var d := SoundDirector.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	if d._wind == null:
		d._ready()
	return d


func _run_loudness(fps: int) -> float:
	var ctx := FightSetup.build(Db.database(), "levrek", "lrf", "karakoy_east", 0.6, {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3})
	var fight := FightController.new(ctx, _k, 3)
	var d := _director()
	var loudest := -80.0
	for i in fps * 3:
		var hud := fight.advance(1.0 / fps, {"reel": 0.0, "rod": 0.0, "drag_kg": 0.1, "steer": 0.0})
		d.set_line_out(float(hud["line_rate_m_s"]))
		d._process(1.0 / fps)
		loudest = maxf(loudest, d._drag.volume_db)
	d.free()
	return loudest


func test_a_run_is_as_loud_at_every_frame_rate() -> void:
	var at_30 := _run_loudness(30)
	for fps in FPS:
		var heard := _run_loudness(fps)
		assert_true(heard > -14.0, "at %d frames a second the drag is heard, %.1f dB" % [fps, heard])
		assert_near(heard, at_30, "and as loud as at 30", 1.5)


func test_the_line_rate_is_the_rules_own() -> void:
	var ctx := FightSetup.build(Db.database(), "levrek", "lrf", "karakoy_east", 0.6, {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3})
	var fight := FightController.new(ctx, _k, 3)
	var input := {"reel": 0.0, "rod": 0.0, "drag_kg": 0.1, "steer": 0.0}
	var first := fight.advance(1.0 / 30.0 + 0.0001, input)
	assert_true(float(first["line_rate_m_s"]) > 0.1, "a running fish takes line")
	var between := fight.advance(0.001, input)
	assert_eq(between["line_rate_m_s"], first["line_rate_m_s"], "a frame between two steps of the rules does not stop it")


func test_the_reel_is_silent_until_its_handle_turns() -> void:
	var d := SoundDirector.new()
	d.set_reel(0.0, 0.8)
	assert_true(d._reel_target_db <= -79.0, "a rod lifted with the reel still makes no reel sound")
	d.set_reel(0.3, 0.0)
	var slow := d._reel_target_db
	var slow_pitch := d._reel_target_pitch
	d.set_reel(1.0, 0.0)
	assert_true(slow > -40.0 and d._reel_target_db > slow and d._reel_target_pitch > slow_pitch, "wound faster, it is louder and higher")
	var free := d._reel_target_pitch
	d.set_reel(1.0, 0.9)
	assert_true(d._reel_target_pitch < free, "and it labours under a heavy load")
	d.free()


func test_the_drag_ticks_by_the_metre() -> void:
	var d := SoundDirector.new()
	d.set_line_out(0.5)
	var slow := d._drag_target_pitch
	d.set_line_out(1.0)
	assert_near(d._drag_target_pitch, slow * 2.0, "twice the line, twice the ticks", 0.01)
	d.set_line_out(-1.0)
	assert_true(d._drag_target_db <= -79.0, "line coming in does not tick")
	d.free()
	var ratchet := CueSynth.make("ratchet")
	assert_true(ratchet.loop_mode == AudioStreamWAV.LOOP_FORWARD and ratchet.loop_end * 2 == ratchet.data.size(), "the ratchet loops over its whole length")


func test_the_strain_is_heard_with_the_beat() -> void:
	var d := _director()
	var levels: Array[float] = []
	for load: float in [0.7, 1.0]:
		d.set_tension(load, 0.0)
		for i in 12:
			d._process(1.0 / 60.0)
		levels.append(d._hum.volume_db)
	assert_true(levels[1] > levels[0] + 4.0, "a beat of a fifth of a second is heard in the hum: %.1f to %.1f dB" % [levels[0], levels[1]])
	d.free()


func test_the_rod_bends_by_its_own_power() -> void:
	# A 41 cm bluefish on the spinning rod pulls a third of the line's strength
	# and most of what the rod can lift: the bar stays calm, the rod does not.
	var fight := FightController.new(FightSetup.build(Db.database(), "lufer", "spin", "karakoy_east", 0.95, {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3}), _k, 3)
	var hud := fight.advance(0.1, {"reel": 0.0, "rod": 0.0, "drag_kg": fight.drag_max_kg, "steer": 0.0})
	assert_true(float(hud["tension_ratio"]) < 0.4, "the line is far from breaking, %.2f" % hud["tension_ratio"])
	assert_true(float(hud["rod_load"]) > 0.6, "and the rod is well loaded, %.2f" % hud["rod_load"])


func test_the_screen_sounds_the_reel_wherever_it_turns() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.size = Vector2(1280, 720)
	screen.setup("")
	screen._overlay.size = Vector2(1280, 720)
	screen._reel_pad.size = Vector2(260, 300)
	screen._sound = _director()
	screen.cast_with_power(0.9)
	var guard := 0
	while screen.phase == FishingScreen.Phase.FLIGHT and guard < 600:
		screen._process(1.0 / 60.0)
		guard += 1
	_hold(screen, true, false)
	assert_true(screen._sound._reel_target_db > -40.0, "winding a lure in is heard")
	_hold(screen, false, false)
	assert_true(screen._sound._reel_target_db < -70.0, "and stops with the thumb")
	guard = 0
	while screen.phase != FishingScreen.Phase.FIGHT and guard < 60:
		guard += 1
		screen.force_bite("lufer", 0.9)
		screen._wait._take["elapsed_s"] = 0.5 * float(screen._wait._take.get("window_s", 1.0))
		screen.strike()
		screen._process(1.0 / 60.0)
	assert_eq(screen.phase, FishingScreen.Phase.FIGHT, "a fish is on")
	_hold(screen, false, true)
	assert_true(screen._sound._reel_target_db < -70.0, "a rod lifted with the reel still makes no reel sound")
	assert_true(screen._rig.tension > float(screen._hud["tension_ratio"]), "and the hands feel the rod's load")
	# The debug menu's hard run pulls the rod flat, and the screen says to let go.
	# Also with a 13 cm horse mackerel on, which has hardly any breath.
	var sim := screen._controller.sim
	sim.hook_hold = 1.0
	_hold(screen, false, false)
	assert_true(not screen._ui.pull_well.flat, "nothing to warn of yet")
	sim.f_max = 0.028
	sim.e0 = 0.296
	screen.debug_run()
	guard = 0
	while float(screen._hud["flat_s"]) < 0.5 and guard < 300 and screen.phase == FishingScreen.Phase.FIGHT:
		guard += 1
		screen.set_fight_input(false, 0.0, true, 0.33)
		screen._process(1.0 / 60.0)
	assert_true(screen._ui.pull_well.flat, "the rim of the Pull key warns, and not for a blink only")
	assert_eq(FishingScreen.move_hint_key(screen._hud), "FIGHT_FLAT_HINT", "and the callout says to let go")
	screen.set_fight_input(false, 0.0, false, 0.33)
	for i in 6:
		screen._process(1.0 / 60.0)
	assert_true(not screen._ui.pull_well.flat, "let go, the warning is over")
	screen._sound.free()
	screen._sound = null
	screen.free()


func _hold(screen: FishingScreen, reel: bool, pull: bool) -> void:
	for i in 50:
		screen.set_fight_input(reel, 0.0, pull, 0.33)
		screen._process(1.0 / 60.0)
