extends Node
## godot --headless --fixed-fps 120 res://tools/crash_cam_test.tscn
## Full crash cam (Daniel 2026-12-05): a takedown cam plays even with a hostile near, follows the
## victim until it settles, holds the player's car (autopilot in lane, shielded, enemies hold
## fire), and gives control back cleanly. No-cut beats never turn the view (aim stays the player's).

var run: RunController
var fails := 0


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-46s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


var shots := ""     ## -- --shots=DIR under xvfb saves frames of the cam


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	Game.current_job = "aterro_intercept"
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await _frames(2)
	for e in run.enemies.duplicate():
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.autoplay_guns = false
	run.def = MissionDef.joyride("aterro")      # no job to finish while we test
	run.state = "live"
	run.cams.set_view(0)
	# Get up to speed on the AI driver first.
	await _frames(600)
	var d := run.district
	var p := run.player
	var s0 := d.offset_of(p.global_position)
	print("speed before %.0f km/h" % p.kmh())
	var victim := run._spawn_enemy("sedan", s0 + 18.0, 5.25, "target")
	var hostile := run._spawn_enemy("sedan", s0 - 25.0, -5.25, "hunter")
	run.ai[victim].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(3)
	victim.linear_velocity = p.linear_velocity + Vector3.UP * 3.0
	victim.angular_velocity = Vector3(0, 0, 5.0)
	# A no-cut beat: no head turn, aim untouched.
	Feel._cine_next = 1.0e9
	var yaw0: float = run.cams.head_yaw
	var nocut := Feel.cinema(victim, 1.0, 0.3, true, false)
	await _frames(30)
	_check("no-cut beat does not cut", not nocut and not run.cams.in_cinematic())
	_check("no-cut beat leaves the view alone", run.cams._att_left <= 0.0, "att %.2f" % run.cams._att_left)
	Feel._cine_next = 0.0
	Feel._full_next = 0.0
	var hp0: float = p.health_fraction() if p.has_method("health_fraction") else 0.0
	var cut := Feel.cinema(victim, 1.4, 0.25, true, true)
	_check("full cam cuts with a hostile 25 m away", cut and run.cams.in_cinematic())
	await _frames(12)
	_check("player held (autopilot + shield)", Feel.holding and p.shielded and (run.driver.process_mode == Node.PROCESS_MODE_DISABLED or (run.driver is PlayerDriver and run.driver.suspended)))
	p.apply_hit(500.0, p.global_position, hostile)
	var hp1: float = p.health_fraction() if p.has_method("health_fraction") else 0.0
	_check("shield: a 500 hit does nothing", is_equal_approx(hp0, hp1), "%.2f -> %.2f" % [hp0, hp1])
	var lat0 := d.lateral_of(p.global_position, d.offset_of(p.global_position))
	var frames := 0
	var max_dev := 0.0
	var min_kmh := 999.0
	while run.cams.in_cinematic() and frames < 120 * 8:
		await get_tree().physics_frame
		frames += 1
		if shots != "" and frames in [20, 90, 200, 330]:
			get_viewport().get_texture().get_image().save_png("%s/crashcam_%03d.png" % [shots, frames])
		if Feel.holding:
			var lat := d.lateral_of(p.global_position, d.offset_of(p.global_position))
			max_dev = maxf(max_dev, absf(lat - lat0))
			min_kmh = minf(min_kmh, p.kmh())
	var secs := frames / 120.0
	_check("cam lasts through the crash (1.6-9 s)", secs >= 1.6 and secs <= 9.0, "%.2f s" % secs)
	_check("held car stays in its lane (<1.8 m)", max_dev < 1.8, "%.2f m" % max_dev)
	_check("held car keeps going (>40 km/h)", min_kmh > 40.0, "%.0f" % min_kmh)
	_check("player car not wrecked", not p.is_wrecked)
	await _frames(90)
	_check("control back after the cam", not Feel.holding and run.driver.process_mode != Node.PROCESS_MODE_DISABLED and run._hold_ai == null)
	_check("shield off after the grace", not p.shielded)
	_check("time scale back to 1", is_equal_approx(Engine.time_scale, 1.0))
	_check("curve: slow, then faster than real time", CarCameras.full_time_scale(0.1) < 0.4 and is_equal_approx(CarCameras.full_time_scale(1.0), CarCameras.full_time_scale(1.0)) and CarCameras.full_time_scale(2.0) > 1.2)
	# A takedown wreck: the cam holds through the tank blast until the wreck has settled.
	var v2 := run._spawn_enemy("sedan", d.offset_of(p.global_position) + 20.0, 5.25, "target")
	run.ai[v2].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(3)
	v2.linear_velocity = p.linear_velocity
	Feel._full_next = 0.0
	Feel._cine_next = 0.0
	v2.wreck()
	var cut2 := Feel.cinema(v2, 1.4, 0.25, true, true)
	var f2 := 0
	var tank_seen_on_cam := false
	var end_kmh := 0.0
	while run.cams.in_cinematic() and f2 < 120 * 12:
		await get_tree().physics_frame
		f2 += 1
		if run.cams._cine_crash and v2.tank_done:
			tank_seen_on_cam = true
		if run.cams._cine_crash:
			end_kmh = v2.linear_velocity.length() * 3.6
	_check("wreck cam cuts", cut2)
	_check("wreck cam holds through the tank blast", tank_seen_on_cam)
	_check("wreck cam lets go once the wreck settles (<20 km/h)", end_kmh < 20.0, "%.0f km/h, %.2f s" % [end_kmh, f2 / 120.0])
	# Skip: the camera button ends the crash part straight away.
	var v3 := run._spawn_enemy("sedan", d.offset_of(p.global_position) + 22.0, -5.25, "target")
	run.ai[v3].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(3)
	v3.linear_velocity = p.linear_velocity + Vector3.UP * 3.0
	Feel._full_next = 0.0
	Feel._cine_next = 0.0
	Feel.cinema(v3, 1.4, 0.25, true, true)
	# The handbrake no longer skips it (playtest 2026-12-09: tapped in a fight, it cut takedowns
	# short); only the camera button does, after SKIP_AFTER.
	await _frames(90)
	Input.action_press("handbrake")
	await _frames(2)
	Input.action_release("handbrake")
	await _frames(3)
	_check("handbrake does not skip the crash cam", run.cams._cine_crash)
	await _frames(60)
	Input.action_press("camera_toggle")
	await _frames(2)
	Input.action_release("camera_toggle")
	var f3 := 0
	while run.cams.in_cinematic() and f3 < 120 * 4:
		await get_tree().physics_frame
		f3 += 1
	_check("skip ends the cam fast (<0.8 s)", f3 < 96, "%.2f s" % (f3 / 120.0))
	await _frames(30)
	_check("time scale back to 1 after skip", is_equal_approx(Engine.time_scale, 1.0))
	print("CRASH_CAM_TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)
