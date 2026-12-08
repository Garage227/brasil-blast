shader_type spatial;
// Floodlight glow around the Cristo at night (cityscape, 2026-12-08): a soft additive bloom,
// brightest at the centre of the sphere as seen from the camera, off by day.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float bb_lamp_glow;
uniform vec3 glow_col : source_color = vec3(1.0, 0.86, 0.62);

void fragment() {
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float a = pow(rim, 2.6) * step(0.5, bb_lamp_glow);
	ALBEDO = glow_col * a * 0.55;
	ALPHA = 1.0;
}
