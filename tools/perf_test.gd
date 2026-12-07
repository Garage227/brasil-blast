extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/perf_test.tscn -- [--jobs=a,b]
## Per job: draw calls, objects, primitives and lights in a typical frame, plus frame time here
## (software GL in the cloud, so only the counts compare to a real GPU).
var jobs := ["aterro_intercept", "lapa_arcos", "copa_reveillon", "porto_maracana", "santa_corcovado", "ponte_comboio", "aterro_noturno"]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			jobs = Array(a.substr(7).split(","))
	Game.save_path = "user://save_perf.json"
	Game.reset_new_game()
	for j in jobs:
		Game.current_job = j
		RunController.force_autoplay = true
		RunController.force_embedded = true
		var tl := Time.get_ticks_msec()
		var g: GameRoot = load("res://mission/run.tscn").instantiate()
		add_child(g)
		await get_tree().process_frame
		var load_ms := Time.get_ticks_msec() - tl
		var r: RunController = g.world
		for i in 240:
			await get_tree().process_frame
		var omni := 0
		var meshes := 0
		var stack: Array[Node] = [r]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is OmniLight3D and n.visible:
				omni += 1
			if n is GeometryInstance3D:
				meshes += 1
			stack.append_array(n.get_children())
		var t0 := Time.get_ticks_usec()
		for i in 30:
			await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t0) / 30000.0
		var vp := r.get_viewport()
		var rid := vp.get_viewport_rid()
		var dc := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var ob := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
		var pr := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var sh := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var tex_mb := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
		print("PERF %-18s draws=%d shadow_draws=%d objects=%d prims=%dk omni=%d geom_nodes=%d frame=%.1fms load=%dms tex=%.0fMB" % [j, dc, sh, ob, pr / 1000, omni, meshes, ms, load_ms, tex_mb])
		g.queue_free()
		for i in 3:
			await get_tree().process_frame
	get_tree().quit()
