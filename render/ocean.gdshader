// Rio water (cityscape pass 2026-12-08): the Atlantic off the beaches and the calmer bay.
// One opaque surface built by world/ocean.gd. UV.x = metres out from the shoreline, which
// drives colour (turquoise shallows to deep blue) and the surf bands that run up the beach.
// Swell is a vertex displacement from world position (so overlapping strips agree), shaded
// flat per facet like the rest of the world; the sky and the sun's glitter path come from the
// shared globals, so dusk paints an orange road across the water and night goes dark.
shader_type spatial;
render_mode cull_disabled, specular_disabled, fog_disabled;

global uniform vec3 bb_sky;
global uniform vec3 bb_horizon;
global uniform vec3 bb_sun_dir;
global uniform float bb_lamp_glow;

uniform vec3 shallow : source_color = vec3(0.16, 0.60, 0.62);
uniform vec3 deep : source_color = vec3(0.04, 0.22, 0.42);
uniform vec3 foam_col : source_color = vec3(0.96, 0.97, 0.94);
uniform float shallow_m = 180.0;    // metres from the shore to full deep colour
uniform float swell = 0.55;         // swell height in metres
uniform float surf = 1.0;           // 0 bay (a thin wash line), 1 open beach (breaking bands)
uniform float glitter = 1.0;

varying vec3 wpos;
varying float shore;

float wave(vec2 p, float t) {
	float h = sin(dot(p, vec2(0.020, 0.071)) + t * 0.90) * 0.50;
	h += sin(dot(p, vec2(-0.043, 0.052)) + t * 1.30) * 0.30;
	h += sin(dot(p, vec2(0.090, 0.031)) + t * 1.90) * 0.20;
	return h;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = UV.x;
	// No swell on the shoreline itself (it meets the sand), full swell 25 m out. The swell
	// only rises above the base height, so a trough never dips under the ground plane.
	float k = smoothstep(0.0, 25.0, UV.x) * swell;
	float h = (wave(wpos.xz, TIME) + 1.0) * 0.5 * k;
	VERTEX.y += h;
	wpos.y += h;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (n.y < 0.0) { n = -n; }
	// Fine ripples on top of the facets, from world position.
	vec2 q = wpos.xz;
	float t = TIME;
	vec2 rip = vec2(cos(q.x * 0.31 + q.y * 0.12 + t * 2.1), cos(q.y * 0.27 - q.x * 0.09 + t * 1.7)) * 0.05;
	n = normalize(n + vec3(rip.x, 0.0, rip.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	float d = length(CAMERA_POSITION_WORLD - wpos);
	float depth_k = smoothstep(0.0, shallow_m, shore);
	vec3 water = mix(shallow, deep, depth_k);
	// Far water takes the sky's colour (fresnel), so the horizon line meets the sky cleanly.
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	vec3 sky = mix(bb_horizon, bb_sky, 0.35);
	vec3 c = mix(water, sky, clamp(fres * 0.7, 0.0, 0.8));
	// Surf: bands rolling in toward the sand and a white wash at the edge.
	float band = sin(shore * 0.16 + t * 1.15);
	float roll = smoothstep(0.78, 0.97, band) * exp(-shore / 30.0) * surf;
	float wash = (1.0 - smoothstep(0.0, mix(2.5, 7.0, surf), shore + sin(t * 0.7 + q.x * 0.05) * 1.5));
	float foam = clamp(roll + wash, 0.0, 1.0);
	// Crests catch a little foam on the open sea.
	foam += smoothstep(0.55, 0.9, wave(q, t)) * 0.12 * surf * (1.0 - smoothstep(200.0, 900.0, d));
	c = mix(c, foam_col, clamp(foam, 0.0, 1.0));
	// Our own aerial haze (scene fog is off here: it washed the whole sea out to cream at
	// grazing angles). Clear for the first few hundred metres, the horizon colour at the edge.
	float hz = 1.0 - exp(-max(d - 150.0, 0.0) * 0.00042);
	ALBEDO = c * (1.0 - hz * 0.75);
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ROUGHNESS = 1.0;
	// Glitter path toward the sun: the reflection of the sun broken up by the facets.
	vec3 em = vec3(0.0);
	if (length(bb_sun_dir) > 0.5) {
		vec3 r = reflect(-v, n);
		float s = max(dot(r, normalize(bb_sun_dir)), 0.0);
		float spark = pow(s, 220.0) * 3.0 + pow(s, 30.0) * 0.35;
		em += bb_horizon * spark * glitter;
	}
	// Self-lit share like the world shaders, so the shade side of a wave keeps its colour.
	em += c * 0.30 * clamp(dot(bb_sky, vec3(0.33)), 0.05, 1.0);
	// Night: city lights on the water near the shore.
	em += vec3(1.0, 0.72, 0.40) * bb_lamp_glow * 0.04 * (1.0 - smoothstep(0.0, 120.0, shore)) * (0.6 + 0.4 * rip.x * 20.0);
	em += bb_horizon * hz * 0.70;
	EMISSION = em;
}
