shader_type spatial;
// The angler's skin (owner, 2026-12-22: no plastic look). Fine relief and an
// uneven sheen from one made map (SeaMaps.skin), light that wraps softly round
// the hand, redder where it scatters, and a rim that follows the sun: a warm
// glow at the edges of the fingers and wrist when the sun is low behind them,
// a soft one by day. The mesh carries its rest shape in UV and UV2 (Hand3D),
// so the relief stays on the skin as the fingers bend.

uniform sampler2D skin_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 20.0;              // hand units the map covers
uniform float relief = 0.55;            // depth of pores and creases
uniform float rough_min = 0.45;
uniform float rough_max = 0.70;
uniform vec3 scatter = vec3(0.27, 0.17, 0.13);  // how far each colour wraps past the light's edge
uniform float light_soften = 0.30;      // share of a light's colour cast the skin loses
uniform float rim_day = 0.10;           // rim strength with the sun high
uniform float rim_low = 1.9;            // ... and with it low (dawn, evening)
uniform float rim_power = 2.6;          // higher: a thinner edge
uniform float rim_take = 1.0;           // darker skin gives back less of it
uniform vec3 rim_warm : source_color = vec3(1.0, 0.52, 0.24);

varying vec3 v_rest;
varying float v_side;

void vertex() {
	v_rest = vec3(UV, UV2.x);
	v_side = UV2.y;
}

void fragment() {
	// The rest shape's axes as directions on the bent skin in view space, so
	// the relief needs no tangents.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 rx = dFdx(v_rest);
	vec3 ry = dFdy(v_rest);
	float inv = det >= 0.0 ? 1.0 / max(det, 1e-12) : 1.0 / min(det, -1e-12);
	// Seen from above and below, and from the sides, blended.
	vec3 top = texture(skin_map, v_rest.xy / tile).rgb;
	vec3 flank = texture(skin_map, v_rest.zy / tile + vec2(0.37, 0.0)).rgb;
	vec2 dt = (top.rg * 2.0 - 1.0) * (1.0 - v_side);
	vec2 df = (flank.rg * 2.0 - 1.0) * v_side;
	vec3 slope = vec3(dt.x, dt.y + df.y, df.x);
	vec3 grad = (r1 * dot(slope, rx) + r2 * dot(slope, ry)) * inv;
	// A unit of the hand is a small length in the view; bring the slope back.
	float unit = length(px) / max(length(rx), 1e-6);
	NORMAL = normalize(n - grad * unit * relief);
	float sheen = mix(top.b, flank.b, v_side);
	ROUGHNESS = mix(rough_min, rough_max, sheen);
	ALBEDO = pow(COLOR.rgb, vec3(1.12)) * mix(0.90, 1.06, sheen);
	SPECULAR = 0.35;
	METALLIC = 0.0;
}

void light() {
	float grey = dot(LIGHT_COLOR, vec3(0.3, 0.59, 0.11));
	vec3 lit = mix(LIGHT_COLOR, vec3(grey), light_soften) * ATTENUATION / PI;
	float ndl = dot(NORMAL, LIGHT);
	vec3 wrap = clamp((ndl + scatter) / ((1.0 + scatter) * (1.0 + scatter)), 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * lit;
	// Sheen: a broad highlight from the same roughness.
	vec3 h = normalize(LIGHT + VIEW);
	float shine = 2.0 / max(ROUGHNESS * ROUGHNESS * ROUGHNESS * ROUGHNESS, 1e-3) - 2.0;
	float spec = pow(max(dot(NORMAL, h), 0.0), max(shine, 1.0)) * (shine + 8.0) * 0.125;
	SPECULAR_LIGHT += spec * 0.028 * max(ndl, 0.0) * lit;
	if (LIGHT_IS_DIRECTIONAL) {
		// The rim: light grazing the edges, strongest looking into a low sun.
		float sun_h = dot(LIGHT, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
		float low = 1.0 - smoothstep(0.12, 0.5, sun_h);
		float behind = clamp(dot(-VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
		float facing = smoothstep(-0.55, 0.45, ndl);
		vec3 tint = mix(vec3(1.0), rim_warm, low);
		SPECULAR_LIGHT += edge * facing * behind * mix(rim_day, rim_low, low) * rim_take * tint * lit;
	}
}
