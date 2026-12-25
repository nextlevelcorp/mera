shader_type canvas_item;
// The name Mera (Wordmark): strokes of one width, straight or round, as
// distances, so that it is sharp at any size. All in x-heights.

const int MOST = 11;

uniform vec4 line_[11];             // from, to; or the middle, the radius, 0
uniform vec2 arc[11];               // from which angle to which; both 0: a straight one
uniform int strokes = 0;
uniform vec2 area = vec2(5.8, 1.7);
uniform vec2 corner = vec2(0.3, 0.35);   // where the letters begin
uniform float thick = 0.108;        // half a stroke
uniform vec4 ink : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.0, 0.0, 0.0, 0.3);

float stroke(vec2 p, vec4 l, vec2 a) {
	if (a.x == a.y) {
		vec2 along = l.zw - l.xy;
		float t = clamp(dot(p - l.xy, along) / max(dot(along, along), 0.00001), 0.0, 1.0);
		return length(p - l.xy - along * t);
	}
	vec2 q = p - l.xy;
	float mid = (a.x + a.y) * 0.5;
	float half_ = abs(a.y - a.x) * 0.5;
	float at = atan(q.y, q.x) - mid;
	at = abs(mod(at + 3.14159265, 6.2831853) - 3.14159265);
	if (at <= half_) {
		return abs(length(q) - l.z);
	}
	return min(length(q - l.z * vec2(cos(a.x), sin(a.x))), length(q - l.z * vec2(cos(a.y), sin(a.y))));
}

void fragment() {
	vec2 p = UV * area - corner;
	float d = 100.0;
	float soft = 100.0;
	for (int i = 0; i < MOST; i++) {
		if (i >= strokes) {
			break;
		}
		d = min(d, stroke(p, line_[i], arc[i]));
		soft = min(soft, stroke(p - vec2(0.0, 0.035), line_[i], arc[i]));
	}
	float px = fwidth(p.x);
	float on = smoothstep(thick + px * 0.7, thick - px * 0.7, d);
	float under = shade.a * smoothstep(thick + 0.20, thick - 0.05, soft);
	float a = on * ink.a + under * (1.0 - on);
	COLOR = vec4(mix(shade.rgb, ink.rgb, on * ink.a / max(a, 0.0001)), a);
}
