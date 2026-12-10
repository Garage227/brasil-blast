class_name AIDriver
extends Node
## Spline AI for district runs. Follows the district path with pure pursuit, slows for bends
## from the path curvature, and layers a behaviour on top:
##   cruise  — hold a lane at a set speed (traffic, targets before they are spooked)
##   flee    — like cruise, but speeds up and weaves once the player is close behind
##   escort  — ride beside a protected car; attack the player when they come near
##   pursue  — chase and ram the target (police); shoots if can_shoot
##   race    — fastest line to the end of the path (pega rival)
## Writes only the vehicle's four inputs, like PlayerDriver.

@export var vehicle: BBVehicle
var district: District
var mode := "cruise"
var target: BBVehicle            ## who to chase or shoot
var protect: BBVehicle           ## who to escort
var lane := 1.75
var cruise_kmh := 100.0
var top_kmh := 175.0
var aggression := 1.0
var can_shoot := false
var weapons: WeaponSystem
var hold := false                ## start line countdown: brakes on
var _band := 1.0               ## race rubber band factor (below 1 while leading)
var corner_grip := 0.85          ## fraction of the tyre grip the AI uses in bends
var ram := true                  ## pursue: drive into the target when close (false = sit on its tail)
var tail_gap := 14.0
## How an armed escort fights once engaged:
##   ram   — drive into the target (default, the old behaviour)
##   flank — pull alongside with the gunner's side toward the target; now and then swipe in
##   block — get in front in the target's lane, then brake-check it
## Any of them breaks off below 30% chassis and runs ahead dropping whatever it has.
var tactic := "ram"
var min_v := 0.0                 ## escort tactics never drop below this (m/s); the test player keeps its foot down
var swipe_every := Vector2(4.0, 7.0)   ## flank: seconds between swipes (the test player driver goes faster)
## Set by the enemy brain (mission/enemy_brain.gd, AI plan phase 3):
var aim_mult := 1.0                    ## persona: scales the aim error (skill, nerve under fire)
var goal_override := Vector3.INF       ## zones: drive here instead of at the target (search, cut-off)
var drag := false                       ## lead: hold him up for the mates behind (squad radio)
var tac_side := 0.0                    ## pit / box_side / flank: which side of the target (-1 left, +1 right, 0 = pick)
const RAM_CLOSE := 9.0          ## m/s: the fastest an AI rammer closes on its target at contact (about 32 km/h)
const RAM_DECEL := 4.0          ## m/s²: how hard it brakes down to that on the way in
var _tac_t := 0.0
var _tac_phase := ""
var avoid_traffic := true        ## swing round slow civilian traffic (traffic itself turns this off)
var _dodge_lat := 0.0
var _dodge_t := 0.0
var _lat_cmd := INF               ## rate-limited lateral target, so a lane swap at speed doesn't overshoot

var s := 0.0                     ## progress along the path (m)
var spooked := false
var pass_slack := -1.0      ## m/s over a slow car's speed when going round it; < 0 = no limit
var _stuck := 0.0
var _pinned := 0.0               ## seconds without real progress (wedged on the pavement, pinned by a car)
var _reverse := 0.0
var _weave_t := 0.0
var _burst := 0.0
var _rng := RandomNumberGenerator.new()
## Mission zones (2026-12-07): with `nav` set, `district` is this car's own ZoneRoute through the
## street graph, re-planned as the goal moves. Everything below runs on it unchanged.
var nav: Zone = null
var nav_dest := Vector3.INF      ## race/cruise: where to go (INF = wander the zone)
var _nav_t := 0.0
var _nav_end := Vector3.INF
var _wander := Vector3.INF
var _nav_rev := 0                        ## the zone's graph revision this route was planned on
var nav_nodes := PackedInt32Array()      ## if set: wander and flee only to these nodes (a yard)


func _ready() -> void:
	_rng.randomize()
	if vehicle:
		vehicle.ai_controlled = true
	_weave_t = _rng.randf() * 10.0


## AI cost, for the trace and F3 (AI plan phase 0): microseconds spent in every AIDriver since
## the last take_frame_us() call.
static var _frame_us := 0

static var _route_us := 0             ## zone route planning inside _frame_us (perf, AI plan)


static func take_route_us() -> int:
	var u := _route_us
	_route_us = 0
	return u


