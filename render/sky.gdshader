// Painted Rio sky: a gradient dome with soft cumulus drifting in from the bay, a hazy sun and,
// at night, a few stars. Clouds are value noise on a flattened dome, lit warm on the sun side
// and shaded softly underneath, so they read as painted rather than photographic.
shader_type sky;
render_mode use_quarter_res_pass;

uniform vec3 sky_top : source_color = vec3(0.36, 0.56, 0.80);
uniform vec3 sky_horizon : source_color = vec3(0.86, 0.82, 0.70);
uniform vec3 ground_horizon : source_color = vec3(0.70, 0.65, 0.55);
uniform vec3 ground_bottom : source_color = vec3(0.55, 0.50, 0.42);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.66, 0.74);
uniform float cover = 0.45;        // 0 clear .. 1 overcast
uniform float stars = 0.0;
uniform float drift = 0.004;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += vnoise(p) * a;
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	if (d.y < 0.0) {
		COLOR = mix(ground_horizon, ground_bottom, smoothstep(0.0, 0.25, -d.y));
	} else {
		float h = d.y;
		vec3 c = mix(sky_horizon, sky_top, smoothstep(0.0, 0.55, h));
		float sun = max(dot(d, -LIGHT0_DIRECTION), 0.0);
		// Haze around the sun and its disc.
		c += LIGHT0_COLOR * (pow(sun, 18.0) * 0.25 + smoothstep(0.9993, 0.9997, sun) * 2.0) * LIGHT0_ENERGY * 0.5;
		// Clouds on a flattened dome: thinning to the horizon so the skyline stays clean.
		vec2 uv = d.xz / (h + 0.12) * 0.7 + vec2(TIME * drift, TIME * drift * 0.3);
		float n = fbm(uv);
		float m = smoothstep(1.0 - cover, 1.0 - cover + 0.30, n) * smoothstep(0.005, 0.07, h);
		// Light from the sun side: sample the noise a step toward the sun; thinner = brighter.
		vec2 toward = normalize(-LIGHT0_DIRECTION.xz + vec2(1e-4)) * 0.12;
		float n2 = fbm(uv + toward);
		float lit = clamp(0.55 + (n - n2) * 3.0, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit);
		cc = mix(cc, sky_horizon, (1.0 - smoothstep(0.0, 0.25, h)) * 0.35);   // aerial haze
		c = mix(c, cc, m * 0.92);
		if (stars > 0.0) {
			vec2 sp = d.xz / (h + 0.3) * 140.0;
			float s = step(0.9975, h21(floor(sp))) * smoothstep(0.15, 0.45, h) * (1.0 - m);
			c += vec3(s * stars * (0.5 + 0.5 * sin(TIME * 2.0 + h21(floor(sp) + 3.0) * 30.0)));
		}
		COLOR = c;
	}
}
