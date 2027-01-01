extends "res://tests/test_base.gd"
## What the player does decides (2027-01-01, measured before: the Pull pad lost
## every fish on the preset drag, tapping Strike blindly cost nothing, a small
## fish could be reeled through its kicks, and no fish answered the retrieve).

const COND := {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3}
const PLACE := "karakoy_east"

var _db: Dictionary
var _k: Dictionary


func _setup() -> void:
	_db = DataStore.load_all("res://data")["database"]
	_k = DataStore.load_constants()


## Share of fights landed on the preset drag (a third of the reel's).
func _landed(species: String, tackle: String, policy: Callable, n: int = 40) -> float:
	var ctx := FightSetup.build(_db, species, tackle, PLACE, 0.5, COND, {}, _k)
	var won := 0
	for i in n:
		won += 1 if FightSim.new(ctx, _k, 0.8, i + 1).run(policy)["outcome"] == FightSim.OUTCOME_LANDED else 0
	return float(won) / n


func _reader(s: Dictionary) -> Dictionary:
	return {"reel": 0.0 if s["kicking"] else 1.0, "rod": 0.0 if s["jumping"] or s["shaking"] else 1.0, "drag_kg": float(_drag), "steer": 0.0}


var _drag := 0.0


func test_pulling_on_the_preset_drag_lands_fish() -> void:
	_setup()
	for pair: Array in [["istavrit", "capari"], ["lufer", "spin"], ["palamut", "spin"]]:
		_drag = float(FightSetup.build(_db, pair[0], pair[1], PLACE, 0.5, COND, {}, _k)["play"]["drag_kg"])
		assert_true(_landed(pair[0], pair[1], _reader) > 0.6, "%s: a player who answers the fish lands it on the drag the game set" % pair[0])


func test_the_anglers_own_pull_never_gives_line() -> void:
	_setup()
	var ctx := FightSetup.build(_db, "istavrit", "capari", PLACE, 0.5, COND, {}, _k)
	var f := FightSim.new(ctx, _k, 0.8, 3)
	var drag := f.f_max * 1.2   # the fish alone cannot take line
	var before := f.distance_m
	for i in 60:
		f.step({"reel": 1.0, "rod": 1.0, "drag_kg": drag})
		assert_true(f.distance_m <= before + 0.0001, "line comes in or stands, it does not run out")
		before = f.distance_m


func test_a_fish_stronger_than_the_drag_takes_line() -> void:
	_setup()
	var f := FightSim.new(FightSetup.build(_db, "palamut", "spin", PLACE, 0.85, COND, {}, _k), _k, 0.8, 3)
	var before := f.distance_m
	for i in 15:
		f.step({"reel": 1.0, "rod": 0.0, "drag_kg": f.f_max * 0.4})
	assert_true(f.distance_m > before, "it runs")


func test_reeling_a_small_fish_through_its_kicks_can_lose_it() -> void:
	_setup()
	var ctx := FightSetup.build(_db, "istavrit", "capari", PLACE, 0.5, COND, {}, _k)
	var lost := {"through": 0, "waits": 0}
	for way: String in lost:
		for i in 150:
			var f := FightSim.new(ctx, _k, 0.8, i + 1)
			f.energy = 0.0
			f.distance_m = 1.0
			var s := f.run(func(st: Dictionary) -> Dictionary: return {"reel": 0.0 if way == "waits" and st["kicking"] else 1.0, "rod": 0.0, "drag_kg": 2.0})
			lost[way] += 1 if s["outcome"] == FightSim.OUTCOME_LOST_AT_EDGE else 0
	assert_true(lost["through"] >= 8, "reeled through the kicks some fall off: %d of 150" % lost["through"])
	assert_true(lost["waits"] * 4 <= lost["through"], "waiting saves most of them: %d" % lost["waits"])


func _wait(species: Array, tackle: String, seed_value: int) -> WaitSim:
	var ctx := FightSetup.build(_db, species[0], tackle, PLACE, 0.5, COND, {}, _k)
	return WaitSim.new(ctx, _k, _db["species"], 30.0, seed_value)


## Hooked fish over n casts; strike(w) says when to strike, reel(w) how to reel.
func _hooked(tackle: String, n: int, strike: Callable, reel: Callable) -> Dictionary:
	var out := {"hooked": 0, "follow": 0, "follow_gone": 0, "take": 0}
	for i in n:
		var w := _wait(["lufer"], tackle, i + 1)
		while not w.is_over() and w.time_s < 120.0:
			w.advance(WaitSim.DT, {"strike": strike.call(w), "reel": reel.call(w)})
		for e: Dictionary in w.events:
			if out.has(e["event"]):
				out[e["event"]] += 1
	return out


func _on_time(w: WaitSim) -> bool:
	return w.phase == WaitSim.PHASE_TAKE and float(w._take["elapsed_s"]) >= 0.5


func test_striking_blindly_drives_the_fish_off() -> void:
	_setup()
	var half := func(_w: WaitSim) -> float: return 0.5
	var blind: Dictionary = _hooked("spin", 60, func(w: WaitSim) -> bool: return int(w.time_s * 30.0) % 12 == 0, half)
	var seen: Dictionary = _hooked("spin", 60, _on_time, half)
	assert_true(seen["hooked"] >= 10, "waiting for the bite hooks fish: %d" % seen["hooked"])
	assert_true(blind["hooked"] * 4 <= seen["hooked"], "tapping all the time does not: %d of %d" % [blind["hooked"], seen["hooked"]])


