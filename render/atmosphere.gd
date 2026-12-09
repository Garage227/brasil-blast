class_name Atmosphere
extends RefCounted
## Time-of-day / district presets: sky, sun, ambient, distance fog.
## Hazy tropical noon, golden dusk, mixed-light night (headlights on). Night revised 2026-12-09
## (Daniel approved): the sky glow is a neutral city haze, not sodium orange; the lamps carry the
## colour per district (District.LAMP_TINT: mercury avenues, sodium elevados, warm old streets).

const PRESETS := {
	"noon": {
		"sky_top": Color(0.36, 0.56, 0.80), "sky_horizon": Color(0.86, 0.82, 0.70),
		"ground": Color(0.55, 0.50, 0.42),
		"sun_rot": Vector3(-58, -35, 0), "sun_color": Color(1.0, 0.95, 0.85), "sun_energy": 1.25,
		"ambient": 0.75, "fog_color": Color(0.85, 0.80, 0.68), "fog_density": 0.0022, "fog_sky": 0.35,
		"cloud_lit": Color(1.0, 0.97, 0.92), "cloud_shade": Color(0.66, 0.70, 0.78), "cover": 0.58, "stars": 0.0,
		"night": false,
	},
	"dusk": {
		"sky_top": Color(0.22, 0.24, 0.45), "sky_horizon": Color(0.98, 0.55, 0.30),
		"ground": Color(0.35, 0.25, 0.22),
		"sun_rot": Vector3(-7, -70, 0), "sun_color": Color(1.0, 0.62, 0.35), "sun_energy": 1.0,
		"ambient": 0.45, "fog_color": Color(0.85, 0.52, 0.35), "fog_density": 0.0030, "fog_sky": 0.5,
		"cloud_lit": Color(1.0, 0.70, 0.45), "cloud_shade": Color(0.42, 0.30, 0.40), "cover": 0.62, "stars": 0.0,
		"night": false,
	},
	"night": {
		"sky_top": Color(0.02, 0.03, 0.07), "sky_horizon": Color(0.16, 0.12, 0.12),
		"ground": Color(0.03, 0.02, 0.02),
		"sun_rot": Vector3(-40, 120, 0), "sun_color": Color(0.55, 0.62, 0.85), "sun_energy": 0.30,
		# ambient 0.17 -> 0.34, moon 0.16 -> 0.30: the night escort read as black outside the lamp pools.
		"ambient": 0.34, "fog_color": Color(0.22, 0.17, 0.15), "fog_density": 0.0035, "fog_sky": 0.15,
		"cloud_lit": Color(0.20, 0.14, 0.12), "cloud_shade": Color(0.05, 0.05, 0.08), "cover": 0.5, "stars": 0.8,
		"night": true,
	},
}
const ORDER := ["noon", "dusk", "night"]


## The painted cloud sky (render/sky.gdshader) used in jobs and replays.
static func sky_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://render/sky.gdshader")
	return m


## Weather on top of the time of day: how far the sky greys out, how much the sun and the
## ambient drop and how thick the haze gets. Overcast keeps a bright sky; rain and storm close it in.
const WEATHER := {
	"clear": {"grey": 0.0, "dark": 0.0, "sun": 1.0, "amb": 1.0, "fog": 1.0, "cover": -1.0},
	"overcast": {"grey": 0.72, "dark": 0.14, "sun": 0.30, "amb": 1.08, "fog": 1.9, "cover": 0.95},
	"rain": {"grey": 0.82, "dark": 0.32, "sun": 0.28, "amb": 0.95, "fog": 2.8, "cover": 1.0},
	"storm": {"grey": 0.85, "dark": 0.42, "sun": 0.16, "amb": 0.85, "fog": 3.8, "cover": 1.0},
}


static func _grey(c: Color, k: float, dark: float) -> Color:
	var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
	var g := Color(l * 0.90, l * 0.96, l * 1.08)
	return c.lerp(g, k).darkened(dark)


