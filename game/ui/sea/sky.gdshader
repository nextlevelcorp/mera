shader_type sky;
// Sky of the 3D sea (sea_sky.gdshaderinc). Static: no TIME, so the sky is
// not redrawn into reflections every frame on a phone.

#include "res://ui/sea/sea_sky.gdshaderinc"

// A hemisphere light: added only where the sky is taken as light and
// reflections (the radiance map), not where it is drawn.
uniform vec3 fill_sky : source_color = vec3(0.0);
uniform vec3 fill_ground : source_color = vec3(0.0);
uniform float fill = 0.0;

void sky() {
	vec3 d = EYEDIR;
	if (d.y < 0.0) {
		// Below the horizon only far water shows, where the sea mesh ends.
		COLOR = sky_horizon * 0.55;
	} else {
		COLOR = sky_radiance(d);
	}
	if (AT_CUBEMAP_PASS) {
		COLOR += mix(fill_ground, fill_sky, 0.5 + 0.5 * d.y) * fill;
	}
}
