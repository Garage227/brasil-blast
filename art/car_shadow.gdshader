shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Contact shadow under a car (CarFX, 2026-12-09, Daniel: "stronger shadows under cars,
// especially at night"). The street lamps and headlights cast no shadows (perf), and the car
// paint is partly self-lit so it reads at night: without this the cars floated on the asphalt
// under sodium. A multiply blob darkens whatever light is on the road (sun, sodium pool, the
// pack's headlights), so it always reads, with a near-black print where each tyre meets the road.
// One quad per car, one draw call: body blob and four tyre prints are analytic in the UV.

uniform vec2 size = vec2(2.6, 5.6);          // quad size, metres (x across, y along the car)
uniform vec2 body_half = vec2(0.9, 2.2);     // the body's footprint half extents
uniform vec2 body_mid = vec2(0.0, 0.0);      // body centre on the quad, metres
uniform vec4 tyres = vec4(0.75, -1.3, 0.75, 1.3);  // front track half, front z, rear track half, rear z
uniform vec2 print_half = vec2(0.13, 0.26);  // a tyre's footprint half extents
uniform float body_dark = 0.92;
uniform float tyre_dark = 0.97;
instance uniform float fade = 1.0;            // the car lifting off the road fades it

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	// Body: dark under the floor, soft out past the sills and bumpers (ambient occlusion).
	float d = rbox(p - body_mid, body_half, 0.5);
	float body = 1.0 - smoothstep(-0.15, 0.75, d);   // full dark to the sills, then a short soft rim
	body = body * (1.4 - 0.4 * body);   // a fuller core, still a soft rim
	// Not behind the tail: the tail-lamps light the road there (the red pool is a night cue).
	body *= 1.0 - smoothstep(-0.1, 0.35, p.y - (body_mid.y + body_half.y));
	// Tyre prints: tight and nearly black where the rubber sits, a short soft skirt around.
	float tyre = 0.0;
	vec2 c[4] = vec2[4](vec2(-tyres.x, tyres.y), vec2(tyres.x, tyres.y), vec2(-tyres.z, tyres.w), vec2(tyres.z, tyres.w));
	for (int i = 0; i < 4; i++) {
		vec2 q = (p - c[i]) / print_half;
		float r = length(q);
		tyre = max(tyre, 1.0 - smoothstep(0.7, 2.2, r));
	}
	float dark = max(body * body_dark, tyre * tyre_dark);
	// Far cars: fade before the fog, a dark patch in a lit fog bank reads as a hole.
	float dist = length(VERTEX);
	dark *= fade * (1.0 - smoothstep(110.0, 160.0, dist));
	// Mix toward black by `dark`: the same as multiplying the road by (1 - dark).
	ALBEDO = vec3(0.0);
	ALPHA = clamp(dark, 0.0, 1.0);
}
