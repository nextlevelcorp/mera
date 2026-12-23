shader_type canvas_item;
// The title's picture (TitleScene): the anglers and the far shore from their
// baked light layers (tools/title), lit here for any hour and weather, over a
// drawn sky and a sea that mirrors it. Everything is laid out on one picture,
// 2.25 wide for 1 high, of which the screen shows a part (crop). It is drawn
// in two layers with TitleScene's own strokes (lines, floats, gulls) between
// them: the sky, the shore and the sea, then the anglers and the weather.

const float WIDE = 2.25;
const float HORIZON = 0.53;
const float RANGE = 6.0;            // tools/title/pack_title.py
const vec2 FAR = vec2(2.3475, 0.47);   // the far shore's size, in picture heights
const float EYE_M = 2.85;           // above the water
const float LENS = 0.728;           // the picture's height at 1 m away

uniform sampler2D near_tex : filter_linear_mipmap;
uniform sampler2D near_light : filter_linear_mipmap;
uniform sampler2D far_tex : filter_linear_mipmap;
uniform sampler2D far_light : filter_linear_mipmap;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;

uniform bool front = false;         // the anglers' layer
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);   // what the screen shows: corner, size
uniform float time = 0.0;
uniform vec3 sky_top;
uniform vec3 sky_mid;
uniform vec3 sky_low;
uniform vec3 cloud_lit;
uniform vec3 cloud_dark;
uniform float cover = 0.4;
uniform vec3 sea_far;
uniform vec3 sea_near;
uniform vec3 sun_pos;               // on the picture, in picture heights; z: the disc's radius
uniform vec3 sun_colour;
uniform float sun_power = 1.0;      // of the disc and its path; 0 behind cloud
uniform float stars = 0.0;
uniform vec3 ambient;               // light from the open sky
uniform vec3 low_light;             // the low sun's (or the moon's)
uniform vec3 high_light;
uniform vec3 lamp_light;
uniform float windows = 0.0;
uniform vec3 haze;
uniform float haze_far = 0.4;
uniform float veil = 0.0;           // fog
uniform float rain = 0.0;
uniform float wind = 0.2;
uniform vec3 lamps[3];              // the lamps' globes on the picture; z: the halo's size

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 tone(vec3 c) {
	c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14);
	return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2));
}

vec3 sky(vec2 q, float detail) {
	float t = clamp(q.y / HORIZON, 0.0, 1.0);
	vec3 c = mix(sky_top, sky_mid, smoothstep(0.0, 0.62, t));
	c = mix(c, sky_low, smoothstep(0.52, 1.0, t));
	float away = length((q - sun_pos.xy) * vec2(1.0, 1.15));
	c += sun_colour * sun_power * (0.30 * exp(-away * 5.0) + 0.16 * exp(-away * 1.8));
	if (detail > 0.5) {
		if (stars > 0.01) {
			vec2 cell = floor(q * 90.0);
			float h = hash(cell);
			vec2 at = vec2(hash(cell + 7.0), hash(cell + 13.0)) * 0.7 + 0.15;
			float lit = smoothstep(0.11, 0.0, length(fract(q * 90.0) - at)) * step(0.93, h);
			c += stars * lit * (0.55 + 0.45 * sin(time * (1.0 + 2.0 * h) + h * 40.0)) * (1.0 - 0.8 * t);
		}
		c += sun_colour * sun_power * 1.2 * smoothstep(sun_pos.z * 1.12, sun_pos.z * 0.88, away);
	}
	// Banks of cloud, drawn out flat towards the horizon.
	float up = HORIZON - q.y + 0.10;
	vec2 uv = vec2((q.x - 1.1) / up * 0.085 + time * 0.0012 * (1.0 + 4.0 * wind), 0.085 / up);
	float n = texture(cloud, uv).r * 0.65 + texture(cloud, uv * 2.7 + vec2(time * 0.0009, 0.31)).r * 0.35;
	float thick = smoothstep(0.86 - cover * 0.72, 1.02 - cover * 0.55, n + 0.18) * smoothstep(0.0, 0.10, HORIZON - q.y + 0.03);
	vec3 lit = mix(cloud_dark, cloud_lit, clamp(1.25 - n * 0.75 + 0.35 * exp(-away * 2.2), 0.0, 1.0));
	return mix(mix(c, lit, thick * 0.92), haze, veil * (0.55 + 0.45 * t));
}

// The far shore at q, lit; its coverage in a.
vec4 shore(vec2 q) {
	vec2 uv = vec2((q.x - WIDE * 0.5) / FAR.x + 0.5, 1.0 - (HORIZON - q.y) / FAR.y);
	vec4 s = texture(far_tex, uv);
	vec4 l = texture(far_light, uv);
	vec3 base = pow(s.rgb, vec3(2.2));
	vec3 share = l.rgb * l.rgb * RANGE;
	vec3 c = tone(base * (ambient + low_light * share.r + high_light * share.g));
	float off = 1.0 - l.a;
	c = mix(c, haze, clamp(haze_far * (0.25 + 0.9 * off) + veil * (0.75 + 0.6 * off), 0.0, 0.985));
	c += vec3(1.0, 0.76, 0.42) * smoothstep(0.06, 0.55, l.b) * windows * (1.0 - 0.8 * veil);
	float in_it = step(0.0, uv.y) * step(uv.y, 0.999);
	return vec4(c, s.a * in_it);
}

