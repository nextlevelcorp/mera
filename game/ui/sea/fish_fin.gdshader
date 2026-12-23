shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// A fin: bony rays that branch towards the edge, a thin membrane between that
// lets the light through, cut back between the spines of a spiny fin.
// UV: (ray number, way along the ray). COLOR: r a spine, g the tail (1) or a
// paired fin (0.5), b no rays (a squid's fin, a barbel).
#include "res://ui/sea/fish_bend.gdshaderinc"

uniform vec3 fin_colour : source_color = vec3(0.6);
uniform vec3 edge_colour : source_color = vec3(0.4);
uniform vec3 tail_colour : source_color = vec3(0.5);
uniform float flutter = 0.004;
uniform float white_edge = 0.0;
uniform float mottled = 0.0;
uniform float lit = 1.0;

void vertex() {
	vec3 p = VERTEX;
	p.z += sin(TIME * 7.0 + p.x * 21.0 - UV.y * 1.6) * flutter * UV.y * UV.y;
	vec3 at;
	mat3 b = frame_at(p.x, at);
	VERTEX = at + (b[1] * p.y + b[2] * p.z) * size;
	NORMAL = normalize(b * NORMAL);
}

void fragment() {
	float spine_ray = COLOR.r;
	float plain = COLOR.b;
	float f = abs(fract(UV.x + 0.5) - 0.5) * 2.0;            // 0 on a ray, 1 between two
	float split = smoothstep(0.35, 0.75, UV.y) * (1.0 - spine_ray);
	float branch = min(f, abs(f - 0.55 * split) + (1.0 - split));
	float wide = mix(0.30, 0.16, UV.y);
	float soft = fwidth(UV.x) * 1.5;
	float ray = (1.0 - smoothstep(wide, wide + 0.18 + soft, branch)) * (1.0 - plain);
	float notch = mix(0.015, 0.34, spine_ray) * (1.0 - plain);
	float cut = UV.y - (1.0 - notch * pow(f, 0.8));
	if (cut > 0.0 && UV.y > 0.02) {
		discard;
	}
	float tail = step(0.75, COLOR.g);
	vec3 base = mix(fin_colour, tail_colour, tail);
	vec3 col = mix(base * 0.95, base * 0.5, ray * 0.8);
	col = mix(col, edge_colour, smoothstep(0.62, 1.0, UV.y) * 0.65);
	col = mix(col, vec3(0.95), white_edge * step(0.25, COLOR.g) * (1.0 - tail) * (1.0 - smoothstep(0.4, 1.4, UV.x)));
	float spots = sin(UV.x * 2.1 + UV.y * 9.0) * sin(UV.x * 0.9 - UV.y * 15.0);
	col *= 1.0 - mottled * 0.5 * smoothstep(0.1, 0.5, spots);
	ALBEDO = col;
	EMISSION = col * (1.0 - lit);
	ALPHA = mix(mix(0.55, 0.97, max(ray, plain)), 1.0, 1.0 - smoothstep(0.0, 0.12, UV.y));
	ROUGHNESS = 0.42;
	SPECULAR = 0.5;
	BACKLIGHT = col * 0.45;
}
