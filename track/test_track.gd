class_name TestTrack
extends Node3D
## Physics test track: nine greybox zones from BB_VEHICLE_FEEL_SPEC v0.1, built in code.
## Keys: 1-9 teleport to a zone, R reset to the last zone, C camera, F3 telemetry,
## F4 tuning panel, F6 car state (fresh / beaten / wrecked), F7 wet track.

const ASPHALT := Color(0.24, 0.24, 0.26)
const CONCRETE := Color(0.44, 0.42, 0.40)
const KERB_RED := Color(0.7, 0.12, 0.1)
const PAINT := Color(0.95, 0.93, 0.85)
const YELLOW := Color(0.95, 0.78, 0.15)

const ZONE_NAMES := ["", "Drag strip", "Skidpad", "Drift circle", "Slalom", "Lane change",
	"Hairpins", "Rough road", "Jumps", "Contact pen"]

## Spawn transform per zone: position, heading yaw (0 = facing -Z).
var spawns := {}
var kit: TrackKit
var car: BBVehicle
var cams: CarCameras
var driver: PlayerDriver
var logger: ZoneLogger
var overlay: TelemetryOverlay
var current_zone := 1
var wet := false
var car_state := 0  # 0 fresh, 1 beaten, 2 wrecked
var time_of_day := "noon"
var _lamps: Array[Light3D] = []
const CAR_STATES := [["fresh", 100.0], ["beaten", 60.0], ["wrecked", 30.0]]

@export var spawn_player := true


func _ready() -> void:
	kit = TrackKit.new(self)
	_environment()
	_ground()
	_zone_drag()
	_zone_skidpad()
	_zone_drift()
	_zone_slalom()
	_zone_lane_change()
	_zone_hairpins()
	_zone_rough()
	_zone_jumps()
	_zone_contact()
	logger = ZoneLogger.new()
	logger.name = "ZoneLogger"
	add_child(logger)
	for a in find_children("*", "Area3D", true, false):
		a.body_entered.connect(_on_trigger.bind(a))
	if spawn_player:
		_spawn_player()
		Sfx.music("")


func _spawn_player() -> void:
	car = BBVehicle.new()
	car.name = "PlayerCar"
	add_child(car)
	driver = PlayerDriver.new()
	driver.vehicle = car
	add_child(driver)
	cams = CarCameras.new()
	cams.vehicle = car
	add_child(cams)
	overlay = TelemetryOverlay.new()
	overlay.vehicle = car
	overlay.track = self
	add_child(overlay)
	var panel := TuningPanel.new()
	panel.vehicle = car
	add_child(panel)
	teleport_to_zone(1)


func teleport_to_zone(z: int) -> void:
	current_zone = z
	if car == null:
		return
	var s: Array = spawns[z]
	car.teleport(Transform3D(Basis(Vector3.UP, s[1]), s[0] + Vector3(0, car.tuning.com_height + 0.15, 0)))
	if cams:
		cams.snap()
	logger.reset_run()


func _unhandled_input(event: InputEvent) -> void:
	for i in range(1, 10):
		if event.is_action_pressed("zone_%d" % i):
			teleport_to_zone(i)
	if event.is_action_pressed("pause") and ResourceLoader.exists("res://ui/hub.tscn"):
		get_tree().change_scene_to_file("res://ui/hub.tscn")
		return
	if event.is_action_pressed("reset_car"):
		teleport_to_zone(current_zone)
	elif not Game.dev_keys():
		return
	elif event.is_action_pressed("wet_toggle"):
		set_wet(not wet)
	elif event.is_action_pressed("time_of_day"):
		var i := Atmosphere.ORDER.find(time_of_day)
		set_time_of_day(Atmosphere.ORDER[(i + 1) % Atmosphere.ORDER.size()])
	elif event.is_action_pressed("car_state_cycle"):
		car_state = (car_state + 1) % CAR_STATES.size()
		car.set_all_condition(CAR_STATES[car_state][1])


func set_wet(on: bool) -> void:
	wet = on
	if car:
		car.surface_multiplier = TrackKit.SURFACES["wet"] if on else 1.0
	set_time_of_day(time_of_day)


func set_time_of_day(name: String) -> void:
	time_of_day = name
	var we: WorldEnvironment = get_node_or_null("WorldEnvironment")
	var sun: DirectionalLight3D = get_node_or_null("Sun")
	if we == null or sun == null:
		return
	var p := Atmosphere.apply(we.environment, sun, name)
	if wet:
		we.environment.fog_density *= 2.2
	for l in _lamps:
		l.visible = p.night
	if car:
		car.set_lights(p.night)


