shader_type canvas_item;
// The land's relief laid on the chart's land mesh, a little lighter and
// warmer than the source so that ink and pearl read over it.

uniform sampler2D relief : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 chart_size;
uniform float near;   // 0 from afar, 1 where the relief's own detail runs out
varying vec2 at;

void vertex() {
	at = VERTEX / chart_size;
}

void fragment() {
	vec3 c = texture(relief, at).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, 1.25);
	// Near, a fine grain lit from the north west takes over from the relief.
	vec2 g = at * chart_size * 1.9;
	float bump = texture(grain_tex, g).r - texture(grain_tex, g + vec2(0.006)).r + 0.5 * (texture(grain_tex, g * 2.7).r - texture(grain_tex, g * 2.7 + vec2(0.008)).r);
	c *= 1.0 + 1.5 * near * bump;
	COLOR = vec4(mix(c, vec3(1.0, 0.98, 0.92), 0.16), 1.0);
}
