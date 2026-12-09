extends Control
## Loading-card screenshots: the card built for each job over a black root, no run behind it.
## xvfb-run godot --resolution 3440x1440 res://tools/loading_shots.tscn -- --out=DIR [--jobs=a,b] [--style=faixa]
## --go runs the real go_run() into the first job and reports the time from accept to first run frame.

var out_dir := "user://shots"
var jobs := ["lapa_arcos", "porto_cais", "aterro_pega", "santa_escolta", "prologo_chico"]
var go := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--jobs="):
			jobs = Array(a.substr(7).split(","))
		elif a.begins_with("--style="):
			UIStyle.apply_style(a.substr(8))
		elif a == "--go":
			go = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	await get_tree().process_frame
	if go:
		# Step out of being the current scene so the scene change doesn't free this watcher.
		var tree := get_tree()
		tree.current_scene = null
		Game.current_job = jobs[0]
		RunController.force_autoplay = true
		var t0 := Time.get_ticks_msec()
		load("res://ui/loading_card.gd").go_run(tree)
		await tree.create_timer(0.9).timeout
		await _shot("go_mid")
		while tree.current_scene == null or tree.current_scene.scene_file_path != "res://mission/run.tscn":
			await tree.process_frame
		print("run scene up after ", Time.get_ticks_msec() - t0, " ms")
		await tree.create_timer(1.5).timeout
		await _shot("go_end")
		print("cards left ", tree.root.get_children().filter(func(n): return n is CanvasLayer and n.layer == 120).size())
		tree.quit()
		return
	var cars := ["hero_coupe", "cometa_gt", "besouro_turbo"]
	var i := 0
	for j in jobs:
		Game.current_job = j
		Game.current_car = cars[i % cars.size()]
		var card: CanvasLayer = load("res://ui/loading_card.gd").new()
		get_tree().root.add_child(card)
		card._build()
		card.set_progress(0.45)
		for k in 3:
			await get_tree().process_frame
		await _shot("load_%02d_%s" % [i, j])
		card.queue_free()
		await get_tree().process_frame
		i += 1
	get_tree().quit()


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join(n + ".jpg"), 0.9)
	print("shot ", n)
