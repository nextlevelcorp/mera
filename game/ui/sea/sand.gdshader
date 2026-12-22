shader_type spatial;
// The sand of a beach (Beach3D): a CC0 sand texture laid from above, darker
// and glossier where the wash has wetted it, and the wash itself, a thin film
// of water that runs up in tongues and slides back with a line of foam at its
// front and a lace of foam behind. All of it is on the sand, so it is lit
// like the sand (white by day, dim at night) and costs one surface. The sea's
// height comes from the same Gerstner waves as sea.gdshader's vertex() (the
// vertical part only), so the foam at the water's edge moves with them.
// World metres: the sea at rest is y = 0. Shapes and times are design fills.

uniform sampler2D sand_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_rough : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;   // SeaMaps.cloud
uniform vec3 tint : source_color = vec3(0.95, 0.9, 0.82);
uniform float tile_m = 2.0;           // metres one repeat of the texture covers
uniform float slope = 0.12;           // rise of the sand per metre
uniform float wash_s = 7.0;           // seconds for the wash to run up and back
uniform float wash_run = 1.7;         // how far up the sand it runs (m)
uniform float night = 0.0;            // 0 by day, 1 in the dark (Beach3D.set_light)
uniform float chop = 0.3;             // as sea.gdshader
uniform vec2 wind = vec2(0.3, -1.0);  // as sea.gdshader

varying vec3 v_world;
varying float v_along;

const float G = 9.81;

float wave(vec2 p, vec2 dir, float wavelength, float a) {
	float k = 6.2831853 / wavelength;
	return a * sin(k * dot(normalize(dir), p) - sqrt(G * k) * TIME);
}

// The sea's surface height at a point (sea.gdshader, vertex()).
float sea_height(vec2 p) {
	float fade = 1.0 - smoothstep(40.0, 220.0, length(p));
	float amp = (0.04 + 0.26 * chop) * fade;
	vec2 wd = normalize(wind);
	vec2 side = vec2(-wd.y, wd.x);
	return wave(p, wd, 9.0, amp) + wave(p, wd + side * 0.45, 5.3, amp * 0.55)
		+ wave(p, wd - side * 0.6, 3.1, amp * 0.33) + wave(p, wd + side * 1.3, 1.7, amp * 0.18);
}

// The noise map stretched to about 0..1.
float noise(vec2 p) {
	return clamp((texture(noise_tex, p).r - 0.5) * 2.2 + 0.5, 0.0, 1.0);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_along = VERTEX.x;
}

void fragment() {
	vec2 p = v_world.xz;
	vec3 albedo = texture(sand_diff, p / tile_m).rgb * tint;
	albedo *= 0.86 + 0.28 * noise(p / 23.0);
	float rough = texture(sand_rough, p / tile_m).r;
	// Metres up the sand from the water's edge at rest, and the tongues the
	// wash runs in: wide ones, with small ones on their fronts.
	float up = v_world.y / slope;
	float wide = noise(vec2(v_along / 31.0, 0.23));
	float small = noise(vec2(v_along / 7.0, 0.71 + TIME * 0.004));
	float turn = 6.2831853 * TIME / wash_s + 5.0 * wide;
	float run = wash_run * (0.5 - 0.5 * cos(turn)) * (0.6 + 0.8 * wide) + 0.35 * (small - 0.5);
	float rising = smoothstep(-0.4, 0.6, sin(turn));
	// Wet sand: as far as the wash has reached, drying out above it.
	float wet = 1.0 - smoothstep(0.0, 1.1, up - wash_run * (0.75 + 0.6 * wide) - 0.4 * (small - 0.5));
	albedo *= mix(1.0, 0.44, wet);
	rough = mix(rough, 0.6, wet);
	// The film of water, its front and the lace it leaves.
	float behind = run - up;
	float film = smoothstep(-0.02, 0.1, behind);
	albedo = mix(albedo, albedo * vec3(0.8, 0.9, 0.95), film);
	rough = mix(rough, 0.2, film);
	float lace = abs(noise(p / 2.6 + vec2(0.0, TIME * 0.01)) - 0.5) + 0.6 * abs(noise(p / 0.9) - 0.5);
	float net = 1.0 - smoothstep(0.05, 0.22, lace);
	float front = smoothstep(-0.03, 0.02, behind) * (1.0 - smoothstep(0.08, 0.42, behind)) * smoothstep(0.1, 0.45, noise(p / 0.6));
	float foam = max(front * mix(0.45, 1.0, rising), film * net * exp(-max(behind, 0.0) * 0.8) * 0.85);
	// Foam where the waves themselves meet the sand.
	float above = v_world.y - sea_height(p);
	foam = max(foam, (1.0 - smoothstep(0.0, 0.03 + 0.05 * chop, above)) * smoothstep(0.2, 0.6, noise(p / 1.4 + vec2(TIME * 0.03, 0.0))) * 0.9);
	albedo = mix(albedo, vec3(0.93, 0.96, 0.97), clamp(foam, 0.0, 1.0));
	ALBEDO = albedo;
	ROUGHNESS = mix(rough, 0.7, foam);
	SPECULAR = 0.35;
	// Starlight, so the shore is made out on a night with no lamps near.
	EMISSION = albedo * vec3(0.30, 0.38, 0.54) * night * night;
	// The texture's bumps, laid from above, smoothed out under the film.
	vec3 t = texture(sand_nor, p / tile_m).xyz * 2.0 - 1.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wn = normalize(n + vec3(t.x, 0.0, t.y) * mix(1.0, 0.15, max(film, foam)) * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
