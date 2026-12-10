class_name Weather
extends Node3D
## Weather for a job (2026-12-05): clear, overcast (nublado), rain (chuva) or storm (temporal).
## Picked per job and day from the district's climate (MissionDef.weather fixes it for story
## beats), shown on the job card with its pay bonus, and played here:
##   - sky, sun, ambient and fog through Atmosphere.apply(..., kind)
##   - wet roads (global bb_wet: darker asphalt, sky sheen, slick pools) and standing puddles
##   - grip: every car's surface_multiplier drops (AI drivers read it for corner speed); a puddle
##     cuts it further for a moment, drags the car and throws a sheet of water
##   - rain streaks around the camera, spray off the tyres, water and wipers on the windscreen
##     in the cockpit, lightning and thunder in a storm
##   - rain on the roof inside the car, rain on the street outside

const KINDS := {
	"clear": {"name": "Céu limpo", "wet": 0.0, "rain": 0.0, "grip": 1.0, "pay": 0.0},
	"overcast": {"name": "Nublado", "wet": 0.0, "rain": 0.0, "grip": 1.0, "pay": 0.0},
	"rain": {"name": "Chuva", "wet": 0.85, "rain": 0.6, "grip": 0.85, "pay": 0.10},
	"storm": {"name": "Temporal", "wet": 1.0, "rain": 1.0, "grip": 0.79, "pay": 0.20},
}
## How often each district sees each kind: [clear, overcast, rain, storm] weights.
const CLIMATE := {
	"aterro": [5, 3, 2, 1], "lapa": [4, 3, 3, 1], "copacabana": [6, 2, 1, 1], "porto": [3, 4, 3, 1],
	"santa_teresa": [3, 4, 3, 1], "ponte": [4, 3, 2, 2], "niemeyer": [4, 3, 3, 1], "niteroi": [5, 3, 2, 1],
}
const ORDER := ["clear", "overcast", "rain", "storm"]
const PUDDLE_GRIP := 0.62          ## on top of the rain's own grip, while a car is in the water
const MAX_SPRAY := 8

var run: Node                      ## RunController
var kind := "clear"
var env: Environment
var sun: DirectionalLight3D
var rain := 0.0
var wet := 0.0
var grip := 1.0
var puddles: Array = []            ## [Vector3 centre, radius]
var _rain_mm: MultiMeshInstance3D
var _rain_mat: ShaderMaterial
var _screen: MeshInstance3D
var _screen_mat: ShaderMaterial
var _screen_car: Node
var _splash := 0.0
var _spray: Array[CPUParticles3D] = []
var _spray_owner := {}             ## CPUParticles3D -> BBVehicle
var _tick := 0.0
var _in_puddle := {}               ## BBVehicle -> true
var _prev_cam := Vector3.ZERO
var _cam_vel := Vector3.ZERO
var _flash_left := 0.0
var _next_flash := 6.0
var _base_sun := 1.0
var _base_amb := 1.0
var _inside: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


## The weather for `def` today: fixed by the mission, or rolled from the district's climate
## (the same answer all day, so the job card and the run agree). Options can switch it off.
static func for_job(def: MissionDef, day := -1) -> String:
	if def == null:
		return "clear"
	if not bool(Game.settings.get("weather", true)):
		return "clear"
	# Test harnesses (tools/*.tscn) run in clear weather unless BB_WEATHER asks otherwise, so
	# the tuned numbers they check don't move with the dice.
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.current_scene and tree.current_scene.scene_file_path.begins_with("res://tools/"):
		return "clear"
	if def.weather != "":
		return def.weather
	if def.type == "ambush":
		return "clear"
	var r := RandomNumberGenerator.new()
	r.seed = hash(def.id + ":" + str(Game.day if day < 0 else day))
	var w: Array = CLIMATE.get(def.district, [5, 3, 2, 1])
	var total := 0
	for x in w:
		total += int(x)
	var pick := r.randi_range(0, total - 1)
	for i in w.size():
		pick -= int(w[i])
		if pick < 0:
			return ORDER[i]
	return "clear"


static func label(k: String) -> String:
	return KINDS.get(k, KINDS.clear).name


## Extra pay for working in the wet (adicional de chuva), as a share of the job's pay.
static func pay_bonus(k: String) -> float:
	return float(KINDS.get(k, KINDS.clear).pay)


