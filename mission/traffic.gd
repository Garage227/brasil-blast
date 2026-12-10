class_name Traffic
extends Node
## Civilian traffic around the player: buses, stake-bed trucks, vans, pickups, cabs and family
## cars cruising their lanes. Cars are spawned ahead (and a few behind) inside a window that
## moves with the player, follow the car in front or change lane, and are recycled once they
## fall far behind. Every 0.1 s it publishes [car, s, lateral, speed, team] for all vehicles to
## District.traffic_info, which the AI uses to steer round slow traffic.
## Civilians are team 4: the HUD doesn't mark them, but bullets, mines and rams all count.

const TEAM := 4
const _MOODS := preload("res://mission/traffic_moods.gd")
const _STIM := preload("res://mission/stimuli.gd")
## kind -> body, physics and behaviour. size = (width, height, length).
const KINDS := {
	"bus": {"model": "bus", "size": Vector3(2.45, 3.0, 10.4), "wb": 5.5, "track": 2.0, "mass": 9000.0,
		"com": 1.0, "wheel": 0.5, "kmh": [48, 60], "weight": 2,
		"colours": [Color(0.78, 0.16, 0.12), Color(0.14, 0.34, 0.66), Color(0.18, 0.52, 0.30), Color(0.92, 0.55, 0.10)]},
	"truck": {"model": "truck", "size": Vector3(2.3, 2.9, 7.2), "wb": 4.2, "track": 1.9, "mass": 6500.0,
		"com": 0.95, "wheel": 0.48, "kmh": [45, 62], "weight": 2,
		"colours": [Color(0.16, 0.30, 0.62), Color(0.72, 0.14, 0.10), Color(0.20, 0.48, 0.24), Color(0.92, 0.70, 0.12), Color(0.85, 0.85, 0.80)]},
	"van": {"model": "van", "size": Vector3(1.8, 2.0, 4.1), "wb": 2.4, "track": 1.4, "mass": 1500.0,
		"com": 0.6, "wheel": 0.33, "kmh": [55, 72], "weight": 3,
		"colours": [Color(0.40, 0.62, 0.80), Color(0.80, 0.22, 0.15), Color(0.80, 0.70, 0.45), Color(0.30, 0.55, 0.35)]},
	"pickup": {"model": "pickup", "size": Vector3(1.85, 1.6, 5.1), "wb": 2.9, "track": 1.5, "mass": 1600.0,
		"com": 0.55, "wheel": 0.36, "kmh": [60, 80], "weight": 3,
		"colours": [Color(0.75, 0.30, 0.10), Color(0.25, 0.40, 0.55), Color(0.85, 0.82, 0.70), Color(0.35, 0.30, 0.25)]},
	"cab": {"model": "cab", "size": Vector3(1.8, 1.4, 4.6), "wb": 2.7, "track": 1.42, "mass": 1250.0,
		"com": 0.48, "wheel": 0.33, "kmh": [70, 90], "weight": 4, "colours": [Color(0.95, 0.80, 0.12)]},
	"sedan": {"model": "sedan", "size": Vector3(1.8, 1.4, 4.6), "wb": 2.7, "track": 1.42, "mass": 1250.0,
		"com": 0.48, "wheel": 0.33, "kmh": [62, 85], "weight": 3,
		"colours": [Color(0.62, 0.78, 0.82), Color(0.85, 0.80, 0.62), Color(0.45, 0.55, 0.30), Color(0.70, 0.35, 0.40), Color(0.88, 0.88, 0.85)]},
	"besouro": {"model": "besouro_civ", "size": Vector3(1.6, 1.45, 4.0), "wb": 2.4, "track": 1.3, "mass": 820.0,
		"com": 0.48, "wheel": 0.32, "kmh": [58, 78], "weight": 4,
		"colours": [Color(0.95, 0.55, 0.15), Color(0.30, 0.65, 0.85), Color(0.92, 0.90, 0.80), Color(0.85, 0.25, 0.30), Color(0.55, 0.75, 0.35)]},
	"wagon": {"model": "wagon", "size": Vector3(1.8, 1.5, 4.7), "wb": 2.75, "track": 1.42, "mass": 1350.0,
		"com": 0.5, "wheel": 0.33, "kmh": [60, 80], "weight": 2,
		"colours": [Color(0.55, 0.40, 0.25), Color(0.80, 0.78, 0.70), Color(0.35, 0.45, 0.60)]},
}

