shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform;
// The sea as a real surface (owner, 2026-11-15: photorealistic graphics).
// Gerstner waves move the vertices near the angler (crests sharpen and lean),
// wind waves of a baked spectrum (tools/water/bake_water.py) ripple it at three
// sizes, and the colour comes from Fresnel reflection of the same sky the
// background draws and of what is over the water (mirror_tex, a planar reflection),
// light scattered back by the water, the bed seen through it with its
// caustics where the place is shallow and clear enough (its own depths and
// clarity), shafts of sun in the water, light through the crests, the sun's
// glitter, whitecaps, wind slicks, the shore lights' broken streaks and haze
// towards the horizon. Driven by the simulation's chop (0..1), visibility
// (0..1), clarity (m) and light (0..1).

#include "res://ui/sea/sea_sky.gdshaderinc"

uniform float chop = 0.3;
uniform float visibility = 0.5;
uniform vec3 water_deep : source_color = vec3(0.03, 0.2, 0.35);
uniform vec3 water_shallow : source_color = vec3(0.1, 0.45, 0.55);
uniform vec2 wind = vec2(0.3, -1.0);
// 1 adds wind slicks, finer ripples and whitecap texture; the debug menu
// switches it off to measure its cost on the phone.
uniform float detail = 1.0;
// Rings and boils on the surface (x, z in the sea's world, radius, strength)
// and fish seen as shadows under the water (x, z, radius, strength); both
// are filled by WaterView from the splash effects and the fight.
const int MAX_RINGS = 12;
const int MAX_SHADOWS = 8;
uniform int ring_count = 0;
uniform vec4 rings[MAX_RINGS];
uniform int shadow_count = 0;
uniform vec4 fish_shadow[MAX_SHADOWS];
uniform sampler2D waves_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // bake_water.py: slopes, caustics, foam
uniform sampler2D waves_near : filter_linear_mipmap, repeat_enable;              // the same picture, read the cheap way

// The water as a medium: clear_m is how far down a white disc is seen (the
// place's clarity), so how fast red, green and blue are lost in it (per metre).
uniform vec3 absorb = vec3(0.5, 0.17, 0.17);
// The bed: its depth at the edge and at two distances from it (the position's
// depth_profile): x, y, z metres deep; bed_at the distances; edge_out how far
// out the edge itself is.
uniform vec3 bed_depth = vec3(8.0, 15.0, 22.0);
uniform vec2 bed_at = vec2(20.0, 40.0);
uniform float edge_out = 0.9;
uniform vec3 bed_color : source_color = vec3(0.74, 0.68, 0.55);
uniform float bed_weed = 0.8;                  // how dark its patches of weed and stone are
uniform float lap = 0.0;                      // foam where the sea laps a wall or rocks at the edge
// What is out over the water, mirrored in it (WaterView, a second camera below).
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform float mirror_on = 0.0;

// Columns of the far shore's lamps on the water at night.
uniform vec2 column_break = vec2(1.0, 0.8);   // how much the wave normal's x and z bend them
uniform float column_reach = 0.10;            // how far down they are drawn out (sine of the angle)
uniform float column_power = 1.1;
uniform float rain = 0.0;                     // 0..1: drops ring the water near the angler
uniform float moon_sheen = 0.0;               // the moon's wide silver path on the waves

#ifdef SHORE
// Over a beach (WaterView.sea_shader): the sand's height is
// dot(vec3(x, z, 1), shore_plane), and the sea clears and lightens as it
// gets shallow over it, so no hard line shows where it meets the sand.
#include "res://ui/sea/shore.gdshaderinc"
uniform vec3 shore_plane = vec3(0.0, 0.12, 0.672);
uniform float shore_clear_m = 0.55;    // depth at which the bottom is out of sight
uniform float shore_edge_m = 0.12;     // depth over which the water's own edge fades in
uniform float shore_tint_m = 2.2;      // depth at which the shallow colour ends
#endif

varying vec3 v_world;
varying vec3 v_normal;
varying float v_crest;

const float G = 9.81;

