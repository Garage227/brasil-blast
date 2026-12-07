// Rain streaks (weather, 2026-12-05): one MultiMesh of unit quads, every instance placed on the
// GPU. Each drop has a fixed spot in a box of `box` metres that wraps around the camera, so the
// rain stays put in the world while the box follows you. A streak points along the drop's speed
// relative to the camera, so at 120 km/h the rain rakes at the windscreen.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 cam_pos;
uniform vec3 cam_vel;
uniform vec3 wind = vec3(1.5, 0.0, 0.6);
uniform float box = 34.0;
uniform float fall = 13.0;
uniform float amount = 1.0;           // share of the drops that fall
uniform float width = 0.018;
uniform vec4 tint : source_color = vec4(0.75, 0.78, 0.82, 0.32);

varying float v_fade;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 drop_v = vec3(wind.x, -fall * (0.85 + 0.3 * seed.w), wind.z);
	vec3 p0 = seed.xyz * box;
	vec3 wp = cam_pos + mod(p0 + drop_v * TIME - cam_pos, vec3(box)) - vec3(box * 0.5);
	vec3 rel = drop_v - cam_vel;
	float len = clamp(length(rel) * 0.045, 0.35, 2.6);
	vec3 vp = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	vec3 vd = normalize((VIEW_MATRIX * vec4(rel, 0.0)).xyz);
	vec3 side = normalize(cross(vd, vp));
	float w = width * (1.0 + 0.04 * max(-vp.z, 0.0));
	vec3 q = vp + vd * len * VERTEX.y + side * w * VERTEX.x;
	v_fade = smoothstep(0.6, 2.5, -vp.z) * (1.0 - smoothstep(box * 0.35, box * 0.5, length(vp)));
	if (seed.w > amount) {
		v_fade = 0.0;
		q = vec3(0.0, 0.0, 1.0);
	}
	POSITION = PROJECTION_MATRIX * vec4(q, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * across * along * v_fade;
}
