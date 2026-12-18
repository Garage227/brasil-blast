extends Node
## Launch plan Phase 2 captures (2026-12-18): the threat telegraph, the caça spotting beat and the
## Lista set, in the real game. Run (cloud):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 3440x1440x24" godot
##     --rendering-driver vulkan --fixed-fps 30 --resolution 3440x1440 res://tools/phase2_shots.tscn -- --out=DIR
## Each shot prints draws and primitives.

var out_dir := "user://phase2_shots"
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
	if _want("lista"):
		await _load("lapa_lista")
		var c: Node3D = run.zone_job._beacons.get("h4")
		if c:
			var at := c.global_transform
			await _free_cam("p2_01_lista_owner", at * Vector3(-6.5, 2.0, 9.5), at * Vector3(0, 1.0, 0.5))
			run.zone_job._lista_alarm("h4", run.player.global_position)
			await _frames(10)
			await _free_cam("p2_02_lista_alarm", at * Vector3(-6.5, 2.0, 9.5), at * Vector3(0, 1.0, 0.5))
		_unload()
	if _want("telegraph"):
		await _load("prologo_entrega")
		run.cams.set_mode(CarCameras.Mode.CHASE)
		_place(Vector3(140, 0, -90), Vector3(1, 0, 0))
		await _frames(20)
		var p := run.player.global_position
		run.telegraph.incoming("police", run.zone.frame_near(p + Vector3(-120, 0, 0), Vector3(1, 0, 0)), func(f: Transform3D) -> BBVehicle:
			var e := run._spawn_enemy(run._cop_kind(), 0.0, 1.75, "police", "", null, f)
			e.set_lights(true)
			return e, 4.0)
		await _frames(24)
		await _shot("p2_03_telegraph_chase")
		run.cams.set_mode(CarCameras.Mode.COCKPIT)
		run.cams.snap()
		await _frames(12)
		await _shot("p2_04_telegraph_cockpit")
		_unload()
	if _want("caca"):
		await _load("porto_maua")
		run.cams.set_mode(CarCameras.Mode.CHASE)
		var t: Array = run._alive("target")
		if not t.is_empty():
			var e: BBVehicle = t[0]
			var f := e.global_transform
			run.player.teleport(Transform3D(f.basis, f * Vector3(0, 0.6, 40.0)))
			run.player.linear_velocity = Vector3.ZERO
			run.cams.snap()
			await _frames(40)
			await _shot("p2_05_caca_spotted")
		_unload()
	get_tree().quit()


func _want(k: String) -> bool:
	return only.is_empty() or k in only


func _load(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.embedded = true
	add_child(run)
	await _frames(70)


func _unload() -> void:
	run.queue_free()
	run = null
	await _frames(4)


func _free_cam(name: String, at: Vector3, look: Vector3) -> void:
	var cam := Camera3D.new()
	cam.far = 5000.0
	cam.fov = 55.0
	add_child(cam)
	cam.global_position = at
	cam.look_at(look)
	cam.make_current()
	run.hud.visible = false
	await _frames(8)
	await _shot(name)
	run.hud.visible = true
	cam.queue_free()
	run.cams.set_mode(run.cams.mode)


func _place(p: Vector3, face: Vector3) -> void:
	run.player.teleport(run.zone.frame_near(p, face, NAN))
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