void gerstner(vec2 p, vec2 dir, float wavelength, float a, float q, inout vec3 offset, inout vec3 n) {
	float k = 6.2831853 / wavelength;
	float w = sqrt(G * k);
	vec2 d = normalize(dir);
	float th = k * dot(d, p) - w * TIME;
	float c = cos(th);
	float s = sin(th);
	offset += vec3(q * a * d.x * c, a * s, q * a * d.y * c);
	n += vec3(-d.x * k * a * c, -q * k * a * s, -d.y * k * a * c);
}

void vertex() {
	vec3 p = VERTEX;   // the mesh is built in world metres, at the origin
	float dist = length(p.xz);
	float fade = 1.0 - smoothstep(40.0, 220.0, dist);
	float amp = (0.04 + 0.26 * chop) * fade;
	float q = 0.35 + 0.45 * chop;
	vec2 wd = normalize(wind);
	vec2 side = vec2(-wd.y, wd.x);
	vec3 offset = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	gerstner(p.xz, wd, 9.0, amp, q, offset, n);
	gerstner(p.xz, wd + side * 0.45, 5.3, amp * 0.55, q, offset, n);
	gerstner(p.xz, wd - side * 0.6, 3.1, amp * 0.33, q, offset, n);
	gerstner(p.xz, wd + side * 1.3, 1.7, amp * 0.18, q * 0.7, offset, n);
	p += offset;
	v_world = p;
	v_normal = n;
	v_crest = amp > 0.0 ? offset.y / (amp * 2.06) : 0.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

// Slopes of the small waves at p, in the wind's own directions (x downwind),
// each about 1 in standard deviation; `far` is the share of the finest
// that is still drawn. Three sizes of one texture, each at its own speed
// (waves a metre long run at 1.2 m/s) and a little across the others.
vec2 wind_waves(vec2 w, float far, float lod) {
	vec2 a = texture(waves_tex, w / 8.3 - vec2(TIME * 0.17, 0.0)).rg;
	vec2 b = texture(waves_tex, vec2(w.x * 0.94 + w.y * 0.34, w.y * 0.94 - w.x * 0.34) / 23.0 - vec2(TIME * 0.11, 0.3)).rg;
	vec2 g = (a - 0.5) * 0.8 + (b - 0.5) * 0.9;
	if (detail > 0.5 && far > 0.0) {
		g += (textureLod(waves_near, vec2(w.x * 0.91 - w.y * 0.42, w.y * 0.91 + w.x * 0.42) / 2.9 - vec2(TIME * 0.30, 0.6), lod).rg - 0.5) * 0.75 * far;
	}
	return g * 8.0;
}

// How deep the bed is, out metres from the edge.
float bed_at_m(float out_m) {
	return out_m < bed_at.x ? mix(bed_depth.x, bed_depth.y, max(out_m, 0.0) / bed_at.x)
		: mix(bed_depth.y, bed_depth.z, min((out_m - bed_at.x) / max(bed_at.y - bed_at.x, 0.1), 1.0));
}

// Sunlight gathered by the waves on something deep metres down: two drifting
// nets, bright only where both are, 1 on average.
float caustic(vec2 p, float blur_by) {
	float a = textureLod(waves_near, p / 3.1 + vec2(TIME * 0.021, TIME * 0.013), blur_by).b;
	float b = textureLod(waves_near, vec2(p.y, -p.x) / 3.7 - vec2(TIME * 0.017, -TIME * 0.019), blur_by).b;
	return min(a, b) * 5.5;
}

// Rings of raindrops: the slope they add to the water at p. Each cell of two
// grids holds one drop at a time, somewhere new each time it falls.
vec2 drop_rings(vec2 p) {
	vec2 g = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (i == 0 ? 1.9 : 3.1) + float(i) * 17.3;
		vec2 cell = floor(q);
		float t = TIME * 1.5 + sea_hash(cell);
		float turn = floor(t);
		t -= turn;
		vec2 at = (vec2(sea_hash(cell + turn * 7.1), sea_hash(cell + turn * 3.7 + 9.2)) - 0.5) * 0.5;
		vec2 dv = fract(q) - 0.5 - at;
		float d = length(dv);
		float x = (d - t * 0.42) / 0.05;
		g += dv / max(d, 0.001) * exp(-x * x) * (1.0 - t);
	}
	return g;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 to_cam = cam - v_world;
	float dist = length(to_cam.xz);
	vec3 v = normalize(to_cam);
	vec2 p = v_world.xz;
	float pixel_m = sqrt(length(dFdx(p)) * length(dFdy(p)));   // the water under one pixel

	// Wind slicks: long smooth patches where films damp the ripples.
	vec2 wd = normalize(wind);
	vec2 across = vec2(-wd.y, wd.x);
	float slick = 0.0;
	if (detail > 0.5) {
		slick = smoothstep(0.55, 0.75, texture(cloud_tex, p * vec2(0.0045, 0.0016) + TIME * 0.0012).r) * (1.0 - 0.7 * chop);
	}
	// How steep the small waves are (the slope's standard deviation, after Cox
	// and Munk: a light air 0.1, a strong wind 0.2). What is too small to draw
	// out there is not dropped but blurs the reflection (rough).
	float steep = (0.060 + 0.11 * chop) * (1.0 - 0.75 * slick) * (1.0 + 0.25 * rain);
	float drawn = 1.0 - smoothstep(5.0, 32.0, dist);
	vec2 g_w = wind_waves(vec2(dot(p, wd), dot(p, across)), drawn, log2(max(pixel_m * 177.0, 1.0))) * steep;
	float rough = steep * mix(1.35, 0.35, 1.0 / (1.0 + dist * 0.035));
	// Rings: a narrow raised band pushing the normal outwards, so it catches
	// the sky and the sun like a real ripple, and hides behind whatever is nearer.
	vec3 ring_n = vec3(0.0);
	float ring_glow = 0.0;
	for (int i = 0; i < MAX_RINGS; i++) {
		if (i >= ring_count) {
			break;
		}
		vec2 dv = p - rings[i].xy;
		float d = length(dv);
		float w = 0.04 + 0.05 * rings[i].z;
		float x = (d - rings[i].z) / w;
		float k = exp(-x * x) * rings[i].w / (1.0 + 0.6 * rings[i].z);
		ring_n += vec3(dv.x, 0.0, dv.y) / max(d, 0.001) * k;
		ring_glow += k;
	}
	if (rain > 0.0) {
		float near = rain * (1.0 - smoothstep(6.0, 26.0, dist));
		if (near > 0.0) {
			vec2 g = drop_rings(p) * near;
			ring_n += vec3(g.x, 0.0, g.y) * 0.55;
		}
	}
	vec2 g_p = wd * g_w.x + across * g_w.y;
	vec3 n = normalize(normalize(v_normal) - vec3(g_p.x, 0.0, g_p.y) + ring_n * 0.6);

	// Fresnel averaged over the slopes not drawn (Bruneton et al. 2010): far
	// water shows more of itself and less of the sky than a flat mirror would.
	float ndv = max(dot(n, v), 0.02);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0 * exp(-2.69 * rough)) / (1.0 + 22.7 * pow(rough, 1.5));
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	// Grazing reflections would pick the thin far shore up as dark dashes
	// (aliasing on a phone screen); lift them above it, and by as much as the
	// waves too small to draw tip them. The shore lights get their own streaks
	// below.
	// The shore's hard edges in every wave would read as stripes, so its
	// mirror image is only a soft darkening, as wide as the waves are rough,
	// and none for a low strip of land, whose ends would draw a box.
	vec3 refl = sky_radiance_k(normalize(vec3(r.x, max(r.y, 0.045) + rough * 0.9, r.z)), 0.0);
	if (r.y < 0.3) {
		float top = land_top(r);
		refl = mix(refl, mix(sky_top, sky_horizon, 0.55) * 0.5, smoothstep(0.004, 0.06, top) * (1.0 - smoothstep(top * 0.5, top + 0.04 + rough, r.y)) * 0.6);
	}
	if (mirror_on > 0.0) {
		// The picture of the camera under the water, pushed about by the waves.
		vec2 push = (VIEW_MATRIX * vec4(n.x, 0.0, n.z, 0.0)).xz * vec2(1.0, 1.6) / (1.0 + dist * 0.12);
		vec4 m = texture(mirror_tex, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + push * vec2(0.32, 0.42));
		refl = mix(refl, m.rgb / max(m.a, 0.01), m.a * mirror_on);
	}

	// The water body: what it scatters back, and the bed through it.
	float day = 0.35 + 0.65 * light;
	vec3 body = mix(water_shallow, water_deep, smoothstep(0.1, 0.85, ndv) * 0.75) * day * (0.8 + 0.5 * visibility);
	vec3 sun = normalize(sun_dir);
	vec3 into = refract(-v, normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.55)), 0.75);
	vec2 drift = into.xz / max(-into.y, 0.2);                 // sideways for each metre down
	vec2 sun_in = -sun.xz * 0.75 / sqrt(1.0 - 0.5625 * (1.0 - sun.y * sun.y));
	float sunny = sun_power * light * smoothstep(0.0, 0.35, sun.y);
	float seen = exp(-dist * 0.05) - 0.25;
	float out_m = -p.y - edge_out;
