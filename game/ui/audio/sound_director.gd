class_name SoundDirector
extends Node
## Plays the recorded sounds of the slice (CC0 files in res://audio, listed in
## docs/reference_docs.md) and follows the simulation:
##   wind loop     volume from the wind speed
##   rain loop     while it rains
##   waves         single waves at random, more often and louder with chop
##   life          crickets, cicadas or birds, by the hour and season (LifeBed)
##   gusts         now and then when the wind is 5 m/s or more
##   reel loop     while the handle turns: faster with effort, labouring under load
##   drag ratchet  line going out against the drag: a tick for every 4 cm (generated)
##   rod creak     a load above 75 % of what the rod can lift, now and then
##   strain hum    a tight line sings, higher the nearer it is to breaking
##   one-shots     cast swish, lure landing, splashes, line zip on a fast run
## Visual only in the sense of pillar 4: calm sounds while waiting, the reel
## takes over in the fight. The browser starts audio after the first tap.

const AUDIO_DIR := "res://audio"
const WAVES: Array[String] = ["wave_01", "wave_02", "wave_03", "wave_04"]
const ONE_SHOTS: Array[String] = ["lure_drop", "splash", "splash_heavy", "wind_gust", "cast_swish", "rod_creak", "line_zip", "drag_click", "slap_1", "slap_2"]
const CREAK_SHARE := 0.75
const ZIP_SPEED_M_S := 1.2
const HUM_FROM := 0.55
const RAIN_LEVEL := 0.7
const TICKS_FROM_M_S := 0.05   ## slower than this, line going out is not heard

var _wind: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _life: LifeBed
var _reel: AudioStreamPlayer
var _drag: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _hum_target_db := -80.0
var _hum_target_pitch := 1.0
var _drag_target_db := -80.0
var _drag_target_pitch := 1.0
var _creak_clock := 0.0
var _zip_clock := 0.0
var _waves: Array[AudioStreamPlayer] = []
var _shots := {}
var _rng := RandomNumberGenerator.new()
var _wind_ms := 3.0
var _chop := 0.3
var _wave_clock := 1.0
var _gust_clock := 8.0
var _reel_target_db := -80.0
var _reel_target_pitch := 1.0


func _ready() -> void:
	AudioBuses.ensure()
	_rng.seed = 11
	_wind = _player(_load("wind_loop", true))
	_rain = _player(_load("rain_loop", true))
	_reel = _player(_load("reel_loop", true))
	_reel.volume_db = -80.0
	_drag = _player(CueSynth.make("ratchet"))
	_drag.volume_db = -80.0
	_hum = _player(CueSynth.make("strain"))
	_hum.volume_db = -80.0
	for w: String in WAVES:
		_waves.append(_player(_load(w)))
	for s: String in ONE_SHOTS:
		_shots[s] = _player(_load(s))
	for p: AudioStreamPlayer in [_wind, _rain] + _waves:
		p.bus = AudioBuses.AMBIENCE
	for p: AudioStreamPlayer in [_reel, _drag, _hum] + _shots.values():
		p.bus = AudioBuses.EFFECTS
	_life = LifeBed.new()
	add_child(_life)
	_wind.play()
	set_conditions(_wind_ms, _chop)


func set_conditions(wind_ms: float, chop: float, weather := "clear") -> void:
	_wind_ms = wind_ms
	_chop = clampf(chop, 0.0, 1.0)
	if _wind:
		_wind.volume_db = linear_to_db(clampf(0.08 + wind_ms / 12.0, 0.05, 0.9))
		_rain.volume_db = linear_to_db(RAIN_LEVEL)
		if _rain.playing != (weather == "rain"):
			_rain.playing = weather == "rain"


## What sings on the shore behind the angler, by the kind of place.
func set_shore(conditions: Dictionary, stage: String) -> void:
	if _life:
		_life.hear(conditions, float(LifeBed.BY_STAGE.get(stage, 0.5)))


## A wet fish slaps about: one of two recordings.
func slap(volume_db: float) -> void:
	play("slap_%d" % _rng.randi_range(1, 2), volume_db)


## turning: how fast the handle turns, 0..1 of full speed; load: tension over
## line strength, which makes it labour.
func set_reel(turning: float, load: float) -> void:
	_reel_target_db = linear_to_db(0.08 + 0.34 * minf(turning, 1.0)) if turning > 0.04 else -80.0
	_reel_target_pitch = lerpf(0.7, 1.1, clampf(turning, 0.0, 1.0)) * (1.0 - 0.25 * clampf(load, 0.0, 1.0))


