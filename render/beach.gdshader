// Beach life MultiMeshes (world/beach_kit.gd, 2026-12-09): umbrellas, towels, bathers, vendors.
// UV.x tags the part: 0 = instance colour (INSTANCE_CUSTOM.rgb), 0.33 = skin and
// 0.66 = secondary colour (both picked by INSTANCE_CUSTOM.a), 1 = the vertex colour itself.
// Lit like the world surfaces (bb_match: part self-lit, never muddy in shade), no specular.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform vec3 bb_horizon;

const vec3 SKINS[6] = vec3[](vec3(0.86, 0.68, 0.55), vec3(0.72, 0.50, 0.36), vec3(0.60, 0.40, 0.27), vec3(0.40, 0.25, 0.17), vec3(0.28, 0.17, 0.12), vec3(0.78, 0.60, 0.44));
const vec3 SECOND[8] = vec3[](vec3(0.95, 0.93, 0.88), vec3(0.95, 0.93, 0.88), vec3(0.95, 0.85, 0.30), vec3(0.95, 0.93, 0.88),
	vec3(0.12, 0.20, 0.42), vec3(0.95, 0.93, 0.88), vec3(0.80, 0.20, 0.15), vec3(0.20, 0.45, 0.30));

varying vec3 part_col;

void vertex() {
	int pick = clamp(int(INSTANCE_CUSTOM.a * 48.0), 0, 47);
	vec3 c = INSTANCE_CUSTOM.rgb;
	float tag = UV.x;
	if (tag > 0.85) {
		c = COLOR.rgb;
	} else if (tag > 0.5) {
		c = SECOND[pick % 8];
	} else if (tag > 0.2) {
		c = SKINS[pick / 8];
	}
	part_col = c;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) { n = -n; }
	NORMAL = n;
	vec3 c = part_col;
	float amb = clamp(dot(bb_horizon, vec3(0.3, 0.59, 0.11)) * 1.6, 0.12, 1.0);
	ALBEDO = c * 0.6;
	ROUGHNESS = 0.95;
	EMISSION = c * 0.38 * amb * mix(vec3(1.0), normalize(bb_horizon + 0.001) * 1.732, 0.35);
}