static func take_frame_us() -> int:
	var u := _frame_us
	_frame_us = 0
	return u


## Level of detail (AI plan perf): a driver this far from the camera's car steers every
## lod_every-th physics frame and keeps its inputs in between (set by Traffic for far cars).
var lod_every := 1
var _lod_i := 0
var _lod_dt := 0.0


func _physics_process(delta: float) -> void:
	if lod_every > 1:
		_lod_dt += delta
		_lod_i += 1
		if _lod_i < lod_every:
			return
		_lod_i = 0
		delta = _lod_dt
		_lod_dt = 0.0
	var t0 := Time.get_ticks_usec()
	_drive(delta)
	_frame_us += Time.get_ticks_usec() - t0


func _drive(delta: float) -> void:
	if nav and vehicle and not vehicle.is_wrecked and not hold:
		_nav_tick(delta)
	if vehicle == null or district == null:
		return
	if vehicle.is_wrecked:
		if weapons:
			weapons.fire_primary = false
		return
	s = district.offset_of(vehicle.global_position)
	var v := vehicle.linear_velocity.length()
	if hold:
		vehicle.throttle_input = 0.0
		vehicle.brake_input = 0.0      # brake at a standstill would select reverse
		vehicle.handbrake_input = true
		vehicle.steer_input = 0.0
		return
	var look := clampf(v * 0.75, 9.0, 40.0)
	var want_lat := lane
	var want_v := cruise_kmh / 3.6
	var aim: Vector3 = Vector3.ZERO
	var use_point := false
	var ram_capped := false
	var tgt_alive := target != null and is_instance_valid(target) and not target.is_wrecked
	var dist := 1.0e6
	if tgt_alive:
		dist = vehicle.global_position.distance_to(target.global_position)

	if weapons:
		weapons.fire_primary = false
	match mode:
		"flee":
			if tgt_alive and dist < 70.0:
				spooked = true
			if spooked:
				_weave_t += delta
				want_lat = lane + sin(_weave_t * 0.7) * 3.0
				want_v = (cruise_kmh + 18.0) / 3.6
				_attack(dist, delta)        # cargo has no guns, but may lay smoke
		"escort":
			# A bodyguard only goes after attackers near the car it guards; chasing one far up the
			# road leaves the escorted car to the others (loop_test 2026-12-06: the Kombi died alone).
			var guarding := protect != null and is_instance_valid(protect) and not protect.is_wrecked
			var near_charge := not guarding or (tgt_alive and target.global_position.distance_to(protect.global_position) < 110.0)
			if tgt_alive and near_charge and (dist < 85.0 * aggression or (protect == null and tactic != "ram")):
				_attack(dist, delta)
				var plan := _tactic_plan(delta)
				var tz := (vehicle.global_transform.affine_inverse() * target.global_position).z
				if plan.is_empty() and tz > 4.0:
					# He's behind us: never aim back at him (that was a U-turn into the wall).
					want_lat = lane
					want_v = maxf(target.linear_velocity.length(), min_v)
				elif plan.is_empty():
					use_point = dist < 35.0
					want_v = top_kmh / 3.6
					aim = _intercept_point()
				else:
					want_lat = plan.lat
					want_v = maxf(plan.v, min_v)
					use_point = plan.get("ram", false) or plan.has("aim")
					if plan.has("aim"):
						aim = plan.aim
					elif use_point:
						aim = _intercept_point()
			elif protect and is_instance_valid(protect) and not protect.is_wrecked:
				var ps := district.offset_of(protect.global_position)
				want_lat = lane
				var gap := ps - 12.0 - s
				want_v = protect.linear_velocity.length() + clampf(gap * 0.4, -8.0, 12.0)
			else:
				mode = "pursue"
		"pursue":
			if tgt_alive:
				var ts := district.offset_of(target.global_position)
				want_lat = clampf(district.lateral_of(target.global_position, ts), -6.0, 6.0)
				want_v = top_kmh / 3.6 if ts > s - 5.0 else 25.0 / 3.6
				if ram and dist < 40.0 and (vehicle.global_transform.affine_inverse() * target.global_position).z < 2.0:
					use_point = true
					aim = _intercept_point()
				elif not ram:
					var gap := ts - s - tail_gap
					want_v = clampf(target.linear_velocity.length() + gap * 0.5, 0.0, top_kmh / 3.6)
				_attack(dist, delta)
		"race":
			want_v = top_kmh / 3.6
			if tgt_alive and not Feel.is_player(vehicle):
				# Gentle rubber band so a pega stays a fight (rivals only: the test driver in the
				# player's car used to lift too, to 70 km/h in a Pancadaria with a brawler behind).
				# Balanced 2026-12-08 (Daniel: "rubber banding can be balanced"; canon: gentle).
				# It was 0.75..1.12, which let a rival 370 m back reel the player in at 171 km/h and
				# a leader visibly park. Now a lead you build stays mostly yours and the rival never
				# looks like it waits:
				#   rival ahead   1.00 -> 0.88 over 0..200 m (traffic only lives around the player,
				#                 so a far leader has an empty road; this pays that back, no more)
				#   rival behind  1.00 -> 1.06 over 40..140 m
				var ts := district.offset_of(target.global_position)
				var lead := s - ts
				if lead >= 0.0:
					_band = lerpf(1.0, 0.88, clampf(lead / 200.0, 0.0, 1.0))
				else:
					_band = lerpf(1.0, 1.06, clampf((-lead - 40.0) / 100.0, 0.0, 1.0))
				want_v *= _band
			want_lat = lerpf(lane, 0.0, 0.5)

	var tl := vehicle.global_transform.affine_inverse() * target.global_position if tgt_alive else Vector3.ZERO
	if tgt_alive and mode in ["pursue", "escort"] and dist < 90.0 and tl.z < 0.0 and absf(tl.x) < 3.5 and not Feel.is_player(vehicle):
		# Ram pass (2026-12-06): a ram is a shove, not a suicide run. Close in no faster than
		# RAM_CLOSE over the target's own speed, braking down to it on a comfortable curve, so a
		# car that sits slow or brakes in front isn't hit at full tilt (and the rammer survives).
		var tv := maxf(0.0, target.linear_velocity.dot(-vehicle.global_transform.basis.z))
		var cap := tv + RAM_CLOSE + sqrt(2.0 * RAM_DECEL * maxf(0.0, dist - 6.0))
		if cap < want_v:
			want_v = cap
			ram_capped = true
	want_lat = clampf(want_lat, -District.ROAD_HALF + 1.5, District.ROAD_HALF - 1.5)
	want_lat = district.steer_clear(s + look, district.steer_clear(s + 8.0, want_lat))
	if avoid_traffic and not district.traffic_info.is_empty():
		_dodge_t -= delta
		if _dodge_t > 0.0:
			want_lat = _dodge_lat
		var lat0 := want_lat
		var av := district.avoid_traffic(vehicle, s, want_lat, v)
		if pass_slack >= 0.0 and av.x != lat0:
			# Cautious passers (police with the siren on) go round slow traffic no more than
			# pass_slack m/s faster than it, so traffic still buys a fleeing driver time.
			var bc := district.blocker_cap(vehicle, s, lat0, v)
			if bc < INF:
				av.y = minf(av.y, bc + pass_slack)
		if av.x != want_lat:
			_dodge_lat = av.x
			_dodge_t = 1.2
			want_lat = av.x
			use_point = use_point and dist < 25.0
		want_v = minf(want_v, av.y)
		# Also brake for whatever sits where the car actually is (mid lane change, or aiming at a target).
		var here := district.lateral_of(vehicle.global_position, s)
		if absf(here - want_lat) > 1.2:
			want_v = minf(want_v, district.blocker_cap(vehicle, s, here, v))
		_squeeze(delta, s, here, v)
		if _squeeze_t > 0.0:
			want_lat = _squeeze_lat
			want_v = 5.0
			use_point = false
	if vehicle.team != 4 and not Feel.is_player(vehicle) and not district.traffic_info.is_empty():
		var sep := _mate_gap(s)
		if sep != 0.0:
			want_lat = clampf(want_lat + sep, -District.ROAD_HALF + 1.2, District.ROAD_HALF - 1.2)
	if _lat_cmd == INF:
		_lat_cmd = district.lateral_of(vehicle.global_position, s)
	var rate := clampf(90.0 / maxf(v, 1.0), 2.5, 8.0) * delta     # m/s sideways: slower at speed
	_lat_cmd = move_toward(_lat_cmd, want_lat, rate)
	want_lat = _lat_cmd
	if not use_point:
		aim = district.point_at(s + look, want_lat)
	# Corner speed from the bend radius ahead (v = sqrt(mu g R)).
	var r := district.min_radius(s, s + maxf(30.0, v * 2.2))
	# The rubber band reaches the bends too, or a leader limited by corner speed never eases off.
	var mu := vehicle.tuning.peak_mu * vehicle.surface_multiplier * corner_grip * (minf(_band, 1.0) if mode == "race" else 1.0)
	want_v = minf(want_v, sqrt(mu * 9.81 * r))
	# Don't drive past the end of the corridor.
	var to_end := district.length - 25.0 - s
	if mode == "race" and not Feel.is_player(vehicle):
		# Rivals lift just past the finish line, as they always have (the road runs on past it now).
		to_end = district.goal_s() + 45.0 - s
	if to_end < 60.0 and nav == null:      # a zone route is re-planned before its end instead
		want_v = minf(want_v, maxf(0.0, to_end) * 0.5)

	var local := vehicle.global_transform.affine_inverse() * aim
	var ang := atan2(local.x, -local.z)
	var steer := clampf(ang * 2.2, -1.0, 1.0)
	var fwd := vehicle.speed
	if mode == "race" and vehicle.team == 3 and not Feel.is_player(vehicle):
		want_v = _rival_nitro(want_v, ang, r, tgt_alive)
	var throttle := clampf((want_v - fwd) * 0.35, 0.0, 1.0)
	var brake := clampf((fwd - want_v) * (0.6 if ram_capped else 0.12), 0.0, 1.0)
	if absf(ang) > 1.2 and fwd > 12.0:
		brake = maxf(brake, 0.6)
		throttle = 0.0

	# Wedged for a long time (reversing hasn't freed it): put it back on the road, like a tow.
	if absf(fwd) < 3.0 and want_v > 5.0:
		_pinned += delta
	else:
		_pinned = maxf(0.0, _pinned - delta * 2.0)
	if _pinned > 8.0:
		_pinned = 0.0
		var free_lat: float = District.LANES[1] if district.lateral_of(vehicle.global_position, s) < 0.0 else District.LANES[2]
		vehicle.teleport(district.frame_at(s + 6.0, district.steer_clear(s + 6.0, free_lat), 0.9))
		_lat_cmd = free_lat
		return
	# Stuck against a wall or a car: back out for a moment.
	if _reverse > 0.0:
		_reverse -= delta
		vehicle.throttle_input = 0.0
		vehicle.brake_input = 1.0
		vehicle.steer_input = -signf(steer) if absf(steer) > 0.1 else 1.0
		vehicle.handbrake_input = false
		return
	if throttle > 0.3 and absf(fwd) < 1.5:
		_stuck += delta
		if _stuck > 1.6:
			_reverse = 1.3
			_stuck = 0.0
	else:
		_stuck = maxf(0.0, _stuck - delta)
	vehicle.steer_input = steer
	vehicle.throttle_input = throttle
	vehicle.brake_input = brake
	vehicle.handbrake_input = false


