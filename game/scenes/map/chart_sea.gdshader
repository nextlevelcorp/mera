shader_type canvas_item;
// The chart's sea: Natural Earth's sea bed, lighter over the shallows, with
// the waterlines of an old chart running out from the coast and slow glints.

uniform sampler2D bed : source_color, filter_linear, repeat_disable;
uniform sampler2D distance_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec2 origin;       // the view's top left on the chart, 0..1
uniform vec2 span;         // the view's size on the chart, 0..1
uniform vec2 size_px;
uniform float texel_px;    // screen pixels in one distance unit
uniform vec3 shallow : source_color = vec3(0.80, 0.94, 0.94);
uniform vec3 line_colour : source_color = vec3(1.0, 1.0, 1.0);

void fragment() {
	vec2 at = origin + UV * span;
	vec3 c = texture(bed, at).rgb;
	float off = (0.502 - texture(distance_tex, at).r) * 31.9 * texel_px;   // pixels from the coast
	vec2 px = UV * size_px + origin * size_px / span;
	float n = texture(noise_tex, px * 0.0019 + vec2(TIME * 0.004, TIME * 0.002)).r;
	float m = texture(noise_tex, px * vec2(0.0031, 0.0062) - vec2(TIME * 0.006, 0.0)).r;
	c = mix(c, shallow, 0.55 * exp(-max(off, 0.0) / 26.0));
	// Waterlines: they lap in and out and fade as they leave the shore.
	float lap = off - 2.2 * sin(TIME * 0.7 + n * 9.0);
	float wave = abs(fract(lap / 11.0) - 0.5) * 11.0;
	float reach = smoothstep(1.0, 4.0, lap) * exp(-lap / 20.0) * step(off, 15.0 * texel_px);
	c = mix(c, line_colour, (1.0 - smoothstep(0.4, 1.5, wave)) * reach * (0.55 + 0.45 * n));
	// Glints on the open water, broken up by the noise.
	float ripple = sin(px.y * 0.42 + 5.0 * n + 3.0 * m) * smoothstep(0.52, 0.72, m * 0.6 + n * 0.4);
	c += vec3(0.07) * smoothstep(0.72, 1.0, ripple) * smoothstep(10.0, 40.0, off + 14.0);
	COLOR = vec4(c, 1.0);
}