vec3 sea(vec2 q) {
	float down = max(q.y - HORIZON, 0.0008);
	float dist = EYE_M / (down * LENS);
	vec2 at = vec2((q.x - 1.1) * LENS * dist, dist);
	vec2 drift = vec2(time * 0.012, time * 0.03);
	vec2 a = texture(ripple, at * vec2(0.055, 0.085) + drift).xy - 0.5;
	vec2 b = texture(ripple, at * vec2(0.017, 0.028) - drift * 0.45 + 0.37).xy - 0.5;
	vec2 n = a * (0.75 + rain * 0.5) + b * (0.9 + 0.8 * wind);
	n *= smoothstep(0.0, 0.05, down) * 0.85 + 0.15;
	// What it mirrors, broken up by the waves and drawn out downwards.
	float reach = 0.012 + down * 0.55;
	vec2 m = vec2(q.x + n.x * reach * 0.5, HORIZON - down * 0.92 + n.y * reach);
	m.y = min(m.y, HORIZON - 0.001);
	vec3 mirror = sky(m, 0.0);
	vec2 m2 = vec2(m.x, m.y - 0.02 - down * 0.12);
	vec4 s1 = shore(m);
	vec4 s2 = shore(m2);
	float soft = 0.88 - 0.35 * smoothstep(0.0, 0.25, down);
	mirror = mix(mirror, s1.rgb, s1.a * 0.55 * soft);
	mirror = mix(mirror, s2.rgb, s2.a * 0.45 * soft);
	float slope = clamp(0.5 + n.y * 1.6, 0.0, 1.0);
	float fres = mix(0.86, 0.30, smoothstep(0.0, 0.42, down)) * (0.72 + 0.45 * slope);
	vec3 body = mix(sea_far, sea_near, smoothstep(0.0, 0.40, down)) * (0.86 + 0.30 * slope);
	vec3 c = mix(body, mirror, clamp(fres, 0.0, 1.0));
	// The sun's path: glints where the waves tip its light this way.
	float side = (q.x - sun_pos.x) / (0.045 + down * 0.62);
	float path = exp(-side * side);
	float glint = smoothstep(0.10, 0.34, n.y + n.x * 0.35 + 0.05) ;
	c += sun_colour * sun_power * path * (0.13 + 1.0 * glint) * (0.35 + 0.65 * smoothstep(0.0, 0.03, down)) * exp(-down * 1.6);
	return mix(c, haze, clamp(veil * exp(-down * 5.0) + 0.35 * haze_far * exp(-down * 40.0), 0.0, 1.0));
}

vec4 anglers(vec2 p) {
	vec4 s = texture(near_tex, p);
	if (s.a < 0.004) {
		return vec4(0.0);
	}
	vec3 share = texture(near_light, p).rgb;
	share *= share * RANGE;
	vec3 lit = pow(s.rgb, vec3(2.2)) * (1.0 - 0.38 * rain) * (ambient + low_light * share.r + high_light * share.g + lamp_light * share.b);
	return vec4(mix(tone(lit), haze, clamp(veil * (0.10 + 0.78 * smoothstep(0.42, 0.80, p.x)), 0.0, 0.9)), s.a);
}

void fragment() {
	vec2 p = crop.xy + UV * crop.zw;
	vec2 q = vec2(p.x * WIDE, p.y);
	// The far shore breathes a little against the anglers, as if the picture
	// were seen from a swaying eye.
	vec2 back = q + vec2(sin(time * 0.21) * 0.004, 0.0);
	vec3 c;
	float a = 1.0;
	if (front) {
		vec4 s = anglers(p);
		c = s.rgb;
		a = s.a;
		for (int i = 0; i < 3; i++) {
			float d = length(q - vec2(lamps[i].x * WIDE, lamps[i].y)) / max(lamps[i].z, 0.0001);
			float glow = step(0.0005, lamps[i].z) * (0.45 * exp(-d * 5.0) + 0.12 * exp(-d * 1.5));
			c = mix(c, vec3(1.0, 0.80, 0.50), glow / max(glow + a * (1.0 - glow), 0.0001));
			a = glow + a * (1.0 - glow);
		}
	} else if (q.y < HORIZON) {
		c = sky(q, 1.0);
		vec4 s = shore(back);
		c = mix(c, s.rgb, s.a);
	} else {
		c = sea(back);
	}
	if (front && rain > 0.01) {
		for (int i = 0; i < 2; i++) {
			float k = 1.0 + float(i) * 0.8;
			vec2 r = vec2(q.x + q.y * (0.06 + 0.35 * wind), q.y) * vec2(75.0, 4.2) * k;
			r.y -= time * (9.0 - 2.0 * float(i));
			float col = floor(r.x);
			r.y += hash(vec2(col, 3.0)) * 17.0;
			float on = step(0.62, hash(vec2(col, floor(r.y))));
			vec2 f = fract(r);
			float streak = smoothstep(0.5, 0.0, abs(f.x - 0.5) * 2.4) * smoothstep(0.0, 0.5, f.y) * smoothstep(1.0, 0.82, f.y);
			float drop = streak * on * rain * (0.34 - 0.12 * float(i));
			c = mix(c, haze * 1.12, drop / max(drop + a * (1.0 - drop), 0.0001));
			a = drop + a * (1.0 - drop);
		}
	}
	COLOR = vec4(c, a);
}