## Pega rivals carry a full bottle (nitro v2) and use it like a driver would: a tranco off the
## line, then bursts on open road when they're behind or being caught, never into a bend and
## never long enough to boil it. Returns want_v, lifted while it burns so the AI doesn't brake
## against its own nitro.
var _rival_nitro_t := 0.0
func _rival_nitro(want_v: float, ang: float, radius: float, tgt_alive: bool) -> float:
	var b := vehicle.nitro
	if b == null:
		b = vehicle.ensure_nitro(1.0)
	_rival_nitro_t = maxf(0.0, _rival_nitro_t - get_physics_process_delta_time())
	var straight := absf(ang) < 0.12 and radius > 160.0
	var behind := false
	if tgt_alive:
		var lead := district.offset_of(vehicle.global_position) - district.offset_of(target.global_position)
		behind = lead < 8.0 and lead > -160.0
	var launch := vehicle.kmh() < 45.0 and vehicle.kmh() > 5.0 and b.amount > 0.9
	if b.burning():
		b.want = straight and b.heat < 0.7 and _rival_nitro_t > 0.0
	else:
		b.want = (launch or (behind and straight and b.amount > 0.2)) and b.heat < 0.3
		if b.want:
			_rival_nitro_t = 1.0 if launch else randf_range(1.2, 2.2)
	return want_v * 1.3 if b.burning() or b.want else want_v


