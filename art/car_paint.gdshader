// LOOK-DEV SAMPLE: painted car body. Three small hand-painted textures (side, top, front/back)
// are projected in the car's own space, nearest-filtered like a late-90s texture page. The
// texture alpha carries a material id: 1.0 paint, 0.75 chrome, 0.5 glass, 0.25 lamp (glows).
// Smooth (Gouraud-style) normals; chrome and glass fake a sky/ground reflection.
shader_type spatial;
render_mode cull_disabled;   // winding-agnostic: Godot flips NORMAL on back faces

global uniform float bb_snap;
global uniform vec2 bb_res;
#include "res://render/bb_sample.gdshaderinc"

uniform sampler2D side_tex : source_color, filter_linear;
uniform sampler2D side_r_tex : source_color, filter_linear;   // right flank: same paint, lettering reads correctly
uniform sampler2D top_tex : source_color, filter_linear;
uniform sampler2D front_tex : source_color, filter_linear;
uniform sampler2D back_tex : source_color, filter_linear;
uniform vec2 z_range = vec2(-2.3, 2.6);   // nose .. tail
uniform vec2 y_range = vec2(0.0, 1.5);    // ground .. roof
uniform float half_w = 0.95;
global uniform vec3 bb_sky;       // env reflection colours and lamp glow follow the time of day
global uniform vec3 bb_horizon;
global uniform vec3 bb_ground;
global uniform float bb_lamp_glow;
uniform float dust = 0.0;        // street dust on traffic (2026-12-09, O Agente Secreto rule "os carros nao poderiam estar brilhando"): duller, dusty low; the hero stays shiny
uniform float wear = 0.0;        // 0 fresh .. 1 wrecked: scrapes, soot, bullet holes, cracked glass
uniform float wear_seed = 0.0;
uniform float glass_cut = 0.0;   // 1 = glass is cut out here and drawn by the tinted car_glass pass; inside faces get the cabin lining
uniform float burnt = 0.0;       // 1 = burnt-out wreck: soot black, glass gone, lamps dead
// LOOK-DEV (car final look, 2026-12-06): all 0 = the production look.
uniform float look_flat = 0.0;   // 1 = faceted: one normal per triangle
uniform float vpage = 0.0;       // 1 = the mesh names each face's page in COLOR.r (Blender bodies, 2026-12-17): 0 side, 0.5 top, 1 end
uniform vec3 pillar_col : source_color = vec3(0.5);   // vpage bodies: faces flagged in COLOR.g (the A-pillar strip) are always this paint
uniform float clearcoat = 0.0;   // fresnel sky reflection on paint
uniform float ao_low = 0.0;      // darken the sills, arches and underside
uniform float painted = 0.0;
uniform float matte = 0.0;       // 1 = no gloss at all (flat 1997 paint)
uniform float sharp_env = 0.0;
uniform vec3 sun_dir = vec3(0.0);  // per-material override; production uses the bb_sun_dir global
global uniform vec3 bb_sun_dir;     // world direction toward the sun, set by Atmosphere.apply (zero at night)
uniform float vcol = 0.0;         // 1 = Blender-built car (hero Opala, 2026-12-18): COLOR.rgb is the colour (linear), COLOR.a the material id; 0.1 = matte trim (interior, bay, tyres)
uniform float metal_flake = 0.0; // metallic paint (2026-12-18 look-dev, copper Opala): flop, paint-tinted sheen, fine flake
uniform float glint = 0.0;       // hybrid: a sun highlight plus only the thin horizon line in the paint   // 1 = showroom reflection: hard horizon line and a bright band     // 90s painted light: top lighter, belt highlight streak, part self-lit

// Colour may be filtered, but the alpha is a material id and must come from one texel.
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

// Smooth value noise (wreck pass 2026-12-06): soft painted shapes for soot, blisters and grime,
// instead of the hard hash cells that read as a grey/orange checker.
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

