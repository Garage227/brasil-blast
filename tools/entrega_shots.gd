extends Node
## Capture sheet for the staged package job (launch review Phase 1 gate, 2026-12-18): the job
## start in the default cockpit, each dressed door from the street, a load in progress, the
## crates riding in the car, Ademar's dock, and the zone from above.
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -s "-screen 0 3440x1440x24" godot --rendering-driver vulkan
##   --fixed-fps 30 --resolution 3440x1440 res://tools/entrega_shots.tscn -- --out=DIR [--only=w1,load]

var out_dir := "user://entrega_shots"
var only: Array = []
var run: RunController


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.settings["auto_res"] = false
	Game.settings["seen_hints"] = []
	Game.current_job = "prologo_entrega"
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.embedded = true
	add_child(run)
	await _frames(70)
	if _want("start"):
		await _shot("01_start_cockpit")
	run.cams.set_mode(CarCameras.Mode.CHASE)
	run.cams.snap()
	if _want("w1"):
		_place(Vector3(36, 0, 0), Vector3(1, 0, 0), -6.0)
		await _frames(30)
		await _shot("02_w1_quay_chase")
		await _free_cam("03_w1_quay_set", run.zone.set_live["w1"].bay + Vector3(-6, 1.6, 15), run.zone.set_live["w1"].bay + Vector3(2, 2.5, -8))
	if _want("w2"):
		_place(Vector3(290, 0, -270), Vector3(1, 0, 0), -3.4)
		await _frames(30)
		await _shot("04_w2_sobrado_chase")
		await _free_cam("05_w2_sobrado_set", run.zone.set_live["w2"].bay + Vector3(-5, 1.6, 9), run.zone.set_live["w2"].bay + Vector3(2, 2.8, -8))
	if _want("w3"):
		_place(Vector3(172, 0, 205), Vector3(1, 0, 0), 3.7)
		await _frames(30)
		await _shot("06_w3_crane_chase")
		await _free_cam("06b_w3_crane_set", run.zone.set_live["w3"].bay + Vector3(-9, 2.2, 10), run.zone.set_live["w3"].bay + Vector3(0, 2.0, -6))
	if _want("ademar"):
		_place(Vector3(294, 0, 0), Vector3(1, 0, 0), -6.0)
		await _frames(30)
		await _shot("07_ademar_dock_chase")
		await _free_cam("08_ademar_dock_set", run.zone.set_live["ademar"].bay + Vector3(-7, 1.7, 14), run.zone.set_live["ademar"].bay + Vector3(1, 2.4, -8))
	if _want("load"):
		# Stopped in the quay door's bay: the stevedores throw the crate in.
		var b: Vector3 = run.zone.set_live["w1"].bay
		_place(b, Vector3(1, 0, 0), -6.3)
		run.player.linear_velocity = Vector3.ZERO
		run.cams.snap()
		await _frames(64)
		await _free_cam("09_loading", b + Vector3(9, 1.8, 9), b + Vector3(-1, 1.2, -3), false)
	if _want("cargo"):
		var c: Node = run.zone_job.cargo
		while c.cargo < 3:
			c.add_cargo(1)
		_place(Vector3(140, 0, -90), Vector3(1, 0, 0))
		run.cams.set_mode(CarCameras.Mode.CHASE)
		run.cams.snap()
		await _frames(30)
		await _shot("10_cargo_chase")
		var p := run.player.global_transform
		await _free_cam("11_cargo_rear_window", p * Vector3(0.6, 1.3, 4.2), p * Vector3(0, 0.4, 0.2))
	if _want("fx"):
		# Launch review Phase 1 FX: a car-sized blast on the quay road, then a burning wreck.
		var at := Vector3(120, 0, -4)
		var cam := Camera3D.new()
		cam.far = 5000.0
		cam.fov = 55.0
		add_child(cam)
		cam.global_position = at + Vector3(-16, 3.0, 10)
		cam.look_at(at + Vector3(0, 3.0, 0))
		cam.make_current()
		run.hud.visible = false
		Effects.big_explosion(run, at)
		await _frames(5)
		await _shot("13_fx_blast_0s15")
		await _frames(12)
		await _shot("14_fx_blast_0s55")
		await _frames(30)
		await _shot("15_fx_blast_1s5")
		var fire := Effects.wreck_fire()
		run.add_child(fire)
		fire.global_position = at + Vector3(4, 0, 0)
		var smoke := Effects.smoke_column()
		fire.add_child(smoke)
		await _frames(90)
		await _shot("16_fx_wreck_fire")
		cam.queue_free()
		run.hud.visible = true
	if _want("overhead"):
		await _free_cam("12_overhead", Vector3(180, 300, 330), Vector3(180, 0, -40))
	get_tree().quit()


func _want(k: String) -> bool:
	return only.is_empty() or k in only


func _free_cam(name: String, at: Vector3, look: Vector3, hide_hud := true) -> void:
	var cam := Camera3D.new()
	cam.far = 5000.0
	cam.fov = 55.0
	add_child(cam)
	cam.global_position = at
	cam.look_at(look)
	cam.make_current()
	run.hud.visible = not hide_hud
	await _frames(8)
	await _shot(name)
	run.hud.visible = true
	cam.queue_free()
	run.cams.set_mode(run.cams.mode)


func _place(p: Vector3, face: Vector3, lane := NAN) -> void:
	var xf := run.zone.frame_near(p, face, lane)
	run.player.teleport(xf)
	run.player.linear_velocity = Vector3.ZERO
	run.cams.snap()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot %s  draws=%d  prims=%dk" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
