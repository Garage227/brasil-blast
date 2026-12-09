// The stacked ridges behind Rio (world/rio_skyline.gd _ring, 2026-12-09). UV.x = layer 0 (near)
// .. 1 (far); each layer hazes further toward the sky's horizon colour, so the ridges read as
// layers paler and bluer with distance by day and as stacked silhouettes at dusk (Rio reference
// doc, Peier and Marinho sunsets). Flat-shaded, no fog (own haze), no specular.
shader_type spatial;
render_mode cull_disabled, specular_disabled, fog_disabled;

global uniform vec3 bb_horizon;
global uniform vec3 bb_sky;
global uniform float bb_lamp_glow;

varying float layer;

void vertex() {
	layer = UV.x;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) { n = -n; }
	NORMAL = n;
	// Aerial perspective: blue-grey by day (the haze over Guanabara), the sky's own colour at dusk.
	vec3 haze = mix(bb_horizon, bb_sky, 0.35);
	haze = mix(haze, vec3(dot(haze, vec3(0.33))) * vec3(0.86, 0.95, 1.1), 0.35);
	float k = 0.30 + 0.48 * layer;
	float night = step(0.5, bb_lamp_glow);
	vec3 c = COLOR.rgb;
	ALBEDO = c * (1.0 - k) * mix(1.0, 0.5, night);
	ROUGHNESS = 1.0;
	// The haze is light, not paint: emitted, so the far layers stay pale even in the ridge's shade.
	EMISSION = haze * k * mix(0.80, 0.45, night);
}