var run: Node                       ## RunController (player, district, cams)
var district: District
var target_count := 16
var window_ahead := 700.0
var window_behind := 200.0
var cars: Array[BBVehicle] = []
var drivers := {}                   ## BBVehicle -> AIDriver
var base_kmh := {}                  ## BBVehicle -> preferred speed
var _wreck_t := {}
var _tick := 0.0
var _rng := RandomNumberGenerator.new()
var _bag: Array = []
var _tunings := {}
var _passed := {}                   ## big rigs that already roared past the player
var moods: RefCounted                ## mission/traffic_moods.gd: alert, panic, abandon, furious, yield


func _start_moods(is_zone: bool) -> void:
	moods = _MOODS.new(self, is_zone)
	_STIM.listen(moods.hear)


func _exit_tree() -> void:
	if moods:
		_STIM.unlisten(moods.hear)


func _ready() -> void:
	_start_moods(false)
	_rng.seed = hash(district.district_id) + 77
	for k in KINDS:
		for i in KINDS[k].weight:
			_bag.append(k)
	# Sculpt every body and paint once now, so a car popping in mid-chase never hitches.
	for k in KINDS:
		var t := _tuning(k)
		var ahead := t.com_behind_front_axle()
		for c in KINDS[k].colours:
			CarArt.build(KINDS[k].model, c, -t.com_height, t.size, Vector2(-ahead, t.wheelbase - ahead)).free()
			CarArt.wheel_mesh(KINDS[k].model, c, t.wheel_radius)
	# First fill: spread along the road ahead of the start.
	var ps := district.offset_of(run.player.global_position)
	var placed := 0
	var tries := 0
	while placed < target_count and tries < 200:
		tries += 1
		if _spawn(_rng.randf_range(ps + 70.0, ps + window_ahead)):
			placed += 1


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.1
	var ps := district.offset_of(run.player.global_position)
	# Publish every vehicle's place on the road.
	var info := []
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or not car.is_inside_tree():
			continue
		var cs := district.offset_of(car.global_position)
		# Wrecks are published as parked civilians (speed 0, team 4) so drivers brake for them and
		# go round, squeezing past if they must (AIDriver._squeeze): a wreck in the Lapa narrow held
		# the player's test driver 20-40 s (loop_test lapa_comboio 2026-12-08).
		info.append([car, cs, district.lateral_of(car.global_position, cs), 0.0 if car.is_wrecked else car.speed, 4 if car.is_wrecked else car.team])
	district.traffic_info = info
	# Recycle: far behind, far ahead, or wrecked for a while.
	for car in cars.duplicate():
		var cs := district.offset_of(car.global_position)
		if car.is_wrecked:
			_wreck_t[car] = _wreck_t.get(car, 0.0) + 0.1
		if cs < ps - window_behind or cs > ps + window_ahead + 250.0 or _wreck_t.get(car, 0.0) > 20.0 \
				or cs > district.length - 60.0:
			_remove(car)
	# Top up: mostly ahead, out past the fog edge; now and then a quick one from behind.
	var tries := 0
	while cars.size() < target_count and tries < 6:
		tries += 1
		var at := _rng.randf_range(ps + 300.0, ps + window_ahead) if _rng.randf() < 0.85 else ps - _rng.randf_range(120.0, 170.0)
		_spawn(at, at < ps)
	# A bus or truck going by close and fast gets its recorded pass-by.
	for car in cars:
		if car.is_wrecked or _passed.has(car) or not car.model_kind in ["bus", "truck"]:
			continue
		var rel: Vector3 = car.global_position - run.player.global_position
		var close: float = -rel.normalized().dot(car.linear_velocity - run.player.linear_velocity)
		if rel.length() < 22.0 and close > 7.0:
			_passed[car] = true
			Sfx.at("truck_pass", car.global_position, -2.0, 0.08)
	moods.tick(0.1)
	_lod(ps)
	# Following and lane changes.
	for car in cars:
		if car.is_wrecked:
			continue
		var d: AIDriver = drivers[car]
		var me := _info_of(car, info)
		if me.is_empty():
			continue
		if moods.steer(car, d, me, info):
			continue
		# Narrows (D5): civilians go single file in the right-hand lane from 80 m before, leaving the
		# left one to overtake in, so a two-lane stretch is tight but never a rolling roadblock.
		if district.narrow_at(me[1], 80.0):
			d.lane = District.LANES[2]
		else:
			# Islands and lane drops (branches, medians): merge early and calmly, not at the kerb,
			# where cars squeezed in side by side and stopped dead (loop_test final_coronel
			# 2026-12-08: two stopped cars at the Aterro island at 3,520 m jammed the pega).
			for ahead in [30.0, 60.0, 90.0]:
				var ok := district.steer_clear(me[1] + ahead, d.lane)
				if ok != d.lane:
					d.lane = ok
					break
		var lead := _lead(me, d.lane, info, 38.0)
		var want: float = moods.want(car, base_kmh[car])
		if not lead.is_empty():
			var gap: float = lead[1] - me[1]
			var lead_kmh: float = lead[3] * 3.6
			if lead_kmh < want - 8.0 and _rng.randf() < 0.25 and not district.narrow_at(me[1], 80.0):
				var other := _free_lane(me, d.lane, info)
				if other != d.lane:
					d.lane = other
					continue
			want = minf(want, lead_kmh + clampf((gap - 14.0) * 1.5, -30.0, 15.0))
		d.cruise_kmh = maxf(0.0, want)