// Glass damage (2026-12-07, Daniel: cracks and impact points, never blotchy patches, no shattered
// glass for now). Sparse impact points on a 0.35 m grid; each is a small white bruise with thin
// radial cracks and one broken ring, drawn as anti-aliased lines in the pane's own plane.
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
varying vec3 onrm;
varying float opage;
varying float opillar;
varying float oshut;
varying vec3 ocam;
varying vec4 ocol;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	opage = COLOR.r;
	opillar = COLOR.g;
	oshut = COLOR.b;
	ocol = COLOR;
	ocam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 grid = max(bb_res * 0.5 / max(bb_snap, 1.0), vec2(1.0));
	vec4 snapped = clip;
	snapped.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = mix(clip, snapped, step(0.5, bb_snap));
}

void fragment() {
	vec3 on = FRONT_FACING ? onrm : -onrm;
	// Pick the page by the triangle's own facing, not the interpolated normal: on smooth bodies
	// (Blender look-dev 2026-12-17) the vertex normals blend across the tumblehome and the page
	// flipped top/side triangle by triangle, a sawtooth over the glass.
	// Blender bodies say which page each face reads (vpage): on smooth, dense shells the normal
	// test flipped top/side triangle by triangle round the roof edge, a sawtooth of glass holes.
	vec3 pn = on;
	vec3 an = abs(pn);
	if (vpage > 0.5) {
		if (opage < 0.1) {
			an = vec3(1.0, 0.0, 0.0);
		} else if (opage < 0.9) {
			an = vec3(0.0, 1.0, 0.0);
		} else {
			an = vec3(0.0, 0.0, 1.0);
		}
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
		t = pn.z < 0.0 ? paint_tex(front_tex, vec2(1.0 - u_x, v_y)) : paint_tex(back_tex, vec2(u_x, v_y));
	} else {
		t = pn.x > 0.0 ? paint_tex(side_r_tex, vec2(u_z, v_y)) : paint_tex(side_tex, vec2(u_z, v_y));
		if (use_sdf.y > 0.5) { t = window_edge(t, side_sdf, vec2(u_z, v_y), 0.016, vec3(0.80, 0.80, 0.77), 0.75); }
	}
	if (vpage > 0.5 && opillar > 0.5) { t = vec4(pillar_col, 1.0); }
	if (vpage > 0.5 && oshut > 0.5) { t.rgb *= 0.10; }   // shut-line groove faces
	if (vcol > 0.5) { t = ocol; }
	float id = t.a;
	float hy0 = clamp((opos.y - y_range.x) / (y_range.y - y_range.x), 0.0, 1.0);
	vec3 burn_glow = vec3(0.0);
	if (wear > 0.0) {
		// Wear, pass 3 (2026-12-07, Daniel: "never blotchy patches", damage to the car bible with
		// crisp shapes). No stains. Damage is drawn as hard-edged shapes with anti-aliased edges:
		//  - chipped paint: irregular flakes with a pale primer rim and bare steel inside, gathered
		//    where the car was hit, on the sills and toward the bumpers;
		//  - scrapes: long horizontal rubs on the flanks at bumper and door-crease height, bare
		//    steel brushed along the car with torn paint edges;
		//  - bullet holes: round, dark core, bright steel lip;
		//  - glass: cracks and impact points (glass_cracks), never patches.
		float patch = vnoise(opos * 1.6 + 11.0);
		float hit = smoothstep(1.0 - wear * 0.95, 1.0 - wear * 0.45, patch) * wear * smoothstep(0.3, 0.7, vnoise(opos * 4.5 + 2.0));
		vec3 cell = floor(opos * 26.0);
		float h2 = hash3(cell + 7.0);
		float low = clamp(1.0 - hy0 * 1.6, 0.0, 1.0);
		float uz = clamp((opos.z - z_range.x) / (z_range.y - z_range.x), 0.0, 1.0);
		float ends = smoothstep(0.22, 0.04, min(uz, 1.0 - uz));
		if (id > 0.88) {
			t.rgb *= 1.0 - 0.06 * wear;
			// Chipped paint.
			float expo = clamp(hit * 1.6 + wear * (low * 0.55 + ends * 0.45), 0.0, 1.0);
			float f = vnoise(opos * 13.0 + 3.0) * 0.65 + vnoise(opos * 37.0 + 8.0) * 0.35;
			float th = 0.83 - expo * 0.10;
			float fw = fwidth(f) + 1e-4;
			// No chips on the nose and tail faces: they hold the plates, grilles and lamps.
			float endface = (an.z > an.x * 1.3 && !(an.y > 0.42)) ? 0.0 : 1.0;
			float flake = smoothstep(th - fw, th + fw, f) * step(0.05, expo) * endface;
			float bare = smoothstep(th + 0.035 - fw, th + 0.035 + fw, f) * flake;
			t.rgb = mix(t.rgb, vec3(0.62, 0.59, 0.53), flake);              // primer rim
			t.rgb = mix(t.rgb, vec3(0.33, 0.29, 0.25), bare);               // bare steel, warm (cold grey read as blue sky)
			if (bare > 0.5) { id = 0.75; }                                    // steel catches light like chrome
			// Scrapes along the flanks.
			if (an.x > 0.5) {
				for (int k = 0; k < 2; k++) {
					float yc = (k == 0 ? 0.42 : 0.66) + (hash3(vec3(float(k), 1.0, 2.0)) - 0.5) * 0.08;
					float hw = 0.012 + 0.02 * vnoise(vec3(opos.z * 2.2, float(k) * 5.0, 1.0));
					float dy = abs(opos.y - yc - 0.015 * sin(opos.z * 3.1 + float(k)));
					float run = vnoise(vec3(opos.z * 1.3, float(k) * 7.0, on.x * 3.0));
					float on_run = step(0.78 - wear * 0.28, run + hit * 0.3) * step(0.15, wear);
					float aw = fwidth(dy) + 1e-4;
					float band = (1.0 - smoothstep(hw - aw, hw + aw, dy)) * on_run;
					float torn = (1.0 - smoothstep(hw + 0.006 - aw, hw + 0.006 + aw, dy)) * on_run;
					float brush = 0.85 + 0.15 * sin(opos.y * 900.0);
					t.rgb = mix(t.rgb, t.rgb * 0.45, torn - band);                // torn paint lip
					t.rgb = mix(t.rgb, vec3(0.50, 0.50, 0.49) * brush, band);
					if (band > 0.5) { id = 0.75; }
				}
			}
		} else if (id > 0.37 && id <= 0.62) {
			float ck = glass_cracks(opos, an, smoothstep(0.25, 0.9, wear) * (0.4 + hit));
			t.rgb = mix(t.rgb, vec3(0.86, 0.89, 0.90), ck);
		}
		// Bullet holes: round, dark core, bright steel lip.
		vec3 cf = fract(opos * 26.0) - 0.5;
		float br = length(cf);
		float baw = fwidth(br) + 1e-4;
		if (h2 > 1.0 - hit * 0.04 && id > 0.62) {
			float lip = 1.0 - smoothstep(0.30 - baw, 0.30 + baw, br);
			float hole = 1.0 - smoothstep(0.20 - baw, 0.20 + baw, br);
			t.rgb = mix(t.rgb, vec3(0.72, 0.72, 0.70), lip);
			t.rgb = mix(t.rgb, vec3(0.02), hole);
			if (lip > 0.5) { id = 1.0; }
		}
	}
	if (burnt > 0.0) {
		// Burnt-out wreck (2026-12-06, replaces the char/rust checker). The fire starts in the
		// engine bay and spreads back over a few seconds (CarArt.burn ramps `burnt` 0..1). Paint
		// it has reached goes dark and brown but the car's colour still reads low on the flanks;
		// char climbs from the bonnet and the roof; blistered paint shows bare steel in soft
		// patches; a thin ember line glows along the burning edge while it spreads.
		float uz = clamp((opos.z - z_range.x) / (z_range.y - z_range.x), 0.0, 1.0);
		float n1 = vnoise(opos * 2.3);
		float n2 = vnoise(opos * 5.5 + 9.0);
		float front = burnt * 1.45 - uz * 1.1 + (n1 - 0.5) * 0.35;
		float k = smoothstep(0.0, 0.18, front);
		float lum = dot(t.rgb, vec3(0.3, 0.59, 0.11));
		vec3 scorched = mix(t.rgb, vec3(lum), 0.35) * vec3(0.64, 0.56, 0.48);
		float charm = smoothstep(0.58, 0.61, n1 * 0.55 + hy0 * 0.45 + (1.0 - uz) * 0.3 + burnt * 0.1);
		vec3 col = mix(scorched, vec3(0.045, 0.040, 0.037), charm);
		float rim = smoothstep(0.06, 0.0, abs(n1 * 0.55 + hy0 * 0.45 + (1.0 - uz) * 0.3 + burnt * 0.1 - 0.55));
		col = mix(col, vec3(0.16, 0.10, 0.06), rim * 0.7 * (1.0 - charm));   // heat-browned edge of the char
		float bl = smoothstep(0.66, 0.68, n2) * (1.0 - charm);
		col = mix(col, vec3(0.19, 0.17, 0.16), bl * 0.85);                     // blistered to bare steel
		if (id <= 0.88) { col = vec3(0.03, 0.028, 0.026); }                    // glass and lamps gone
		t.rgb = mix(t.rgb, col, k);
		id = mix(id, 1.0, k);
		float ember = smoothstep(0.035, 0.0, abs(front - 0.05)) * (1.0 - smoothstep(0.92, 1.0, burnt));
		burn_glow = vec3(1.0, 0.38, 0.07) * ember * (0.6 + 0.4 * n2);
	}
	vec3 nrm = NORMAL;
	vec3 sn = NORMAL;   // smooth normal, kept for reflections that glide across the facets
	if (look_flat > 0.5) {
		nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = nrm;
	}
	float hy = (opos.y - y_range.x) / (y_range.y - y_range.x);
	if (ao_low > 0.0 && id > 0.37) {
		float ao = mix(0.45, 1.0, smoothstep(0.02, 0.38, hy));
		if (on.y < -0.3) { ao *= 0.4; }
		t.rgb *= mix(1.0, ao, ao_low);
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-wv, wn);
	vec3 env = r.y > 0.0 ? mix(bb_horizon, bb_sky, smoothstep(0.0, 0.5, r.y)) : mix(bb_horizon * 0.6, bb_ground, smoothstep(0.0, 0.12, -r.y));
	ALBEDO = t.rgb;
	ROUGHNESS = 0.42;
	SPECULAR = 0.5;
	if (id > 0.88) {
		if (matte > 0.0) {
			ROUGHNESS = 1.0;
			SPECULAR = 0.0;
		}
		if (clearcoat > 0.0) {
			float fr = pow(1.0 - clamp(dot(nrm, VIEW), 0.0, 1.0), 4.0);
			vec3 cenv = env;
			if (sharp_env > 0.0) {
				cenv = r.y > 0.0 ? bb_sky * 1.1 : bb_ground * 0.35;
				cenv += bb_horizon * 1.6 * smoothstep(0.07, 0.0, abs(r.y - 0.03));
			}
			float k = clamp(fr * clearcoat, 0.0, 0.5);
			float lum = dot(cenv, vec3(0.3, 0.59, 0.11));
			cenv = mix(vec3(lum), cenv, 0.45);
			ALBEDO = t.rgb * (1.0 - 0.3 * k);
			EMISSION += cenv * k * 0.5;
			ROUGHNESS = mix(0.42, 0.16, clearcoat);
			SPECULAR = mix(0.5, 0.9, clearcoat);
		}
		if (painted > 0.0) {
			vec3 pc = t.rgb;
			pc *= 1.0 + 0.22 * smoothstep(0.5, 0.9, on.y);                   // lit tops
			pc *= mix(0.55, 1.0, smoothstep(0.05, 0.45, hy));                  // dark sills
			pc *= mix(1.0, 0.18, smoothstep(-0.4, -0.8, on.y));                // undersides and wheelhouse ceilings: dark
			// Belt highlight (2026-12-07: a wide whitish band read as a harsh glow on the flank):
			// a thin, crisp, paint-tinted line, anti-aliased.
			float bd = abs(hy - 0.52);
			float bw = fwidth(hy) + 1e-4;
			float streak = (1.0 - smoothstep(0.008 - bw, 0.008 + bw, bd)) * step(0.5, abs(on.x));
			pc = mix(pc, pc * 1.35 + vec3(0.06), streak * 0.8 * (1.0 - burnt));
			ALBEDO = pc * (1.0 - 0.7 * painted);
			float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);   // dark at night
			EMISSION += pc * 0.7 * painted * amb;
			float gl = clamp(clearcoat * 1.5, 0.0, 1.0);
			ROUGHNESS = mix(0.7, 0.28, gl);
			SPECULAR = mix(0.25, 0.75, gl);
			if (glint > 0.0 && burnt < 0.5) {   // D's colour untouched; reflections live IN the paint
				vec3 sw = normalize((INV_VIEW_MATRIX * vec4(sn, 0.0)).xyz);
				vec3 sr = reflect(-wv, sw);                                        // smooth: glides across facets
				float gf = pow(1.0 - clamp(dot(sn, VIEW), 0.0, 1.0), 1.5);
				float band = smoothstep(0.045, 0.0, abs(sr.y - 0.03));           // horizon line (narrower 2026-12-07)
				EMISSION += pc * band * (0.2 + gf) * 0.4 * glint * amb;           // brightens the paint, keeps its dots/stripes
				float below = smoothstep(0.0, -0.3, sr.y) * (0.3 + gf);           // ground reflected under the line
				EMISSION *= 1.0 - 0.3 * below * glint;
				vec3 sdir = dot(sun_dir, sun_dir) > 0.0 ? sun_dir : bb_sun_dir;
				if (dot(sdir, sdir) > 0.0) {                                      // sun glint = real specular: shadowed, paint-tinted
					float g = smoothstep(0.82, 0.98, max(dot(sr, normalize(sdir)), 0.0));
					SPECULAR = mix(SPECULAR, 1.0, g * glint);
					ROUGHNESS = mix(ROUGHNESS, 0.4, g * glint);
					METALLIC = max(METALLIC, 0.9 * g * glint);
				}
				ALBEDO *= 1.0 - 0.15 * glint * smoothstep(0.6, 0.0, hy) * step(0.3, abs(on.x));
			}
		}
		if (metal_flake > 0.0 && burnt < 0.5) {
			// Metallic paint (2026-12-18 look-dev, copper Opala), on top of whichever paint look is
			// active: brighter face-on and darker at grazing angles (flop), a paint-tinted sky
			// sheen, a wide warm sun highlight, and flake grain that fades out before it can shimmer.
			float amb_m = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);
			float facing = clamp(dot(sn, VIEW), 0.0, 1.0);
			float flop = mix(1.0, mix(0.35, 1.55, pow(facing, 2.0)), metal_flake);
			vec2 fq = opos.xz * 140.0 + opos.y * 97.0;
			float faa = 1.0 - smoothstep(0.35, 1.0, length(fwidth(fq)));
			flop *= 1.0 + (vnoise(vec3(fq, opos.y * 140.0)) - 0.5) * 0.30 * faa * metal_flake;
			ALBEDO *= flop;
			EMISSION *= flop;
			float lumE = dot(env, vec3(0.3, 0.59, 0.11));
			EMISSION += t.rgb * flop * lumE * 0.35 * metal_flake * amb_m;
			METALLIC = max(METALLIC, 0.55 * metal_flake);
			ROUGHNESS = min(ROUGHNESS, 0.3);
			vec3 sdm = dot(sun_dir, sun_dir) > 0.0 ? sun_dir : bb_sun_dir;
			if (dot(sdm, sdm) > 0.0) {
				vec3 mr = reflect(-wv, normalize((INV_VIEW_MATRIX * vec4(sn, 0.0)).xyz));
				float gm = smoothstep(0.40, 0.97, max(dot(mr, normalize(sdm)), 0.0));
				vec3 hl = mix(t.rgb, vec3(1.0, 0.86, 0.62) * dot(t.rgb, vec3(0.3, 0.59, 0.11)) * 2.2, 0.4);
				EMISSION += hl * gm * gm * 1.1 * metal_flake * amb_m;
			}
		}
		if (dust > 0.0) {
			// A film of road dust, thickest on the sills and the lower doors, a little on the roof.
			vec3 dc = vec3(0.60, 0.55, 0.46);
			float dk = dust * mix(0.22, 0.65, 1.0 - smoothstep(0.08, 0.6, hy)) * (0.75 + 0.25 * vnoise(opos * 3.0 + 5.0));
			float amb2 = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);
			ALBEDO = mix(ALBEDO, dc * mix(1.0, 0.3, painted), dk);
			EMISSION = mix(EMISSION, dc * 0.7 * painted * amb2, dk);
			SPECULAR *= 1.0 - 0.75 * dust;
			METALLIC *= 1.0 - dust;
			ROUGHNESS = mix(ROUGHNESS, 0.9, 0.7 * dust);
		}
	}
	if (id > 0.62 && id < 0.88) {          // chrome: mostly reflection, a hint of its painted shade
		ALBEDO = t.rgb * 0.15;
		EMISSION = env * t.rgb * 0.95;
		ROUGHNESS = 0.25;
		SPECULAR = 1.0;
	} else if (id > 0.37 && id <= 0.62) {  // glass
		if (glass_cut > 0.5) {
			discard;
		}
		ALBEDO = t.rgb * 0.5;
		EMISSION = env * 0.22 * (0.5 + 0.5 * t.r);
		ROUGHNESS = 0.15;
		SPECULAR = 0.8;
	} else if (vcol > 0.5 && id < 0.15) {  // matte trim: vinyl, carpet, rubber, bare bay steel
		ALBEDO = t.rgb;
		EMISSION = vec3(0.0);
		ROUGHNESS = 0.85;
		SPECULAR = 0.2;
	} else if (id <= 0.37) {               // lamp lens
		EMISSION = t.rgb * (0.25 + bb_lamp_glow);
	}
	if (glass_cut > 0.5) {
		// Seen from inside the shell (through the glass): the cabin lining, dark vinyl and headliner.
		vec3 rad = vec3(opos.x / half_w, (opos.y - mix(y_range.x, y_range.y, 0.45)) / (y_range.y - y_range.x), (opos.z - mix(z_range.x, z_range.y, 0.5)) / (z_range.y - z_range.x));
		bool inside = vpage > 0.5 ? dot(on, ocam - opos) < 0.0 : dot(on, rad) < 0.0;
		if (inside) {
			float roofy = smoothstep(0.55, 0.8, hy);
			vec3 lin = mix(vec3(0.075, 0.062, 0.052), vec3(0.20, 0.18, 0.15), roofy);   // seats/doors .. headliner
			float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);
			// Mostly self-lit (2026-12-17): lit by the sun, the dense smooth roof's inside showed shadow
			// acne through the windscreen as a sawtooth.
			ALBEDO = lin * 0.12;
			EMISSION = lin * 0.75 * amb;
			ROUGHNESS = 0.9;
			SPECULAR = 0.1;
			METALLIC = 0.0;
		}
	}
	EMISSION += burn_glow * 0.9;
}
