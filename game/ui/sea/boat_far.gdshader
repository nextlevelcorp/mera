shader_type spatial;
render_mode cull_disabled, fog_disabled;
// A boat out on the water (Traffic3D): a colour per vertex, hazed by the air
// between. Vertex alpha 0 marks a lamp, which shines when it is dark. Its
// haze is its own: the engine's mist hid a boat more than the land behind it,
// and it stood there as a white ghost.

uniform vec3 air : source_color = vec3(0.7, 0.85, 0.95);
uniform float clear_m = 2600.0;      // the distance the air takes 63% at
uniform float lamps = 0.0;

varying float hazed;
varying float lamp;

void vertex() {
	hazed = 1.0 - exp(-length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) / clear_m);
	lamp = 1.0 - COLOR.a;
}

void fragment() {
	ALBEDO = COLOR.rgb * (1.0 - hazed);
	ROUGHNESS = 0.6;
	// Light from the sky and the sea all round, and through a sail.
	EMISSION = air * hazed + COLOR.rgb * air * 0.32 * (1.0 - hazed) * (1.0 - lamp) + COLOR.rgb * lamp * lamps * 3.0;
}
