// Bends a fish at rest (FishModel: x from the snout 0 to the tail 1) along
// the spine Fish3D gives, and opens its mouth.
uniform vec3 spine[24];
uniform vec3 back[24];
uniform float size = 1.0;
uniform float gape = 0.0;          // how far the lower jaw drops, radians
uniform vec2 hinge = vec2(0.0);

vec3 jaws(vec3 p, float weight) {
	float a = gape * weight;
	vec2 q = p.xy - hinge;
	return vec3(hinge + vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)), p.z);
}

// The frame of the spine at x: columns along the fish, to its back, to its left.
mat3 frame_at(float x, out vec3 at) {
	float f = clamp(x, 0.0, 1.0) * 23.0;
	int i = min(int(f), 22);
	float t = f - float(i);
	vec3 a = spine[max(i - 1, 0)];
	vec3 b = spine[i];
	vec3 c = spine[i + 1];
	vec3 d = spine[min(i + 2, 23)];
	vec3 along = normalize(mix(normalize(c - a), normalize(d - b), t));
	at = mix(b, c, t) + along * (x - clamp(x, 0.0, 1.0)) * size;
	vec3 up = mix(back[i], back[i + 1], t);
	up = normalize(up - along * dot(up, along));
	return mat3(along, up, cross(along, up));
}