## Far traffic steers at a third of the rate (perf budget, AI plan): out past 140 m nobody can
## see a car hold its line for 50 ms. Anything in a mood stays at full rate.
const LOD_FAR := 140.0


func _lod(_ps: float) -> void:
	var pp: Vector3 = run.player.global_position
	for car in cars:
		if drivers.has(car):
			var far: bool = car.global_position.distance_to(pp) > LOD_FAR and moods.mood_of(car) == ""
			(drivers[car] as AIDriver).lod_every = 3 if far else 1


func _info_of(car: BBVehicle, info: Array) -> Array:
	for i in info:
		if i[0] == car:
			return i
	return []


## The nearest vehicle ahead in this lane within `reach` metres.
func _lead(me: Array, lane: float, info: Array, reach: float) -> Array:
	var best := []
	var bd := reach
	for i in info:
		if i[0] == me[0]:
			continue
		var ds: float = i[1] - me[1]
		if ds > 0.0 and ds < bd and absf(i[2] - lane) < 2.2:
			bd = ds
			best = i
	return best


func _free_lane(me: Array, lane: float, info: Array) -> float:
	# Neighbouring lane centres (a car nudged to 2.4 m round the Arcos pier used to try 2.4 - 3.5,
	# an off-lane spot checked only 30 m ahead, and swung into the pier: loop_test lapa_pega 2026-12-08).
	for cand in District.LANES:
		if absf(cand - lane) < 1.5 or absf(cand - lane) > 4.5:
			continue
		var clear := true
		for ahead in [0.0, 15.0, 30.0]:
			if district.steer_clear(me[1] + ahead, cand) != cand:
				clear = false
		if not clear:
			continue
		var free := true
		for i in info:
			var ds: float = i[1] - me[1]
			# Room beside, and nobody closing fast from behind in that lane.
			var behind := maxf(22.0, (i[3] - me[3]) * 3.5)
			if i[0] != me[0] and absf(i[2] - cand) < 2.2 and ds < 22.0 and ds > -behind:
				free = false
				break
		if free:
			return cand
	return lane


