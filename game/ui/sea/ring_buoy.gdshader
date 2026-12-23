shader_type spatial;
// The ring buoy on the hut's wall: white with four red bands.

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float turn = fract(atan(at.z, at.x) / 6.2831853 * 4.0 + 0.5);
	float band = smoothstep(0.33, 0.35, turn) * (1.0 - smoothstep(0.65, 0.67, turn));
	ALBEDO = mix(vec3(0.90, 0.88, 0.82), vec3(0.78, 0.20, 0.14), band);
	ROUGHNESS = 0.55;
}
