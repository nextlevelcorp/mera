shader_type canvas_item;
// A picture with round corners.
uniform vec2 size_px = vec2(356.0, 150.0);
uniform float radius = 14.0;
varying vec2 corner;

void vertex() {
	corner = VERTEX;
}

void fragment() {
	vec2 q = abs(corner - size_px * 0.5) - size_px * 0.5 + radius;
	COLOR.a *= 1.0 - smoothstep(-0.7, 0.7, length(max(q, 0.0)) - radius);
}
