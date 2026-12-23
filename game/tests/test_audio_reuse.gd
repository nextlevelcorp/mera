extends "res://tests/test_base.gd"
## Every sound is made once (AudioCache, 2026-12-19): on the web each new
## stream left its decoded copy behind, about 140 MB a trip to the water and
## back, until the phone's browser closed the tab.


func test_a_music_track_is_the_same_stream_each_time_it_plays() -> void:
	var water := Music.stream_of("water")
	assert_true(water != null and water == Music.stream_of("water"), "water, town, then water again plays the very same water stream")
	assert_true(water != Music.stream_of("town"), "and town has its own")
	assert_true((water as AudioStreamOggVorbis).loop, "which loops")


func test_the_fishing_sounds_are_shared_between_trips() -> void:
	var a := SoundDirector.new()
	var b := SoundDirector.new()
	var reel := a._load("reel_loop", true)
	assert_true(reel != null and reel == b._load("reel_loop", true), "a second fishing trip reuses the reel loop")
	assert_true((reel as AudioStreamOggVorbis).loop, "which loops")
	assert_true(a._load("wave_01") == b._load("wave_01"), "and the waves")
	a.free()
	b.free()


func test_a_cue_is_made_once() -> void:
	assert_true(CueSynth.make("tap") == CueSynth.make("tap"), "the same tap every time")
	assert_true(CueSynth.make("tap") != CueSynth.make("take"), "and each cue its own")
	assert_true(CueSynth.make("strain").loop_mode == AudioStreamWAV.LOOP_FORWARD, "the hum of a tight line still loops")


func test_a_looping_copy_leaves_the_file_as_it_is() -> void:
	var path: String = Music.TRACKS["town"]
	assert_true(AudioCache.ogg(path, true) != AudioCache.ogg(path, false), "the looping copy is its own resource")
	assert_true(not (AudioCache.ogg(path, false) as AudioStreamOggVorbis).loop, "and the file itself is not set to loop")


func test_no_screen_makes_its_own_copy_of_a_sound() -> void:
	# The leak came back each time a screen duplicated a stream or made a cue
	# of its own; the audio code goes through AudioCache and CueSynth.make.
	for path: String in ["res://ui/audio/music.gd", "res://ui/audio/sound_director.gd", "res://ui/audio/world_audio.gd", "res://ui/audio/life_bed.gd"]:
		var src := FileAccess.get_file_as_string(path)
		assert_true(not src.contains(".duplicate()"), "%s duplicates no stream" % path)


func test_a_loop_is_paused_only_when_that_changes() -> void:
	# On the web each write of "not paused" starts the loop again: the street's
	# wind and traffic began hundreds of times in a few seconds (2026-12-23).
	for path: String in ["res://ui/audio/world_audio.gd", "res://ui/audio/sound_director.gd", "res://ui/audio/life_bed.gd", "res://ui/audio/music.gd"]:
		var guarded := false
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.contains(".stream_paused = "):
				assert_true(guarded, "%s: written under a check: %s" % [path, line.strip_edges()])
			else:
				guarded = line.contains(".stream_paused != ")


func test_the_music_outlasts_a_long_frame_on_the_web() -> void:
	# The music is decoded on the main thread; with the default 50 ms it fell
	# silent below about 25 frames a second.
	assert_true(int(ProjectSettings.get_setting("audio/driver/output_latency.web")) >= 200, "0.2 s of music is ready ahead")
