// Foliage from the environment kit (palms first, 2026-12-05): a small quantised texture with a
// hard alpha cut (no soft edges, late-90s card look), lit mostly from above so fronds don't
// flicker with their own normals, a slow sway that grows with height, and the wet-weather
// darkening the ground uses.
shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_prepass_alpha;

global uniform float bb_snap;
global uniform vec2 bb_res;
global uniform float bb_wet;
#include "res://render/bb_sample.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.0;          // metres of sway at 10 m up (fronds only)
uniform float cut = 0.5;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0) / 10.0;
	float ph = wp.x * 0.11 + wp.z * 0.07;
	VERTEX.x += sin(TIME * 0.9 + ph) * sway * h * h;
	VERTEX.z += cos(TIME * 0.7 + ph * 1.3) * sway * 0.6 * h * h;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.55));
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	vec4 t = bb_tex(tex, UV);
	ALBEDO = t.rgb * tint.rgb * mix(1.0, 0.7, bb_wet);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ROUGHNESS = 0.95;
}