## Zone driving: pick the goal for the current behaviour and keep a route to it.
func _nav_tick(delta: float) -> void:
	_nav_t -= delta
	var r := district as ZoneRoute
	var stale := nav.rev != _nav_rev       # a street closed under us: re-plan now
	if r != null and _nav_t > 0.0 and not stale:
		return
	_nav_t = 0.5
	var pos := vehicle.global_position
	var want := _nav_goal()
	if r != null:
		var rs := r.offset_of(pos)
		var near_end := r.length - rs < 40.0
		var moved := want.distance_to(_nav_end) > 15.0
		var off := absf(r.lateral_of(pos, rs)) > r.half_at(rs) + 6.0
		if near_end and (nav_dest == Vector3.INF or mode == "flee") and pos.distance_to(want) < 45.0:
			_wander = Vector3.INF          # arrived: wander on (or run on) somewhere new
			want = _nav_goal()
			moved = true
		if not (near_end or moved or off or stale):
			return
	var fwd := -vehicle.global_transform.basis.z
	if vehicle.linear_velocity.length() > 3.0:
		fwd = vehicle.linear_velocity.normalized()
	var r0 := Time.get_ticks_usec()
	var nr := nav.route(pos, fwd, want)
	_route_us += Time.get_ticks_usec() - r0
	if r != null:
		r.queue_free()
	district = nr
	_nav_end = want
	_nav_rev = nav.rev


