// Shared by the sand (sand.gdshader) and the sea over it (sea.gdshader with
// SHORE), so the foam on the wet sand and on the shallow water is one
// pattern and no line shows where the two surfaces meet. World metres.

// The cloud map stretched to about 0..1.
float shore_noise(sampler2D tex, vec2 p) {
	return clamp((texture(tex, p).r - 0.5) * 2.2 + 0.5, 0.0, 1.0);
}

// Where foam holds: noise at two sizes, drifting at different speeds and
// ways, multiplied, with soft edges. 0 is clear water, 1 is thick foam.
uniform float foam_big_m = 2.3;            // metres one repeat of the large pattern covers
uniform float foam_small_m = 0.67;         // ... and of the small one
uniform vec2 foam_big_drift = vec2(0.012, 0.021);     // repeats per second
uniform vec2 foam_small_drift = vec2(-0.043, 0.030);
uniform float foam_soft_lo = 0.16;         // the mask's edge, from ...
uniform float foam_soft_hi = 0.80;         // ... to: further apart is softer

float shore_foam(sampler2D tex, vec2 p, float t) {
	vec2 q = vec2(p.x * 0.83 - p.y * 0.56, p.x * 0.56 + p.y * 0.83);
	float big = shore_noise(tex, q / foam_big_m + foam_big_drift * t);
	float small = shore_noise(tex, p / foam_small_m + foam_small_drift * t);
	// The small noise as threads (its middle values), so foam is a lace with
	// holes rather than flat patches; thick foam closes them.
	float threads = 1.0 - abs(small * 2.0 - 1.0);
	return smoothstep(foam_soft_lo, foam_soft_hi, big * mix(threads * threads, 1.0, 0.45 * big));
}
