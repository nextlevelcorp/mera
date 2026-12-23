shader_type canvas_item;
// The air over a street, one pass over the whole view: shadows of clouds that
// drift over the ground, the low sun's warmth from its side, a soft rim.
uniform sampler2D cloud_tex : filter_linear, repeat_enable;
uniform vec2 view_m;                  // the view's top left, metres
uniform vec2 span_m = vec2(40.0, 22.5);
uniform float clouds = 0.0;           // darkness of the cloud shadows
uniform float rim = 0.2;
uniform vec4 sun = vec4(1.0, 0.7, 0.4, 0.0);   // colour, strength
uniform float sun_side = 1.0;         // 1 from the right, -1 from the left

void fragment() {
	vec2 p = view_m + UV * span_m;
	float c = texture(cloud_tex, p * 0.0125 + vec2(TIME * 0.0045, TIME * 0.0012)).r * 0.7 + texture(cloud_tex, p * 0.036 + vec2(TIME * 0.0060, 0.4)).r * 0.3;
	float shade = clouds * smoothstep(0.50, 0.62, c) * smoothstep(-2.0, 2.0, p.y);   // on the ground, not on the sky
	vec2 q = UV * 2.0 - 1.0;
	shade = max(shade, rim * smoothstep(0.75, 1.75, dot(q * q, vec2(1.0))));
	float side = clamp((q.x * sun_side - q.y * 0.45 + 1.1) * 0.5, 0.0, 1.0);
	float warm = sun.a * side * side;
	float a = warm + shade * (1.0 - warm);
	COLOR = vec4(mix(vec3(0.05, 0.09, 0.22), sun.rgb, warm / max(a, 0.001)), a);
}
