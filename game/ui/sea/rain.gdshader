shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled, skip_vertex_transform;
// Rain before the camera (WaterView): each instance is one thin streak in a
// cone that fills the view, near ones long and few, far ones short and many.
// It falls along the world's down, leaning with the wind. INSTANCE_CUSTOM
// holds four random shares: across, height, depth and its turn to show.

uniform float amount = 0.0;            // 0..1, how many of the streaks fall
uniform vec3 lean = vec3(0.0);         // metres sideways for each metre down, world
uniform vec3 tint : source_color = vec3(0.8, 0.85, 0.9);
uniform float strength = 0.46;
uniform float speed = 9.0;             // metres a second
uniform float near_m = 1.3;
uniform float far_m = 15.0;

varying float v_fade;

void vertex() {
	float on = step(INSTANCE_CUSTOM.w, amount);
	float z = mix(near_m, far_m, sqrt(INSTANCE_CUSTOM.z));
	float tall = z * 1.35 + 0.6;
	float h = fract(INSTANCE_CUSTOM.y - TIME * speed * (0.85 + 0.3 * INSTANCE_CUSTOM.x) / tall) - 0.45;
	vec3 down = normalize((VIEW_MATRIX * vec4(vec3(0.0, -1.0, 0.0) + lean, 0.0)).xyz);
	vec3 at = vec3((INSTANCE_CUSTOM.x - 0.5) * z * 2.3, 0.0, -z) - down * h * tall;
	vec3 side = normalize(cross(down, at));
	// Never thinner than a pixel or so, or it flickers: thinner far off, but fainter.
	float width = max(0.0035, z * 0.0011);
	VERTEX = (at + down * (VERTEX.y * 0.42) + side * (VERTEX.x * width)) * on;
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_fade = on * mix(1.0, 0.45, smoothstep(near_m, far_m, z));
}

void fragment() {
	ALBEDO = tint;
	ALPHA = strength * v_fade * smoothstep(0.0, 0.7, UV.y) * smoothstep(1.0, 0.85, UV.y);
}