## The live bb_wet value, mirrored here so scripts never read it back from the RenderingServer
## (global_shader_parameter_get syncs with the render thread: a stall per call).
static var current_wet := 0.0


static func is_wet(k: String) -> bool:
	return float(KINDS.get(k, KINDS.clear).wet) > 0.0


func _ready() -> void:
	_rng.randomize()
	var spec: Dictionary = KINDS.get(kind, KINDS.clear)
	rain = float(spec.rain)
	wet = float(spec.wet)
	grip = float(spec.grip)
	RenderingServer.global_shader_parameter_set("bb_wet", wet)
	current_wet = wet
	if sun:
		_base_sun = sun.light_energy
	if env:
		_base_amb = env.ambient_light_energy
	if wet > 0.0:
		_build_film()
	if rain > 0.0:
		_build_rain()
		_build_puddles()
		for i in MAX_SPRAY:
			_spray.append(_make_spray())
		_inside = AudioStreamPlayer.new()
		_inside.bus = "World"
		_inside.stream = Sfx.stream("rain_window")
		_inside.volume_db = -60.0
		add_child(_inside)
		_inside.play(_rng.randf() * 10.0)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("bb_wet", 0.0)
	current_wet = 0.0


## The street bed for the run: what Sfx.ambience should add for this weather.
func ambience() -> Array:
	match kind:
		"rain":
			return [["rain_ext", -13.0]]
		"storm":
			return [["rain_ext", -10.0], ["storm_bed", -15.0]]
	return []


## Rain falls on every car: grip goes down for all of them, the AI included.
func apply_grip(v: BBVehicle) -> void:
	if not _in_puddle.has(v):
		v.surface_multiplier = grip


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0 / 30.0
	var player: BBVehicle = run.player if run else null
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as BBVehicle
		if v == null or not is_instance_valid(v):
			continue
		if puddles.is_empty():
			v.surface_multiplier = grip
			continue
		if player and v != player and v.global_position.distance_squared_to(player.global_position) > 160.0 * 160.0:
			v.surface_multiplier = grip
			continue
		var inside := _puddle_at(v.global_position)
		if inside:
			v.surface_multiplier = grip * PUDDLE_GRIP
			var vel := v.linear_velocity
			if vel.length() > 8.0:
				# The water drags the car and tugs it a little toward the deeper side.
				v.apply_central_force(-vel * v.mass * 0.32)
			if not _in_puddle.has(v):
				_in_puddle[v] = true
				if vel.length() > 10.0:
					Sfx.at("splash", v.global_position, -4.0 + minf(vel.length() * 0.15, 6.0), 0.1, 0.0)
					_burst(v)
					if v == player:
						_splash = 1.0
		else:
			v.surface_multiplier = grip
			_in_puddle.erase(v)


func _puddle_at(p: Vector3) -> bool:
	for pd in puddles:
		var c: Vector3 = pd[0]
		var dx := p.x - c.x
		var dz := p.z - c.z
		var r: float = pd[1] + 0.6
		if dx * dx + dz * dz < r * r and absf(p.y - c.y) < 2.5:
			return true
	return false


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cp := cam.global_position
		if _prev_cam != Vector3.ZERO and delta > 0.0:
			_cam_vel = _cam_vel.lerp((cp - _prev_cam) / delta, clampf(delta * 8.0, 0.0, 1.0))
		_prev_cam = cp
		if _rain_mat:
			_rain_mat.set_shader_parameter("cam_pos", cp)
			_rain_mat.set_shader_parameter("cam_vel", _cam_vel.limit_length(70.0))
			_rain_mm.global_position = Vector3.ZERO
	_windscreen(delta, cam)
	_assign_spray()
	if kind == "storm":
		_lightning(delta)


# ---------------------------------------------------------------- rain

func _build_rain() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = 2600
	var r := RandomNumberGenerator.new()
	r.seed = 1974
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	_rain_mm = MultiMeshInstance3D.new()
	_rain_mm.name = "Rain"
	_rain_mm.multimesh = mm
	_rain_mm.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	_rain_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = load("res://render/rain.gdshader")
	_rain_mat.set_shader_parameter("amount", 0.45 + 0.55 * rain)
	var night: bool = run != null and run.has_method("lights_on") and run._tod() == "night"
	_rain_mat.set_shader_parameter("tint", Color(0.70, 0.62, 0.50, 0.55) if night else Color(0.82, 0.84, 0.88, 0.42))
	_rain_mat.set_shader_parameter("width", 0.035)
	_rain_mm.material_override = _rain_mat
	add_child(_rain_mm)


