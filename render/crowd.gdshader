// Brasil Blast far crowds (CrowdKit.silhouette): blocky figures, one MultiMesh, colours per instance.
// Vertex red picks the part (0 shirt from INSTANCE_CUSTOM, 0.5 skin and 1 trousers from the lists,
// picked by INSTANCE_CUSTOM.a); vertex green 1 = shoes and hair, near black. Flat light like the cars.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform float self_light = 0.0;
uniform float bounce = 0.0;      // stadium / party crowds hop on the spot (2026-12-08)
varying vec3 part_col;

const vec3 SKINS[6] = vec3[](vec3(0.86, 0.68, 0.55), vec3(0.72, 0.50, 0.36), vec3(0.60, 0.40, 0.27), vec3(0.40, 0.25, 0.17), vec3(0.28, 0.17, 0.12), vec3(0.78, 0.60, 0.44));
const vec3 TROUSERS[4] = vec3[](vec3(0.20, 0.27, 0.45), vec3(0.18, 0.18, 0.20), vec3(0.92, 0.90, 0.84), vec3(0.45, 0.38, 0.28));

void vertex() {
	vec3 c = INSTANCE_CUSTOM.rgb;
	int pick = clamp(int(INSTANCE_CUSTOM.a * 24.0), 0, 23);
	if (COLOR.g > 0.5) {
		c = vec3(0.06, 0.05, 0.05);
	} else if (COLOR.r > 0.75) {
		c = TROUSERS[pick % 4];
	} else if (COLOR.r > 0.25) {
		c = SKINS[pick / 4];
	}
	part_col = c;
	if (bounce > 0.0) {
		float ph = float(INSTANCE_ID) * 1.618;
		float hop = max(0.0, sin(TIME * (5.2 + fract(ph) * 1.6) + ph * 6.28));
		VERTEX.y += bounce * hop * hop * 0.14;
	}
}

void fragment() {
	vec3 c = part_col;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * self_light;
}
