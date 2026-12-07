extends Control
## ART DIRECTION SAMPLES (not final art): the same frames rendered in today's look and in the
## two candidate looks, for Daniel to choose a direction.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/art_samples.tscn -- --out=DIR

var out_dir := "user://art_samples"
const SHOTS := [
	["a_aterro_noon", "aterro_intercept", 27.0, "chase"],
	["b_aterro_cockpit", "aterro_intercept", 14.0, "cockpit"],
	["c_lapa_night", "lapa_getaway", 12.0, "chase"],
	["d_santa_teresa_dusk", "santa_escolta", 22.0, "chase"],
	["e_copacabana_dusk", "aterro_ultima_fuga", 10.0, "chase"],
	["f_porto_night", "aterro_noturno", 16.0, "cockpit"],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_artsamples.json"
	Game.reset_new_game()
	Game.settings["hitstop"] = false
	for s in ([] if OS.get_environment("ART_VIGNETTE_ONLY") != "" else SHOTS):
		Game.current_job = s[1]
		RunController.force_autoplay = true
		RunController.force_embedded = true
		var gr: GameRoot = load("res://mission/run.tscn").instantiate()
		add_child(gr)
		var run: RunController = gr.world
		if run.hud:
			run.hud.visible = false
		run.cams.set_mode(CarCameras.Mode.COCKPIT if s[3] == "cockpit" else CarCameras.Mode.CHASE)
		while run.t < s[2] and run.state != "done":
			await get_tree().process_frame
		get_tree().paused = true
		for look in 3:
			gr.set_look(look)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%d.png" % [s[0], look]))
			print("shot %s look %d" % [s[0], look])
		get_tree().paused = false
		gr.queue_free()
		for i in 3:
			await get_tree().process_frame
	# Proposed asset direction: one hand-built block of Avenida Atlântica at dusk.
	var vg := GameRoot.new()
	vg.content = load("res://tools/art_vignette.tscn")
	add_child(vg)
	vg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 5:
		await get_tree().process_frame
	for a in 3:
		vg.world.show_angle(a)
		for look in 3:
			vg.set_look(look)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("v%d_atlantica_%d.png" % [a, look]))
			print("vignette %d look %d" % [a, look])
	get_tree().quit()