## Metres of line a second going out against the drag; 0 or less is silent.
func set_line_out(m_s: float) -> void:
	_drag_target_db = -80.0
	if m_s < TICKS_FROM_M_S:
		return
	_drag_target_db = linear_to_db(clampf(0.25 + 0.3 * m_s, 0.25, 0.8))
	_drag_target_pitch = clampf(m_s, 0.3, 2.6)
	if m_s >= ZIP_SPEED_M_S and _zip_clock <= 0.0:
		_zip_clock = 2.5
		play("line_zip", linear_to_db(0.5))


## tension_ratio: tension over line strength, heard in the line's hum;
## rod_load: over what the rod can lift, which makes it creak.
func set_tension(tension_ratio: float, rod_load: float) -> void:
	var tight := clampf((tension_ratio - HUM_FROM) / (1.0 - HUM_FROM), 0.0, 1.0)
	_hum_target_db = linear_to_db(0.04 + 0.30 * tight * tight) if tight > 0.0 else -80.0
	_hum_target_pitch = 0.9 + 0.8 * tight
	if rod_load >= CREAK_SHARE and _creak_clock <= 0.0:
		_creak_clock = _rng.randf_range(1.6, 3.0)
		play("rod_creak", linear_to_db(clampf((rod_load - 0.5) * 1.6, 0.3, 0.9)))


func play(name_id: String, volume_db: float = 0.0) -> void:
	var p: AudioStreamPlayer = _shots.get(name_id)
	if p and p.is_inside_tree():
		p.volume_db = volume_db
		p.pitch_scale = _rng.randf_range(0.92, 1.08)
		p.play()


func _process(delta: float) -> void:
	_wave_clock -= delta
	if _wave_clock <= 0.0:
		_wave_clock = lerpf(4.5, 1.2, _chop) * _rng.randf_range(0.6, 1.4)
		var p: AudioStreamPlayer = _waves[_rng.randi_range(0, _waves.size() - 1)]
		p.volume_db = linear_to_db(clampf(0.25 + 0.6 * _chop, 0.2, 0.9))
		p.pitch_scale = _rng.randf_range(0.9, 1.1)
		p.play()
	_gust_clock -= delta
	if _gust_clock <= 0.0:
		_gust_clock = _rng.randf_range(9.0, 20.0)
		if _wind_ms >= 5.0:
			play("wind_gust", linear_to_db(clampf(_wind_ms / 12.0, 0.3, 0.9)))
	_creak_clock -= delta
	_zip_clock -= delta
	# Ease the reel towards its target so the sound follows the line smoothly.
	var k := minf(delta * 8.0, 1.0)
	_drag.volume_db = lerpf(_drag.volume_db, _drag_target_db, k)
	_drag.pitch_scale = lerpf(_drag.pitch_scale, _drag_target_pitch, k)
	if _drag.volume_db > -60.0 and not _drag.playing:
		_drag.play()
	elif _drag.volume_db <= -70.0 and _drag.playing:
		_drag.stop()
	var quick := minf(delta * 16.0, 1.0)   # the fish's beats are heard in it
	_hum.volume_db = lerpf(_hum.volume_db, _hum_target_db, quick)
	_hum.pitch_scale = lerpf(_hum.pitch_scale, _hum_target_pitch, quick)
	if _hum.volume_db > -60.0 and not _hum.playing:
		_hum.play()
	elif _hum.volume_db <= -70.0 and _hum.playing:
		_hum.stop()
	_reel.volume_db = lerpf(_reel.volume_db, _reel_target_db, k)
	_reel.pitch_scale = lerpf(_reel.pitch_scale, _reel_target_pitch, k)
	if _reel.volume_db > -60.0 and not _reel.playing:
		_reel.play()
	elif _reel.volume_db <= -70.0 and _reel.playing:
		_reel.stop()


func _load(name_id: String, looping: bool = false) -> AudioStream:
	var path := "%s/%s.ogg" % [AUDIO_DIR, name_id]
	if not ResourceLoader.exists(path):
		push_warning("Missing sound %s" % path)
		return null
	return AudioCache.ogg(path, looping)


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p
