extends "res://tests/test_base.gd"
## The score (Music, 2026-12-13): its tracks and its bus.


func test_every_track_is_an_ogg_on_the_music_bus() -> void:
	for track: String in Music.TRACKS:
		var s: Variant = load(Music.TRACKS[track])
		assert_true(s is AudioStreamOggVorbis, "%s loads as Ogg Vorbis" % track)
		if s is AudioStreamOggVorbis:
			assert_true((s as AudioStreamOggVorbis).get_length() > 60.0, "%s is a full piece, not a cue" % track)
	assert_true(AudioServer.get_bus_index(AudioBuses.MUSIC) > 0, "the Music bus is in the layout")
	assert_true(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioBuses.MUSIC)) < 0.0, "and sits under the sounds of the place")


func test_town_and_water_have_their_own_tracks() -> void:
	assert_true(Music.TRACKS.has("town") and Music.TRACKS.has("water"), "a track for the title and world, one for the water")
	assert_true(Music.TRACKS["town"] != Music.TRACKS["water"], "and they differ")
