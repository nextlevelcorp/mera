shader_type spatial;
render_mode cull_disabled;
// A fish's wet skin: its painted side (tools/fish/build_fish.py), scales that
// each catch the light on their own, silver flanks that take the sky, and a
// pale rainbow at a glancing angle.
#include "res://ui/sea/fish_bend.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D scales : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 scale_set = vec3(70.0, 24.0, 0.6);   // along, round one side, how deep
uniform vec3 tail_colour : source_color = vec3(0.5);
uniform float gill = 0.25;
uniform float silver = 0.6;
uniform float lit = 1.0;                          // below 1 the skin gives a little light of its own (icons)

varying float inside;
varying float tooth;
varying float stub;                              // the wedge over the tail's roots

void vertex() {
	vec3 p = jaws(VERTEX, UV2.y);
	vec3 at;
	mat3 b = frame_at(p.x, at);
	VERTEX = at + (b[1] * p.y + b[2] * p.z) * size;
	NORMAL = normalize(b * NORMAL);
	TANGENT = normalize(b * TANGENT);
	BINORMAL = normalize(b * BINORMAL);
	inside = COLOR.r;
	tooth = COLOR.g;
	stub = COLOR.b;
}

void fragment() {
	if (dot(NORMAL, VIEW) < 0.0) {   // not FRONT_FACING: a body bent along a spine can be a mirror image
		NORMAL = -NORMAL;
	}
	vec4 c = texture(skin, UV);
	vec2 px = vec2(2.0 / 1024.0, 2.0 / 512.0);
	vec2 slope = vec2(texture(skin, UV + vec2(px.x, 0.0)).a - texture(skin, UV - vec2(px.x, 0.0)).a, texture(skin, UV + vec2(0.0, px.y)).a - texture(skin, UV - vec2(0.0, px.y)).a);
	slope = sign(slope) * max(abs(slope) - 0.012, 0.0) * 2.6;      // 8-bit steps are not relief
	float y = cos(UV.y * PI);
	float edge = gill + 0.030 * (1.0 - (y * 1.05 + 0.10) * (y * 1.05 + 0.10)) - 0.05 * smoothstep(0.35, 1.0, abs(y));
	float scaled = smoothstep(edge, edge + 0.015, UV2.x) * scale_set.z * (1.0 - smoothstep(0.0, 0.5, stub));
	vec4 tile = texture(scales, vec2(UV2.x * scale_set.x, UV.y * scale_set.y) / 8.0);
	vec3 col = c.rgb * (1.0 + (tile.a - 0.6) * 0.22 * scaled) * (1.0 - tile.b * 0.42 * scaled);
	float bright = smoothstep(0.25, 0.75, dot(c.rgb, vec3(0.33)));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 rainbow = 0.5 + 0.5 * cos(TAU * (vec3(0.0, 0.33, 0.67) + facing * 0.9 + UV.y * 0.7 + tile.a * 0.12 * scaled));
	col = mix(col, col * (0.72 + 0.56 * rainbow), silver * 0.24 * smoothstep(0.95, 0.3, facing));
	vec3 throat = vec3(0.42, 0.13, 0.12) * (1.0 - 0.75 * inside);
	col = mix(col, throat, smoothstep(0.02, 0.2, inside));
	col = mix(col, tail_colour, smoothstep(0.1, 0.9, stub) * 0.85);
	col = mix(col, vec3(0.93, 0.92, 0.86), tooth);
	ALBEDO = col * 0.80;   // the skins are painted light: under a noon sun white must stay below white
	EMISSION = col * (1.0 - lit);
	NORMAL_MAP = vec3(0.5 + ((tile.xy - 0.5) * scaled - slope) * (1.0 - inside), 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	METALLIC = silver * 0.30 * bright * (1.0 - inside) * (1.0 - tooth);
	ROUGHNESS = mix(0.44, 0.27, silver) + (tile.a - 0.6) * 0.16 * scaled + inside * 0.2;
	SPECULAR = 0.6;
}