## The wet film: one strip over the road and both pavements, reflecting the street (see
## render/wet_film.gdshader). Narrows and islands sit on top of it.
func _build_film() -> void:
	var d: District = run.district if run else null
	if d == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := District.ROAD_HALF + District.WALK
	var s := 0.0
	while s < d.length:
		var e := minf(s + 6.0, d.length)
		var a0 := d.point_at(s, -w) + Vector3.UP * 0.05
		var a1 := d.point_at(s, w) + Vector3.UP * 0.05
		var b0 := d.point_at(e, -w) + Vector3.UP * 0.05
		var b1 := d.point_at(e, w) + Vector3.UP * 0.05
		for p in [a0, b0, b1, a0, b1, a1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
		s = e
	var mi := MeshInstance3D.new()
	mi.name = "WetFilm"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/wet_film.gdshader")
	m.set_shader_parameter("wet", wet)
	m.set_shader_parameter("rain", rain)
	m.set_shader_parameter("strength", 0.75 if run._tod() == "night" else 0.5)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Standing water in the lanes, more in a storm; none in a narrow or on the bridge deck's crest.
func _build_puddles() -> void:
	var d: District = run.district if run else null
	if d == null:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash(d.district_id) + 77
	var count := int(d.route_length / (90.0 if kind == "storm" else 150.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var s := r.randf_range(200.0, d.route_length - 60.0)
		var lat: float = District.LANES[r.randi() % 4] + r.randf_range(-1.2, 1.2)
		var rad := r.randf_range(1.4, 3.2)
		if d.special_at(s, 15.0) or d.narrow_at(s, 10.0):
			continue
		var f := d.frame_at(s, lat, 0.06)
		var ax := f.basis.x * rad * r.randf_range(0.8, 1.3)
		var az := f.basis.z * rad * r.randf_range(1.2, 2.2)
		var c := f.origin
		var seg := 12
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var p0 := c + ax * cos(a0) + az * sin(a0)
			var p1 := c + ax * cos(a1) + az * sin(a1)
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(c)
			st.set_uv(Vector2(0.5 + 0.5 * cos(a0), 0.5 + 0.5 * sin(a0)))
			st.add_vertex(p0)
			st.set_uv(Vector2(0.5 + 0.5 * cos(a1), 0.5 + 0.5 * sin(a1)))
			st.add_vertex(p1)
		puddles.append([c, rad * 0.9])
	if puddles.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Puddles"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/wet_film.gdshader")
	m.set_shader_parameter("rain", rain)
	m.set_shader_parameter("puddle", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- spray

func _make_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = false
	p.amount = 64
	p.lifetime = 0.7
	p.explosiveness = 0.0
	p.mesh = _spray_mesh()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.8, 0.1, 0.2)
	p.direction = Vector3(0, 0.5, 1)
	p.spread = 25.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -4.0, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.87, 0.9, 0.5))
	g.set_color(1, Color(0.85, 0.87, 0.9, 0.0))
	p.color_ramp = g
	add_child(p)
	return p


static var _spray_mesh_cache: QuadMesh


static func _spray_mesh() -> QuadMesh:
	if _spray_mesh_cache == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.9)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(1, 1, 1, 1)
		# A soft round puff, not a square card.
		var gt := GradientTexture2D.new()
		gt.width = 32
		gt.height = 32
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = gr
		m.albedo_texture = gt
		q.material = m
		_spray_mesh_cache = q
	return _spray_mesh_cache


