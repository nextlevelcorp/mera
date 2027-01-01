class_name ViewFeel
extends RefCounted
## How the picture itself reacts (2026-12-23): it leans in to the cast, the
## take, the fight and the jump, jolts at the strike and trembles while the
## line is near its limit. Only a crop of the angler's view: a zoom about a
## point and a small shake, so everything drawn over the sea takes the same
## crop (transform) and stays where it belongs. Springs, no rules (pillar 3).

const STIFF := 46.0        ## how fast it leans in
const DAMP := 11.5
const SHAKE_SHARE := 0.012 ## the largest shake, of the picture's height
const TREMBLE_DECAY := 1.9
const CALM_SHARE := 0.3    ## what is left of it for a viewer who asked for less motion

var calm := false          ## the system asks for less motion: no shake, small zooms
var zoom := 1.0
var centre := Vector2(0.5, 0.5)   ## the middle of the crop, in shares of the view
var tremble := 0.0         ## 0..1
var _zoom_v := 0.0
var _centre_v := Vector2.ZERO
var _t := 0.0


## Whether the browser reports the system setting for less motion.
static func asked_for_calm() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("window.matchMedia('(prefers-reduced-motion: reduce)').matches", true))


## Leans towards want_zoom about `at` (shares of the view). dt is real time.
func step(dt: float, want_zoom: float, at: Vector2) -> void:
	var share := CALM_SHARE if calm else 1.0
	var target := 1.0 + (maxf(want_zoom, 1.0) - 1.0) * share
	var left := minf(dt, 0.1)
	while left > 0.0:   # small steps: a slow phone's long frame must not overshoot
		var h := minf(left, 1.0 / 60.0)
		_zoom_v += ((target - zoom) * STIFF - _zoom_v * DAMP) * h
		zoom += _zoom_v * h
		_centre_v += ((at - centre) * STIFF - _centre_v * DAMP) * h
		centre += _centre_v * h
		left -= h
	zoom = maxf(zoom, 1.0)
	tremble = maxf(tremble - TREMBLE_DECAY * dt, 0.0)
	_t += dt


## A jolt: the picture jumps in and settles; strength 0..1.
func jolt(strength: float) -> void:
	_zoom_v += 1.5 * strength * (CALM_SHARE if calm else 1.0)
	shake(strength)


## The fish yanks the angler: the picture is drawn along `way` (shares of the
## view) and comes back by itself.
func tug(way: Vector2) -> void:
	_centre_v += way * (CALM_SHARE if calm else 1.0)


func shake(strength: float) -> void:
	if not calm:
		tremble = maxf(tremble, clampf(strength, 0.0, 1.0))


## The middle of the crop with the shake, kept inside the view so that its
## edges never show.
func looked_at() -> Vector2:
	var amount := tremble * tremble * SHAKE_SHARE
	var off := Vector2(sin(_t * 47.0) + 0.6 * sin(_t * 83.0 + 1.0), sin(_t * 53.0 + 2.0) + 0.6 * sin(_t * 71.0)) * amount
	var margin := 0.5 / zoom
	return (centre + off).clamp(Vector2.ONE * margin, Vector2.ONE * (1.0 - margin))


## From a point of the uncropped view to the same point in the picture.
func transform(size: Vector2) -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, size * (Vector2(0.5, 0.5) - looked_at() * zoom))
