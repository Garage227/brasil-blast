// LOOK-DEV (characters, 2026-12-06): Gibi variant of person.gdshader: two-band cel light and an
// ink edge where the surface turns away from the camera (no inverted hull).
// Base: one surface for every person in the three directions.
// Vertex colour (sRGB) times a painted texture page; flat shading from derivatives for the
// faceted directions, smooth normals for Retrato. PS1 dial and global snap respected.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

global uniform float bb_snap;
global uniform vec2 bb_res;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_s : source_color, filter_linear_mipmap, repeat_enable;
uniform bool smooth_tex = false;
uniform bool flat_shade = true;
uniform float roughness = 0.85;
uniform float specular = 0.25;
uniform float rim = 0.0;
uniform vec3 ink : source_color = vec3(0.07, 0.05, 0.05);

varying vec3 vcol;
varying float vtex;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	vcol = srgb_to_linear(COLOR.rgb);
	vtex = COLOR.a;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	if (flat_shade) {
		vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		if (dot(n, -VERTEX) < 0.0) {
			n = -n;
		}
		NORMAL = n;
	} else if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 t = smooth_tex ? texture(tex_s, UV) : texture(tex, UV);
	// Vertex alpha picks the source: 1 = the painted page, 0 = the vertex colour (skin, trims).
	ALBEDO = mix(vcol, t.rgb, vtex);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	float edge = 1.0 - abs(dot(NORMAL, normalize(-VERTEX)));
	ALBEDO = mix(ALBEDO, ink, step(0.80, edge));
	if (rim > 0.0) {
		float f = pow(1.0 - clamp(dot(NORMAL, normalize(-VERTEX)), 0.0, 1.0), 3.0);
		EMISSION = ALBEDO * f * rim;
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float band = nl > 0.35 ? 1.0 : (nl > 0.0 ? 0.55 : 0.0);
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR * ALBEDO / 3.14159;
}