func _nav_goal() -> Vector3:
	if goal_override != Vector3.INF and mode in ["pursue", "escort"]:
		return goal_override
	var tgt_alive := target != null and is_instance_valid(target) and not target.is_wrecked
	match mode:
		"pursue":
			if tgt_alive:
				return target.global_position
		"escort":
			var guarding := protect != null and is_instance_valid(protect) and not protect.is_wrecked
			if tgt_alive and (not guarding or vehicle.global_position.distance_to(target.global_position) < 85.0 * aggression):
				return target.global_position
			if guarding:
				return protect.global_position
			if tgt_alive:
				return target.global_position
		"flee":
			if spooked and tgt_alive and _wander == Vector3.INF:
				# Run for the node furthest from the hunter, out of a handful.
				var best := -1.0
				for k in 6:
					var n := nav.random_node(_rng, Vector3.INF, 0.0, nav_nodes)
					var d := nav.zdef.nodes[n].distance_to(target.global_position)
					if d > best:
						best = d
						_wander = nav.zdef.nodes[n]
	if nav_dest != Vector3.INF and mode in ["race", "cruise"]:
		return nav_dest
	if _wander == Vector3.INF:
		_wander = nav.zdef.nodes[nav.random_node(_rng, vehicle.global_position, 120.0 if nav_nodes.is_empty() else 50.0, nav_nodes)]
	return _wander


## Held behind something that isn't moving (a wreck, a dead-stopped car) with no lane to go to:
## after 2 s, creep past it at walking pace on whichever side has room, backing off first if the
## nose is already against it. Without this a wreck in a two-lane narrow stopped drivers for good.
var _held := 0.0
var _squeeze_t := 0.0
var _squeeze_lat := 0.0

## Teammates alongside (2026-12-10): two hostiles side by side used to merge into each other
## chasing the same player. Returns a lateral nudge away from the nearest one within 6 m along
## the road and 2.8 m across, 0 when clear. Checked at 10 Hz (the list updates at 10 Hz anyway).
var _sep_t := 0.0
var _sep := 0.0
func _mate_gap(s: float) -> float:
	_sep_t -= get_physics_process_delta_time()
	if _sep_t > 0.0:
		return _sep
	_sep_t = 0.1
	_sep = 0.0
	var me := vehicle.global_position
	var here := INF
	for i in district.traffic_info:
		var c: Variant = i[0]
		if not is_instance_valid(c) or c == vehicle or i[4] != vehicle.team:
			continue
		var o: Vector3 = (c as Node3D).global_position
		if o.distance_squared_to(me) > 64.0:
			continue
		if here == INF:
			here = district.lateral_of(me, s)
		var ol: float = district.lateral_of(o, s)
		var dl := here - ol
		if absf(dl) < 2.8 and absf(district.offset_of(o) - s) < 6.0:
			var push := (2.8 - absf(dl)) * (signf(dl) if absf(dl) > 0.05 else (1.0 if vehicle.get_instance_id() > (c as Node).get_instance_id() else -1.0))
			if absf(push) > absf(_sep):
				_sep = push
	return _sep


