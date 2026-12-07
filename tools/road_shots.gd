extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tools/road_shots.tscn -- --out=DIR
## Road identity screenshots (feel pass Phase 5): a narrow in Santa Teresa and Lapa, and the
## branch island, from the chase camera and the cockpit.

var out_dir := "user://shots"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 2
	await _at("santa_escolta", "narrow", 0, -25.0, 1, "80_santa_narrow_chase")
	await _at("santa_escolta", "narrow", 0, 60.0, 0, "81_santa_narrow_cockpit")
	await _at("santa_escolta", "branch", 0, -12.0, 1, "82_santa_branch_chase")
	await _at("lapa_getaway", "narrow", 0, 40.0, 0, "83_lapa_narrow_cockpit")
	await _at("lapa_getaway", "branch", 0, 25.0, 0, "84_lapa_branch_cockpit")
	await _at("porto_maua", "branch", 0, -20.0, 1, "85_porto_branch_chase")
	get_tree().quit()


func _at(job: String, what: String, idx: int, ds: float, view: int, shot: String) -> void:
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	var d := r.district
	var list: Array = d.narrows if what == "narrow" else d.branches
	if list.is_empty():
		print("no ", what, " in ", d.district_id)
		g.queue_free()
		await _frames(2)
		return
	var s: float = list[idx][0] + ds
	var lat := -1.75 if what == "narrow" else -5.25
	r.player.teleport(d.frame_at(s, lat, 0.9))
	r.player.linear_velocity = d.forward_at(s) * 15.0
	r.player.throttle_input = 0.3
	r.cams.set_view(view)
	await _frames(40)
	r.cams.snap()
	await _frames(4)
	await _shot(shot)
	g.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)
