// Cockpit surfaces: a per-material tint times a small hand-painted greyscale/colour texture, mapped
// box-projected in the car's own space so it rides with the car (vinyl grain, pleats, wood,
// carpet, perforated headliner). Flat-shaded and vertex-snapped like the rest of the world.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform float bb_snap;
global uniform vec2 bb_res;
#include "res://render/bb_sample.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 metres = vec2(0.32, 0.32);   // one tile covers this many metres (u, v)
uniform float roughness = 0.8;
// The tint is a material uniform, not a vertex colour, so every GPU and driver shows the same
// colours (vertex colour in the fragment stage came through white on some desktop GL drivers).
uniform vec3 tint : source_color = vec3(1.0);
// 1 = use the mesh's own (smoothed) normals instead of per-triangle ones (cockpit look-dev A).
uniform float vnorm = 0.0;

varying vec3 opos;
varying vec3 onrm;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (vnorm > 0.5) { n = normalize(NORMAL); }
	if (dot(n, -VERTEX) < 0.0) { n = -n; }
	NORMAL = n;
	vec3 an = abs(onrm);
	vec2 uv;
	if (an.y > an.x && an.y > an.z) {
		uv = opos.xz;
	} else if (an.x > an.z) {
		uv = vec2(opos.z, -opos.y);
	} else {
		uv = vec2(opos.x, -opos.y);
	}
	ALBEDO = bb_tex(tex, uv / metres).rgb * tint;
	ROUGHNESS = roughness;
}