func _squeeze(delta: float, s: float, here: float, v: float) -> void:
	if _squeeze_t > 0.0:
		_squeeze_t -= delta
		return
	var block: Array = district._blocker(vehicle, s, here, 22.0)
	if v < 1.5 and not block.is_empty() and absf(float(block[3])) < 1.0 and not hold:
		_held += delta
	else:
		_held = maxf(0.0, _held - delta * 2.0)
		return
	if _held < 2.0:
		return
	_held = 0.0
	var bl: float = block[2]
	var edge := 2.4 if district.narrow_at(s, 10.0) else District.ROAD_HALF - 1.3
	var best := INF
	for side in [signf(here - bl) if absf(here - bl) > 0.2 else 1.0, -signf(here - bl) if absf(here - bl) > 0.2 else -1.0]:
		var cand := clampf(bl + side * 2.4, -edge, edge)
		if absf(cand - bl) >= 2.0:
			best = cand
			break
	if best == INF:
		return
	_squeeze_lat = best
	_squeeze_t = 3.0
	_lat_cmd = here
	if float(block[1]) - s < 5.0:
		_reverse = 0.7       # nose on it: back off a little first


func _tactic_plan(delta: float) -> Dictionary:
	if tactic == "ram" and vehicle.health_fraction() > 0.3:
		return {}
	var ts := district.offset_of(target.global_position)
	var tl := district.lateral_of(target.global_position, ts)
	var tv := target.linear_velocity.length()
	var gap_s := ts - s
	_tac_t -= delta
	if tactic == "retreat" or vehicle.health_fraction() <= 0.3:
		# Hurt (or the brain's nerve broke): break off, run ahead and weave, let the rear devices work.
		_weave_t += delta
		return {"lat": lane + sin(_weave_t * 0.9) * 2.5, "v": minf(top_kmh / 3.6, tv + 9.0)}
	var my_lat := district.lateral_of(vehicle.global_position, s)
	if tactic in ["lead", "brake_check"]:
		return _tailed_plan(delta, tl, tv, my_lat)
	match tactic:
		"chase":
			# Close up behind in the target's lane, no contact (a shadow with intent).
			return {"lat": tl, "v": clampf(tv + (gap_s - 9.0) * 0.6, 8.0, top_kmh / 3.6)}
		"shadow":
			# Waiting for an attack turn: sit 30-50 m back in the next lane, in the mirror.
			var sl := tl + (3.5 if tl < 0.0 else -3.5)
			return {"lat": sl, "v": clampf(tv + (gap_s - 38.0) * 0.45, 6.0, top_kmh / 3.6)}
		"evade":
			# In the target's gun cone: weave out of it, away from its line, and get distance.
			_weave_t += delta
			var away := -1.0 if tl > my_lat else 1.0
			return {"lat": tl + away * (4.5 + sin(_weave_t * 1.7) * 1.5), "v": top_kmh / 3.6}
		"pit":
			# Nose level with the target's rear wheel, then steer into the rear quarter, then peel.
			var side := tac_side if tac_side != 0.0 else (1.0 if my_lat > tl else -1.0)
			tac_side = side
			var want_s := ts - 2.8                 # our nose ~2.3 m ahead of our centre: at its rear axle
			if _tac_phase == "hit":
				if _tac_t <= 0.0:
					_tac_phase = "peel"
					_tac_t = 1.4
				# Steer hard at a point just inside its rear quarter: the jab that turns it round.
				var tb := target.global_transform.basis
				var jab: Vector3 = target.global_position + tb.z * 1.2 - tb.x * side * 1.0
				return {"lat": tl, "v": tv + 3.0, "aim": jab}
			if _tac_phase == "peel":
				if _tac_t <= 0.0:
					_tac_phase = ""
				return {"lat": tl + side * 4.0, "v": maxf(tv - 3.0, 8.0)}
			if absf(s - want_s) < 1.6 and absf(my_lat - (tl + side * 1.95)) < 0.7 and tv > 12.0:
				_tac_phase = "hit"
				_tac_t = 0.9
			return {"lat": tl + side * 1.95, "v": clampf(tv + (want_s - s) * 0.9, 6.0, top_kmh / 3.6)}
		"box_lead":
			# Get in front in its lane, then sit at its speed minus 15 km/h.
			if gap_s > -8.0:
				return {"lat": tl + (3.6 if tl < 0.0 else -3.6), "v": top_kmh / 3.6}
			return {"lat": tl, "v": maxf(tv - 15.0 / 3.6, 6.0)}
		"box_side":
			# Close the side tight, alongside, so the car ahead can brake it down.
			var bs := tac_side if tac_side != 0.0 else (1.0 if my_lat > tl else -1.0)
			tac_side = bs
			return {"lat": tl + bs * 2.3, "v": clampf(tv + gap_s * 0.7, 8.0, top_kmh / 3.6)}
		"flank":
			# Passenger gun is on the right: sit on the target's left, unless it hugs that wall.
			var side := -1.0 if tl > -3.5 else 1.0
			# Never parks to wait: a flanker dropping back for a slow player stopped dead at the mouth
			# of the Lapa narrow, traffic piled up behind it into a wall and the convoy left
			# untouched (loop_test lapa_comboio 2026-12-08). It drops back at 40 km/h instead.
			var plan := {"lat": tl + side * 3.6, "v": clampf(tv + gap_s * 0.6, 11.0, top_kmh / 3.6)}
			if _tac_phase == "swipe":
				plan.lat = tl + side * 1.2
				plan.v = tv + 2.0
				if _tac_t <= 0.0:
					_tac_phase = ""
					_tac_t = _rng.randf_range(swipe_every.x, swipe_every.y)
			elif _tac_t <= 0.0 and absf(gap_s) < 4.0 and absf(tl + side * 3.6 - district.lateral_of(vehicle.global_position, s)) < 1.5:
				_tac_phase = "swipe"
				_tac_t = 0.7
			return plan
		"block":
			var ahead := 16.0
			var plan := {"lat": tl, "v": clampf(tv + (gap_s + ahead) * 0.5, 0.0, top_kmh / 3.6)}
			if gap_s > -4.0:
				# Still behind or level: get past on the other lane first.
				plan.lat = tl + (3.6 if tl < 0.0 else -3.6)
				plan.v = top_kmh / 3.6
			elif _tac_phase == "check":
				plan.v = tv * 0.55
				if _tac_t <= 0.0:
					_tac_phase = ""
					_tac_t = _rng.randf_range(5.0, 8.0)
			elif _tac_t <= 0.0 and gap_s > -30.0:
				_tac_phase = "check"
				_tac_t = 1.1
			return plan
	return {}


