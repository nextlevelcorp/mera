shader_type canvas_item;
// The coast line, the same width at every zoom. UV is the way out.
uniform float half_width = 0.01;   // in the mesh's units
uniform vec4 colour : source_color = vec4(0.20, 0.34, 0.42, 0.75);
varying float across;

void vertex() {
	across = float(VERTEX_ID % 2) * 2.0 - 1.0;
	VERTEX += UV * half_width;
}

void fragment() {
	COLOR = vec4(colour.rgb, colour.a * smoothstep(1.0, 0.45, abs(across)));
}
