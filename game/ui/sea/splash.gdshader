shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Water thrown up: a crown of drops that flies out, then a jet from the
// middle, and a little mist. Every drop is a quad of one MultiMesh; its
// flight is worked out here from the burst's age, so a splash costs one draw
// call and nothing per frame on the processor.

uniform float age = 10.0;
uniform float strength = 1.0;
uniform vec3 tint : source_color = vec3(0.9, 0.95, 1.0);

varying float mist;
varying float left;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	mist = step(0.86, r.w);
	float jet = step(r.w, 0.24);
	float t = age - jet * 0.13 - 0.05 * r.y;
	float life = mix(0.55 + 0.45 * r.z, 0.8, mist);
	left = clamp(1.0 - t / life, 0.0, 1.0);
	float a = TAU * r.x;
	float s = sqrt(strength);
	float up = s * mix(mix(1.6 + 2.3 * r.y, 3.2 + 1.6 * r.y, jet), 0.7 + 0.5 * r.y, mist);
	float out_v = s * mix(mix(0.7 + 1.2 * r.z, 0.12 * r.z, jet), 0.5 * r.z, mist);
	float g = mix(9.8, 2.0, mist);
	vec3 dir = vec3(cos(a), 0.0, sin(a));
	vec3 at = dir * (0.10 * s * (1.0 - jet) + out_v * t) + vec3(0.0, up * t - 0.5 * g * t * t, 0.0);
	vec3 v = dir * out_v + vec3(0.0, up - g * t, 0.0);
	vec3 view = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec2 flight = (VIEW_MATRIX * vec4(v, 0.0)).xy;
	float speed = length(flight);
	vec2 along = speed > 0.01 ? flight / speed : vec2(0.0, 1.0);
	// Never thinner than a couple of pixels, however far out it is.
	float whole = length(MODEL_MATRIX[0].xyz);
	float fine = sqrt(whole);
	float big = mix(max(mix(0.006, 0.024, r.z * r.z) * (0.6 + 0.4 * strength) * fine, -view.z * 0.0011), 0.22 * s * (0.6 + t) * whole, mist);
	float stretch = mix(1.0 + speed * 0.55, 1.0, mist);
	float shown = step(0.0, t) * step(0.001, left) * step(-0.06, at.y);
	vec2 q = VERTEX.xy * big * shown;
	view.xy += along * q.y * stretch + vec2(along.y, -along.x) * q.x;
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(view, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = dot(p, p);
	float drop = smoothstep(1.0, 0.45, d);
	float glint = smoothstep(0.35, 0.0, length(p - vec2(-0.25, -0.35)));
	ALBEDO = tint * mix(0.80 + 0.45 * glint, 0.95, mist);
	ALPHA = mix(drop * (0.72 + 0.28 * glint) * smoothstep(0.0, 0.25, left), exp(-3.0 * d) * step(d, 1.0) * 0.10 * left, mist);
}
