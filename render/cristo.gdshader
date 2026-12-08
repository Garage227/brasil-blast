// The statue on the Corcovado (world/cristo.gd). By day: pale soapstone under the sun, a little
// haze with distance, never washed into the sky. By night: floodlit like the real one, the
// lamps on the terrace below aiming up, so the robe and the undersides of the arms are
// brightest and the light falls off toward the head; a cool white, no glow around it.
// Vertex colour scales how much light a face takes (the terrace only gets spill).
shader_type spatial;
render_mode specular_disabled, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 bb_horizon;
global uniform float bb_lamp_glow;
uniform float haze = 0.00012;
uniform float height = 38.0;      // pedestal + figure, metres x k (set by the builder)
uniform float flood = 2.0;

varying float ly;
varying vec3 wn;

void vertex() {
	ly = VERTEX.y / height;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float d = length(VERTEX);
	float f = min(1.0 - exp(-d * haze), 0.32);
	float night = step(0.5, bb_lamp_glow);
	vec3 c = COLOR.rgb;
	ALBEDO = mix(c * 0.86 * (1.0 - f * 0.5), c * 0.06, night);
	ROUGHNESS = 0.85;
	vec3 n = FRONT_FACING ? wn : -wn;
	// Lamps below: strongest low on the figure, on faces turned down or out; the head still lit.
	float up = mix(1.0, 0.55, smoothstep(0.30, 1.0, ly));
	float under = clamp(-n.y, 0.0, 1.0) * 0.35;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);    // the lamps ring the terrace: faces to us brightest
	float side = 0.50 + 0.50 * facing;
	vec3 lamp = vec3(0.88, 0.93, 1.0) * flood * (up * side + under);
	float k = (c.r - 0.40) / 0.48;                        // statue 1, pedestal ~0.7, terrace ~0
	vec3 em = night * lamp * c * mix(0.12, 1.0, clamp(k, 0.0, 1.0));
	em += (1.0 - night) * bb_horizon * f * 0.35;
	EMISSION = em;
}
