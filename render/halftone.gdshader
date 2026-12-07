shader_type canvas_item;
// Newsprint halftone for Dossiê photos: luminance to a rotated dot screen, ink on paper.
uniform vec4 paper : source_color = vec4(0.92, 0.89, 0.80, 1.0);
uniform vec4 ink : source_color = vec4(0.10, 0.09, 0.08, 1.0);
uniform float cell = 5.0;          // dot pitch in screen pixels
uniform float contrast = 1.25;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = clamp((l - 0.5) * contrast + 0.55, 0.0, 1.0);
	float a = radians(45.0);
	mat2 rot = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
	vec2 p = rot * FRAGCOORD.xy / cell;
	vec2 f = fract(p) - 0.5;
	float r = sqrt(1.0 - l) * 0.62;
	float d = length(f);
	float dotv = 1.0 - smoothstep(r - 0.08, r + 0.08, d);
	COLOR = vec4(mix(paper.rgb, ink.rgb, dotv), 1.0);
}
