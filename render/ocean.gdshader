// Rio water, rebuilt 2026-12-09 (Daniel: "our beach and ocean is UGLY"; Rio reference doc
// enrichment 2, Env Art Bible §3 one palette per time of day, no bloom).
// One opaque surface built by world/ocean.gd. UV.x = metres out from the mean waterline
// (negative = up the sand, where only the swash reaches), UV.y = metres along the shore.
//
// Atlantic (surf 1): deep blue-green water, a turbid green-grey band inshore, three to four
// rows of white breakers rolling in, whitewater and lace foam behind them, the swash running up
// and sliding back over the wet sand, the sky mirrored at grazing angles and a broken sun path.
// Bay (surf ~0.1): greener, flat, a thin wash line. Every light term is capped below 1.0, so
// nothing here can bloom; the cars stay the shiniest thing on screen.
//
// Body rebuilt 2026-12-09 evening on Daniel's DeepCity water (E:\Dev\DeepCity,
// view3d/shaders/sea_surface.gdshader + waves.gdshaderinc): unshaded, it carries its own light.
// Gerstner-style crests shade the body (lighter on the crest, darker in the trough, foam on the
// tops), a fixed share of sky light lies on it, and the night darkens it toward a cool tint. No
// per-pixel mirror of the sky: the old ripple normals fed a reflection that read as a grey
// checkerboard up close at night (Daniel's screenshot, 2026-12-09 18:11 UTC).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

global uniform vec3 bb_sky;
global uniform vec3 bb_horizon;
global uniform vec3 bb_sun_dir;
global uniform float bb_lamp_glow;
global uniform vec3 bb_lamp_tint;

uniform vec3 shallow : source_color = vec3(0.17, 0.36, 0.33);   // turbid surf water (sand in suspension)
uniform vec3 mid : source_color = vec3(0.06, 0.27, 0.31);       // blue-green past the bar
uniform vec3 deep : source_color = vec3(0.03, 0.15, 0.24);      // open Atlantic
uniform vec3 foam_col : source_color = vec3(0.93, 0.94, 0.91);
uniform vec3 wet_sand : source_color = vec3(0.46, 0.39, 0.29);
uniform float shallow_m = 160.0;    // metres out to the deep colour
uniform float swell = 0.55;         // swell height in metres (vertex)
uniform float surf = 1.0;           // 0 calm bay, 1 open beach with breaker rows
uniform float glitter = 1.0;
uniform float break_out = 52.0;     // the outer bar: breakers start this far out
uniform float wavelength = 13.0;    // metres between breaker rows
uniform bool open_grid = false;     // Ocean.plane: open water, no shore to roll toward

varying vec3 wpos;
varying vec2 sh;                    // x metres out, y metres along

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// Lace: the net of foam left behind a broken wave (bright cell walls, dark holes).
float lace(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 7.7));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.10, d2 - d1);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 7.1) * 0.30 + noise(p * 5.1 + 3.3) * 0.15;
}

float swell_h(vec2 p, float t) {
	float h = sin(dot(p, vec2(0.020, 0.071)) + t * 0.90) * 0.50;
	h += sin(dot(p, vec2(-0.043, 0.052)) + t * 1.30) * 0.30;
	h += sin(dot(p, vec2(0.090, 0.031)) + t * 1.90) * 0.20;
	return h;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sh = UV;
	// Flat on the sand and in the surf (it meets the beach), the swell builds past the bar and
	// only ever rises above the base height, so a trough never dips under the ground plane.
	float k = smoothstep(break_out * 0.6, break_out * 1.6, UV.x) * swell;
	float h = (swell_h(wpos.xz, TIME) + 1.0) * 0.5 * k;
	VERTEX.y += h;
	wpos.y += h;
}