func _spawn(s: float, from_behind := false, force_kind := "", force_lane := NAN) -> bool:
	if s < 30.0 or s > district.goal_s() - 20.0:
		return false
	var kind: String = force_kind if force_kind != "" else _bag[_rng.randi() % _bag.size()]
	if from_behind and kind in ["bus", "truck"]:
		kind = "cab"
	var spec: Dictionary = KINDS[kind]
	var lane: float = District.LANES[_rng.randi() % District.LANES.size()] if is_nan(force_lane) else force_lane
	if force_kind == "" and not _clear(s, lane, spec):
		return false
	var v := BBVehicle.new()
	v.tuning = _tuning(kind)
	v.model_kind = spec.model
	var cols: Array = spec.colours
	v.body_color = cols[_rng.randi() % cols.size()]
	v.team = TEAM
	v.armour_hp = 20.0 if spec.mass < 2000.0 else 80.0
	v.chassis_hp = 70.0 if spec.mass < 2000.0 else 260.0
	v.name = "traffic_%s_%d" % [kind, _rng.randi() % 100000]
	v.set_meta("traffic_kind", kind)
	add_child(v)
	v.teleport(district.frame_at(s, lane, spec.wheel + 0.6))
	var kmh := _rng.randf_range(spec.kmh[0], spec.kmh[1])
	v.linear_velocity = district.forward_at(s) * kmh / 3.6 * 0.9
	var a := AIDriver.new()
	a.vehicle = v
	a.district = district
	a.mode = "cruise"
	a.lane = lane
	a.cruise_kmh = kmh
	a.avoid_traffic = false
	a.corner_grip = 0.6
	add_child(a)
	cars.append(v)
	drivers[v] = a
	base_kmh[v] = kmh
	v.set_lights(run.has_method("lights_on") and run.lights_on())
	_dust(v)
	return true


## Street dust on every traffic car (Rio reference doc enrichment 8): everyday cars are dull and
## dusty, so the player's and the rivals' paint stay the shiniest things on the street.
func _dust(v: Node) -> void:
	var m := v.get_node_or_null("Model") as MeshInstance3D
	if m and m.material_override is ShaderMaterial:
		(m.material_override as ShaderMaterial).set_shader_parameter("dust", _rng.randf_range(0.45, 0.85))


## Room to drop a car at (s, lane): open lane, nobody within half a length plus 12 m.
func _clear(s: float, lane: float, spec: Dictionary) -> bool:
	# Nobody is dropped into a narrow or a branch (or just before one): squeezed to two lanes,
	# a freshly spawned queue would wall the road off.
	if district.special_at(s, 80.0):
		return false
	if district.steer_clear(s, lane) != lane or district.steer_clear(s + 40.0, lane) != lane:
		return false
	# Keep clear of every other vehicle (the player and enemies too).
	for i in district.traffic_info:
		if absf(i[1] - s) < (spec.size.z * 0.5 + 12.0) and absf(i[2] - lane) < 2.6:
			return false
	for c in cars:
		var cs := district.offset_of(c.global_position)
		if absf(cs - s) < spec.size.z * 0.5 + 12.0 and absf(district.lateral_of(c.global_position, cs) - lane) < 2.6:
			return false
	return true


func _remove(car: BBVehicle) -> void:
	cars.erase(car)
	if moods:
		moods.forget(car)
	_passed.erase(car)
	if drivers.has(car):
		drivers[car].queue_free()
		drivers.erase(car)
	base_kmh.erase(car)
	_wreck_t.erase(car)
	car.queue_free()


## One tuning per kind, scaled from the hero car: mass, size, inertia, torque and brakes.
func _tuning(kind: String) -> VehicleTuning:
	if not _tunings.has(kind):
		_tunings[kind] = scaled_tuning(KINDS[kind])
	return _tunings[kind]


## A hero-car tuning rescaled to another body (traffic, and enemy vans and pickups).
static func scaled_tuning(spec: Dictionary, power := 1.0) -> VehicleTuning:
	var t: VehicleTuning = load("res://data/tuning/hero_coupe.tres").duplicate(true)
	var k: float = spec.mass / (t.mass_stock + t.armour_mass)
	t.mass_stock = spec.mass
	t.armour_mass = 0.0
	t.size = spec.size
	t.wheelbase = spec.wb
	t.track_front = spec.track
	t.track_rear = spec.track
	t.com_height = spec.com
	t.wheel_radius = spec.wheel
	var sz: Vector3 = spec.size
	var m: float = spec.mass
	t.inertia = Vector3(m * (sz.y * sz.y + sz.z * sz.z) / 12.0, m * (sz.x * sz.x + sz.z * sz.z) / 12.0, m * (sz.x * sz.x + sz.y * sz.y) / 12.0)
	t.peak_torque *= k * (0.55 if m > 3000.0 else 0.8) * power
	t.brake_torque *= k
	t.arb_front *= k
	t.arb_rear *= k
	t.redline_rpm = 3600.0 if m > 3000.0 else 4800.0
	t.upshift_rpm = t.redline_rpm - 300.0
	return t
