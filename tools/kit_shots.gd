extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tools/kit_shots.tscn -- --out=DIR
## Environment kit check: the Aterro park and Copacabana palms, from the road and facing the park.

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
	await _at("aterro_intercept", 700.0, 0.0, "k1_aterro_road")
	await _at("aterro_intercept", 700.0, -70.0, "k2_aterro_park")
	await _at("aterro_ultima_fuga", 900.0, -75.0, "k3_copa_beach")
	get_tree().quit()


func _at(job: String, s: float, turn: float, shot: String) -> void:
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
	var f := d.frame_at(s, 5.25, 0.9)
	f.basis = f.basis * Basis(Vector3.UP, deg_to_rad(turn))
	r.player.teleport(f)
	r.player.linear_velocity = Vector3.ZERO
	r.cams.set_view(1)
	await _frames(30)
	r.cams.snap()
	await _frames(4)
	print("palms in district: ", d.palms.count())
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