func test_an_early_strike_costs_seconds_not_the_cast() -> void:
	_setup()
	var w := _wait(["lufer"], "spin", 1)
	w.advance(WaitSim.DT, {"strike": true, "reel": 0.0})
	assert_eq(w.events[-1]["event"], "strike_empty", "it was empty")
	assert_true(w.is_wary(), "the fish draw back")
	w.time_s += float(_k["STRIKE_WARY_S"])
	assert_true(not w.is_wary(), "and come back")


func test_a_follower_wants_what_its_kind_wants() -> void:
	_setup()
	var fast := {"speed": 17}
	var slow := {"speed": 12}
	assert_eq(WaitSim.follow_want(_k, fast, 0.5), "faster", "a fast hunter chases")
	assert_eq(WaitSim.follow_want(_k, slow, 0.5), "stop", "a stalker takes a lure that stops")
	assert_eq(WaitSim.follow_want(_k, slow, 0.0), "move", "or one that starts to move")


## Whether the follower of a forced follow took, over n seeds, by the reel used.
func _answered(species: String, reel_before: float, reel_after: float, n: int = 80) -> float:
	var took := 0
	for i in n:
		var w := _wait([species], "spin", i + 1)
		w.advance(WaitSim.DT, {"reel": reel_before})
		if w.phase != WaitSim.PHASE_FISHING:
			continue   # another fish was quicker
		w.force_follow(species)
		while not w.follow.is_empty() and w.time_s < 20.0:
			w.advance(WaitSim.DT, {"reel": reel_after})
		took += 1 if w.phase == WaitSim.PHASE_TAKE else 0
	return float(took) / n


func test_answering_a_follower_makes_it_take() -> void:
	_setup()
	var right := _answered("lufer", 0.4, 0.9)
	var nothing := _answered("lufer", 0.4, 0.4)
	var wrong := _answered("lufer", 0.4, 0.0)
	assert_true(right > 0.8, "a chased lure that speeds up is taken: %.2f" % right)
	assert_true(nothing < right - 0.25, "doing nothing earns less: %.2f" % nothing)
	assert_eq(wrong, 0.0, "a lure that stops loses a chaser")


func test_only_a_moving_lure_is_followed() -> void:
	_setup()
	var half := func(_w: WaitSim) -> float: return 0.5
	assert_true(_hooked("spin", 60, _on_time, half)["follow"] > 5, "a lure is")
	assert_eq(_hooked("float", 30, _on_time, half)["follow"], 0, "a bait under a float is not")
	assert_eq(_hooked("capari", 30, _on_time, half)["follow"], 0, "nor are a sabiki's small flies")


func test_a_player_who_does_nothing_still_catches() -> void:
	_setup()
	var half := func(_w: WaitSim) -> float: return 0.5
	assert_true(_hooked("spin", 60, _on_time, half)["hooked"] >= 20, "a steady retrieve is still enough")


func test_every_follow_text_exists() -> void:
	for key: String in ["FOLLOW_FASTER", "FOLLOW_STOP", "FOLLOW_MOVE", "FOLLOW_SEEN", "FOLLOW_GONE", "FOLLOW_LOST_CHASER", "FOLLOW_LOST_STALKER"]:
		assert_true(tr(key) != key, key)


func test_the_picture_tells_a_chaser_from_a_stalker() -> void:
	var s := 2.6
	assert_true(FollowView.gap_px("faster", s, s) < FollowView.gap_px("faster", 0.0, s) * 0.3, "a chaser comes up to the lure")
	assert_true(absf(FollowView.gap_px("stop", s, s) - FollowView.gap_px("stop", 0.0, s)) < 20.0, "a stalker keeps its distance")


func test_the_screen_says_what_a_follower_wants_and_then_only_shows_it() -> void:
	UiTheme.install()
	var scr: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	scr.save_enabled = false
	scr.in_steps = true
	scr.setup("")
	scr.begin()
	scr.force_follow("lufer")
	assert_eq(scr.phase, FishingScreen.Phase.WAIT, "the lure is out")
	scr._step_wait(WaitSim.DT)
	assert_eq(scr._follow_says, tr("FOLLOW_FASTER"), "the first ones say what to do")
	scr._ui.follow_view.show_follow(scr._wait.follow, "spin_minnow", "day", 0.5, 2.6, 0.1)
	assert_true(scr._ui.follow_view.visible, "and a close look shows it")
	for i in FishingScreen.FOLLOW_TELLS:
		scr._on_follow("faster")
	assert_eq(scr._follow_says, tr("FOLLOW_SEEN"), "after that the player reads the wake")
	scr._on_follow("stop")
	assert_eq(scr._follow_says, tr("FOLLOW_STOP"), "the other kind is still told")
	scr.free()


## On a take the tip used to dive under the water's entry point and the line
## hung from it in a loop (seen 2027-01-01).
func test_a_fish_that_takes_pulls_the_line_straight() -> void:
	UiTheme.install()
	for hz: float in [60.0, 10.0]:
		var scr: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
		scr.save_enabled = false
		scr.in_steps = true
		scr.setup("")
		scr.begin()
		scr._overlay.size = Vector2(1280, 720)
		scr.force_follow("lufer")
		scr._wait_state = {"phase": WaitSim.PHASE_TAKE}
		scr._tip_kick = 0.9
		for i in int(hz):
			scr._step_rod_and_line(1.0 / hz)
		var pts := scr._rope.points
		assert_true(pts[0].y < scr._end_pos.y, "the tip stays above the water's entry at %d a second" % hz)
		var long := 0.0
		for i in pts.size() - 1:
			long += pts[i].distance_to(pts[i + 1])
		assert_true(long < pts[0].distance_to(scr._end_pos) * 1.03, "no loop at %d a second (%.0f px for %.0f)" % [hz, long, pts[0].distance_to(scr._end_pos)])
		scr.free()
