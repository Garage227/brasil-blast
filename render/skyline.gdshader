// The far Rio (world/rio_skyline.gd): flat-shaded vertex colour, scene fog off, its own haze
// toward the horizon colour so the morros read at four kilometres instead of vanishing in fog.
// Vertex alpha 0.5 marks far-city faces: at night a scatter of lit windows on them.
shader_type spatial;
render_mode cull_disabled, specular_disabled, fog_disabled;

global uniform vec3 bb_horizon;
global uniform float bb_lamp_glow;
uniform float haze = 0.00017;

varying vec3 wpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) { n = -n; }
	NORMAL = n;
	float d = length(VERTEX);
	// Haze capped (cityscape pass 2026-12-08): a landmark never fades into the sky; it stays a
	// clearly darker silhouette at noon (research doc, section 4, "Contrast").
	float f = min(1.0 - exp(-d * haze), 0.48);
	vec3 c = COLOR.rgb;
	ALBEDO = c * (1.0 - f * 0.7);
	ROUGHNESS = 1.0;
	// At night the far hills stay dark silhouettes against the sky (playtest 2026-12-08: a pale
	// cone under the statue).
	vec3 em = bb_horizon * f * (bb_lamp_glow > 0.5 ? 0.30 : 0.75);
	if (COLOR.a < 0.4) {
		// Floodlit faces (the statue, bridge lamps): white by day, glowing at night.
		em += COLOR.rgb * vec3(1.0, 0.95, 0.85) * (bb_lamp_glow > 0.5 ? 2.6 : 0.18);
	} else if (COLOR.a < 0.75) {
		// Windows (2026-12-07: whole wall cells used to light up and merge into glowing blobs):
		// one opening per 4 x 3.2 m cell, antialiased, with wall between. Dark glass by day, a
		// scatter lit warm at night. Where a cell gets smaller than a few pixels the pattern
		// fades to its average so far blocks don't shimmer.
		vec2 g = vec2(wpos.x + wpos.z, wpos.y) / vec2(4.0, 3.2);
		vec2 cell = floor(g);
		vec2 q = abs(fract(g) - vec2(0.5, 0.55));
		vec2 fw = max(fwidth(g), vec2(1e-4));
		vec2 hw = vec2(0.24, 0.22);                          // window half-size in cell units
		vec2 e = clamp((hw - q) / fw + 0.5, 0.0, 1.0);
		float win = e.x * e.y;
		float far_k = smoothstep(0.12, 0.35, max(fw.x, fw.y));
		win = mix(win, 4.0 * hw.x * hw.y, far_k);
		ALBEDO = mix(ALBEDO, ALBEDO * 0.45, win * (1.0 - f * 0.8));
		if (bb_lamp_glow > 0.5) {
			float lit = step(0.78, h21(cell));
			float avg = 0.22;
			float l = mix(lit, avg, far_k);
			em += vec3(1.0, 0.78, 0.45) * win * l * 0.85 * (1.0 - f * 0.6);
		}
	}
	EMISSION = em;
}