## The spray follows the closest moving cars to the camera: a rooster tail off the rear tyres.
func _assign_spray() -> void:
	if _spray.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cars := []
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as BBVehicle
		if v and is_instance_valid(v) and absf(v.speed) > 7.0:
			var d2 := v.global_position.distance_squared_to(cam.global_position)
			if d2 < 90.0 * 90.0:
				cars.append([d2, v])
	cars.sort_custom(func(a, b): return a[0] < b[0])
	for i in _spray.size():
		var p := _spray[i]
		if i < cars.size():
			var v: BBVehicle = cars[i][1]
			var xf := v.global_transform
			var back := xf.basis.z.normalized()
			p.global_position = xf.origin + back * 2.0 + Vector3.DOWN * 0.35
			p.direction = (back + Vector3.UP * 0.45).normalized()
			var k := clampf(absf(v.speed) / 30.0, 0.2, 1.0) * (0.5 + 0.5 * rain)
			p.color = Color(1, 1, 1, k)
			p.initial_velocity_max = 3.0 + absf(v.speed) * 0.12
			p.emitting = true
		else:
			p.emitting = false


func _burst(v: BBVehicle) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 40
	p.lifetime = 0.9
	p.local_coords = false
	p.mesh = _spray_mesh()
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var g := Gradient.new()
	g.set_color(0, Color(0.88, 0.9, 0.92, 0.5))
	g.set_color(1, Color(0.88, 0.9, 0.92, 0.0))
	p.color_ramp = g
	add_child(p)
	p.global_position = v.global_position + Vector3.DOWN * 0.3
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- the windscreen

## Water and wipers on the glass, only seen from the driver's seat (cockpit layer).
func _windscreen(delta: float, cam: Camera3D) -> void:
	_splash = move_toward(_splash, 0.0, delta * 1.4)
	var player: BBVehicle = run.player if run else null
	if rain <= 0.0 or player == null or not is_instance_valid(player):
		return
	if _screen == null or _screen_car != player:
		_build_screen(player)
	var cockpit: bool = cam != null and cam.name == "CockpitCam"
	_screen.visible = cockpit
	_screen_mat.set_shader_parameter("splash", _splash)
	if _inside:
		var want := (-9.0 if kind == "storm" else -13.0) if cockpit else -60.0
		_inside.volume_db = move_toward(_inside.volume_db, want, delta * 40.0)


func _build_screen(player: BBVehicle) -> void:
	if _screen:
		_screen.queue_free()
	_screen_car = player
	var g := -player.tuning.com_height
	# The glass runs from the scuttle between the A-pillar feet up to the header rail.
	var bl := Vector3(-0.66, g + 0.91, -0.93)
	var br := Vector3(0.66, g + 0.91, -0.93)
	var tl := Vector3(-0.63, g + 1.44, -0.45)
	var tr := Vector3(0.63, g + 1.44, -0.45)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [[bl, Vector2(0, 0)], [br, Vector2(1, 0)], [tr, Vector2(1, 1)], [bl, Vector2(0, 0)], [tr, Vector2(1, 1)], [tl, Vector2(0, 1)]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])
	_screen = MeshInstance3D.new()
	_screen.name = "WindscreenRain"
	_screen.mesh = st.commit()
	_screen.layers = CockpitInterior.LAYER
	_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = load("res://render/windscreen_rain.gdshader")
	_screen_mat.set_shader_parameter("rain", rain)
	_screen_mat.set_shader_parameter("wipe_period", 1.25 if kind == "storm" else 1.8)
	_screen.material_override = _screen_mat
	_screen.extra_cull_margin = 4.0
	player.add_child(_screen)


# ---------------------------------------------------------------- lightning

func _lightning(delta: float) -> void:
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = _rng.randf_range(7.0, 18.0)
		_flash_left = 0.55
		var dist := _rng.randf_range(0.4, 3.2)
		get_tree().create_timer(dist).timeout.connect(func():
			if is_inside_tree():
				Sfx.ui("thunder", -6.0 - dist * 2.5))
	if _flash_left > 0.0:
		_flash_left -= delta
		# Two flickers: a bright stroke, a gap, a weaker restrike.
		var t := 0.55 - _flash_left
		var k := 0.0
		if t < 0.08:
			k = 1.0
		elif t > 0.16 and t < 0.24:
			k = 0.6
		elif t > 0.24:
			k = maxf(0.0, 0.6 - (t - 0.24) * 2.0)
		if sun:
			sun.light_energy = _base_sun + k * 1.8
		if env:
			env.ambient_light_energy = _base_amb + k * 1.4
	elif sun and sun.light_energy != _base_sun:
		sun.light_energy = _base_sun
		if env:
			env.ambient_light_energy = _base_amb
