shader_type canvas_item;
// The jetty and the angler of the title (TitleWater), from their baked light
// layers (tools/title), lit for the hour and the weather as the title's shore
// is (title.gdshader); what is under the water takes the water's own light.

const float RANGE = 6.0;            // tools/title/pack_title.py

uniform sampler2D tex : filter_linear_mipmap;
uniform sampler2D light_tex : filter_linear_mipmap;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec4 place;                 // where this layer is: corner, size
uniform float water_y = 345.0;
uniform float floor_y = 720.0;
uniform float time = 0.0;
uniform vec3 ambient;
uniform vec3 low_light;
uniform vec3 high_light;
uniform vec3 lamp_light;
uniform vec3 haze;
uniform float veil = 0.0;
uniform float rain = 0.0;
uniform vec3 shallow;
uniform vec3 middle;
uniform vec3 deep;
uniform vec3 beam;
uniform float wind = 0.2;

float surface(float x) {
	float k = 0.75 + 1.1 * wind;
	return water_y + k * (3.2 * sin(x * 0.0105 + time * 0.8) + 2.0 * sin(x * 0.023 - time * 1.25 + 1.3) + 1.0 * sin(x * 0.051 + time * 2.1));
}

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
	vec2 px = place.xy + UV * place.zw;
	float down = px.y - surface(px.x);
	float wet = smoothstep(-0.8, 0.8, down);
	// Under water the picture is bent a little by the waves.
	vec2 uv = UV + wet * vec2(1.6 * sin(px.y * 0.055 + time * 1.3) + 1.0 * sin(px.y * 0.021 - time * 0.8), 0.0) / place.zw;
	vec4 s = texture(tex, uv);
	if (s.a < 0.004) {
		discard;
	}
	vec3 share = texture(light_tex, uv).rgb;
	share *= share * RANGE;
	vec3 base = pow(s.rgb, vec3(2.2));
	float damp = smoothstep(-26.0, -4.0, down);        // the wood is dark where the waves reach
	vec3 dry = tone(base * mix(1.0, 0.45, damp) * (1.0 - 0.38 * rain) * (ambient + low_light * share.r + high_light * share.g + lamp_light * share.b));
	dry = mix(dry, haze, veil * 0.35);
	float d = max(down, 0.0) / (floor_y - water_y);
	vec3 water = mix(mix(shallow, middle, smoothstep(0.0, 0.42, d)), deep, smoothstep(0.30, 1.05, d));
	float glow = 0.30 + 1.6 * net(px * vec2(0.0021, 0.0011));
	vec3 sunk = tone(base * (middle * 0.80 + shallow * 0.35 * exp(-d * 2.0) + beam * share.g * glow * 0.85 * exp(-d * 1.5) + lamp_light * share.b * 0.6));
	sunk = mix(sunk, water, 0.22 + 0.42 * smoothstep(0.0, 1.0, d));
	COLOR = vec4(mix(dry, sunk, wet), s.a);
}