## The player is on our tail (EnemyBrain "lead" / "brake_check"). Distances in our own frame,
## so it works in a zone grid too, where the route runs ahead of us and he isn't on it.
##   lead         keep the lane a touch faster than him (rear devices and the bed gun work);
##                with drag, a touch slower, tapping the brakes, so the mates behind close in
##   brake_check  slide into the next lane and brake hard so he goes by, then sit on his tail
func _tailed_plan(delta: float, tl: float, tv: float, my_lat: float) -> Dictionary:
	var lp := vehicle.global_transform.affine_inverse() * target.global_position
	var back := lp.z                              # > 0: metres behind us
	var zone := district is ZoneRoute
	var keep := lane if zone else my_lat
	if tactic == "lead":
		if drag:
			if _tac_phase == "tap":
				if _tac_t <= 0.0:
					_tac_phase = ""
					_tac_t = _rng.randf_range(3.0, 5.0)
				return {"lat": tl if not zone else keep, "v": tv * 0.6}
			if _tac_t <= 0.0 and back < 30.0 and back > 6.0:
				_tac_phase = "tap"
				_tac_t = 0.8
			return {"lat": tl if not zone else keep, "v": maxf(tv - 2.5, 6.0)}
		# Hold the gap he gives us, a little more if he closes fast.
		return {"lat": keep, "v": clampf(tv + clampf((22.0 - back) * 0.25, -2.0, 6.0), 6.0, top_kmh / 3.6)}
	# brake_check
	if back < -3.0:
		_tac_phase = "follow"
	if _tac_phase == "follow":
		var gap := -back
		return {"lat": tl if not zone else keep, "v": clampf(tv + (gap - 10.0) * 0.6, 6.0, top_kmh / 3.6)}
	var out := 3.6 if tl < 0.0 else -3.6
	return {"lat": (tl + out) if not zone else keep + 2.0, "v": maxf(tv - 12.0, 4.0)}


