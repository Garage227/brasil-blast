extends Node
## Headless checks for tyres, criticals and takedowns.
## Run: godot --headless --fixed-fps 120 res://tools/tyre_test.tscn [-- --only=zone,blow,pull,crit,takedown,chain,garage,stop,nitro,panca]

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_tyretest.json"
	Game.reset_new_game()
	Game.weapons_owned = ["mg"]
	Game.weapons_fitted = ["mg"]
	for t in ["zone", "blow", "pull", "crit", "takedown", "chain", "garage", "stop", "nitro", "panca"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("TYRE TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-34s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _start(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for e in run.enemies.duplicate():
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.state = "live"


func _end_run() -> void:
	run.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## A parked enemy beside the road; the player's MG aims at one of its wheels.
func _zone() -> void:
	print("ZONE: shots on a wheel hit the tyre, not the plates")
	for kind in ["radial", "runflat", "blindado"]:
		await _start("aterro_intercept")
		var d := run.district
		var s0 := d.offset_of(run.player.global_position)
		run.player.teleport(d.frame_at(s0, -1.75, 0.9))
		var e := run._spawn_enemy("sedan", s0 + 25.0, 1.75, "target")
		e.tyre_kind = kind
		e.sync_tyres()
		e.chassis_hp = 1.0e6
		e._crit_next_ms = 1 << 40       # body crits off: this is about the tyres
		run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(60)
		var ws := run.gunner.weapons
		var tyre_hits := [0]
		ws.tyre_hit.connect(func(_b): tyre_hits[0] += 1)
		var arm0: float = e.condition.armour_left
		var shots := 0
		for i in 900:
			ws.aim_point = e.wheel_centre(e.wheels[0])   # front-left, the side facing the player
			ws.fire_primary = true
			await get_tree().physics_frame
		ws.fire_primary = false
		await _frames(30)
		var tc: float = e.condition.tyre_fl
		print("    fired %d hit %d" % [ws.shots_fired, ws.shots_hit])
		var info := "tyre_fl=%.0f rim=%s hits=%d armour_left %.0f->%.0f all=%s" % [tc, e.wheels[0].rim, tyre_hits[0], arm0, e.condition.armour_left, str([e.condition.tyre_fl, e.condition.tyre_fr, e.condition.tyre_rl, e.condition.tyre_rr])]
		var lmin: float = minf(e.condition.tyre_fl, e.condition.tyre_rl)
		var rims := e.wheels[0].rim or e.wheels[2].rim
		match kind:
			"radial":
				_check("radial blows to the rim", lmin <= 0.0 and rims and tyre_hits[0] > 0, info)
			"runflat":
				_check("run-flat goes flat, no rim", lmin <= 30.0 and not rims, info)
			"blindado":
				_check("blindado never below 35%", lmin >= Tyres.LEAK - 0.01 and not rims, info)
		await _end_run()


## A blown radial at speed spins the car; criticals at speed sometimes roll it.
func _blow() -> void:
	print("BLOW: spins and rolls at 110 km/h")
	var flips := 0
	var spins := 0
	var trials := 16
	for i in trials:
		await _start("aterro_intercept")
		var d := run.district
		var s0 := d.offset_of(run.player.global_position) + 60.0
		var e := run._spawn_enemy("sedan", s0, 1.75, "target")
		var a: AIDriver = run.ai[e]
		a.mode = "cruise"
		a.cruise_kmh = 110.0
		a.lane = 1.75
		e.linear_velocity = d.forward_at(s0) * 30.0
		run.player.teleport(d.frame_at(s0 - 400.0, -1.75, 0.9))
		await _frames(120)
		var yaw0 := e.global_transform.basis.z
		var fl := [false]
		e.tyre_blown.connect(func(_w, _a, f): fl[0] = f)
		e.blowout(i % 4, run.player, i % 2 == 0)
		var max_yaw := 0.0
		var rolled := false
		for f in 240:
			await get_tree().physics_frame
			max_yaw = maxf(max_yaw, rad_to_deg(yaw0.angle_to(e.global_transform.basis.z)))
			if e.global_transform.basis.y.y < 0.1:
				rolled = true
		if fl[0]:
			flips += 1
		if max_yaw > 25.0:
			spins += 1
		print("    trial %d wheel %s crit=%s: yaw %.0f° roll=%s ended upside down=%s kmh=%.0f" % [i, BBVehicle.WHEEL_IDS[i % 4], i % 2 == 0, max_yaw, fl[0], rolled, absf(e.kmh())])
		await _end_run()
	_check("blowouts at speed spin the car", spins >= trials * 0.6, "%d/%d spun past 25°" % [spins, trials])
	_check("some (not all) roll", flips >= 1 and flips <= trials * 0.75, "%d/%d rolled" % [flips, trials])


## The player's own car with a blown front-left: drifts left hands-off; run-flat drifts less.
func _pull() -> void:
	print("PULL: hands-off drift with a dead front-left tyre, 80 km/h, 3 s")
	var drift := {}
	for kind in ["none", "radial", "runflat"]:
		await _start("aterro_pega")
		var d := run.district
		var p := run.player
		p.tyre_kind = "radial" if kind == "none" else kind
		var s0 := d.offset_of(p.global_position) + 20.0
		p.teleport(d.frame_at(s0, -1.75, 0.9))
		p.linear_velocity = d.forward_at(s0) * 22.0
		await _frames(30)
		if kind != "none":
			p.damage_part("tyre_fl", 200.0)
		var l0 := d.lateral_of(p.global_position, d.offset_of(p.global_position))
		for f in 360:
			p.steer_input = 0.0
			p.throttle_input = clampf((22.0 - p.speed) * 0.3, 0.0, 1.0)
			p.brake_input = 0.0
			await get_tree().physics_frame
		var s1 := d.offset_of(p.global_position)
		drift[kind] = d.lateral_of(p.global_position, s1) - l0
		print("    %s: lateral %.2f m, %.0f km/h, rim=%s" % [kind, drift[kind], p.kmh(), p.wheels[0].rim])
		await _end_run()
	_check("blown radial pulls left", drift.radial < drift.none - 1.0, "%.2f vs %.2f" % [drift.radial, drift.none])
	_check("run-flat pulls less than the rim", absf(drift.runflat - drift.none) < absf(drift.radial - drift.none), "%.2f" % drift.runflat)


## Criticals: on bare metal with MG-sized hits, never a long dry streak; plates make them rare.
func _crit() -> void:
	print("CRIT: MG-sized hits (5.5) on a parked sedan")
	await _start("aterro_intercept")
	var d := run.district
	var s0 := d.offset_of(run.player.global_position)
	var gaps := []
	var bare_crits := 0
	var plated_crits := 0
	for side in ["bare", "plated"]:
		for trial in 20:
			var e := run._spawn_enemy("sedan", s0 + 30.0 + trial * 0.0, 5.25, "target")
			run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
			e.chassis_hp = 1.0e6
			if side == "bare":
				e.condition.armour_front = 0.0
			e.armour_hp = 1.0e6 if side == "plated" else e.armour_hp
			var got := [false]
			var n := -1
			e.critical.connect(func(_k, _a): got[0] = true)
			for h in 60:
				e._crit_next_ms = 0
				e.apply_hit(5.5, e.global_transform * Vector3(0, 0, -2.3), run.player)
				if got[0]:
					n = h
					break
			var got_n := n
			if got_n >= 0:
				if side == "bare":
					bare_crits += 1
					gaps.append(got_n + 1)
				else:
					plated_crits += 1
			e._fuse = 0.0
			run._remove_enemy(e)
			await get_tree().physics_frame
	gaps.sort()
	_check("bare metal crits within 60 hits", bare_crits == 20, "%d/20, hits to crit: %s" % [bare_crits, str(gaps)])
	_check("never on the first few hits mostly", gaps.size() > 0 and gaps[gaps.size() / 2] >= 5, "median %s" % (str(gaps[gaps.size() / 2]) if gaps.size() > 0 else "-"))
	_check("plates make crits rarer", plated_crits < bare_crits, "%d/20 with plates" % plated_crits)
	await _end_run()


## Takedown: shove a cruising enemy sideways into a parked bus.
func _takedown() -> void:
	print("TAKEDOWN: shunt into traffic and a wall")
	for how in ["trafego", "parede", "lento"]:
		await _start("aterro_intercept")
		var d := run.district
		var p := run.player
		var s0 := d.offset_of(p.global_position) + 80.0
		var e := run._spawn_enemy("sedan", s0, 1.75, "target")
		var a: AIDriver = run.ai[e]
		a.mode = "cruise"
		var spd := 6.0 if how == "lento" else 25.0
		a.cruise_kmh = spd * 3.6
		a.lane = 1.75
		e.linear_velocity = d.forward_at(s0) * spd
		p.teleport(d.frame_at(s0 - 1.0, -1.75, 0.9))
		p.linear_velocity = d.forward_at(s0) * spd
		if how == "trafego":
			run.traffic._spawn(s0 + 22.0, false, "bus", 5.25)
			run.traffic.drivers[run.traffic.cars[-1]].cruise_kmh = 0.0
		await _frames(10)
		var td := [""]
		e.taken_down.connect(func(_b, k): td[0] = k)
		# The shunt: the player's car is pushed hard into the enemy's flank.
		var t := 0.0
		var side := d.forward_at(s0).cross(Vector3.UP).normalized()
		p.linear_velocity += side * 7.0
		var shoved := false
		while t < 4.0 and td[0] == "":
			p.throttle_input = 0.6
			if not shoved and e.shunt_by != null:
				# ...and it carries on sideways into the bus or the kerb wall.
				shoved = true
				print("    shunt at %.2f s" % t)
				e.linear_velocity += side * (6.0 if how == "trafego" else 12.0)
			await get_tree().physics_frame
			t += 1.0 / 120.0
		await _frames(30)
		_check("takedown (%s)" % how, (td[0] != "" and run.director.takedowns >= 1) != (how == "lento"),
			"kind=%s takedowns=%d pay=%d wrecked=%s cine=%d" % [td[0], run.director.takedowns, run.director.takedown_cash, e.is_wrecked, run.director.cinemas])
		await _end_run()


## Chain: a wreck the player took down flies into a second enemy: engavetamento, chain x2.
func _chain() -> void:
	print("CHAIN: pile-up")
	await _start("aterro_intercept")
	var d := run.district
	var p := run.player
	var s0 := d.offset_of(p.global_position) + 80.0
	p.teleport(d.frame_at(s0 - 60.0, -5.25, 0.9))
	var e1 := run._spawn_enemy("sedan", s0, 1.75, "target")
	var e2 := run._spawn_enemy("sedan", s0 + 14.0, 1.75, "target")
	for e in [e1, e2]:
		run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(30)
	e1.shunt_by = p
	e1.shunt_ms = BBVehicle.clock_ms()
	e1.shunt_kmh = 80.0
	e1._td_kmh = 80.0
	e1._takedown("parede")
	e1.linear_velocity = d.forward_at(s0) * 22.0
	var kinds := []
	e2.taken_down.connect(func(_b, k): kinds.append(k))
	await _frames(150)
	_check("pile-up takes the next car down", kinds.has("engavetamento") and run.director.best_chain >= 2,
		"kinds=%s chain=%d pay=%d" % [str(kinds), run.director.best_chain, run.director.takedown_cash])
	await _end_run()


## Garage: buying run-flats charges once, fits them, and the run uses them.
func _garage() -> void:
	print("GARAGE: tyre sets")
	Game.reset_new_game()
	Game.cash = 10000
	var ok := Game.fit_tyres("runflat")
	var c1 := Game.cash
	var ok2 := Game.fit_tyres("blindado")      # tier 1: not on sale yet
	Game.tier = 2
	var ok3 := Game.fit_tyres("blindado")
	var ok4 := Game.fit_tyres("runflat")       # owned: free swap
	_check("buy run-flat", ok and c1 == 7200, "cash %d" % c1)
	_check("blindado locked at tier 1", not ok2)
	_check("blindado at tier 2, swap back free", ok3 and ok4 and Game.cash == 1700 and Game.tyre_kind() == "runflat", "cash %d kind %s" % [Game.cash, Game.tyre_kind()])
	var t := Game.build_tuning()
	await _start("aterro_intercept")
	_check("run car fitted with run-flats", run.player.tyre_kind == "runflat", run.player.tyre_kind)
	await _end_run()
	Game.cars_owned.append("cometa_gt")
	Game.switch_car("cometa_gt")
	_check("other car starts on radials", Game.tyre_kind() == "radial" and not Game.upgrades.has("special"))


## Job over at speed: the game takes the wheel and the car pulls up in its lane, short of the end wall.
func _stop() -> void:
	print("STOP: mission end takes over and stops the car")
	for c in [["aterro_fuga", "goal"], ["lapa_getaway", "goal"], ["aterro_fuga", "mid"], ["aterro_fuga", "parked"], ["aterro_fuga", "traffic"]]:
		await _start(c[0])
		var d := run.district
		var p := run.player
		var s0: float = d.length * 0.4 if c[1] == "mid" else run.goal - 45.0
		if c[1] == "traffic":
			run.traffic.target_count = 3
		if c[1] == "parked":
			# A car stopped in our lane past the line: the takeover changes lane or pulls up behind.
			var pk := run._spawn_enemy("sedan", run.goal + 50.0, -1.75, "target")
			run.ai[pk].process_mode = Node.PROCESS_MODE_DISABLED
		p.teleport(d.frame_at(s0, -1.75, 0.9))
		await get_tree().physics_frame
		p.linear_velocity = d.forward_at(s0) * 42.0
		p.throttle_input = 1.0
		run.heat = 0
		run.takeover = true
		var ch0: float = p.condition.chassis
		var ended := [false]
		run.ended.connect(func(_r): ended[0] = true)
		if c[1] == "mid":
			await _frames(120)
			run._end(true, "teste")
		var t := 0.0
		var max_dv := 0.0
		var prev := p.linear_velocity
		while not ended[0] and t < 14.0:
			if run.state == "live":
				p.throttle_input = 0.8
			if c[1] == "traffic" and int(t * 120) % 60 == 0:
				var q := d.offset_of(p.global_position)
				print("    dbg s=%.0f lat=%.1f v=%.1f yaw=%.0f state=%s" % [q, d.lateral_of(p.global_position, q), p.speed, rad_to_deg((-p.global_transform.basis.z).angle_to(d.forward_at(q))), run.state])
			await get_tree().physics_frame
			t += 1.0 / 120.0
			var dv := ((p.linear_velocity - prev) * Vector3(1, 0, 1)).length() * 120.0
			prev = p.linear_velocity
			if run.state == "ending":
				if max_dv == 0.0:
					print("    ending at s=%.0f %.0f km/h lat %.1f" % [d.offset_of(p.global_position), absf(p.kmh()), d.lateral_of(p.global_position, d.offset_of(p.global_position))])
				max_dv = maxf(max_dv, dv)
		var s1 := d.offset_of(p.global_position)
		var lat := d.lateral_of(p.global_position, s1)
		var yaw := rad_to_deg((-p.global_transform.basis.z).angle_to(d.forward_at(s1)))
		var info := "yaw %.0f° %s: ended=%s t=%.1fs left %.0f km/h at s=%.0f (end %.0f) lat %.1f chassis %.0f->%.0f peak decel %.1f m/s2 finale=%s" % [
			yaw, c[0], ended[0], t, absf(p.kmh()), s1, d.length, lat, ch0, p.condition.chassis, max_dv, run.cams._finale]
		_check("stops clean (%s)" % c[1], ended[0] and absf(p.kmh()) < 8.0 and s1 < d.length - 26.0 \
			and p.condition.chassis >= ch0 - 0.5 and max_dv < 25.0 and absf(lat) < 7.0 and yaw < 20.0, info)
		await _end_run()


## Nitro: burning it out-accelerates the same car without; passing close at speed is a raspão that fills it.
func _nitro() -> void:
	print("NITRO: boost shoves, near misses fill the meter")
	var spd := {}
	for boost in [false, true]:
		await _start("aterro_fuga")
		var d := run.district
		var p := run.player
		var s0 := d.length * 0.3
		p.teleport(d.frame_at(s0, -1.75, 0.6))
		await _frames(60)
		run.director.nitro = 1.0
		p.linear_velocity = d.forward_at(s0) * 20.0
		if boost:
			Input.action_press("boost")
		for i in 240:
			p.throttle_input = 1.0
			var aim := d.point_at(d.offset_of(p.global_position) + 25.0, -1.75)
			var l := p.global_transform.affine_inverse() * aim
			p.steer_input = clampf(atan2(l.x, -l.z) * 2.0, -1.0, 1.0)
			await get_tree().physics_frame
		Input.action_release("boost")
		spd[boost] = absf(p.kmh())
		if boost:
			# 2 s of a 6 s bottle plus the light's cost.
			_check("nitro burns the meter", run.director.nitro < 0.75 and run.director.nitro > 0.5, "meter %.2f" % run.director.nitro)
			var tips: PackedVector3Array = p.nitro.tips
			_check("flames sit on the tailpipes", tips.size() >= 1 and tips[0].z > p.tuning.size.z * 0.4 and tips[0].y < 0.0,
				"%d tips, first %s" % [tips.size(), str(tips[0]) if tips.size() else "-"])
		await _end_run()
	_check("nitro is faster", spd[true] > spd[false] + 12.0, "plain %.0f km/h, nitro %.0f km/h" % [spd[false], spd[true]])
	# Heat: a held burn boils it and locks it out; letting go cools it. Pad: LS click latches it.
	await _start("aterro_fuga")
	if true:
		var d := run.district
		var p := run.player
		var s0 := d.length * 0.2
		p.teleport(d.frame_at(s0, -1.75, 0.6))
		await _frames(60)
		run.director.nitro = 1.0
		Input.action_press("boost")
		var boiled_at := -1.0
		for i in 720:
			p.throttle_input = 0.3
			var aim := d.point_at(d.offset_of(p.global_position) + 25.0, -1.75)
			var l := p.global_transform.affine_inverse() * aim
			p.steer_input = clampf(atan2(l.x, -l.z) * 2.0, -1.0, 1.0)
			await get_tree().physics_frame
			if boiled_at < 0.0 and p.nitro.boiled():
				boiled_at = i / 120.0
		_check("a held burn boils it", boiled_at > 3.5 and boiled_at < 5.5, "boiled at %.2f s" % boiled_at)
		_check("boiled: no relight while held", not p.boosting, "boosting %s" % p.boosting)
		Input.action_release("boost")
		await _frames(400)
		_check("cooled after the boil", not p.nitro.boiled() and p.nitro.heat < 0.6, "heat %.2f" % p.nitro.heat)
		GameInput.using_pad = true
		run.director.nitro = 1.0
		Input.action_press("boost")
		await _frames(3)
		Input.action_release("boost")
		await _frames(60)
		_check("pad click latches the burn", p.boosting, "boosting %s" % p.boosting)
		Input.action_press("boost")
		await _frames(3)
		Input.action_release("boost")
		await _frames(10)
		_check("second click cuts it", not p.boosting, "boosting %s" % p.boosting)
		GameInput.using_pad = false
		await _end_run()
	# Near miss: a parked civilian 2.6 m beside the lane, passed at 110 km/h.
	for gap in [2.6, 1.2]:
		await _start("aterro_fuga")
		var d := run.district
		var p := run.player
		var s0 := d.length * 0.3
		p.teleport(d.frame_at(s0, -1.75, 0.6))
		var e := run._spawn_enemy("sedan", s0 + 40.0, -1.75 + gap, "target")
		run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(60)
		run.director.nitro = 0.0
		p.linear_velocity = d.forward_at(s0) * 31.0
		for i in 360:
			p.throttle_input = 1.0
			var aim := d.point_at(d.offset_of(p.global_position) + 25.0, -1.75)
			var l := p.global_transform.affine_inverse() * aim
			p.steer_input = clampf(atan2(l.x, -l.z) * 2.0, -1.0, 1.0)
			await get_tree().physics_frame
		var info := "gap %.1f: near misses %d nitro %.2f" % [gap, run.director.near_misses, run.director.nitro]
		if gap > 2.0:
			_check("raspão counts", run.director.near_misses == 1 and run.director.nitro > 0.05, info)
		else:
			_check("a hit is not a raspão", run.director.near_misses == 0, info)
		await _end_run()


## Pancadaria: the pack spawns and stays topped up, the clock ends it, medals pay a bonus.
func _panca() -> void:
	print("PANCA: takedown attack against the clock")
	for job in ["aterro_pancadaria", "lapa_pancadaria"]:
		Game.current_job = job
		run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
		run.autoplay = true
		run.embedded = true
		add_child(run)
		var res := [{}]
		run.ended.connect(func(r): res[0] = r)
		await _frames(120 * 25)
		var alive := run.enemies.filter(func(e): return not e.is_wrecked).size()
		var roles := {}
		for e in run.enemies:
			roles[run.roles[e]] = roles.get(run.roles[e], 0) + 1
		_check("pack is out (%s)" % job, alive >= 4 and run.state == "live" and run.pk_brawlers >= 1, "brawlers sent %d, alive %d roles %s state %s obj '%s' / '%s'" % [run.pk_brawlers, alive, roles, run.state, run.objective, run.objective_sub])
		# Fake a gold run and run out the clock.
		run.director.takedowns = run.def.medal_marks()[2]
		run.time_left = 0.05
		var t := 0
		while res[0].is_empty() and t < 120 * 15:
			await get_tree().physics_frame
			t += 1
		var r: Dictionary = res[0]
		_check("clock ends it, gold pays double (%s)" % job, r.get("success", false) and int(r.get("bonus", 0)) == run.def.pay, "%s" % str(r).left(200))
		await _end_run()
