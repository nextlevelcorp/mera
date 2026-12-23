shader_type spatial;
render_mode cull_disabled;
// Sea grass in the hut's tank (Tank3D): blades that lean over in the slow
// turning of the water. INSTANCE_CUSTOM: x where the blade is in the swing,
// y how brown it is.

varying float tall;
varying float brown;

void vertex() {
	tall = VERTEX.y;
	brown = INSTANCE_CUSTOM.y;
	float t = TIME * 0.9 + INSTANCE_CUSTOM.x * 6.2831853;
	float bend = tall * tall;
	VERTEX.x += (sin(t) * 0.16 + sin(t * 2.3 + tall * 3.0) * 0.05) * bend;
	VERTEX.z += cos(t * 0.8) * 0.10 * bend;
}

void fragment() {
	vec3 col = mix(vec3(0.04, 0.17, 0.05), vec3(0.24, 0.50, 0.14), tall);
	col = mix(col, vec3(0.30, 0.20, 0.07), brown * 0.7);
	col *= 0.85 + 0.3 * smoothstep(0.35, 0.0, abs(UV.x - 0.5));
	ALBEDO = col;
	EMISSION = col * 0.35 * tall;   // light through the blade
	ROUGHNESS = 0.6;
}
