shader_type canvas_item;
// The air over a street, one pass over the whole view: shadows of clouds that
// drift over the ground, the low sun's warmth from its side, a soft rim; and
// the weather (2026-12-23): rain in art pixels, and fog in drifting banks.
uniform sampler2D cloud_tex : filter_linear, repeat_enable;
uniform vec2 view_m;                  // the view's top left, metres
uniform vec2 span_m = vec2(40.0, 22.5);
uniform float clouds = 0.0;           // darkness of the cloud shadows
uniform float rim = 0.2;
uniform vec4 sun = vec4(1.0, 0.7, 0.4, 0.0);   // colour, strength
uniform float sun_side = 1.0;         // 1 from the right, -1 from the left

uniform float rain = 0.0;
uniform float lean = 0.15;            // metres the rain drifts sideways for each metre it falls
uniform float fog = 0.0;
uniform vec3 fog_colour : source_color = vec3(0.80, 0.85, 0.89);
uniform float gust = 1.0;             // how fast the clouds go over

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// One sheet of rain: thin streaks in columns, each falling at its own time.
float sheet(vec2 p, float columns, float fall, float seed) {
	float x = floor((p.x - p.y * lean) * columns);
	float r = hash(vec2(x, seed));
	float y = p.y * 0.17 - TIME * fall * (0.85 + 0.3 * r) + r * 17.0;
	float turn = floor(y);
	return step(0.62, hash(vec2(x, turn + seed))) * step(1.0 - fract(y), 0.22);
}

void fragment() {
	vec2 p = view_m + UV * span_m;
	vec2 drift = vec2(TIME * 0.0045, TIME * 0.0012) * gust;
	float c = texture(cloud_tex, p * 0.0125 + drift).r * 0.7 + texture(cloud_tex, p * 0.036 + drift * vec2(1.33, 0.0) + vec2(0.0, 0.4)).r * 0.3;
	float shade = clouds * smoothstep(0.50, 0.62, c) * smoothstep(-2.0, 2.0, p.y);   // on the ground, not on the sky
	vec2 q = UV * 2.0 - 1.0;
	shade = max(shade, rim * smoothstep(0.75, 1.75, dot(q * q, vec2(1.0))));
	float side = clamp((q.x * sun_side - q.y * 0.45 + 1.1) * 0.5, 0.0, 1.0);
	float warm = sun.a * side * side;
	float a = warm + shade * (1.0 - warm);
	vec3 col = mix(vec3(0.05, 0.09, 0.22), sun.rgb, warm / max(a, 0.001));
	if (fog > 0.0) {
		float bank = texture(cloud_tex, p * vec2(0.010, 0.016) + vec2(TIME * 0.0050, 0.0)).r * 0.65 + texture(cloud_tex, p * 0.031 - vec2(TIME * 0.0070, 0.3)).r * 0.35;
		// Thin round the walker, thicker towards the edges of what is seen.
		float f = fog * clamp(0.30 + 0.85 * (bank - 0.35) + 0.42 * dot(q, q), 0.12, 0.94);
		col = mix(col * a, fog_colour, f) / max(a + f - a * f, 0.001);
		a = a + f - a * f;
	}
	if (rain > 0.0) {
		vec2 art = floor(p * 16.0) / 16.0;
		float r = rain * (0.42 * sheet(art, 9.0, 2.1, 3.0) + 0.24 * sheet(art + 5.3, 14.0, 1.6, 11.0));
		col = mix(col * a, vec3(0.86, 0.91, 0.97), r) / max(a + r - a * r, 0.001);
		a = a + r - a * r;
	}
	COLOR = vec4(col, a);
}
