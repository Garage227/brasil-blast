// Wet film over the road and pavements (weather, 2026-12-05). Drawn in the transparent pass
// just above the ground so it can read the finished opaque image: a puddle-style "mirror" that
// flips the screen about the horizon line. That is the true reflection for anything far away
// and close enough for lamp posts, neon and headlights, which smear down the wet asphalt the way
// they do on a rainy night. Strength follows a fresnel term and slick pools in world noise.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
global uniform vec3 bb_horizon;
uniform float wet = 1.0;
uniform float strength = 0.55;
uniform float puddle = 0.0;            // 1 on the puddle mesh: a full mirror with rain rings
uniform float rain = 1.0;

varying vec3 wpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Where the horizon sits on screen: project the camera's level forward direction.
	vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 lvl = normalize(vec3(fwd.x, 0.0, fwd.z) + vec3(0.0001));
	vec4 hc = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(lvl, 0.0)).xyz, 1.0);
	float hy = 0.5 - 0.5 * hc.y / hc.w;        // SCREEN_UV.y runs down
	vec2 ruv = vec2(SCREEN_UV.x, 2.0 * hy - SCREEN_UV.y);
	// Ripples and a little vertical streak, so it reads as water, not glass.
	float rip = (vnoise(wpos.xz * 3.0 + vec2(TIME * 0.7, -TIME * 0.9)) - 0.5) * 0.006 * (0.5 + rain);
	ruv.x += rip;
	vec3 refl = vec3(0.0);
	float wsum = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i) / 3.0;
		vec2 u = ruv + vec2(0.0, -k * 0.035);
		float w = 1.0 - k * 0.6;
		refl += texture(screen_tex, clamp(u, vec2(0.001), vec2(0.999))).rgb * w;
		wsum += w;
	}
	refl /= wsum;
	float off = step(1.0, ruv.y) + step(ruv.y, 0.0);
	refl = mix(refl, bb_horizon * 0.6, off);
	float fres = pow(1.0 - clamp(dot(NORMAL, normalize(-VERTEX)), 0.0, 1.0), 2.5);
	float pool = smoothstep(0.50, 0.78, vnoise(wpos.xz * 0.18) * 0.7 + vnoise(wpos.xz * 0.9) * 0.3);
	float a = wet * strength * (0.25 + 0.75 * fres) * (0.35 + 0.65 * pool);
	if (puddle > 0.5) {
		float edge = smoothstep(1.0, 0.75, length(UV * 2.0 - 1.0));
		vec2 g = wpos.xz * 1.6;
		vec2 cell = floor(g);
		float ph = fract(TIME * 1.3 + h21(cell));
		vec2 c = vec2(h21(cell + 1.7), h21(cell + 4.1)) - 0.5;
		float r = length(fract(g) - 0.5 - c * 0.5);
		float ring = (1.0 - smoothstep(0.0, 0.04, abs(r - ph * 0.45))) * (1.0 - ph) * rain;
		refl = refl * 0.85 + vec3(ring * 0.18);
		a = edge * (0.55 + 0.4 * fres);
	}
	ALBEDO = refl;
	ALPHA = clamp(a, 0.0, 0.95);
}
