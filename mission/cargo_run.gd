extends Node
## The staged coleta (launch review 2026-12-17, "A primeira entrega, staged"; approved 2026-12-18).
## ZoneJob runs this when the job's pickup objective has "stop": true. What it adds over the
## grey-box coleta:
##   stop to load   pull into the painted bay under STOP_KMH and hold LOAD_S: the stevedores throw
##                  a crate in (you see it fly into the car). Too fast = they wave you back.
##   cargo you see  the crates ride on the back seat (mirror, chase view) and their weight leans
##                  the car: mass + a rearward centre of mass, per crate.
##   cargo you lose a hard rear hit (or any heavy crash) knocks a crate out onto the road. Deliver
##                  all for full pay, MIN_DELIVER for part pay; fewer than that and the job is lost.
##   a patrol you   the rádio-patrulha runs its beat dark and quiet (engine only). The radio warns
##   see coming     of it, the map shows it with its sight cone, and when it sees you WITH cargo
##                  it lights up and calls a second car, which comes the other way along your
##                  route from out of sight, siren on: a pincer you can read, never a spawn in
##                  your face. Ch1 police never shoot; they box you in (brief says so).
## Canon: Concept Doc Driver layer (job, heat, tails); Pillar 2 (dropped crates are physical);
## feel targets "first contact within 20 s" and "0 callouts over aim or lane"; Mission Builder
## Manual coleta archetype (a place, a person, a pressure).
## No class_name: preload("res://mission/cargo_run.gd").

const _ITEMS := preload("res://art/item_props.gd")
const _JOB_SETS := preload("res://world/job_sets.gd")
const STOP_KMH := 15.0
const LOAD_S := 2.0
const BAY_R := 6.5
const LOSE_REAR := 6.0          ## hit points from behind that knock a crate out
const LOSE_ANY := 22.0          ## a crash this hard from any side does too
const LOSE_CD := 1.2
const SPOT_R := 62.0
const SPOT_HALF := deg_to_rad(52.0)
const SPOT_S := 0.7             ## seconds in sight before it calls it in
const PINCER_DELAY := 3.5
const WARN_AT := 7.0            ## seconds into the run when Seu Dito mentions the patrol

var job: Node                   ## ZoneJob
var run: Node
var kg_each := 120.0
var secs_each := 30.0
var total := 3
var min_deliver := 2
var cargo := 0                  ## crates in the car now
var loaded := 0                 ## crates taken on so far
var crates_lost := 0
var load_t := 0.0
var unload := false             ## at the drop: the same stop, crates come off
var spotted := false
var pincer_sent := false
var _load_m := ""
var _cd := 0.0
var _seen := {}                 ## patrol -> seconds in sight
var _pincer_t := -1.0
var _cargo_node: Node3D
var _com0 := Vector3.ZERO
var _warned := false
var _ray: PhysicsRayQueryParameters3D


func setup(pk: Dictionary) -> void:
	kg_each = float(pk.get("kg_each", kg_each))
	secs_each = float(pk.get("seconds_each", secs_each))
	total = (pk.get("markers", []) as Array).size()
	min_deliver = int(pk.get("min_deliver", mini(2, total)))
	var p: BBVehicle = run.player
	_com0 = p.center_of_mass
	p.hit_taken.connect(_on_hit)
	_cargo_node = Node3D.new()
	_cargo_node.name = "Cargo"
	p.add_child(_cargo_node)


## Where the car stops for marker m: the set's painted bay, else the marker itself.
func bay(m: String) -> Vector3:
	var z: Zone = job.zone
	if z.set_live.has(m):
		return z.set_live[m].bay
	return z.zdef.marker(m)


func in_bay(pp: Vector3, m: String) -> bool:
	var b := bay(m)
	return Vector2(pp.x - b.x, pp.z - b.z).length() < BAY_R


## One tick of the pickup or drop. Returns the marker just finished ("" = none).
func tick_stop(pp: Vector3, delta: float, candidates: Array, deliver: bool) -> String:
	_cd -= delta
	_tick_patrol_eyes(delta)
	var here := ""
	for m in candidates:
		if in_bay(pp, String(m)):
			here = String(m)
			break
	if here != _load_m:
		if _load_m != "" and job.zone.set_live.has(_load_m):
			_JOB_SETS.crew_clip(job.zone.set_live[_load_m], "wave")
		_load_m = here
		load_t = 0.0
		if here != "" and job.zone.set_live.has(here):
			_JOB_SETS.crew_clip(job.zone.set_live[here], "point_at")
	if here == "":
		return ""
	var kmh: float = absf(run.player.speed) * 3.6
	if kmh > STOP_KMH:
		load_t = maxf(0.0, load_t - delta * 2.0)
		run.objective_sub = "Pare na faixa amarela  ·  menos de %d km/h" % int(STOP_KMH)
		return ""
	load_t += delta
	var bars := int(clampf(load_t / LOAD_S, 0.0, 1.0) * 4.0)
	run.objective_sub = ("Descarregando  " if deliver else "Carregando  ") + "▮".repeat(bars) + "▯".repeat(4 - bars)
	if load_t < LOAD_S:
		return ""
	load_t = 0.0
	_load_m = ""
	if job.zone.set_live.has(here):
		_JOB_SETS.crew_clip(job.zone.set_live[here], "cheer")
	if not deliver:
		_throw_in(here)
	return here


