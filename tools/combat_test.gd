extends Node
## Headless checks for round-4 combat: mines catch chasing police, and a wrecked police car
## brings heat and reinforcements. Run: godot --headless --fixed-fps 120 res://tools/combat_test.tscn

var run: RunController
var drops := 0
var hits := 0
var hit_dmg := 0.0


func _ready() -> void:
	Game.save_path = "user://save_combattest.json"
	Game.reset_new_game()
	Game.weapons_owned = ["mg", "mines"]
	Game.weapons_fitted = ["mines"]          # mines only: any police damage is from a mine
	if "--jump" in OS.get_cmdline_user_args():
		await _jump()
		get_tree().quit()
		return
	await _mines()
	if "--mines" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	Game.weapons_fitted = ["mg"]
	await _cop_down()
	Game.weapons_owned = ["mg", "oil", "smoke", "cannon", "rockets"]
	Game.weapons_fitted = ["oil"]
	await _oil()
	Game.weapons_fitted = ["cannon", "rockets"]
	await _heavy()
	Game.weapons_fitted = ["mg"]
	await _roadblock()
	await _jump()
	get_tree().quit()


## Porto: a construction ramp in the left lane throws the car into the air and it lands upright.
func _jump() -> void:
	await _start("lapa_blindados")
	for e in run.enemies.duplicate():
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.driver.set_physics_process(false)
	var d := run.district
	var rs: float = d.ramp_spots[0]
	run.player.teleport(d.frame_at(rs - 90.0, -5.25, 0.9))
	run.player.linear_velocity = d.forward_at(rs - 90.0) * 33.0
	var top := 0.0
	var t := 0.0
	var airborne := 0.0
	while t < 8.0:
		run.player.throttle_input = 1.0
		var s0 := d.offset_of(run.player.global_position)
		var la := d.lateral_of(run.player.global_position, s0)
		var ahead := d.lateral_of(run.player.global_position + run.player.linear_velocity * 0.4, s0 + 13.0)
		run.player.steer_input = clampf((-5.25 - ahead) * 0.25 + (-5.25 - la) * 0.05, -1.0, 1.0)
		await get_tree().physics_frame
		t += 1.0 / 120.0
		var s := d.offset_of(run.player.global_position)
		var h: float = run.player.global_position.y - d.point_at(s).y
		top = maxf(top, h)
		var grounded := false
		for w in run.player.wheels:
			grounded = grounded or w.grounded
		if not grounded:
			airborne += 1.0 / 120.0
		if int(t * 120.0) % 30 == 0 and absf(s - rs) < 60.0:
			print("  s=%.1f rel=%.1f lat=%.2f h=%.2f v=%.1f" % [s, s - rs, d.lateral_of(run.player.global_position, s), h, run.player.linear_velocity.length()])
	var up: float = run.player.global_transform.basis.y.y
	print("JUMP top=%.2f air=%.2fs upright=%.2f %s" % [top, airborne, up, "PASS" if top > 1.6 and airborne > 0.4 and up > 0.8 else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame


## Oil poured in front of chasing police makes them slide.
func _oil() -> void:
	await _start("lapa_getaway")
	run.autoplay_guns = false
	(run.driver as AIDriver).top_kmh = 95.0
	var ws := run.gunner.weapons
	var pours := 0
	ws.fired.connect(func(id): if id == "oil": pours += 1)
	var oiled := {}
	var t := 0.0
	while t < 45.0 and run.state == "live":
		var trigger := false
		for e in run.enemies:
			if e.is_wrecked:
				continue
			if e.oil_until_ms > Time.get_ticks_msec():
				oiled[e] = true
			var rel := run.player.global_transform.affine_inverse() * e.global_position
			if rel.z > 12.0 and rel.z < 45.0 and absf(rel.x) < 3.0:
				trigger = true
		ws.fire_secondary = trigger
		await get_tree().physics_frame
		t += 1.0 / 120.0
	print("OIL pours=%d cars_oiled=%d %s" % [pours, oiled.size(), "PASS" if oiled.size() > 0 else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame


## Rockets and the side cannon both land on the intercept targets.
func _heavy() -> void:
	await _start("aterro_intercept")
	run.autoplay_guns = false
	var ws := run.gunner.weapons
	var dmg := {"cannon": 0.0, "rockets": 0.0}
	for e in run.enemies:
		e.hit_taken.connect(func(a, _f, by): if by == run.player: dmg[ws.heavy_sel] += a)
	var t := 0.0
	while t < 70.0 and run.state == "live":
		var best: BBVehicle = null
		var bd := 1.0e6
		for e in run.enemies:
			if not e.is_wrecked:
				var d := e.global_position.distance_to(run.player.global_position)
				if d < bd:
					bd = d
					best = e
		if best:
			ws.aim_point = best.global_position + Vector3.UP * 0.5
			var l := run.player.global_transform.affine_inverse() * best.global_position
			# Rockets at anything ahead, the cannon at anything alongside.
			ws.heavy_sel = "cannon" if absf(l.z) < 6.0 else "rockets"
			ws.fire_heavy = bd < (30.0 if ws.heavy_sel == "cannon" else 150.0)
		await get_tree().physics_frame
		t += 1.0 / 120.0
		if t > 40.0 and dmg.cannon <= 0.0:
			break
	# The AI driver does not always pull alongside in time: put the car next to a target for the
	# cannon so the test checks the weapon, not the driving.
	var tc := 0.0
	while dmg.cannon <= 0.0 and tc < 8.0 and run.state == "live":
		var tgt: BBVehicle = null
		for e in run.enemies:
			if not e.is_wrecked:
				tgt = e
				break
		if tgt == null:
			break
		if fmod(tc, 1.0) < 1.0 / 120.0:
			var es := run.district.offset_of(tgt.global_position)
			var el := run.district.lateral_of(tgt.global_position, es)
			run.player.teleport(run.district.frame_at(es, el + (4.5 if el < 0.0 else -4.5), 0.9))
			run.player.linear_velocity = tgt.linear_velocity
		ws.heavy_sel = "cannon"
		ws.aim_point = tgt.global_position + Vector3.UP * 0.5
		ws.fire_heavy = true
		await get_tree().physics_frame
		tc += 1.0 / 120.0
	ws.fire_heavy = false
	print("HEAVY rockets_dmg=%d cannon_dmg=%d kills=%d %s" % [dmg.rockets, dmg.cannon, run.kills,
		"PASS" if dmg.rockets > 0.0 and dmg.cannon > 0.0 else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame


## A roadblock goes up ahead at heat 2; the driver gets through the open lane (over the spikes).
func _roadblock() -> void:
	await _start("lapa_getaway")
	for i in 240:
		await get_tree().physics_frame
	run.heat = 2
	var ps := run.district.offset_of(run.player.global_position)
	run._roadblock(ps + 220.0)
	var rb: Array = run.roadblocks[0]
	var sp := [false]
	run.player.spiked.connect(func(): sp[0] = true)
	var t := 0.0
	while t < 40.0 and run.state == "live" and run.district.offset_of(run.player.global_position) < rb[0] + 30.0:
		await get_tree().physics_frame
		t += 1.0 / 120.0
	var passed: bool = run.district.offset_of(run.player.global_position) >= rb[0] + 30.0
	var tyres := []
	for id in ["fl", "fr", "rl", "rr"]:
		tyres.append(int(run.player.condition.get("tyre_" + id, -1)))
	print("ROADBLOCK parked=%d released=%s passed=%s spiked=%s tyres=%s t=%.1f %s" % [rb[1].size(), rb[2], passed, sp[0], tyres, t,
		"PASS" if rb[1].size() >= 2 and passed and rb[2] else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame


func _start(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await get_tree().physics_frame


func _mines() -> void:
	await _start("lapa_getaway")
	run.autoplay_guns = false
	(run.driver as AIDriver).top_kmh = 95.0     # let the police catch up
	var ws := run.gunner.weapons
	ws.fired.connect(func(id): if id == "mines": drops += 1)
	var hp0 := {}
	ws.mine_hit.connect(func(c): hits += 1)
	var t := 0.0
	var closest := 1.0e6
	while t < 50.0 and run.state == "live":
		# Drop a mine whenever a police car is 10-40 m behind in roughly our lane.
		var trigger := false
		for e in run.enemies:
			if e.is_wrecked or run.roles.get(e, "") != "police":
				continue
			var rel := run.player.global_transform.affine_inverse() * e.global_position
			closest = minf(closest, rel.length())
			if rel.z > 10.0 and rel.z < 40.0 and absf(rel.x) < 2.5:
				trigger = true
		ws.fire_secondary = trigger
		await get_tree().physics_frame
		t += 1.0 / 120.0
	var worst := 1.0
	for e in run.enemies:
		if run.roles.get(e, "") == "police":
			worst = minf(worst, e.health_fraction())
	print("closest police %.1f m" % closest)
	print("MINES drops=%d hits=%d lowest_police_health=%.2f kills=%d %s" % [drops, hits, worst, run.kills,
		"PASS" if hits > 0 else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame


func _cop_down() -> void:
	await _start("lapa_getaway")
	for i in 600:
		await get_tree().physics_frame
	var heat0 := run.heat
	var n0 := run._alive("police").size()
	var cop: BBVehicle = run._alive("police")[0]
	cop.apply_hit(2000.0, cop.global_position, run.player)
	for i in 240:
		await get_tree().physics_frame
	var n1 := run._alive("police").size()
	print("COP_DOWN heat %d->%d police %d->%d spawns=%d %s" % [heat0, run.heat, n0, n1, run.cop_spawns,
		"PASS" if run.heat > heat0 or heat0 == 3 and run.cop_spawns == 2 else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame
