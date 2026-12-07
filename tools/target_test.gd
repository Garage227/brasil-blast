extends Node
## Feel targets from the 2026-12-04 review that can be checked in a controlled setting:
##   ttk    4-8 s of held trigger to wreck a tier-matched escort (sedan and caçamba, tiers 1-4,
##          the tier's usual kit, the autoplay gunner aiming with lead; median of 5 trials)
##   td     a committed takedown attempt: the autoplay driver shoves a tier-matched sedan running
##          alongside (guns off); how often it ends in a takedown and how long that takes. With a
##          fight every 30-45 s, converting about half the attempts inside ~15 s is one takedown per
##          60-90 s for a player who goes for them
##   cover  no callout or flair line over the aim point or the lane ahead, in both views, at every
##          aim angle the gun allows
## Run: godot --headless --fixed-fps 120 res://tools/target_test.tscn [-- --only=ttk,cover]

const HUMAN_ACC := 0.55
var run: RunController
var fails := 0
var only := []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	Game.save_path = "user://save_targettest.json"
	Game.reset_new_game()
	if only.is_empty() or "ttk" in only:
		await _ttk()
	if only.is_empty() or "td" in only:
		await _td()
	if only.is_empty() or "cover" in only:
		await _cover()
	print("TARGET TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-44s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _kit(t: int) -> void:
	Game.tier = t
	for sl in Game.SLOTS:
		Game.upgrades[sl] = t
	Game.weapons_owned = ["mg", "mines", "oil", "smoke", "cannon", "rockets", "turret"]
	Game.weapons_fitted = ["mg", "mines"] if t < 3 else (["mg", "mines", "cannon"] if t == 3 else ["mg", "oil", "rockets"])
	for k in Game.condition:
		Game.condition[k] = 100.0


func _start(job: String, tier: int) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await _frames(2)
	run.def = run.def.duplicate()
	run.def.tier = tier
	for e in run.enemies.duplicate():
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.state = "live"


func _end_run() -> void:
	run.queue_free()
	await _frames(3)


func _ttk() -> void:
	print("TTK: held trigger seconds to wreck a tier-matched escort (target 4-8 s)")
	var tiers: Array = [1, 2, 3, 4]
	var kinds: Array = ["sedan", "pickup"]
	if OS.has_environment("BB_TTK"):
		tiers = [int(OS.get_environment("BB_TTK").split(":")[0])]
		kinds = [OS.get_environment("BB_TTK").split(":")[1]]
	for t in tiers:
		for kind in kinds:
			var times := []
			for trial in 5:
				_kit(t)
				await _start("aterro_intercept", t)
				var d := run.district
				var s0 := d.offset_of(run.player.global_position)
				run.player.linear_velocity = d.forward_at(s0) * 22.0
				var e := run._spawn_enemy(kind, s0 + 35.0 + trial * 10.0, [1.75, -1.75, 5.25, -5.25, 1.75][trial], "escort")
				e.linear_velocity = d.forward_at(s0) * 22.0
				run.roles[e] = "target"            # the autoplay driver chases it (no ramming) like a player hunting it
				run.player.armour_hp = 1.0e6       # the player must outlast the test
				var trig := 0.0
				var el := 0.0
				var ws: WeaponSystem = run.gunner.weapons
				while not e.is_wrecked and el < 60.0 and is_instance_valid(run.player) and not run.player.is_wrecked:
					await get_tree().physics_frame
					el += 1.0 / 120.0
					run.player.set_all_condition(100.0)
					if run.gunner.weapons.fire_primary:
						trig += 1.0 / 120.0
					if OS.has_environment("BB_DEBUG") and int(el * 120) % 240 == 0:
						var l: Vector3 = run.player.global_transform.affine_inverse() * e.global_position
						print("   t%.0f %s d=%.0f local=(%.0f,%.0f) trig=%.1f armour=%s chassis=%.0f kmh=%.0f/%.0f" % [el, kind, e.global_position.distance_to(run.player.global_position), l.x, l.z, trig, str(e.condition.get("armour_left", "?")), e.condition.get("chassis", 0.0), run.player.kmh(), e.kmh()])
				var acc: float = float(ws.shots_hit) / maxf(1.0, float(ws.shots_fired))
				times.append(trig * acc / HUMAN_ACC if e.is_wrecked else 99.0)
				await _end_run()
			times.sort()
			var med: float = times[2]
			_check("tier %d %s" % [t, kind], med >= 4.0 and med <= 8.0, "median %.1f s at %d%% hits  trials %s" % [med, int(HUMAN_ACC * 100), str(times.map(func(x): return snappedf(x, 0.1)))])


func _td() -> void:
	print("TD: shove attempts on a sedan alongside, guns off (target: half or more inside 15 s)")
	var got := 0
	var times := []
	var n := 0
	for t in [1, 2, 3, 4]:
		for trial in 3:
			n += 1
			_kit(t)
			await _start("aterro_intercept", t)
			run.autoplay_guns = false
			run.autoplay_ram = true
			var d := run.district
			var s0 := d.offset_of(run.player.global_position)
			run.player.linear_velocity = d.forward_at(s0) * 26.0
			var e := run._spawn_enemy("sedan", s0 + 6.0 + trial * 4.0, [1.75, -1.75, 5.25][trial], "escort")
			e.linear_velocity = d.forward_at(s0) * 25.0
			var ea: AIDriver = run.ai[e]
			ea.hold = false
			ea.protect = null
			ea.target = run.player          # it fights back like an engaged escort that runs alongside to shoot
			ea.tactic = "flank"
			ea.can_shoot = false
			run.player.armour_hp = 1.0e6
			var el := 0.0
			var hit := {"td": false}             # lambdas capture locals by value: use a dictionary
			e.taken_down.connect(func(_by, _k): hit.td = true)
			while not hit.td and not e.is_wrecked and el < 25.0 and is_instance_valid(run.player) and not run.player.is_wrecked:
				await get_tree().physics_frame
				el += 1.0 / 120.0
				run.player.set_all_condition(100.0)
				if OS.has_environment("BB_TDLAT") and int(el * 120) % 15 == 0 and el < 8.0:
					var es := d.offset_of(e.global_position)
					print("   %.2f e_lat=%.1f p_lat=%.1f e_kmh=%.0f stun=%.2f steer=%.2f yaw=%.0f" % [el, d.lateral_of(e.global_position, es), d.lateral_of(run.player.global_position, es), e.kmh(), e.stun, e.steer_input, rad_to_deg(e.global_transform.basis.z.signed_angle_to(-d.forward_at(es), Vector3.UP))])
				if OS.has_environment("BB_DEBUG") and int(el * 120) % 120 == 0:
					var l: Vector3 = run.player.global_transform.affine_inverse() * e.global_position
					print("   t%.0f local=(%.1f,%.1f) kmh=%.0f/%.0f shunt=%d stun=%.1f mode=%s ram=%s" % [el, l.x, l.z, run.player.kmh(), e.kmh(), e.shunt_ms, e.stun, run.driver.mode, str(run.driver.ram)])
			if hit.td and el <= 15.0:
				got += 1
			times.append(snappedf(el, 0.1) if hit.td else 99.0)
			if OS.has_environment("BB_TDDBG"):
				print("  trial t%d #%d -> %s" % [t, trial, str(times[-1])])
			await _end_run()
	times.sort()
	_check("takedown attempts converted", got * 2 >= n, "%d of %d inside 15 s, times %s" % [got, n, str(times)])


func _cover() -> void:
	print("COVER: callouts and flair lines stay off the aim point and the lane ahead")
	_kit(2)
	await _start("aterro_intercept", 2)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.gunner.set_physics_process(true)
	var bad := 0
	var n := 0
	for view in [0, 1, 2, 3]:
		run.cams.set_view(view)
		await _frames(30)
		for pitch in [-14.0, -6.0, 0.0, 8.0, 16.0, 24.0, 32.0]:
			for yaw in [-30.0, -10.0, 0.0, 10.0, 30.0]:
				run.gunner.aim_pitch = deg_to_rad(pitch)
				run.gunner.aim_yaw = deg_to_rad(yaw)
				run.gunner._idle = 0.0
				run.hud.callout("TAKEDOWN!", "Jogou no muro  +Cr$ 200", true)
				for i in 3:
					run.hud.flair("RASPÃO!")
				await _frames(3)
				await get_tree().process_frame
				n += 1
				if run.hud.callout_covering() or run.hud.flair_covering():
					bad += 1
					print("   covered: view %d pitch %d yaw %d" % [view, pitch, yaw])
	_check("no cover in %d view/aim combinations" % n, bad == 0, "%d covered" % bad)
	await _end_run()
