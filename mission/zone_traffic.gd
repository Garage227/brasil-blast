class_name ZoneTraffic
extends Traffic
## Civilian traffic in a mission zone: a fixed number of cars wandering the street graph (a random
## turn at each junction), placed out of sight and recycled when far from the player. They yield
## to cars sitting in their way, crossing traffic included (ZoneRoute._blocker). No cars in yards.

var zone: Zone
const NEAR := 70.0          ## never spawn closer than this to the player
const FAR := 420.0          ## recycle beyond this


func _ready() -> void:
	_start_moods(true)
	zone = district as Zone
	_rng.seed = hash(zone.zone_id) + 77
	for k in KINDS:
		for i in KINDS[k].weight:
			_bag.append(k)
	for k in KINDS:
		var t := _tuning(k)
		var ahead := t.com_behind_front_axle()
		for c in KINDS[k].colours:
			CarArt.build(KINDS[k].model, c, -t.com_height, t.size, Vector2(-ahead, t.wheelbase - ahead)).free()
			CarArt.wheel_mesh(KINDS[k].model, c, t.wheel_radius)
	var tries := 0
	while cars.size() < target_count and tries < 200:
		tries += 1
		_spawn_zone()


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.1
	# Publish every vehicle in place: routes keep a reference to this very array.
	var info: Array = zone.traffic_info
	info.clear()
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked or not car.is_inside_tree():
			continue
		info.append([car, 0.0, 0.0, car.speed, car.team])
	var pp: Vector3 = run.player.global_position
	for car in cars.duplicate():
		if car.is_wrecked:
			_wreck_t[car] = _wreck_t.get(car, 0.0) + 0.1
		if car.global_position.distance_to(pp) > FAR or _wreck_t.get(car, 0.0) > 20.0:
			_remove(car)
	moods.tick(0.1)
	_lod(0.0)
	for car in cars:
		if not car.is_wrecked and drivers.has(car):
			moods.drive_zone(car, drivers[car])
	var tries := 0
	while cars.size() < target_count and tries < 4:
		tries += 1
		_spawn_zone()
	for car in cars:
		if car.is_wrecked or _passed.has(car) or not car.model_kind in ["bus", "truck"]:
			continue
		var rel: Vector3 = car.global_position - pp
		var close: float = -rel.normalized().dot(car.linear_velocity - run.player.linear_velocity)
		if rel.length() < 22.0 and close > 7.0:
			_passed[car] = true
			Sfx.at("truck_pass", car.global_position, -2.0, 0.08)


func _spawn_zone() -> bool:
	var e := _rng.randi() % zone.zdef.edges.size()
	var ed: Dictionary = zone.zdef.edges[e]
	var pname: String = ed.get("profile", "street")
	if pname in ["aisle", "gate", "alley"]:
		return false
	var a := zone.zdef.nodes[ed.a]
	var b := zone.zdef.nodes[ed.b]
	var t := _rng.randf_range(0.25, 0.75)
	var p := a.lerp(b, t)
	var pp: Vector3 = run.player.global_position
	var d := p.distance_to(pp)
	if d < NEAR or d > FAR - 60.0:
		return false
	for v in get_tree().get_nodes_in_group("vehicles"):
		if (v as Node3D).global_position.distance_to(p) < 16.0:
			return false
	var kind: String = _bag[_rng.randi() % _bag.size()]
	if pname == "street" and kind in ["bus", "truck"] and _rng.randf() < 0.7:
		kind = "cab"
	var spec: Dictionary = KINDS[kind]
	var face := (b - a) * (1.0 if _rng.randf() < 0.5 else -1.0)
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
	var xf := zone.frame_near(p, face, NAN, spec.wheel + 0.6)
	v.teleport(xf)
	var kmh: float = _rng.randf_range(spec.kmh[0], spec.kmh[1]) * 0.7      # city blocks: slower than the corridors
	v.linear_velocity = -xf.basis.z * kmh / 3.6 * 0.8
	var ai_d := AIDriver.new()
	ai_d.vehicle = v
	ai_d.district = zone
	ai_d.nav = zone
	ai_d.mode = "cruise"
	ai_d.lane = ZoneDef.profile(pname).lane
	ai_d.cruise_kmh = kmh
	ai_d.avoid_traffic = true
	ai_d.corner_grip = 0.6
	add_child(ai_d)
	cars.append(v)
	drivers[v] = ai_d
	base_kmh[v] = kmh
	v.set_lights(run.has_method("lights_on") and run.lights_on())
	var m := v.get_node_or_null("Model") as MeshInstance3D      # street dust (2026-12-09), as in Traffic
	if m and m.material_override is ShaderMaterial:
		(m.material_override as ShaderMaterial).set_shader_parameter("dust", _rng.randf_range(0.45, 0.85))
	return true
