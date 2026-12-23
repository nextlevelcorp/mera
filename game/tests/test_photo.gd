extends "res://tests/test_base.gd"
## The photo mode (owner, 2026-12-23: "photograph the fish from any angle and
## share it"): the player holds up the catch, a finger goes round, the picture
## comes out as a print. The game sends nothing and saves nothing in the save.


func test_the_photo_shows_the_player_of_the_streets() -> void:
	assert_eq(PhotoShot.FIGURE, WorldScreen.PLAYER_FIGURE, "the same person as in the street")


func test_every_pose_holds_the_fish_by_its_own_hands() -> void:
	for how: String in PhotoShot.POSES:
		for cm: float in [8.0, 17.0, 23.9, 24.0, 42.0, 80.0, 110.0]:
			var length := cm / 100.0
			var h := PhotoShot.holding(how, length)
			var mouth: Vector3 = h["mouth"]
			var tail: Vector3 = h["tail"]
			var name := "%s, %.0f cm: " % [how, cm]
			assert_near(mouth.distance_to(tail), length, name + "drawn at its real length", 0.002)
			assert_true(minf(mouth.y, tail.y) > 0.6 and mouth.z > 0.1, name + "off the ground, before the body")
			for side: String in ["right", "left"]:
				var hand: Vector3 = h[side]
				var shoulder := Vector3(-0.17 if side == "right" else 0.17, 1.38, 0.0)
				assert_true(hand.distance_to(shoulder) < 0.72, name + side + " arm reaches")
			if length < PhotoShot.SMALL_M:
				assert_true((h["right"] as Vector3).y > mouth.y + 0.05 and tail.y < mouth.y, name + "hangs from the line under the fist")
			else:
				for side: String in ["right", "left"]:
					var near := Geometry3D.get_closest_point_to_segment(h[side], mouth, tail)
					assert_true(near.distance_to(h[side]) <= 0.08 * length + 0.001, name + side + " hand is on the fish")


func test_the_line_runs_from_the_fist_to_the_mouth() -> void:
	var shot := PhotoShot.new()
	shot.set_fish("istavrit", 17.0)
	for i in 30:
		shot.step(0.1)
		var ends: Array[Vector3] = [shot._line.transform * Vector3(0.0, 0.5, 0.0), shot._line.transform * Vector3(0.0, -0.5, 0.0)]
		assert_true(ends[0].distance_to(shot._hands["right"]) < 0.05, "out of the fist")
		assert_true(ends[1].distance_to(shot._hands["mouth"]) < 0.02, "to the swinging fish")
	shot.free()


func test_the_key_goes_through_the_poses() -> void:
	var shot := PhotoShot.new()
	var seen := {}
	for i in PhotoShot.POSES.size():
		seen[shot.pose] = true
		shot.next_pose()
	assert_eq(seen.size(), PhotoShot.POSES.size(), "each once")
	assert_eq(shot.pose, 0, "and round again")
	shot.free()


func test_the_camera_stays_before_the_angler_and_near() -> void:
	var shot := PhotoShot.new()
	for i in 50:
		shot.drag(Vector2(0.3, 0.3))
		shot.closer(1.3)
	assert_near(shot.turn.x, PhotoShot.TURN.x, "no further round one way", 0.001)
	assert_near(shot.turn.y, PhotoShot.TIP.y, "or up", 0.001)
	assert_near(shot.far, PhotoShot.NEAR_FAR.x, "or nearer", 0.001)
	for i in 50:
		shot.drag(Vector2(-0.3, -0.3))
		shot.closer(0.7)
	assert_near(shot.turn.x, PhotoShot.TURN.y, "nor the other way", 0.001)
	assert_near(shot.turn.y, PhotoShot.TIP.x, "or down", 0.001)
	assert_near(shot.far, PhotoShot.NEAR_FAR.y, "or away", 0.001)
	assert_true(PhotoShot.TURN.y < PI * 0.5, "the sea stays behind the angler")
	shot.free()


func test_there_is_a_place_to_stand_on_every_stage() -> void:
	for kind: String in Stage3D.KINDS:
		var stage := Stage3D.make(kind, "")
		var at := stage.photo_spot()
		assert_true(kind == "boat" or at.z < 0.0, kind + ": behind the edge, not over the water")
		assert_near(at.x, 0.0, kind + ": where the angler fishes", 0.001)
		stage.free()


func test_the_frame_fits_between_the_keys() -> void:
	for view: Vector2 in [Vector2(1280, 720), Vector2(1560, 720), Vector2(1600, 720)]:
		var f := PhotoView.frame(view)
		assert_near(f.size.x / f.size.y, 1.5, "three by two, as the print", 0.001)
		assert_true(f.end.x <= view.x - PhotoView.COLUMN, "clear of the keys on the right at %s" % view)
		assert_true(f.position.x >= 88.0 + 16.0, "and of the key on the left")


func test_the_picture_leaves_the_game_only_through_the_players_hands() -> void:
	var img := Image.create(30, 20, false, Image.FORMAT_RGB8)
	assert_true(not CardShare.hand_over(img, "mera-test-photo.jpg", "", true), "off the web there is no share sheet: it is saved")
	var path := "user://cards/mera-test-photo.jpg"
	assert_eq(FileAccess.get_file_as_bytes(path).slice(0, 2), PackedByteArray([0xff, 0xd8]), "as a JPEG")
	DirAccess.remove_absolute(path)


func test_the_key_shows_after_a_landed_fish_and_the_view_gives_the_water_back() -> void:
	var screen: FishingScreen = load("res://scenes/fishing/fishing_screen.tscn").instantiate()
	screen.request = Game.fishing_request("", "", "lrf")
	screen.setup("")
	screen.open_photo()
	assert_true(screen._photo == null, "nothing landed, no photo")
	screen.debug_photo("istavrit", 0.5)
	assert_true(screen._photo_view.is_open() and not screen._ui.visible, "the photo mode covers the fishing keys")
	screen._photo_view.close()
	assert_true(screen._photo == null and screen._ui.visible, "and gives them back")
	screen._fight_ctx = screen._session.context("istavrit")
	for outcome: String in [FightSim.OUTCOME_LINE_BREAK, FightSim.OUTCOME_LANDED]:
		screen._result = {"outcome": outcome}
		assert_eq(screen.has_photo(), outcome == FightSim.OUTCOME_LANDED, "only a landed fish has its photo taken")
	screen.free()
