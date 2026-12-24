class_name QualityGovernor
extends RefCounted
## Keeps the 3D view smooth by the size it is drawn at (2026-12-24). A phone's
## screen has two to four times the pixels of the 1280x720 design, and the sea
## is worked out for each of them; the keys and words are drawn apart and stay
## sharp at any step. It starts at a size a phone can carry, goes one step
## coarser when the frame rate has stayed low, and one finer when it has stayed
## high. A step that buys no speed is taken back: then something else is slow.
## Holds no scene; FishingScreen gives it each frame and applies `scale()`.

const STEPS: Array[float] = [1.0, 0.85, 0.72, 0.6, 0.5]
const START_PIXELS := 1.5e6   ## 3D pixels at the start, at most
const WINDOW_S := 1.5         ## judged over this long
const SLOW_FPS := 50.0
const FAST_FPS := 58.0
const FAST_S := 9.0           ## this long fast before a finer step is tried
const HITCH_S := 0.2          ## a frame longer than this is a load, not slowness
const WORTH := 1.06           ## what a coarser step must gain to be kept

static var kept := -1         ## the step the last visit ended on

var step_now := 0
var _finest := 0              ## finer than this was tried here and was too slow
var _coarsest := STEPS.size() - 1
var _t := 0.0
var _frames := 0
var _fast_s := 0.0
var _before := 0.0            ## fps before the last step down, 0 when judged


func _init(screen_px: Vector2) -> void:
	step_now = kept if kept >= 0 else start_step(screen_px)


static func start_step(screen_px: Vector2) -> int:
	for i in STEPS.size():
		if screen_px.x * screen_px.y * STEPS[i] * STEPS[i] <= START_PIXELS:
			return i
	return STEPS.size() - 1


func scale() -> float:
	return STEPS[step_now]


## At the last step the sun's shadows go too.
func lean() -> bool:
	return step_now == STEPS.size() - 1


## One real frame. True when the step changed.
func frame(real_delta: float) -> bool:
	if real_delta <= 0.0 or real_delta > HITCH_S:
		return false
	_t += real_delta
	_frames += 1
	if _t < WINDOW_S:
		return false
	var fps := _frames / _t
	var span := _t
	_t = 0.0
	_frames = 0
	if _before > 0.0:
		var gained := fps >= _before * WORTH
		_before = 0.0
		if not gained:
			step_now -= 1
			_coarsest = step_now
			kept = step_now
			return true
	if fps < SLOW_FPS:
		_fast_s = 0.0
		if step_now >= _coarsest:
			return false
		_before = fps
		step_now += 1
		_finest = step_now
		kept = step_now
		return true
	_fast_s = _fast_s + span if fps >= FAST_FPS else 0.0
	if _fast_s >= FAST_S and step_now > _finest:
		_fast_s = 0.0
		step_now -= 1
		kept = step_now
		return true
	return false
