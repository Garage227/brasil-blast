// LOOK-DEV SAMPLE: world surfaces. A small painted texture, nearest-filtered, either UV-mapped
// with a repeat count (facade panels: one tile per bay and floor) or mapped in world metres
// (ground, walls). Flat-shaded like the rest of the game. Texture alpha below 0.5 marks
// pixels that glow at night (lit windows, neon, lamps); `glow` sets how much.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform float bb_snap;
global uniform vec2 bb_res;
#include "res://render/bb_sample.gdshaderinc"

// Wet ground (weather, 2026-12-05): bb_wet 0..1 from World/Weather. Up-facing surfaces darken,
// pick up a sky sheen at grazing angles and hold slick pools where the noise dips.
global uniform float bb_wet;
global uniform vec3 bb_horizon;
global uniform float bb_lamp_glow;
global uniform vec3 bb_lamp_tint;   // the district's street light colour (mercury / sodium / warm, 2026-12-09)
global uniform float bb_match;   // 1 = the approved car light model (2026-12-06): painted light, part self-lit
global uniform vec3 bb_sky;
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

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 repeat = vec2(1.0, 1.0);
uniform bool world_map = false;
uniform vec2 metres = vec2(3.0, 3.0);
uniform float glow = 0.0;
uniform float base_glow = 0.0;
uniform float grain = 1.0;      // material grain at native resolution (2026-12-07): 0 = off

// Resolution-independent surface grain: aggregate, stains and mottling in world metres, so
// the painted pages never read as the only detail. Each octave fades out where it would
// shimmer (finer than ~2 screen pixels).
float g_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float g_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(g_hash(i), g_hash(i + vec2(1.0, 0.0)), f.x), mix(g_hash(i + vec2(0.0, 1.0)), g_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float g_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.0;
	for (int k = 0; k < 4; k++) {
		float fr = 1.4 * pow(3.1, float(k));          // 1.4, 4.3, 13, 41 cycles per metre
		vec2 q = p * fr;
		float fade = 1.0 - smoothstep(0.25, 0.6, length(fwidth(q)));
		float a = pow(0.62, float(k)) * fade;
		v += (g_noise(q + float(k) * 17.3) - 0.5) * a;
		amp += pow(0.62, float(k));
	}
	return v / amp;
}

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) { n = -n; }
	NORMAL = n;
	vec2 uv = UV * repeat;
	if (world_map) {
		vec3 an = abs(wnrm);
		if (an.y > an.x && an.y > an.z) {
			uv = wpos.xz / metres;
		} else if (an.x > an.z) {
			uv = vec2(wpos.z * sign(wnrm.x), -wpos.y) / metres;
		} else {
			uv = vec2(-wpos.x * sign(wnrm.z), -wpos.y) / metres;
		}
	}
	vec4 t = bb_tex(tex, uv);
	vec3 c = t.rgb * tint.rgb;
	if (grain > 0.0 && t.a > 0.5) {
		vec3 an2 = abs(wnrm);
		vec2 gp = an2.y > 0.6 ? wpos.xz : (an2.x > an2.z ? wpos.zy : wpos.xy);
		float up = smoothstep(0.6, 0.9, an2.y);
		float g = g_fbm(gp);
		c *= 1.0 + g * mix(0.16, 0.26, up) * grain;            // ground reads rougher than walls
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = c * (base_glow + (t.a < 0.5 ? glow : 0.0));
	if (bb_match > 0.0) {
		// Same rules as the cars: tops lit, the street-level band darker (grime, like the sills),
		// part of the colour self-lit so shade never goes muddy, fading at night.
		vec3 pc = c;
		pc *= 1.0 + 0.12 * smoothstep(0.6, 0.95, wnrm.y);
		pc *= mix(1.0, 0.55, smoothstep(-0.4, -0.8, wnrm.y));
		float wall = 1.0 - smoothstep(0.5, 0.8, abs(wnrm.y));
		pc *= mix(1.0, mix(0.72, 1.0, smoothstep(0.2, 1.4, wpos.y)), wall);
		float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);
		ALBEDO = pc * (1.0 - 0.45 * bb_match);
		EMISSION += pc * 0.45 * bb_match * amb * mix(vec3(1.0), normalize(bb_horizon + 0.001) * 1.732, 0.35);
		// Windows and lit signs keep their own glow; glass catches the horizon line.
		if (t.a < 0.5) {
			vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
			vec3 r = reflect(-wv, wnrm);
			float band = smoothstep(0.06, 0.0, abs(r.y - 0.03));
			EMISSION += bb_horizon * band * 0.35 * bb_match * amb;
		}
	}

	if (bb_wet > 0.001) {
		float wup = smoothstep(0.75, 0.95, wnrm.y) * bb_wet;
		float pool = smoothstep(0.52, 0.78, bb_wet_noise(wpos.xz * 0.18) * 0.7 + bb_wet_noise(wpos.xz * 0.9) * 0.3);
		float fres = pow(1.0 - clamp(dot(NORMAL, normalize(-VERTEX)), 0.0, 1.0), 3.0);
		ALBEDO *= mix(1.0, 0.52 - 0.18 * pool, wup);
		EMISSION += (bb_horizon * 0.30 + bb_lamp_tint * bb_lamp_glow * 0.10) * fres * wup * (0.45 + 0.9 * pool);
	}
}
