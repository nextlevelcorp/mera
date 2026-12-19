class_name AudioCache
extends RefCounted
## Every sound file the game plays is loaded once and kept for the session
## (2026-12-19). On the web a stream becomes a Web Audio sample the first time
## it plays, decoded over its whole length, and the sample stays when the
## stream is freed. A stream made anew for each screen (a duplicate to loop it,
## or a file loaded again after its last user was freed) left its decoded copy
## behind every trip: about 140 MB a trip for the two music tracks, until the
## phone's browser closed the tab. Synthesised cues are kept by `CueSynth`.

static var _streams := {}


## The Ogg Vorbis file at `path`, looping or played once: the same resource
## every time it is asked for.
static func ogg(path: String, looping: bool) -> AudioStream:
	var key := "%s|%s" % [path, looping]
	if not _streams.has(key):
		var stream := load(path) as AudioStreamOggVorbis
		if stream != null and looping:
			stream = stream.duplicate()
			stream.loop = true
		_streams[key] = stream
	return _streams[key]
