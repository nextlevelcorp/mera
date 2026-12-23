shader_type canvas_item;
// Thin clouds that drift over the chart, their shadow under them, and a soft
// darker rim. They part as the view comes closer.
uniform sampler2D cloud_tex : filter_linear, repeat_enable;
uniform vec2 shift;         // the view's place, so clouds pass at their own pace
uniform vec2 size_px;
uniform float cover = 1.0;

float cloud(vec2 p) {
	float a = texture(cloud_tex, p * 0.00055 + vec2(TIME * 0.0022, 0.0)).r;
	float b = texture(cloud_tex, p * 0.0014 + vec2(TIME * 0.0031, 0.3)).r;
	return smoothstep(0.56, 0.86, a * 0.68 + b * 0.32);
}

void fragment() {
	vec2 px = UV * size_px + shift;
	float c = cloud(px) * cover;
	float s = cloud(px + vec2(26.0, -34.0)) * cover;
	vec2 rim = abs(UV * 2.0 - 1.0);
	float dark = max(0.20 * s * (1.0 - c), 0.22 * smoothstep(0.80, 1.35, length(rim * rim)));
	float a = c * 0.72;
	COLOR = vec4(mix(vec3(0.10, 0.20, 0.30), vec3(1.0), a / max(a + dark, 0.001)), a + dark * (1.0 - a));
}
