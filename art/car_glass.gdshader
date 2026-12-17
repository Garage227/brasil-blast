// Tinted car glass: the second pass over a car body whose car_paint material has glass_cut = 1.
// Same projection as car_paint (same textures, ranges and vertex snap), so only the texels with
// the glass id (alpha 0.5) draw here: a dark tint with the sky/ground reflection, stronger at
// grazing angles, over the seated people and the cabin lining behind it.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded;

global uniform float bb_snap;
global uniform vec2 bb_res;
#include "res://render/bb_sample.gdshaderinc"

uniform sampler2D side_tex : source_color, filter_linear;
uniform sampler2D side_r_tex : source_color, filter_linear;
uniform sampler2D top_tex : source_color, filter_linear;
uniform sampler2D front_tex : source_color, filter_linear;
uniform sampler2D back_tex : source_color, filter_linear;
uniform vec2 z_range = vec2(-2.3, 2.6);
uniform vec2 y_range = vec2(0.0, 1.5);
uniform float half_w = 0.95;
uniform float burnt = 0.0;
uniform float wear = 0.0;
uniform float wear_seed = 0.0;
uniform float vpage = 0.0;        // see car_paint: the face's page from COLOR.r (Blender bodies)
uniform float tint = 0.84;        // base opacity head-on (2026-12-06: 0.62 read as no glass at all; the bible's glass is a blue pane)
global uniform vec3 bb_sky;
global uniform vec3 bb_horizon;
global uniform vec3 bb_ground;

// Window outlines from distance fields (car-surface pass 2, 2026-12-07): + inside the glass, in m.
uniform sampler2D top_sdf : filter_linear;
uniform sampler2D side_sdf : filter_linear;
uniform vec2 use_sdf = vec2(0.0);        // x: top page has one, y: side pages have one
const float SDF_RANGE = 0.3;
const vec3 GLASS_COL = vec3(0.20, 0.27, 0.33);

vec4 window_edge(vec4 t, sampler2D sdf, vec2 uv, float seal_w, vec3 seal_col, float seal_id) {
	float d = (texture(sdf, uv).r - 0.5) * 2.0 * SDF_RANGE;
	if (d > 0.0) {
		return (t.a > 0.37 && t.a <= 0.62) ? t : vec4(GLASS_COL, 0.5);
	}
	if (d > -seal_w) {
		return vec4(seal_col, seal_id);
	}
	return (t.a > 0.37 && t.a <= 0.62) ? vec4(seal_col, seal_id) : t;
}

// Car-surface pass 2 (2026-12-07, Daniel: "make it look good", no stair-stepped or stretched
// texels at 3440x1440). Smooth-snap sampling: the painted page keeps its flat colours, but each
// pixel takes whichever of the four surrounding texels is nearest to the bilinear blend, so the
// border between two colours follows a smooth contour through the texel grid instead of a
// staircase. The id in alpha comes from the same texel, so materials never blend.
vec4 paint_tex(sampler2D s, vec2 uv) {
	ivec2 sz = textureSize(s, 0);
	vec2 p = uv * vec2(sz) - 0.5;
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	ivec2 hi = sz - 1;
	vec4 c00 = texelFetch(s, clamp(i, ivec2(0), hi), 0);
	vec4 c10 = texelFetch(s, clamp(i + ivec2(1, 0), ivec2(0), hi), 0);
	vec4 c01 = texelFetch(s, clamp(i + ivec2(0, 1), ivec2(0), hi), 0);
	vec4 c11 = texelFetch(s, clamp(i + ivec2(1, 1), ivec2(0), hi), 0);
	vec4 b = mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
	vec4 w = vec4(1.0, 1.0, 1.0, 4.0);
	vec4 best = c00;
	float bd = dot((c00 - b) * (c00 - b), w);
	float d = dot((c10 - b) * (c10 - b), w);
	if (d < bd) { bd = d; best = c10; }
	d = dot((c01 - b) * (c01 - b), w);
	if (d < bd) { bd = d; best = c01; }
	d = dot((c11 - b) * (c11 - b), w);
	if (d < bd) { bd = d; best = c11; }
	return best;
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3) + wear_seed);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Glass damage (2026-12-07, Daniel: cracks and impact points, never blotchy patches, no shattered
// glass for now). Sparse impact points on a 0.35 m grid; each is a small white bruise with thin
// radial cracks and one broken ring, drawn as anti-aliased lines in the pane's own plane.
float vnoise_free(vec3 p) {   // cheap stand-in for the body's hit patches
	return hash3(floor(p * 1.6 + 11.0));
}

float glass_cracks(vec3 p, vec3 an, float amount) {
	vec2 q = (an.y > 0.62 || (an.y > 0.42 && an.z > an.x * 1.3)) ? p.xz : (an.z > an.x * 1.3 ? p.xy : p.zy);
	float k = 0.0;
	float aw = length(fwidth(q)) + 1e-4;   // outside the loop: derivatives inside skipped branches drew square boxes
	vec2 cell = floor(q / 0.35);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			float h = hash3(vec3(c, 3.7));
			if (h > amount * 0.22) { continue; }
			vec2 ctr = (c + 0.2 + 0.6 * vec2(hash3(vec3(c, 1.1)), hash3(vec3(c, 2.3)))) * 0.35;
			vec2 d = q - ctr;
			float r = length(d);
			float big = 0.09 + 0.13 * hash3(vec3(c, 5.9));
			if (r > big) { continue; }
			float n = 6.0 + floor(hash3(vec3(c, 8.1)) * 4.0);
			float a = atan(d.y, d.x) + hash3(vec3(c, 4.4)) * 6.283;
			float wob = 0.18 * sin(r * 70.0 + a * 3.0);
			float ray = abs(fract((a + wob * 0.2) * n / 6.283) - 0.5) * 6.283 / n * r;   // distance to the nearest ray
			float len = big * (0.30 + 0.70 * hash3(vec3(c, floor((a * n) / 6.283) + 9.0)));
			float line = (1.0 - smoothstep(0.0007, 0.0007 + aw * 1.2, ray)) * (1.0 - smoothstep(len * 0.85, len, r));
			float rr = big * 0.42 * (1.0 + 0.12 * sin(a * 5.0));
			float ring = (1.0 - smoothstep(0.0010, 0.0010 + aw * 1.5, abs(r - rr))) * step(0.35, fract(a * 1.3));
			float core = 1.0 - smoothstep(0.010, 0.010 + aw, r);
			k = max(k, max(max(line, ring * 0.35), core));   // the ring is a faint second fracture, not a snowflake
		}
	}
	return k;
}

