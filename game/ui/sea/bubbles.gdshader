shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// Air rising from the stone at the back of the hut's tank (Tank3D).
// INSTANCE_CUSTOM: x when it leaves, y how fast it goes.

uniform float height = 0.6;

void vertex() {
	float way = fract(INSTANCE_CUSTOM.x + TIME * (0.16 + 0.14 * INSTANCE_CUSTOM.y));
	float s = 0.55 + 0.65 * way;
	VERTEX *= s;
	VERTEX.y += way * height;
	VERTEX.x += sin(TIME * 5.0 + INSTANCE_CUSTOM.x * 40.0) * 0.008 * way + (INSTANCE_CUSTOM.y - 0.5) * 0.09 * way;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = vec3(0.86, 0.98, 1.0);
	ALPHA = clamp(0.10 + rim * 0.75, 0.0, 1.0);
}