static func with_weather(p: Dictionary, weather: String) -> Dictionary:
	var w: Dictionary = WEATHER.get(weather, WEATHER.clear)
	if weather == "clear" or weather == "":
		return p
	var q := p.duplicate()
	var k: float = w.grey
	var dk: float = w.dark * (0.5 if p.night else 1.0)
	for key in ["sky_top", "sky_horizon", "ground", "fog_color", "cloud_lit", "cloud_shade"]:
		q[key] = _grey(p[key], k, dk)
	q.cloud_shade = q.cloud_shade.darkened(0.25 * w.dark)
	q.sun_energy = p.sun_energy * w.sun
	q.ambient = p.ambient * w.amb
	q.fog_density = p.fog_density * w.fog
	q.fog_sky = minf(1.0, p.fog_sky + 0.3 * k)
	q.cover = w.cover
	q.stars = 0.0
	return q


## LOOK-DEV 2026-12-06 (environment matched to the cars): one firm palette per time of day.
## Noon loses most of its milky haze so the painted colours carry; dusk and night unchanged.
static var match_look := true   ## production default since 2026-12-06 (environment bible)


static func apply(env: Environment, sun: DirectionalLight3D, name: String, weather := "clear") -> Dictionary:
	var p: Dictionary = with_weather(PRESETS[name], weather)
	if match_look and name == "noon" and weather in ["clear", ""]:
		p = p.duplicate()
		# Cityscape pass (2026-12-08, "great sky"): a deep Rio blue overhead, a pale blue horizon
		# instead of cream, and thinner haze so the far landmarks and the sea keep their colour.
		p.fog_density = float(p.fog_density) * 0.40
		p.fog_sky = 0.12
		p.fog_color = Color(0.74, 0.80, 0.84)
		p.sky_top = Color(0.20, 0.44, 0.80)
		p.sky_horizon = Color(0.70, 0.80, 0.88)
	if env.sky.sky_material is ShaderMaterial:
		var sh := env.sky.sky_material as ShaderMaterial
		sh.set_shader_parameter("sky_top", p.sky_top)
		sh.set_shader_parameter("sky_horizon", p.sky_horizon)
		sh.set_shader_parameter("ground_horizon", p.sky_horizon.darkened(0.2))
		sh.set_shader_parameter("ground_bottom", p.ground)
		sh.set_shader_parameter("cloud_lit", p.cloud_lit)
		sh.set_shader_parameter("cloud_shade", p.cloud_shade)
		sh.set_shader_parameter("cover", p.cover)
		sh.set_shader_parameter("stars", p.stars)
	else:
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		sm.sky_top_color = p.sky_top
		sm.sky_horizon_color = p.sky_horizon
		sm.ground_horizon_color = p.sky_horizon.darkened(0.2)
		sm.ground_bottom_color = p.ground
		sm.sun_angle_max = 8.0
	env.ambient_light_energy = p.ambient
	env.fog_light_color = p.fog_color
	env.fog_density = p.fog_density
	env.fog_sky_affect = p.fog_sky
	sun.rotation_degrees = p.sun_rot
	sun.light_color = p.sun_color
	sun.light_energy = p.sun_energy
	sun.shadow_enabled = not p.night and weather in ["clear", ""]
	# Car paint sun glint (car bible E3): direction toward the sun, none at night or under cloud.
	var sd := Vector3.ZERO
	if not p.night and weather in ["clear", ""]:
		sd = Basis.from_euler(Vector3(deg_to_rad(p.sun_rot.x), deg_to_rad(p.sun_rot.y), deg_to_rad(p.sun_rot.z))).z
	RenderingServer.global_shader_parameter_set("bb_sun_dir", sd)
	# Painted cars: chrome and glass reflect this sky; lamps glow at dusk and night.
	var glow := 2.2 if p.night else (0.9 if name == "dusk" else 0.0)
	if weather == "storm" or (weather == "rain" and name == "dusk"):
		glow = maxf(glow, 1.2)     # lamps and headlights on in a downpour
	LoftCar.set_env(null, p.sky_top, p.sky_horizon, p.ground.darkened(0.6), glow)
	return p
