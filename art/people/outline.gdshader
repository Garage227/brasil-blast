// LOOK-DEV: ink outline for the Gibi direction (inverted hull, grown along normals).
shader_type spatial;
render_mode unshaded, cull_front;
uniform float width = 0.012;
uniform vec4 ink : source_color = vec4(0.06, 0.04, 0.04, 1.0);
void vertex() {
	VERTEX += NORMAL * width;
}
void fragment() {
	ALBEDO = ink.rgb;
}
