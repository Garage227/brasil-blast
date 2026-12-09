class_name Helicopter
extends Node3D
## The Major's helicopter, "Gavião 01": a boss that hunts the player along the district path.
## An original Huey-style utility helicopter built in code (no third-party model, no real
## markings). It cycles through set moves and only the hover is a long, fair shot:
##   hover    ahead of you, low (9-13 m), nose toward you, door gun working: the window for the hood MG
##   overfly  climbs over you from behind with the door gun out: hard to hit, it's the threat
##   rockets  (below 2/3 hp) climbs far ahead, dives and lays a salvo across the road, pulls up
## Below 1/3 hp it smokes and hovers lower and longer. At 0 it spins down and burns on the road.
## Bullets reach it through `Helicopter.of(collider)`; rockets splash it; aim assist and rocket
## lock look in the "helicopters" group.

signal destroyed
signal phase_changed(phase: int)     ## 1 → 2 at 2/3 hp (rockets), 2 → 3 at 1/3 hp (smoking)
signal move_started(move: String)

const MAX_HP := 1000.0
const HOVER_BREAK := 320.0     ## damage taken in one hover before it breaks off early (no free kills)

var district: District
var target: BBVehicle
var hp := MAX_HP
var is_wrecked := false
var team := 2
var phase := 1
var move := "approach"
var hard := 1.0                 ## difficulty scale for the door gun (accuracy and damage)
var gun_enabled := true

var vel := Vector3.ZERO
var _t := 0.0                   ## time in the current move
var _move_len := 6.0
var _lat := 0.0
var _rng := RandomNumberGenerator.new()
var _burst := 0
var _burst_cd := 1.5
var _shot_cd := 0.0
var _salvo := 0
var _salvo_cd := 0.0
var _rotor: Node3D
var _blades: Node3D
var _disc: MeshInstance3D
var _tail_rotor: Node3D
var _body: StaticBody3D
var _model: Node3D
var _snd: AudioStreamPlayer3D
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _rotor_rate := 1.0          ## rev/s of the main rotor (falls during the crash)
var _fall_spin := 0.0
var _hits_flash := 0.0
var _last_hover_s := -1.0e9
var _prev_slot := Vector3.INF
var _slot_vel := Vector3.ZERO
var shots_at_player := 0
var hits_on_player := 0
var hover_time := 0.0           ## seconds spent in hover (for tests and tuning)
var _hover_dmg := 0.0
var dmg_by_move := {}           ## {move: damage taken}, for tuning
var hovers := 0


static func of(o: Variant) -> Helicopter:
	if not is_instance_valid(o):
		return null
	var n := o as Node
	while n:
		if n is Helicopter:
			return n
		n = n.get_parent()
	return null