void fragment() {
	float t = TIME;
	float out_m = sh.x;
	float along = sh.y;
	vec3 cam = CAMERA_POSITION_WORLD;
	float d = length(cam - wpos);
	vec3 v = normalize(cam - wpos);

	// ---- swash: the last of each wave runs up the sand and slides back.
	float sw_ph = t * 0.42 + noise(vec2(along * 0.035, 3.0)) * 2.4;
	float run = (sin(sw_ph) * 0.5 + 0.5);
	run = run * run * (3.0 - 2.0 * run);
	float front = mix(1.2, -4.2, run * surf) + (noise(vec2(along * 0.22, t * 0.15)) - 0.5) * 1.6 * surf;
	if (surf < 0.3) {
		front = -0.6 + sin(t * 0.6 + along * 0.05) * 0.4;
	}
	if (out_m < front) {
		discard;          // dry of the swash: the wet-sand band of the beach strip shows through
	}

	// ---- waves (DeepCity): two long Gerstner trains rolling toward the shore plus one crossing
	// train, as a crest value in -1..1. Detail fades with distance, so far water never shimmers.
	vec2 q = wpos.xz;
	float fade = 1.0 - smoothstep(80.0, 700.0, d);
	float wl = mix(7.0, 11.0, clamp(swell, 0.0, 1.0));
	float kx = 6.2831853 / wl;
	float ws = 1.1;
	float cr = sin(kx * out_m + ws * t + 0.03 * along) + 0.45 * sin(2.3 * kx * out_m + 1.4 * ws * t - 0.05 * along + 1.7);
	cr += 0.35 * sin(dot(q, vec2(0.31, -0.22)) + t * 0.9);
	if (open_grid) {
		// Open water grid (the bay under the bridge): no shore to roll toward, use world axes.
		cr = sin(kx * q.y + ws * t + 0.03 * q.x) + 0.45 * sin(2.3 * kx * q.y + 1.4 * ws * t - 0.05 * q.x + 1.7) + 0.35 * sin(dot(q, vec2(0.31, -0.22)) + t * 0.9);
	}
	float crest = clamp(cr / 1.8, -1.0, 1.0) * fade;
	vec3 n = vec3(0.0, 1.0, 0.0);

	// ---- body colour: turbid inshore, blue-green over the bar, deep blue offshore.
	float k1 = smoothstep(0.0, break_out * 1.3, out_m);
	float k2 = smoothstep(break_out, shallow_m * 2.5, out_m);
	vec3 water = mix(mix(shallow, mid, k1), deep, k2);
	// Broad patches (sand bars, cloud shadow) so the open water is never one flat fill.
	water *= 0.90 + 0.18 * fbm(q * 0.006 + vec2(t * 0.003, 0.0));

	// ---- light it carries (DeepCity: a share of sky light on top, more at a grazing look).
	vec3 sky = mix(bb_horizon, bb_sky, 0.55);
	float graze = 1.0 - clamp(v.y, 0.0, 1.0);
	float fres = 0.05 + 0.40 * pow(graze, 4.0);
	vec3 c = mix(water, sky, fres);
	c = mix(c * 0.78, c * 1.16 + sky * 0.06, crest * 0.5 + 0.5);
	c = mix(c, foam_col, smoothstep(0.62, 0.95, crest) * 0.22 * (0.4 + 0.6 * swell));
	vec3 r = reflect(-v, n);

	// ---- breakers: rows rolling in toward the beach, each crest a white line with a broken
	// top, the whitewater spilling shoreward of it and lace foam decaying behind.
	float foam = 0.0;
	if (surf > 0.3) {
		float wob = (noise(vec2(along * 0.05, 1.7)) - 0.5) * 7.0 + (noise(vec2(along * 0.21, 4.1)) - 0.5) * 2.2;
		float x = out_m + wob;
		float ph = x / wavelength + t * 0.115;        // waves travel shoreward (x shrinking)
		float row = floor(ph);
		float fr = fract(ph);                          // 0 at a crest, rising seaward
		// Each row breaks in sections: the crest is solid where this hash says so.
		float sect = smoothstep(0.30, 0.55, noise(vec2(along * 0.045 + row * 3.7, row)));
		float zone = (1.0 - smoothstep(break_out * 0.75, break_out * 1.15, out_m)) * smoothstep(-1.0, 6.0, out_m);
		// fr runs 0 -> 1 seaward between two crests, so the front face of a wave (the side
		// facing the beach) is fr near 1 and its trail of foam is fr near 0, decaying seaward.
		// Broken sections: a solid band of whitewater on the face (~2 m), then a fuzzy trail of
		// foam patches and stretched lace. Unbroken sections: a thin lip and a dark steep face.
		float patchy = fbm(vec2(along * 0.18, out_m * 0.35 - t * 0.05));
		float lc = lace(vec2(along * 0.35, out_m * 1.1 + t * 0.05)) * smoothstep(0.35, 0.7, fbm(vec2(along * 0.09, out_m * 0.2)));
		float face = smoothstep(0.80 + 0.06 * patchy, 0.97, fr) + (1.0 - smoothstep(0.0, 0.03, fr));
		float trail = (1.0 - smoothstep(0.0, 0.45 + 0.25 * patchy, fr)) * smoothstep(0.30, 0.62, patchy + 0.35 * (1.0 - fr));
		float white = clamp(max(face, max(trail, lc * (1.0 - fr) * 0.8)), 0.0, 1.0);
		float lip = smoothstep(0.955, 0.99, fr) * 0.7;
		// Inside the bar, the broken waves leave a churn of foam patches over turbid water.
		float churn = (1.0 - smoothstep(4.0, break_out * 0.6, out_m)) * max(lc * 0.6, smoothstep(0.62, 0.8, patchy) * 0.5);
		foam = max(mix(lip, white, sect), churn) * zone;
		c *= 1.0 - 0.28 * smoothstep(0.62, 0.95, fr) * (1.0 - sect) * zone;
		// A few whitecaps far out where the wind catches the swell.
		float cap = smoothstep(0.74, 0.92, noise(q * 0.03 + vec2(t * 0.05, t * 0.02))) * smoothstep(0.6, 0.95, (swell_h(q, t) + 1.0) * 0.5);
		foam = max(foam, cap * 0.55 * smoothstep(break_out * 1.4, break_out * 2.5, out_m) * (1.0 - smoothstep(300.0, 1400.0, d)));
	}
	// The swash front: a bright foam rim and thin water over wet sand behind it.
	float rim_w = mix(0.35, 0.9, surf);
	float rim = 1.0 - smoothstep(0.0, rim_w, out_m - front);
	float thin = 1.0 - smoothstep(0.0, mix(1.5, 7.0, surf), out_m - front);
	vec3 sheet = mix(wet_sand * 0.85, sky * 0.9, 0.25 + 0.5 * fres);
	c = mix(c, sheet, thin * 0.85);
	float sheet_lace = lace(vec2(along * 0.45, out_m * 1.4 - t * 0.1)) * smoothstep(0.35, 0.65, fbm(vec2(along * 0.15, out_m * 0.3))) * thin * surf;
	foam = max(foam, max(rim, sheet_lace * 0.7));
	c = mix(c, foam_col, clamp(foam, 0.0, 1.0) * mix(0.85, 1.0, fade));

	// ---- aerial haze toward the horizon colour (scene fog is off here).
	float hz = 1.0 - exp(-max(d - 150.0, 0.0) * 0.00042);
	// Time of day: full colour by day, a cool dark tint at night (DeepCity's night mix).
	float lum = dot(bb_sky, vec3(0.333));
	float day = smoothstep(0.05, 0.30, lum);
	vec3 lit = c * mix(vec3(0.30, 0.36, 0.48), vec3(1.0), day);
	// Sun path: a soft broad band lit on the crests, capped, never a sparkle field.
	if (length(bb_sun_dir) > 0.5) {
		float s = max(dot(r, normalize(bb_sun_dir)), 0.0);
		float path = pow(s, 24.0) * (0.35 + 0.65 * smoothstep(0.1, 0.8, crest));
		lit += min(bb_horizon, vec3(0.9)) * path * 0.22 * glitter * day * (1.0 - foam) * (1.0 - hz * 0.6);
	}
	// Night: street light on the water near the shore, broken by the crests.
	float near_shore = 1.0 - smoothstep(0.0, 160.0, out_m);
	lit += bb_lamp_tint * bb_lamp_glow * 0.06 * near_shore * (0.5 + 0.5 * smoothstep(-0.2, 0.9, crest)) * (1.0 - day);
	lit = mix(lit, bb_horizon * mix(0.55, 1.0, day), hz * 0.85);
	ALBEDO = min(lit, vec3(0.95));
}
