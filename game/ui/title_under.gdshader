shader_type canvas_item;
// The sea under the title's jetty (TitleWater), seen from the side at the
// water's edge: the surface from below, shafts of light, the baked sea floor
// (tools/title, PART bed) with the light the waves throw on it, and what
// drifts. Everything is in the title's own pixels, 120 for a metre.

const float RANGE = 6.0;            // tools/title/pack_title.py
const float PX_M = 120.0;
const vec2 BED = vec2(14.4, 1.92);  // metres
const float BED_TOP_M = 1.50;       // under the surface

uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D bed_tex : filter_linear_mipmap;
uniform sampler2D bed_light : filter_linear_mipmap;
uniform vec2 area = vec2(1280.0, 720.0);
uniform float top = 330.0;          // where this layer begins
uniform float water_y = 345.0;
uniform float time = 0.0;
uniform vec3 shallow;
uniform vec3 middle;
uniform vec3 deep;
uniform vec3 beam;                  // the light that comes in, its strength in it
uniform float sun_x = 700.0;
uniform vec3 lamp_at;               // the lantern over the water: where, and how strong
uniform float wind = 0.2;

float surface(float x) {
	float k = 0.75 + 1.1 * wind;
	return water_y + k * (3.2 * sin(x * 0.0105 + time * 0.8) + 2.0 * sin(x * 0.023 - time * 1.25 + 1.3) + 1.0 * sin(x * 0.051 + time * 2.1));
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// The bright net the waves throw: where two ripples agree.
float net(vec2 p) {
	vec2 a = texture(ripple, p + vec2(time * 0.017, time * 0.011)).xy;
	vec2 b = texture(ripple, p * 1.37 - vec2(time * 0.013, -time * 0.019)).xy;
	float n = min(1.0 - abs(a.x - 0.5) * 3.2, 1.0 - abs(b.y - 0.5) * 3.2);
	return smoothstep(0.35, 0.98, n);
}

vec3 tone(vec3 c) {
	c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14);
	return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2));
}

void fragment() {
	vec2 px = vec2(UV.x * area.x, top + UV.y * (area.y - top));
	float down = px.y - surface(px.x);
	float d = max(down, 0.0) / (area.y - water_y);
	// The water: lit from above, darker the deeper, brightest under the sun.
	vec3 water = mix(mix(shallow, middle, smoothstep(0.0, 0.42, d)), deep, smoothstep(0.30, 1.05, d));
	float under = (px.x - sun_x) / 430.0;
	water += beam * 0.22 * exp(-under * under) * exp(-d * 2.4);
	// The surface from below, in perspective.
	float h = max(down, 0.0) + 5.0;
	vec2 up = vec2((px.x - area.x * 0.5) / h * 0.10, 5.0 / h);
	float lace = net(up + vec2(0.0, time * 0.004));
	water += (beam * 0.55 + shallow * 0.12) * lace * exp(-h * 0.030);
	// Shafts, from far above the water; the waves open and close them.
	float a = (px.x - sun_x) / (px.y - water_y + 430.0);
	float s1 = texture(cloud, vec2(a * 0.62 + time * 0.0045, time * 0.006)).r;
	float s2 = texture(cloud, vec2(a * 1.55 - time * 0.0060, 0.37 + time * 0.004)).r;
	float ray = smoothstep(0.42, 0.86, s1 * 0.62 + s2 * 0.38) * (0.55 + 0.45 * exp(-under * under * 0.4));
	water += beam * ray * 0.62 * exp(-d * 1.7) * smoothstep(0.0, 0.05, d);
	// The lantern through the water.
	float lamp = lamp_at.z * exp(-length((px - lamp_at.xy) * vec2(1.0, 0.8)) / 95.0);
	water += vec3(1.0, 0.70, 0.36) * lamp;
	// The sea floor, going off into the water.
	vec2 at = vec2((px.x - area.x * 0.5) / (BED.x * PX_M) + 0.5, (px.y - water_y - BED_TOP_M * PX_M) / (BED.y * PX_M));
	vec3 c = water;
	if (at.y > 0.0) {
		at.x += 0.0016 * sin(time * 0.9 + at.x * 40.0) * smoothstep(0.75, 0.2, at.y);
		vec4 ground = texture(bed_tex, at);
		vec4 light = texture(bed_light, at);
		float share = light.g * light.g * RANGE;
		float dist = 12.0 + 24.0 * (1.0 - light.a);
		vec2 spot = vec2((px.x - area.x * 0.5) * dist, dist * 330.0) * 0.000062;
		float glow = 0.35 + 1.5 * net(spot * vec2(1.0, 1.6));
		vec3 lit = pow(ground.rgb, vec3(2.2)) * (middle * 0.85 + beam * share * glow * 0.75 + vec3(1.0, 0.70, 0.36) * lamp * 1.5);
		float clear = exp(-(dist - 12.0) * 0.20) * 0.80;
		// Its far edge is lost in the water, and the near sand lies in the dark
		// under the title's keys.
		vec3 floor_ = tone(lit) * mix(1.0, 0.42, smoothstep(0.52, 1.02, d));
		c = mix(water, floor_, ground.a * clear * smoothstep(0.0, 0.34, at.y));
	}
	// What drifts in the light.
	for (int i = 0; i < 2; i++) {
		float k = 46.0 + 34.0 * float(i);
		vec2 q = px + vec2(time * (5.0 + 3.0 * float(i)), time * (1.6 - 3.4 * float(i))) + 7.0 * sin(time * 0.31 + px.yx * 0.011);
		vec2 cell = floor(q / k);
		float r = hash(cell + 17.0 * float(i));
		vec2 o = vec2(hash(cell + 3.1), hash(cell + 9.7)) * 0.7 + 0.15;
		float dot_ = smoothstep(1.9 + 0.8 * float(i), 0.5, length((fract(q / k) - o) * k));
		c += (beam * 0.35 + shallow * 0.18) * dot_ * step(0.62, r) * (0.4 + 0.6 * ray) * (1.0 - 0.7 * d);
	}
	c += (hash(px + fract(time)) - 0.5) / 160.0;      // no bands in the dark
	COLOR = vec4(c, smoothstep(-0.8, 0.8, down));
}
