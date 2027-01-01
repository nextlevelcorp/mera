class_name BitePips
extends Control
## How well a bait bites here now (BiteForecast), as up to three small fish:
## filled ones count, pale ones are what is missing.

const FISH := Vector2(26, 13)
const GAP := 6.0

var level := 0


func _init(bites: int) -> void:
	level = bites
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(3.0 * FISH.x + 2.0 * GAP, FISH.y)


func _draw() -> void:
	var at := (size - custom_minimum_size) * 0.5
	for i in 3:
		var c := at + Vector2(i * (FISH.x + GAP), 0.0) + FISH * 0.5
		var on := i < level
		var body := PackedVector2Array()
		for a in 16:
			body.append(c + Vector2(-3.0, 0.0) + Vector2.from_angle(TAU * a / 16.0) * Vector2(10.0, FISH.y * 0.5))
		var tail := PackedVector2Array([c + Vector2(5.0, 0.0), c + Vector2(13.0, -5.5), c + Vector2(13.0, 5.5)])
		var colour := UiTheme.INK if on else Color(UiTheme.INK_SOFT, 0.28)
		draw_colored_polygon(tail, colour)
		draw_colored_polygon(body, colour)
		if on:
			draw_circle(c + Vector2(-8.0, -1.5), 1.4, UiTheme.PEARL)
