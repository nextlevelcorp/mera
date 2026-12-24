extends "res://tests/test_base.gd"
## The 3D view's size follows the frame rate (QualityGovernor).


func _run(g: QualityGovernor, seconds: float, fps: Callable) -> void:
	var t := 0.0
	while t < seconds:
		var d := 1.0 / float(fps.call(g.scale()))
		g.frame(d)
		t += d


func test_a_big_screen_starts_coarser_than_a_small_one() -> void:
	assert_eq(QualityGovernor.start_step(Vector2(1280, 720)), 0, "the design size is drawn whole")
	var phone := QualityGovernor.STEPS[QualityGovernor.start_step(Vector2(2400, 1080))]
	assert_true(phone < 1.0 and phone >= 0.6, "a phone's full screen is not: %.2f" % phone)


func test_a_slow_view_gets_coarser_until_it_runs_well() -> void:
	QualityGovernor.kept = -1
	var g := QualityGovernor.new(Vector2(1280, 720))
	# Short of fill rate: the time of a frame goes with its pixels.
	_run(g, 40.0, func(s: float) -> float: return minf(60.0, 30.0 / (s * s)))
	assert_true(g.scale() < 0.85, "it went down: %.2f" % g.scale())
	assert_true(30.0 / (g.scale() * g.scale()) >= QualityGovernor.SLOW_FPS, "far enough")
	assert_eq(QualityGovernor.new(Vector2(1280, 720)).step_now, g.step_now, "the next visit begins there")
	QualityGovernor.kept = -1


func test_a_step_that_buys_nothing_is_taken_back() -> void:
	QualityGovernor.kept = -1
	var g := QualityGovernor.new(Vector2(1280, 720))
	_run(g, 30.0, func(_s: float) -> float: return 35.0)
	assert_eq(g.step_now, 0, "the pixels were not what was slow")
	QualityGovernor.kept = -1


func test_a_fast_view_gets_finer_but_not_back_to_what_was_slow() -> void:
	QualityGovernor.kept = -1
	var g := QualityGovernor.new(Vector2(2400, 1080))
	var began := g.step_now
	_run(g, 60.0, func(_s: float) -> float: return 60.0)
	assert_eq(g.step_now, 0, "from %d up to the whole size" % began)
	_run(g, 60.0, func(s: float) -> float: return 60.0 if s < 0.9 else 40.0)
	assert_eq(g.step_now, 1, "one step down, and it stays")
	QualityGovernor.kept = -1


func test_one_long_frame_changes_nothing() -> void:
	QualityGovernor.kept = -1
	var g := QualityGovernor.new(Vector2(1280, 720))
	for i in 20:
		assert_true(not g.frame(2.0), "a load is not slowness")
	QualityGovernor.kept = -1
