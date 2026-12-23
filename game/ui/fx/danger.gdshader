shader_type canvas_item;
// The edge of the picture glows coral as the line nears its limit.
uniform vec4 colour : source_color = vec4(0.93, 0.42, 0.38, 1.0);
uniform float amount = 0.0;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float edge = length(pow(p, vec2(3.0)));
	COLOR = vec4(colour.rgb, smoothstep(0.55, 1.35, edge) * amount);
}