## A crate goes from the dock into the car: flies in an arc, then sits on the back seat.
func _throw_in(m: String) -> void:
	var from: Vector3 = job.zone.set_live[m].dock if job.zone.set_live.has(m) else run.player.global_position + Vector3(3, 2, 0)
	var fly := _ITEMS.node(_ITEMS.crate_mesh(), "Thrown")
	run.add_child(fly)
	fly.global_position = from
	var tw := fly.create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(run.player):
			return
		var to: Vector3 = run.player.global_transform * _seat_spot(cargo)
		fly.global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 1.6
		fly.rotation = Vector3(k * 2.5, k * 4.0, 0.0), 0.0, 1.0, 0.55)
	tw.tween_callback(fly.queue_free)
	add_cargo(1)
	loaded += 1
	Sfx.ui("pickup", -6.0)


func add_cargo(n: int) -> void:
	var p: BBVehicle = run.player
	cargo += n
	p.mass += kg_each * n
	p._mass_now += kg_each * n
	_lean()
	_draw_cargo()


func _lean() -> void:
	# The load sits behind the rear axle line: the tail squats and the nose goes light.
	run.player.center_of_mass = _com0 + Vector3(0, 0, 0.05 * cargo)


## Seat spots in the car's own frame (front is -z): two on the back seat, the third on the
## passenger seat (stacking poked through the fastback roof in the 3440 shots).
func _seat_spot(i: int) -> Vector3:
	var mp := GunArt.mounts(run.player)
	var rz := float((mp.roof as Vector3).z) + 0.35
	var y := float(mp.belt_y) - 0.18      # Opala (PR 25): higher, so the load shows through the rear glass
	var spots := [Vector3(-0.32, y, rz), Vector3(0.32, y, rz), Vector3(0.36, y + 0.04, rz - 0.95), Vector3(-0.32, y, rz + 0.1)]
	return spots[clampi(i, 0, spots.size() - 1)]


func _draw_cargo() -> void:
	for c in _cargo_node.get_children():
		c.queue_free()
	for i in cargo:
		var c := _ITEMS.node(_ITEMS.crate_mesh(), "Crate%d" % i)
		c.scale = Vector3.ONE * 0.8
		c.position = _seat_spot(i)
		c.rotation.y = [0.06, -0.08, 0.15, 0.0][i % 4]
		_cargo_node.add_child(c)


func _on_hit(amount: float, facing: String, _by: Node) -> void:
	if cargo <= 0 or _cd > 0.0 or unload:
		return
	if (facing == "rear" and amount >= LOSE_REAR) or amount >= LOSE_ANY:
		_cd = LOSE_CD
		shed()


## One crate out the back: a real box on the road, rolling (Pillar 2: it's there to see).
func shed() -> void:
	var p: BBVehicle = run.player
	cargo -= 1
	crates_lost += 1
	p.mass -= kg_each
	p._mass_now -= kg_each
	_lean()
	_draw_cargo()
	var rb := RigidBody3D.new()
	rb.mass = 40.0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.62, 0.48, 0.5)
	cs.shape = bs
	cs.position.y = 0.24
	rb.add_child(cs)
	rb.add_child(_ITEMS.node(_ITEMS.crate_mesh(), "Crate"))
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.set_meta("surface_name", "wood")
	run.district.add_child(rb)
	var back: Vector3 = p.global_transform.basis.z
	rb.global_position = p.global_transform * (_seat_spot(cargo) + Vector3(0, 0.4, 1.4))
	rb.linear_velocity = p.linear_velocity * 0.85 + back * randf_range(3.0, 5.0) + Vector3.UP * randf_range(2.0, 3.5)
	rb.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	rb.add_collision_exception_with(p)
	get_tree().create_timer(30.0).timeout.connect(rb.queue_free)
	Sfx.at("crash_heavy_2", rb.global_position, -4.0)
	run.hud.flair("CAIXOTE NA PISTA!")
	run.hud.toast("Perdeu um caixote: %d no carro" % cargo, 2.5)
	run.radio("crate_lost")


## Can the job still pay? Crates in the car plus crates still waiting at the doors.
func still_viable(left: int) -> bool:
	return cargo + left >= min_deliver


# ---------------------------------------------------------------- the patrol

## Called by ZoneJob for each rádio-patrulha it spawns: dark and quiet until it sees you.
func quiet_patrol(e: BBVehicle) -> void:
	var au := e.get_node_or_null("CarAudio")
	if au:
		au.set("siren_quiet", true)