#ifdef SHORE
	float depth = v_world.y - dot(vec3(p, 1.0), shore_plane);
	float bed_m = max(depth, 0.02);
#else
	float bed_m = bed_at_m(out_m) + v_world.y;
#endif
	float path = bed_m * length(vec3(drift.x, 1.0, drift.y));
	vec3 through = exp(-absorb * (path + bed_m));
	through *= smoothstep(0.015, 0.05, through.g);   // the last glimmer of a deep bed is not worth its price
	if (through.g > 0.0) {
		vec2 q = p + drift * bed_m;
		float patch_ = texture(cloud_tex, q * 0.043).r;
		float grain = texture(cloud_tex, q * 0.61).r;
		vec3 bed = bed_color * (0.55 + 0.9 * grain) * mix(1.0, 0.34, smoothstep(0.50, 0.62, patch_) * bed_weed);
		float lit = mix(1.0, 0.45 + 0.75 * caustic(q, clamp(bed_m * 0.35 - 0.5, 0.0, 4.0)), sunny);
		body = mix(body, vec3(0.0), through) + bed * through * lit * day * mix(vec3(1.0), sun_color, 0.5);
	} else if (sunny > 0.0 && detail > 0.5 && seen > 0.0) {
		// Shafts of sun in deep water: the light gathered at the surface where
		// the sun entered, seen a metre and a half down.
		float shaft = textureLod(waves_near, (p + (drift - sun_in) * 1.5) / 3.9 + TIME * vec2(0.021, 0.013), 3.6).b * 3.0;
		body *= 1.0 + (shaft - 0.7) * 0.4 * sunny * seen;
	}
	// A fish under the surface: a soft dark body along its spine.
	float shade = 0.0;
	for (int i = 0; i < MAX_SHADOWS; i++) {
		if (i >= shadow_count) {
			break;
		}
		vec2 q = (p - fish_shadow[i].xy) / fish_shadow[i].z;
		shade += exp(-dot(q, q)) * fish_shadow[i].w;
	}
	shade = clamp(shade, 0.0, 1.0);
	body *= 1.0 - 0.8 * shade;
