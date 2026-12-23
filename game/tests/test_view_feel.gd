extends "res://tests/test_base.gd"
## The picture's own reactions (2026-12-23): the crop, the jolt, the splash.

const SIZE := Vector2(1280, 720)


func test_the_picture_leans_in_and_comes_back() -> void:
	var f := ViewFeel.new()
	for i in 120:
		f.step(1.0 / 60.0, 1.5, Vector2(0.3, 0.4))
	assert_near(f.zoom, 1.5, "it reaches the zoom", 0.02)
	for i in 180:
		f.step(1.0 / 60.0, 1.0, Vector2(0.5, 0.5))
	assert_near(f.zoom, 1.0, "and comes back", 0.01)
	assert_near(f.tremble, 0.0, "at rest", 0.001)


func test_the_crop_never_shows_past_the_picture() -> void:
	var f := ViewFeel.new()
	f.jolt(1.0)
	for i in 240:
		f.shake(1.0)
		f.step(0.05, 1.0 + 0.8 * absf(sin(i * 0.2)), Vector2(1.2, -0.3))
		var t := f.transform(SIZE)
		var a := t * Vector2.ZERO
		var b := t * SIZE
		if a.x > 0.01 or a.y > 0.01 or b.x < SIZE.x - 0.01 or b.y < SIZE.y - 0.01:
			assert_true(false, "an edge shows at step %d: %s %s" % [i, a, b])
			return
	assert_true(f.zoom >= 1.0, "it never zooms out")


func test_less_motion_when_the_viewer_asks() -> void:
	var loud := ViewFeel.new()
	var calm := ViewFeel.new()
	calm.calm = true
	var most := [1.0, 1.0]
	for f: ViewFeel in [loud, calm]:
		f.jolt(1.0)
	for i in 60:
		loud.step(1.0 / 60.0, 1.4, Vector2(0.5, 0.5))
		calm.step(1.0 / 60.0, 1.4, Vector2(0.5, 0.5))
		most = [maxf(most[0], loud.zoom), maxf(most[1], calm.zoom)]
	assert_eq(calm.tremble, 0.0, "no shake")
	assert_true(most[1] - 1.0 < 0.4 * (most[0] - 1.0), "and a much smaller zoom")


## The line and the marks are drawn over the 3D sea: both must take one crop.
func test_the_drawing_over_the_sea_follows_the_lens() -> void:
	var yaw := WaterView.view_yaw
	WaterView.view_yaw = 0.0
	var w := WaterView.new()
	w.size = SIZE
	var f := ViewFeel.new()
	for i in 90:
		f.step(1.0 / 60.0, 1.8, Vector2(0.35, 0.45))
	w.set_crop(f.zoom, f.looked_at())
	var cam := w.camera
	for at: Vector2 in [Vector2(0.0, 12.0), Vector2(-3.0, 20.0), Vector2(6.0, 40.0)]:
		var drawn := f.transform(SIZE) * WaterView.project(at, 0.4, SIZE)
		# Through the lens by hand: onto the near plane, then into the frustum.
		var rel := Vector3(at.x, 0.4 - WaterView.CAM_HEIGHT, -at.y)
		var on := Vector2(rel.x, rel.y) * cam.near / -rel.z - cam.frustum_offset
		var seen := Vector2(0.5 + on.x / (cam.size * SIZE.aspect()), 0.5 - on.y / cam.size) * SIZE
		assert_true(drawn.distance_to(seen) < 0.5, "same place in the picture: %s and %s" % [drawn, seen])
	w.free()
	WaterView.view_yaw = yaw


func test_splashes_come_from_a_small_pool() -> void:
	var s := Splash3D.new()
	for i in 12:
		s.burst(Vector3(i, 0.0, -10.0), 0.5)
	assert_eq(s.live(), Splash3D.POOL, "never more than the pool")
	s.step(Splash3D.LIFE_S)
	assert_eq(s.live(), 0, "gone when their time is up")
	for mi: Node3D in s.get_children():
		assert_true(not mi.visible, "and not drawn")
	assert_eq(Splash3D.scale_at(5.0), 1.0, "its own size near by")
	assert_eq(Splash3D.scale_at(100.0), Splash3D.LARGEST, "at most this much larger far out")
	s.free()


func test_the_strain_hum_loops_without_a_click() -> void:
	var wav := CueSynth.make("strain")
	assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "it loops")
	var first := wav.data.decode_s16(0)
	var second := wav.data.decode_s16(2)
	var last := wav.data.decode_s16(wav.data.size() - 2)
	assert_true(absi(first - last) <= absi(second - first) * 2 + 40, "the end meets the start (%d, %d)" % [last, first])
