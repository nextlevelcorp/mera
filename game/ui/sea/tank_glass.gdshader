shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A pane of the hut's tank (Tank3D): it tints the water behind it, brightens
// where it is seen at a slant and holds a soft slanting reflection of the
// window.

uniform vec4 tint : source_color = vec4(0.10, 0.42, 0.46, 0.13);
uniform vec3 sheen : source_color = vec3(0.85, 0.95, 1.0);
uniform float reflection = 0.10;

void fragment() {
	float slant = 1.0 - abs(dot(NORMAL, VIEW));
	float band = UV.x * 1.6 + UV.y * 0.5;
	float glare = smoothstep(0.10, 0.22, band) * (1.0 - smoothstep(0.34, 0.42, band)) + 0.6 * smoothstep(0.46, 0.49, band) * (1.0 - smoothstep(0.53, 0.56, band));
	float edge = max(smoothstep(0.985, 1.0, abs(UV.x * 2.0 - 1.0)), smoothstep(0.96, 1.0, abs(UV.y * 2.0 - 1.0)));
	float white = clamp(glare * reflection * (1.0 - UV.y * 0.8) + pow(slant, 4.0) * 0.5 + edge * 0.35, 0.0, 1.0);
	ALBEDO = mix(tint.rgb, sheen, white);
	ALPHA = mix(tint.a, 1.0, white * 0.8);
}