func car_state_name() -> String:
	return CAR_STATES[car_state][0]


func _on_trigger(body: Node3D, area: Area3D) -> void:
	if body != car:
		return
	logger.on_trigger(area.get_meta("zone"), area.get_meta("kind"), car, self)


# =============================================================================
# World
# =============================================================================

func _environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.55, 0.8)
	sm.sky_horizon_color = Color(0.85, 0.8, 0.7)
	sm.ground_horizon_color = Color(0.7, 0.65, 0.55)
	sm.ground_bottom_color = Color(0.3, 0.28, 0.25)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.8, 0.68)
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.3
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	Atmosphere.apply(env, sun, time_of_day)


func _ground() -> void:
	var g := kit.box(Vector3(0, -0.5, -300), Vector3(3000, 1.0, 3000), Color(0.30, 0.33, 0.22), "asphalt")  # run-off stays full grip so zone tests are clean
	g.name = "Ground"
	# A grid of faint lines so speed reads on the low-res screen.
	for i in range(-30, 31):
		kit.paint(Vector3(i * 40.0, 0, -300), Vector2(0.2, 2400), Color(0.36, 0.39, 0.27))
		kit.paint(Vector3(0, 0, -300 + i * 40.0), Vector2(2400, 0.2), Color(0.36, 0.39, 0.27))


func _spawn(zone: int, pos: Vector3, yaw := 0.0) -> void:
	spawns[zone] = [pos, yaw]
	kit.sign_post(pos + Vector3(-7, 0, 4), "%d  %s" % [zone, ZONE_NAMES[zone]], yaw)


# 1 — 1.4 km straight plus a 200 m braking box.
func _zone_drag() -> void:
	kit.box(Vector3(0, 0.01, -700), Vector3(14, 0.02, 1440), ASPHALT, "asphalt")
	kit.box(Vector3(0, 0.012, -1500), Vector3(14, 0.02, 200), Color(0.3, 0.27, 0.22), "asphalt")
	for z in range(0, 1401, 100):
		kit.paint(Vector3(0, 0.02, -z), Vector2(14, 0.4), PAINT if z % 500 else YELLOW)
	for z in range(1400, 1601, 10):
		kit.paint(Vector3(-6.5, 0.02, -z), Vector2(1, 0.3), YELLOW)
		kit.paint(Vector3(6.5, 0.02, -z), Vector2(1, 0.3), YELLOW)
	# Sodium street lamps on the first 300 m (visible at night, F9).
	for z in range(20, 321, 50):
		for side in [-1.0, 1.0]:
			var lp := Vector3(8.5 * side, 0, -z)
			kit.box(lp + Vector3(0, 3.5, 0), Vector3(0.18, 7.0, 0.18), Color(0.25, 0.25, 0.25), "concrete")
			kit.box(lp + Vector3(-1.2 * side, 7.0, 0), Vector3(2.6, 0.12, 0.3), Color(0.25, 0.25, 0.25), "", Basis(), false)
			kit.box(lp + Vector3(-2.2 * side, 6.9, 0), Vector3(0.5, 0.08, 0.3), Color(1.0, 0.65, 0.25), "", Basis(), false).material_override = RetroMaterials.solid(Color(1.0, 0.6, 0.2), 4.0)
			var l := OmniLight3D.new()
			l.position = lp + Vector3(-2.2 * side, 6.6, 0)
			l.light_color = Color(1.0, 0.62, 0.25)
			l.light_energy = 5.0
			l.omni_range = 22.0
			l.omni_attenuation = 1.2
			l.visible = false
			add_child(l)
			_lamps.append(l)
	kit.trigger(Vector3(0, 0, -2), Vector3(14, 3, 1), 1, "start")
	kit.trigger(Vector3(0, 0, -1600), Vector3(14, 3, 1), 1, "end")
	_spawn(1, Vector3(0, 0, 0))


# 2 — 30 m radius skidpad.
func _zone_skidpad() -> void:
	var c := Vector3(200, 0, -200)
	kit.box(c + Vector3(0, 0.01, 0), Vector3(90, 0.02, 90), ASPHALT, "asphalt")
	kit.ring(c, 30.0, PAINT, 96)
	kit.ring(c, 26.5, YELLOW, 80)
	kit.ring(c, 33.5, YELLOW, 110)
	kit.trigger(c + Vector3(30, 0, 0), Vector3(8, 3, 1), 2, "lap")
	_spawn(2, c + Vector3(30, 0, 25))


