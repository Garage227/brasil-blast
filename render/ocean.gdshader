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
shader_type spatial;
render_mode cull_disabled, specular_disabled, fog_disabled;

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

	// ---- normal: a few long swells plus wind ripple, ripple fading with distance (no shimmer).
	vec2 q = wpos.xz;
	float fade = 1.0 - smoothstep(60.0, 420.0, d);
	vec2 g = vec2(0.0);
	g += vec2(0.020, 0.071) * cos(dot(q, vec2(0.020, 0.071)) + t * 0.90) * 0.50;
	g += vec2(-0.043, 0.052) * cos(dot(q, vec2(-0.043, 0.052)) + t * 1.30) * 0.30;
	g += vec2(0.090, 0.031) * cos(dot(q, vec2(0.090, 0.031)) + t * 1.90) * 0.20;
	g *= swell * 2.0 * mix(1.0, 0.35, smoothstep(300.0, 1500.0, d));
	g += vec2(cos(q.x * 0.61 + q.y * 0.23 + t * 2.3), cos(q.y * 0.53 - q.x * 0.19 + t * 1.9)) * 0.045 * fade;
	g += vec2(cos(q.x * 1.70 - q.y * 0.90 + t * 3.1), cos(q.y * 1.45 + q.x * 0.70 + t * 2.7)) * 0.025 * fade * fade;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));

	// ---- body colour: turbid inshore, blue-green over the bar, deep blue offshore.
	float k1 = smoothstep(0.0, break_out * 1.3, out_m);
	float k2 = smoothstep(break_out, shallow_m * 2.5, out_m);
	vec3 water = mix(mix(shallow, mid, k1), deep, k2);
	// Patchy colour (sand bars, cloud shadow) breaks the flat fill.
	water *= 0.92 + 0.16 * noise(q * 0.012 + vec2(t * 0.004, 0.0));

	// ---- sky mirrored: horizon colour at grazing angles, sky above; a Schlick fresnel.
	vec3 r = reflect(-v, n);
	vec3 sky = mix(bb_horizon, bb_sky, smoothstep(0.0, 0.35, r.y));
	float cosv = clamp(dot(n, v), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - cosv, 5.0);
	vec3 c = mix(water, sky, clamp(fres, 0.0, 0.85));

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
	// Lit share split: albedo takes the sun on the swell, emission keeps the colour in shade.
	ALBEDO = c * (1.0 - hz) * 0.55;
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ROUGHNESS = 1.0;
	float amb = clamp(dot(bb_sky, vec3(0.33)), 0.05, 1.0);
	vec3 em = c * (1.0 - hz) * 0.42 * mix(0.35, 1.0, amb);
	// Sun path: broken glints, capped so the water never outshines the chrome.
	if (length(bb_sun_dir) > 0.5) {
		float s = max(dot(r, normalize(bb_sun_dir)), 0.0);
		float spark = pow(s, 400.0) * 0.55 * step(0.45, noise(q * 1.3 + t * 0.6)) + pow(s, 40.0) * 0.12;
		em += min(bb_horizon * 1.1, vec3(0.9)) * spark * glitter * (1.0 - foam) * (1.0 - hz * 0.6);
	}
	// Night: street light on the water near the shore, stretched into streaks by the ripple.
	float streak = 0.5 + 0.5 * sin(q.x * 0.9 + t * 1.4) * cos(q.y * 0.7 - t * 1.1);
	em += bb_lamp_tint * bb_lamp_glow * 0.035 * (1.0 - smoothstep(0.0, 140.0, out_m)) * streak * fres * 4.0;
	em += bb_horizon * hz * 0.70;
	EMISSION = min(em, vec3(0.95));
}
