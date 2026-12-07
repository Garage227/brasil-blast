// Brasil Blast crowds: one multimesh of slim boxes, each figure in its instance colour.
// A little self-light so white clothes still read on a night beach lit by fireworks and lamps.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform float self_light = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
	EMISSION = COLOR.rgb * self_light;
}
