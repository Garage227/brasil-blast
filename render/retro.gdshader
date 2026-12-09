// Brasil Blast "retro" surface: true flat shading from screen derivatives,
// vertex colour, and the optional PS1 dial (vertex snapping to the internal pixel grid).
// Global uniforms are set by GameRoot: bb_snap (0 = off) and bb_res (internal resolution).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform float bb_snap;
global uniform vec2 bb_res;

// Wet ground (weather, 2026-12-05): bb_wet 0..1 from World/Weather. Up-facing surfaces darken,
// pick up a sky sheen at grazing angles and hold slick pools where the noise dips.
global uniform float bb_wet;
global uniform vec3 bb_horizon;
global uniform float bb_lamp_glow;
global uniform vec3 bb_lamp_tint;   // the district's street light colour (mercury / sodium / warm, 2026-12-09)
global uniform float bb_match;   // 1 = the approved car light model (2026-12-06): painted light, part self-lit
float bb_wet_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float emission_strength = 0.0;

varying vec3 vcol;
varying vec3 wpos;
varying float v_wup;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wup = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	vcol = use_vertex_color ? srgb_to_linear(COLOR.rgb) : vec3(1.0);
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	ALBEDO = albedo.rgb * vcol;
	ROUGHNESS = roughness;
	EMISSION = ALBEDO * emission_strength;
	if (bb_match > 0.0) {
		// Same rules as the cars (art/car_paint.gdshader painted look): tops lit, undersides dark
		// so every slab, sill and cornice draws a hard line, a grime band at street level, and
		// part of the colour self-lit so shade never goes muddy; it fades with the sky at night.
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		vec3 pc = ALBEDO;
		pc *= 1.0 + 0.12 * smoothstep(0.6, 0.95, wn.y);
		pc *= mix(1.0, 0.55, smoothstep(-0.4, -0.8, wn.y));
		float wall = 1.0 - smoothstep(0.5, 0.8, abs(wn.y));
		pc *= mix(1.0, mix(0.78, 1.0, smoothstep(0.2, 1.4, wpos.y)), wall);
		float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);
		ALBEDO = pc * (1.0 - 0.45 * bb_match);
		EMISSION += pc * 0.45 * bb_match * amb * mix(vec3(1.0), normalize(bb_horizon + 0.001) * 1.732, 0.35);
	}

	if (bb_wet > 0.001) {
		float wup = smoothstep(0.75, 0.95, v_wup) * bb_wet;
		float pool = smoothstep(0.52, 0.78, bb_wet_noise(wpos.xz * 0.18) * 0.7 + bb_wet_noise(wpos.xz * 0.9) * 0.3);
		float fres = pow(1.0 - clamp(dot(NORMAL, normalize(-VERTEX)), 0.0, 1.0), 3.0);
		ALBEDO *= mix(1.0, 0.52 - 0.18 * pool, wup);
		EMISSION += (bb_horizon * 0.30 + bb_lamp_tint * bb_lamp_glow * 0.10) * fres * wup * (0.45 + 0.9 * pool);
	}
}