varying vec3 opos;
varying float opage;
varying float opillar;
varying vec3 ocam;
varying vec3 onrm;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	opage = COLOR.r;
	opillar = COLOR.g;
	ocam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	vec3 on = FRONT_FACING ? onrm : -onrm;
	vec3 an = abs(on);
	if (vpage > 0.5) {
		on = normalize(onrm);
		// One pane between the eye and the cabin: the far side's panes, seen from inside the
		// shell, double-tinted in a sawtooth over the dense smooth greenhouse.
		if (dot(on, ocam - opos) < 0.0) {
			discard;
		}
		an = opage < 0.1 ? vec3(1.0, 0.0, 0.0) : (opage < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
	}
	float u_z = (opos.z - z_range.x) / (z_range.y - z_range.x);
	float v_y = 1.0 - (opos.y - y_range.x) / (y_range.y - y_range.x);
	vec4 t;
	// Sloped deck and nose facets (an.y 0.42+ facing fore/aft) read from the top page too, so
	// stripes run over the boot lid edge instead of breaking onto the plain back page (2026-12-07).
	if ((an.y > 0.62 && an.y >= an.z) || (an.y > 0.42 && an.z > an.x * 1.3)) {
		t = paint_tex(top_tex, vec2(u_z, 0.5 + opos.x / (2.0 * half_w)));
		if (use_sdf.x > 0.5) { t = window_edge(t, top_sdf, vec2(u_z, 0.5 + opos.x / (2.0 * half_w)), 0.024, vec3(0.04), 1.0); }
	} else if (an.z > an.x * 1.3) {
		float u_x = 0.5 + opos.x / (2.0 * half_w);
		t = on.z < 0.0 ? paint_tex(front_tex, vec2(1.0 - u_x, v_y)) : paint_tex(back_tex, vec2(u_x, v_y));
	} else {
		t = on.x > 0.0 ? paint_tex(side_r_tex, vec2(u_z, v_y)) : paint_tex(side_tex, vec2(u_z, v_y));
		if (use_sdf.y > 0.5) { t = window_edge(t, side_sdf, vec2(u_z, v_y), 0.016, vec3(0.80, 0.80, 0.77), 0.75); }
	}
	if (t.a <= 0.37 || t.a > 0.62 || burnt > 0.5 || (vpage > 0.5 && opillar > 0.5)) {
		discard;
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-wv, wn);
	vec3 env = r.y > 0.0 ? mix(bb_horizon, bb_sky, smoothstep(0.0, 0.5, r.y)) : mix(bb_horizon * 0.6, bb_ground, smoothstep(0.0, 0.12, -r.y));
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 base = t.rgb * 0.75;
	ALBEDO = mix(base, env * 0.85, 0.30 + 0.5 * fr);
	float ck = 0.0;
	if (wear > 0.25) {
		float patch = vnoise_free(opos);
		ck = glass_cracks(opos, an, smoothstep(0.25, 0.9, wear) * (0.4 + patch));
		ALBEDO = mix(ALBEDO, vec3(0.86, 0.89, 0.90), ck);
	}
	ALPHA = clamp(tint + 0.3 * fr + ck * 0.5, 0.0, 0.97);
}