func _ready() -> void:
	add_to_group("helicopters")
	_rng.randomize()
	_model = build_model()
	add_child(_model)
	_rotor = _model.get_node("Rotor")
	_blades = _rotor.get_node("Blades")
	_disc = _rotor.get_node("Disc")
	_tail_rotor = _model.get_node("TailRotor")
	_body = StaticBody3D.new()
	_body.collision_layer = 4
	_body.collision_mask = 0
	add_child(_body)
	# Generous boxes: the cabin and the boom. A helicopter should be fair to hit with a hood gun.
	for b in [[Vector3(0, 1.15, -0.2), Vector3(3.2, 2.9, 6.6)], [Vector3(0, 2.0, 5.8), Vector3(1.2, 1.4, 6.0)],
			[Vector3(0, 2.9, 8.9), Vector3(0.6, 1.9, 1.4)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.position = b[0]
		_body.add_child(cs)
	_snd = AudioStreamPlayer3D.new()
	_snd.bus = "Engines"
	_snd.unit_size = 34.0
	_snd.max_distance = 700.0
	_snd.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	var st: AudioStream = load("res://audio/heli_rotor.ogg") if ResourceLoader.exists("res://audio/heli_rotor.ogg") else null
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	_snd.stream = st
	_snd.volume_db = 4.0
	add_child(_snd)
	if st:
		_snd.play()


## Start somewhere behind the player, high, already flying.
func place_behind(s: float) -> void:
	var p := district.point_at(maxf(s - 160.0, 0.0), 0.0) + Vector3.UP * 38.0
	global_position = p
	vel = district.forward_at(s) * 30.0
	_set_move("approach")


# ------------------------------------------------------------------ damage

func apply_hit(amount: float, at: Vector3, attacker: Node = null, _heavy := false, blast := false) -> void:
	if is_wrecked or amount <= 0.0:
		return
	# Rockets and shells splash an armoured airframe: they count, but the guns do the work.
	var dmg := amount * (0.6 if blast else 1.0)
	hp -= dmg
	var key := move + ("_blast" if blast else "")
	dmg_by_move[key] = float(dmg_by_move.get(key, 0.0)) + dmg
	if move == "hover":
		_hover_dmg += dmg
	_hits_flash = 0.08
	if hp < MAX_HP * 2.0 / 3.0 and phase == 1:
		phase = 2
		phase_changed.emit(2)
	if hp < MAX_HP / 3.0 and phase == 2:
		phase = 3
		phase_changed.emit(3)
		_start_smoke()
	if hp <= 0.0:
		_die(attacker)


func _start_smoke() -> void:
	_smoke = Effects.smoke_column()
	_smoke.position = Vector3(0, 2.6, 1.6)
	_model.add_child(_smoke)
	_smoke.emitting = true


func _die(_attacker: Node) -> void:
	is_wrecked = true
	hp = 0.0
	# Fall off to the side of the road, away from the car, and shed most of the speed: the
	# crash happens beside you, not on your bonnet.
	var s_here := district.offset_of(global_position)
	var car_lat := district.lateral_of(target.global_position, s_here) if target else 0.0
	vel = vel * 0.35 + district.right_at(s_here) * (-signf(car_lat) if absf(car_lat) > 0.5 else 1.0) * 7.0
	remove_from_group("helicopters")
	_body.collision_layer = 0
	_set_move("falling")
	if _smoke == null:
		_start_smoke()
	_fire = Effects.engine_fire()
	_fire.position = Vector3(0, 2.4, 1.2)
	_model.add_child(_fire)
	_fire.emitting = true
	Effects.explosion(get_parent(), global_position + Vector3.UP * 2.4, 0.9)
	Sfx.at("explosion", global_position, 6.0, 0.05)
	print("HELI_DOWN hovers=", hovers, " hover_time=", snappedf(hover_time, 0.1), " dmg=", dmg_by_move,
		" door_gun=", hits_on_player, "/", shots_at_player)
	destroyed.emit()


# ------------------------------------------------------------------ flight

func _set_move(m: String) -> void:
	move = m
	_t = 0.0
	_burst_cd = 0.8
	match m:
		"approach":
			_move_len = 9.0
		"hover":
			_move_len = (8.5 if phase < 3 else 10.5)
			_hover_dmg = 0.0
			hovers += 1
			_lat = [-4.0, 4.0][_rng.randi() % 2]
			_last_hover_s = _player_s()
		"overfly":
			_move_len = 6.5
			_lat = [-7.0, 7.0][_rng.randi() % 2]
		"rockets":
			_move_len = 9.0
			_salvo = 4
			_salvo_cd = 0.0
		"climb":
			_move_len = 3.5
	move_started.emit(m)


func _next_move() -> void:
	match move:
		"approach", "overfly":
			_set_move("hover")
		"hover":
			_set_move("rockets" if phase >= 2 and _rng.randf() < 0.6 else "overfly")
		"rockets":
			_set_move("climb")
		"climb":
			_set_move("hover")
		_:
			_set_move("hover")


func _player_s() -> float:
	return district.offset_of(target.global_position) if target and is_instance_valid(target) else 0.0


## Where the helicopter wants to be this frame for its move (world space), and what it looks at.
func _slot() -> Array:
	var ps := _player_s()
	var pv: float = maxf(target.linear_velocity.dot(district.forward_at(ps)), 0.0) if target else 0.0
	var k := clampf(_t / maxf(_move_len, 0.1), 0.0, 1.0)
	var look := target.global_position if target else global_position + Vector3.FORWARD
	var s := ps
	var lat := 0.0
	var h := 30.0
	match move:
		"approach":
			s = ps - 90.0 + 150.0 * k
			h = 34.0 - 14.0 * k
			look = global_position + vel
		"hover":
			# Ahead of the car at a distance that grows a little with speed, low, swaying.
			s = ps + clampf(36.0 + pv * 0.6, 38.0, 60.0)
			lat = _lat + sin(_t * 0.9) * 2.5
			h = (12.0 if phase < 3 else 9.0) + sin(_t * 1.3) * 1.2
		"overfly":
			# Swing back over you from the front, door side toward the car.
			s = ps + 70.0 - 120.0 * k
			lat = _lat
			h = 19.0
			look = global_position + district.forward_at(ps) * 10.0
		"rockets":
			if k < 0.4:
				s = ps + 170.0
				h = 30.0
			else:
				s = ps + 170.0 - 110.0 * (k - 0.4) / 0.6
				h = 30.0 - 14.0 * (k - 0.4) / 0.6
		"climb":
			s = ps + 40.0
			lat = 9.0 * signf(_lat if _lat != 0.0 else 1.0)
			h = 32.0
	s = clampf(s, 0.0, district.length - 20.0)
	var p := district.point_at(s, lat) + Vector3.UP * h
	return [p, look]


func _physics_process(delta: float) -> void:
	if district == null:
		return
	_t += delta
	_hits_flash = maxf(0.0, _hits_flash - delta)
	if move == "falling":
		_fall(delta)
		_spin_rotors(delta)
		return
	if _t > _move_len or (move == "hover" and _hover_dmg > HOVER_BREAK):
		_next_move()
	if move == "hover":
		hover_time += delta
	var sl := _slot()
	var want: Vector3 = sl[0]
	# The slot moves with the car: feed its velocity forward so the helicopter holds station
	# instead of trailing it by tens of metres.
	var slot_vel := Vector3.ZERO
	if _prev_slot != Vector3.INF and delta > 0.0:
		slot_vel = ((want - _prev_slot) / delta).limit_length(90.0)
	_prev_slot = want
	_slot_vel = _slot_vel.lerp(slot_vel, clampf(delta * 6.0, 0.0, 1.0))
	# Critically damped chase of the slot, with a speed cap: it flies, it doesn't teleport.
	var to := want - global_position
	var acc := to * 1.6 + (_slot_vel - vel) * 2.2
	vel += acc * delta
	var cap := 75.0
	if vel.length() > cap:
		vel = vel.normalized() * cap
	global_position += vel * delta
	# Never below the deck + 6 m (bridges, hills): the path's height under it.
	var s_here := district.offset_of(global_position)
	var floor_y := district.point_at(s_here, 0.0).y + 6.0
	if global_position.y < floor_y:
		global_position.y = floor_y
		vel.y = maxf(vel.y, 0.0)
	_orient(sl[1], acc, delta)
	_spin_rotors(delta)
	_guns(delta)


func _orient(look: Vector3, acc: Vector3, delta: float) -> void:
	var flat := look - global_position
	flat.y = 0.0
	if flat.length() < 0.5:
		return
	var yaw := atan2(-flat.x, -flat.z)
	var ny := lerp_angle(rotation.y, yaw, clampf(delta * 1.8, 0.0, 1.0))
	# Nose down into acceleration along the heading, bank into the sideways part.
	var fwd := Vector3(-sin(ny), 0, -cos(ny))
	var right := Vector3(cos(ny), 0, -sin(ny))
	var pitch := clampf(-acc.dot(fwd) * 0.012, -0.32, 0.32)
	var roll := clampf(-acc.dot(right) * 0.014, -0.45, 0.45)
	rotation = Vector3(lerpf(rotation.x, pitch, delta * 2.0), ny, lerpf(rotation.z, roll, delta * 2.0))


func _spin_rotors(delta: float) -> void:
	_blades.rotate_y(TAU * 5.2 * _rotor_rate * delta)
	_tail_rotor.rotate_x(TAU * 22.0 * _rotor_rate * delta)
	_disc.visible = _rotor_rate > 0.5
	if _snd:
		_snd.pitch_scale = clampf(0.75 + 0.25 * _rotor_rate, 0.5, 1.1)


func _fall(delta: float) -> void:
	# Tail rotor gone: it spins up, noses down and drops, still carrying some of its speed.
	_fall_spin = minf(_fall_spin + delta * 3.0, 6.0)
	_rotor_rate = maxf(0.35, _rotor_rate - delta * 0.25)
	vel += Vector3.DOWN * 13.0 * delta
	vel.x *= 1.0 - 0.3 * delta
	vel.z *= 1.0 - 0.3 * delta
	global_position += vel * delta
	rotation.y += _fall_spin * delta
	rotation.x = lerpf(rotation.x, 0.35, delta)
	var s_here := district.offset_of(global_position)
	var ground := district.point_at(s_here, district.lateral_of(global_position, s_here)).y
	if global_position.y <= ground + 0.6 or _t > 9.0:
		_crash(Vector3(global_position.x, ground, global_position.z))


func _crash(at: Vector3) -> void:
	set_physics_process(false)
	var world := get_parent()
	Effects.big_explosion(world, at + Vector3.UP * 1.0, 2.6)
	Effects.crash_debris(world, at + Vector3.UP * 1.0, 400.0)
	if _snd:
		_snd.stop()
	# The burnt shell stays on the road, burning: a monument to the job.
	global_position = at
	rotation = Vector3(0.0, rotation.y, 0.25)
	_rotor_rate = 0.0
	_disc.visible = false
	_blades.rotation = Vector3(0, 0.6, 0)
	_blades.position.y -= 0.3
	burn_model(_model)
	var sm := Effects.smoke_column()
	sm.position = Vector3(0, 1.8, 0.5)
	add_child(sm)
	sm.emitting = true
	_body.collision_layer = 4
	_body.collision_mask = 0


# ------------------------------------------------------------------ guns

## Door gun: bursts at the car while it can see it, from the side door; it leads, but not perfectly.
## Rockets: a salvo laid across the road ahead of the car during the dive.
func _guns(delta: float) -> void:
	if not gun_enabled or target == null or not is_instance_valid(target) or target.is_wrecked or Feel.holding:
		return
	var world := get_parent()
	if move == "rockets" and _t > _move_len * 0.45 and _salvo > 0:
		_salvo_cd -= delta
		if _salvo_cd <= 0.0:
			_salvo_cd = 0.32
			_salvo -= 1
			_fire_rocket(world)
	var d := global_position.distance_to(target.global_position)
	if d > 140.0 or move == "rockets" or move == "approach":
		return
	_burst_cd -= delta
	if _burst <= 0:
		if _burst_cd <= 0.0:
			_burst = 8 + _rng.randi() % 5
			_shot_cd = 0.0
		return
	_shot_cd -= delta
	if _shot_cd > 0.0:
		return
	_shot_cd = 1.0 / 9.0
	_burst -= 1
	if _burst <= 0:
		_burst_cd = _rng.randf_range(2.4, 3.6) / maxf(hard, 0.5)
	var side := 1.0 if (target.global_position - global_position).dot(global_transform.basis.x) > 0.0 else -1.0
	var muzzle := global_transform * Vector3(1.35 * side, 1.0, -0.4)
	var flight := d / 320.0
	var aim := target.global_position + Vector3.UP * 0.6 + target.linear_velocity * flight * _rng.randf_range(0.3, 1.1)
	# A door gunner in a moving aircraft: wide, and wider the faster the car goes (~30-40% land).
	var spread := deg_to_rad(lerpf(2.4, 1.5, clampf(hard - 0.5, 0.0, 1.0)) + target.linear_velocity.length() * 0.03)
	var dir := (aim - muzzle).normalized()
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread)).normalized()
	var perp := dir.cross(Vector3.UP).normalized()
	if perp.length() > 0.1:
		dir = dir.rotated(perp, _rng.randf_range(-spread, spread) * 0.7).normalized()
	var end := muzzle + dir * 180.0
	var q := PhysicsRayQueryParameters3D.create(muzzle, end, 1 | 2 | 4)
	q.exclude = [_body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	shots_at_player += 1
	Sfx.at("mg_shot", muzzle, -3.0, 0.08)
	Effects.muzzle_flash(_model, Vector3(1.35 * side, 1.0, -0.4))
	if hit.is_empty():
		Effects.tracer(world, muzzle, end, Color(1.0, 0.75, 0.3))
		return
	Effects.tracer(world, muzzle, hit.position, Color(1.0, 0.75, 0.3))
	var car := WeaponSystem.vehicle_of(hit.collider)
	if car and car.team != team and not car.is_wrecked:
		car.apply_hit(4.5 * hard, hit.position, self)
		if car == target:
			hits_on_player += 1
		Effects.sparks(world, hit.position, true)
		Sfx.at("bullet_hit", hit.position, -6.0, 0.1, 0.05)
	else:
		Effects.sparks(world, hit.position, false)


func _fire_rocket(world: Node) -> void:
	var r := Rocket.new()
	r.shooter = null
	r.exclude = [_body.get_rid()]
	r.damage_mult = 0.75
	var side := 1.0 if _salvo % 2 == 0 else -1.0
	var from := global_transform * Vector3(1.4 * side, 0.6, -1.2)
	# Bracket the road a few metres ahead of the car, alternating sides.
	var lead := target.linear_velocity * 0.9
	var aim := target.global_position + lead + district.right_at(_player_s()) * side * _rng.randf_range(2.0, 5.0)
	r.dir = (aim - from).normalized()
	world.add_child(r)
	r.global_position = from
	Sfx.at("backfire", from, 0.0, 0.2)


# ------------------------------------------------------------------ model

## The Purple Haze Huey (Daniel's VietnamPOC art library, see docs/COMPLIANCE.md), baked to .res in
## art/kit/huey/ (body, main rotor, tail rotor; README "Huey"). Nose toward -z, origin at the
## cabin floor centre. Markings painted out of the skin texture; textures quantised to 48 colours.
const HUEY := "res://art/kit/huey/"
const MAST := Vector3(0.0, 1.484, 0.343)
const TAIL_HUB := Vector3(-0.349, 2.842, 9.381)

static var _huey_mats := {}


static func _huey_mat(key: String) -> Material:
	if _huey_mats.has(key):
		return _huey_mats[key]
	var m: Material
	match key:
		"glass":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.05, 0.08, 0.09, 0.72)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.metallic_specular = 0.9
			g.roughness = 0.15
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = g
		"beacon":
			m = Effects.glow(Color(1.0, 0.15, 0.1))
		_:
			var sm := ShaderMaterial.new()
			sm.shader = preload("res://art/world_tex.gdshader")
			var tex: String = {"skin": "huey_texture", "interior": "huey_interior", "rotor": "huey_mainrotor", "tail": "huey_tailrotor"}.get(key, "huey_texture")
			sm.set_shader_parameter("tex", load(HUEY + tex + ".png"))
			m = sm
	_huey_mats[key] = m
	return m


