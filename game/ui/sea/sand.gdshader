shader_type spatial;
// The sand of a beach (Beach3D): a CC0 sand texture laid from above, darker
// and glossier where the wash has wetted it, and the wash itself, a thin film
// of water that runs up in tongues and slides back with foam at its front and
// a lace of foam behind. All of it is on the sand, so it is lit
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
uniform float rained = 0.0;           // rain: the whole beach is damp
uniform float wash_run = 1.75;        // how far up the sand it runs, so how wide the wet band is (m)
uniform float wet_dark = 0.30;        // how much darker wet sand is
uniform float wet_rough = 0.18;       // roughness of sand the water has just left
uniform float wet_specular = 0.22;    // how strongly that sand mirrors the sky and sun
uniform float sheen_s = 2.2;          // seconds for that shine to sink in
uniform float dry_s = 9.0;            // seconds for the dark to lighten
uniform vec3 low_sun_tint = vec3(0.85, 1.02, 1.14);  // on the sand when the sun is low
uniform float night = 0.0;            // 0 by day, 1 in the dark (Beach3D.set_light)
uniform float chop = 0.3;             // as sea.gdshader
uniform vec2 wind = vec2(0.3, -1.0);  // as sea.gdshader

#include "res://ui/sea/shore.gdshaderinc"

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

float noise(vec2 p) {
	return shore_noise(noise_tex, p);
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
	float wide = noise(vec2(v_along / 31.0, 0.23));
	float small = noise(vec2(v_along / 7.0, 0.71 + TIME * 0.004));
	float up = v_world.y / slope - 0.35 * (small - 0.5);
	float turn = 6.2831853 * TIME / wash_s + 5.0 * wide;
	float reach = wash_run * (0.85 + 0.3 * wide);
	float run = reach * (0.5 - 0.5 * cos(turn));
	float rising = smoothstep(-0.4, 0.6, sin(turn));
	// How long ago the wash slid back past this point (s): the band it wets is
	// as wide as its reach, shines while the water is still in it, then dulls
	// and slowly lightens until the next run.
	float covered = acos(clamp(1.0 - 2.0 * up / reach, -1.0, 1.0));
	float now = mod(turn, 6.2831853);
	float since = up <= 0.0 || (now > covered && now < 6.2831853 - covered) ? 0.0
		: mod(now - (6.2831853 - covered), 6.2831853) * wash_s / 6.2831853;
	float band = 1.0 - smoothstep(-0.05, 0.4, up - reach + 0.3 * (noise(p / 1.7) - 0.5));
	float damp = max(band * mix(0.45, 1.0, exp(-since / dry_s)), rained * 0.8);
	float gloss = max(band * exp(-since / sheen_s), rained * 0.3);
	albedo *= 1.0 - wet_dark * damp;
	// The blue of the open sky evens out the red of a low sun.
	albedo *= mix(vec3(1.0), low_sun_tint, night);
	rough = mix(rough, 0.55, damp);
	rough = mix(rough, wet_rough, gloss);
	// The film of water, its front and the lace it leaves, all broken by the
	// same drifting foam pattern the sea wears here.
	float behind = run - up;
	float film = smoothstep(-0.05, 0.25, behind);
	albedo = mix(albedo, albedo * vec3(0.86, 0.93, 0.96), film);
	float mask = shore_foam(noise_tex, p, TIME);
	float front = smoothstep(-0.10, 0.10, behind) * (1.0 - smoothstep(0.12, 0.75, behind));
	float foam = mask * max(front * mix(0.4, 1.0, rising), film * exp(-max(behind, 0.0) * 0.7) * 0.6);
	// Foam where the waves themselves meet the sand, fading both ways.
	float above = v_world.y - sea_height(p);
	foam = max(foam, mask * (1.0 - smoothstep(0.0, 0.07 + 0.09 * chop, abs(above))) * 0.75);
	albedo = mix(albedo, vec3(0.93, 0.96, 0.97), clamp(foam, 0.0, 1.0));
	ALBEDO = albedo;
	ROUGHNESS = mix(rough, 0.7, foam);
	SPECULAR = mix(0.35, wet_specular, gloss);
	// Starlight, so the shore is made out on a night with no lamps near.
	EMISSION = albedo * vec3(0.30, 0.38, 0.54) * night * night;
	// The texture's bumps, laid from above, smoothed out under the film.
	vec3 t = texture(sand_nor, p / tile_m).xyz * 2.0 - 1.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wn = normalize(n + vec3(t.x, 0.0, t.y) * mix(1.0, 0.12, max(max(gloss, foam), 0.6 * damp)) * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
