// LOOK-DEV (characters, 2026-12-06): one surface for every person in the three directions.
// Vertex colour (sRGB) times a painted texture page; flat shading from derivatives for the
// faceted directions, smooth normals for Retrato. PS1 dial and global snap respected.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

global uniform float bb_snap;
global uniform vec2 bb_res;

uniform sampler2D tex : filter_nearest, repeat_enable;
uniform sampler2D tex_s : filter_linear_mipmap, repeat_enable;
uniform bool smooth_tex = false;
uniform bool flat_shade = true;
uniform float roughness = 0.85;
uniform float specular = 0.25;
uniform float rim = 0.0;
// Car match (2026-12-06): the same light model as the approved car look (hybrid v3).
global uniform vec3 bb_sky;
global uniform vec3 bb_horizon;
uniform float painted = 0.0;     // light painted in: lit tops, darker legs, part self-lit
uniform float glint = 0.0;       // hard materials only (gold, chrome, gun metal, lenses, vinyl)
uniform vec3 sun_dir = vec3(0.0);   // per-material override; production uses the bb_sun_dir global
global uniform vec3 bb_sun_dir;

varying vec3 vcol;
varying float vtex;

// The compatibility renderer (cloud look-dev renders) shades in sRGB space, Forward+ (the game
// on the PC) in linear: decode colours only where the renderer expects linear, so the
// authored skin and cloth colours show the same in both and pages match vertex colours.
vec3 srgb_to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
#endif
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
	// Decoded by hand, like the vertex colour, so a page and a vertex of the same skin match
	// in every renderer (the compatibility renderer skipped the hint and faces came out lighter).
	ALBEDO = mix(vcol, srgb_to_linear(t.rgb), vtex);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	if (painted > 0.0) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 pc = min(ALBEDO, vec3(0.84));   // paper white blows out under the painted light; keep cloth a shade under
		pc *= 1.0 + 0.15 * smoothstep(0.5, 0.9, wn.y);                  // lit tops (shoulders, hats, hair)
		pc *= mix(0.82, 1.0, smoothstep(-0.6, 0.0, wn.y));              // undersides darker, like the car sills
		float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.3, 1.0);   // people keep a floor so faces read at night
		ALBEDO = pc * (1.0 - 0.45 * painted);
		EMISSION += pc * 0.45 * painted * amb;
		ROUGHNESS = max(ROUGHNESS, 0.7);
		SPECULAR = min(SPECULAR, 0.25);
	}
	if (glint > 0.0) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 r = reflect(-wv, wn);
		float gf = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
		float band = smoothstep(0.08, 0.0, abs(r.y - 0.03));
		EMISSION += ALBEDO * band * (0.3 + gf) * 1.2 * glint;
		vec3 sdir = dot(sun_dir, sun_dir) > 0.0 ? sun_dir : bb_sun_dir;
		if (dot(sdir, sdir) > 0.0) {
			float g = smoothstep(0.80, 0.97, max(dot(r, normalize(sdir)), 0.0));
			SPECULAR = mix(SPECULAR, 1.0, g * glint);
			ROUGHNESS = mix(ROUGHNESS, 0.35, g * glint);
			METALLIC = 0.85 * g * glint;
		}
	}
	if (rim > 0.0) {
		float f = pow(1.0 - clamp(dot(NORMAL, normalize(-VERTEX)), 0.0, 1.0), 3.0);
		EMISSION = ALBEDO * f * rim;
	}
}
