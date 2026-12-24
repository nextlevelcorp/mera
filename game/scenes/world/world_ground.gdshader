shader_type canvas_item;
// The streets' ground (2026-12-23): the tile's own stones in the colours and
// the pattern the place is paved in (a design fill after what is usual in
// each country), with broad patches of tone so that a square is not one flat
// field. Worked out per art pixel, so it stays crisp under the camera.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec2 origin_px;         // the ground's top left, art pixels
uniform int paving = 0;         // WorldArea.PAVINGS
uniform float mean_light = 0.62;  // the tile's own mean
uniform vec3 shore = vec3(0.0);   // sand: 1 where its left, right and lower side meet the sea
uniform vec3 dry_m = vec3(0.0);   // where those sides lie, metres
uniform vec4 ground : source_color = vec4(0.0);   // alpha 1: the tile in this colour (black sand, basalt)
uniform float rained = 0.0;       // rain: the stones darken, puddles lie in the low patches
uniform vec3 sky : source_color = vec3(0.60, 0.67, 0.74);   // what the puddles mirror
varying vec2 art;

void vertex() {
	art = VERTEX;
}

float line(float v, float period, float width) {
	return step(fract(v / period) * period, width);
}

float line_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 tile = texture(TEXTURE, UV);
	vec2 p = (floor(art) + origin_px + 0.5) / 16.0;   // metres
	float grain = dot(tile.rgb, vec3(0.3, 0.59, 0.11)) / mean_light;
	vec3 c = ground.a > 0.5 ? ground.rgb * grain : tile.rgb;
	if (paving == 1) {          // granite setts, laid in fans
		vec2 cell = vec2(p.x + (mod(floor(p.y / 1.5), 2.0) < 0.5 ? 0.0 : 1.5), p.y);
		vec2 q = vec2(mod(cell.x, 3.0) - 1.5, mod(cell.y, 1.5));
		float fan = step(0.5, fract(length(q) * 1.35));
		c = mix(vec3(0.66, 0.65, 0.65), vec3(0.75, 0.73, 0.71), fan) * grain;
	} else if (paving == 2) {   // white limestone with dark waves
		float wave = fract((p.y + 0.55 * sin(p.x * 1.05)) / 2.6);
		c = mix(vec3(0.88, 0.85, 0.78), vec3(0.60, 0.61, 0.64), step(0.62, wave)) * mix(1.0, grain, 0.9);
	} else if (paving == 3) {   // warm clay slabs in a pale lattice
		float lattice = max(line(p.x + p.y, 3.2, 0.22), line(p.x - p.y + 400.0, 3.2, 0.22));
		c = mix(vec3(0.84, 0.68, 0.56), vec3(0.92, 0.85, 0.74), lattice) * grain;
	} else if (paving == 4) {   // dark lava slabs with pale guide lines
		float guide = max(line(p.x, 6.0, 0.35), line(p.y, 4.0, 0.35));
		c = mix(vec3(0.60, 0.60, 0.64), vec3(0.82, 0.77, 0.70), guide) * grain;
	} else if (paving == 5) {   // pale marble in a quiet check
		float check = mod(floor(p.x / 1.5) + floor(p.y / 1.5), 2.0);
		c = mix(vec3(0.87, 0.83, 0.75), vec3(0.75, 0.73, 0.70), check) * grain;
	}
	float n = texture(noise_tex, p * 0.021).r * 0.65 + texture(noise_tex, p * 0.09).r * 0.35;
	n = floor(clamp((n - 0.30) / 0.40, 0.0, 1.0) * 5.0 + 0.5) / 5.0;   // in steps, as a brush would
	c *= 0.90 + 0.17 * n;
	if (rained > 0.0) {
		c *= mix(vec3(1.0), vec3(0.70, 0.73, 0.79), rained);
		float low = texture(noise_tex, p * vec2(0.034, 0.050) + 0.37).r + 0.10 * (texture(noise_tex, p * 0.21).r - 0.5);
		float edge = mod(floor(art.x) + floor(art.y), 2.0) * 0.008;
		if (low > 0.632 + edge) {
			// A puddle: the sky in it, a pale rim, and the rings of the drops.
			c = mix(c, sky, 0.50 * rained);
			c = low < 0.644 + edge ? mix(c, vec3(1.0), 0.16) : c;
			vec2 cell = floor(p * 1.6);
			float when = TIME * 1.7 + line_hash(cell);
			float r = fract(when) * 0.42;
			vec2 at = 0.5 + 0.3 * vec2(line_hash(cell + floor(when)) - 0.5, line_hash(cell - floor(when)) - 0.5);
			float d = length((fract(p * 1.6) - at) * vec2(1.0, 1.7));
			c = abs(d - r) < 0.05 ? mix(c, vec3(1.0), 0.45 * (1.0 - fract(when))) : c;
		} else if (line_hash(floor(art * 0.5) + floor(TIME * 9.0)) > 0.9965) {
			c = mix(c, vec3(0.92, 0.95, 1.0), 0.6);   // a drop bursting on the stone
		}
	}
	float alpha = tile.a;
	if (shore.x + shore.y + shore.z > 0.0) {
		// In from the sea: the wash runs up and back, foam at its lip, and
		// leaves the sand dark behind it.
		float d = 1000.0;
		d = shore.x > 0.5 ? min(d, p.x - dry_m.x) : d;
		d = shore.y > 0.5 ? min(d, dry_m.y - p.x) : d;
		d = shore.z > 0.5 ? min(d, dry_m.z - p.y) : d;
		if (shore.z > 0.5 && shore.x + shore.y > 0.5) {   // its corners are worn round
			vec2 in_m = vec2(min(shore.x > 0.5 ? p.x - dry_m.x : 1000.0, shore.y > 0.5 ? dry_m.y - p.x : 1000.0), dry_m.z - p.y);
			d = min(d, 3.5 - length(max(3.5 - in_m, 0.0)));
		}
		float along = p.x * 0.42 - p.y * 0.30;
		float ragged = texture(noise_tex, vec2(p.x + p.y, p.x - p.y) * 0.05 + TIME * 0.004).r - 0.5;
		float reach = 0.10 + 0.42 * sin(TIME * 0.75 + along) + 0.9 * ragged;
		float e = floor((d - reach) * 16.0) / 16.0;          // from the lip of the wash
		float wet = floor((d - 0.85 - 0.8 * ragged) * 16.0) / 16.0;
		float dither = mod(floor(art.x) + floor(art.y), 2.0);
		c = wet < 0.0 || (wet < 0.20 && dither < 0.5) ? c * vec3(0.76, 0.74, 0.76) : c;
		c = e < 0.0 ? mix(c, vec3(0.62, 0.86, 0.88), 0.62) : c;             // a film of water
		c = e < 0.0 && e > -0.16 ? vec3(0.96, 0.99, 1.0) : c;                 // the lip
		c = e < -0.42 && e > -0.55 && ragged > -0.05 ? vec3(0.90, 0.97, 1.0) : c;   // the one before it
		alpha = d < -0.35 - 0.8 * ragged ? (d < -0.75 - 0.8 * ragged ? 0.0 : dither) : alpha;
	}
	COLOR = vec4(c, alpha);
}
