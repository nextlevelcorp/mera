shader_type spatial;
render_mode unshaded, cull_back;
// The far side of the hut's tank (Tank3D): lit water, pale under the lamp and
// deep at the sand, with shafts of light that wander and stones out of focus.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;   // SeaMaps.cloud
uniform vec3 pale : source_color = vec3(0.30, 0.66, 0.68);
uniform vec3 deep : source_color = vec3(0.03, 0.17, 0.24);
uniform float aspect = 3.2;

void fragment() {
	float down = UV.y;
	vec3 col = mix(pale, deep, smoothstep(-0.05, 1.0, pow(down, 0.8)));
	float x = UV.x * aspect;
	float slant = x + (down - 0.5) * 0.35 * (UV.x - 0.5) * aspect;
	float shafts = texture(noise_tex, vec2(slant * 0.55 + TIME * 0.006, TIME * 0.011)).r * texture(noise_tex, vec2(slant * 1.3 - TIME * 0.009, 0.4 + TIME * 0.007)).r;
	col += vec3(0.45, 0.72, 0.68) * smoothstep(0.12, 0.5, shafts) * (1.0 - down) * 0.55;
	float ridge = 0.62 + 0.22 * texture(noise_tex, vec2(x * 0.16, 0.13)).r + 0.05 * texture(noise_tex, vec2(x * 0.9, 0.7)).r;
	col = mix(col, deep * 0.75, smoothstep(ridge - 0.02, ridge + 0.05, down) * 0.7);
	col *= 1.0 - 0.45 * smoothstep(0.34, 0.5, abs(UV.x - 0.5));
	ALBEDO = col;
}
