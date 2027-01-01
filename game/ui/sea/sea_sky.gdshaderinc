// Shared by the sky and the sea, so the sea reflects exactly the sky that is
// drawn: gradient, sun and its glow, clouds and the far shore with its lights.
// Directions are in world space: x right, y up, -z away from the angler.

uniform vec3 sky_top : source_color = vec3(0.25, 0.5, 0.85);
uniform vec3 sky_horizon : source_color = vec3(0.7, 0.85, 0.95);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_dir = vec3(0.2, 0.75, -0.6);
uniform float sun_power = 1.0;
uniform float cloud_cover = 0.35;
uniform float light = 1.0;
// 0..1: lights of the far shore at dusk and night (generic, not a mapped skyline).
uniform float city_lights = 0.0;
uniform float city_glow = 0.035;    // the towns' warm light in the air along the horizon
uniform float shaft_power = 0.4;   // the beams of light a low sun throws through cloud
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
// The place's own skyline (Horizon, game/data/map/horizons.json): by bearing
// round the texture, R the land's top in units of HORIZON_MAX rad, G how much
// of it is town, B its distance in units of 60 km. horizon_on 0 keeps the
// generic ridge (no place, as in the water prototype).
uniform sampler2D horizon_tex : filter_linear, repeat_enable;
uniform float horizon_on = 0.0;
uniform float horizon_bearing = 0.0;   // compass bearing of -z (the facing), radians
const float HORIZON_MAX = 0.2;
// Drawn this much taller than its true angle: at a phone's field of view a
// real far shore is a line a few pixels high (presentation, not data).
const float HORIZON_LIFT = 1.5;

float sea_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud_density(vec3 d) {
	if (d.y <= 0.0) {
		return 0.0;
	}
	vec2 cp = d.xz / (d.y + 0.06);
	float f = texture(cloud_tex, cp * 0.11 + vec2(0.31, 0.17)).r * 0.65 + texture(cloud_tex, cp * 0.37 + vec2(0.7, 0.2)).r * 0.35;
	return smoothstep(1.0 - cloud_cover, 1.18 - cloud_cover * 0.6, f) * smoothstep(0.0, 0.1, d.y);
}

// Far shore: the place's skyline, or a generic hazy ridge a few hundredths
// of a radian high. Returns land cover in x, the shore lights in y and the
// haze of the land's distance in z (0 near, 1 far); face is how the land
// looks from here: x its top's height, y how much of it is town.
vec3 far_shore(vec3 d, out vec2 face) {
	float az = atan(d.x, -d.z);
	float e = d.y;
	float ridge;
	float town = 1.0;
	float haze = 0.5;
	if (horizon_on > 0.5) {
		vec3 h = texture(horizon_tex, vec2(fract((horizon_bearing + az) / 6.2831853), 0.5)).rgb;
		ridge = h.r * HORIZON_MAX * HORIZON_LIFT;
		town = smoothstep(0.2, 0.8, h.g);
		haze = h.b;
		// A little roughness on hills, so a slope is not a ruled line.
		ridge += step(0.0005, ridge) * 0.0012 * (texture(cloud_tex, vec2(az * 3.1, 0.53)).r - 0.5) * (1.0 - town);
	} else {
		ridge = 0.009 + 0.020 * texture(cloud_tex, vec2(az * 0.35, 0.37)).r + 0.006 * texture(cloud_tex, vec2(az * 2.9, 0.71)).r;
	}
	// Rooftops and towers: small steps along the ridge, where there is town.
	float block = floor(az * 180.0);
	ridge += town * step(0.0005, ridge) * (0.0025 * step(0.5, sea_hash(vec2(block, 1.1))) * sea_hash(vec2(block, 2.3)) + 0.006 * step(0.985, sea_hash(vec2(floor(az * 420.0), 4.4))));
	float land = (1.0 - smoothstep(ridge - 0.0018, ridge, e)) * step(-0.002, e) * step(0.0005, ridge);
	float lights = 0.0;
	if (city_lights > 0.0 && land > 0.0 && town > 0.0) {
		float x = az * 260.0;
		float cell = floor(x);
		float r = sea_hash(vec2(cell, 3.7));
		float within = abs(fract(x) - 0.5);
		float y = sea_hash(vec2(cell, 5.3)) * min(ridge, 0.03) * 0.85;
		float cluster = horizon_on > 0.5 ? town : smoothstep(0.35, 0.65, texture(cloud_tex, vec2(az * 1.7, 0.13)).r);
		lights = step(0.55, r) * cluster * smoothstep(0.45, 0.1, within) * smoothstep(0.0016, 0.0, abs(e - y)) * (0.5 + 0.5 * sea_hash(vec2(cell, 9.1)));
	}
	face = vec2(ridge, town);
	return vec3(land, lights, haze);
}

