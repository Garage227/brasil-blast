// Water on the windscreen, seen from the cockpit (weather, 2026-12-05). A quad on the glass
// plane: drops land at random spots, bend the view behind them, run down a little, and the two
// wipers sweep them off. UV: u across the glass (0 = driver's left), v up from the scuttle.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float rain = 0.0;              // 0 dry .. 1 storm
uniform float wipe_period = 1.6;       // a full sweep and the pause after it
uniform float splash = 0.0;            // a puddle or a passing car throws a sheet of water
uniform vec2 aspect = vec2(1.36, 0.74);
uniform vec4 film : source_color = vec4(0.55, 0.58, 0.62, 1.0);

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// Seconds since a wiper pivoting at `piv` last crossed this point (large outside its reach).
float since_wipe(vec2 uv, vec2 piv, float reach, float t) {
	vec2 d = (uv - piv) * aspect;
	float r = length(d);
	if (r > reach) return 99.0;
	float a = clamp(atan(d.x, d.y) / 1.75 + 0.5, 0.0, 1.0);    // 0 at the left stop, 1 at the right
	float up = 0.42;
	float p = mod(t, wipe_period);
	float t_up = a * up;
	float t_dn = 2.0 * up - a * up;
	if (p > t_dn) return p - t_dn;
	if (p > t_up) return p - t_up;
	return p + wipe_period - t_dn;
}

float blade(vec2 uv, vec2 piv, float reach, float t) {
	vec2 d = (uv - piv) * aspect;
	float r = length(d);
	float up = 0.42;
	float p = mod(t, wipe_period);
	float a = p < up ? p / up : (p < 2.0 * up ? (2.0 * up - p) / up : 0.0);
	float ang = (a - 0.5) * 1.75;
	vec2 dir = vec2(sin(ang), cos(ang));
	float off = abs(dot(d, vec2(dir.y, -dir.x)));
	return step(off, 0.012) * step(r, reach) * step(0.04, r) * step(0.0, dot(d, dir));
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	float sw = min(since_wipe(uv, vec2(0.27, -0.02), 0.62, t), since_wipe(uv, vec2(0.70, -0.02), 0.62, t));
	vec2 grid = vec2(34.0, 18.0);
	vec2 offs = vec2(0.0);
	float wet = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		vec2 g = uv * grid * (layer == 0 ? 1.0 : 1.7);
		float age_shift = float(layer) * 0.37;
		g.y += min(sw, 3.0) * 0.18;                           // drops creep down the glass
		vec2 cell = floor(g);
		vec2 f = fract(g) - 0.5;
		vec2 rnd = h22(cell + float(layer) * 7.0);
		float delay = h21(cell + 3.1 + float(layer)) * (2.6 - 1.8 * rain) + age_shift;
		float on = step(delay, sw) * step(h21(cell + 9.7), 0.35 + 0.55 * rain);
		vec2 c = (rnd - 0.5) * 0.6;
		float rad = 0.16 + 0.22 * h21(cell + 1.3);
		vec2 dd = (f - c) / rad;
		float m = on * (1.0 - smoothstep(0.75, 1.0, length(dd)));
		offs += dd * m * 0.012;
		wet = max(wet, m);
	}
	float sheet = splash * (0.6 + 0.4 * sin(uv.x * 40.0 + t * 9.0) * sin(uv.y * 23.0 - t * 4.0));
	offs += vec2(sin(uv.y * 60.0 + t * 7.0), cos(uv.x * 50.0 - t * 5.0)) * 0.01 * splash;
	vec3 behind = texture(screen_tex, SCREEN_UV - offs).rgb;
	vec3 col = mix(behind, behind * 0.82 + film.rgb * 0.18, wet * 0.6);
	col = mix(col, film.rgb, sheet * 0.35);
	float b = max(blade(uv, vec2(0.27, -0.02), 0.62, t), blade(uv, vec2(0.70, -0.02), 0.62, t));
	col = mix(col, vec3(0.03), b);
	ALBEDO = col;
	ALPHA = clamp(max(max(wet * 0.95, b), sheet * 0.8) + 0.06 * rain, 0.0, 1.0) * step(0.001, rain);
}
