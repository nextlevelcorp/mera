shader_type spatial;
render_mode unshaded, shadows_disabled;
// What the hut's window looks out on (HutRoom): the title's far shore, drawn
// in its own viewport, a little brighter than the room.

uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform float power = 1.5;

void fragment() {
	ALBEDO = texture(view, UV).rgb * power;
}
