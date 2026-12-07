extends Node
## Headless checks for the feel pass (2026-12-04): cockpit head lean, knocks, glances, attention,
## the crash-cam rule (no cut with a hostile near) and the door mirrors that pop up on the HUD.
## Run: godot --headless --fixed-fps 120 res://tools/feel_test.tscn

var run: RunController
var fails := 0


func _ready() -> void:
	Game.save_path = "user://save_feeltest.json"
	Game.reset_new_game()
	Game.settings.camera = "cockpit"
	await _lean()
	await _knock_glance_attention()
	await _cut_rule()
	await _pop_mirror()
	await _assist_and_heat()
	print("FEEL TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-40s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _start() -> void:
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
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.state = "live"
	run.cams.set_view(0)


func _end_run() -> void:
	run.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _lean() -> void:
	print("LEAN: the cockpit head leans back under power and forward under braking")
	await _start()
	var p := run.player
	var back := 0.0
	for i in 120 * 4:
		p.throttle_input = 1.0
		p.brake_input = 0.0
		p.steer_input = 0.0
		await get_tree().physics_frame
		if i > 30 and i < 200:
			back = maxf(back, run.cams._head_off.z)
	var fwd := 0.0
	for i in 120 * 2:
		p.throttle_input = 0.0
		p.brake_input = 1.0
		await get_tree().physics_frame
		fwd = minf(fwd, run.cams._head_off.z)
	_check("head back under power", back > 0.01, "z %.3f m" % back)
	_check("head forward under braking", fwd < -0.02, "z %.3f m" % fwd)
	await _end_run()


func _knock_glance_attention() -> void:
	print("HEAD: knocks throw it, glances turn it, events pull the eyes")
	await _start()
	await _frames(30)
	Feel.knock(Vector3.RIGHT, 1.0)
	var peak := 0.0
	for i in 30:
		await get_tree().physics_frame
		peak = maxf(peak, run.cams._head_off.x)
	_check("knock from the left throws head right", peak > 0.02, "x %.3f m" % peak)
	Input.action_press("look_left")
	await _frames(40)
	var g: float = run.cams._glance
	Input.action_release("look_left")
	_check("glance left (key 1)", g > 1.0, "%.2f rad" % g)
	await _frames(60)
	_check("glance returns", absf(run.cams._glance) < 0.1, "%.2f rad" % run.cams._glance)
	var d := run.district
	var s0 := d.offset_of(run.player.global_position)
	var e := run._spawn_enemy("sedan", s0 + 2.0, 5.25, "escort")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(5)
	var side := signf((run.player.global_transform.affine_inverse() * e.global_position).x)
	Feel.look_at_node(e, 1.5)
	var w := 0.0
	var yaw := 0.0
	for i in 60:
		await get_tree().physics_frame
		if run.cams._att_w > w:
			w = run.cams._att_w
			yaw = run.cams._att_yaw
	_check("attention turns the head to the car", w > 0.5 and signf(-yaw) == side and absf(yaw) > 0.6, "w %.2f yaw %.2f side %d" % [w, yaw, side])
	await _end_run()


func _cut_rule() -> void:
	print("CUT RULE: no crash cam while a hostile is within 60 m")
	await _start()
	var d := run.district
	var s0 := d.offset_of(run.player.global_position)
	var victim := run._spawn_enemy("sedan", s0 + 30.0, 1.75, "target")
	var other := run._spawn_enemy("sedan", s0 + 40.0, -1.75, "escort")
	for e in [victim, other]:
		run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(5)
	Feel._cine_next = 0.0
	var cut := Feel.cinema(victim, 1.0, 0.3, true)
	_check("blocked with a hostile 40 m away", not cut and not run.cams.in_cinematic())
	run._remove_enemy(other)
	await _frames(3)
	Feel._cine_next = 0.0
	cut = Feel.cinema(victim, 1.0, 0.3, true)
	_check("cuts when only the victim is near", cut and run.cams.in_cinematic())
	var again := Feel.cinema(victim, 1.0, 0.3, true)
	_check("no second cut inside a minute", not again)
	await _frames(240)
	await _end_run()


func _pop_mirror() -> void:
	print("MIRRORS: a hostile alongside pops that side's door mirror")
	await _start()
	var d := run.district
	var s0 := d.offset_of(run.player.global_position)
	run.player.teleport(d.frame_at(s0, -1.75, 0.9))
	var e := run._spawn_enemy("sedan", s0 - 6.0, 5.25, "escort")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(90)
	var side := "left" if (run.player.global_transform.affine_inverse() * e.global_position).x < 0.0 else "right"
	_check("mirror pops on the %s" % side, run.hud._pop[side] > 0.8, "%.2f" % run.hud._pop[side])
	var other := "right" if side == "left" else "left"
	_check("other side stays down", run.hud._pop[other] < 0.05)
	run._remove_enemy(e)
	await _frames(120)
	_check("mirror drops when it's gone", run.hud._pop[side] < 0.3, "%.2f" % run.hud._pop[side])
	await _end_run()


func _assist_and_heat() -> void:
	print("ASSIST + MUSIC: pad aim finds a hostile near the crosshair; a fight brings the band in")
	await _start()
	var d := run.district
	var s0 := d.offset_of(run.player.global_position)
	var e := run._spawn_enemy("sedan", s0 + 45.0, 1.75, "escort")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	run.state = "live"
	await _frames(30)
	var g := run.gunner
	g.aim_assist = true
	g.aim_yaw = 0.0
	g.aim_pitch = 0.0
	var tgt := g._assist_target()
	var l: Vector3 = run.player.global_transform.affine_inverse() * e.global_position
	_check("assist finds the car near the crosshair", not tgt.is_empty() and float(tgt.k) < 1.0 and signf(float(tgt.yaw)) == signf(-l.x),
		str(tgt))
	g.aim_yaw = deg_to_rad(40.0)
	_check("no assist 40 deg off", g._assist_target().is_empty())
	run.state = "live"
	run._heat_clock = 0.0
	run._music_heat(0.0)
	_check("music heat up with a hostile at 45 m", Sfx._heat_target > 0.9, "%.2f" % Sfx._heat_target)
	run._remove_enemy(e)
	await _frames(120)
	run._heat_hold = 0.0
	run.state = "live"
	run._heat_clock = 0.0
	run._music_heat(0.0)
	_check("music heat down when it's gone", Sfx._heat_target < 0.1, "%.2f" % Sfx._heat_target)
	await _end_run()
