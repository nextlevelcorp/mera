shader_type spatial;
// The rocks of a rocky shore (Rocks3D): a CC0 rock texture set projected from
// three sides in world space (no UVs), darker and glossier where the sea wets
// them, weed at the waterline, and a line of foam where the sea's surface
// meets them. The sea's height comes from the same Gerstner waves as
// sea.gdshader's vertex() (the vertical part only; the waves' small sideways
// shift is left out), with the same wavelengths, amplitude and wind, so the
// wet band and the foam rise and fall with the waves that touch the rock.
// World metres: the sea at rest is y = 0.

uniform sampler2D rock_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_rough : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.9, 0.88, 0.84);
uniform float saturation = 0.45;      // the texture's brown, greyed towards the limestone and granite of the shores
uniform float tile_m = 2.0;           // metres one repeat of the texture covers
uniform float chop = 0.3;             // as sea.gdshader
uniform vec2 wind = vec2(0.3, -1.0);  // as sea.gdshader
uniform float rained = 0.0;           // rain: the whole rock is wet, less than where the sea reaches
uniform float splash_m = 0.5;         // how far above the water the spray keeps the rock wet

varying vec3 v_world;
varying vec3 v_wnormal;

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

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The boulders are scaled unevenly (flatter than wide): a normal goes
	// through the inverse transpose, or a flat top would face sideways.
	v_wnormal = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
}

void fragment() {
	vec3 n = normalize(v_wnormal);
	vec3 blend = pow(abs(n), vec3(4.0));
	blend /= dot(blend, vec3(1.0));
	vec3 p = v_world / tile_m;
	vec3 albedo = texture(rock_diff, p.zy).rgb * blend.x + texture(rock_diff, p.xz).rgb * blend.y + texture(rock_diff, p.xy).rgb * blend.z;
	albedo = mix(vec3(dot(albedo, vec3(0.299, 0.587, 0.114))), albedo, saturation) * tint;
	float rough = texture(rock_rough, p.zy).r * blend.x + texture(rock_rough, p.xz).r * blend.y + texture(rock_rough, p.xy).r * blend.z;
	// Normal maps from three sides, whiteout blend (B. Golus, "Normal Mapping
	// for a Triplanar Shader", 2017), in world space.
	vec3 tx = texture(rock_nor, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(rock_nor, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(rock_nor, p.xy).xyz * 2.0 - 1.0;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 wn = normalize(tx.zyx * blend.x + ty.xzy * blend.y + tz.xyz * blend.z);
	// Above the water now: wet below the spray's reach, weed at the waterline,
	// foam where the water meets the rock, broken up by the rock's grain (the
	// roughness map, which runs from about 0.77 to 0.87, stretched to 0..1)
	// and thinner on a flat top the sea washes over.
	float above = v_world.y - sea_height(v_world.xz);
	float wet = max(1.0 - smoothstep(0.0, splash_m * (0.4 + chop), above), rained * 0.65);
	albedo *= mix(1.0, 0.45, wet);
	albedo = mix(albedo, albedo * vec3(0.5, 0.6, 0.4), (1.0 - smoothstep(-0.1, 0.1, above)) * 0.7);
	rough = mix(rough, 0.2, wet);
	float grain = (texture(rock_rough, p.xz * 3.0 + vec2(TIME * 0.05, 0.0)).r - 0.77) * 10.0;
	float foam = (1.0 - smoothstep(0.0, 0.05 + 0.12 * chop, abs(above))) * smoothstep(0.3, 0.7, grain)
		* mix(1.0, 0.45, smoothstep(0.7, 0.95, n.y));
	albedo = mix(albedo, vec3(0.9, 0.94, 0.96), foam * 0.85);
	ALBEDO = albedo;
	ROUGHNESS = mix(rough, 0.6, foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(wn, n, foam), 0.0)).xyz);
}
