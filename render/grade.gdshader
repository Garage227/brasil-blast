// Brasil Blast picture grade, drawn over the low-res world (SubViewportContainer).
// ART DIRECTION SAMPLE: two candidate looks for Daniel to choose between.
//   look 1 "Kodachrome 74": warm film stock, teal shadows, red halation, grain, 16-bit dither.
//   look 2 "Gibi pulp": ink outlines, posterised flat colour, halftone shadows, paper warmth.
// look 0 passes the picture through untouched (today's game).
shader_type canvas_item;

uniform int look = 0;
uniform float grain = 0.02;
uniform bool classic = false;   // Clássico picture: grain, ordered dither, 64 levels a channel
uniform float vignette = 0.28;
uniform int dither = 0;        // Options "Pontilhado": 0 off, 1 on (midpoint); 2 strong for art tools

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0 - 0.5;
}

vec3 sat(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, UV).rgb;
	vec2 pix = UV / px;
	if (look == 1) {
		// Halation: bright neighbours bleed red-orange, like light through film base.
		vec3 glow = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398;
			vec3 s = texture(TEXTURE, UV + vec2(cos(a), sin(a)) * px * 2.5).rgb;
			glow += max(vec3(0.0), s - 0.72);
		}
		c += glow / 8.0 * vec3(1.0, 0.45, 0.2) * 1.6;
		// Film curve: gentle S, teal shadows, warm highlights, a touch more saturation.
		float l = luma(c);
		c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);
		c += vec3(-0.03, 0.02, 0.05) * (1.0 - smoothstep(0.0, 0.45, l));
		c += vec3(0.06, 0.025, -0.04) * smoothstep(0.45, 1.0, l);
		c = sat(c, 1.18);
		// Light grain and a fine ordered dither before quantising to 64 levels a channel
		// (32 levels read as a screen-door dither over distant ground; Daniel 2026-11-30).
		// Alto/Médio (default since playtest 2): clean, only a whisper of film grain.
		if (classic) {
			c += (hash(pix + fract(TIME) * 91.0) - 0.5) * grain;
			c += bayer4(pix) / 64.0;
			c = floor(c * 64.0 + 0.5) / 64.0;
		} else {
			c += (hash(pix + fract(TIME) * 91.0) - 0.5) * 0.006;
		}
	} else if (look == 2) {
		// Ink: luminance edges in pixel space become a dark line one internal pixel wide.
		float tl = luma(texture(TEXTURE, UV + px * vec2(-1, -1)).rgb);
		float t = luma(texture(TEXTURE, UV + px * vec2(0, -1)).rgb);
		float tr = luma(texture(TEXTURE, UV + px * vec2(1, -1)).rgb);
		float l = luma(texture(TEXTURE, UV + px * vec2(-1, 0)).rgb);
		float r = luma(texture(TEXTURE, UV + px * vec2(1, 0)).rgb);
		float bl = luma(texture(TEXTURE, UV + px * vec2(-1, 1)).rgb);
		float b = luma(texture(TEXTURE, UV + px * vec2(0, 1)).rgb);
		float br = luma(texture(TEXTURE, UV + px * vec2(1, 1)).rgb);
		float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
		float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
		float edge = smoothstep(0.16, 0.32, sqrt(gx * gx + gy * gy));
		// Flat comic colour: posterise lightness to 4 bands, keep hue, push saturation.
		float lc = luma(c);
		float band = floor(lc * 4.0 + 0.5) / 4.0;
		c = sat(c * (band + 0.08) / max(lc, 0.02), 1.35);
		// Halftone in the shadows: a dot screen on a 3-pixel grid.
		vec2 cell = fract(pix / 3.0) - 0.5;
		float dotm = step(length(cell), 0.42 * (1.0 - smoothstep(0.05, 0.4, lc)));
		c = mix(c, c * 0.45, dotm * (1.0 - smoothstep(0.1, 0.4, lc)));
		// Paper: warm the whites, never pure.
		c = mix(c, c * vec3(1.0, 0.95, 0.85), 0.35);
		c = mix(c, vec3(0.06, 0.04, 0.05), edge * 0.9);
	}
	if (look > 0) {
		vec2 d = UV - 0.5;
		c *= 1.0 - vignette * dot(d, d) * 2.2;
	}
	// Ordered dither on the internal pixels, a taste of the 16-bit era. Options "Pontilhado" on =
	// 1: 17 levels a channel, twice the step of the old 34-level midpoint (Daniel 2026-12-08:
	// "dithering on can be 2x strong"; Off stays the default). 2 = art tools, 20 levels with a
	// little grain. Clássico keeps its own.
	if (dither > 0 && !classic) {
		float lv = dither == 1 ? 17.0 : 20.0;
		if (dither == 2) {
			c += (hash(pix + fract(TIME) * 91.0) - 0.5) * 0.02;
		}
		c += bayer4(pix) / lv;
		c = floor(c * lv + 0.5) / lv;
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
