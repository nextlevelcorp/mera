class_name Music
extends Node
## The score (2026-12-13; licences in reference_docs.md): a warm tune on the
## title and in the walkable world, a calm one while waiting at the water. It
## lives under the title scene, so it carries on across the screens, and
## crossfades when the track changes. Fishing ducks it while a fish is on
## (pillar 4: calm, then tense) through the "music" group.

const GROUP := &"music"
const TRACKS := {
	"town": "res://audio/music/apple_cider.ogg",
	"water": "res://audio/music/another_august.ogg",
}
const FADE_S := 2.5
const DUCK_DB := -22.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _track := ""
var _duck := 0.0       ## 0 = full, 1 = ducked
var _duck_to := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	AudioBuses.ensure()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = AudioBuses.MUSIC
		# Decoded as it plays (2026-12-19). The web's default turns a stream
		# into a Web Audio sample decoded over its whole length: about 250 MB
		# of the game's memory and 70 MB of the browser's for each 3 minute
		# track, enough on its own to get the tab closed on a phone.
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)


## Starts a track (a TRACKS key), crossfading from the one playing.
func play(track: String) -> void:
	if track == _track or not TRACKS.has(track):
		return
	_track = track
	_active = 1 - _active
	_players[_active].stream = stream_of(track)
	_players[_active].volume_db = -80.0
	_players[_active].play()


## A track's looping stream: the same resource every time it plays (AudioCache).
static func stream_of(track: String) -> AudioStream:
	return AudioCache.ogg(TRACKS[track], true)


## Lowers the score while a fish is on, and raises it again after.
func duck(on: bool) -> void:
	_duck_to = 1.0 if on else 0.0


func current() -> String:
	return _track


func _process(delta: float) -> void:
	_duck = move_toward(_duck, _duck_to, delta / 0.6)
	for i in _players.size():
		var p := _players[i]
		if not p.playing:
			continue
		var target := 1.0 if i == _active else 0.0
		var lin := move_toward(db_to_linear(p.volume_db), target, delta / FADE_S)
		if i != _active and lin <= 0.001:
			p.stop()
			continue
		p.volume_db = linear_to_db(maxf(lin, 0.0001)) + DUCK_DB * _duck