#ifdef SHORE
	body = mix(water_shallow * (0.5 + 0.9 * light), body, mix(smoothstep(0.1, shore_tint_m, depth), 1.0, 0.45));
#endif
	// Light through the crests: thin water lit from behind when facing the sun.
	vec2 sun_h = normalize(sun.xz + vec2(1e-4));
	float back = pow(max(dot(normalize(-v.xz + vec2(1e-4)), sun_h), 0.0), 3.0) * (1.0 - sun.y);
	float thin = clamp(v_crest * 0.9 + dot(g_p, -v.xz) * 1.5, 0.0, 1.0);
	body += water_shallow * sun_color * thin * (back * 1.1 + 0.25) * (0.3 + chop) * light;

	vec3 col = mix(body, refl, fresnel);
	col *= 1.0 - 0.3 * shade;
	col += vec3(0.85, 0.9, 1.0) * (0.1 + 0.25 * light) * clamp(ring_glow, 0.0, 1.0) * 0.3;

	// Sun glitter: the sun mirrored by every facet (GGX), sharp close by and
	// drawn out to a path of light where the waves are too small to draw.
	vec3 h = normalize(v + sun);
	float nh = max(dot(n, h), 0.0);
	float a2 = mix(0.0005, 0.02, smoothstep(4.0, 90.0, dist)) + rough * rough * 0.12;
	float lobe = nh * nh * (a2 - 1.0) + 1.0;
	float glint = a2 / (3.14159 * lobe * lobe) * (0.02 + 0.98 * pow(1.0 - max(dot(v, h), 0.0), 5.0));
	col += sun_color * sun_power * min(glint * 1.3, 10.0) * smoothstep(-0.02, 0.05, sun.y);
	float rs = max(dot(r, sun), 0.0);
	col += sun_color * moon_sheen * pow(rs, 14.0);

	// Foam: whitecaps that form on the crests when it blows and trail down the
	// back of the wave as a lace, and a seam where the sea laps the edge.
	// Read only where there can be any, so its detail is chosen by the size
	// of a pixel out there instead of by the neighbouring pixels.
	float foam = 0.0;
	if (chop > 0.3) {
		float crest = v_crest + (textureLod(cloud_tex, p * 0.05 + TIME * 0.006, 0.0).r - 0.5) * 1.6;
		foam = smoothstep(0.45, 1.3, crest) * smoothstep(0.3, 0.8, chop);
		foam = max(foam, smoothstep(0.0, 0.9, crest) * smoothstep(0.55, 1.0, chop) * 0.4);
	}
	float seam = lap > 0.0 ? (1.0 - smoothstep(0.05, 0.35 + 0.5 * chop + 0.3 * v_crest, abs(out_m - 0.1))) * lap : 0.0;
	if (max(foam, seam) > 0.01) {
		float lace = textureLod(waves_near, p / 5.3 + wd * TIME * 0.02, log2(max(pixel_m * 97.0, 1.0))).a;
		foam = smoothstep(0.85 - foam, 1.45 - foam, lace) * step(0.01, foam);
		foam = max(foam, seam * smoothstep(0.75 - 0.5 * seam, 1.0, lace + 0.35 * seam));
		// Thick foam is a heap of bubbles, shaded by the finer lace in it.
		float heap = textureLod(waves_near, p / 1.3 + 0.37, log2(max(pixel_m * 394.0, 1.0))).a;
		col = mix(col, mix(water_shallow, vec3(0.92, 0.95, 1.0), 0.55 + 0.45 * smoothstep(0.0, 0.5, heap)) * (0.2 + 0.8 * light), foam * 0.85);
	}

	// Shore lights as trembling columns: each facet shows the lamp its mirrored
	// ray points at. The wave normal's x throws the ray sideways and breaks the
	// column across; its z tips the ray up or down and draws it out.
	float night = smoothstep(0.4, 1.0, city_lights);
	if (night > 0.0) {
		vec3 rr = reflect(-v, normalize(vec3(n.x * column_break.x, n.y, n.z * column_break.y)));
		vec2 lamp = shore_columns(atan(rr.x, -rr.z));
		float reach = rr.y / (column_reach * (0.45 + 0.9 * lamp.y));
		col += vec3(1.0, 0.72, 0.40) * lamp.x * exp(-reach * reach) * night * column_power * mix(0.4, 1.0, fresnel);
	}

	// Air between the angler and far water.
	vec3 haze = sky_haze(normalize(vec3(-v.x, 0.004, -v.z)));
	col = mix(col, haze, 1.0 - exp(-dist * 0.0011));
#ifdef SHORE
	// Small waves break where it gets shallow, in the sand's foam pattern.
	float breaking = shore_foam(cloud_tex, p, TIME) * smoothstep(0.02, 0.16, depth) * (1.0 - smoothstep(0.16, 0.6, depth)) * smoothstep(-0.5, 0.6, v_crest);
	col = mix(col, vec3(0.92, 0.95, 1.0) * mix(vec3(1.0), sky_horizon * 1.15, 0.3 + 0.6 * (1.0 - light)) * (0.1 + 0.9 * light), breaking * 0.8);
	ALPHA = smoothstep(0.0, shore_edge_m, depth) * max(mix(smoothstep(0.0, shore_clear_m, depth), 1.0, fresnel), breaking);
#endif
	ALBEDO = col;
}