// The far land by daylight (design fill: no real building is drawn): slopes
// with gullies and trees, houses in rows up them where there is town, lit by
// the sun and hazed by the air between.
vec3 land_colour(vec3 d, vec3 shore, vec2 face) {
	float az = atan(d.x, -d.z);
	float e = max(d.y, 0.0);
	vec2 sun = normalize(sun_dir.xz + vec2(1e-4));
	float side = sun.x * -d.z + sun.y * d.x;              // the sun from the right (+) or the left
	// Gullies run down from the ridge: bright and dark flanks by the sun's side.
	vec2 g = vec2(az * 2.3, (face.x - e) * 2.6);
	float a = texture(cloud_tex, g).r - texture(cloud_tex, g + vec2(0.035, 0.0)).r;
	float b = texture(cloud_tex, g * 4.3 + 0.3).r;
	float flank = clamp(a * 3.2 * (side >= 0.0 ? 1.0 : -1.0), -0.5, 0.5);
	// The sun behind the land leaves its face to the sky's light alone.
	float front = clamp(0.5 - 0.5 * dot(normalize(d.xz), sun), 0.0, 1.0);
	float sunlit = clamp(sun_dir.y * 0.9 + front * 0.7, 0.0, 1.0) * (0.72 + flank) * sun_power;
	float leaves = texture(cloud_tex, vec2(az * 31.0, e * 44.0)).r;
	vec3 woods = mix(vec3(0.075, 0.12, 0.06), vec3(0.19, 0.21, 0.11), smoothstep(0.40, 0.70, b * 0.6 + leaves * 0.4));
	vec3 c = woods;
	float window = 0.0;
	if (face.y > 0.0 && shore.z < 0.35) {
		// Houses up the slope: the nearest row below, each row behind showing
		// over it. A house has its own width, height, colour and roof.
		float near = (1.0 - smoothstep(0.12, 0.35, shore.z)) * (1.0 - smoothstep(0.050, 0.10, e));   // the heights stay wooded
		float lie = e + (texture(cloud_tex, vec2(az * 1.9, 0.83)).r - 0.5) * 0.010;   // the streets follow the slope
		for (int i = 2; i >= 0; i--) {
			float row = floor(lie / 0.0052) + 1.0 - float(i);
			float across = az * (105.0 + 50.0 * sea_hash(vec2(row, 2.9))) + sea_hash(vec2(row, 7.7)) * 9.0;
			float cell = floor(across);
			float pick = sea_hash(vec2(cell, row + 11.0));
			float tall = mix(0.0045, 0.0115, pow(sea_hash(vec2(cell, row + 23.0)), 2.0));
			float up = (lie - row * 0.0052) / tall;
			float in_cell = fract(across);
			if (up < 0.0 || up > 1.0 || in_cell < 0.10 || pick > 0.86 * face.y * near) {
				continue;
			}
			vec3 wall = mix(vec3(0.52, 0.47, 0.40), vec3(0.78, 0.76, 0.72), sea_hash(vec2(cell, row + 3.0)));
			wall = mix(wall, vec3(0.58, 0.43, 0.33), step(0.82, sea_hash(vec2(cell, row + 5.0))));
			wall *= 1.0 - 0.38 * step(0.72, in_cell) - 0.20 * step(fract(up * tall / 0.0026), 0.45);   // the far side, the floors' windows
			float pitched = step(0.45, sea_hash(vec2(cell, row + 31.0)));
			c = mix(wall, vec3(0.44, 0.24, 0.17), pitched * step(1.0 - 0.0016 / tall, up));
			window = step(0.72, sea_hash(vec2(cell, row + 41.0))) * smoothstep(0.30, 0.12, abs(in_cell - 0.45)) * step(0.35, up) * step(up, 0.7);
		}
	}
	// Under cloud the light comes from the whole sky.
	float soft = 0.30 + 0.60 * (1.0 - min(sun_power, 1.0));
	c *= sky_top * 0.55 + sky_horizon * soft + sun_color * sunlit * 1.5 * light;
	// The air between: blue with distance, whitest at the water.
	float km = shore.z * 60.0;
	vec3 air = mix(sky_top, sky_horizon, 0.62) * 0.80;
	float low = sun_power * (1.0 - smoothstep(0.15, 0.6, sun_dir.y));   // the glowing air of a low sun
	c = mix(c, air, 1.0 - exp(-km / 11.0) * (1.0 - 0.28 * low));
	// At night a slate outline, never black, and here and there a lit window.
	c = mix(c, mix(sky_top, sky_horizon, 0.55) * 0.46, 0.7 * smoothstep(0.3, 0.9, city_lights));
	c += vec3(1.0, 0.68, 0.34) * window * city_lights * 0.42;
	return mix(c, sky_horizon * 0.85, smoothstep(0.010, 0.0, e) * 0.35);
}

// The top of the land in direction d by bearing, for its dark mirror image.
float land_top(vec3 d) {
	float az = atan(d.x, -d.z);
	if (horizon_on > 0.5) {
		return texture(horizon_tex, vec2(fract((horizon_bearing + az) / 6.2831853), 0.5)).r * HORIZON_MAX * HORIZON_LIFT;
	}
	return 0.019;
}

