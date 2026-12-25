shader_type canvas_item;
// The fish of the title (TitleWater): a picture (FishPicture) whose tail
// beats. Seen from the side a beat goes away from the eye and back, so the
// body shortens and swells instead of bending up and down.
// INSTANCE_CUSTOM: phase, beats, how far off (0 near, 1 lost in the water).

uniform vec3 water;                 // what the distance fades to
uniform vec3 light;                 // what falls on it
varying float far;
varying float turn;

void vertex() {
	float back = 1.0 - UV.x;                       // 0 at the nose, 1 at the tail
	float swing = 0.10 + 0.90 * back * back;
	float a = INSTANCE_CUSTOM.y * TIME * 6.283 + INSTANCE_CUSTOM.x * 6.283 - back * 3.4;
	float lean = swing * 0.62 * cos(a);
	VERTEX.x += 0.16 * back * (1.0 - cos(lean));
	VERTEX.y *= 1.0 + 0.10 * swing * sin(a);
	turn = lean;
	far = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec4 s = texture(TEXTURE, UV);
	vec3 c = s.rgb * light * (1.0 + 0.30 * turn) * mix(1.12, 0.82, UV.y);
	COLOR = vec4(mix(c, water, far), s.a * (1.0 - 0.35 * far));
}
