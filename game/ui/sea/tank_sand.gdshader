shader_type spatial;
// The sand of the hut's tank (Tank3D) under the lamp: the beach's CC0 sand
// with the moving net of light that ripples throw on a shallow floor.

uniform sampler2D sand_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_nor : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The bright net: light bent by a few crossing ripples.
float net(vec2 p, float t) {
	vec2 q = p;
	float c = 0.0;
	for (int n = 1; n < 4; n++) {
		float s = t * (1.0 - 2.2 / float(n));
		q = p + vec2(cos(s - q.x) + sin(s + q.y), sin(s - q.y) + cos(s + q.x));
		c += 1.0 / length(vec2(p.x / (sin(q.x + s) * 200.0), p.y / (cos(q.y + s) * 200.0)));
	}
	return pow(clamp(1.17 - pow(c / 3.0, 1.4), 0.0, 1.0), 8.0);
}

void fragment() {
	vec2 uv = world.xz * 1.6;
	vec3 col = texture(sand_diff, uv).rgb * vec3(1.05, 1.0, 0.86);
	float light = net(mod(world.xz * 9.0, 6.2831853) - 250.0, TIME * 0.35);
	ALBEDO = col;
	EMISSION = col * vec3(0.75, 1.0, 0.92) * light * 0.55;
	NORMAL_MAP = texture(sand_nor, uv).rgb;
	ROUGHNESS = 0.95;
}
