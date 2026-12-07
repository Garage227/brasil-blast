// ART DIRECTION SAMPLE: the retro surface with a small hand-painted texture, nearest-filtered,
// mapped in world metres (triplanar on box faces) so modular blocks tile without UV work.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform float bb_snap;
global uniform vec2 bb_res;
#include "res://render/bb_sample.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 metres = vec2(3.2, 3.2);     // one texture tile covers this many metres (u, v)
uniform float emission_strength = 0.0;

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
	vec3 an = abs(wnrm);
	vec2 uv;
	if (an.y > an.x && an.y > an.z) {
		uv = wpos.xz;
	} else if (an.x > an.z) {
		uv = vec2(wpos.z * sign(wnrm.x), -wpos.y);
	} else {
		uv = vec2(-wpos.x * sign(wnrm.z), -wpos.y);
	}
	vec3 c = bb_tex(tex, uv / metres).rgb * tint.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = c * emission_strength;
}
