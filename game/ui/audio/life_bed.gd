class_name LifeBed
extends AudioStreamPlayer
## What sings on land (2026-12-23): crickets on warm nights, cicadas through
## summer days, birds at dawn and on spring days; nobody in the rain. One
## player, eased from one singer to the next, used by the streets and by the
## fishing view. The hours and months are design fill, and the recordings are
## generic ones (docs/reference_docs.md), not of the place.

const FADE_PER_S := 0.7        ## how fast a singer comes in or goes quiet
const GAIN := 0.6
## How near the green shore is to where you stand and fish.
const BY_STAGE := {"beach": 1.0, "rocks": 1.0, "quay": 0.5, "bridge": 0.15, "boat": 0.0}

var level := 0.0               ## how loud it should be, 0..1
var _want := ""
var _now := ""
var _gain := 0.0


func _init() -> void:
	bus = AudioBuses.AMBIENCE
	volume_db = -80.0


## The recording heard at this hour, month and weather; "" for silence.
static func singer(slot: String, month: int, weather: String) -> String:
	if weather == "rain":
		return ""
	match slot:
		"night":
			return "crickets_loop" if month >= 5 and month <= 10 else ""
		"evening":
			return "crickets_loop" if month >= 6 and month <= 9 else ""
		"dawn":
			return "birds_loop"
	if month >= 6 and month <= 9:
		return "cicadas_loop"
	return "birds_loop" if month >= 3 and month <= 5 else ""


func hear(conditions: Dictionary, level_: float) -> void:
	_want = singer(String(conditions.get("slot", "day")), int(conditions.get("month", 1)), String(conditions.get("weather", "clear")))
	level = level_


func _process(delta: float) -> void:
	var to := level * GAIN if _want == _now and _now != "" else 0.0
	_gain = move_toward(_gain, to, FADE_PER_S * delta)
	if _gain <= 0.0:
		if playing:
			stop()
		_now = _want
	elif not playing:
		stream = AudioCache.ogg("%s/%s.ogg" % [SoundDirector.AUDIO_DIR, _now], true)
		play()
	volume_db = linear_to_db(maxf(_gain, 0.0001))