func _wake(e: BBVehicle) -> void:
	var au := e.get_node_or_null("CarAudio")
	if au:
		au.set("siren_quiet", false)


func _tick_patrol_eyes(delta: float) -> void:
	if not _warned and run.t >= WARN_AT:
		_warned = true
		run.radio("patrol_warn")
	if _pincer_t >= 0.0:
		_pincer_t -= delta
		if _pincer_t < 0.0:
			_pincer()
	if spotted or job._alarm:
		if not spotted:
			spotted = true            # bumped into it instead: everyone wakes up
			for e in job._patrols:
				if is_instance_valid(e):
					_wake(e)
		return
	if cargo <= 0:
		return
	var pp: Vector3 = run.player.global_position
	for e in job._patrols:
		if not is_instance_valid(e) or e.is_wrecked:
			continue
		var to: Vector3 = pp - e.global_position
		to.y = 0.0
		var fwd: Vector3 = -e.global_transform.basis.z
		fwd.y = 0.0
		var sees := to.length() < SPOT_R and fwd.angle_to(to) < SPOT_HALF and _clear_line(e.global_position, pp, e)
		_seen[e] = (float(_seen.get(e, 0.0)) + delta) if sees else maxf(0.0, float(_seen.get(e, 0.0)) - delta * 0.5)
		if float(_seen[e]) >= SPOT_S:
			_spot(e)
			return


func _clear_line(a: Vector3, b: Vector3, e: BBVehicle) -> bool:
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = 1
	_ray.from = a + Vector3.UP * 1.3
	_ray.to = b + Vector3.UP * 1.0
	_ray.exclude = [e.get_rid(), run.player.get_rid()]
	var hit: Dictionary = run.get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.is_empty() or hit.collider is BBVehicle


func _spot(e: BBVehicle) -> void:
	spotted = true
	job._alarm = true
	run.heat = maxi(run.heat, 1)
	_wake(e)
	var a: AIDriver = run.ai[e]
	a.mode = "pursue"
	a.can_shoot = job.def.tier >= 2
	e.set_lights(true)
	Sfx.at("siren", e.global_position, 2.0)
	run.hud.callout("SUJOU!", "A patrulha viu a carga e chamou reforço", false)
	run.radio("spotted")
	_pincer_t = PINCER_DELAY


## The second car: ahead on your route to the next stop, out of sight, coming the other way with
## its siren on. You hear it and see it on the map before it rounds the corner.
func _pincer() -> void:
	if pincer_sent:
		return
	pincer_sent = true
	var pp: Vector3 = run.player.global_position
	var to: Vector3 = job.goal_point
	var xf := Transform3D.IDENTITY
	if to.is_finite():
		var pts: Array[Vector3] = job.zone.path_points(pp, -run.player.global_transform.basis.z, to)
		var acc := 0.0
		for i in range(1, pts.size()):
			acc += pts[i - 1].distance_to(pts[i])
			if acc >= 150.0 and not _in_view(pts[i]):
				xf = job.zone.frame_near(pts[i], pts[i - 1] - pts[i])
				break
	if xf == Transform3D.IDENTITY:
		for k in 10:
			var n: int = job.zone.random_node(job._rng, pp, 170.0)
			var at: Vector3 = job.zone.zdef.nodes[n]
			if not _in_view(at):
				xf = job.zone.frame_near(at, pp - at)
				break
	if xf == Transform3D.IDENTITY:
		return
	run.hud.toast("Outra viatura vindo pela frente!", 3.0)
	run.radio("pincer")
	# Phase 2: the second car goes through the telegraph too (siren ahead, ring on the map).
	run.telegraph.incoming("police", xf, func(f: Transform3D) -> BBVehicle:
		var e: BBVehicle = run._spawn_enemy(run._cop_kind(), 0.0, 1.75, "police", "", null, f)
		e.set_lights(true)
		var a: AIDriver = run.ai[e]
		a.mode = "pursue"
		a.can_shoot = job.def.tier >= 2
		job._patrols.append(e)
		return e, 2.5)


func _in_view(p: Vector3) -> bool:
	var cam := run.get_viewport().get_camera_3d()
	if cam == null:
		return false
	if p.distance_to(cam.global_position) > 200.0 or not cam.is_position_in_frustum(p + Vector3.UP):
		return false
	return _clear_line(cam.global_position - Vector3.UP * 1.0, p, run.player)


## For the map: each quiet patrol's position, heading and sight (HUD draws the cone).
func cones() -> Array:
	var out := []
	if spotted:
		return out
	for e in job._patrols:
		if is_instance_valid(e) and not e.is_wrecked:
			var f: Vector3 = -e.global_transform.basis.z
			out.append({"pos": e.global_position, "fwd": Vector2(f.x, f.z).normalized(), "range": SPOT_R, "half": SPOT_HALF})
	return out
