extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/tyre_shots.tscn -- --out=DIR
## Screenshots for tyres, criticals and takedowns: blowout, rim sparks, crash cam, HUD, garage.

var out_dir := "user://shots"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.cash = 9800
	Game.tier = 2
	if "--td" in OS.get_cmdline_user_args():
		await _blowout("91_crash_cam_takedown", true)
		get_tree().quit()
		return
	if "--nitro" in OS.get_cmdline_user_args():
		await _nitro_flames()
		get_tree().quit()
		return
	if "--round3" in OS.get_cmdline_user_args():
		await _end_shot()
		await _nitro_hud()
		await _pancadaria()
		await _hub_bicos()
		get_tree().quit()
		return
	await _blowout("90_blowout_chase", false)
	await _blowout("91_crash_cam_takedown", true)
	await _rim()
	await _hud()
	await _garage()
	get_tree().quit()


func _run(job: String, cockpit := false) -> GameRoot:
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	r.cams.set_mode(CarCameras.Mode.COCKPIT if cockpit else CarCameras.Mode.CHASE)
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	if r.traffic:
		r.traffic.target_count = 3
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	Feel._cine_next = 0.0
	return g


## Chase view: an enemy sedan ahead at speed loses its front-left tyre.
func _blowout(name: String, takedown: bool) -> void:
	var g := await _run("aterro_fuga")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 40.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	r.player.linear_velocity = d.forward_at(s0) * 27.0
	var e := r._spawn_enemy("sedan", s0 + 14.0, -1.75 if not takedown else 1.75, "target")
	r.ai[e].mode = "cruise"
	r.ai[e].cruise_kmh = 100.0
	r.ai[e].lane = -1.75 if not takedown else 1.75
	e.linear_velocity = d.forward_at(s0) * 27.0
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	r.player.throttle_input = 0.55
	r.cams.snap()
	await _frames(25)
	if takedown:
		e.shunt_by = r.player
		e.shunt_ms = BBVehicle.clock_ms()
		e._takedown("parede")
		await _frames(3)
	else:
		e.blowout(0, r.player, true)
		await _frames(3)
	await _shot(name)
	if takedown:
		var n := 0
		while r.cams.in_cinematic() and r.cams.cine_blend() < 0.45 and n < 400:
			await get_tree().process_frame
			n += 1
		print("blend %.2f scale %.2f" % [r.cams.cine_blend(), Engine.time_scale])
		await _shot(name + "_blend")
	Engine.time_scale = 1.0
	g.queue_free()
	await _frames(3)


## Close on a car running on the rim: sparks under the wheel.
func _rim() -> void:
	var g := await _run("lapa_getaway")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 40.0
	r.player.teleport(d.frame_at(s0 - 30.0, -1.75, 0.9))
	var e := r._spawn_enemy("sedan", s0, 1.75, "target")
	r.ai[e].mode = "cruise"
	r.ai[e].cruise_kmh = 60.0
	r.ai[e].lane = 1.75
	e.linear_velocity = d.forward_at(s0) * 16.0
	e.condition["tyre_fl"] = 0.0
	e.condition["tyre_rl"] = 20.0
	e.sync_tyres()
	await _frames(50)
	r.cams.process_mode = Node.PROCESS_MODE_DISABLED
	r.hud.visible = false
	var cam := Camera3D.new()
	r.add_child(cam)
	cam.fov = 50.0
	for i in 20:
		var c := e.global_transform * Vector3(-4.2, 0.2, -2.6)
		cam.look_at_from_position(c, e.wheel_centre(e.wheels[0]) + Vector3(0.6, 0.2, 0.8))
		cam.current = true
		await get_tree().process_frame
	await _shot("92_rim_sparks")
	g.queue_free()
	await _frames(3)


## Cockpit HUD with a dead front-left and a soft rear-left, and a callout.
func _hud() -> void:
	var g := await _run("aterro_fuga", true)
	var r: RunController = g.world
	r.player.condition["tyre_fl"] = 0.0
	r.player.condition["tyre_rl"] = 22.0
	r.player.condition["tyre_fr"] = 70.0
	r.player.sync_tyres()
	await _frames(30)
	r.hud.callout("PNEU ESTOURADO!", "Rodou na pista", true)
	await _frames(4)
	await _shot("93_hud_tyres_cockpit")
	g.queue_free()
	await _frames(3)