# 3 — 20 m drift circle with wide run-off.
func _zone_drift() -> void:
	var c := Vector3(200, 0, -400)
	kit.box(c + Vector3(0, 0.01, 0), Vector3(80, 0.02, 80), ASPHALT, "asphalt")
	kit.ring(c, 20.0, PAINT, 72)
	kit.trigger(c + Vector3(20, 0, 0), Vector3(10, 3, 1), 3, "lap")
	_spawn(3, c + Vector3(20, 0, 30))


# 4 — six cones, 18 m apart.
func _zone_slalom() -> void:
	var x := -100.0
	kit.box(Vector3(x, 0.01, -60), Vector3(16, 0.02, 320), ASPHALT, "asphalt")
	for i in 6:
		kit.cone(Vector3(x, 0.02, -100 - 18.0 * i))
	kit.trigger(Vector3(x, 0, -95), Vector3(16, 3, 1), 4, "start")
	kit.trigger(Vector3(x, 0, -100 - 18.0 * 5 - 10), Vector3(16, 3, 1), 4, "end")
	_spawn(4, Vector3(x, 0, 80))


# 5 — double lane change, 3.5 m offset.
func _zone_lane_change() -> void:
	var x := -180.0
	kit.box(Vector3(x, 0.01, -60), Vector3(20, 0.02, 320), ASPHALT, "asphalt")
	var gates := [[-100.0, 15.0, 0.0], [-128.5, 11.0, 3.5], [-152.5, 12.0, 0.0]]  # [start z, length, offset]
	var half := 1.25
	for g in gates:
		var z0: float = g[0]
		for k in 4:
			var z: float = z0 - g[1] * k / 3.0
			kit.cone(Vector3(x - g[2] - half - 0.3, 0.02, z))
			kit.cone(Vector3(x - g[2] + half + 0.3, 0.02, z))
	kit.trigger(Vector3(x, 0, -98), Vector3(20, 3, 1), 5, "start")
	kit.trigger(Vector3(x, 0, -168), Vector3(20, 3, 1), 5, "end")
	_spawn(5, Vector3(x, 0, 80))


# 6 — three 12 m hairpins on a 6% grade.
func _zone_hairpins() -> void:
	var h := 80.0 * 0.06
	var xs := [-350.0, -326.0, -302.0]
	kit.box(Vector3(-350, 0.01, -60), Vector3(10, 0.02, 80), ASPHALT, "asphalt")
	kit.slope(Vector3(xs[0], 0.0, -100), Vector3(xs[0], h, -180), 8.0, CONCRETE)
	kit.box(Vector3(-338, h * 0.5, -195), Vector3(32, h, 30), CONCRETE.darkened(0.1), "asphalt")
	kit.slope(Vector3(xs[1], h, -180), Vector3(xs[1], 2 * h, -100), 8.0, CONCRETE)
	kit.box(Vector3(-314, h, -85), Vector3(32, 2 * h, 30), CONCRETE.darkened(0.1), "asphalt")
	kit.slope(Vector3(xs[2], 2 * h, -100), Vector3(xs[2], 3 * h, -180), 8.0, CONCRETE)
	kit.box(Vector3(-290, 1.5 * h, -195), Vector3(32, 3 * h, 30), CONCRETE.darkened(0.1), "asphalt")
	for p in [Vector3(-338, h, -210), Vector3(-314, 2 * h, -70), Vector3(-290, 3 * h, -210)]:
		kit.box(p + Vector3(0, 0.5, 0), Vector3(32, 1.0, 0.5), KERB_RED, "concrete")
	kit.trigger(Vector3(-350, 0, -98), Vector3(10, 3, 1), 6, "start")
	kit.trigger(Vector3(-290, 3 * h, -195), Vector3(30, 3, 28), 6, "end")
	_spawn(6, Vector3(-350, 0, -40))