static func _huey_part(file: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh: ArrayMesh = load(HUEY + file)
	mi.mesh = mesh
	for s in mesh.get_surface_count():
		mi.set_surface_override_material(s, _huey_mat(mesh.surface_get_name(s)))
	return mi


static func build_model() -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var body := _huey_part("huey_body.res")
	body.name = "Body"
	root.add_child(body)
	# Main rotor: the whole head and both blades spin; a faint disc shows when it's at speed.
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = MAST
	root.add_child(rotor)
	var blades := Node3D.new()
	blades.name = "Blades"
	rotor.add_child(blades)
	blades.add_child(_huey_part("huey_main.res"))
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var cm := CylinderMesh.new()
	cm.top_radius = 6.3
	cm.bottom_radius = 6.3
	cm.height = 0.02
	cm.radial_segments = 32
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.08, 0.08, 0.09, 0.16)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(0, 1.47, 0)
	rotor.add_child(disc)
	# Tail rotor on the left of the fin, spinning about x.
	var tr := Node3D.new()
	tr.name = "TailRotor"
	tr.position = TAIL_HUB
	root.add_child(tr)
	tr.add_child(_huey_part("huey_tail.res"))
	var tdisc := MeshInstance3D.new()
	var tcm := CylinderMesh.new()
	tcm.top_radius = 1.28
	tcm.bottom_radius = 1.28
	tcm.height = 0.02
	tcm.radial_segments = 20
	tdisc.mesh = tcm
	tdisc.material_override = dm
	tdisc.rotation.z = PI / 2.0
	tr.add_child(tdisc)
	var search := SpotLight3D.new()
	search.name = "Searchlight"
	search.position = Vector3(0, -0.1, -2.9)
	search.rotation.x = deg_to_rad(-38.0)
	search.light_color = Color(1.0, 0.95, 0.85)
	search.light_energy = 6.0
	search.spot_range = 70.0
	search.spot_angle = 14.0
	search.shadow_enabled = false
	root.add_child(search)
	return root


## Burnt shell: every textured part goes to soot.
static func burn_model(model: Node3D) -> void:
	var soot := ShaderMaterial.new()
	soot.shader = preload("res://art/world_tex.gdshader")
	soot.set_shader_parameter("tex", load(HUEY + "huey_texture.png"))
	soot.set_shader_parameter("tint", Color(0.16, 0.14, 0.12))
	for c in model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh is ArrayMesh and mi.material_override == null:
			mi.material_override = soot
