shader_type spatial;
render_mode cull_disabled;
// Underbody, wheel wells and engine bay (CarUnder). Lit like the car paint: part albedo, part
// self-light that follows the time of day, so wells and bays read at night instead of going
// black (Daniel 2026-12-07 night shot). The floor is higher than the paint's (0.12): the well
// is the darkest thing on the car and still has to show its liner and strut.

global uniform vec3 bb_horizon;
uniform vec4 col : source_color = vec4(0.3, 0.3, 0.3, 1.0);
uniform float metal = 0.0;

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.32, 1.0);
	float top = 0.8 + 0.2 * wn.y;                       // a touch lighter on up-facing faces
	ALBEDO = col.rgb * 0.45;
	EMISSION = col.rgb * 0.9 * amb * top;
	ROUGHNESS = mix(0.85, 0.35, metal);
	METALLIC = 0.8 * metal;
	SPECULAR = mix(0.2, 0.6, metal);
}
