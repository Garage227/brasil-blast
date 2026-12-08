shader_type spatial;
// Cloud caps on Rio's peaks (cityscape pass 2026-12-08): soft puffs hugging the upper slopes
// of the Corcovado, the Gávea and the Tijuca. A thin collar on clear days, a thick cap that can
// swallow the statue in the wet (global bb_wet). Lit from the sky colours, no shadows.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform vec3 bb_sky;
global uniform vec3 bb_horizon;
global uniform vec3 bb_sun_dir;
global uniform float bb_wet;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A slow drift so the cap breathes.
	VERTEX += NORMAL * sin(TIME * 0.15 + wpos.x * 0.01 + wpos.z * 0.013) * 6.0;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	float rim = abs(dot(normalize(wnorm), v));
	float sun = length(bb_sun_dir) > 0.1 ? clamp(dot(wnorm, normalize(-bb_sun_dir)) * 0.5 + 0.5, 0.0, 1.0) : 0.0;
	vec3 lit = mix(bb_horizon * 0.85, vec3(1.0, 0.98, 0.95), 0.55);
	vec3 shade = mix(bb_sky, bb_horizon, 0.5) * 0.75;
	float day = length(bb_sun_dir) > 0.1 ? 1.0 : 0.25;
	vec3 c = mix(shade, lit, sun) * day;
	c = mix(c, vec3(0.62, 0.64, 0.66) * day, clamp(bb_wet, 0.0, 1.0) * 0.6);
	float dens = mix(0.55, 0.95, clamp(bb_wet, 0.0, 1.0));
	// Edges fade (facing away), puffs break up with a cheap noise.
	float n = 0.5 + 0.5 * sin(wpos.x * 0.021 + TIME * 0.05) * sin(wpos.z * 0.017 - TIME * 0.04) * sin(wpos.y * 0.03);
	ALBEDO = c;
	ALPHA = clamp(pow(rim, 0.7) * dens * (0.55 + 0.6 * n) * COLOR.a, 0.0, 0.9);
}