func _garage() -> void:
	Game.fit_tyres("runflat")
	var h: Control = load("res://ui/hub.tscn").instantiate()
	add_child(h)
	await _frames(3)
	h.tabs.current_tab = 1
	await _frames(4)
	for sc in h.find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_vertical = 520
	await _frames(4)
	await _shot("94_garage_tyres")
	h.queue_free()


## Job over at the tunnel: the game takes the wheel and the camera steps out for the end shot.
func _end_shot() -> void:
	var g := await _run("aterro_fuga")
	var r: RunController = g.world
	var d := r.district
	r.heat = 0
	r.takeover = true
	var s0 := r.goal - 40.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	await _frames(2)
	r.player.linear_velocity = d.forward_at(s0) * 38.0
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	r.player.throttle_input = 0.8
	r.cams.snap()
	var n := 0
	while r.state == "live" and n < 400:
		r.player.throttle_input = 0.8
		await get_tree().process_frame
		n += 1
	n = 0
	while r.cams._fin_t < 0.5 and n < 400:
		await get_tree().process_frame
		n += 1
	await _shot("95_end_shot_blend")
	n = 0
	while r.cams._fin_t < 1.6 and n < 400:
		await get_tree().process_frame
		n += 1
	await _shot("95_end_shot")
	n = 0
	while absf(r.player.speed) > 1.0 and n < 900:
		await get_tree().process_frame
		n += 1
	print("end shot: stopped at %.0f m before the end wall, %.0f km/h" % [d.length - d.offset_of(r.player.global_position), r.player.kmh()])
	await _shot("95_end_shot_stopped")
	g.queue_free()
	await _frames(3)


## Nitro v2: the tranco and the steady burn out of the car's own tailpipes, then a boil.
func _nitro_flames() -> void:
	var g := await _run("aterro_fuga")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 60.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	await _frames(2)
	r.player.linear_velocity = d.forward_at(s0) * 22.0
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	r.cams.snap()
	await _frames(30)
	r.director.nitro = 1.0
	Input.action_press("boost")
	for i in 600:
		r.player.throttle_input = 1.0
		var aim := d.point_at(d.offset_of(r.player.global_position) + 25.0, -1.75)
		var l := r.player.global_transform.affine_inverse() * aim
		r.player.steer_input = clampf(atan2(l.x, -l.z) * 2.0, -1.0, 1.0)
		await get_tree().process_frame
		if i == 6:
			await _shot("97_nitro_kick")
		elif i == 70:
			await _shot("98_nitro_burn")
		elif r.player.nitro.boiled():
			await _frames(20)
			await _shot("99_nitro_boil")
			break
	Input.action_release("boost")


## Nitro burning, with a raspão line under the callout.
func _nitro_hud() -> void:
	var g := await _run("aterro_fuga")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 60.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	await _frames(2)
	r.player.linear_velocity = d.forward_at(s0) * 30.0
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	r.director.nitro = 1.0
	r.cams.snap()
	Input.action_press("boost")
	for i in 30:
		r.player.throttle_input = 1.0
		r.director.nitro = 0.75
		await get_tree().process_frame
	r.hud.flair("RASPÃO!")
	r.hud.flair("DERRAPADA! 1.8 s")
	await _frames(3)
	await _shot("96_nitro_hud")
	Input.action_release("boost")
	g.queue_free()
	await _frames(3)


func _pancadaria() -> void:
	var g := await _run("aterro_pancadaria")
	var r: RunController = g.world
	r.time_left = r.def.time_limit
	for i in 120:
		await get_tree().process_frame
	r.director.takedowns = 6
	r.hud.callout("TAKEDOWN x2!", "Jogou no muro  +Cr$ 500", true)
	await _frames(3)
	await _shot("97_pancadaria")
	g.queue_free()
	await _frames(3)


func _hub_bicos() -> void:
	var h: Control = load("res://ui/hub.tscn").instantiate()
	h.selected_job = "lapa_pancadaria"
	add_child(h)
	await _frames(4)
	await _shot("98_hub_bicos")
	h.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)