// The far shore's brighter lamps by bearing alone, for their columns on the
// water: x the light, y how far down the water it reaches (0..1). The same
// cells as in far_shore, so a column stands under its lamp.
uniform float column_width = 0.9;   // half width of a lamp's column, in lamp cells (1/260 rad)

vec2 shore_columns(float az) {
	float town;
	if (horizon_on > 0.5) {
		vec3 h = texture(horizon_tex, vec2(fract((horizon_bearing + az) / 6.2831853), 0.5)).rgb;
		town = smoothstep(0.2, 0.8, h.g) * step(0.0005, h.r);
	} else {
		town = smoothstep(0.35, 0.65, texture(cloud_tex, vec2(az * 1.7, 0.13)).r);
	}
	if (town <= 0.0) {
		return vec2(0.0);
	}
	float x = az * 260.0;
	vec2 sum = vec2(0.0);
	for (int i = -2; i <= 2; i++) {
		float cell = floor(x) + float(i);
		float power = smoothstep(0.62, 1.0, sea_hash(vec2(cell, 9.1))) * step(0.55, sea_hash(vec2(cell, 3.7)));
		float dx = (x - cell - 0.5) / column_width;
		float k = power * exp(-dx * dx);
		sum += vec2(k, k * sea_hash(vec2(cell, 6.7)));
	}
	return vec2(sum.x * town, sum.x > 0.0 ? sum.y / sum.x : 0.0);
}

// The sky right at the horizon in direction d: sky_radiance_k without its
// clouds and shore, for the air over far water.
vec3 sky_haze(vec3 d) {
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	vec3 c = mix(sky_horizon, sky_top, pow(clamp(d.y, 0.0, 1.0), 0.45));
	c += sky_horizon * sun_color * pow(s, 6.0) * 0.35;
	c += sun_color * sun_power * pow(s, 16.0) * 0.22;
	return c + vec3(1.0, 0.62, 0.32) * city_lights * city_glow;
}

// Linear-light HDR colour of the sky in direction d (normalised); land_k
// scales the far shore and its lamps (0: the open sky behind it).
vec3 sky_radiance_k(vec3 d, float land_k) {
	float up = clamp(d.y, 0.0, 1.0);
	vec3 sun = normalize(sun_dir);
	float s = max(dot(d, sun), 0.0);
	// Sky gradient, warmer and brighter towards the sun near the horizon.
	vec3 c = mix(sky_horizon, sky_top, pow(up, 0.45));
	c += sky_horizon * sun_color * pow(s, 6.0) * 0.35 * (1.0 - up);
	// Clouds: lit from the sun side, a bright rim close to the sun.
	float cloud = cloud_density(d);
	vec3 cloud_lit = mix(sky_horizon * 0.55, mix(sky_horizon, vec3(1.0), 0.55), 0.5 + 0.5 * s) * (0.35 + 0.65 * light);
	cloud_lit += sun_color * pow(s, 24.0) * 1.4;
	c = mix(c, cloud_lit, cloud * 0.9);
	// Sun disc, halo and wide glow (above 1 so the glow pass blooms it).
	float disc = smoothstep(0.99955, 0.99975, s);
	c += sun_color * sun_power * (disc * 14.0 + pow(s, 400.0) * 1.6 + pow(s, 16.0) * 0.22) * (1.0 - 0.85 * cloud);
	// Light standing in the hazy air (crepuscular rays): beams that fan out
	// from a low sun, as many as there is cloud to cut them.
	float low = sun_power * (1.0 - smoothstep(0.15, 0.6, sun.y));
	if (land_k > 0.0 && low > 0.05 && s > 0.5) {
		vec3 sx = normalize(cross(sun, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(d, sx), dot(d, cross(sx, sun)));
		float beam = textureLod(cloud_tex, vec2(atan(q.y, q.x) * 0.3183, 0.37 + length(q) * 0.06), 1.5).r;
		c += sun_color * smoothstep(0.44, 0.66, beam) * pow(s, 7.0) * low * (0.12 + 0.5 * cloud_cover) * shaft_power;
	}
	// The far shore, hazed by the air between, and its lights.
	vec2 face = vec2(0.0);
	vec3 shore = land_k > 0.0 ? far_shore(d, face) : vec3(0.0);
	if (shore.x > 0.0) {
		c = mix(c, land_colour(d, shore, face), shore.x * land_k);
	}
	c += vec3(1.0, 0.62, 0.32) * city_lights * city_glow * exp(-max(d.y, 0.0) * 40.0);
	c += vec3(1.0, 0.82, 0.5) * shore.y * city_lights * 3.0 * land_k;
	return c;
}


vec3 sky_radiance(vec3 d) {
	return sky_radiance_k(d, 1.0);
}
