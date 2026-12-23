shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never;
// The window's light on the hut's floor (HutRoom): four panes wide, a bar
// across, softer the farther it fell.

uniform vec3 tint : source_color = vec3(1.0);
uniform float power = 0.4;

void fragment() {
	float soft = 0.03;
	float along = abs(fract(UV.x * 4.0) - 0.5) * 2.0;
	float panes = 1.0 - smoothstep(0.93 - soft, 0.97 + soft, along);
	float bar = smoothstep(0.02, 0.05 + soft, abs(UV.y - 0.34));
	float edge = smoothstep(0.0, 0.05, UV.x) * smoothstep(0.0, 0.05, 1.0 - UV.x) * smoothstep(0.0, 0.10, UV.y) * smoothstep(0.0, 0.10, 1.0 - UV.y);
	ALBEDO = tint * power * panes * bar * edge;
}
