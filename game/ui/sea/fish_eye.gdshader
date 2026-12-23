shader_type spatial;
render_mode cull_disabled;
// A fish's eye: a black pupil, a metal iris with fine rays, a dark rim, wet.
#include "res://ui/sea/fish_bend.gdshaderinc"

uniform vec3 iris : source_color = vec3(0.85, 0.8, 0.65);
uniform float lit = 1.0;

void vertex() {
	vec3 at;
	mat3 b = frame_at(VERTEX.x, at);
	VERTEX = at + (b[1] * VERTEX.y + b[2] * VERTEX.z) * size;
	NORMAL = normalize(b * NORMAL);
}

void fragment() {
	float r = length(UV * vec2(1.0, 1.04));
	float a = atan(UV.y, UV.x);
	float rays = 0.5 + 0.5 * sin(a * 41.0 + sin(a * 9.0) * 2.0);
	float edge = fwidth(r) * 1.2 + 0.02;
	vec3 col = iris * mix(0.66, 0.84, rays) * mix(1.1, 0.6, smoothstep(0.58, 0.92, r)) * mix(1.0, 0.6, smoothstep(0.0, 0.9, UV.y));
	col = mix(col, iris * 1.1, exp(-pow((r - 0.60) / 0.04, 2.0)) * 0.5);
	col = mix(vec3(0.008, 0.01, 0.014), col, smoothstep(0.55 - edge, 0.55 + edge, r));
	col = mix(col, vec3(0.05, 0.05, 0.06), smoothstep(0.86, 0.97, r));
	ALBEDO = col;
	EMISSION = col * (1.0 - lit);
	METALLIC = 0.35 * smoothstep(0.5, 0.6, r) * (1.0 - smoothstep(0.85, 0.95, r));
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
}
