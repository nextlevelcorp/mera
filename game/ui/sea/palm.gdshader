shader_type spatial;
render_mode cull_disabled;
// A coconut palm (Beach3D, 2026-12-24): painted by its vertex colours; what
// they call loose (alpha) sways in the wind, each palm in its own time.

uniform float wind : hint_range(0.0, 1.0) = 0.25;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = TIME * (0.9 + 0.8 * wind) + at.x * 0.9 + at.z;
	float give = COLOR.a * (0.05 + 0.22 * wind);
	VERTEX.x += give * (sin(t) + 0.4 * sin(t * 2.7 + VERTEX.z * 2.0));
	VERTEX.y += give * 0.6 * sin(t * 1.7 + VERTEX.x * 1.5 + VERTEX.z);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
}
