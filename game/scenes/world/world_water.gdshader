shader_type canvas_item;
// Water of the top-down world in pixel art (owner, 2026-11-18: Stardew Valley
// style; 2026-12-23: depth, a net of light and the slot's own colours). The
// colour steps from the shallows by the stone to the deep in dithered bands,
// a bright net drifts over it as it does over a real bottom, glints run with
// the current, and foam breathes where the water meets stone. Worked out per
// art pixel (px_per_m pixels a metre), so it stays crisp when the camera
// scales it up. Sized in metres (size_m).

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec2 size_m = vec2(10.0, 10.0);
uniform vec2 origin_m = vec2(0.0);
uniform float px_per_m = 16.0;
uniform vec4 foam_edges = vec4(0.0);   // left, top, right, bottom: 1 where stone meets water
uniform vec3 deep : source_color = vec3(0.10, 0.36, 0.54);
uniform vec3 shallow : source_color = vec3(0.34, 0.70, 0.76);
uniform vec3 glint : source_color = vec3(0.86, 0.97, 1.0);
uniform float rain = 0.0;              // drops ring the water
uniform float rough = 0.0;             // a gale: white crests running in
uniform float light = 1.0;             // how strong the net and the glints are

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * size_m * px_per_m);   // the art pixel
	vec2 p = cell / px_per_m;                     // metres in this water
	vec2 w = p + origin_m;                        // metres in the area
	float d = 1000.0;
	d = mix(d, min(d, p.x), foam_edges.x);
	d = mix(d, min(d, p.y), foam_edges.y);
	d = mix(d, min(d, size_m.x - p.x - 1.0 / px_per_m), foam_edges.z);
	d = mix(d, min(d, size_m.y - p.y - 1.0 / px_per_m), foam_edges.w);
	float a = texture(noise_tex, w * 0.030 + TIME * vec2(0.0060, 0.0025)).r;
	float b = texture(noise_tex, w * vec2(0.043, 0.056) - TIME * vec2(0.0050, 0.0040)).r;
	// Depth in steps, the borders dithered.
	float dither = (mod(cell.x + cell.y, 2.0) - 0.5) * 0.5 + (mod(cell.x, 2.0) - 0.5) * 0.25;
	float depth = clamp(d / 9.0, 0.0, 1.0) * 0.75 + (a - 0.5) * 1.1 + 0.12;
	depth = clamp(floor(depth * 6.0 + dither) / 6.0, 0.0, 1.0);
	vec3 col = mix(shallow, deep, depth);
	// The net of light: where two drifting fields meet, in patches.
	float net = abs(a - b);
	float patch_on = smoothstep(0.42, 0.60, texture(noise_tex, w * 0.011 - TIME * 0.001).r);
	col = mix(col, mix(col, glint, 0.42), step(net, 0.011) * light * (0.35 + 0.65 * patch_on));
	// Glints, a pixel high, running with the current.
	float drift = TIME * 4.0;
	vec2 row = vec2(floor((cell.x + drift) / 30.0), floor(cell.y / 9.0));
	float r = hash(row + floor(origin_m));
	float x_in = mod(cell.x + drift, 30.0);
	float on = step(0.74, r) * step(x_in, 2.0 + floor(r * 6.0)) * (mod(cell.y, 9.0) < 1.0 ? 1.0 : 0.0);
	col = mix(col, glint, on * (0.30 + 0.70 * light) * (0.5 + 0.5 * sin(TIME * 1.3 + r * 40.0)));
	if (rough > 0.0) {
		float swell = sin(w.y * 1.9 - TIME * 1.7 + 2.6 * a + 0.5 * sin(w.x * 0.35));
		float torn = texture(noise_tex, w * vec2(0.055, 0.13) + vec2(TIME * 0.012, 0.0)).r;
		col = mix(col, deep * 0.86, step(swell, -0.45) * 0.45 * rough);
		col = mix(col, vec3(0.93, 0.98, 1.0), step(0.86 + dither * 0.05, swell) * step(0.47, torn) * 0.85 * rough);
	}
	if (rain > 0.0) {
		for (int i = 0; i < 2; i++) {
			vec2 q = w * (i == 0 ? 1.15 : 1.75) + float(i) * 9.7;
			vec2 cell_at = floor(q);
			float when = TIME * 1.6 + hash(cell_at);
			float turn = floor(when);
			vec2 at = 0.5 + 0.45 * vec2(hash(cell_at + turn) - 0.5, hash(cell_at - turn) - 0.5);
			float e = length((fract(q) - at) * vec2(1.0, 1.6));
			float ring = step(abs(e - fract(when) * 0.40), 0.05) * (1.0 - fract(when));
			col = mix(col, glint, ring * 0.55 * rain);
		}
	}
	// The quay's own shade under it, then foam that breathes.
	float quay = foam_edges.y * step(p.y, 2.2);
	col = mix(col, col * vec3(0.62, 0.70, 0.80), quay);
	float lap = 0.10 + 0.10 * sin(TIME * 1.1 + w.x * 0.7 + w.y * 0.7) + 0.16 * (b - 0.5);
	lap += rough * (0.22 + 0.16 * sin(TIME * 1.7 + w.x * 0.9));
	float foam_at = quay > 0.5 ? p.y - 0.86 : d;
	col = mix(col, vec3(0.93, 0.98, 1.0), step(0.0, foam_at) * step(foam_at, lap) * 0.9);
	COLOR = vec4(col, 1.0);
}