# 7 — paralelepípedo, 8 cm and 15 cm curbs, potholes.
func _zone_rough() -> void:
	var x := 400.0
	kit.box(Vector3(x, 0.01, -150), Vector3(10, 0.02, 340), ASPHALT, "asphalt")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1968
	var cx := 32
	var cz := 400
	var hts := PackedFloat32Array()
	hts.resize((cx + 1) * (cz + 1))
	for iz in cz + 1:
		for ix in cx + 1:
			var edge := iz == 0 or iz == cz or ix == 0 or ix == cx
			hts[iz * (cx + 1) + ix] = 0.02 if edge else 0.02 + rng.randf_range(-0.012, 0.012)
	kit.heightmap(Vector3(x, 0.0, -20), cx, cz, 0.25, hts, Color(0.5, 0.46, 0.4), "cobble")
	kit.box(Vector3(x, 0.04, -140), Vector3(10, 0.08, 0.3), KERB_RED, "concrete")
	kit.box(Vector3(x, 0.075, -170), Vector3(10, 0.15, 0.3), KERB_RED, "concrete")
	# Pothole slab: 10 cm tiles with some missing.
	kit.wedge(Vector3(x, 0.0, -195), 0.0, 1.5, 10, 0.10, CONCRETE)
	for iz in 30:
		for ix in 5:
			var hole := (iz % 5 == 2 and ix == (iz / 5) % 5) or (iz % 7 == 4 and ix == 4 - (iz / 7) % 5)
			if not hole:
				kit.box(Vector3(x - 4 + ix * 2.0, 0.05, -197.5 - iz * 2.0), Vector3(2.0, 0.10, 2.0), CONCRETE.darkened(0.05 * ((ix + iz) % 2)), "asphalt")
	kit.wedge(Vector3(x, 0.0, -256.5), PI, 1.5, 10, 0.10, CONCRETE)
	kit.trigger(Vector3(x, 0, -18), Vector3(10, 3, 1), 7, "start")
	kit.trigger(Vector3(x, 0, -262), Vector3(10, 3, 1), 7, "end")
	_spawn(7, Vector3(x, 0, 60))


# 8 — 0.5, 1 and 2 m ramps, then a 4 m viaduct drop.
func _zone_jumps() -> void:
	var x := -550.0
	kit.box(Vector3(x, 0.01, -260), Vector3(12, 0.02, 760), ASPHALT, "asphalt")
	kit.wedge(Vector3(x, 0.02, -100), 0.0, 3.0, 6, 0.5, YELLOW)
	kit.wedge(Vector3(x, 0.02, -220), 0.0, 5.5, 6, 1.0, YELLOW)
	kit.wedge(Vector3(x, 0.02, -360), 0.0, 10.0, 6, 2.0, YELLOW)
	kit.slope(Vector3(x, 0.0, -480), Vector3(x, 4.0, -540), 10.0, CONCRETE)
	kit.box(Vector3(x, 2.0, -570), Vector3(10, 4.0, 60), CONCRETE.darkened(0.1), "asphalt")
	kit.paint(Vector3(x, 4.0, -598), Vector2(10, 0.5), YELLOW)
	kit.trigger(Vector3(x, 0, -90), Vector3(12, 4, 1), 8, "start")
	kit.trigger(Vector3(x, 0, -640), Vector3(12, 4, 1), 8, "end")
	_spawn(8, Vector3(x, 0, 40))


# 9 — wall, barrels and parked dummies (800 kg small car, 1,900 kg utility wagon).
func _zone_contact() -> void:
	var c := Vector3(450, 0, -500)
	kit.box(c + Vector3(0, 0.01, 0), Vector3(70, 0.02, 90), ASPHALT, "asphalt")
	kit.box(c + Vector3(0, 0.75, -40), Vector3(70, 1.5, 1.0), CONCRETE, "concrete")
	kit.box(c + Vector3(-35, 0.75, 0), Vector3(1.0, 1.5, 80), CONCRETE, "concrete")
	kit.box(c + Vector3(35, 0.75, 0), Vector3(1.0, 1.5, 80), CONCRETE, "concrete")
	kit.dummy_car(c + Vector3(-12, 0, -10), Vector3(1.55, 1.1, 4.0), 800.0, Color(0.3, 0.55, 0.75), "DummySmall")
	kit.dummy_car(c + Vector3(12, 0, -10), Vector3(1.9, 1.4, 4.9), 1900.0, Color(0.2, 0.35, 0.2), "DummyWagon")
	for i in 6:
		kit.barrel(c + Vector3(-3 + (i % 3) * 1.0, 0, -20 - (i / 3) * 1.0))
	kit.trigger(c + Vector3(0, 0, 20), Vector3(70, 3, 1), 9, "start")
	_spawn(9, c + Vector3(0, 0, 38))