func _intercept_point() -> Vector3:
	return target.global_position + target.linear_velocity * 0.35


## Check fire (2026-12-10): a teammate within 2.2 m of the line to the target and nearer than it
## holds the trigger, so a squad stops shooting its own front car. Re-checked every 0.2 s.
var _los_t := 0.0
var _los_block := false
func _mate_in_line(delta: float) -> bool:
	_los_t -= delta
	if _los_t > 0.0:
		return _los_block
	_los_t = 0.2
	_los_block = false
	if district == null or Feel.is_player(vehicle):
		return false
	var a := vehicle.global_position
	var b := target.global_position
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1.0:
		return false
	for i in district.traffic_info:
		var c: Variant = i[0]
		if not is_instance_valid(c) or c == vehicle or c == target or i[4] != vehicle.team:
			continue
		var o: Vector3 = (c as Node3D).global_position
		var u := (o - a).dot(ab) / len2
		if u <= 0.0 or u >= 1.0:
			continue
		if (a + ab * u).distance_to(o) < 2.2:
			_los_block = true
			mate_holds += 1
			break
	return _los_block


static var mate_holds := 0          ## tests and the trace: how often fire was held for a teammate


## Passenger fire in bursts with lead and spread.
var _cannon_cd := 1.5
var _aim_err := Vector3.ZERO


func _attack(dist: float, delta: float) -> void:
	if weapons == null:
		return
	weapons.fire_primary = false
	weapons.fire_secondary = false
	weapons.fire_heavy = false
	if target == null or not is_instance_valid(target) or Feel.holding:
		return
	# Rear devices: oil or mines when the target sits on our tail; smoke once when chased hard.
	if weapons.rear_sel != "" and dist < 45.0:
		var l := vehicle.global_transform.affine_inverse() * target.global_position
		if l.z > 6.0 and absf(l.x) < 3.0 and _rng.randf() < delta * (0.5 if weapons.rear_sel != "smoke" else 0.25):
			weapons.fire_secondary = true
	# Can't see to shoot from inside smoke, or through it.
	if SmokeScreen.inside(vehicle.global_position) or SmokeScreen.blocks(vehicle.global_position, target.global_position):
		return
	# Broadside when the target is alongside.
	# One shell, then a reload long enough for the player to pull away or answer back.
	_cannon_cd -= delta
	if weapons.heavy_sel == "cannon" and dist < 30.0 and _cannon_cd <= 0.0:
		var la := vehicle.global_transform.affine_inverse() * target.global_position
		if absf(la.z) < 5.0 and not _mate_in_line(delta):
			weapons.aim_point = target.global_position
			weapons.fire_heavy = true
			_cannon_cd = _rng.randf_range(3.5, 5.0)
	if not can_shoot or dist > 110.0:
		return
	_burst -= delta
	# Police fire in shorter bursts with longer pauses than gangsters: they mostly want you stopped.
	var rest := 2.4 if mode == "pursue" else 1.4
	if _burst < -rest:
		_burst = _rng.randf_range(0.5, 1.1) if mode == "pursue" else _rng.randf_range(0.6, 1.4)
	# Lead with the relative velocity (bullets inherit ours), plus an aim error that shrinks
	# while the target holds a steady line: weaving and braking genuinely throw them off.
	var t := dist / weapons.primary_speed()
	var rel := target.linear_velocity - vehicle.linear_velocity
	_aim_err = _aim_err.lerp(Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.3), _rng.randfn(0, 1)) * (1.0 + target.angular_velocity.length() * 3.0) * Game.enemy_aim_error() * aim_mult * (0.6 + dist / 45.0), delta * 2.0)
	weapons.aim_point = target.global_position + rel * t + Vector3.UP * 0.3 + _aim_err
	weapons.fire_primary = _burst > 0.0 and not _mate_in_line(delta)
